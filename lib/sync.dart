part of 'main.dart';

extension SyncActions on _HomeState {
  Future<bool> createDiary(String name)async{
    final fresh=Diary.blank();
    fresh.data['name']=name;
    fresh.data['onboarded']=true;
    fresh.data['preferences']=db.prefs;
    try{
      await fresh.save();
      if(mounted){
        db=fresh;
        day=today();
        openDiary();
      }
      return true;
    }catch(_){
      toast('저장하지 못했어요. 다른 탭에서 다이어리를 만들었다면 새로고침해 주세요.');
      return false;
    }
  }

  void openDiary(){
    update((){welcome=false;ready=true;view=prefs['home'];});
    sync(reset:true);
    timer=Timer.periodic(const Duration(minutes:15),(_)=>sync(reset:true));
    poll=Timer.periodic(const Duration(seconds:20),(_)=>pull());
    lifecycle=AppLifecycleListener(onResume:()=>pull());
    if(db.token!=null)schedulePush();
  }

  void schedulePush(){
    debounce?.cancel();
    if(db.token!=null)debounce=Timer(const Duration(milliseconds:550),()=>pull());
  }

  Future<void> pull({bool manual=false})async{
    if(!mounted||widget.preview||welcome||!ready||db.token==null||fetching)return;
    if(writing||ModalRoute.of(context)?.isCurrent!=true)return;
    update(()=>fetching=true);
    try{
      do{
        final generation=edits;
        final sent=db.batch();
        final response=await Cloud.post('sync',{'since':db.cursor,'changes':sent},db.token);
        if(!mounted)return;
        if(writing||edits!=generation||ModalRoute.of(context)?.isCurrent!=true){
          schedulePush();
          return;
        }
        if(sent.isEmpty && (response['records'] as List).isEmpty && db.cursor==response['cursor']){
          lastSeen=DateTime.now();
          break;
        }
        final before=jsonEncode(prefs);
        final next=Diary.restore(db.encode());
        next.accept(response,sent);
        final valid=Diary.restore(next.encode());
        writing=true;
        try{
          await valid.save();
          db=valid;
          lastSeen=DateTime.now();
        }finally{writing=false;}
        if(!mounted)return;
        if(before!=jsonEncode(prefs))sync(reset:true);
        update((){});
      }while(db.pending.isNotEmpty);
      cloudMessage='';
      if(manual)toast('동기화 완료 · 기록 ${db.entries.length}개');
    }on CloudError catch(e){
      cloudMessage=e.status==401?'인증이 만료됐어요. 같은 이메일로 다시 인증해 주세요.':e.message;
      if(e.status==401 && !writing && mounted){
        await change((){db.device.remove('token');},localOnly:true);
      }
      if(manual||e.status==401)toast(cloudMessage);
    }catch(e){
      cloudMessage=e.toString().contains('stale')?'다른 탭이 변경됐어요. 새로고침해 주세요.':'동기화를 마치지 못했어요. 이 기기의 기록은 유지돼요.';
      if(manual)toast(cloudMessage);
    }finally{
      update(()=>fetching=false);
    }
  }

  String get cloudLabel {
    if(fetching)return '동기화 중…';
    if(cloudMessage.isNotEmpty)return cloudMessage;
    if(db.token==null)return db.email==null?'이메일을 등록하면 다른 기기에서도 이어 쓸 수 있어요.':'이 기기의 동기화가 중지됐어요.';
    if(db.pending.isNotEmpty)return '동기화 대기 중 · ${db.pending.length}개';
    final ms=db.device['last'];
    final t=lastSeen??(ms==null?null:DateTime.fromMillisecondsSinceEpoch(ms));
    return t==null?'첫 동기화 대기 중':'마지막 동기화  ${t.month}월 ${t.day}일 ${t.toString().substring(11,16)}';
  }

  Future<void> connectEmail()async{
    String email=db.email??'',code='',error='';
    bool sent=false,busy=false;
    final auth=await showDialog<Json>(context:context,barrierDismissible:false,builder:(ctx)=>
      StatefulBuilder(builder:(inner,set){
        Future<void> submit({bool resend=false})async{
          if(busy)return;
          final verify=sent&&!resend;
          final address=email.toLowerCase().trim();
          if(!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)){
            set(()=>error='이메일 주소를 확인해 주세요.');return;
          }
          if(verify&&code.length!=6){set(()=>error='인증번호 6자리를 입력해 주세요.');return;}
          set((){busy=true;error='';});
          try{
            final result=await Cloud.post(verify?'auth/verify':'auth/request',
              {'email':address,if(verify)'code':code});
            if(!inner.mounted)return;
            if(verify){Navigator.pop(ctx,result);return;}
            set((){sent=true;busy=false;});
          }on CloudError catch(e){if(inner.mounted)set((){busy=false;error=e.message;});}
        }
        return AlertDialog(scrollable:true,title:Text('이메일로 동기화',style:font(21)),
          content:SizedBox(width:400,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text('인증하면 이 기기의 일기, 사진, 할 일, 메모와 설정을 서버에 백업하고 같은 이메일에 저장된 기록과 합쳐요. 같은 항목은 최근 수정본이 남아요.',style:font(14,muted).copyWith(height:1.6)),
            gap(18),TextFormField(initialValue:email,enabled:!sent&&!busy&&db.email==null,autofocus:db.email==null,
              keyboardType:TextInputType.emailAddress,autocorrect:false,onChanged:(v)=>email=v,
              onFieldSubmitted:(_)=>submit(),decoration:const InputDecoration(labelText:'이메일')),
            if(sent)...[gap(16),Text('메일로 받은 인증번호를 10분 안에 입력해 주세요.',style:font(13,blue)),
              gap(9),TextField(autofocus:true,enabled:!busy,maxLength:6,onChanged:(v)=>code=v,
                keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],
                onSubmitted:(_)=>submit(),decoration:const InputDecoration(labelText:'인증번호 6자리')),
              TextButton(onPressed:busy?null:()=>submit(resend:true),child:const Text('인증번호 다시 받기'))],
            if(error.isNotEmpty)Text(error,style:font(13,Colors.redAccent)),
            if(busy)...[gap(10),const LinearProgressIndicator()]
          ])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:const Text('취소')),
            FilledButton(onPressed:busy?null:()=>submit(),child:Text(sent?'인증하고 합치기':'인증번호 받기'))]);
      }));
    if(auth==null||!mounted)return;
    if(await change(()=>db.link(auth['email'],auth['token']),localOnly:true)){
      cloudMessage='';
      await pull(manual:true);
    }
  }

  Future<void> disconnect()async{
    if(!await confirm('동기화 중지','이 기기의 자동 동기화를 멈출까요? 기기와 서버에 저장된 기록은 유지되고 같은 이메일로 다시 연결할 수 있어요.'))return;
    final token=db.token;
    if(token==null)return;
    try{
      await Cloud.post('auth/logout',{},token);
    }on CloudError catch(e){
      if(e.status!=401){toast(e.message);return;}
    }
    if(await change((){db.device.remove('token');},localOnly:true)){
      cloudMessage='';
      toast('이 기기의 동기화를 중지했어요.');
    }
  }
}
