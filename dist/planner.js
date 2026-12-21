'use strict';

// Each image occupies one cell in a 4 × 4 transparent WebP sheet.
function sticker(i){
  const x=i%4, y=Math.floor(i/4);
  return `<span aria-hidden="true" class="sticker" style="background-position:${x*100/3}% ${y*100/3}%"></span>`;
}
const diaryViews = {
  day:{label:'일간',image:1,unit:'날',now:'오늘'},
  week:{label:'주간',image:2,unit:'주',now:'이번 주'},
  month:{label:'월간',image:3,unit:'달',now:'이번 달'}
};
const planning = ()=>view==='week'||view==='month';
function diaryTabs(){
  return `<div class="diary-tabs" role="group" aria-label="다이어리 보기">${Object.entries(diaryViews).map(([key,option])=>
    `<button data-action="diary" data-id="${key}" aria-pressed="${key===view}">${sticker(option.image)}${option.label}</button>`
  ).join('')}</div>`;
}

// Keep weekly notes keyed to the Monday within the displayed week. This
// preserves previous backups and the six shared days when the start changes.
function noteKey(start){
  return view+':'+(view==='week'&&prefs().firstDay===0?move(start,1):start);
}
function bounds(key,mode){
  const d=fromKey(key);
  if(mode==='week'){
    const start=move(key,-weekOffset(key));
    return {start,end:move(start,6)};
  }
  if(mode==='month'){
    return {start:key.slice(0,7)+'-01',end:dateKey(new Date(d.getFullYear(),d.getMonth()+1,0,12))};
  }
  return {start:key,end:key};
}
function offsetDay(key,mode,step){
  if(mode!=='month')return move(key,(mode==='week'?7:1)*step);
  const d=fromKey(key),num=d.getDate();
  d.setDate(1);
  d.setMonth(d.getMonth()+step);
  d.setDate(Math.min(num,new Date(d.getFullYear(),d.getMonth()+1,0).getDate()));
  return dateKey(d);
}
function plannerTitle(start,end){
  const a=fromKey(start), b=fromKey(end);
  if(view==='month')return a.getFullYear()+'년 '+(a.getMonth()+1)+'월';
  const md=d=>(d.getMonth()+1)+'월 '+d.getDate()+'일';
  return md(a)+' – '+(a.getMonth()===b.getMonth()?b.getDate()+'일':md(b));
}
function periodNote(){
  const {start,end}=bounds(day,view);
  const key=noteKey(start);
  const note=data.notes?.[key]||'';
  const title=diaryViews[view].label+' 메모';
  show(title,`<p class="quiet">${plannerTitle(start,end)}</p>
    <label><textarea autofocus name="text" aria-label="${title}" rows="9" maxlength="12000" placeholder="${view==='week'?'한 주':'한 달'} 동안 기억하고 싶은 일과 계획을 적어 보세요.">${esc(note)}</textarea></label>`,
    ({text})=>change(()=>{
      data.notes??={};
      if(text.trim())data.notes[key]=text.trim();else delete data.notes[key];
    },()=>{closeModal();notify(text.trim()?'메모를 저장했어요.':'메모를 비웠어요.');}));
}
function plannerData(){
  const {start,end}=bounds(day,view);
  const dates=new Map();
  for(let k=start;k<=end;k=move(k,1)){
    dates.set(k,{entries:[],tasks:[],info:data.info[k]||{}});
    if(k===end)break;
  }
  for(const item of data.entries)dates.get(item.day)?.entries.push(item);
  for(const task of data.tasks)dates.get(task.day)?.tasks.push(task);
  for(const row of dates.values())row.entries.sort((a,b)=>a.time.localeCompare(b.time));
  return {start,end,dates};
}
function dayPreview(key,row){
  const {entries,info,tasks}=row;
  const d=fromKey(key), dow=d.getDay();
  const preview=entries.find(e=>e.saved)||entries[0];
  const second=entries.find(e=>e!==preview);
  const picture=entries.find(e=>e.photo)?.photo;
  const mood=faces[info.mood]||'';
  const text=preview?.text|| (picture?'사진':tasks[0]?.text);
  const c=preview&&channelBy(preview.ch);
  const hints=[dateLabel(key),mood,text,entries.length?'기록 '+entries.length+'개':'',tasks.length?'할 일 '+tasks.length+'개':''].filter(Boolean).join(' · ');
  return `<button data-action="open-date" data-id="${key}" class="planner-day dow${dow} ${key===today()?'is-today':''} ${key===day?'is-picked':''}" aria-label="${esc(hints)}">
      <span class="day-number"><b>${d.getDate()}</b><span>${weekdays[dow]}요일</span></span>
      <span class="day-status">${weatherSlot(key)}<span class="planner-mood">${mood}</span></span>
      ${picture?`<img class="day-photo" alt="" loading="lazy" src="${picture}">`:''}
      <span class="day-lines">
        ${text?`<span class="line-preview">${c?channelIcon(c):sticker(6)}<span>${esc(text.slice(0,140))}</span></span>`:'<span class="write-hint">기록 남기기</span>'}
        ${second?`<span class="line-preview">${channelIcon(channelBy(second.ch))}<span>${esc((second.text||'사진').slice(0,140))}</span></span>`:''}
      </span>
      <span class="mini-stats">${entries.length>2?'<span>+'+(entries.length-2)+'</span>':''}
        ${tasks.length?`<span class="task-tally">${icon('task',14)}${tasks.filter(t=>t.done).length}/${tasks.length}</span>`:''}</span>
      ${icon('edit',16)}</button>`;
}
const monthTitles=['January','February','March','April','May','June','July','August','September','October','November','December'];
function monthCell(key,{entries,tasks,info}){
  const d=fromKey(key);
  const main=entries.find(e=>e.saved)||entries[0];
  const photo=prefs().photos&&(main?.photo||entries.find(e=>e.photo)?.photo);
  const text=main?.text||(main?'사진':tasks[0]?.text);
  const channel=main?channelBy(main.ch):null;
  const mood=faces[info.mood]||'';
  const hints=[dateLabel(key),mood,text,entries.length?'기록 '+entries.length+'개':'',tasks.length?'할 일 '+tasks.length+'개':''].filter(Boolean).join(' · ');
  const count=entries.length>1?'<small class="more-count">+'+(entries.length-1)+'</small>':'';
  const todayClass=key===today()?'is-today':'';
  const selected=key===day?'is-picked':'';
  const tone=channel?colors[channel.color]:'#627796';
  return `<button class="planner-day month-cell dow${d.getDay()} ${todayClass} ${selected} ${photo?'with-photo':''}"
      data-action="open-date" data-id="${key}" style="--tone:${tone}" aria-label="${esc(hints)}" title="${esc(hints.slice(0,160))}">
      <span class="cell-head"><b>${d.getDate()}</b><span class="cell-mood">${mood}</span>${weatherSlot(key)}</span>
      ${photo?`<span class="cell-photo"><img src="${photo}" alt="" loading="lazy">${count}</span>`:
        text?`<span class="cell-note"><span class="cell-note-top">${channel?channelIcon(channel):sticker(6)}${count}</span><span class="cell-copy">${esc(text.trim().slice(0,75))}</span></span>`:
        '<span class="empty-plus">'+icon('plus',18)+'</span>'}
      ${tasks.length?`<span class="task-mark ${tasks.every(t=>t.done)?'complete':''}">${icon('check',10)}</span>`:''}
    </button>`;
}
function monthlyPage(start,end,dates,note,count){
  const date=fromKey(start), m=date.getMonth();
  const season=Math.floor(((m+10)%12)/3);
  const lead=weekOffset(start), extra=(7-(lead+dates.size)%7)%7;
  function outside(key,n){
    const value=move(key,n);
    return `<button class="outside-month" data-action="day" data-id="${value}" aria-label="${dateLabel(value)}로 이동">${fromKey(value).getDate()}</button>`;
  }
  const entries=[...dates.values()].reduce((sum,row)=>sum+row.entries.length,0);
  return `<div class="month-sheet season-${season}">
    <div class="month-art">
      <button class="month-title" data-action="calendar" title="날짜 선택" aria-label="${plannerTitle(start,end)} 날짜 선택">
        <span class="year">${date.getFullYear()}년</span>
        <span class="month-title-line"><b>${m+1}월</b><em lang="en">${monthTitles[m]}</em></span>
      </button>
      <div class="month-totals">${count}일 기록<span>·</span>일기 ${entries}개</div>
      ${attribution()}
    </div>
    <div class="month-actions">
      <button data-action="note">${sticker(1)}월간 메모 ${note?'수정':'쓰기'}</button>
      <button data-action="new-on-date">${icon('plus',16)}날짜별 글쓰기</button>
    </div>
    ${note?`<button class="paper" data-action="note"><span>${esc(note)}</span></button>`:''}
    <div class="month-page" aria-label="월간 다이어리">
      ${weekOrder().map(i=>`<b class="day-title dow${i}">${weekdays[i]}</b>`).join('')}
      ${Array.from({length:lead},(_,i)=>outside(start,i-lead)).join('')}
      ${[...dates].map(([key,row])=>monthCell(key,row)).join('')}
      ${Array.from({length:extra},(_,i)=>outside(end,i+1)).join('')}
    </div>
  </div>`;
}
function planner(){
  const {start,end,dates}=plannerData();
  const note=data.notes?.[noteKey(start)];
  const title=diaryViews[view].label+' 메모';
  const count=[...dates.values()].filter(row=>row.entries.length).length;
  if(view==='month')return monthlyPage(start,end,dates,note,count);
  return `<div class="cover planner-cover">
    <button class="date" data-action="calendar" title="날짜 선택">${plannerTitle(start,end)}</button>
    <div class="row"><button data-action="note">${icon('edit',15)}${title} ${note?'수정':'쓰기'}</button></div>${attribution()}</div>
    ${note?`<button class="paper" data-action="note"><strong>${title}</strong><span>${esc(note)}</span></button>`:''}
    <div class="sectionline planner-heading"><h2>주간 다이어리</h2>
      <span>${count}일 기록</span>
      <button data-action="new-on-date">${icon('plus',17)}날짜별 글쓰기</button></div>
    <div class="week-list">${[...dates].map(([key,row])=>dayPreview(key,row)).join('')}</div>`;
}
function monthPanel(){
  const {dates}=plannerData();
  const rows=[...dates.values()];
  const all=rows.flatMap(x=>x.entries);
  const totals=new Map();
  for(const e of all)totals.set(e.ch,(totals.get(e.ch)||0)+1);
  const tasks=rows.flatMap(x=>x.tasks);
  const photos=prefs().photos?all.filter(e=>e.photo):[];
  return `<section><div class="sectionline"><b>이달의 기록</b><span class="count">${all.length}개</span></div>
      ${[...totals].sort((a,b)=>b[1]-a[1]).map(([id,n])=>{
        const c=channelBy(id);
        return `<button class="summary-line" data-action="nav" data-id="${id}">${channelIcon(c)}${esc(c.name)}<span class="channel-meter"><i style="width:${100*n/all.length}%;background:${colors[c.color]}"></i></span><span>${n}개</span></button>`;
      }).join('')||'<p class="quiet">이달의 첫 기록을 남겨 보세요.</p>'}</section>
    <section><div class="sectionline"><b>이달의 할 일</b><span class="count">${tasks.filter(t=>t.done).length}/${tasks.length}</span>${button('add-task','plus','할 일 추가')}</div>
      ${taskRows(tasks)}</section>
    ${photos.length?`<section><div class="sectionline"><b>이달의 사진</b></div><div class="month-photos">${photos.map(e=>`<button data-action="locate" data-id="${e.id}"><img alt="${e.day} 사진" src="${e.photo}" loading="lazy"></button>`).join('')}</div></section>`:''}`;
}
function pickWritingDate(){
  const {start,end}=bounds(day,view);
  show('날짜별 글쓰기',`<label>기록할 날짜<input type="date" name="date" value="${day}" min="${start}" max="${end}" required></label>`,({date})=>openDate(date),'일간 다이어리 열기');
}
function openDate(key){
  go(key);
  $('#write')?.focus({preventScroll:true});
}
