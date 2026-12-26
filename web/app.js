import { WORDS } from './words.js?v=1';
const $ = (s) => document.querySelector(s);
const el = (t, p, ...kids) => { const e = Object.assign(document.createElement(t), p); e.append(...kids); return e; };
const plain = (s) => s.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const nf = new Intl.NumberFormat('fr-FR');
const metres = (v) => v < 1 ? `${nf.format(Math.max(.1, Math.round(v * 1000) / 10))} cm` : `${nf.format(Math.round(v * 100) / 100)} m`;

let store = [];
try { store = JSON.parse(localStorage.getItem('favoris')) || []; } catch { /* navigation privée */ }
const favs = new Set(store);

const { categories, props } = await fetch('/props.json').then((r) => { if (!r.ok) throw 0; return r.json(); }).catch(() => {
  $('#count').textContent = 'La liste n’a pas pu être chargée. Recharge la page.';
  return { categories: [], props: [] };
});
const all = props.map(([name, cat, size, v]) => ({ name, cat, size, v, max: Math.max(...size), family: name.replace(/(_\d+[a-z]*)(_.*)?$/, '') }));
const byName = new Map(all.map((p) => [p.name, p]));
const short = (n) => n.replace(/^prop_am_/, '');
const photo = (p) => `/img/${p.name}.webp?v=${p.v}`;

const state = { q: '', cat: '', size: '', sort: 'name' };
let list = [], shown = 0, open = null, side = 'client';

// ——— recherche : chaque mot doit être dans le nom, tel quel ou traduit ———
function meanings(word) {
  const one = WORDS[word] || (word.length > 3 && /[sx]$/.test(word) && WORDS[word.slice(0, -1)]);
  if (one) return [word, ...one].map((w) => (n) => whole(n, w));
  const start = word.length > 2 ? Object.keys(WORDS).filter((k) => k.startsWith(word)).flatMap((k) => WORDS[k]) : [];
  return [(n) => word.length < 4 ? `_${n}_`.includes(`_${word}`) : n.includes(word), ...start.map((w) => (n) => whole(n, w))];
}
// Un mot entier du nom, ou la fin d'un mot composé (streetlight) ; « card » ne doit pas trouver « cardboard ».
const FALSE = new Set(['portable', 'inflatable', 'cardboard', 'moonlight']);
const whole = (n, w) => w.includes('_') ? n.includes(w) : n.split('_').some((t) => t === w || t === w + 's' || w.length > 4 && t.endsWith(w) && !FALSE.has(t));
const LIMITS = [.3, 1, 3, 10, Infinity];
const sizeOf = (p) => p.max ? LIMITS.findIndex((l) => p.max < l) : -1;

function matches() {
  const words = plain(state.q).split(/[\s_,]+/).filter(Boolean).map(meanings);
  return all.filter((p) => (state.size === '' || sizeOf(p) === +state.size) && words.every((w) => w.some((m) => m(p.name))));
}
function draw() {
  const found = matches(), count = {};
  for (const p of found) count[p.cat] = (count[p.cat] || 0) + 1;
  list = found.filter((p) => state.cat === '' || (state.cat === 'fav' ? favs.has(p.name) : categories[p.cat][0] === state.cat));
  if (state.sort === 'big') list.sort((a, b) => b.max - a.max);
  if (state.sort === 'small') list.sort((a, b) => (a.max || Infinity) - (b.max || Infinity) || 0);

  const item = (key, label, n) => { const b = el('button', { onclick: () => { state.cat = key; scrollTo(0, 0); draw(); } }, label, el('span', { textContent: nf.format(n) })); b.setAttribute('aria-pressed', state.cat === key); return b; };
  const at = $('#cats').scrollLeft;
  $('#cats').replaceChildren(item('', 'Tous les props', found.length), item('fav', 'Mes favoris', found.filter((p) => favs.has(p.name)).length), el('hr'),
    ...categories.map(([k, l], i) => [k, l, count[i] || 0]).filter(([k, , n]) => n || k === state.cat).map((c) => item(...c)));
  $('#cats').scrollLeft = at;
  if (!draw.done) { draw.done = true; const on = $('#cats [aria-pressed=true]'); if (on) $('#cats').scrollLeft = on.offsetLeft - 60; }   // sur mobile, la catégorie du lien peut être loin
  $('#title').textContent = state.cat === '' ? 'Tous les props' : state.cat === 'fav' ? 'Mes favoris' : categories.find(([k]) => k === state.cat)?.[1] || '';
  if (all.length) $('#count').textContent = `${nf.format(list.length)} ${list.length > 1 ? 'props' : 'prop'}`;
  $('#empty').hidden = list.length > 0 || !all.length;
  $('#empty p').textContent = state.cat === 'fav' && !favs.size ? 'Ouvre un prop et clique sur « Ajouter aux favoris » pour le retrouver ici.' : 'Essaie un mot plus court, ou le mot anglais : les noms du jeu sont en anglais.';
  $('#grid').replaceChildren(); shown = 0; more(); url();
}
function more() {
  const part = list.slice(shown, shown + 120).map((p) => {
    const b = el('button', { className: 'prop' + (favs.has(p.name) ? ' fav' : '') }, el('img', { src: photo(p), alt: '', width: 384, height: 384, loading: 'lazy', decoding: 'async' }), el('b', { textContent: short(p.name) }), el('small', { textContent: p.max ? metres(p.max) : 'Taille inconnue' }));
    b.dataset.name = p.name; return b;
  });
  $('#grid').append(...part); shown += part.length;
}
new IntersectionObserver(([e]) => { if (e.isIntersecting && shown < list.length) more(); }, { rootMargin: '1500px' }).observe($('#more'));

// ——— l'adresse garde la recherche et le prop ouvert, pour partager un lien ———
function url() {
  const u = new URLSearchParams();
  for (const k of ['q', 'cat', 'size']) if (state[k] !== '') u.set(k, state[k]);
  if (state.sort !== 'name') u.set('sort', state.sort);
  if (open) u.set('prop', open.name);
  history.replaceState(null, '', u.size ? '?' + u : '/');
}

// ——— la fiche ———
const CODE = {
  client: (n) => `local model = '${n}'\nCreateThread(function()\n  local p = GetEntityCoords(PlayerPedId())\n  SixM.CreateObject(model, p.x + 1.0, p.y, p.z, 0.0)\nend)`,
  server: (n) => `-- visible par tous les joueurs\nlocal model = '${n}'\nlocal x, y, z, heading = 0.0, 0.0, 72.0, 0.0\nlocal netId = SixM.CreateNetworkObject(model, x, y, z, heading)`,
};
function scale(p) {   // le prop à côté d'une personne de 1,80 m
  const w = Math.max(p.size[0], p.size[1]), h = p.size[2], s = Math.min(92 / Math.max(1.8, h), 144 / (w + .75));
  const W = Math.max(w * s, 2), H = Math.max(h * s, 2), m = 1.8 * s, x = (150 - W - .75 * s) / 2, u = m / 90;
  const man = `<g class="man" transform="translate(${x} ${95 - m}) scale(${u})"><circle cx="14" cy="8" r="8"/><path d="M4 19h20q4 0 4 4v28h-5V28h-1v62h-7V56h-2v34H6V28H5v23H0V23q0-4 4-4z"/></g>`;
  $('#d-scale').setAttribute('viewBox', '0 0 150 96');
  $('#d-scale').innerHTML = `${man}<rect class="obj" x="${x + .75 * s}" y="${95 - H}" width="${W}" height="${H}" rx="${Math.min(2, H / 2)}"/>`;
  $('#d-scale').setAttribute('aria-label', 'Taille du prop à côté d’une personne de 1,80 m');
}
function code() {
  $('#d-code').textContent = CODE[side](open.name);
  for (const k in CODE) $('#t-' + k).setAttribute('aria-pressed', side === k);
}
function favButton() {
  const on = favs.has(open.name);
  $('#fav').textContent = on ? 'Retirer des favoris' : 'Ajouter aux favoris'; $('#fav').setAttribute('aria-pressed', on);
}
function show(p) {
  open = p;
  $('#d-img').src = photo(p); $('#d-img').alt = short(p.name).replaceAll('_', ' ');
  $('#d-cat').textContent = categories[p.cat][1]; $('#d-name').textContent = p.name;
  $('#d-size').replaceChildren(...(p.max ? [el('b', { textContent: p.size.map(metres).join(' × ') }), 'Largeur, profondeur, hauteur, à côté d’une personne de 1,80 m'] : [el('b', { textContent: 'Taille inconnue' }), 'Celle que le jeu annonce est fausse']));
  $('#d-scale').style.display = p.max ? '' : 'none'; if (p.max) scale(p); code(); favButton();
  const same = all.filter((o) => o.family === p.family), i = same.indexOf(p), from = Math.max(0, Math.min(i - 9, same.length - 20));
  $('#family').hidden = same.length < 2;
  $('#d-family').replaceChildren(...same.slice(from, from + 20).map((o) => {
    const b = el('button', { title: o.name, onclick: () => show(o) }, el('img', { src: photo(o), alt: o.name, width: 384, height: 384, loading: 'lazy' }));
    if (o === p) b.setAttribute('aria-current', 'true'); return b;
  }));
  if (!$('#detail').open) $('#detail').showModal();
  $('.d-info').scrollTop = 0;
  const at = list.indexOf(p);
  $('#prev').hidden = at < 1; $('#next').hidden = at < 0 || at === list.length - 1;
  url();
}
const step = (d) => { const p = list[list.indexOf(open) + d]; if (open && list.includes(open) && p) show(p); };

let timer;
async function copy(text, done) {
  let ok = true;
  try { await navigator.clipboard.writeText(text); } catch { ok = false; }
  $('#toast').textContent = ok ? done : 'Copie refusée par le navigateur'; $('#toast').hidden = false;
  clearTimeout(timer); timer = setTimeout(() => { $('#toast').hidden = true; }, 1800);
}

$('#grid').onclick = (e) => { const b = e.target.closest('.prop'); if (b) show(byName.get(b.dataset.name)); };
$('#detail').onclick = (e) => { if (e.target === $('#detail')) $('#detail').close(); };
$('#detail').onclose = () => { open = null; url(); };
$('#close').onclick = () => $('#detail').close();
$('#prev').onclick = () => step(-1); $('#next').onclick = () => step(1);
$('#copy').onclick = () => copy(open.name, 'Nom copié');
$('#copy-code').onclick = () => copy(CODE[side](open.name), 'Code copié');
$('#t-client').onclick = () => { side = 'client'; code(); }; $('#t-server').onclick = () => { side = 'server'; code(); };
$('#fav').onclick = () => {
  const n = open.name; if (!favs.delete(n)) favs.add(n);
  try { localStorage.setItem('favoris', JSON.stringify([...favs])); } catch { /* navigation privée */ }
  favButton();
  document.querySelector(`.prop[data-name="${n}"]`)?.classList.toggle('fav', favs.has(n));
  $('#cats button:nth-child(2) span').textContent = nf.format(matches().filter((p) => favs.has(p.name)).length);
};
$('#reset').onclick = () => { Object.assign(state, { q: '', cat: '', size: '' }); $('#q').value = ''; $('#size').value = ''; draw(); };
$('#q').oninput = () => { clearTimeout(draw.t); draw.t = setTimeout(() => { state.q = $('#q').value; scrollTo(0, 0); draw(); }, 120); };
$('#size').onchange = () => { state.size = $('#size').value; draw(); };
$('#sort').onchange = () => { state.sort = $('#sort').value; draw(); };
addEventListener('keydown', (e) => {
  if ($('#detail').open) { if (e.key === 'ArrowLeft') step(-1); if (e.key === 'ArrowRight') step(1); return; }
  if (e.key === '/' && !/INPUT|SELECT/.test(document.activeElement.tagName)) { e.preventDefault(); $('#q').focus(); }
});

const start = new URLSearchParams(location.search), first = byName.get(start.get('prop'));
state.q = start.get('q') || ''; $('#q').value = state.q;
state.cat = start.get('cat') === 'fav' || categories.some(([k]) => k === start.get('cat')) ? start.get('cat') : '';
if (['0', '1', '2', '3', '4'].includes(start.get('size'))) $('#size').value = state.size = start.get('size');
if (['big', 'small'].includes(start.get('sort'))) $('#sort').value = state.sort = start.get('sort');
draw();
if (first) show(first);
