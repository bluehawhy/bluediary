// The same line icons are used for channel selection and timeline markers.
const paths = {
  menu:'M3 6h18M3 12h18M3 18h18',
  leftpanel:'M9 3v18M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2Z',
  rightpanel:'M15 3v18M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2Z',
  book:'M12 6Q7 3 2 5v14q5-2 10 1 5-3 10-1V5q-5-2-10 1v14',
  layers:'m12 3 10 5-10 5L2 8Zm-10 9 10 5 10-5M2 16l10 5 10-5',
  calendar:'M5 5h14q2 0 2 2v12q0 2-2 2H5q-2 0-2-2V7q0-2 2-2Zm2-2v4m10-4v4M3 10h18M8 15h.5m3.5 0h.5m3.5 0h.5',
  bookmark:'M7 3h10q2 0 2 2v16l-7-4-7 4V5q0-2 2-2Z',
  task:'M20 12v6a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6q0-2 2-2h9M9 11l3 3L21 4',
  hash:'M10 3 6 21M18 3l-4 18M4 9h17M3 15h17',
  search:'M17.5 10.5a7 7 0 1 1-14 0 7 7 0 1 1 14 0Zm-2 5 5 5',
  settings:'M9.5 4 10 2h4l.5 2 3 1.8 2-.5 2 3.4-1.5 1.6v3.4l1.5 1.6-2 3.4-2-.5-3 1.8-.5 2h-4l-.5-2-3-1.8-2 .5-2-3.4L4 13.7v-3.4L2.5 8.7l2-3.4 2 .5ZM15.5 12a3.5 3.5 0 1 0-7 0 3.5 3.5 0 0 0 7 0Z',
  plus:'M5 12h14M12 5v14',close:'m6 6 12 12M6 18 18 6',check:'m5 12 4 4L19 6',
  prev:'m15 6-6 6 6 6',next:'m9 6 6 6-6 6',down:'m6 9 6 6 6-6',
  more:'M5 12h.1m6.9 0h.1m6.9 0h.1',
  coffee:'M3 9h14v6q0 5-5 5H8q-5 0-5-5Zm14 1h2a3 3 0 0 1 0 6h-2M6 3v2m4-2v2m4-2v2',
  laptop:'M4 16V6q0-2 2-2h12q2 0 2 2v10M2 17h20l-1 3H3Z',
  bulb:'M9 17c0-4-4-3-4-9a7 7 0 0 1 14 0c0 6-4 5-4 9Zm1 4h4M12 17v-6m-2-2 2 2 2-2',
  heart:'M12 21S2 15 2 8a5 5 0 0 1 10-1A5 5 0 0 1 22 8c0 7-10 13-10 13Z',
  leaf:'M12 22v-7C12 8 16 6 22 6q0 10-10 9ZM12 18C5 18 2 14 2 9q9 0 10 9Z',
  image:'M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2Zm-2 15 6-6 4 4 3-3 5 5M17 8a1.5 1.5 0 1 1-3 0 1.5 1.5 0 1 1 3 0',
  smile:'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0Zm-14 2q4 5 8 0M9 9v.5m6-.5v.5',
  send:'m2 10 20-8-8 20-3-9Zm9 3L22 2',
  reply:'M7 19 3 21l1-5a9 9 0 1 1 3 3Z',sort:'M8 4v16m-4-4 4 4 4-4M16 20V4m-4 4 4-4 4 4',
  edit:'m4 16-1 5 5-1L21 7l-4-4Zm10-10 4 4',
  trash:'M3 6h18M9 6V3h6v3m-10 0 1 15h12l1-15M10 10v7m4-7v7',
  sun:'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0ZM12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2',
  tag:'M3 3h9l10 10-9 9L3 12ZM8 8h.1',
  download:'M12 3v12m-5-5 5 5 5-5M3 16v5h18v-5',
  upload:'M12 15V3m-5 5 5-5 5 5M3 16v5h18v-5'
};
function icon(name,size=20,filled=false) {
  return '<svg width="'+size+'" height="'+size+'" viewBox="0 0 24 24" aria-hidden="true" fill="'+(filled?'currentColor':'none')+'" stroke="currentColor" stroke-width="'+(name==='more'?3.4:1.8)+'" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[name]+'"/></svg>';
}
