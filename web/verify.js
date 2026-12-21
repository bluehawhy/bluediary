(() => {
  'use strict';
  const parts = /^#([A-Za-z0-9_-]{32})\.([A-Za-z0-9_-]{43})$/.exec(location.hash);
  history.replaceState(null, '', location.pathname);
  const title = document.getElementById('title');
  const detail = document.getElementById('detail');
  const retry = document.getElementById('retry');
  const fallback = '다른 브라우저나 기기에서 메일을 열었다면 인증을 요청한 다이어리 창에 메일의 6자리 번호를 입력해 주세요.';
  let channel, timer, repeat;
  function stop() {
    clearTimeout(timer);
    clearInterval(repeat);
    channel?.close();
    channel = null;
  }
  function show(heading, body, again = false) {
    stop();
    title.textContent = heading;
    detail.textContent = body;
    retry.hidden = !again;
  }
  function connect() {
    stop();
    if (!parts) {
      show('링크를 확인해 주세요', '메일의 이메일 인증하기 버튼을 다시 누르거나 원래 창에 6자리 번호를 입력해 주세요.');
      return;
    }
    if (window.top !== window || !('BroadcastChannel' in window)) {
      show('인증번호로 계속해 주세요', fallback);
      return;
    }
    show('인증을 요청한 창을 찾고 있어요', '인증을 요청한 다이어리 창을 열어 두세요.');
    try {
      channel = new BroadcastChannel('bluediary-mail-' + parts[1]);
      channel.onmessage = ({data}) => {
        switch (data) {
          case 'checking':
            clearInterval(repeat);
            clearTimeout(timer);
            title.textContent = '인증을 확인하고 있어요';
            timer = setTimeout(() => show('다이어리 창을 확인해 주세요', '원래 창에서 인증 결과를 확인해 주세요.'), 48000);
            break;
          case 'verified':
            show('이메일 인증을 마쳤어요', '이 탭을 닫고 원래 다이어리 창으로 돌아가 동기화 결과를 확인해 주세요.');
            break;
          case 'missing':
            show('이메일에 연결된 다이어리가 없어요', '원래 창에서 다른 이메일을 입력하거나 새 다이어리를 만들어 주세요.');
            break;
          case 'expired':
            show('링크를 사용할 수 없어요', '이미 사용했거나 만료된 링크예요. 원래 창에서 새 인증 메일을 요청해 주세요.');
            break;
          case 'failed':
            show('인증을 마치지 못했어요', '원래 창의 안내를 확인하거나 다시 연결해 주세요.', true);
            break;
        }
      };
      // A GET, mail scanner or unrelated browser cannot redeem the link.
      // Only the waiting diary tab sends the proof to the server.
      channel.postMessage(parts[2]);
      repeat = setInterval(() => channel.postMessage(parts[2]), 1200);
      timer = setTimeout(() => show('인증을 요청한 창을 찾지 못했어요', fallback, true), 6500);
    } catch (_) {
      show('인증번호로 계속해 주세요', fallback);
    }
  }
  retry.onclick = connect;
  window.addEventListener('pagehide', stop);
  if (document.visibilityState === 'visible') connect();
  else document.addEventListener('visibilitychange', function visible() {
    if (document.visibilityState !== 'visible') return;
    document.removeEventListener('visibilitychange', visible);
    connect();
  });
})();
