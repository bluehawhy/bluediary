part of 'diary.dart';

// Only content and its edit times travel in a backup. The local session and
// server cursor are meaningful only for this installation.
extension Records on Diary {
  Json get device=>data.putIfAbsent('_device',()=> <String,dynamic>{});
  Json get versions=>data.putIfAbsent('versions',()=> <String,dynamic>{});
  Json get pending=>device.putIfAbsent('pending',()=> <String,dynamic>{});
  String? get token=>device['token'];
  String? get email=>device['email'];
  int get cursor=>device['cursor']??0;
  String backup()=>jsonEncode({...data}..remove('_device'));

  Json documents(){
    final docs=<String,dynamic>{
      'profile:name':data['name'],'preferences:settings':prefs,
      for(final group in ['channels','entries','tasks'])
        for(final item in data[group])if(item['example']!=true)'$group:${item['id']}':item,
      for(final e in notes.entries)'notes:${e.key}':e.value,
      for(final e in info.entries)if(e.value['example']!=true)
        for(final field in ['weather','mood'])if(e.value[field]!=null)'$field:${e.key}':e.value[field],
    };
    return docs;
  }

  void track(Diary before){
    final a=before.documents(), b=documents();
    final ms=DateTime.now().millisecondsSinceEpoch;
    for(final k in {...a.keys,...b.keys}){
      if(jsonEncode(a[k])==jsonEncode(b[k]))continue;
      versions[k]=max(ms,(versions[k] as int? ?? 0)+1);
      pending[k]=true;
    }
  }

  // Older backups may lack metadata. Never assign the import time as edit time.
  void markAll(){
    final docs=documents();
    for(final e in docs.entries){
      versions.putIfAbsent(e.key,(){
        if(e.key.startsWith('entries:')){
          final d=e.value;
          return DateTime.parse("${d['day']}T${d['time']}:00+09:00")
              .millisecondsSinceEpoch.clamp(0,DateTime.now().millisecondsSinceEpoch);
        }
        return 0;
      });
    }
    for(final key in versions.keys){pending[key]=true;}
  }

  void link(String account,String session){
    if(email!=null && email!=account)throw const FormatException();
    data['_device']=<String,dynamic>{'email':account,'token':session,'cursor':0};
    markAll();
  }

  List<Json> batch(){
    if(pending.isEmpty)return [];
    final docs=documents();
    final changes=<Json>[];
    int bytes=0;
    final keys=pending.keys.toList();
    // Upload channel definitions before the entries that reference them.
    keys.sort((a,b)=>(a.startsWith('channels:')?0:1).compareTo(b.startsWith('channels:')?0:1));
    for(final k in keys){
      final doc=<String,dynamic>{'id':k,'ts':versions[k]??0,'value':docs[k]};
      bytes+=utf8.encode(jsonEncode(doc)).length+1;
      if(changes.isNotEmpty && (bytes>22*1024*1024 || changes.length>=200))break;
      changes.add(doc);
    }
    return changes;
  }

  void accept(Json result,List<Json> sent){
    final delivered=sent.map((e)=>e['id']).toSet();
    for(final c in sent){pending.remove(c['id']);}
    for(final r in result['records']){
      final String key=r['id'];
      final int ts=r['ts'];
      final int? ours=versions[key];
      if(ours!=null && (ours>ts || (ours==ts && pending.containsKey(key)&&!delivered.contains(key))))continue;
      final value=r['value'];
      final colon=key.indexOf(':'), kind=key.substring(0,colon), id=key.substring(colon+1);
      switch(kind){
        case 'channels':case 'entries':case 'tasks':
          final List list=data[kind];
          final i=list.indexWhere((e)=>e['id']==id);
          if(value==null){
            if(i>=0)list.removeAt(i);
          }else if(i<0){list.add(value);}else{list[i]=value;}
        case 'notes':
          if(value==null){notes.remove(id);}else{notes[id]=value;}
        case 'weather':case 'mood':
          final Json item=info.putIfAbsent(id,()=> <String,dynamic>{});
          item.remove('example');
          if(value==null){item.remove(kind);}else{item[kind]=value;}
        case 'profile':data['name']=value;
        case 'preferences':data['preferences']=value;
        default:throw const FormatException();
      }
      versions[key]=ts;
      pending.remove(key);
    }
    device['cursor']=result['cursor'];
    device['last']=DateTime.now().millisecondsSinceEpoch;
  }

  // A connected device may import a backup without deleting unrelated records.
  void mergeBackup(Diary source){
    source.markAll();
    markAll();
    final remote=source.documents();
    final items=<Json>[];
    for(final e in source.versions.entries){
      if(versions[e.key]!=null && versions[e.key]>=e.value)continue;
      items.add({'id':e.key,'ts':e.value,'value':remote[e.key]});
    }
    accept({'records':items,'cursor':cursor},[]);
    markAll();
  }
}
