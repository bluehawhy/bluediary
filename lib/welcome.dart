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
      'saved':item.$3=='07:30'||item.$1==1,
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

const tourHints = <String,(int,String,String)>{
  'day':(1,'다이어리','아래 입력창에서 채널을 고르고 글과 사진을 남겨요. 위쪽 주간·월간 탭도 눌러 보세요.'),
  'week':(2,'주간 다이어리','한 주의 기록과 할 일을 날짜별로 살펴봐요. 요일을 누르면 그날의 일기가 열려요.'),
  'month':(3,'월간 다이어리','사진과 기분으로 한 달을 돌아봐요. 날짜를 눌러 일기를 열거나 월간 메모에 계획을 남겨요.'),
  'all':(4,'전체 기록','모든 채널의 글을 날짜순으로 모아 봐요. 날짜를 누르면 그날의 다이어리로 이동해요.'),
  'saved':(5,'북마크','다시 읽고 싶은 글 오른쪽의 책갈피를 누르면 여기에 모여요. 다시 누르면 목록에서 빠져요.'),
  'todos':(6,'할 일','마친 일에 체크해 보세요. 일간 화면에서도 그날의 할 일과 진행률이 함께 바뀌어요.'),
  'review':(7,'돌아보기','일간·주간·월간을 바꿔 보세요. 기분과 완료한 일, 채널별로 기억에 남는 글을 모아 볼 수 있어요.'),
  'search':(10,'기록 검색','날짜, 채널 이름, 본문, 댓글과 태그를 검색해요. 예시 글에서 ‘산책’을 찾아보세요.'),
  'channel':(13,'채널','일상, 업무처럼 주제별로 기록을 나눠요. 채널 옆의 + 버튼으로 나만의 주제를 추가할 수 있어요.'),
  'write':(1,'기록하기','채널에 글과 사진을 남기고 #태그를 달 수 있어요. 둘러볼 때는 예시만 보여요.'),
  'entry':(5,'기록 메뉴','글에 댓글을 달거나 할 일로 옮기고, 내용을 수정하거나 삭제할 수 있어요.'),
  'memo':(2,'기간 메모','한 주나 한 달의 계획을 적으면 달력 위에 표시돼요. 날짜별 일기와 따로 보관해요.'),
  'addTask':(6,'할 일 추가','날짜별로 할 일을 적고 완료하면 체크해요. 지금은 예시 할 일에 체크해 보세요.'),
};

extension Tour on _HomeState {
  void explain(String topic) {
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    update(()=>hint=topic);
  }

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

  Widget guide(){
    final topic=hint??(isChannel?'channel':view);
    final tip=tourHints[topic]??tourHints['day']!;
    final label=topic=='channel'&&isChannel?'$title 채널':tip.$2;
    final narrow=MediaQuery.sizeOf(context).width<600;
    final compact=MediaQuery.sizeOf(context).height<550;
    final instruction=small?'메뉴를 눌러 보세요':'왼쪽 메뉴를 눌러 보세요';
    final action=FilledButton(onPressed:writing?null:finishTour,
      style:FilledButton.styleFrom(padding:EdgeInsets.symmetric(horizontal:narrow?12:18),
        minimumSize:const Size(0,38),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
      child:Text(widget.onCreate==null?'둘러보기 끝내기':'시작하기',style:font(narrow?13:14,Colors.white)));
    final copy=Semantics(liveRegion:true,child:AnimatedSwitcher(duration:const Duration(milliseconds:160),
      child:Align(key:ValueKey('$topic-$label'),alignment:Alignment.centerLeft,child:Text.rich(
        TextSpan(children:[
          TextSpan(text:'$label  ',style:font(narrow?13:14,blue,FontWeight.w800)),
          TextSpan(text:tip.$3,style:font(narrow?13:14,ink,FontWeight.w500))
        ],style:const TextStyle(height:1.5))))));
    return Container(width:double.infinity,
      padding:EdgeInsets.symmetric(horizontal:small?14:24,vertical:compact?5:10),
      decoration:const BoxDecoration(color:Color(0xffeff6ff),border:Border(bottom:BorderSide(color:Color(0xffd6e7ff)))),
      child:Row(children:[
        if(!narrow)...[sticker(tip.$1,38),gap(13)],
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          if(!compact||narrow||widget.onCreate!=null)Row(children:[
            if(widget.onCreate==null)Text('둘러보기',style:font(12,blue,FontWeight.w800))
            else TextButton.icon(
              style:TextButton.styleFrom(padding:const EdgeInsets.only(right:6),
                minimumSize:const Size(0,30),tapTargetSize:MaterialTapTargetSize.shrinkWrap),
              onPressed:writing?null:()=>Navigator.of(context).pop(),
              icon:const Icon(Icons.arrow_back_rounded,size:16),label:const Text('처음으로')),
            gap(8),
            Expanded(child:Text(instruction,style:font(12,muted),overflow:TextOverflow.ellipsis)),
            if(narrow)action
          ]),
          if(!compact)gap(3),copy,
        ])),
        if(!narrow)...[gap(16),action]
      ]));
  }

  Widget mobileMenu(){
    return SizedBox(height:43,child:ListView(scrollDirection:Axis.horizontal,
      padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),children:[
        for(final item in nav.entries)Padding(padding:const EdgeInsets.only(right:5),child:surface(
          Padding(padding:const EdgeInsets.symmetric(horizontal:9),child:Row(children:[
            sticker(item.value.$1,19),gap(4),Text(item.value.$2,style:font(13,ink))])),
          ()=>go(item.key),bg:view==item.key||(item.key=='day'&&planner)?active:Colors.white))
      ]));
  }

  Future<void> previewSettings()async{
    if(scaffold.currentState?.isDrawerOpen==true)scaffold.currentState!.closeDrawer();
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(scrollable:true,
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
