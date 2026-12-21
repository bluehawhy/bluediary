import 'dart:convert';
import 'dart:math';
import 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart';

part 'records.dart';

typedef Json = Map<String, dynamic>;

const views = {'day':'일간','week':'주간','month':'월간'};
const weekdays = '일월화수목금토';
const moods = ['좋아요','행복해요','평온해요','그저 그래요','슬퍼요','화나요','피곤해요'];
const faces = ['😊','😄','😌','😐','😢','😡','😴'];
const sky = ['☀️','🌤️','☁️','🌧️','❄️','🌬️','🌫️','🌦️','⛈️','🌥️'];
const conditions = ['맑음','구름 조금','흐림','비','눈','바람','안개','소나기','뇌우','구름 많음'];
const cities = <(String,double,double)>[
  ('서울',37.5665,126.978),('부산',35.1796,129.0756),('대구',35.8714,128.6014),
  ('인천',37.4563,126.7052),('광주',35.1595,126.8526),('대전',36.3504,127.3845),
  ('울산',35.5384,129.3114),('세종',36.4800,127.2890),('제주',33.4996,126.5312),
  ('수원',37.2636,127.0286),('강릉',37.7519,128.8761),('춘천',37.8813,127.7300),
  ('전주',35.8242,127.148),('청주',36.6424,127.489),('창원',35.228,128.6811),
  ('포항',36.019,129.3435),('경주',35.8562,129.2247),('서귀포',33.2541,126.5601)
];
Json place((String,double,double) p) => {'name':p.$1,'lat':p.$2,'lon':p.$3};
DateTime now() => DateTime.now().toUtc().add(const Duration(hours:9));
DateTime today() => DateUtilsK.date(now());
extension DateUtilsK on DateTime {
  static DateTime date(DateTime t) => DateTime.utc(t.year,t.month,t.day);
  String get key => toIso8601String().substring(0,10);
  String get label => '${month}월 ${day}일 ${weekdays[weekday%7]}요일';
  DateTime plus(int n) => add(Duration(days:n));
  DateTime get first => DateTime.utc(year,month);
  DateTime get last => DateTime.utc(year,month+1,0);
  DateTime week(int start) => plus(-((weekday-start)%7));
  DateTime shift(int n) {
    final m = DateTime.utc(year,month+n);
    return m.plus(min(day,m.last.day)-1);
  }
}
String stamp() => now().toIso8601String().substring(11,16);
String uid() => 'd${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(1<<30)}';
Iterable<String> tags(String text) => RegExp(r'#[\p{L}\p{N}_]+',unicode:true).allMatches(text).map((m)=>m[0]!);

class Diary {
  final Json data;
  Diary(this.data) {
    data['preferences'] ??= <String,dynamic>{'place':place(cities.first),'firstDay':1,
      'home':'day','weather':true,'photos':true,'enter':true,'mini':false,'panel':true};
    data['notes'] ??= <String,dynamic>{};
  }
  Json get prefs => data['preferences'];
  Json get info => data['info'];
  Json get notes => data['notes'];
  List<Json> get channels => (data['channels'] as List).cast<Json>();
  List<Json> get entries => (data['entries'] as List).cast<Json>();
  List<Json> get tasks => (data['tasks'] as List).cast<Json>();
  Json channel(String id) => channels.firstWhere((c)=>c['id']==id);
  List<Json> onDay(DateTime d) => entries.where((e)=>e['day']==d.key).toList()
    ..sort((a,b)=>a['time'].compareTo(b['time']));
  List<Json> jobs(DateTime d) => tasks.where((t)=>t['day']==d.key).toList();
  bool matches(Json e,String query) =>
    [e['text'],e['day'],channel(e['ch'])['name'],for(final r in e['replies'])r['text']]
      .join(' ').toLowerCase().contains(query.toLowerCase());
  String encode() => jsonEncode(data);
  Future<void> save() => writeDiary(encode());

  static Future<Diary> load() async {
    final raw = await readDiary();
    if(raw=='null')return blank();
    final d=restore(raw);
    if(d.data['onboarded']!=true){
      final sampleOnly=d.entries.every((e)=>e['example']==true) &&
        d.tasks.every((t)=>t['example']==true) && d.channels.length==5 &&
        d.notes.isEmpty && d.info.values.every((v)=>v['example']==true) &&
        d.data['name']=='나의 다이어리' && d.entries.any((e)=>e['example']==true);
      if(sampleOnly)return blank()..data['preferences']=d.prefs;
      d.data['onboarded']=true;
    }
    return d;
  }

  static Diary restore(String raw) {
    final Json json = jsonDecode(raw);
    void check(bool valid) {if(!valid) throw const FormatException('블루다이어리 백업이 아닙니다.');}
    bool date(String s) => DateTime.parse('${s}T00:00:00Z').key==s;
    bool index(dynamic v, int n) => v is int && v>=0 && v<n;
    void note(Json e) => check(date(e['day']) && e['text'] is String &&
      RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(e['time']));
    check(json['version']==1 && json['name'] is String);
    final d=Diary(json);
    final p=d.prefs;
    final Json city=p['place'];
    check(city['name'] is String && (city['lat'] as num).abs()<=90 && (city['lon'] as num).abs()<=180);
    check(index(p['firstDay'],2) && views.containsKey(p['home']) &&
      ['weather','enter','mini','photos','panel'].every((k)=>p[k] is bool));
    for(final list in [d.channels,d.entries,d.tasks]) {
      final ids=<String>{};
      for(final e in list) {check(RegExp(r'^[\w-]+$').hasMatch(e['id']) && ids.add(e['id']));}
    }
    d.channel('life');
    if(json.containsKey('versions')){
      final valid=RegExp(r'^(?:(?:entries|tasks|channels):[\w-]{1,160}|(?:mood|weather|notes:(?:week|month)):\d{4}-\d\d-\d\d|profile:name|preferences:settings)$');
      d.versions.forEach((k,v)=>check(valid.hasMatch(k)&&v is int&&v>=0&&v<=8640000000000000));
    }
    for(final c in d.channels) {
      check(c['name'] is String && index(c['color'],7) && index(c['mark'],7));
    }
    for(final e in d.entries) {
      note(e);
      d.channel(e['ch']);
      for(final r in e['replies'] as List) {note(r);}
      final String photo=e['photo']??'';
      if(photo.isNotEmpty && photo!='morning.webp'){
        check(RegExp(r'^data:image/(png|webp|gif|jpeg);base64,').hasMatch(photo));
        base64Decode(photo.split(',').last);
      }
    }
    for(final t in d.tasks) {
      check(t['done'] is bool && t['text'] is String && date(t['day']));
    }
    d.info.forEach((key,v) => check(date(key) && v is Json &&
      (v['mood']==null||index(v['mood'],7)) && (v['weather']==null||index(v['weather'],10))));
    d.notes.forEach((key,v)=>check(RegExp(r'^(week|month):').hasMatch(key) && date(key.split(':').last) && v is String));
    return d;
  }

  static Diary blank(){
    const ids=['life','work','ideas','move','thanks'];
    const names=['일상','업무','아이디어','운동','감사'];
    return Diary({'version':1,'name':'나의 다이어리','onboarded':false,
      'channels':<Json>[for(int i=0;i<ids.length;i++){'id':ids[i],'name':names[i],'color':i,'mark':i}],
      'tasks':<Json>[],'entries':<Json>[],'info':<String,dynamic>{}
    });
  }
}
