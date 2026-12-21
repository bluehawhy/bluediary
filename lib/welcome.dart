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

const _tourDraft='오늘도 한 걸음씩 🌿';
typedef _Step = ({String screen,String target,String title,String hint});
const _steps=<_Step>[
  (screen:'day',target:'send',title:'첫 기록을 남겨 볼까요?',hint:'기록하기를 눌러 준비된 글을 올려 보세요. 연습한 내용은 내 다이어리에 남지 않아요.'),
  (screen:'day',target:'bookmark',title:'다시 읽고 싶은 글',hint:'방금 쓴 글의 책갈피를 눌러 보세요. 북마크에 모아 두면 언제든 다시 찾을 수 있어요.'),
  (screen:'day',target:'week',title:'한 주를 한눈에',hint:'주간을 눌러 이번 주에 글을 남긴 날을 찾아보세요.'),
  (screen:'week',target:'month',title:'한 달의 사진과 기분',hint:'월간을 눌러 보세요. 기록한 날마다 사진이나 채널 아이콘이 달력에 표시돼요.'),
  (screen:'month',target:'date',title:'달력에서 하루 열기',hint:'오늘 날짜를 눌러 일기로 돌아가 보세요.'),
  (screen:'day',target:'saved',title:'저장한 글 찾기',hint:'북마크를 눌러 방금 저장한 글을 찾아보세요.'),
  (screen:'saved',target:'todos',title:'오늘 할 일 확인하기',hint:'할 일을 눌러 오늘 끝낸 일과 남은 일을 확인해 보세요.'),
  (screen:'todos',target:'check',title:'끝낸 일에 체크하기',hint:'‘주간 계획 정리하기’ 앞의 네모를 눌러 보세요. 위쪽의 남은 할 일과 진행률이 어떻게 바뀔까요?'),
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
    final chosen=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(
      builder:(_,set){
        void submit(){if(name.trim().isNotEmpty)Navigator.pop(ctx,name.trim());}
        return AlertDialog(scrollable:true,insetPadding:const EdgeInsets.all(18),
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
    if(!widget.preview||tourResult||id.isEmpty||id!=targetId)return child;
    return KeyedSubtree(key:tourAnchor,child:child);
  }

  bool get exploringDay=>tourResult&&view=='day'&&
    const {'week','month','saved','review'}.contains(currentStep.target);

  Future<void> activateTarget()async{
    if(tourBusy||writing||tourResult)return;
    if(openMenuStep){update(()=>tourMenu=true);return;}
    tourBusy=true;
    try{
      switch(currentStep.target){
        case 'send': await send();
        case 'bookmark': await toggleBookmark(db.entries.firstWhere((e)=>e['id']=='tour-entry'));
        case 'date': go('day',tourDay);
        case 'check': await toggleTask(db.tasks.firstWhere((t)=>t['id']=='sample1'));
        case 'settings':
          // The settings preview is itself the result. Only its Next button advances.
          if(await previewSettings()&&mounted)nextStep();
          return;
        case 'done': return;
        default: go(currentStep.target);
      }
      if(!mounted)return;
      update((){tourMenu=false;tourResult=true;});
      // Reveal the changed item once, then leave the scroll position under user control.
      WidgetsBinding.instance.addPostFrameCallback((_){
        if(!mounted||!tourResult)return;
        final item=tourItem.currentContext;
        if(item!=null)Scrollable.ensureVisible(item,alignmentPolicy:ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });
    }finally{tourBusy=false;}
  }

  void nextStep(){
    if(writing||tourIndex>=_steps.length-1)return;
    update((){
      tourIndex++;
      tourMenu=false;
      tourResult=false;
      reviewMode='week';
    });
    if(view!=currentStep.screen||day!=tourDay)go(currentStep.screen,tourDay);
  }

  void previousStep(){
    if(tourBusy||writing)return;
    if(!tourResult&&needsDrawer&&tourMenu){update(()=>tourMenu=false);return;}
    if(!tourResult&&tourIndex==0)return;
    // A replay always starts with the same example, even after exploring other dates.
    update((){
      if(!tourResult)tourIndex--;
      tourResult=false;
      tourMenu=false;
      reviewMode='week';
      switch(currentStep.target){
        case 'send':
          db.entries.removeWhere((e)=>e['id']=='tour-entry');
          draft.text=_tourDraft;
        case 'bookmark': db.entries.firstWhere((e)=>e['id']=='tour-entry')['saved']=false;
        case 'check': db.tasks.firstWhere((t)=>t['id']=='sample1')['done']=false;
      }
    });
    go(currentStep.screen,tourDay);
  }

  // Block unrelated controls, not the ListView that contains them.
  Widget tourStatic(Widget child)=>tourResult?ExcludeFocus(child:IgnorePointer(child:child)):child;

  Widget tourChrome(Widget child){
    if(!tourResult)return child;
    return ExcludeSemantics(child:tourStatic(DecoratedBox(position:DecorationPosition.foreground,
      decoration:const BoxDecoration(color:Color(0x9410223e)),child:child)));
  }

  Widget tourRow(Widget child,{bool highlight=false}){
    if(!tourResult)return child;
    final row=tourStatic(child);
    if(!highlight||exploringDay)return row;
    return Container(key:tourItem,padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
      decoration:box(const Color(0xffeaf4ff),14,const Color(0xff8cbfff)),child:row);
  }

  (String,String) get resultText{
    if(exploringDay){
      final n=db.onDay(day).length;
      return ('${day.label}의 기록',n==0?'이날은 기록이 없어요. 목록으로 돌아가 사진이나 글이 있는 날도 열어 보세요.'
        :'이날 남긴 글 $n개가 시간순으로 보여요. 목록으로 돌아가 다른 날도 열어 보세요.');
    }
    final count=db.onDay(tourDay).length;
    final remaining=db.tasks.where((t)=>!t['done']).length;
    final saved=db.entries.where((e)=>e['saved']==true).length;
    return switch(currentStep.target){
      'send'=>('오늘 기록이 ${count-1}개에서 $count개로 늘었어요',
        '일상 채널에 “$_tourDraft”이라는 글이 올라왔어요. 아래로 스크롤해 같은 날 남긴 글과 사진도 살펴보세요.'),
      'bookmark'=>('책갈피가 파란색으로 바뀌었어요',
        '이 글은 오늘의 일기에 그대로 남고 북마크에도 보여요. 나중에 책갈피를 다시 누르면 북마크에서만 빠져요.'),
      'week'=>('한 줄이 하루예요',
        '요일마다 첫 기록과 할 일 진행률을 볼 수 있어요. 목록을 스크롤하고 원하는 요일을 눌러 그날의 일기를 열어 보세요.'),
      'month'=>('사진으로 그날을 찾을 수 있어요',
        '사진이 있는 날은 달력에 사진이, 글만 있는 날은 채널 아이콘이 보여요. 달력을 스크롤하고 날짜를 눌러 보세요.'),
      'date'=>('${day.month}월 ${day.day}일의 일기가 열렸어요',
        '달력 한 칸에 모여 있던 기록 $count개를 시간순으로 볼 수 있어요. 아까 책갈피를 꽂은 글도 여기 있어요.'),
      'saved'=>('북마크에서 $saved개의 글을 찾았어요',
        '아까 표시한 글과 다른 날 저장한 글이 함께 보여요. 날짜를 누르면 그날의 다른 기록까지 볼 수 있어요.'),
      'todos'=>('아직 할 일이 $remaining개 남았어요',
        '완료한 일에는 취소선이 그어져요. 맨 위 숫자는 체크하지 않은 항목만 세고, 파란 막대는 완료한 비율을 보여 줘요.'),
      'check'=>('남은 할 일이 ${remaining+1}개에서 $remaining개로 줄었어요',
        '‘주간 계획 정리하기’에 취소선이 생겼어요. 위쪽 진행률도 함께 올라갔어요.'),
      'review'=>('${views[reviewMode]} 기록을 모아 봤어요',
        '완료한 일과 북마크 수, 기분과 채널별 글을 한곳에서 볼 수 있어요. 일간·주간·월간을 바꿔 비교해 보세요.'),
      _=>throw StateError('Unexpected tutorial result'),
    };
  }

  Widget resultPane(){
    final (heading,detail)=resultText;
    final source=currentStep.target;
    final backLabel=switch(source){
      'week'=>'주간으로','month'=>'달력으로','saved'=>'북마크로',_=>'돌아보기로',
    };
    final compact=MediaQuery.sizeOf(context).height<525;
    final content=KeyedSubtree(
      key:PageStorageKey('tour-$source-$view-${day.key}-$mode'),
      child:planner?plan():timeline());
    return LayoutBuilder(builder:(_,bounds){
      final tight=bounds.maxWidth<510;
      final actions=Row(mainAxisSize:MainAxisSize.min,children:[
        TextButton(onPressed:exploringDay?()=>go(source,tourDay):previousStep,
          style:TextButton.styleFrom(foregroundColor:ink,minimumSize:const Size(0,40)),
          child:Text(exploringDay?backLabel:'다시 해보기')),
        gap(6),FilledButton(onPressed:nextStep,
          style:FilledButton.styleFrom(minimumSize:const Size(85,42),padding:const EdgeInsets.symmetric(horizontal:16)),
          child:const Row(mainAxisSize:MainAxisSize.min,children:[Text('다음'),Icon(Icons.chevron_right,size:19)]))
      ]);
      final copy=Semantics(liveRegion:true,child:Column(crossAxisAlignment:CrossAxisAlignment.start,
        mainAxisSize:MainAxisSize.min,children:[
          Row(children:[
            const Icon(Icons.check_circle_rounded,size:19,color:blue),gap(6),
            Expanded(child:Text(heading,style:font(tight?15:17,ink,FontWeight.w800))),
            gap(5),Text('${tourIndex+1} / ${_steps.length-1}',style:font(12,blue))
          ]),
          gap(5),Text(detail,style:font(tight?13:14,const Color(0xff405777),FontWeight.w500).copyWith(height:1.45))
        ]));
      return Column(children:[
        gap(compact?4:10),
        Expanded(child:Container(
          decoration:box(Colors.white,16,const Color(0xff6ca9fc)),clipBehavior:Clip.antiAlias,
          padding:const EdgeInsets.symmetric(horizontal:9),child:content)),
        gap(compact?4:10),
        Container(decoration:box(const Color(0xfff4f9ff),16,const Color(0xffc7defb)),
          padding:EdgeInsets.symmetric(horizontal:tight?12:16,vertical:compact?5:11),
          constraints:BoxConstraints(maxHeight:bounds.maxHeight*(compact ? .50 : .44)),
          child:tight?Column(mainAxisSize:MainAxisSize.min,children:[
              Flexible(child:SingleChildScrollView(child:copy)),gap(4),
              Align(alignment:Alignment.centerRight,child:actions)
            ]):Row(children:[
              Expanded(child:SingleChildScrollView(child:copy)),gap(16),actions
            ])),
        gap(compact?4:12)
      ]);
    });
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
      ExcludeSemantics(excluding:!tourResult,child:ExcludeFocus(excluding:!tourResult,
        child:IgnorePointer(ignoring:!tourResult,child:page))),
      if(needsDrawer&&tourMenu)...[
        const ColoredBox(color:Color(0x550e203a)),
        Align(alignment:Alignment.centerLeft,child:ExcludeSemantics(child:ExcludeFocus(child:IgnorePointer(
          child:Drawer(width:min(264.0,MediaQuery.sizeOf(context).width*.82),child:SafeArea(child:sidebar()))))))
      ],
      if(!tourResult)_Spotlight(key:ValueKey('$tourIndex-$target'),stage:tourStage,anchor:tourAnchor,
        index:tourIndex,done:done,replay:replay,busy:writing,
        menu:openMenuStep,title:openMenuStep?menuTitle:currentStep.title,message:message,
        onTap:activateTarget,onBack:previousStep,onFinish:finishTour,
        onExit:()=>Navigator.of(context).pop())
    ]));
  }


  Future<bool> previewSettings()async{
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    return await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,
      title:Text('설정 둘러보기',style:font(20)),
      content:SizedBox(width:390,child:Column(mainAxisSize:MainAxisSize.min,children:[
        for(final item in const [
          (Icons.cloud_done_outlined,'백업 및 동기화','같은 이메일을 인증하면 기기별 기록이 합쳐져요. 같은 글은 가장 최근에 수정한 내용이 남아요.'),
          (Icons.calendar_month_outlined,'시작 화면과 요일','처음 열 화면과 한 주의 시작 요일을 선택해요.'),
          (Icons.wb_sunny_outlined,'날씨 위치','기본 위치는 서울이에요. 다른 지역을 검색하거나 자동 조회를 끌 수 있어요.'),
          (Icons.file_download_outlined,'JSON 백업','일기와 사진을 파일로 내려받거나 백업을 복원해요.')
        ])ListTile(contentPadding:EdgeInsets.zero,leading:Icon(item.$1,color:blue),
          title:Text(item.$2,style:font(15)),subtitle:Text(item.$3,style:font(13,muted)))
      ])),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('다시 해보기')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('다음'))
      ]))??false;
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
        IgnorePointer(child:CustomPaint(painter:_SpotlightPaint(rect))),
        if(rect!=null)Positioned.fromRect(rect:rect,child:Semantics(
          button:true,label:widget.title,hint:widget.message,child:Material(
            type:MaterialType.transparency,child:InkWell(autofocus:true,
              borderRadius:BorderRadius.circular(13),onTap:widget.onTap)))),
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
    return Material(color:Colors.white,elevation:10,shadowColor:const Color(0x660d264a),
      borderRadius:BorderRadius.circular(19),clipBehavior:Clip.antiAlias,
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
        ])));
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

class _SpotlightPaint extends CustomPainter {
  final Rect? target;
  const _SpotlightPaint(this.target);

  @override
  void paint(Canvas canvas,Size size){
    final mask=Path()..fillType=PathFillType.evenOdd..addRect(Offset.zero&size);
    final r=target;
    final hole=r==null?null:RRect.fromRectAndRadius(r,const Radius.circular(13));
    if(hole!=null)mask.addRRect(hole);
    canvas.drawPath(mask,Paint()..color=const Color(0x9410223e));
    if(hole==null)return;
    canvas.drawRRect(hole,Paint()..color=const Color(0x262a91ff));
    final edge=Paint()..style=PaintingStyle.stroke;
    canvas.drawRRect(hole.inflate(4),edge..strokeWidth=7..color=const Color(0x5067bcff));
    canvas.drawRRect(hole,edge..strokeWidth=3..color=Colors.white);
    canvas.drawRRect(hole.deflate(2),edge..strokeWidth=2..color=blue);
  }
  @override
  bool shouldRepaint(_SpotlightPaint old)=>target!=old.target;
}

