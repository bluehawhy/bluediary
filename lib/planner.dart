part of 'main.dart';

extension Planner on _HomeState {
  String mood(DateTime d){
    final i=db.info[d.key]?['mood'];
    return i==null?'':faces[i];
  }
  String weather(DateTime d,{bool full=false}){
    final manual=db.info[d.key]?['weather'];
    final i=manual??(prefs['weather']?forecast.days[d.key]:null);
    if(i==null)return full?'날씨 선택':'';
    if(!full)return sky[i];
    final temp=d==today() && manual==null?forecast.degrees:'';
    return '${sky[i]} ${conditions[i]}$temp';
  }
  Widget pill(bool isMood){
    final field=isMood?'mood':'weather';
    final labels=isMood?moods:conditions, images=isMood?faces:sky;
    final i=db.info[day.key]?[field];
    final name=isMood?(i==null?'기분 선택':'${faces[i]} ${labels[i]}'):weather(day,full:true);
    return PopupMenuButton<int>(tooltip:isMood?'기분':'날씨',onSelected:(index)async{
      await change((){
        final Json info=db.info.putIfAbsent(day.key,()=><String,dynamic>{});
        info.remove('example');
        if(index<0){info.remove(field);}else{info[field]=index;}
      });
      if(!isMood&&index<0)sync(reset:true);
    },itemBuilder:(_)=>[
      PopupMenuItem(value:-1,child:Text(isMood?'선택 해제':prefs['weather']?'${prefs['place']['name']} 자동 날씨':'선택 해제')),
      for(int n=0;n<labels.length;n++)PopupMenuItem(value:n,child:Text('${images[n]}  ${labels[n]}'))
    ],child:Container(padding:EdgeInsets.symmetric(horizontal:small?8:12,vertical:7),decoration:box(Colors.white.withOpacity(.9),20),
      child:Row(mainAxisSize:MainAxisSize.min,children:[Text(name,style:font(small?12:14)),
        if(!small)const Icon(Icons.expand_more,size:16,color:muted)])));
  }
  String get periodLabel=>mode=='day'?day.label:mode=='month'?'${day.year}년 ${day.month}월':
    '${start.month}월 ${start.day}일 – ${end.month}월 ${end.day}일';

  Widget cover(){
    final month=mode=='month';
    const months=['January','February','March','April','May','June','July','August','September','October','November','December'];
    final season=((day.month+9)%12)~/3;
    final tone=month?const [Color(0xff793850),Color(0xff114f79),Color(0xff773a23),Color(0xff1e396b)][season]:ink;
    final entries=db.entries.where(within);
    final dates=entries.map((e)=>e['day']).toSet().length;
    return ClipRRect(borderRadius:BorderRadius.circular(19),child:LayoutBuilder(builder:(_,c){
      final h=(c.maxWidth/(month?5:4.4)).clamp(small?132.0:142.0,MediaQuery.sizeOf(context).height<690?142.0:month?178.0:196.0).toDouble();
      return SizedBox(height:h,child:Stack(fit:StackFit.expand,children:[
        if(month)Positioned(top:-season*h,width:c.maxWidth,height:4*h,
          child:Image.asset('dist/seasons.webp',fit:BoxFit.fill))
        else Image.asset('dist/sea.webp',fit:BoxFit.cover,alignment:const Alignment(0,.24)),
        DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[
          month?const Color(0x99ffffff):const Color(0xbbe5f6ff),Colors.transparent],stops:const [.1,.78]))),
        Padding(padding:EdgeInsets.only(left:c.maxWidth*.045,bottom:small?12:0),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
          if(month)Text('${day.year}',style:font(15,tone)),
          GestureDetector(onTap:pickDate,child:MouseRegion(cursor:SystemMouseCursors.click,child:Row(children:[
            Flexible(child:Text(month?'${day.month}월':periodLabel,style:font(month?36:small?21:29,tone,FontWeight.w800))),
            if(month)...[gap(12),Text(months[day.month-1],style:font(small?20:25,tone).copyWith(fontStyle:FontStyle.italic,fontFamily:'Georgia'))]
            else ...[gap(6),Icon(Icons.expand_more_rounded,color:tone,size:21)]
          ]))),
          gap(month?4:13),
          if(view=='day')Row(children:[pill(false),gap(6),pill(true)])
          else Text('기록한 날 ${dates}일   ·   기록 ${entries.length}개   ·   사진 ${entries.where(hasPhoto).length}장',style:font(13,tone))
        ])),
        if(prefs['weather'])Positioned(right:8,bottom:6,child:GestureDetector(
          onTap:()=>launchUrl(Uri.parse('https://open-meteo.com/')),
          child:Container(constraints:BoxConstraints(maxWidth:c.maxWidth*.55),
            decoration:box(Colors.white.withOpacity(.85),6),padding:const EdgeInsets.symmetric(horizontal:7,vertical:3),
            child:Text("${prefs['place']['name']} 날씨 · Open-Meteo",style:font(11,ink),overflow:TextOverflow.ellipsis))))
      ]));
    }));
  }

  Color dowColor(int i)=>i==0?const Color(0xffdc5872):i==6?blue:muted;
  Widget calendar(DateTime month,ValueChanged<DateTime> choose,{bool mini=false}){
    final int offset=prefs['firstDay'];
    final first=month.first.week(offset);
    final rows=month.last.difference(first).inDays~/7+1;
    final byDay=<String,List<Json>>{};
    for(final e in db.entries){byDay.putIfAbsent(e['day'],()=>[]).add(e);}
    return LayoutBuilder(builder:(_,size){
      final narrow=size.maxWidth<475;
      final w=size.maxWidth/7;
      Widget cell(DateTime d){
        final entries=byDay[d.key]??[];
        final inMonth=d.month==month.month;
        final selected=d==day;
        final isNow=d==today();
        final color=!inMonth?const Color(0xffb6c3d4):dowColor(d.weekday%7);
        final date=Container(alignment:Alignment.center,width:mini||narrow?22:26,height:mini||narrow?22:26,
          decoration:box(isNow?blue:Colors.transparent,20),
          child:Text('${d.day}',style:font(mini||narrow?12:14,isNow?Colors.white:color)));
        if(mini)return surface(Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          date,Container(width:4,height:4,decoration:box(entries.isEmpty?Colors.transparent:blue))
        ]),()=>choose(d),bg:selected?active:Colors.white);
        final entry=entries.isEmpty?null:entries.first;
        final ch=entry==null?null:db.channel(entry['ch']);
        final tone=ch==null?blue:hues[ch['color']];
        final photos=entries.where(hasPhoto);
        final bg=!inMonth?const Color(0xfffbfcfe):ch==null?tint:Color.alphaBlend(tone.withOpacity(.085),Colors.white);
        return Padding(padding:EdgeInsets.all(narrow?1.5:3),child:tourTarget(selected?'date':'',surface(Container(
          padding:EdgeInsets.all(narrow?2:5),decoration:box(Colors.transparent,12,selected?blue:line.withOpacity(.6)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(mainAxisAlignment:narrow?MainAxisAlignment.center:MainAxisAlignment.start,children:[
              date,if(!narrow&&inMonth)...[const Spacer(),if(w>90)Text(mood(d)),Text(weather(d))]
            ]),
            if(inMonth&&entry!=null)...[
              gap(3),
              if(prefs['photos'] && photos.isNotEmpty)Expanded(child:picture(photos.first,radius:7))
              else ...[
                Row(mainAxisAlignment:narrow?MainAxisAlignment.center:MainAxisAlignment.start,children:[
                  sticker(marks[ch!['mark']],narrow?18:21),if(!narrow&&entries.length>1)...[
                    const Spacer(),Text('+${entries.length-1}',style:font(11,tone))]
                ]),
                if(!narrow)Expanded(child:Text(entry['text'],maxLines:2,overflow:TextOverflow.ellipsis,
                  style:journalText(size:13,height:1.35))),
                if(narrow&&entries.length>1)Center(child:Text('+${entries.length-1}',style:font(10,tone)))
              ]
            ]else if(inMonth&&db.jobs(d).isNotEmpty)Center(child:sticker(6,18))
          ])),()=>choose(d),bg:bg)));
      }
      return Column(children:[
        Row(children:[for(int i=0;i<7;i++)Expanded(child:Center(child:Text(weekdays[(offset+i)%7],style:font(mini?12:14,dowColor((offset+i)%7)))))]),
        gap(6),for(int r=0;r<rows;r++)SizedBox(height:mini?32:narrow?74:106,child:Row(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(int i=0;i<7;i++)Expanded(child:cell(first.plus(7*r+i)))]))
      ]);
    });
  }

  Widget weekRow(DateTime d){
    final items=db.onDay(d),tasks=db.jobs(d),photos=items.where(hasPhoto);
    return Padding(padding:const EdgeInsets.only(bottom:8),child:surface(Container(
      decoration:box(Colors.transparent,12,d==today()?blue:line),
      padding:const EdgeInsets.symmetric(horizontal:14,vertical:13),child:Row(children:[
        SizedBox(width:54,child:Column(children:[Text('${d.day} ${weekdays[d.weekday%7]}',style:font(16,dowColor(d.weekday%7))),
          Text('${weather(d)}${mood(d)}')])),gap(12),
        if(prefs['photos']&&photos.isNotEmpty)...[SizedBox(width:62,height:52,child:picture(photos.first)),gap(12)],
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(items.isEmpty?'기록 남기기':hasPhoto(items.first)&&items.first['text']==''?'사진 한 장':items.first['text'],
            style:items.isEmpty?font(14,muted):journalText(size:16,height:1.45),maxLines:2,overflow:TextOverflow.ellipsis),
          gap(4),Text('기록 ${items.length}개   ·   할 일 ${tasks.where((t)=>t['done']).length}/${tasks.length}',style:font(12,muted))
        ])),const Icon(Icons.chevron_right,color:muted,size:17)
      ])),()=>go('day',d),bg:d==today()?tint:Colors.white));
  }
  Widget plan(){
    final key='$view:${(mode=='week' && prefs['firstDay']==0?start.plus(1):start).key}';
    final String note=db.notes[key]??'';
    return ListView(padding:EdgeInsets.only(top:small?12:22,bottom:25),children:[
      tourStatic(cover()),gap(7),if(!tourResult)Row(children:[
        TextButton.icon(icon:sticker(view=='week'?2:3,23),label:Text('${views[view]} 메모 ${note.isEmpty?'쓰기':'수정'}',style:font(14)),
          onPressed:()async{
            if(widget.preview)return;
            final value=await prompt('${views[view]} 메모',journal:true,initial:note,allowEmpty:true);
            if(value!=null)change((){if(value.isEmpty){db.notes.remove(key);}else{db.notes[key]=value;}});
          }),
        const Spacer(),TextButton.icon(onPressed:()=>go('day'),icon:const Icon(Icons.edit_outlined,size:17),label:Text('${day.day}일 글쓰기'))
      ]),gap(8),
      if(note.isNotEmpty)...[Container(decoration:box(const Color(0xfffff9e9)),padding:const EdgeInsets.all(15),child:Text(note,style:journalText())),gap(12)],
      if(view=='month')calendar(day,(d)=>go('day',d))
      else for(int i=0;i<7;i++)weekRow(start.plus(i))
    ]);
  }

  Future<void> pickDate()async{
    var m=day;
    final date=await showDialog<DateTime>(context:context,builder:(ctx)=>StatefulBuilder(builder:(_,set)=>AlertDialog(
      contentPadding:const EdgeInsets.all(18),content:SizedBox(width:320,child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[icon(Icons.chevron_left,'이전 달',()=>set(()=>m=m.shift(-1))),
          Text('${m.year}년 ${m.month}월',style:font(17)),icon(Icons.chevron_right,'다음 달',()=>set(()=>m=m.shift(1)))]),
        gap(10),calendar(m,(d)=>Navigator.pop(ctx,d),mini:true),
        TextButton(onPressed:()=>Navigator.pop(ctx,today()),child:const Text('오늘'))
      ])))));
    if(date!=null)go(views.containsKey(view)||view=='review'?view:'day',date);
  }
}
