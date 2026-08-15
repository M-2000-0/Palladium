async function post(url, body){
  const res = await fetch(url, {method:'POST', headers:{'Content-Type':'application/json'}, body: JSON.stringify(body||{})});
  const data = await res.json();
  if(!res.ok && data.error) toast(data.error);
  else toast('Done');
  refresh();
  return data;
}
function toast(msg){
  let t = document.getElementById('toast');
  if(!t){ t = document.createElement('div'); t.id='toast'; t.className='toast'; document.body.appendChild(t); }
  t.textContent = msg; t.classList.add('show');
  clearTimeout(window.__toastT);
  window.__toastT = setTimeout(()=> t.classList.remove('show'), 1600);
}
async function refresh(){
  try{
    const r = await fetch('/api/status');
    const d = await r.json();
    document.getElementById('svcCount').textContent = d.services.length;
    let running = 0; d.services.forEach(s => { if(s.running) running++; });
    document.getElementById('runCount').textContent = running;
    document.getElementById('dockerPill').textContent = d.docker ? 'Docker ok' : 'No Docker';
    document.getElementById('dockerPill').className = 'pill ' + (d.docker ? 'ok' : 'bad');
    if(d.resources && d.resources.cpu){ document.getElementById('cpu').textContent = d.resources.cpu; }
  }catch(e){}
}
document.addEventListener('DOMContentLoaded', ()=>{ setInterval(refresh, 3000); refresh(); });
window.palladium = { post, refresh, toast };