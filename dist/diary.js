'use strict';
const $ = selector => document.querySelector(selector);
const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const uid = () => crypto.randomUUID?.() || Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');
const pad = n => String(n).padStart(2,'0');
const dateKey = d => [d.getFullYear(),pad(d.getMonth()+1),pad(d.getDate())].join('-');
const fromKey = key => new Date(key+'T12:00:00');
const today = () => dateKey(new Date());
const move = (key,n) => { const d=fromKey(key); d.setDate(d.getDate()+n); return dateKey(d); };
const weekdays = '일월화수목금토';
function dateLabel(key) {
  const d=fromKey(key);
  return d.getMonth()+1+'월 '+d.getDate()+'일 '+weekdays[d.getDay()]+'요일';
}
const stamp = () => {const d=new Date();return pad(d.getHours())+':'+pad(d.getMinutes());};
const timeLabel = t => (+t.slice(0,2)<12?'오전 ':'오후 ')+(+t.slice(0,2)%12||12)+t.slice(2);
const colors = ['#e8882d','#347cf0','#9160e9','#1ca47c','#e85d87','#378eab','#68738e'];
const marks = [8,9,10,11,12,13,15];
const moods = ['좋아요','행복해요','평온해요','그저 그래요','슬퍼요','화나요','피곤해요'];
const faces = ['😊','😄','😌','😐','😢','😡','😴'];
const weather = ['맑음','구름 조금','흐림','비','눈','바람'];
const skies = ['☀️','🌤️','☁️','🌧️','❄️','🌬️'];
const nav = {day:[1,'다이어리'],all:[4,'전체 기록'],saved:[5,'북마크'],todos:[6,'할 일'],review:[7,'돌아보기']};
const modal=$('#modal'), pop=$('#popover');
let day=today(), month=day.slice(0,7), view='day', channel='life', reverse=false;
let data, database, revision=0, draft='', photo='', query='', period='week', timer, busy=false;
const channelBy = id => data.channels.find(c=>c.id===id);
const entryBy = id => data.entries.find(e=>e.id===id);
const tagsOf = text => text.match(/#[\p{L}\p{N}_]+/gu)||[];
const fmt = text => text.split(/(#[\p{L}\p{N}_]+)/gu).map((t,i)=>i%2?'<button class="tag" data-action="tag" data-id="'+t+'">'+t+'</button>':esc(t)).join('');
function seed() {
  const entries=[];
  const add=(ago,ch,time,text,extra={})=>entries.push({id:uid(),day:move(day,-ago),ch,time,text,replies:[],example:true,...extra});
  add(0,'life','07:30','아침 햇살이 좋아서 창가에 앉아 커피 한 잔. ☕\n오늘은 조금 더 여유롭게 시작해 보기.',{photo:'morning.webp',saved:true});
  add(0,'ideas','08:20','산책하면서 떠오른 생각! 매일 한 장씩 사진을 남기고 연말에 작은 포토북으로 만들어 보면 어떨까? 📷\n#포토북 #아이디어');
  add(0,'work','09:05','이번 주에 집중할 일 세 가지를 정리했다. 가장 중요한 것부터 하나씩 끝내자.');
  ['늦은 오후, 동네 책방에서 여행 에세이를 한 권 골랐다. #독서','강변 따라 걷기 30분. #산책','친구가 보내 준 따뜻한 문자 한 통.','발표 자료 초안을 마무리했다.','다음 여행에는 필름 카메라를 챙기자. #여행','오랜만에 아침 스트레칭을 했다.','저녁 하늘이 온통 분홍빛이었다. #산책','귤을 나눠 주신 옆집 어르신께 감사한 날.','점심시간에 읽는 책이 의외로 잘 읽힌다. #독서','다음 휴가에는 바다가 보이는 작은 집에서 지내고 싶다. #여행','올해 찍은 사진을 한 달씩 모아 봤다. #포토북'].forEach((text,i)=>add([1,2,4,6,7,9,11,12,15,17,19][i],['life','move','thanks','work','ideas','move','life','thanks','life','ideas','life'][i],'17:35',text,{saved:i===1}));
  return {version:1,name:'나의 다이어리',channels:['일상','업무','아이디어','운동','감사'].map((name,i)=>({id:['life','work','ideas','move','thanks'][i],name,color:i,mark:i})),entries,
    tasks:['아침 스트레칭','주간 계획 정리하기','책 30분 읽기','저녁 산책하기'].map((text,i)=>({id:uid(),day,text,done:!i,example:true})),
    info:{[day]:{weather:0,mood:0,example:true}}};
}

// Keep the diary on this device. A stale tab must never replace newer edits.
function openStore() {
  return new Promise((resolve,reject)=>{
    const request=indexedDB.open('bluediary',1);
    request.onupgradeneeded=()=>request.result.createObjectStore('diary');
    request.onsuccess=()=>resolve(request.result);
    request.onerror=()=>reject(request.error);
  });
}
function readStore(){
  return new Promise((resolve,reject)=>{
    const request=database.transaction('diary').objectStore('diary').get('local');
    request.onsuccess=()=>resolve(request.result);
    request.onerror=()=>reject(request.error);
  });
}
async function change(apply,after) {
  if(busy) return;
  busy=true;
  const old=structuredClone(data);
  try {
    apply();
    await new Promise((resolve,reject)=>{
      const tx=database.transaction('diary','readwrite'), store=tx.objectStore('diary');
      const read=store.get('local');
      read.onsuccess=()=>{
        if((read.result?.revision||0)!==revision){tx.abort();return;}
        store.put({data,revision:revision+1},'local');
      };
      tx.oncomplete=resolve;
      tx.onabort=()=>reject(tx.error||new Error('stale'));
    });
    revision++;
  } catch(error) {
    data=old;
    busy=false;
    const msg=error.message==='stale'?'다른 탭에서 기록이 바뀌었어요. 입력 내용을 복사한 뒤 새로고침해 주세요.':'저장하지 못했어요. 브라우저의 저장 공간과 권한을 확인해 주세요.';
    notify(msg);
    return;
  }
  busy=false;
  after?.();
  render();
}
function notify(message){
  clearTimeout(timer);
  const toast=$('#toast');
  (modal.open?modal:document.body).append(toast);
  toast.textContent=message; toast.hidden=false;
  timer=setTimeout(()=>toast.hidden=true,4500);
}
function button(action,symbol,title,id='',cls='',size=19){
  return `<button class="ib ${cls}" title="${esc(title)}" aria-label="${esc(title)}" data-action="${action}" data-id="${esc(id)}">${icon(symbol,size,cls==='marked')}</button>`;
}
function channelIcon(c){
  return `<span class="marker" style="--tone:${colors[c.color]}">${sticker(marks[c.mark])}</span>`;
}
function sidebar(){
  $('#sidebar').innerHTML=`<button class="brand" data-action="today">${sticker(0)}블루다이어리</button>
    <button class="searchbox" data-action="search">${icon('search',18)}기록 검색<kbd>${/Mac/.test(navigator.platform)?'⌘':'Ctrl'} K</kbd></button>
    <nav>${Object.entries(nav).map(([key,[sym,name]])=>`<button data-action="nav" data-id="${key}" class="${view===key||(key==='day'&&planning())?'active':''}">${sticker(sym)}${name}${key==='todos'&&pending()?'<small>'+pending()+'</small>':''}</button>`).join('')}</nav>
    <div class="channels"><div class="heading">채널${button('new-channel','plus','채널 추가')}</div>
    <nav>${data.channels.map(c=>`<button data-action="nav" data-id="${c.id}" class="${view===c.id?'active':''}">${channelIcon(c)}${esc(c.name)}</button>`).join('')}</nav></div>
    <button class="profile" data-action="settings"><span class="avatar">${sticker(14)}</span><span>${esc(data.name)}</span>${icon('settings')}</button>`;
}
function topbar(){
  const diary=diaryViews[view];
  const title=diary?'다이어리':nav[view]?.[1]||channelBy(view)?.name||'검색 결과';
  const unit=view==='review'?diaryViews[period].unit:diary?.unit||'날';
  $('#top').classList.toggle('diary-bar',!!diary);
  $('#top').innerHTML=`${button('menu','leftpanel','메뉴 열기/닫기')}<i></i><h1>${channelBy(view)?'# ':''}${esc(title)}</h1>
    ${diary?diaryTabs():''}
    <div class="row daynav">${button('prev','prev','이전 '+unit)}<button data-action="current">${diary?.now||'오늘'}</button>${button('next','next','다음 '+unit)}</div>
    <i></i>${button('panel','rightpanel','달력과 할 일 열기/닫기','','desktop')}${button('calendar','calendar','달력 열기','','mobile')}`;
}
function banner(){
  const {weather:w,mood:m}=data.info[day]||{};
  return `<div class="cover">
    <button data-action="calendar" class="date" title="날짜 선택">${dateLabel(day)}</button>
    <div class="row">
      <button data-action="weather">${w===0?'<span class="sun">'+icon('sun',18,true)+'</span>':skies[w]||icon('sun',17)} ${weather[w]||'날씨'} ${icon('down',13)}</button>
      <button data-action="mood"><span>${faces[m]||icon('smile',17)}</span> ${moods[m]||'기분'} ${icon('down',13)}</button>
    </div></div>`;
}
const pending=()=>data.tasks.filter(t=>!t.done).length;
function calendar(){
  const [y,m]=month.split('-').map(Number);
  const start=month+'-01',first=move(start,-fromKey(start).getDay());
  const length=Math.ceil((fromKey(start).getDay()+new Date(y,m,0).getDate())/7)*7;
  const days=new Set(data.entries.map(e=>e.day));
  return `<div class="calhead"><b>${y}년 ${m}월</b>${button('month-prev','prev','이전 달')}${button('month-next','next','다음 달')}</div>
   <div class="calgrid">${[...weekdays].map(w=>'<span>'+w+'</span>').join('')}
    ${Array.from({length},(_,i)=>{
      const k=move(first,i);
      return `<button data-action="day" data-id="${k}" aria-label="${k}" class="${k===day?'selected':''} ${k===today()?'today':''} ${!k.startsWith(month)?'muted':''} ${days.has(k)?'dotted':''}"><span>${Number(k.slice(-2))}</span></button>`;
    }).join('')}</div>`;
}
function taskRows(tasks){
  return tasks.map(t=>`<div class="todo ${t.done?'done':''}">
    <button data-action="check" data-id="${t.id}" aria-pressed="${t.done}"><span class="box">${t.done?icon('check',14):''}</span><span>${esc(t.text)}</span></button>
    ${button('edit-task','more','할 일 편집',t.id,'',16)}</div>`).join('')||'<p class="quiet">아직 할 일이 없어요.</p>';
}
function panel(){
  if(view==='month'){$('#panel').innerHTML=monthPanel();return;}
  const tasks=data.tasks.filter(t=>t.day===day);
  const tags=new Map();
  for(const e of data.entries)for(const tag of tagsOf(e.text))tags.set(tag,(tags.get(tag)||0)+1);
  $('#panel').innerHTML=`<section>${calendar()}</section>
    <section><div class="sectionline"><b>${day===today()?'오늘의 ':''}할 일</b><span class="count">${tasks.filter(t=>t.done).length}/${tasks.length}</span>${button('add-task','plus','할 일 추가')}</div>
    ${taskRows(tasks)}</section>
    ${tags.size?`<section><div class="sectionline"><b>자주 쓴 태그</b></div><div class="tags">${[...tags].sort((a,b)=>b[1]-a[1]).slice(0,6).map(([t])=>fmt(t)).join('')}</div></section>`:''}`;
}
function entry(e){
  const c=channelBy(e.ch);
  return `<article id="entry-${e.id}">${channelIcon(c)}<div class="content">
    <div class="meta"><button class="channelname" data-action="nav" data-id="${c.id}">${esc(c.name)}</button><time>${timeLabel(e.time)}</time>
      ${button('save','bookmark',e.saved?'북마크 해제':'북마크',e.id,e.saved?'marked':'',17)}
      ${button('entry-menu','more','기록 메뉴',e.id)}</div>
    ${e.text?`<div class="message">${fmt(e.text)}</div>`:''}
    ${e.photo?`<button data-action="lightbox" data-id="${e.id}" class="picture"><img loading="lazy" alt="기록에 첨부한 사진" src="${e.photo}"></button>`:''}
    ${e.replies.length?`<button class="replies" data-action="thread" data-id="${e.id}">${icon('reply',15)} 댓글 ${e.replies.length}개</button>`:''}
    </div></article>`;
}
function matches(e) {
  switch(view){
    case 'day': return e.day===day;
    case 'saved': return e.saved;
    case 'all': return true;
    case 'search': return [e.text,e.day,channelBy(e.ch).name,...e.replies.map(r=>r.text)].some(text=>text.toLowerCase().includes(query.toLowerCase()));
    default:return e.ch===view;
  }
}
function review(){
  const {start,end}=bounds(day,period);
  const inPeriod=x=>x.day>=start&&x.day<=end;
  const list=data.entries.filter(inPeriod).sort((a,b)=>b.day.localeCompare(a.day));
  const tasks=data.tasks.filter(inPeriod);
  const done=tasks.filter(t=>t.done);
  const moodDays=Object.keys(data.info).filter(key=>key>=start&&key<=end&&data.info[key].mood!=null);
  const counts=new Map();
  for(const key of moodDays){
    const m=data.info[key].mood;
    counts.set(m,1+(counts.get(m)||0));
  }
  const best=[...counts].sort((a,b)=>b[1]-a[1])[0];
  const groups=data.channels.map(c=>({c,items:list.filter(e=>e.ch===c.id)})).filter(g=>g.items.length).sort((a,b)=>b.items.length-a.items.length);
  return banner()+`<div class="period">${[['day','하루'],['week','일주일'],['month','한 달']].map(([key,label])=>`<button data-action="period" data-id="${key}" aria-pressed="${period===key}">${label}</button>`).join('')}</div>
    <h2>${start.replaceAll('-','. ')}${end===start?'':' ~ '+end.slice(5).replace('-','. ')}</h2>
    <div class="overview"><p>${new Set(list.map(e=>e.day)).size}일 동안 <b>기록 ${list.length}개</b>를 남겼어요.</p>
    ${tasks.length?`<p>할 일 ${tasks.length}개 중 ${done.length}개를 마쳤어요.</p>`:''}
    ${best?`<p>${period==='day'?'이날의 기분':'가장 많이 남긴 기분'} · ${faces[best[0]]} ${moods[best[0]]}</p>`:''}</div>
    ${groups.map(({c,items})=>{
      const highlight=items.find(e=>e.saved)||items[0];
      return `<section class="highlight"><button data-action="nav" data-id="${c.id}">${channelIcon(c)}<b>${esc(c.name)}</b> ${items.length}개</button>
        <button class="excerpt" data-action="locate" data-id="${highlight.id}"><time>${highlight.day.slice(5).replace('-','/')} · ${highlight.saved?'북마크':'최근 기록'}</time>${esc(highlight.text||'사진 한 장')}</button></section>`;
    }).join('')}
    ${done.length?'<h2>완료한 일</h2>'+taskRows(done):''}`;
}
function shiftPeriod(direction){
  const mode=view==='review'?period:view;
  navigate(diaryViews[view]||view==='review'?view:'day',offsetDay(day,mode,direction));
}

function stream(){
  const timeline=$('#stream');
  if(planning()){timeline.innerHTML=planner();return;}
  if(view==='review'){timeline.innerHTML=review();return;}
  if(view==='todos'){
    const dates=[...new Set([day,...data.tasks.map(t=>t.day)])].sort().reverse();
    timeline.innerHTML='<div class="sectionline"><h2>할 일</h2><button class="primary" data-action="add-task">'+icon('plus',16)+'할 일 추가</button></div>'+dates.map(k=>`<section class="taskgroup"><button class="dategroup" data-action="day" data-id="${k}">${dateLabel(k)}</button>${taskRows(data.tasks.filter(t=>t.day===k))}</section>`).join('');
    return;
  }
  const list=data.entries.filter(matches).sort((a,b)=>(a.day+a.time).localeCompare(b.day+b.time));
  if(reverse)list.reverse();
  let prev='';
  timeline.innerHTML=(view==='day'?banner():'')+`
    <div class="sectionline timeline"><h2>${view==='search'?'“'+esc(query)+'”':view==='day'?'타임라인':'기록'}</h2><span class="total">${list.length}</span>
    <button class="sort" data-action="sort">${icon('sort',16)}${reverse?'최신순':'오래된순'}</button></div>
    <div class="entries">${list.map(e=>{
      const label=prev!==e.day&&view!=='day'?`<button class="dategroup" data-action="day" data-id="${e.day}">${e.day.slice(0,4)}년 ${dateLabel(e.day)}</button>`:'';
      prev=e.day;
      return label+entry(e);
    }).join('')||`<div class="empty">${icon(view==='saved'?'bookmark':'book',32)}<p>${view==='search'?'일치하는 기록이 없어요.':view==='saved'?'북마크한 기록이 여기에 모여요.':'아직 기록이 없어요. 첫 순간을 남겨 보세요.'}</p></div>`}</div>`;
}
function composer(){
  const el=$('#composer'), c=channelBy(channel);
  el.hidden=!['day','all'].includes(view)&&!channelBy(view);
  if(el.hidden)return;
  el.innerHTML=`<div class="compose">
    <div class="typing"><button data-action="channel" class="channelpick" style="--tone:${colors[c.color]}">${channelIcon(c)}${esc(c.name)}${icon('down',14)}</button>
    <textarea id="write" rows="1" maxlength="12000" aria-label="기록 내용" placeholder="${day===today()?'오늘':dateLabel(day).split(' ').slice(0,2).join(' ')}의 순간을 기록해 보세요..."></textarea></div>
    ${photo?`<div class="preview"><img src="${photo}" alt="첨부 미리보기">${button('remove-photo','close','사진 빼기')}</div>`:''}
    <div class="tools">${button('photo','image','사진 첨부')}${button('emoji','smile','이모지')}${button('hashtag','hash','태그 입력')}${button('add-task','task','할 일 추가')}
    <button data-action="post" class="primary">${icon('send',16)}기록하기</button></div></div>`;
  $('#write').value=draft; resizeInput();
}
function resizeInput(){
  const el=$('#write'); if(!el)return;
  el.style.height='auto';el.style.height=Math.min(el.scrollHeight,134)+'px';
}
function render(){
  sidebar();topbar();stream();panel();composer();
}
function navigate(target,key=day){
  closeModal();pop.hidden=true;
  $('#app').classList.remove('opened');
  view=target;day=key;month=key.slice(0,7);reverse=target!=='day';
  if(channelBy(target))channel=target;
  render();$('#scroll').scrollTop=0;$('#panel').scrollTop=0;
}
function go(key){navigate('day',key);}
function post(){
  const text=draft.trim();
  if(!text&&!photo){$('#write').focus();return notify('글을 쓰거나 사진을 첨부해 주세요.');}
  const e={id:uid(),day,ch:channel,time:stamp(),text,photo,replies:[]};
  change(()=>data.entries.push(e),()=>{
    if(draft.trim()===text)draft='';
    if(photo===e.photo)photo='';
    requestAnimationFrame(()=>{
      document.getElementById('entry-'+e.id)?.scrollIntoView({block:'nearest'});
      if(innerWidth>760)$('#write')?.focus();
    });
  });
}

function closeModal(){
  if(modal.open)modal.close();
  document.body.append($('#toast'));
  modal.innerHTML='';
}
function show(title,body,submit,action='저장'){
  closeModal();
  modal.innerHTML=`<div class="sectionline"><h2>${esc(title)}</h2>${button('close','close','닫기')}</div>`+
    (submit?`<form>${body}<button class="primary submit">${esc(action)}</button></form>`:body);
  modal.showModal();
  if(submit)modal.querySelector('form').onsubmit=event=>{
    event.preventDefault();
    submit(Object.fromEntries(new FormData(event.currentTarget)));
  };
  modal.querySelector('input[type=text],textarea')?.focus();
}
function field(label,value='',max=80){
  return `<label>${esc(label)}<input type="text" name="text" autocomplete="off" value="${esc(value)}" required maxlength="${max}"></label>`;
}
function option(action,label,id='',sym=''){
  return `<button data-action="${action}" data-id="${esc(id)}">${sym?icon(sym,17):''}${esc(label)}</button>`;
}
function popup(anchor,html,cls=''){
  pop.className=cls;pop.innerHTML=html;pop.hidden=false;
  const r=anchor.getBoundingClientRect();
  pop.style.left=Math.max(8,Math.min(r.left,innerWidth-pop.offsetWidth-12))+'px';
  pop.style.top=Math.max(8,r.bottom+pop.offsetHeight+12>innerHeight?r.top-pop.offsetHeight-6:r.bottom+6)+'px';
}
function search(){
  show('기록 검색',field('내용, 태그, 채널 또는 날짜',query,120)+'<div id="result"></div>',({text})=>{
    query=text.trim();navigate('search');
  },'모든 결과 보기');
  const input=modal.querySelector('input');
  input.required=false;input.select();
  input.oninput=()=>{
    const val=input.value.trim().toLowerCase();
    const found=data.entries.filter(e=>[e.text,e.day,channelBy(e.ch).name,...e.replies.map(r=>r.text)].some(t=>t.toLowerCase().includes(val)));
    $('#result').innerHTML=found.slice().reverse().slice(0,5).map(e=>`<button data-action="locate" data-id="${e.id}"><time>${e.day} · ${esc(channelBy(e.ch).name)}</time><span>${esc(e.text||'사진')}</span></button>`).join('')||'<p class="quiet">일치하는 기록이 없어요.</p>';
  };
  input.oninput();
}
function newChannel(){
  show('새 채널',field('채널 이름','',16)+`<label>아이콘과 색상</label><div class="choices">${marks.map((name,i)=>`<label><input type="radio" name="style" value="${i}" ${i===0?'checked':''}>${channelIcon({color:i,mark:i})}</label>`).join('')}</div>`,({text,style})=>{
    const name=text.trim();
    if(!name||data.channels.some(c=>c.name===name))return notify('다른 채널 이름을 입력해 주세요.');
    const c={id:uid(),name,color:+style,mark:+style};
    change(()=>data.channels.push(c),()=>navigate(c.id));
  },'채널 만들기');
}
function taskForm(t,initial='',dateForTask=day){
  show(t?'할 일 편집':'할 일 추가',field('할 일',t?.text||initial,300)+`<label>날짜<input name="date" type="date" required value="${t?.day||dateForTask}" min="1000-01-01" max="9999-12-31"></label>`,({text,date})=>{
    if(!text.trim())return notify('할 일을 입력해 주세요.');
    change(()=>{
      const props={text:text.trim(),day:date};
      if(t)Object.assign(t,props,{example:false});
      else data.tasks.push({...props,id:uid(),done:false});
    },()=>{closeModal();notify('할 일을 저장했어요.');});
  });
  if(t)modal.insertAdjacentHTML('beforeend',option('delete-task','할 일 삭제',t.id,'trash'));
}
function edit(e){
  show('기록 수정',`<label>채널<select name="ch">${data.channels.map(c=>`<option value="${c.id}" ${e.ch===c.id?'selected':''}>${esc(c.name)}</option>`).join('')}</select></label>
    <label>날짜<input type="date" name="date" value="${e.day}" min="1000-01-01" max="9999-12-31" required></label>
    <label>내용<textarea rows="5" name="text" maxlength="12000">${esc(e.text)}</textarea></label>
    ${e.photo?'<label><input type="checkbox" name="remove"> 첨부 사진 삭제</label>':''}`,({ch,date,text,remove})=>{
    if(!text.trim()&&(!e.photo||remove))return notify('내용을 입력해 주세요.');
    change(()=>Object.assign(e,{text:text.trim(),ch,day:date,example:false,photo:remove?'':e.photo}),closeModal);
  });
}
function thread(e){
  show('댓글',`<div class="original">${esc(e.text||'사진')}</div><div id="responses">${e.replies.map(r=>`<p><time>${r.day} · ${timeLabel(r.time)}</time>${esc(r.text)}</p>`).join('')}</div>`+field('댓글 쓰기','',1500),({text})=>{
    if(!text.trim())return;
    change(()=>{e.example=false;e.replies.push({text:text.trim(),day:today(),time:stamp()});},()=>thread(e));
  },'등록');
  $('#responses').scrollTop=$('#responses').scrollHeight;
}
function ask(title,desc,apply,after=closeModal,label='삭제'){
  show(title,'<p>'+esc(desc)+'</p>',()=>change(apply,after),label);
}
function settings(){
  show('다이어리 설정',field('다이어리 이름',data.name,24),({text})=>{
    if(text.trim())change(()=>data.name=text.trim(),closeModal);
  });
  modal.insertAdjacentHTML('beforeend',`<div class="settings"><p class="quiet">일기와 사진은 이 브라우저에 저장됩니다. 브라우저 데이터를 지우거나 기기를 바꾸기 전에 백업을 내려받으세요.</p>
    ${option('export','백업 내려받기','','download')}${option('restore','백업 복원','','upload')}
    ${[...data.entries,...data.tasks,...Object.values(data.info)].some(x=>x.example)?option('samples','예시 기록 지우기','','trash'):''}</div>`);
}
function backup(){
  const url=URL.createObjectURL(new Blob([JSON.stringify(data)],{type:'application/json'}));
  const a=document.createElement('a');a.download='bluediary-'+today()+'.json';a.href=url;a.click();
  setTimeout(()=>URL.revokeObjectURL(url),30000);
}
function validate(d){
  const str=x=>typeof x==='string';
  const date=x=>str(x)&&/^\d{4}-\d\d-\d\d$/.test(x)&&dateKey(fromKey(x))===x;
  const validId=x=>str(x)&&/^[\w-]+$/.test(x);
  const unique=arr=>Array.isArray(arr)&&arr.every(x=>validId(x.id))&&new Set(arr.map(x=>x.id)).size===arr.length;
  const note=r=>date(r.day)&&str(r.text)&&str(r.time)&&/^([01]\d|2[0-3]):[0-5]\d$/.test(r.time);
  const image=x=>!x||str(x)&&(x==='morning.webp'||/^data:image\/(png|jpeg|webp|gif);base64,[a-z0-9+/=]+$/i.test(x));
  const index=(x,arr)=>Number.isInteger(x)&&x>=0&&x<arr.length;
  return d.version===1&&str(d.name)&&unique(d.channels)&&d.channels.some(c=>c.id==='life')&&
    d.channels.every(c=>str(c.name)&&index(c.color,colors)&&index(c.mark,marks))&&
    (d.notes===undefined||(d.notes&&typeof d.notes==='object'&&!Array.isArray(d.notes)&&
      Object.entries(d.notes).every(([key,text])=>/^(week|month):/.test(key)&&date(key.split(':').slice(1).join(':'))&&str(text))))&&
    unique(d.entries)&&d.entries.every(e=>note(e)&&d.channels.some(c=>c.id===e.ch)&&image(e.photo)&&Array.isArray(e.replies)&&e.replies.every(note))&&
    unique(d.tasks)&&d.tasks.every(t=>str(t.text)&&date(t.day)&&typeof t.done==='boolean')&&
    d.info&&typeof d.info==='object'&&!Array.isArray(d.info)&&Object.entries(d.info).every(([key,v])=>date(key)&&[undefined,...weather.keys()].includes(v.weather)&&[undefined,...moods.keys()].includes(v.mood));
}
$('#restore').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  try{
    const restored=JSON.parse(await file.text());
    if(!validate(restored))throw new Error();
    ask('백업 복원',`현재 데이터를 백업의 기록 ${restored.entries.length}개와 할 일 ${restored.tasks.length}개로 교체합니다. 기존 데이터가 필요하면 먼저 백업해 주세요.`,()=>data=restored,()=>{channel='life';go(today());},'교체하고 복원');
  }catch{notify('올바른 블루다이어리 백업 파일을 선택해 주세요.');}
};
$('#photo').onchange=async event=>{
  const file=event.target.files[0];event.target.value='';if(!file)return;
  try {
    const img=await createImageBitmap(file);
    const scale=Math.min(1,1800/Math.max(img.width,img.height));
    const canvas=document.createElement('canvas');
    canvas.width=Math.max(1,Math.round(img.width*scale));canvas.height=Math.max(1,Math.round(img.height*scale));
    canvas.getContext('2d').drawImage(img,0,0,canvas.width,canvas.height);
    img.close();photo=canvas.toDataURL('image/webp',.86);composer();
  }catch{notify('사진 파일을 열 수 없어요. 다른 사진을 선택해 주세요.');}
};
function insert(value){
  const el=$('#write');
  el.setRangeText(value,el.selectionStart,el.selectionEnd,'end');
  el.focus();draft=el.value;resizeInput();
}
function openCalendar(){
  month=day.slice(0,7);
  show('날짜 선택','<div id="datepick">'+calendar()+'</div><button data-action="current" class="primary submit">오늘</button>');
}
function dispatch(action,id,anchor){
  const e=entryBy(id),t=data.tasks.find(x=>x.id===id);
  switch(action){
    case 'close':return closeModal();
    case 'menu':return $('#app').classList.toggle(innerWidth<=760?'opened':'collapsed');
    case 'panel':return $('#app').classList.toggle('fold');
    case 'nav':return id==='day'?go(today()):navigate(id);
    case 'calendar':return openCalendar();
    case 'month-prev':case 'month-next': {
      const d=fromKey(month+'-01');
      d.setMonth(d.getMonth()+(action==='month-next'?1:-1));
      month=dateKey(d).slice(0,7);
      if($('#datepick'))$('#datepick').innerHTML=calendar();
      panel();return;
    }
    case 'diary':return navigate(id);
    case 'note':return periodNote();
    case 'new-on-date':return pickWritingDate();
    case 'open-date':return openDate(id);
    case 'current':return planning()?navigate(view,today()):go(today());
    case 'day':return view==='review'||planning()?navigate(view,id):go(id);
    case 'period':period=id;topbar();return stream();
    case 'today':return go(today());
    case 'prev':case 'next':return shiftPeriod(action==='next'?1:-1);
    case 'mood':case 'weather': {
      const isMood=action==='mood';
      return popup(anchor,(isMood?moods:weather).map((name,i)=>option('set-'+action,(isMood?faces:skies)[i]+' '+name,i)).join('')+option('set-'+action,'선택 해제','clear'));
    }
    case 'set-mood':case 'set-weather':return change(()=>{
      const info=data.info[day]??={};
      info.example=false;
      if(id==='clear')delete info[action.slice(4)];else info[action.slice(4)]=+id;
    });
    case 'add-task':return taskForm();
    case 'edit-task':return taskForm(t);
    case 'check':return change(()=>t.done=!t.done);
    case 'delete-task':return ask('할 일 삭제','이 할 일을 삭제할까요?',()=>data.tasks=data.tasks.filter(x=>x!==t));
    case 'sort':reverse=!reverse;return stream();
    case 'save':return change(()=>e.saved=!e.saved);
    case 'entry-menu':return popup(anchor,[['thread','댓글','reply'],['to-task','할 일로 추가','task'],['copy','내용 복사','layers'],['edit','수정','edit'],['delete','삭제','trash']].map(([a,label,s])=>option(a,label,id,s)).join(''));
    case 'edit':return edit(e);
    case 'thread':return thread(e);
    case 'copy':{
      const text=e.day+' · '+channelBy(e.ch).name+'\n'+(e.text||'사진 한 장');
      (navigator.clipboard?.writeText(text)??Promise.reject()).then(()=>notify('기록 내용을 복사했어요.'),()=>show('내용 복사','<textarea readonly rows="6">'+esc(text)+'</textarea>'));
      return;
    }
    case 'to-task':return taskForm(null,e.text.slice(0,300),e.day);
    case 'delete':return ask('기록 삭제','이 기록과 첨부 사진, 댓글을 삭제할까요?',()=>data.entries=data.entries.filter(x=>x!==e));
    case 'lightbox':return show('첨부 사진','<img class="enlarged" alt="첨부 사진 크게 보기" src="'+e.photo+'">');
    case 'search':return search();
    case 'tag':query=id;return navigate('search');
    case 'locate':go(e.day);return document.getElementById('entry-'+e.id).scrollIntoView({block:'center'});
    case 'new-channel':return newChannel();
    case 'channel':return popup(anchor,data.channels.map(c=>`<button data-action="pick" data-id="${c.id}">${channelIcon(c)}${esc(c.name)}</button>`).join('')+option('new-channel','채널 추가','','plus'));
    case 'pick':channel=id;if(channelBy(view))navigate(id);else composer();return $('#write').focus();
    case 'photo':return $('#photo').click();
    case 'remove-photo':photo='';return composer();
    case 'emoji':return popup(anchor,[...'😀😊😍🥰😆🤣😎😴🥹😭😤😌🤔🙌👏👍💙❤️🎉💡☕🌱✨🔥'].filter(c=>c!=='️').map(c=>option('insert',c,c)).join(''),'emoji');
    case 'insert':return insert(id);
    case 'hashtag':return insert(draft&&!/\s$/.test(draft)?' #':'#');
    case 'post':return post();
    case 'settings':return settings();
    case 'export':return backup();
    case 'restore':return $('#restore').click();
    case 'samples':return ask('예시 기록 지우기','처음 제공된 예시 글과 할 일, 날씨, 기분을 지웁니다. 직접 작성하거나 내용을 수정한 기록은 남습니다.',()=>{
      data.entries=data.entries.filter(x=>!x.example);data.tasks=data.tasks.filter(x=>!x.example);
      for(const k of Object.keys(data.info))if(data.info[k].example)delete data.info[k];
    },()=>go(today()));
  }
}
document.addEventListener('click',event=>{
  const anchor=event.target.closest('[data-action]');
  pop.hidden=true;
  if(anchor)dispatch(anchor.dataset.action,anchor.dataset.id,anchor);
  else if(event.target===modal){
    const r=modal.getBoundingClientRect();
    if(event.clientX<r.left||event.clientX>r.right||event.clientY<r.top||event.clientY>r.bottom)closeModal();
  }
});
document.addEventListener('input',event=>{
  if(event.target.id==='write'){draft=event.target.value;resizeInput();}
});
document.addEventListener('keydown',event=>{
  if(event.isComposing||event.keyCode===229||!data)return;
  if(event.key==='Escape'){
    pop.hidden=true;$('#app').classList.remove('opened');
  }
  if(modal.open)return;
  if((event.metaKey||event.ctrlKey)&&event.key.toLowerCase()==='k'){event.preventDefault();search();}
  if(event.target.id==='write'&&event.key==='Enter'&&!event.shiftKey&&(innerWidth>760||event.ctrlKey||event.metaKey)){
    event.preventDefault();post();
  }
});
modal.addEventListener('cancel',event=>{event.preventDefault();closeModal();});
window.addEventListener('resize',()=>{pop.hidden=true;resizeInput();});
$('#scroll').onscroll=()=>pop.hidden=true;
async function init(){
  database=await openStore();
  const record=await readStore();
  data=record?.data||seed();revision=record?.revision||0;
  if(!record)await change(()=>{});
  render();
}
init().catch(()=>$('#stream').innerHTML='<p>기록 저장소를 열 수 없어요. 브라우저에서 사이트 데이터 저장을 허용한 뒤 새로고침해 주세요.</p>');
