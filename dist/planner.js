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

// Week keys are Mondays, even when January 1 falls inside the week.
function bounds(key,mode){
  const d=fromKey(key);
  if(mode==='week'){
    const start=move(key,-((d.getDay()+6)%7));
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
  const key=view+':'+start;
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
  const weekly=view==='week';
  const preview=entries.find(e=>e.saved)||entries[0];
  const second=weekly&&entries.find(e=>e!==preview);
  const picture=entries.find(e=>e.photo)?.photo;
  const mood=faces[info.mood]||'';
  const text=preview?.text|| (picture?'사진':tasks[0]?.text);
  const c=preview&&channelBy(preview.ch);
  const hints=[dateLabel(key),mood,text,entries.length?'기록 '+entries.length+'개':'',tasks.length?'할 일 '+tasks.length+'개':''].filter(Boolean).join(' · ');
  return `<button data-action="open-date" data-id="${key}" class="planner-day dow${dow} ${key===today()?'is-today':''} ${key===day?'is-picked':''}" aria-label="${esc(hints)}">
      <span class="day-number"><b>${d.getDate()}</b>${weekly?'<span>'+weekdays[dow]+'요일</span>':''}</span>
      <span class="day-status">${weatherSlot(key)}<span class="planner-mood">${mood}</span></span>
      ${picture?`<img class="day-photo" alt="" loading="lazy" src="${picture}">`:''}
      <span class="day-lines">
        ${text?`<span class="line-preview">${c?channelIcon(c):sticker(6)}<span>${esc(text.slice(0,140))}</span></span>`:weekly?'<span class="write-hint">기록 남기기</span>':''}
        ${second?`<span class="line-preview">${channelIcon(channelBy(second.ch))}<span>${esc((second.text||'사진').slice(0,140))}</span></span>`:''}
      </span>
      <span class="mini-stats">${entries.length> (weekly?2:1)?'<span>+'+(entries.length-(weekly?2:1))+'</span>':''}
        ${tasks.length?`<span class="task-tally">${icon('task',14)}${tasks.filter(t=>t.done).length}/${tasks.length}</span>`:''}</span>
      ${weekly?icon('edit',16):''}</button>`;
}
function monthGrid(start,end,dates){
  const lead=(fromKey(start).getDay()+6)%7;
  const extra=(7-(lead+dates.size)%7)%7;
  const filler=(key,n)=>`<span class="outside">${fromKey(move(key,n)).getDate()}</span>`;
  return `<div class="month-grid">
    ${[...'월화수목금토일'].map((w,i)=>`<b class="dow${(i+1)%7}">${w}</b>`).join('')}
    ${Array.from({length:lead},(_,i)=>filler(start,i-lead)).join('')}
    ${[...dates].map(([key,row])=>dayPreview(key,row)).join('')}
    ${Array.from({length:extra},(_,i)=>filler(end,i+1)).join('')}</div>`;
}
function planner(){
  const {start,end,dates}=plannerData();
  const weekly=view==='week', note=data.notes?.[view+':'+start];
  const title=diaryViews[view].label+' 메모';
  const count=[...dates.values()].filter(row=>row.entries.length).length;
  return `<div class="cover planner-cover">
    <button class="date" data-action="calendar" title="날짜 선택">${plannerTitle(start,end)}</button>
    <div class="row"><button data-action="note">${icon('edit',15)}${title} ${note?'수정':'쓰기'}</button></div>${attribution}</div>
    ${note?`<button class="paper" data-action="note"><strong>${title}</strong><span>${esc(note)}</span></button>`:''}
    <div class="sectionline planner-heading"><h2>${weekly?'주간':'월간'} 다이어리</h2>
      <span>${count}일 기록</span>
      <button data-action="new-on-date">${icon('plus',17)}날짜별 글쓰기</button></div>
    ${weekly?`<div class="week-list">${[...dates].map(([key,row])=>dayPreview(key,row)).join('')}</div>`:monthGrid(start,end,dates)}`;
}
function monthPanel(){
  const {dates}=plannerData();
  const rows=[...dates.values()];
  const all=rows.flatMap(x=>x.entries);
  const totals=new Map();
  for(const e of all)totals.set(e.ch,(totals.get(e.ch)||0)+1);
  const tasks=rows.flatMap(x=>x.tasks);
  const photos=all.filter(e=>e.photo);
  return `<section><div class="sectionline"><b>이달의 기록</b><span class="count">${all.length}개</span></div>
      ${[...totals].sort((a,b)=>b[1]-a[1]).map(([id,n])=>{
        const c=channelBy(id);
        return `<button class="summary-line" data-action="nav" data-id="${id}">${channelIcon(c)}${esc(c.name)}<span>${n}개</span></button>`;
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
