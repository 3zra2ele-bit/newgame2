(()=>{
"use strict";
const $=s=>document.querySelector(s);
const send=(type,payload={})=>window.ipc?.postMessage(JSON.stringify({type,...payload}));
const titles={HOME:"System Warning - M-13",RECEIPTS:"Documents",MAIL:"Local Mail",LOGS:"Boot Logs",CAMERA:"Camera Cache",VOICE:"Voice Memos",SETTINGS:"Union10 Settings",DECRYPT:"Recycle Bin - Recovery"};
const paths={HOME:'<rect x="3" y="3" width="18" height="13" rx="1"/><path d="M8 21h8m-4-5v5"/>',RECEIPTS:'<path d="M2 7h8l2-3h9v16H2z" fill="currentColor" fill-opacity=".25"/><path d="M2 7V4h7l3 3h9"/>',MAIL:'<rect x="2" y="4" width="20" height="16" rx="1"/><path d="m2 5 10 8 10-8"/>',LOGS:'<path d="M5 2h10l4 4v16H5zM14 2v5h5M8 11h8M8 15h8M8 19h5"/>',CAMERA:'<path d="M2 7h5l2-3h6l2 3h5v14H2z"/><circle cx="12" cy="14" r="4"/>',VOICE:'<rect x="9" y="2" width="6" height="13" rx="3"/><path d="M5 10v2a7 7 0 0 0 14 0v-2M12 19v3m-4 0h8"/>',SETTINGS:'<path d="m9 2-1 4-4 1-2 4 3 3-1 4 4 3 4-2 4 2 4-3-1-4 3-3-2-4-4-1-1-4z"/><circle cx="12" cy="12" r="3"/>',DECRYPT:'<path d="M3 5h18M9 5V2h6v3M5 5l1 17h12l1-17M10 9v9m4-9v9"/>',back:'<path d="m14 5-7 7 7 7"/>',refresh:'<path d="M20 10a8 8 0 1 0-1 8M20 3v7h-7"/>',min:'<path d="M4 17h16"/>',max:'<rect x="4" y="4" width="16" height="16"/>',close:'<path d="m5 5 14 14M19 5 5 19"/>',start:'<path d="M4 3v12a5 5 0 0 0 10 0V3m5 0v19"/>',network:'<path d="M3 8a15 15 0 0 1 18 0M6 12a10 10 0 0 1 12 0m-9 4a5 5 0 0 1 6 0"/><circle cx="12" cy="20" r="1"/>',volume:'<path d="M3 9h4l5-5v16l-5-5H3zM16 8a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14"/>'};
const svg=kind=>'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">'+(paths[kind]||paths.HOME)+'</svg>';
document.querySelectorAll('[data-page]').forEach(el=>{
 const icon=el.querySelector('.icon');
 if(icon)icon.innerHTML=svg(el.dataset.page);
 else if(el.closest('.nav-pane,.app-list')){const label=el.querySelector('span')?.textContent||titles[el.dataset.page];el.replaceChildren();el.insertAdjacentHTML('afterbegin',svg(el.dataset.page));el.append(document.createTextNode(label));}
});
$('.title-mark').innerHTML=svg('HOME');
$('.winmark').innerHTML=svg('start');
$('.crumb').innerHTML=svg('HOME')+' This PC';
$('.crumb').onclick=()=>openPage('HOME');
const tools=document.querySelectorAll('.tool-btn');
tools[0].innerHTML=svg('refresh');tools[0].title="Refresh";tools[0].onclick=()=>send('page',{page:currentPage});
tools[1].innerHTML=svg('back');tools[1].title="Back";tools[1].onclick=()=>openPage('HOME');
document.querySelectorAll('[data-window]').forEach(el=>{el.innerHTML=svg(el.dataset.window);el.setAttribute('aria-label',{min:'Minimize',max:'Maximize or restore',close:'Close window'}[el.dataset.window]);});
$('.task-app').innerHTML=svg('HOME')+'<span>M-13</span>';
$('.tray').innerHTML='<span>'+svg('network')+'</span><span>'+svg('volume')+'</span><span>03:07 AM</span>';
const win=$('#terminal-window'),menu=$('#start-menu'),content=$('#content-text'),login=$('#login');
let currentPage='HOME';
function readableColor(value){
 if(!/^#[0-9a-f]{6}$/i.test(value))return '#d7e9ed';
 const r=parseInt(value.slice(1,3),16),g=parseInt(value.slice(3,5),16),b=parseInt(value.slice(5,7),16);
 if(r>g*1.3&&r>b*1.3)return '#ff6b6b';
 if(r>170&&g>110&&b<150)return '#f5b942';
 if(.2126*r+.7152*g+.0722*b<145)return '#b9d7e5';
 return value;
}
function appendRun(parent,run){
 // Always create text nodes, including malformed/hostile markup.
 const span=document.createElement('span');span.textContent=String(run.text||'');
 span.style.color=readableColor(run.color||'#d7e9ed');
 if(run.bold)span.style.fontWeight='700';if(run.italic)span.style.fontStyle='italic';
 parent.append(span);
}
function renderLegacy(parent,value){
 // Reset formatting at newlines so an unclosed color tag cannot affect later paragraphs.
 String(value).split('\n').forEach((line,index,lines)=>{
  let state={},offset=0;const re=/\[(\/?)([a-z]+)(?:=([^\]]*))?\]/gi;let m;
  while((m=re.exec(line))){
   appendRun(parent,{...state,text:line.slice(offset,m.index)});
   const close=m[1]==='/',tag=m[2].toLowerCase();
   if(tag==='color')state.color=close?undefined:m[3];
   if(tag==='b')state.bold=!close;if(tag==='i')state.italic=!close;
   offset=re.lastIndex;
  }
  appendRun(parent,{...state,text:line.slice(offset)+(index<lines.length-1?'\n':'')});
 });
}
function renderState(state){
 currentPage=titles[state.page]?state.page:currentPage;
 $('#window-title').textContent=titles[currentPage];
 $('#breadcrumb').textContent=currentPage==='HOME'?'M-13':titles[currentPage];
 content.replaceChildren();
 if(Array.isArray(state.runs))state.runs.forEach(run=>{
  const safe=document.createDocumentFragment();renderLegacy(safe,run.text);
  const outer=document.createElement('span');outer.style.color=readableColor(run.color||'#d7e9ed');
  if(run.bold)outer.style.fontWeight='700';if(run.italic)outer.style.fontStyle='italic';
  // Preserve run color while retaining defensive legacy conversion.
  if(!/\[[\/]?[a-z]+(?:=|\])/i.test(run.text||'')){outer.textContent=run.text||'';}else outer.append(safe);
  content.append(outer);
 });else renderLegacy(content,state.text||'M-13 local workstation');
 $('#decrypt-row').style.display=currentPage==='DECRYPT'&&!state.solved?'flex':'none';
 $('#ending-row').style.display=currentPage==='DECRYPT'&&state.solved?'flex':'none';
 $('#status-line').textContent=String(state.status||'LOCAL SESSION · ESC TO STEP AWAY').replace(/\[[^\]]*\]/g,'');
 login.hidden=state.locked===false;
 document.querySelectorAll('.nav-pane [data-page]').forEach(el=>el.setAttribute('aria-current',String(el.dataset.page===currentPage)));
}
function openPage(page){menu.classList.remove('open');win.classList.remove('minimized','closed');$('.task-app').hidden=false;$('.task-app').classList.add('active');$('.content-pane').scrollTop=0;send('page',{page});}
document.querySelectorAll('[data-page]').forEach(el=>el.addEventListener('click',()=>openPage(el.dataset.page)));
$('#start-button').onclick=()=>menu.classList.toggle('open');
document.querySelectorAll('[data-action=exit]').forEach(el=>el.onclick=()=>send('exit'));
$('#submit-phrase').onclick=()=>send('submit_phrase',{value:$('#phrase').value});
$('#phrase').onkeydown=e=>{if(e.key==='Enter')$('#submit-phrase').click();};
document.querySelectorAll('[data-ending]').forEach(el=>el.onclick=()=>send('ending',{choice:el.dataset.ending}));
$('[data-window=min]').onclick=()=>{win.classList.add('minimized');$('.task-app').classList.remove('active');};
$('[data-window=max]').onclick=()=>win.classList.toggle('maximized');
$('[data-window=close]').onclick=()=>{win.classList.add('closed');$('.task-app').hidden=true;};
$('.task-app').onclick=()=>{win.classList.remove('minimized','closed');$('.task-app').classList.add('active');};
document.addEventListener('click',e=>{if(!menu.contains(e.target)&&!e.target.closest('#start-button'))menu.classList.remove('open');});
document.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();menu.classList.remove('open');send('exit');}});
$('#login-form').onsubmit=e=>{e.preventDefault();send('login',{value:$('#login-key').value});$('#login-key').value='';};
$('.task-search').oninput=e=>document.querySelectorAll('.desktop-icon').forEach(el=>el.style.visibility=el.textContent.toLowerCase().includes(e.target.value.toLowerCase())?'visible':'hidden');
document.addEventListener('message',e=>{
 let m;try{m=JSON.parse(e.detail||e.data);}catch{return;}
 if(m.type==='state')renderState(m);
 if(m.type==='login_result')$('#login-status').textContent=m.message||'Welcome, Tariq';
});
function bounds(){return {w:document.documentElement.clientWidth-parseFloat(getComputedStyle($('.desktop-icons')).width)-24,h:document.documentElement.clientHeight-parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--taskbar-h')||32)-8};}
function clampWindow(){
 if(win.classList.contains('maximized'))return;
 const maxW=document.documentElement.clientWidth-$('.desktop-icons').getBoundingClientRect().width-24;
 const maxH=document.documentElement.clientHeight-$('.taskbar').offsetHeight-8;
 const r=win.getBoundingClientRect();
 win.style.width=Math.min(r.width,maxW)+'px';win.style.height=Math.min(r.height,maxH-8)+'px';
 win.style.left=Math.max(8,Math.min(r.left,maxW+8-win.offsetWidth))+'px';
 win.style.top=Math.max(8,Math.min(r.top,maxH-win.offsetHeight))+'px';
}
function pointerDrag(handle,resize){
 handle.onpointerdown=e=>{
  if(e.button!==0||e.target.closest('button')||win.classList.contains('maximized'))return;
  e.preventDefault();const r=win.getBoundingClientRect(),x=e.clientX,y=e.clientY;
  handle.setPointerCapture(e.pointerId);
  handle.onpointermove=m=>{
   if(resize){win.style.width=Math.max(220,r.width+m.clientX-x)+'px';win.style.height=Math.max(150,r.height+m.clientY-y)+'px';}
   else{win.style.left=r.left+m.clientX-x+'px';win.style.top=r.top+m.clientY-y+'px';}
   clampWindow();
  };
  handle.onpointerup=()=>{handle.onpointermove=null;};
  handle.onlostpointercapture=()=>{handle.onpointermove=null;};
 };
}
pointerDrag($('.titlebar'),false);pointerDrag($('.resize-grip'),true);
window.addEventListener('resize',clampWindow);
})();
