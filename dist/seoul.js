'use strict';

// All diary dates and weather queries use the same Seoul clock, including abroad.
const seoulClock = new Intl.DateTimeFormat('sv-SE',{
  timeZone:'Asia/Seoul',year:'numeric',month:'2-digit',day:'2-digit',
  hour:'2-digit',minute:'2-digit',hourCycle:'h23'
});
const today = () => seoulClock.format(new Date()).slice(0,10);
const stamp = () => seoulClock.format(new Date()).slice(-5);
const weather = ['맑음','구름 조금','흐림','비','눈','바람','안개','소나기','뇌우','구름 많음'];
const skies = ['☀️','🌤️','☁️','🌧️','❄️','🌬️','🌫️','🌦️','⛈️','🌥️'];
const attribution = () => prefs().weather?`<a class="weather-source" href="https://open-meteo.com/" target="_blank" rel="noopener noreferrer">${esc(prefs().place.name)} 날씨 · Open-Meteo</a>`:'';
let weatherCache = new Map();
let pendingWeather = new Map();

function skyIndex(code){
  if(code===0)return 0;
  if(code===1)return 1;
  if(code===2)return 9;
  if(code===3)return 2;
  if([45,48].includes(code))return 6;
  if([51,53,55,56,57,61,63,65,66,67].includes(code))return 3;
  if([71,73,75,77,85,86].includes(code))return 4;
  if([80,81,82].includes(code))return 7;
  if([95,96,99].includes(code))return 8;
  return null;
}
function manualSky(key){
  const info=data.info[key];
  // The original sample diary stored clear skies as an example.
  return info?.example?undefined:info?.weather;
}
function weatherSlot(key){
  return `<span class="sky" data-seoul="${key}"></span>`;
}
function weatherMenu(){
  const record=weatherCache.get(day);
  const auto=manualSky(day)==null;
  const place=prefs().place.name;
  return `<div class="sky-options"><strong>${esc(place)} 날씨</strong>
    ${option('set-weather',prefs().weather?place+(auto?' 자동 적용 중':' 자동으로 변경'):'직접 선택 해제','clear','sun')}
    ${record?.error?option('retry-weather','다시 불러오기'):''}
    <small>직접 선택</small>${weather.map((name,i)=>option('set-weather',skies[i]+' '+name,i)).join('')}
    ${option('settings','날씨 위치 설정','','settings')}${attribution()}</div>`;
}
function paintWeather(){
  const now=today(), place=prefs().place.name;
  for(const el of document.querySelectorAll('[data-seoul]')){
    const key=el.dataset.seoul, full=el.closest('[data-action=weather]');
    const manual=manualSky(key), record=weatherCache.get(key);
    const sky=manual??record?.index;
    const temp=manual==null&&Number.isFinite(record?.temp)?' '+Math.round(record.temp)+'°C':'';
    const range=key>move(now,15)||key<'1940-01-01';
    const source=place+(key>now?' 예보':key===now?' 현재':' 일별');
    let label;
    if(sky!=null){
      label=(manual!=null?'직접 선택':source)+' · '+weather[sky]+temp;
      el.textContent=skies[sky]+(full?' '+(manual!=null?'직접':key>now?source:place)+' · '+weather[sky]+temp:'');
    }else if(!prefs().weather){
      label='날씨 직접 선택';
      el.textContent=full?'날씨':'';
    }else{
      label=place+' 날씨 '+(range?'제공 범위 밖':record?.error?'조회 실패':record?'자료 없음':'조회 중');
      el.textContent=full?place+' · '+(range||record&&!record.error?'자료 없음':record?.error?'다시 시도':'조회 중'):'';
    }
    el.title=label;
    if(full)full.setAttribute('aria-label',label+' · 날씨 설정');
    const cell=el.closest('.planner-day');
    if(cell){
      cell.dataset.baseLabel??=cell.getAttribute('aria-label');
      cell.setAttribute('aria-label',cell.dataset.baseLabel+(sky==null?'':', '+label));
    }
  }
}

// Cache API data separately from private entries and manual choices. Query a
// rolling window at once. Older views request only the relevant calendar month.
function requestWeather(archiveMonth,now){
  // An older response can only update the cache for its own location.
  const cache=weatherCache, requests=pendingWeather;
  const cacheKey=archiveMonth||now;
  if(pendingWeather.has(cacheKey))return pendingWeather.get(cacheKey);
  const archive=!!archiveMonth;
  const start=archive?archiveMonth+'-01':move(now,-60);
  const end=archive?bounds(start,'month').end:move(now,15);
  const url=new URL(archive?'https://archive-api.open-meteo.com/v1/archive':'https://api.open-meteo.com/v1/forecast');
  url.search=new URLSearchParams({
    latitude:prefs().place.lat,longitude:prefs().place.lon,timezone:'Asia/Seoul',daily:'weather_code',
    ...(archive?{start_date:start,end_date:end}:{current:'temperature_2m,weather_code',past_days:'60',forecast_days:'16'})
  });
  const controller=new AbortController();
  const timeout=setTimeout(()=>controller.abort(),9000);
  const promise=fetch(url,{credentials:'omit',referrerPolicy:'no-referrer',signal:controller.signal})
    .then(response=>{if(!response.ok)throw new Error();return response.json();})
    .then(({current,daily})=>{
      if(!Array.isArray(daily?.time)||!Array.isArray(daily.weather_code))throw new Error();
      const byDay=new Map(daily.time.map((key,i)=>[key,skyIndex(daily.weather_code[i])]));
      if(!archive&&(!byDay.has(now)||today()!==now))throw new Error();
      const expires=Date.now()+(archive?86400000:900000);
      for(let key=start;key<=end;key=move(key,1)){
        if(archive&&key>=move(now,-60))break;
        const live=key===now&&current?.time?.slice(0,10)===now;
        cache.set(key,{index:key===now?(live?skyIndex(current.weather_code):null):byDay.get(key),
          temp:live?current.temperature_2m:null,expires});
      }
    })
    .catch(()=>{
      for(let key=start;key<=end;key=move(key,1)){
        if(archive&&key>=move(now,-60))break;
        cache.set(key,{error:true,expires:Date.now()+60000});
      }
    }).finally(()=>{
      clearTimeout(timeout);requests.delete(cacheKey);if(cache===weatherCache)paintWeather();
    });
  pendingWeather.set(cacheKey,promise);
  return promise;
}
let activeForecast='';
function syncWeather(){
  const now=today();
  if(!data)return;
  const {place,weather:enabled}=prefs();
  const scope=[now,place.lat,place.lon,enabled].join('/');
  if(scope!==activeForecast){
    activeForecast=scope;
    weatherCache=new Map();
    pendingWeather=new Map();
  }
  if(!enabled)return paintWeather();
  const batches=new Set();
  for(const el of document.querySelectorAll('[data-seoul]')){
    const key=el.dataset.seoul;
    if(manualSky(key)!=null||key>move(now,15)||key<'1940-01-01')continue;
    const cached=weatherCache.get(key);
    if(cached?.expires>Date.now())continue;
    weatherCache.delete(key);
    batches.add(key<move(now,-60)?key.slice(0,7):'');
  }
  paintWeather();
  for(const batch of batches)requestWeather(batch,now);
}
window.addEventListener('online',()=>{
  for(const [key,record] of weatherCache)if(record.error)weatherCache.delete(key);
  syncWeather();
});
document.addEventListener('visibilitychange',()=>{if(!document.hidden)syncWeather();});
setInterval(()=>{if(!document.hidden)syncWeather();},60000);
