// This module has no 3D dependencies. Both exits work while the scene loads.
export const zh = new URLSearchParams(location.search).get('lang') === 'zh';
export const tr = (en, cn) => (zh ? cn : en);
const title = tr('Candy Town', '糖果小镇');
document.documentElement.lang = zh ? 'zh-CN' : 'en';
document.title = title + ' · Mutual';
document.querySelector('h1').textContent = title;
document.querySelector('#loading span').textContent = tr('Opening Candy Town…', '正在打开糖果小镇…');
const quick = document.getElementById('quick');
const back = document.getElementById('back');
quick.textContent = tr('Quick draw', '直接抽');
back.setAttribute('aria-label', tr('Back', '返回'));

let done = false;
export function notify(event) {
  if (done) return;
  done = event === 'draw' || event === 'back';
  window.parent.postMessage('mutual-town:' + event, location.origin);
}
quick.onclick = () => notify('draw');
back.onclick = () => notify('back');
window.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') notify('back');
});
