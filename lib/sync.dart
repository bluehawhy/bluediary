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

  // A new device must only download. Linking from settings instead uploads
  // existing local changes for the normal two-way merge.
  Future<Diary> downloadDiary(Json auth)async{
    final result=await Cloud.post('sync',{'since':0,'changes':[]},auth['token']);
    if(!(result['records'] as List).any((r)=>r['id']=='profile:name')){
      throw const CloudError(404);
    }
    final fresh=Diary.blank();
    fresh.data['_device']=<String,dynamic>{'email':auth['email'],'token':auth['token']};
    fresh.accept(result,[]);
    fresh.data['onboarded']=true;
    final restored=Diary.restore(fresh.encode());
    await restored.save();
    return restored;
  }

  Future<void> connectEmail({bool restoreOnly=false})async{
    String email=db.email??'',code='',error='';
    final link=MailLink();
    bool sent=false,busy=false,waiting=false;
    Json? verified;
    Diary? downloaded;
    int requestNumber=0;
    final auth=await showDialog<Json>(context:context,barrierDismissible:false,builder:(ctx)=>
      StatefulBuilder(builder:(inner,set){
        Future<void> submit({bool resend=false,String? proof})async{
          if(!inner.mounted||busy)return;
          if(proof!=null&&(!waiting||!sent||verified!=null))return;
          final verify=sent&&!resend;
          final address=email.toLowerCase().trim();
          if(!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)){
            set(()=>error='이메일 주소를 확인해 주세요.');return;
          }
          if(verify&&proof==null&&verified==null&&code.length!=6){set(()=>error='인증번호 6자리를 입력해 주세요.');return;}
          set((){busy=true;error='';});
          if(proof!=null)link.reply('checking');
          try{
            final result=verified??await Cloud.post(verify?'auth/verify':'auth/request',{
              'email':address,
              if(!verify&&supportsMailLink)'link':true,
              if(verify&&proof==null)'code':code,
              if(proof!=null)'link_token':proof,
              if(verify&&restoreOnly)'restore_only':true
            });
            if(!inner.mounted)return;
            if(!verify){
              final listening=link.listen(result['channel'],(token)=>submit(proof:token));
              set((){waiting=listening;sent=true;busy=false;code='';requestNumber++;});
              return;
            }
            if(proof!=null)link.reply('verified');
            link.close();
            waiting=false;
            if(restoreOnly){
              set(()=>verified=result);
              downloaded=await downloadDiary(result);
            }
            if(inner.mounted)Navigator.pop(ctx,result);
          }on CloudError catch(e){
            if(!inner.mounted)return;
            if(proof!=null)link.reply(e.status==404?'missing':e.status==401?'expired':'failed');
            set((){
              busy=false;
              if(restoreOnly&&e.status==404){
                error='이 이메일에 연동된 다이어리가 없어요. 다른 이메일을 입력하거나 취소 후 튜토리얼을 시작해 주세요.';
                link.close();waiting=false;sent=false;verified=null;code='';
              }else if(verified!=null&&e.status==401){
                verified=null;sent=false;code='';
                error='인증이 만료됐어요. 인증 메일을 다시 받아 주세요.';
              }else if(proof!=null&&e.status==401){
                error='사용했거나 만료된 링크예요. 새 인증 메일을 받아 주세요.';
              }else{
                error=verified==null?e.message:'기록을 불러오지 못했어요. 연결을 확인하고 다시 시도해 주세요.';
              }
            });
          }catch(e){
            if(proof!=null)link.reply('failed');
            if(inner.mounted)set((){
              busy=false;
              error=e.toString().contains('stale')?'다른 탭에서 기록이 변경됐어요. 새로고침해 주세요.':
                '기록을 복원하지 못했어요. 저장 공간과 권한을 확인해 주세요.';
            });
          }
        }
        return PopScope(canPop:!busy,child:AlertDialog(insetPadding:const EdgeInsets.all(18),
          scrollable:true,title:Text(restoreOnly?'기존 다이어리 불러오기':'이메일로 동기화',style:font(21)),
          content:SizedBox(width:400,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(restoreOnly?'기존 다이어리에 연동한 이메일을 입력해 주세요. 인증을 마치면 일기와 사진, 할 일, 설정을 이 기기로 가져와요.':
              '인증하면 이 기기의 일기, 사진, 할 일, 메모와 설정을 서버에 백업하고 같은 이메일에 저장된 기록과 합쳐요. 같은 항목은 최근 수정본이 남아요.',style:font(14,muted).copyWith(height:1.6)),
            gap(18),TextFormField(initialValue:email,enabled:!sent&&!busy&&db.email==null,autofocus:db.email==null,
              keyboardType:TextInputType.emailAddress,autocorrect:false,onChanged:(v)=>email=v,
              onFieldSubmitted:(_)=>submit(),decoration:const InputDecoration(labelText:'이메일')),
            if(sent&&verified==null)...[
              gap(16),
              if(waiting)...[
                Container(padding:const EdgeInsets.all(14),decoration:box(active,14),
                  child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Row(children:[const Icon(Icons.mark_email_unread_outlined,size:20,color:blue),gap(8),
                      Expanded(child:Text('메일에서 이메일 인증하기를 눌러 주세요',style:font(14,blue)))]),
                    gap(6),Text('이 창을 열어 둔 채 같은 브라우저에서 링크를 열면 여기에 자동으로 연결돼요. 링크와 번호는 10분 동안 한 번만 사용할 수 있어요.',
                      style:font(13,ink,FontWeight.w500).copyWith(height:1.5))
                  ])),
                gap(14),Text('다른 기기나 메일 앱에서는 6자리 번호를 입력하세요.',style:font(13,muted))
              ]else Text('메일로 받은 인증번호를 10분 안에 입력해 주세요.',style:font(13,blue)),
              gap(9),TextField(key:ValueKey(requestNumber),autofocus:true,enabled:!busy,maxLength:6,onChanged:(v)=>code=v,
                keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly],
                onSubmitted:(_)=>submit(),decoration:const InputDecoration(labelText:'인증번호 6자리')),
              Wrap(children:[
                TextButton(onPressed:busy?null:()=>submit(resend:true),child:const Text('인증 메일 다시 받기')),
                if(db.email==null)TextButton(onPressed:busy?null:()=>set((){
                  link.close();waiting=false;sent=false;code='';error='';
                }),child:const Text('이메일 변경'))
              ])],
            if(verified!=null&&busy)Text('다이어리를 불러오는 중이에요.',style:font(14,blue)),
            if(error.isNotEmpty)Text(error,style:font(13,Colors.redAccent)),
            if(busy)...[gap(10),const LinearProgressIndicator()]
          ])),actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:const Text('취소')),
            FilledButton(onPressed:busy?null:()=>submit(),child:Text(verified!=null?'다시 불러오기':
              !sent?'인증 메일 받기':restoreOnly?'번호로 불러오기':'번호로 합치기'))]));
      })).whenComplete(link.close);
    if(!mounted)return;
    if(auth==null){
      if(verified!=null){
        try{await Cloud.post('auth/logout',{},verified!['token']);}on CloudError{ /* session expires */ }
      }
      return;
    }
    if(restoreOnly){
      db=downloaded!;
      day=today();
      openDiary();
      toast('기존 다이어리를 불러왔어요.');
      return;
    }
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
