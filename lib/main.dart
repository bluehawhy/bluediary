import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'diary.dart';
import 'cloud.dart';
import 'weather.dart';

part 'style.dart';
part 'planner.dart';
part 'timeline.dart';
part 'dialogs.dart';
part 'welcome.dart';
part 'landing.dart';
part 'sync.dart';

const ink=Color(0xff203552), muted=Color(0xff687d98), blue=Color(0xff2478ed),
  line=Color(0xffe5ecf5), tint=Color(0xfff6f9fd), active=Color(0xffe4f0ff);
const hues=[Color(0xffe8882d),Color(0xff347cf0),Color(0xff9160e9),Color(0xff1ca47c),
  Color(0xffe85d87),Color(0xff378eab),Color(0xff68738e)];
const marks=[8,9,10,11,12,13,15];
const nav={'day':(1,'다이어리'),'all':(4,'전체 기록'),'saved':(5,'북마크'),'todos':(6,'할 일'),'review':(7,'돌아보기')};
Widget gap(double n)=>SizedBox(width:n,height:n);
TextStyle font(double size,[Color color=ink,FontWeight weight=FontWeight.w600])=>
  TextStyle(fontFamily:uiFamily,fontSize:size,color:color,fontWeight:weight,
    letterSpacing:size>=18?-.42:-.12);
BoxDecoration box(Color fill,[double r=12,Color? border])=>BoxDecoration(
  color:fill,borderRadius:BorderRadius.circular(r),border:border==null?null:Border.all(color:border));
Widget icon(IconData i,String tip,VoidCallback fn,[Color color=muted])=>IconButton(
  constraints:const BoxConstraints.tightFor(width:40,height:40),padding:EdgeInsets.zero,tooltip:tip,icon:Icon(i,size:20,color:color),onPressed:fn);
Widget sticker(int i,[double s=26])=>SizedBox.square(dimension:s,child:Stack(children:[
  Positioned(left:-(i%4)*s,top:-(i~/4)*s,width:4*s,height:4*s,
    child:Image.asset('dist/stickers.webp',filterQuality:FilterQuality.medium))
]));
Widget badge(Json ch,[double s=34])=>Container(width:s,height:s,
  decoration:box(hues[ch['color']].withOpacity(.105),s*.32),
  alignment:Alignment.center,child:sticker(marks[ch['mark']],s*.78));
Widget surface(Widget child,VoidCallback fn,{Color bg=Colors.white,double radius=12})=>Material(
  color:bg,borderRadius:BorderRadius.circular(radius),clipBehavior:Clip.antiAlias,
  child:InkWell(onTap:fn,child:child));

void main(){
  LicenseRegistry.addLicense(() async* {
    for(final family in ['Pretendard','GowunDodum']){
      final license=await rootBundle.loadString('fonts/OFL-$family.txt');
      yield LicenseEntryWithLineBreaks([family],license);
    }
  });
  runApp(MaterialApp(title:'블루다이어리',debugShowCheckedModeBanner:false,locale:const Locale('ko'),
    localizationsDelegates:GlobalMaterialLocalizations.delegates,supportedLocales:const [Locale('ko')],
    theme:diaryTheme(),
    home:const Home()));
}

class Home extends StatefulWidget {
  final bool preview;
  final Future<bool> Function(String)? onCreate;
  const Home({super.key,this.preview=false,this.onCreate});
  @override
  State<Home> createState()=>_HomeState();
}

class _HomeState extends State<Home> {
  final scaffold=GlobalKey<ScaffoldState>();
  final draft=TextEditingController();
  final focus=FocusNode();
  late Diary db;
  late Forecast forecast;
  Timer? timer,poll,debounce,noticeTimer;
  String? notice;
  bool noticeSuccess=false;
  AppLifecycleListener? lifecycle;
  DateTime? lastSeen;
  bool welcome=false,fetching=false;
  final tourStage=GlobalKey();
  final tourKeys=<String,GlobalKey>{};
  final tourItem=GlobalKey();
  late final DateTime tourDay;
  bool tourResult=false;
  int tourIndex=0;
  bool tourMenu=false,tourBusy=false;
  int edits=0;
  String cloudMessage='';
  bool ready=false,failed=false,writing=false,collapsed=false,reverse=false;
  DateTime day=today();
  String view='day',channel='life',reviewMode='week',query='',attachment='';
  Json get prefs=>db.prefs;
  bool get small=>MediaQuery.sizeOf(context).width<760;
  bool get planner=>view=='month'||view=='week';
  String get mode=>view=='review'?reviewMode:views.containsKey(view)?view:'day';
  DateTime get start=>mode=='week'?day.week(prefs['firstDay']):mode=='month'?day.first:day;
  DateTime get end=>mode=='week'?start.plus(6):mode=='month'?day.last:day;
  bool within(Json e)=> (e['day'] as String).compareTo(start.key)>=0 && (e['day'] as String).compareTo(end.key)<=0;
  bool get isChannel=>db.channels.any((c)=>c['id']==view);
  String get title=>views.containsKey(view)?'다이어리':isChannel?db.channel(view)['name']:nav[view]?.$2??'검색 결과';

  @override
  void initState(){super.initState();load();}
  @override
  void dispose(){timer?.cancel();poll?.cancel();debounce?.cancel();noticeTimer?.cancel();lifecycle?.dispose();draft.dispose();focus.dispose();super.dispose();}
  void update(VoidCallback fn){if(mounted)setState(fn);}
  Future<void> load()async{
    if(widget.preview){
      tourDay=day;
      db=exampleDiary(day);
      draft.text=_tourDraft;
      ready=true;
      sync(reset:true);
      return;
    }
    try{
      db=await Diary.load();
      if(!mounted)return;
      if(db.data['onboarded']!=true){update(()=>welcome=true);return;}
      openDiary();
    }catch(_){update((){failed=true;});}
  }
  Future<void> sync({bool reset=false})async{
    if(reset)forecast=Forecast(prefs['place']);
    if(!prefs['weather'])return;
    final current=forecast;
    await current.refresh(start,end);
    if(current==forecast)update((){});
  }
  void toast(String message,{bool success=false}){
    if(!mounted)return;
    if(welcome||!ready){
      ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(
        behavior:SnackBarBehavior.floating,backgroundColor:Colors.transparent,elevation:0,
        padding:EdgeInsets.zero,content:diaryNotice(message,success)));
      return;
    }
    noticeTimer?.cancel();
    update((){notice=message;noticeSuccess=success;});
    noticeTimer=Timer(Duration(milliseconds:success?2200:4500),()=>update(()=>notice=null));
  }

  Widget withNotice(Widget content)=>Stack(fit:StackFit.expand,children:[
    content,
    IgnorePointer(child:Align(alignment:Alignment.bottomCenter,child:Padding(
      padding:const EdgeInsets.only(bottom:10),
      child:AnimatedSwitcher(duration:const Duration(milliseconds:180),
        child:notice==null?const SizedBox.shrink():KeyedSubtree(key:ValueKey(notice),
          child:diaryNotice(notice!,noticeSuccess))))))
  ]);

  Future<bool> change(VoidCallback edit,{bool localOnly=false})async{
    if(widget.preview){
      update(edit);
      return true;
    }
    if(writing){toast('저장 중이에요. 잠시 후 다시 시도해 주세요.');return false;}
    writing=true;
    final before=db.encode();
    try{
      edit();
      if(!localOnly)db.track(Diary.restore(before));
      await db.save();
      edits++;
      if(!localOnly)schedulePush();
      update((){});
      return true;
    }catch(e){
      db=Diary.restore(before);
      update((){});
      toast(e.toString().contains('stale')?'다른 탭에서 기록이 바뀌었어요. 입력 내용을 복사한 뒤 새로고침해 주세요.':'저장하지 못했어요. 저장 공간과 권한을 확인해 주세요.');
      return false;
    }finally{writing=false;}
  }
  void go(String target,[DateTime? date]){
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    update((){
      view=target;
      if(date!=null)day=date;
      if(isChannel)channel=view;
    });
    sync();
  }
  void step(int n)=>go(view,mode=='month'?day.shift(n):day.plus(n*(mode=='week'?7:1)));

  @override
  Widget build(BuildContext context){
    if(welcome)return Landing(
      onTour:()=>Navigator.of(context).push(MaterialPageRoute<void>(
        builder:(_)=>Home(preview:true,onCreate:createDiary))),
      onRestore:()=>connectEmail(restoreOnly:true),
    );
    if(!ready)return Scaffold(body:Center(child:failed?Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('기록을 열지 못했어요. 저장 권한을 확인해 주세요.'),
      TextButton(onPressed:(){update(()=>failed=false);load();},child:const Text('다시 시도'))
    ]):const CircularProgressIndicator()));
    final wide=MediaQuery.sizeOf(context).width>=1100;
    final side=!small&&!collapsed;
    final panel=prefs['panel'] && (wide||(!side&&!small&&MediaQuery.sizeOf(context).width>=945));
    final page=CallbackShortcuts(bindings:widget.preview?const <ShortcutActivator,VoidCallback>{}:{
      const SingleActivator(LogicalKeyboardKey.keyK,control:true):search,
      const SingleActivator(LogicalKeyboardKey.keyK,meta:true):search
    },child:Focus(autofocus:true,child:Scaffold(key:scaffold,resizeToAvoidBottomInset:!widget.preview,
      drawer:small&&!widget.preview?Drawer(width:264,child:SafeArea(child:sidebar())):null,
      body:SafeArea(child:Row(children:[
        if(side)...[SizedBox(width:wide?236:205,child:tourChrome(sidebar())),const VerticalDivider(width:1,color:line)],
        Expanded(child:Column(children:[
          tourChrome(toolbar()),const Divider(),
          Expanded(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Expanded(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(
              constraints:const BoxConstraints(maxWidth:1060),child:Padding(
              padding:EdgeInsets.symmetric(horizontal:small?12:26),
              child:tourResult?resultPane():Column(children:[
                Expanded(child:withNotice(KeyedSubtree(key:ValueKey('$view-${day.key}-$query-$mode'),
                  child:planner?plan():timeline()))),
                if(view=='day'||view=='all'||isChannel)
                  if(!widget.preview||MediaQuery.sizeOf(context).height>495||tourIndex==0)
                    composer()
              ]))))),
            if(panel)...[const VerticalDivider(width:1,color:line),SizedBox(width:266,child:tourChrome(rightPanel()))]
          ]))
        ]))
      ])))));
    return widget.preview?tourPage(page):page;
  }

  Widget sidebar(){
    Widget item(String id,String label,Widget img){
      final selected=view==id||(id=='day'&&planner);
      final count=db.tasks.where((t)=>!t['done']).length;
      return Padding(padding:const EdgeInsets.only(bottom:3),child:tourTarget(id,surface(Padding(
        padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),child:Row(children:[
          img,gap(11),Expanded(child:Text(label,maxLines:1,overflow:TextOverflow.ellipsis,
            style:font(15,selected?blue:ink,selected?FontWeight.w700:FontWeight.w500))),
          if(id=='todos'&&count>0)Text('$count',style:font(13,blue))
        ])),()=>go(id),bg:selected?active:tint)));
    }
    final items=<Widget>[
      for(final n in nav.entries)item(n.key,n.value.$2,sticker(n.value.$1,27)),
      gap(13),const Divider(),gap(6),
      Row(children:[gap(12),Text('채널',style:font(13,muted)),const Spacer(),icon(Icons.add,'새 채널',newChannel)]),
      for(final c in db.channels)item(c['id'],c['name'],badge(c,27))
    ];
    return ColoredBox(color:tint,child:Padding(padding:const EdgeInsets.symmetric(horizontal:14),
      child:Column(children:[
        SizedBox(height:82,child:Row(children:[gap(4),Image.asset('dist/palm-diary.webp',width:45),
          gap(6),Text('블루다이어리',style:font(21,ink,FontWeight.w800))])),
        surface(Container(decoration:box(Colors.transparent,12,line),padding:const EdgeInsets.all(11),child:Row(
          children:[const Icon(Icons.search,size:19,color:muted),gap(7),Text('기록 검색',style:font(14,muted)),
            const Spacer(),if(!small)Text('Ctrl K',style:font(12,muted))])),search),
        gap(16),Expanded(child:widget.preview?SingleChildScrollView(child:Column(children:items))
          :ListView(padding:EdgeInsets.zero,children:items)),const Divider(),ListTile(contentPadding:const EdgeInsets.symmetric(horizontal:6,vertical:6),
          leading:sticker(14,35),title:Text(db.data['name'],maxLines:1,overflow:TextOverflow.ellipsis,style:font(14)),
          trailing:const Icon(Icons.settings_outlined,color:muted,size:19),onTap:settings)
      ])));
  }

  Widget toolbar(){
    final tiny=MediaQuery.sizeOf(context).width<400;
    final simple=MediaQuery.sizeOf(context).width<960;
    return Padding(padding:EdgeInsets.symmetric(horizontal:small?3:14),child:SizedBox(height:small?56:66,child:Row(children:[
      tourTarget('menu',icon(small?Icons.menu_rounded:Icons.view_sidebar_outlined,'메뉴',(){
        if(small){scaffold.currentState!.openDrawer();}else{update(()=>collapsed=!collapsed);}
      })),
      if(!simple || !views.containsKey(view))...[
        gap(7),ConstrainedBox(constraints:BoxConstraints(maxWidth:small?100:230),
          child:Text(title,style:font(19,ink,FontWeight.w800),maxLines:1,overflow:TextOverflow.ellipsis)),
        gap(small?3:18)
      ],
      if(views.containsKey(view))Container(padding:const EdgeInsets.all(3),decoration:box(tint),child:Row(children:[
        for(final v in views.entries)tourTarget(v.key,surface(Padding(padding:EdgeInsets.symmetric(horizontal:tiny?5:small?7:12,vertical:7),
          child:Row(children:[if(!simple)...[sticker(views.keys.toList().indexOf(v.key)+1,21),gap(5)],
            Text(v.value,style:font(small?13:14,view==v.key?blue:muted))])),
            ()=>go(v.key),bg:view==v.key?Colors.white:tint,radius:9))
      ])),
      const Spacer(),
      if(views.containsKey(view)||view=='review')...[
        icon(Icons.chevron_left,'이전',()=>step(-1)),
        if(!tiny)TextButton(style:TextButton.styleFrom(minimumSize:const Size(38,36),padding:const EdgeInsets.all(4)),
          onPressed:()=>go(view,today()),child:Text(mode=='week'?'이번 주':mode=='month'?'이번 달':'오늘',style:font(13))),
        icon(Icons.chevron_right,'다음',()=>step(1))
      ],
      if(!widget.preview&&!simple)icon(Icons.help_outline_rounded,'기능 둘러보기',replayTour),
      tourTarget('settings',icon(Icons.settings_outlined,'설정',settings,ink))
    ])));
  }
}
