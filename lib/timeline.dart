part of 'main.dart';

bool hasPhoto(Json e)=>(e['photo']??'').isNotEmpty;
Widget picture(Json e,{double radius=12,BoxFit fit=BoxFit.cover}){
  final String src=e['photo'];
  Widget error(BuildContext ctx,Object obj,StackTrace? stack)=>const Center(child:Icon(Icons.broken_image_outlined));
  return ClipRRect(borderRadius:BorderRadius.circular(radius),child:src=='morning.webp'?
    Image.asset('dist/morning.webp',fit:fit,errorBuilder:error):
    Image.memory(base64Decode(src.split(',').last),fit:fit,errorBuilder:error));
}
String clock(String time){
  final h=int.parse(time.split(':').first);
  return '${h<12?'오전':'오후'} ${h%12==0?12:h%12}${time.substring(2)}';
}

extension Timeline on _HomeState {
  Widget heading(String title,int n)=>Row(children:[
    Text(title,style:font(18,ink,FontWeight.w800)),gap(8),
    Container(decoration:box(active,8),padding:const EdgeInsets.symmetric(horizontal:7,vertical:2),child:Text('$n',style:font(12,blue))),
    const Spacer(),TextButton.icon(onPressed:()=>update(()=>reverse=!reverse),
      icon:const Icon(Icons.swap_vert,size:17,color:muted),label:Text((view=='day')!=reverse?'오래된 순':'최신순',style:font(13,muted)))
  ]);

  Future<bool> toggleBookmark(Json e)=>change(()=>e['saved']=e['saved']!=true);

  PopupMenuItem<String> recordAction(String label,IconData symbol,{bool destructive=false})=>
    PopupMenuItem<String>(value:label,height:46,child:Row(children:[
      Icon(symbol,size:19,color:destructive?danger:blue),gap(12),
      Flexible(child:Text(label,style:font(14,destructive?danger:ink)))
    ]));

  Widget entry(Json e){
    final ch=db.channel(e['ch']);
    final saved=e['saved']==true;
    final List replies=e['replies'];
    final String text=e['text'];
    return Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(
      crossAxisAlignment:CrossAxisAlignment.start,children:[
        badge(ch,small?35:42),gap(small?9:13),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[
            Expanded(child:Row(children:[
              Flexible(child:Text(ch['name'],style:font(16,ink,FontWeight.w700),maxLines:1,overflow:TextOverflow.ellipsis)),
              gap(10),Text(clock(e['time']),style:font(12,muted,FontWeight.w400))
            ])),
            tourTarget(e['id']=='tour-entry'?'bookmark':'',
              icon(saved?Icons.bookmark_rounded:Icons.bookmark_border_rounded,'북마크',()=>toggleBookmark(e),saved?blue:muted)),
            PopupMenuButton<String>(tooltip:'기록 메뉴',icon:const Icon(Icons.more_horiz,color:muted),
              position:PopupMenuPosition.under,constraints:const BoxConstraints(minWidth:172,maxWidth:228),
              onSelected:(action)=>entryAction(action,e),itemBuilder:(_)=>[
                recordAction('댓글',Icons.chat_bubble_outline_rounded),
                recordAction('할 일에 추가',Icons.add_task_rounded),
                recordAction('복사',Icons.content_copy_rounded),
                recordAction('수정',Icons.edit_outlined),
                const PopupMenuDivider(height:9),
                recordAction('삭제',Icons.delete_outline_rounded,destructive:true)
              ])
          ]),
          if(text.isNotEmpty)SelectableText(text,style:journalText()),
          if(hasPhoto(e))...[gap(11),Align(alignment:Alignment.centerLeft,child:ConstrainedBox(
            constraints:const BoxConstraints(maxWidth:560,maxHeight:225),child:GestureDetector(
              onTap:()=>zoom(e),child:AspectRatio(aspectRatio:2.5,child:picture(e)))))],
          if(replies.isNotEmpty)Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>entryAction('댓글',e),icon:const Icon(Icons.chat_bubble_outline,size:16),
            label:Text('댓글 ${replies.length}개')))
        ]))
      ]));
  }

  void zoom(Json e)=>showDialog<void>(context:context,builder:(ctx)=>Dialog.fullscreen(
    backgroundColor:Colors.black87,child:Stack(fit:StackFit.expand,children:[
      InteractiveViewer(child:picture(e,fit:BoxFit.contain)),Positioned(right:18,top:18,child:icon(Icons.close,'닫기',()=>Navigator.pop(ctx),Colors.white))
    ])));

  Future<void> entryAction(String action,Json e)async{
    if(widget.preview)return;
    switch(action){
      case '댓글':
        final value=await prompt('댓글',journal:true,extra:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(e['text'],style:journalText()),gap(12),for(final r in e['replies'])...[
            Text("${r['day']}  ${r['time']}",style:font(12,muted)),Text(r['text'],style:journalText(size:16)),gap(12)]
        ]));
        if(value!=null)change((){
          e['example']=false;e['replies'].add(<String,dynamic>{'day':today().key,'time':stamp(),'text':value});
        });
      case '수정':
        String selected=e['ch'];
        final value=await prompt('기록 수정',journal:true,initial:e['text'],allowEmpty:hasPhoto(e),
          extra:DropdownButtonFormField<String>(value:selected,isExpanded:true,
            items:[for(final c in db.channels)DropdownMenuItem<String>(value:c['id'],child:Text(c['name']))],
            onChanged:(v)=>selected=v!));
        if(value!=null)change(()=>e.addAll({'text':value,'ch':selected,'example':false}));
      case '할 일에 추가':newTask(initial:e['text'],date:e['day']);
      case '복사':
        await Clipboard.setData(ClipboardData(text:"${e['day']} · ${db.channel(e['ch'])['name']}\n${e['text']}"));
        toast('기록을 복사했어요.',success:true);
      case '삭제':
        if(await confirm('기록 삭제','사진과 댓글을 포함한 이 기록을 삭제할까요?'))change(()=>db.entries.remove(e));
    }
  }

  Widget timeline(){
    final daily=view=='day';
    final padding=EdgeInsets.only(top:small?12:22,bottom:20);
    if(view=='todos'){
      final jobs=db.tasks.toList()..sort((a,b)=>b['day'].compareTo(a['day']));
      final finished=jobs.where((t)=>t['done']).length;
      return ListView(padding:padding,children:[
        Row(children:[Text('남은 할 일 ${jobs.where((t)=>!t['done']).length}개',style:font(18)),
          const Spacer(),if(!tourResult)TextButton.icon(onPressed:()=>newTask(),icon:const Icon(Icons.add),label:const Text('할 일 추가'))]),
        if(widget.preview)...[
          gap(8),Row(children:[
            Expanded(child:LinearProgressIndicator(value:jobs.isEmpty?0:finished/jobs.length,
              color:blue,backgroundColor:active,minHeight:7,borderRadius:BorderRadius.circular(6))),
            gap(12),Text('완료 $finished/${jobs.length}',style:font(13,blue))
          ]),gap(14)
        ],
        for(final t in jobs)tourRow(taskRow(t,details:true),
          highlight:tourResult&&currentStep.target=='check'&&t['id']=='sample1')
      ]);
    }
    var list=db.entries.where((e)=>switch(view){
      'day'=>e['day']==day.key,'saved'=>e['saved']==true,'search'=>db.matches(e,query),
      'all'=>true,'review'=>within(e),_=>e['ch']==view
    }).toList()..sort((a,b)=>"${a['day']} ${a['time']}".compareTo("${b['day']} ${b['time']}"));
    if(daily==reverse)list=list.reversed.toList();
    if(view=='review'){
      final tasks=db.tasks.where(within);
      final picks=<Json>[];
      for(final c in db.channels){
        final matches=list.where((e)=>e['ch']==c['id']);
        if(matches.isNotEmpty)picks.add(matches.firstWhere((e)=>e['saved']==true,orElse:()=>matches.first));
      }
      final faces=[for(var d=start;!d.isAfter(end);d=d.plus(1))mood(d)].join();
      return ListView(padding:padding,children:[
        tourStatic(cover()),gap(12),Align(alignment:Alignment.centerLeft,child:ConstrainedBox(
          constraints:const BoxConstraints(maxWidth:390),
          child:segments(views,reviewMode,(value){update(()=>reviewMode=value);sync();}))),
        gap(16),Text('완료한 일 ${tasks.where((t)=>t['done']).length}/${tasks.length}   ·   북마크 ${list.where((e)=>e['saved']==true).length}개',style:font(15)),
        if(faces.isNotEmpty)Text(faces,style:font(22)),gap(20),Text('채널별 하이라이트',style:font(18)),
        if(picks.isEmpty)empty(),for(final e in picks)...[dateLink(e),tourStatic(entry(e))]
      ]);
    }
    return ListView.builder(padding:padding,cacheExtent:tourResult?500:null,itemCount:list.length+1,itemBuilder:(_,i){
      if(i==0)return Column(children:[
        if(daily)...[tourStatic(cover()),gap(13)],
        tourStatic(heading(daily?'타임라인':view=='search'?'검색 결과':title,list.length)),
        if(view=='search')Align(alignment:Alignment.centerLeft,child:ActionChip(label:Text(query),onPressed:search)),
        if(list.isEmpty)empty()
      ]);
      final e=list[i-1];
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        if(!daily&&(i==1||list[i-2]['day']!=e['day']))dateLink(e),
        tourRow(entry(e),highlight:e['id']=='tour-entry'&&tourResult&&currentStep.target!='date'),
        if(i<list.length)const Divider()
      ]);
    });
  }

  Widget dateLink(Json e)=>TextButton(onPressed:()=>go('day',DateTime.parse("${e['day']}T00:00:00Z")),child:Text(e['day']));
  Widget empty()=>Padding(padding:const EdgeInsets.symmetric(vertical:42),child:Column(children:[
    sticker(1,52),gap(10),Text('아직 기록이 없어요',style:font(15,muted))]));

  Future<void> send()async{
    final text=draft.text.trim(),photo=attachment;
    final recordedDay=day;
    if(writing||(text.isEmpty&&photo.isEmpty))return;
    final entry=<String,dynamic>{'id':uid(),'day':day.key,'ch':channel,'time':stamp(),'text':text,'photo':photo,'replies':<Json>[]};
    if(widget.preview)entry.addAll({'id':'tour-entry','time':'07:00'});
    if(await change(()=>db.entries.add(entry)) && mounted){
      if(draft.text.trim()==text)draft.clear();
      if(attachment==photo)update(()=>attachment='');
      if(widget.preview)return;
      focus.requestFocus();
      toast('${recordedDay.month}월 ${recordedDay.day}일에 기록했어요.',success:true);
    }
  }
  Future<void> attach()async{
    try{
      final x=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:1800,maxHeight:1800,imageQuality:84);
      if(x==null)return;
      final bytes=await x.readAsBytes();
      final type=switch(bytes.first){0x89=>'png',0xff=>'jpeg',0x52=>'webp',0x47=>'gif',_=>''};
      if(type.isEmpty||bytes.length>15000000){toast('15MB 이하의 JPG, PNG, WebP 또는 GIF 사진을 선택해 주세요.');return;}
      update(()=>attachment='data:image/$type;base64,${base64Encode(bytes)}');
    }catch(_){toast('사진을 불러올 수 없어요.');}
  }
  void insert(String text){
    final s=draft.selection;
    final at=s.isValid?s.start:draft.text.length;
    draft.value=TextEditingValue(text:draft.text.replaceRange(at,s.isValid?s.end:at,text),
      selection:TextSelection.collapsed(offset:at+text.length));
    focus.requestFocus();
  }
  Widget composer(){
    final ch=db.channel(channel);
    final compact=MediaQuery.sizeOf(context).width<365;
    return Container(margin:EdgeInsets.only(top:6,bottom:small?9:20),padding:const EdgeInsets.fromLTRB(10,10,10,6),
      decoration:box(Colors.white,18,const Color(0xffcbd9eb)).copyWith(boxShadow:const [
        BoxShadow(color:Color(0x0f16458d),blurRadius:16,offset:Offset(0,3))]),
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[
          PopupMenuButton<String>(tooltip:'채널 선택',onSelected:(v){update(()=>channel=v);if(isChannel)go(v);},
            itemBuilder:(_)=>[for(final c in db.channels)PopupMenuItem<String>(value:c['id'],child:Row(children:[
              badge(c,25),gap(7),Flexible(child:Text(c['name']))]))],
            child:Row(children:[badge(ch,28),gap(5),ConstrainedBox(constraints:BoxConstraints(maxWidth:small?58:115),
              child:Text(ch['name'],overflow:TextOverflow.ellipsis,style:font(14))),const Icon(Icons.expand_more,size:17,color:muted)])),
          gap(10),Expanded(child:Focus(onKeyEvent:(_,event){
            if(!small&&prefs['enter']&&event is KeyDownEvent&&event.logicalKey==LogicalKeyboardKey.enter&&
              !HardwareKeyboard.instance.isShiftPressed&&draft.value.composing.isCollapsed){
              send();return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },child:TextField(controller:draft,focusNode:focus,minLines:1,maxLines:4,
            style:journalText(height:1.45),
            decoration:InputDecoration(border:InputBorder.none,contentPadding:const EdgeInsets.all(7),
              hintStyle:font(14,muted,FontWeight.w400),hintText:widget.preview?'글과 사진을 남기는 곳이에요':day==today()?'오늘의 이야기를 남겨보세요':'${day.month}월 ${day.day}일에 기록하기'))))
        ]),
        if(attachment.isNotEmpty)Row(children:[SizedBox(width:68,height:50,child:picture({'photo':attachment})),
          icon(Icons.close,'사진 빼기',()=>update(()=>attachment=''))]),
        gap(5),Row(children:[
          icon(Icons.image_outlined,'사진 첨부',attach),
          PopupMenuButton<String>(tooltip:'이모지',icon:const Icon(Icons.sentiment_satisfied_alt_outlined,size:21,color:muted),
            onSelected:insert,itemBuilder:(_)=>[for(final f in [...faces,'☕','🌴','❤️','✨','📷'])PopupMenuItem(value:f,child:Text(f))]),
          icon(Icons.tag,'태그',()=>insert(draft.text.isEmpty?'#':' #')),
          if(!compact)icon(Icons.check_box_outlined,'할 일 추가',()=>newTask()),
          const Spacer(),tourTarget('send',FilledButton.icon(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:15),
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11))),
            onPressed:send,icon:const Icon(Icons.send_rounded,size:16),label:const Text('기록하기')))
        ])
      ]));
  }
}
