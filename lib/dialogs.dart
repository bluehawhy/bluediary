part of 'main.dart';

extension ActionsUI on _HomeState {
  Future<String?> prompt(String label,{String initial='',bool allowEmpty=false,Widget? extra,
      bool short=false,bool journal=false,String hint='내용을 입력해 주세요'})async{
    var value=initial;
    return showDialog<String>(context:context,builder:(ctx){
      void save(){
        if(allowEmpty||value.trim().isNotEmpty)Navigator.pop(ctx,value.trim());
      }
      return AlertDialog(title:Text(label,style:font(20)),scrollable:true,
        content:SizedBox(width:410,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if(extra!=null)...[extra,gap(13)],
          TextFormField(initialValue:initial,autofocus:true,onChanged:(s)=>value=s,
            style:journal?journalText():null,
            onFieldSubmitted:short?(_)=>save():null,minLines:short?1:3,maxLines:short?1:10,
            decoration:InputDecoration(hintText:hint))
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('취소')),
          FilledButton(onPressed:save,child:Text(label=='기록 검색'?'검색':'저장'))]);
    });
  }
  Future<bool> confirm(String label,String detail)async=>await showDialog<bool>(context:context,builder:(ctx)=>
    AlertDialog(title:Text(label),content:Text(detail),actions:[
      TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('취소')),
      FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('확인'))
    ]))??false;

  Future<void> search()async{
    final term=await prompt('기록 검색',initial:view=='search'?query:'',short:true,hint:'내용, 채널, 태그, 날짜 검색');
    if(term!=null){query=term;go('search');}
  }
  Future<void> newChannel()async{
    if(widget.preview)return;
    int mark=0;
    final name=await prompt('새 채널',short:true,hint:'채널 이름',extra:StatefulBuilder(builder:(_,set)=>Wrap(
      spacing:6,runSpacing:6,children:[for(int i=0;i<marks.length;i++)surface(Container(
        padding:const EdgeInsets.all(5),decoration:box(Colors.transparent,10,i==mark?blue:line),child:sticker(marks[i],29)),
        ()=>set(()=>mark=i),bg:mark==i?active:Colors.white)])));
    if(name==null)return;
    if(db.channels.any((c)=>c['name']==name)){toast('이미 같은 이름의 채널이 있어요.');return;}
    final id=uid();
    if(await change(()=>db.channels.add({'id':id,'name':name,'color':mark,'mark':mark})))go(id);
  }

  Future<void> newTask({String initial='',String? date})async{
    if(widget.preview)return;
    final target=date??day.key;
    final text=await prompt('할 일 추가',short:true,initial:initial,extra:Text(target),hint:'할 일을 입력해 주세요');
    if(text!=null && await change(()=>db.tasks.add({'id':uid(),'text':text,'day':target,'done':false})))toast('할 일을 추가했어요.',success:true);
  }
  Future<bool> toggleTask(Json t)=>change(()=>t['done']=!t['done']);

  Widget taskRow(Json t,{bool details=false})=>Row(children:[
    tourTarget(details&&t['id']=='sample1'?'check':'',Checkbox(visualDensity:VisualDensity.compact,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(5)),
      value:t['done'],onChanged:(_)=>toggleTask(t))),
    Expanded(child:GestureDetector(onTap:()=>toggleTask(t),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(details)Text(t['day'],style:font(12,muted)),
        Text(t['text'],style:font(14,t['done']?muted:ink,FontWeight.w500)
          .copyWith(decoration:t['done']?TextDecoration.lineThrough:null))
      ]))),
    if(details)icon(Icons.delete_outline,'할 일 삭제',()async{
      if(await confirm('할 일 삭제','이 할 일을 삭제할까요?'))change(()=>db.tasks.remove(t));
    })
  ]);

  Widget rightPanel(){
    final jobs=db.tasks.where(within).toList();
    final done=jobs.where((t)=>t['done']).length;
    final photos=db.entries.where((e)=>within(e)&&hasPhoto(e)).toList();
    final labels=db.entries.expand((e)=>tags(e['text'])).toSet();
    Widget title(String text,int id)=>Row(children:[sticker(id,24),gap(7),Text(text,style:font(16,ink,FontWeight.w700))]);
    return ListView(padding:const EdgeInsets.symmetric(vertical:23,horizontal:19),children:[
      if(prefs['mini'])...[
        TextButton(onPressed:pickDate,child:Text('${day.year}년 ${day.month}월',style:font(16))),
        calendar(day,(d)=>go(planner||view=='review'?view:'day',d),mini:true),gap(20),const Divider(),gap(14)
      ],
      Row(children:[title(planner?'${views[view]} 할 일':day==today()?'오늘 할 일':'${day.month}월 ${day.day}일 할 일',6),
        const Spacer(),Text('$done/${jobs.length}',style:font(13,blue)),icon(Icons.add,'할 일 추가',()=>newTask())]),
      gap(7),LinearProgressIndicator(value:jobs.isEmpty?0:done/jobs.length,color:blue,backgroundColor:active,
        minHeight:5,borderRadius:BorderRadius.circular(6)),gap(12),
      if(jobs.isEmpty)TextButton(onPressed:()=>newTask(),child:const Text('할 일 추가하기')),
      for(final t in jobs)taskRow(t),gap(22),const Divider(),gap(23),
      title('자주 쓰는 태그',10),gap(14),
      if(labels.isEmpty)Text('글에 #태그를 남겨보세요.',style:font(13,muted)),
      Wrap(spacing:6,runSpacing:8,children:[for(final t in labels.take(14))surface(Padding(
        padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),child:Text(t,style:font(13,blue))),
        (){query=t;go('search');},bg:tint)]),
      if(planner&&prefs['photos']&&photos.isNotEmpty)...[gap(24),const Divider(),gap(24),title('사진 모아보기',7),gap(12),
        for(final e in photos.take(6))Padding(padding:const EdgeInsets.only(bottom:8),child:GestureDetector(
          onTap:()=>zoom(e),child:SizedBox(height:110,child:picture(e))))]
    ]);
  }

  Future<Json?> chooseCity()async{
    String term='',message='주요 지역';
    List<Json> results=cities.map(place).toList();
    int request=0;
    return showDialog<Json>(context:context,builder:(ctx)=>StatefulBuilder(builder:(inner,set){
      Future<void> lookup()async{
        final q=term.trim();
        final current=++request;
        if(q.isEmpty){set((){results=cities.map(place).toList();message='주요 지역';});return;}
        set(()=>message='지역을 찾고 있어요…');
        try{
          final matches=await Future.wait([q,if(q.length==2)...['${q}시','${q}군']].map(findCities));
          if(!inner.mounted||current!=request)return;
          set((){
            results=[...cities.where((c)=>c.$1==q).map(place),...matches.expand((r)=>r)];
            message=results.isEmpty?'검색 결과가 없어요.':'검색 결과';
          });
        }catch(_){if(inner.mounted&&current==request)set(()=>message='검색에 실패했어요. 다시 시도해 주세요.');}
      }
      return AlertDialog(title:const Text('날씨 위치'),scrollable:true,
        content:SizedBox(width:390,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          TextField(onChanged:(v)=>term=v,onSubmitted:(_)=>lookup(),decoration:InputDecoration(hintText:'국내 시·군·구 검색',
            suffixIcon:icon(Icons.search,'검색',lookup))),
          gap(14),Text(message,style:font(13,muted)),gap(10),
          Wrap(spacing:7,runSpacing:7,children:[for(final p in results)ActionChip(label:Text(p['name']),onPressed:()=>Navigator.pop(ctx,p))]),
          gap(14),Text('Open-Meteo · GeoNames',style:font(12,muted))
        ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('닫기'))]);
    }));
  }

  Future<void> exportData()async{
    try{
      await FilePicker.platform.saveFile(fileName:'bluediary-${today().key}.json',
        bytes:Uint8List.fromList(utf8.encode(db.backup())));
    }catch(_){toast('백업 파일을 저장하지 못했어요.');}
  }
  Future<void> importData()async{
    try{
      final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);
      if(picked==null||!mounted)return;
      final restored=Diary.restore(utf8.decode(picked.files.single.bytes!));
      restored.data.remove('_device');
      restored.data['onboarded']=true;
      final linked=db.email!=null;
      if(!await confirm('백업 복원',linked?'현재 기록과 백업의 내용을 합칠까요? 같은 항목은 최근 수정본이 남아요.':
        '현재 기록 전체를 백업의 일기 ${restored.entries.length}개와 할 일 ${restored.tasks.length}개로 교체할까요?'))return;
      if(await change((){
        if(linked){db.mergeBackup(restored);}else{db=restored;}
      },localOnly:true)){
        schedulePush();
        channel='life';
        sync(reset:true);
        go(prefs['home'],today());
        toast('백업을 복원했어요.',success:true);
      }
    }catch(_){toast('블루다이어리 JSON 백업 파일을 확인해 주세요.');}
  }
  Future<void> removeSamples()async{
    if(!await confirm('예시 지우기','처음 제공된 예시 기록과 할 일을 삭제할까요?'))return;
    await change((){
      db.entries.removeWhere((e)=>e['example']==true);
      db.tasks.removeWhere((t)=>t['example']==true);
      db.info.removeWhere((_,v)=>v['example']==true);
    });
  }

  Future<void> settings()async{
    if(widget.preview){await previewSettings();return;}
    final p=Json.from(prefs);
    String name=db.data['name'];
    final action=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(inner,set){
      Widget heading(String title,IconData symbol)=>Padding(
        padding:const EdgeInsets.only(top:19,bottom:10),
        child:Row(children:[Icon(symbol,color:blue,size:20),gap(8),Expanded(child:Text(title,style:font(16,ink,FontWeight.w700)))]));
      Widget label(String text)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Text(text,style:font(14)));
      Widget toggle(String key,String text)=>SwitchListTile(contentPadding:EdgeInsets.zero,
        title:Text(text,style:font(14)),value:p[key],onChanged:(value)=>set(()=>p[key]=value));
      Widget linkRow(IconData symbol,String text,VoidCallback action,{String? detail})=>
        surface(Padding(padding:const EdgeInsets.symmetric(vertical:13),child:Row(children:[
          Icon(symbol,color:blue,size:21),gap(9),Expanded(child:Text(text,style:font(14))),
          if(detail!=null)Expanded(child:Text(detail,textAlign:TextAlign.end,
            maxLines:1,overflow:TextOverflow.ellipsis,style:font(14,muted))),
          gap(4),const Icon(Icons.chevron_right_rounded,color:muted,size:20)
        ])),action);
      final compact=MediaQuery.sizeOf(inner).height-MediaQuery.viewInsetsOf(inner).bottom<460;
      final inset=MediaQuery.sizeOf(inner).width<380?14.0:20.0;
      final body=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Container(decoration:box(tint,16,line),padding:const EdgeInsets.all(15),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[
              Icon(db.token!=null?Icons.cloud_done_outlined:Icons.cloud_outlined,color:blue,size:22),
              gap(8),Expanded(child:Text('백업 및 동기화',style:font(16,ink,FontWeight.w700)))
            ]),
            gap(10),if(db.email!=null)...[Text(db.email!,style:font(14)),gap(3)],
            Text(cloudLabel,style:font(13,muted,FontWeight.w500).copyWith(height:1.45)),gap(9),
            Wrap(spacing:8,children:[
              if(db.token==null)FilledButton.icon(onPressed:()=>Navigator.pop(ctx,'link'),
                icon:const Icon(Icons.mail_outline_rounded,size:17),
                label:Text(db.email==null?'이메일 등록':'이메일 다시 인증'))
              else ...[
                FilledButton.tonalIcon(onPressed:()=>Navigator.pop(ctx,'sync'),
                  icon:const Icon(Icons.sync_rounded,size:18),label:const Text('지금 동기화')),
                TextButton(style:TextButton.styleFrom(foregroundColor:muted),
                  onPressed:()=>Navigator.pop(ctx,'logout'),child:const Text('연결 해제'))
              ]
            ])
          ])),
        gap(4),linkRow(Icons.help_outline_rounded,'기능 둘러보기',()=>Navigator.pop(ctx,'tour')),
        gap(5),const Divider(),heading('내 다이어리',Icons.auto_stories_outlined),
        gap(6),TextFormField(initialValue:name,onChanged:(s)=>name=s,maxLength:30,
          style:font(15,ink,FontWeight.w500),
          decoration:InputDecoration(labelText:'다이어리 이름',filled:true,fillColor:tint,
            enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(12),
              borderSide:const BorderSide(color:_edge)))),
        gap(6),label('처음 열 화면'),segments<String>(views,p['home'],(v)=>set(()=>p['home']=v)),
        gap(16),label('한 주의 시작'),
        segments<int>(const {0:'일요일',1:'월요일'},p['firstDay'],(v)=>set(()=>p['firstDay']=v)),
        gap(20),const Divider(),heading('날씨',Icons.wb_sunny_outlined),
        linkRow(Icons.location_on_outlined,'날씨 위치',()async{
          final city=await chooseCity();
          if(city!=null&&inner.mounted)set(()=>p['place']=city);
        },detail:p['place']['name']),
        toggle('weather','날씨 자동 조회'),
        Text('선택한 지역의 날씨를 Open-Meteo에서 조회해요.',style:font(13,muted,FontWeight.w500)),
        gap(20),const Divider(),heading('화면과 입력',Icons.tune_rounded),
        toggle('photos','주간·월간 사진 미리보기'),toggle('enter','PC에서 Enter로 기록하기'),
        toggle('panel','PC 오른쪽 정보 패널'),toggle('mini','정보 패널에 작은 달력 표시'),
        gap(12),const Divider(),heading('보관과 백업',Icons.folder_open_rounded),
        Text('JSON 백업에는 일기와 사진이 포함돼요. 개인 공간에 보관해 주세요.',
          style:font(13,muted,FontWeight.w500).copyWith(height:1.5)),
        gap(10),Wrap(spacing:8,children:[
          OutlinedButton(onPressed:exportData,child:const Text('JSON 백업')),
          OutlinedButton(onPressed:()=>Navigator.pop(ctx,'restore'),child:const Text('백업 복원')),
          if(db.entries.any((e)=>e['example']==true)||db.tasks.any((t)=>t['example']==true))
            TextButton(onPressed:()=>Navigator.pop(ctx,'samples'),child:const Text('예시 지우기',style:TextStyle(color:danger)))
        ])
      ]);
      return Dialog(insetPadding:EdgeInsets.symmetric(vertical:compact?6:18,horizontal:14),
        clipBehavior:Clip.antiAlias,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:490),
          child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if(!compact)...[
              Padding(padding:EdgeInsets.fromLTRB(inset,12,10,12),child:Row(children:[
                Image.asset('dist/palm-diary.webp',width:32,height:32),gap(9),
                Expanded(child:Text('다이어리 설정',style:font(20,ink,FontWeight.w800))),
                icon(Icons.close_rounded,'닫기',()=>Navigator.pop(ctx))
              ])),
              const Divider()
            ],
            Flexible(child:SingleChildScrollView(padding:EdgeInsets.all(inset),child:body)),
            const Divider(),
            Padding(padding:EdgeInsets.symmetric(horizontal:inset,vertical:compact?4:12),child:Row(children:[
              Expanded(flex:2,child:OutlinedButton(onPressed:()=>Navigator.pop(ctx),child:const Text('취소'))),
              gap(10),Expanded(flex:3,child:FilledButton(onPressed:()=>Navigator.pop(ctx,'save'),child:const Text('설정 저장')))
            ]))
          ])));
    }));
    if(action=='tour'){await replayTour();return;}
    if(action=='link'){await connectEmail();return;}
    if(action=='sync'){await pull(manual:true);return;}
    if(action=='logout'){await disconnect();return;}
    if(action=='restore'){await importData();return;}
    if(action=='samples'){await removeSamples();return;}
    if(action!='save')return;
    if(await change((){
      db.data['preferences']=p;
      db.data['name']=name.trim().isEmpty?'나의 다이어리':name.trim();
    })){
      sync(reset:true);
      toast('설정을 저장했어요.',success:true);
    }
  }
}
