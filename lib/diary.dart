import 'dart:convert';
import 'dart:math';
import 'storage_io.dart' if (dart.library.js_interop) 'storage_web.dart';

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
    if(raw!='null') return restore(raw);
    final diary = seed();
    await diary.save();
    return diary;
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

  static Diary seed(){
    final day=today();
    const ids=['life','work','ideas','move','thanks'];
    const names=['일상','업무','아이디어','운동','감사'];
    const tasks=['아침 스트레칭','주간 계획 정리하기','책 30분 읽기','저녁 산책하기'];
    const records=[
      (0,0,'07:30','아침 햇살이 좋아서 창가에 앉아 커피 한 잔. ☕\n오늘은 조금 더 여유롭게 시작해 보기.'),
      (0,2,'08:20','산책하면서 떠오른 생각! 매일 한 장씩 사진을 남기고 연말에 작은 포토북으로 만들어 보면 어떨까? 📷\n#포토북 #아이디어'),
      (0,1,'09:05','이번 주에 집중할 일 세 가지를 정리했다. 가장 중요한 것부터 하나씩 끝내자.'),
      (1,0,'17:35','늦은 오후, 동네 책방에서 여행 에세이를 한 권 골랐다. #독서'),
      (2,3,'17:35','강변 따라 걷기 30분. #산책'),(4,4,'17:35','친구가 보내 준 따뜻한 문자 한 통.'),
      (6,1,'17:35','발표 자료 초안을 마무리했다.'),(7,2,'17:35','다음 여행에는 필름 카메라를 챙기자. #여행'),
      (9,3,'17:35','오랜만에 아침 스트레칭을 했다.'),(11,0,'17:35','저녁 하늘이 온통 분홍빛이었다. #산책'),
      (12,4,'17:35','귤을 나눠 주신 옆집 어르신께 감사한 날.'),(15,0,'17:35','점심시간에 읽는 책이 의외로 잘 읽힌다. #독서'),
      (17,2,'17:35','다음 휴가에는 바다가 보이는 작은 집에서 지내고 싶다. #여행'),(19,0,'17:35','올해 찍은 사진을 한 달씩 모아 봤다. #포토북')
    ];
    return Diary({'version':1,'name':'나의 다이어리',
      'channels':<Json>[for(int i=0;i<ids.length;i++){'id':ids[i],'name':names[i],'color':i,'mark':i}],
      'tasks':<Json>[for(int i=0;i<tasks.length;i++){'id':uid(),'day':day.key,'text':tasks[i],'done':i==0,'example':true}],
      'entries':<Json>[for(final r in records){'id':uid(),'day':day.plus(-r.$1).key,'ch':ids[r.$2],
        'time':r.$3,'text':r.$4,'replies':<Json>[],'example':true,'saved':r.$3=='07:30'||r.$1==2,
        if(r.$3=='07:30')'photo':'morning.webp'}],
      'info':<String,dynamic>{day.key:<String,dynamic>{'mood':0,'example':true}}
    });
  }
}
