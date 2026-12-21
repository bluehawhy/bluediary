import 'dart:convert';
import 'package:http/http.dart' as http;
import 'diary.dart';

Future<Json> _get(String host, String path, Json params) async {
  final uri=Uri.https(host,path,params.map((k,v)=>MapEntry(k,v.toString())));
  final res=await http.get(uri).timeout(const Duration(seconds:10));
  if(res.statusCode!=200) throw const FormatException();
  return jsonDecode(utf8.decode(res.bodyBytes));
}

Future<List<Json>> findCities(String query) async {
  final result=await _get('geocoding-api.open-meteo.com','/v1/search',
    {'name':query,'count':15,'language':'ko','countryCode':'KR'});
  return [for(final r in result['results']??[]) if(r['country_code']=='KR')
    {'name':[r['admin1'],r['name']].whereType<String>().toSet().join(' '),
      'lat':r['latitude'],'lon':r['longitude']}];
}

int? weatherIndex(dynamic code) => switch(code){
  0=>0,1=>1,2=>9,3=>2,45||48=>6,51||53||55||56||57||61||63||65||66||67=>3,
  71||73||75||77||85||86=>4,80||81||82=>7,95||96||99=>8,_=>null
};

class Forecast {
  final Json location;
  Forecast(this.location);
  final days=<String,int?>{};
  final batches=<String>{};
  String degrees='';

  Future<void> refresh(DateTime start,DateTime end) async {
    final recent=today().plus(-60);
    final needed=<String>{};
    for(var d=start; !d.isAfter(end);d=d.plus(1)){
      if(d.year>=1940 && !d.isAfter(today().plus(15))){
        needed.add(d.isBefore(recent)?d.first.key:'current');
      }
    }
    await Future.wait(needed.where(batches.add).toList().map((batch)async{
      final current=batch=='current';
      try {
        final result=await _get(current?'api.open-meteo.com':'archive-api.open-meteo.com',
          current?'/v1/forecast':'/v1/archive',{
          'latitude':location['lat'],'longitude':location['lon'],'daily':'weather_code','timezone':'Asia/Seoul',
          if(current)...{'current':'temperature_2m,weather_code','past_days':60,'forecast_days':16}
          else ...{'start_date':batch,'end_date':DateTime.parse(batch).last.key}
        });
        final daily=result['daily'];
        final List times=daily['time'];
        for(int i=0;i<times.length;i++){
          if(current || recent.key.compareTo(times[i])>0){
            days[times[i]]=weatherIndex(daily['weather_code'][i]);
          }
        }
        if(current && result['current']!=null){
          final live=result['current'];
          days[today().key]=weatherIndex(live['weather_code']);
          if(live['temperature_2m']!=null) degrees=' ${live['temperature_2m'].round()}°';
        }
      }catch(_){batches.remove(batch);}
    }));
  }
}
