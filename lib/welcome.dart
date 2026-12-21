part of 'main.dart';

// Each tour gets an isolated set of examples. It never opens the device store.
Diary exampleDiary(DateTime day) {
  final sample = Diary.blank();
  sample.data['name'] = '예시 다이어리';
  const examples = [
    (0,'life','07:30','아침 햇살이 좋아서 창가에 앉아 커피 한 잔. ☕\n오늘은 조금 더 여유롭게 시작해 보기.'),
    (0,'ideas','08:20','산책하면서 떠오른 생각! 매일 찍은 사진으로 작은 포토북을 만들어 볼까? #포토북'),
    (0,'work','09:05','오늘 집중할 일 세 가지를 정리했다. 하나씩 끝내 보자.'),
    (1,'move','18:30','강변을 따라 가볍게 30분 걷기. #산책'),
    (2,'thanks','20:15','먼저 안부를 물어 준 친구에게 고마운 하루.'),
    (3,'life','16:10','동네 책방에서 여행 에세이를 골랐다. #독서'),
    (5,'ideas','11:30','다음 여행에는 필름 카메라를 챙기자. #여행'),
    (7,'work','17:10','다음 프로젝트에 쓸 자료를 모아 뒀다.'),
    (9,'move','08:45','아침 스트레칭을 시작했다.'),
    (12,'life','19:20','저녁 하늘이 온통 분홍빛이었다. #산책'),
    (15,'thanks','21:15','따뜻한 차 한 잔을 건네준 동료에게 고마웠다.')
  ];
  for (final item in examples) {
    sample.entries.add({
      'id':'demo_${item.$1}_${item.$2}', 'day':day.plus(-item.$1).key,
      'ch':item.$2, 'time':item.$3, 'text':item.$4, 'replies':<Json>[],
      'saved':item.$1==1,
      if (item.$3=='07:30') 'photo':'morning.webp',
    });
  }
  const todos=['아침 스트레칭','주간 계획 정리하기','책 30분 읽기','저녁 산책하기'];
  for (int i=0;i<todos.length;i++) {
    sample.tasks.add({'id':'sample$i','text':todos[i],'day':day.key,'done':i==0});
  }
  sample.info[day.key]=<String,dynamic>{'mood':0};
  sample.info[day.plus(-2).key]=<String,dynamic>{'mood':2};
  return sample;
}

const _dialogFill=Color(0xeaf8fcff);
const _dialogShape=RoundedRectangleBorder(
  borderRadius:BorderRadius.all(Radius.circular(22)),
  side:BorderSide(color:Color(0x802478ed)));
const _tourDraft='오늘도 한 걸음씩 🌿';
typedef _Step = ({String screen,String target,String title,String hint});
const _steps=<_Step>[
  (screen:'day',target:'send',title:'첫 기록을 남겨 볼까요?',hint:'기록하기를 눌러 준비된 글을 올려 보세요. 연습한 내용은 내 다이어리에 남지 않아요.'),
  (screen:'day',target:'bookmark',title:'다시 읽고 싶은 글',hint:'방금 쓴 글의 책갈피를 눌러 보세요. 북마크에 모아 두면 언제든 다시 찾을 수 있어요.'),
  (screen:'day',target:'week',title:'한 주를 한눈에',hint:'책갈피가 파랗게 바뀌었어요. 이제 주간을 눌러 요일별 기록과 할 일을 확인해 보세요.'),
  (screen:'week',target:'month',title:'한 달의 사진과 기분',hint:'월간을 눌러 보세요. 기록한 날마다 사진이나 채널 아이콘이 달력에 표시돼요.'),
  (screen:'month',target:'date',title:'달력에서 하루 열기',hint:'오늘 날짜를 눌러 일기로 돌아가 보세요.'),
  (screen:'day',target:'saved',title:'저장한 글 찾기',hint:'북마크를 눌러 방금 저장한 글을 찾아보세요.'),
  (screen:'saved',target:'todos',title:'오늘 할 일 확인하기',hint:'할 일을 눌러 목록을 열어 보세요. 메뉴 옆 숫자는 아직 마치지 않은 일의 개수예요.'),
  (screen:'todos',target:'check',title:'끝낸 일에 체크하기',hint:'‘주간 계획 정리하기’ 앞의 네모를 누르면 남은 할 일이 하나 줄어요.'),
  (screen:'todos',target:'review',title:'이번 주 돌아보기',hint:'돌아보기를 눌러 기분과 완료한 일, 채널별로 모은 기록을 확인해 보세요.'),
  (screen:'review',target:'settings',title:'내 다이어리 설정하기',hint:'톱니바퀴를 눌러 이메일 동기화, 한 주의 시작 요일과 날씨 위치 설정을 살펴보세요.'),
  (screen:'review',target:'done',title:'연습을 마쳤어요',hint:'이름을 정하면 빈 다이어리가 열려요.'),
];


extension Tour on _HomeState {
  Future<void> replayTour() async {
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder:(_)=>const Home(preview:true),
    ));
    if(mounted)schedulePush();
  }

  Future<void> finishTour() async {
    final create=widget.onCreate;
    if(create==null){Navigator.of(context).pop();return;}
    String name='';
    final chosen=await showDialog<String>(context:context,barrierColor:Colors.transparent,builder:(ctx)=>StatefulBuilder(
      builder:(_,set){
        void submit(){if(name.trim().isNotEmpty)Navigator.pop(ctx,name.trim());}
        return AlertDialog(scrollable:true,backgroundColor:_dialogFill,shape:_dialogShape,
          elevation:12,shadowColor:const Color(0x55214470),insetPadding:const EdgeInsets.all(18),
          title:Row(children:[sticker(14,36),gap(10),Expanded(child:Text('다이어리 이름을 지어 주세요',style:font(19)))]),
          content:SizedBox(width:370,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('예시 글과 할 일은 사라지고 빈 다이어리로 시작해요.',style:font(14,muted)),
            gap(20),TextFormField(autofocus:true,maxLength:30,onChanged:(v)=>set(()=>name=v),
              textInputAction:TextInputAction.done,onFieldSubmitted:(_)=>submit(),
              decoration:const InputDecoration(labelText:'다이어리 이름',hintText:'나의 하루'))
          ])),
          actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('더 둘러보기')),
            FilledButton(onPressed:name.trim().isEmpty?null:submit,child:const Text('만들기'))]);
      }));
    if(chosen==null||!mounted||writing)return;
    update(()=>writing=true);
    final ok=await create(chosen);
    if(!mounted)return;
    if(ok){Navigator.of(context).pop();}else{update(()=>writing=false);}
  }

  _Step get currentStep=>_steps[tourIndex];
  bool get needsDrawer=>small&&nav.containsKey(currentStep.target);
  bool get openMenuStep=>needsDrawer&&!tourMenu;
  String get targetId=>openMenuStep?'menu':currentStep.target;

  GlobalKey get tourAnchor=>tourKeys.putIfAbsent(targetId,()=>GlobalKey());

  Widget tourTarget(String id,Widget child){
    if(!widget.preview||id.isEmpty||id!=targetId)return child;
    return KeyedSubtree(key:tourAnchor,child:child);
  }

  Future<void> activateTarget()async{
    if(tourBusy||writing)return;
    if(openMenuStep){update(()=>tourMenu=true);return;}
    tourBusy=true;
    try{
      switch(currentStep.target){
        case 'send': await send();
        case 'bookmark': await toggleBookmark(db.entries.firstWhere((e)=>e['id']=='tour-entry'));
        case 'date': go('day',day);
        case 'check': await toggleTask(db.tasks.firstWhere((t)=>t['id']=='sample1'));
        case 'settings': await previewSettings();
        case 'done': return;
        default: go(currentStep.target);
      }
      update((){tourMenu=false;tourIndex++;});
    }finally{tourBusy=false;}
  }

  void previousStep(){
    if(tourBusy||writing)return;
    if(needsDrawer&&tourMenu){update(()=>tourMenu=false);return;}
    if(tourIndex==0)return;
    // Undo example edits so the highlighted action can be repeated.
    update((){
      tourIndex--;
      tourMenu=false;
      switch(currentStep.target){
        case 'send':
          db.entries.removeWhere((e)=>e['id']=='tour-entry');
          draft.text=_tourDraft;
        case 'bookmark': db.entries.firstWhere((e)=>e['id']=='tour-entry')['saved']=false;
        case 'check': db.tasks.firstWhere((t)=>t['id']=='sample1')['done']=false;
      }
    });
    go(currentStep.screen);
  }

  Widget tourPage(Widget page){
    final target=targetId;
    final done=target=='done';
    final replay=widget.onCreate==null;
    final menuTitle=switch(view){
      'saved'=>'북마크에 글이 모였어요',
      'todos'=>'할 일을 하나 마쳤어요',
      _=>'메뉴 열기',
    };
    final message=openMenuStep?'왼쪽 위 메뉴를 눌러 ${nav[currentStep.target]!.$2} 항목을 찾아보세요.'
      :done&&replay?'원래 다이어리에는 연습한 내용이 남지 않아요.':currentStep.hint;
    return Material(child:Stack(key:tourStage,fit:StackFit.expand,children:[
      ExcludeSemantics(child:ExcludeFocus(child:IgnorePointer(child:page))),
      if(needsDrawer&&tourMenu)...[
        Align(alignment:Alignment.centerLeft,child:ExcludeSemantics(child:ExcludeFocus(child:IgnorePointer(
          child:Drawer(width:min(264.0,MediaQuery.sizeOf(context).width*.82),child:SafeArea(child:sidebar()))))))
      ],
      if(ModalRoute.isCurrentOf(context)!=false)_Spotlight(key:ValueKey('$tourIndex-$target'),stage:tourStage,anchor:tourAnchor,
        index:tourIndex,done:done,replay:replay,busy:writing,
        menu:openMenuStep,title:openMenuStep?menuTitle:currentStep.title,message:message,
        onTap:activateTarget,onBack:previousStep,onFinish:finishTour,
        onExit:()=>Navigator.of(context).pop())
    ]));
  }


  Future<void> previewSettings()async{
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    await showDialog<void>(context:context,barrierColor:Colors.transparent,builder:(ctx)=>AlertDialog(
      scrollable:true,backgroundColor:_dialogFill,shape:_dialogShape,
      elevation:12,shadowColor:const Color(0x55214470),
      title:Text('설정 둘러보기',style:font(20)),
      content:SizedBox(width:390,child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final item in const [
          (Icons.cloud_done_outlined,'백업 및 동기화','같은 이메일을 인증하면 기기별 기록이 합쳐져요. 같은 글은 가장 최근에 수정한 내용이 남아요.'),
          (Icons.calendar_month_outlined,'시작 화면과 요일','처음 열 화면과 한 주의 시작 요일을 선택해요.'),
          (Icons.wb_sunny_outlined,'날씨 위치','기본 위치는 서울이에요. 다른 지역을 검색하거나 자동 조회를 끌 수 있어요.'),
          (Icons.file_download_outlined,'JSON 백업','일기와 사진을 파일로 내려받거나 백업을 복원해요.')
        ])ListTile(contentPadding:EdgeInsets.zero,leading:Icon(item.$1,color:blue),
          title:Text(item.$2,style:font(15)),subtitle:Text(item.$3,style:font(13,muted)))
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('닫기'))]));
  }
}

class _Spotlight extends StatefulWidget {
  final GlobalKey stage,anchor;
  final int index;
  final String title,message;
  final bool replay,done,busy,menu;
  final VoidCallback onTap,onBack,onFinish,onExit;

  const _Spotlight({super.key,required this.stage,required this.anchor,required this.index,
    required this.title,required this.message,required this.replay,required this.done,
    required this.busy,required this.menu,required this.onTap,required this.onBack,required this.onFinish,required this.onExit});
  @override
  State<_Spotlight> createState()=>_SpotlightState();
}

class _SpotlightState extends State<_Spotlight> {
  Rect? target;
  bool scheduled=false;
  int attempts=0;

  // Read actual button bounds after layout, including scroll and safe-area offsets.
  void measure(){
    if(scheduled||widget.done)return;
    scheduled=true;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted)return;
      scheduled=false;
      final ctx=widget.anchor.currentContext;
      final stage=widget.stage.currentContext?.findRenderObject();
      final control=ctx?.findRenderObject();
      if(stage is! RenderBox||control is! RenderBox||!control.attached||!control.hasSize){
        if(attempts<3)setState(()=>attempts++);
        return;
      }
      final scrollable=Scrollable.maybeOf(ctx!);
      if(scrollable!=null){
        final offset=scrollable.position.pixels;
        scrollable.position.ensureVisible(control,alignment:.45);
        if((offset-scrollable.position.pixels).abs()>.5){
          setState(()=>target=null);
          return;
        }
      }
      final rect=(control.localToGlobal(Offset.zero,ancestor:stage)&control.size)
        .inflate(5).intersect(Offset.zero&stage.size);
      if(rect!=target)setState(()=>target=rect);
    });
  }

  @override
  Widget build(BuildContext context){
    final padding=MediaQuery.paddingOf(context);
    return LayoutBuilder(builder:(_,constraints){
      measure();
      final rect=target;
      return Stack(fit:StackFit.expand,children:[
        const ModalBarrier(dismissible:false,color:Colors.transparent),
        if(rect!=null)Positioned.fromRect(rect:rect,child:Semantics(
          button:true,label:widget.title,hint:widget.message,child:CustomPaint(
            painter:const _TargetFrame(),
            child:Material(type:MaterialType.transparency,child:InkWell(autofocus:true,
              focusColor:const Color(0x100076ff),borderRadius:BorderRadius.circular(13),onTap:widget.onTap))))),
        if(rect!=null||widget.done||attempts>=3)
          CustomSingleChildLayout(delegate:_HintPosition(rect,padding,widget.menu),child:card(rect==null))
      ]);
    });
  }

  Widget card(bool missing){
    final last=widget.done;
    final exitLabel=widget.replay?'끝내기':'처음으로';
    final total=_steps.length-1;
    final secondary=TextButton.styleFrom(foregroundColor:muted,
      padding:const EdgeInsets.symmetric(horizontal:7),minimumSize:const Size(42,38),
      tapTargetSize:MaterialTapTargetSize.shrinkWrap);
    final radius=BorderRadius.circular(19);
    // Limit the blur to the hint. The rest of the diary stays at full brightness.
    return DecoratedBox(decoration:BoxDecoration(borderRadius:radius,boxShadow:const [
        BoxShadow(color:Color(0x3823477f),blurRadius:22,blurStyle:BlurStyle.outer)
      ]),child:ClipRRect(borderRadius:radius,child:BackdropFilter(
        filter:ImageFilter.blur(sigmaX:5,sigmaY:5),
        child:Material(color:const Color(0xcceef7ff),shape:RoundedRectangleBorder(
          borderRadius:radius,side:const BorderSide(color:Color(0x882478ed))),
          child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(18,17,18,12),
        child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(!last)...[
            Row(children:[
              Expanded(child:Row(children:[for(int i=0;i<total;i++)Expanded(child:Container(
                height:4,margin:const EdgeInsets.only(right:4),decoration:box(i<=widget.index?blue:line,4)))])),
              gap(9),Text('${widget.index+1} / $total',style:font(12,blue,FontWeight.w700))
            ]),gap(11)
          ]else ...[Align(child:sticker(14,46)),gap(12)],
          Semantics(liveRegion:true,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(widget.title,textAlign:last?TextAlign.center:TextAlign.left,style:font(18,ink,FontWeight.w800)),
            gap(5),Text(widget.message,textAlign:last?TextAlign.center:TextAlign.left,
              style:font(14,const Color(0xff485f7c),FontWeight.w500).copyWith(height:1.5))
          ])),
          gap(12),
          if(last)FilledButton(onPressed:widget.busy?null:widget.onFinish,
            child:Text(widget.replay?'내 다이어리로 돌아가기':'시작하기')),
          Wrap(alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,children:[
            if(widget.index>0)TextButton(style:secondary,onPressed:widget.busy?null:widget.onBack,child:const Text('이전'))
            else if(!widget.replay)TextButton(style:secondary,onPressed:widget.onExit,child:Text(exitLabel))
            else Text('강조된 곳을 눌러 주세요',style:font(12,blue)),
            if(missing&&!last)TextButton(onPressed:widget.onTap,child:const Text('계속하기'))
            else if(!last&&!widget.replay)TextButton(onPressed:widget.busy?null:widget.onFinish,child:const Text('건너뛰기'))
            else if(!last||!widget.replay)TextButton(style:secondary,onPressed:widget.busy?null:widget.onExit,child:Text(exitLabel))
          ])
        ]))))));
  }
}

class _HintPosition extends SingleChildLayoutDelegate {
  final Rect? target;
  final EdgeInsets padding;
  final bool menu;
  const _HintPosition(this.target,this.padding,this.menu);

  Rect available(Size size){
    final bounds=padding.deflateRect(Offset.zero&size).deflate(12);
    final r=target;
    if(r==null)return bounds;
    final above=Rect.fromLTRB(bounds.left,bounds.top,bounds.right,r.top-16);
    final below=Rect.fromLTRB(bounds.left,r.bottom+16,bounds.right,bounds.bottom);
    final left=Rect.fromLTRB(bounds.left,bounds.top,r.left-16,bounds.bottom);
    final right=Rect.fromLTRB(r.right+16,bounds.top,bounds.right,bounds.bottom);
    // Leave the first saved entry or checked task visible under the mobile toolbar.
    if(menu&&below.height>=465)return Rect.fromLTRB(below.left,below.top+215,below.right,below.bottom);
    if(r.width>125&&right.width>=310)return right;
    if(below.height>=225)return below;
    if(above.height>=225)return above;
    if(right.width>=285)return right;
    if(left.width>=285)return left;
    return above.height>below.height?above:below;
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints){
    final area=available(constraints.biggest);
    return BoxConstraints.tightFor(width:min(318.0,max(0.0,area.width)))
      .copyWith(maxHeight:max(0.0,area.height));
  }

  @override
  Offset getPositionForChild(Size size,Size childSize){
    final area=available(size);
    final r=target;
    final center=r?.center??area.center;
    final x=r!=null&&area.left>r.right?area.left:r!=null&&area.right<r.left?area.right-childSize.width:center.dx-childSize.width/2;
    final y=r!=null&&area.top>r.bottom?area.top:r!=null&&area.bottom<r.top?area.bottom-childSize.height:center.dy-childSize.height/2;
    return Offset(x.clamp(area.left,max(area.left,area.right-childSize.width)).toDouble(),
      y.clamp(area.top,max(area.top,area.bottom-childSize.height)).toDouble());
  }
  @override
  bool shouldRelayout(_HintPosition old)=>target!=old.target||padding!=old.padding||menu!=old.menu;
}


// Keep the halo outside the control so its own text and icon stay legible.
class _TargetFrame extends CustomPainter {
  const _TargetFrame();

  @override
  void paint(Canvas canvas,Size size){
    final frame=RRect.fromRectAndRadius(Offset.zero&size,const Radius.circular(13));
    canvas.drawRRect(frame,Paint()..color=const Color(0x242d99ff));
    final edge=Paint()..style=PaintingStyle.stroke;
    canvas.drawRRect(frame.inflate(4),edge..strokeWidth=5..color=const Color(0x452585ff));
    canvas.drawRRect(frame.inflate(1.5),edge..strokeWidth=2..color=const Color(0xccffffff));
    canvas.drawRRect(frame,edge..strokeWidth=2.5..color=const Color(0xed126df1));
  }

  @override
  bool shouldRepaint(_TargetFrame old)=>false;
}
