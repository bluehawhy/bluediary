'use strict';

const locations = [
  ['서울',37.5665,126.9780],['부산',35.1796,129.0756],['대구',35.8714,128.6014],
  ['인천',37.4563,126.7052],['광주',35.1595,126.8526],['대전',36.3504,127.3845],
  ['울산',35.5384,129.3114],['세종',36.4800,127.2890],['제주',33.4996,126.5312],
  ['수원',37.2636,127.0286],['강릉',37.7519,128.8761],['춘천',37.8813,127.7300],
  ['전주',35.8242,127.1480],['청주',36.6424,127.4890],['창원',35.2280,128.6811],
  ['포항',36.0190,129.3435],['경주',35.8562,129.2247],['서귀포',33.2541,126.5601]
].map(([name,lat,lon])=>({name,lat,lon}));

const defaults = {place:locations[0],firstDay:1,home:'day',weather:true,photos:true,enter:true,mini:false,panel:true};
const prefs = () => data?.preferences??defaults;
const weekOffset = key => (fromKey(key).getDay()+7-prefs().firstDay)%7;
const weekOrder = () => Array.from({length:7},(_,i)=>(prefs().firstDay+i)%7);
function validPlace(p){
  return p&&typeof p.name==='string'&&p.name.trim().length>0&&p.name.length<=80&&
    Number.isFinite(p.lat)&&Number.isFinite(p.lon)&&Math.abs(p.lat)<=90&&Math.abs(p.lon)<=180;
}
function validPreferences(p){
  return p===undefined||p&&validPlace(p.place)&&[0,1].includes(p.firstDay)&&['day','week','month'].includes(p.home)&&
    ['weather','photos','enter','panel','mini'].every(k=>typeof p[k]==='boolean');
}
function radioRow(label,key,options){
  return `<fieldset class="preference-row"><legend>${label}</legend><div class="segments">${options.map(([value,text])=>
    `<label><input type="radio" name="${key}" value="${value}" ${prefs()[key]===value?'checked':''}><span>${text}</span></label>`).join('')}</div></fieldset>`;
}
function settingSwitch(key,label,detail=''){
  return `<label class="preference-row toggle"><span>${label}${detail?'<small>'+detail+'</small>':''}</span>
    <input type="checkbox" role="switch" name="${key}" ${prefs()[key]?'checked':''}></label>`;
}
function placeSearch(form){
  const selected=form.querySelector('#chosen-place'), input=form.querySelector('#city-search');
  const choices=form.querySelector('#city-list'), edit=form.querySelector('#city-editor');
  const caption=form.querySelector('#city-message');
  let place=prefs().place, request;
  function choose(p){
    request?.abort();
    place=p;selected.querySelector('strong').textContent=place.name;
    edit.hidden=true;selected.setAttribute('aria-expanded','false');
    selected.focus();
  }
  function showPlaces(rows){
    choices.replaceChildren();
    rows.forEach(p=>{
      const b=document.createElement('button');
      b.type='button';b.textContent=p.name;
      if(p.area){
        const small=document.createElement('small');
        small.textContent=p.area;b.append(small);
      }
      b.onclick=()=>choose({name:p.name,lat:p.lat,lon:p.lon});
      choices.append(b);
    });
  }
  function localResults(){
    request?.abort();request=null;
    const query=input.value.trim().replace(/(특별자치도|광역시|특별시|시)$/,'');
    const rows=locations.filter(p=>p.name.includes(query));
    caption.textContent=rows.length?'주요 지역':'검색 버튼으로 다른 지역을 찾아보세요.';
    showPlaces(rows);
  }
  async function find(){
    const name=input.value.trim();
    if(name.length<2){caption.textContent='지역명을 두 글자 이상 입력해 주세요.';input.focus();return;}
    request?.abort();
    const current=request=new AbortController();
    const timeout=setTimeout(()=>current.abort(),8000);
    caption.textContent='지역을 찾고 있어요…';
    async function lookup(term){
      const params=new URLSearchParams({name:term,language:'ko',count:'12',countryCode:'KR'});
      const response=await fetch('https://geocoding-api.open-meteo.com/v1/search?'+params,
        {signal:current.signal,referrerPolicy:'no-referrer',credentials:'omit'});
      if(!response.ok)throw new Error();
      const json=await response.json();
      return (json.results||[]).map(r=>({
        name:r.name,area:[r.admin1,r.admin2].filter(x=>x&&x!==r.name).join(' '),
        lat:r.latitude,lon:r.longitude
      })).filter(validPlace);
    }
    try{
      // Two-character searches only match exact names. Include city and
      // county forms so villages with the same name do not hide the city.
      const terms=/^[가-힣]{2}$/.test(name)?[name+'시',name+'군',name]:[name];
      const responses=await Promise.allSettled(terms.map(lookup));
      if(request!==current)return;
      const results=responses.filter(r=>r.status==='fulfilled');
      if(!results.length)throw new Error();
      const rows=locations.filter(p=>p.name===name);
      for(const r of results.flatMap(result=>result.value)){
        if(!rows.some(p=>p.name===r.name&&Math.abs(r.lat-p.lat)+Math.abs(r.lon-p.lon)<.1))rows.push(r);
      }
      caption.textContent=rows.length?'검색 결과':'찾은 지역이 없어요. 시·군·구 이름을 확인해 주세요.';
      showPlaces(rows);
    }catch{
      if(request===current){
        showPlaces(locations);
        caption.textContent='지역을 불러오지 못했어요. 주요 지역에서 선택해 주세요.';
      }
    }finally{clearTimeout(timeout);}
  }
  selected.onclick=()=>{
    edit.hidden=!edit.hidden;selected.setAttribute('aria-expanded',String(!edit.hidden));
    if(!edit.hidden){input.value='';localResults();input.focus();edit.scrollIntoView({block:'nearest'});}
  };
  input.oninput=localResults;
  input.onkeydown=event=>{
    if(event.key==='Enter'&&!event.isComposing){event.preventDefault();find();}
  };
  form.querySelector('#city-find').onclick=find;
  return ()=>place;
}
function settings(){
  const old=prefs();
  const examples=[...data.entries,...data.tasks,...Object.values(data.info)].some(x=>x.example);
  const content=`<div class="preference-body">
    <section class="profile-edit">${sticker(14)}${field('다이어리 이름',data.name,24)}</section>
    <section><h3>${sticker(3)}다이어리</h3>
      ${radioRow('시작 화면','home',[['day','일간'],['week','주간'],['month','월간']])}
      ${radioRow('한 주의 시작','firstDay',[[0,'일요일'],[1,'월요일']])}
      ${settingSwitch('photos','월간 사진 미리보기')}
      ${settingSwitch('enter','Enter로 기록 저장','PC에서 끄면 Ctrl 또는 ⌘ + Enter로 저장해요.')}
      <div class="desktop-options">${settingSwitch('panel','오른쪽 정보 패널')}${settingSwitch('mini','작은 달력 표시','일간·주간 화면의 오른쪽에 표시해요.')}</div>
    </section>
    <section><h3>${sticker(15)}날씨</h3>
      <div class="preference-row"><span>날씨 위치</span>
        <button type="button" id="chosen-place" aria-expanded="false" aria-controls="city-editor"><strong>${esc(old.place.name)}</strong>${icon('down',16)}</button></div>
      <div id="city-editor" hidden>
        <div class="city-search"><input id="city-search" type="search" maxlength="60" autocomplete="off" placeholder="국내 시·군·구 검색" aria-label="날씨 지역 검색"><button type="button" id="city-find">검색</button></div>
        <p id="city-message" role="status"></p><div id="city-list"></div>
      </div>
      ${settingSwitch('weather','날씨 자동 조회','직접 선택한 날씨는 그대로 유지해요.')}
    </section>
    <section class="settings"><h3>${sticker(4)}데이터 관리</h3>
      <p class="quiet">기록과 사진은 현재 브라우저에 저장돼요. 기기를 바꾸기 전에 백업을 내려받으세요.</p>
      ${option('export','백업 내려받기','','download')}${option('restore','백업 복원','','upload')}
      ${examples?option('samples','예시 기록 지우기','','trash'):''}
      <p class="credits"><a href="https://open-meteo.com/" target="_blank" rel="noopener noreferrer">Open-Meteo</a> · <a href="https://www.geonames.org/" target="_blank" rel="noopener noreferrer">GeoNames</a> · <a href="https://creativecommons.org/licenses/by/4.0/" rel="noopener noreferrer" target="_blank">CC BY 4.0</a><br>날씨 코드를 한글과 그림으로 표시합니다.</p>
    </section>
    </div>`;
  show('다이어리 설정',content,values=>{
    const name=values.text.trim();
    if(!name)return notify('다이어리 이름을 입력해 주세요.');
    const preferences={place:getPlace(),firstDay:Number(values.firstDay),home:values.home};
    for(const key of ['weather','photos','enter','panel','mini'])preferences[key]=values[key]==='on';
    if(!preferences.panel)preferences.mini=form.querySelector('input[name=mini]').checked;
    if(!validPreferences(preferences))return notify('설정값을 확인해 주세요.');
    change(()=>{
      data.name=name;
      data.preferences=preferences;
    },()=>{
      closeModal();
      if(old.home!==preferences.home)navigate(preferences.home);
      notify('설정을 저장했어요.');
    });
  },'설정 저장');
  const form=modal.querySelector('form');
  const getPlace=placeSearch(form);
  form.querySelectorAll('button[data-action]').forEach(b=>b.type='button');
  form.querySelector('input[name=panel]').onchange=event=>{
    form.querySelector('input[name=mini]').disabled=!event.target.checked;
  };
  form.querySelector('input[name=mini]').disabled=!old.panel;
  modal.querySelector('[data-action=close]').focus({preventScroll:true});
  modal.scrollTop=0;
}
