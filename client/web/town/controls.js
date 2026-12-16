// This module has no 3D dependencies. Both exits work while the scene loads.
const quick = document.getElementById('quick');
const back = document.getElementById('back');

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
