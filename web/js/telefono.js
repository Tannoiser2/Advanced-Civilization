// Il telefono del giocatore: entra nella stanza col QR code e guida la sua nazione da qui.
// La mappa grande resta sulla TV (o sul computer); qui ci sono le carte, le scelte e una mappa da toccare.
import { creaRete, RADICE, unisci } from './rete.js';

const VERSIONE = '__VERSIONE__';
const q = new URLSearchParams(location.search);
const vera = document.getElementById('app');
let app = vera;
let ditoGiu = false;
let daRifare = false;

let MAPPA = null;     // aree e acque
let CARTE = null;     // merci, calamità, civiltà, nazioni
let NAZ = {};
let ORDINE_CIV = [];
let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('advciv_nome') || ''; } catch (e) { /* ok */ }
let s = null;         // stato della partita (dalla TV)
let dentro = false;
let errore = '';
let scheda = 'gioca';
let grande = null;    // {img, titolo, testo}
let chiaveAttesa = '';
let inviato = '';     // chiave dell'attesa a cui ho appena risposto
// scelte in corso
let sel = {};

const NOMI_FASI = { partenza: 'Partenza', tasse: 'Tasse', espansione: 'Espansione', censimento: 'Censimento', navi: 'Navi', movimento: 'Movimento',
  conflitti: 'Conflitti', citta: 'Città', eccedenza: 'Eccedenze', carte: 'Carte commercio', commercio: 'Commercio', calamita: 'Calamità', civilta: 'Carte Civiltà', ast: 'Tabella AST' };
const GRUPPI = { A: 'Arti', C: 'Artigianato', S: 'Scienze', V: 'Civica', R: 'Religione' };

function el(tag, attr, figli) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attr || {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === 'testo') e.textContent = v;
    else if (k === 'tocca') e.addEventListener('click', v);
    else if (k === 'classe') e.className = v;
    else e.setAttribute(k, v === true ? '' : v);
  }
  for (const f of figli || []) if (f) e.appendChild(typeof f === 'string' ? document.createTextNode(f) : f);
  return e;
}
const bottone = (t, f, classe, dis) => el('button', { testo: t, tocca: f, classe, disabled: dis || undefined });
const nota = (tit, testo) => el('div', { classe: 'nota' }, [tit ? el('div', { classe: 'titoletto', testo: tit }) : null, testo ? el('div', { testo }) : null]);

// ---------------------------------------------------------------- carte
const tipoCarta = (c) => (c.startsWith('cal_') ? c.slice(4) : c.replace(/\d+$/, ''));
const eCal = (c) => c.startsWith('cal_');
const imgCarta = (c) => (eCal(c) ? `img/carte/calamita/${tipoCarta(c)}.webp` : `img/carte/merci/${tipoCarta(c)}.webp`);
const nomeCarta = (c) => (eCal(c) ? CARTE.calamita[tipoCarta(c)].nome : CARTE.merci[tipoCarta(c)].nome);
const valoreTipo = (t) => CARTE.merci[t]?.valore || 0;
const nomeNaz = (n) => (n === 'barbari' ? 'Barbari' : NAZ[n]?.nome || n);
const coloreNaz = (n) => (n === 'barbari' ? '#2a1a16' : NAZ[n]?.colore || '#555');
const nazDi = (g) => (g >= s.g.length ? 'barbari' : s.g[g].naz);
const nomeG = (g) => (g >= s.g.length ? 'i Barbari' : (s.g[g].nome || nomeNaz(s.g[g].naz)));

function carta(img, o = {}) {
  const e = el('div', { classe: 'carta ' + (o.classe || '') }, [el('img', { src: img, alt: o.titolo || '' }), o.eti ? el('div', { classe: 'eti ' + (o.etiClasse || ''), testo: o.eti }) : null]);
  let t = 0;
  let lungo = false;
  const apri = () => { grande = { img, titolo: o.titolo, testo: o.testo }; ditoGiu = false; disegna(); };
  e.addEventListener('pointerdown', () => { lungo = false; t = setTimeout(() => { lungo = true; apri(); }, 450); });
  for (const n of ['pointerup', 'pointerleave', 'pointercancel']) e.addEventListener(n, () => clearTimeout(t));
  e.addEventListener('click', () => { if (lungo) return; if (o.tocca) o.tocca(); else apri(); });
  return e;
}
function cartaMerce(c, o = {}) {
  const t = tipoCarta(c);
  const testo = eCal(c) ? CARTE.calamita[t].effetto : `Valore ${valoreTipo(t)}: una serie di n carte uguali vale n x n x ${valoreTipo(t)}.`;
  return carta(imgCarta(c), { ...o, titolo: nomeCarta(c), testo });
}
function cartaCiv(c, o = {}) {
  const d = CARTE.civilta[c];
  return carta(`img/carte/civilta/${c}.webp`, { ...o, titolo: d.nome, testo: `Costo ${d.costo}. Gruppi: ${d.gruppi.map((x) => GRUPPI[x]).join(', ')}. ${d.effetto || ''}` });
}

// ---------------------------------------------------------------- rete
async function entra() {
  errore = '';
  try {
    if (!MAPPA) {
      MAPPA = await (await fetch('dati/mappa.json?v=' + VERSIONE)).json();
      CARTE = await (await fetch('dati/carte.json?v=' + VERSIONE)).json();
      for (const n of CARTE.nazioni) NAZ[n.id] = n;
      const GR = 'CSAVR';
      ORDINE_CIV = Object.keys(CARTE.civilta).sort((a, b) => (GR.indexOf(CARTE.civilta[a].gruppi[0]) - GR.indexOf(CARTE.civilta[b].gruppi[0])) || (CARTE.civilta[a].costo - CARTE.civilta[b].costo));
      caricaImmaginiMappa();
    }
    if (!rete) { const r = creaRete(); uid = await r.init(); rete = r; }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = 'La stanza ' + codice + ' non esiste. Controlla il codice sulla TV.'; disegna(); return; }
    try { localStorage.setItem('advciv_nome', nome); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome.trim().slice(0, 16) || 'Giocatore', volto: 0 });
    dentro = true;
    try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ }
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      let d;
      try { d = JSON.parse(j); } catch (e) { return; }
      if (!d || !d.g) return;
      s = d;
      const io = mio();
      const at = s.attesa || {};
      const k = io >= 0 && toccaA(io) ? `${s.turno}|${at.tipo}|${at.g ?? 'tutti'}|${s.cur}|${JSON.stringify(at.aree || '')}` : '';
      if (k !== chiaveAttesa) {
        chiaveAttesa = k;
        inviato = '';
        sel = {};
        if (k) { scheda = 'gioca'; try { navigator.vibrate?.(40); } catch (e) { /* ok */ } }
      }
      disegna();
    });
  } catch (e) {
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
  }
  disegna();
}
document.addEventListener('visibilitychange', async () => {
  if (dentro && document.visibilityState === 'visible') { try { await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ } }
});
function manda(k, v) {
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k, v: JSON.stringify(v || {}) });
}
// azioni che chiudono il mio momento: dopo l'invio aspetto la TV
function chiudi(k, v) {
  inviato = chiaveAttesa;
  manda(k, v);
  setTimeout(() => { if (inviato && inviato === chiaveAttesa) { inviato = ''; disegna(); } }, 9000);
  disegna();
}
function mio() {
  if (!s) return -1;
  return s.g.findIndex((g) => g.uid === uid);
}
function toccaA(g) {
  const at = s.attesa || {};
  if (!at.tipo) return false;
  if (at.tutti) return at.tutti.includes(g);
  return at.g === g;
}

// ---------------------------------------------------------------- mappa
const imgMappa = new Image();
const imgIndice = new Image();
let indice = null;
const imgPed = {};
function caricaImmaginiMappa() {
  imgMappa.src = 'img/mappa_tel.webp?v=' + VERSIONE;
  imgMappa.onload = () => disegnaMappa();
  imgIndice.src = 'img/aree.png?v=' + VERSIONE;
  imgIndice.onload = () => {
    const c = document.createElement('canvas');
    c.width = imgIndice.width; c.height = imgIndice.height;
    const x = c.getContext('2d', { willReadFrequently: true });
    x.drawImage(imgIndice, 0, 0);
    indice = x.getImageData(0, 0, c.width, c.height);
  };
  for (const n of [...CARTE.nazioni.map((z) => z.id), 'barbari']) {
    for (const t of ['pedina', 'citta']) {
      const i = new Image();
      i.src = `img/pedine/${n}_${t}.webp`;
      i.onload = () => disegnaMappa();
      imgPed[n + '_' + t] = i;
    }
  }
}
const vista = { s: 0, x: 0, y: 0, pronta: false };
let mappaTocca = null;   // funzione(area)
let evidenzia = {};      // area -> colore
let scelta = -1;         // area selezionata (rosso)
let canvas = null;

function areaIn(px, py) {
  if (!indice) return -1;
  const k = indice.width / MAPPA.larghezza;
  const x = Math.floor(px * k);
  const y = Math.floor(py * k);
  if (x < 0 || y < 0 || x >= indice.width || y >= indice.height) return -1;
  const v = indice.data[(y * indice.width + x) * 4];
  return v > 0 ? v : -1;
}
function mappaBox(altezza) {
  const box = el('div', { classe: 'mappa', style: altezza ? `flex:none;height:${altezza}px` : '' });
  canvas = el('canvas');
  box.appendChild(canvas);
  box.appendChild(el('div', { classe: 'zoom' }, [bottone('+', () => zoomA(1.4)), bottone('-', () => zoomA(1 / 1.4))]));
  agganciaGesti(canvas);
  return box;
}
function zoomA(f, cx, cy) {
  if (!canvas) return;
  const w = canvas.clientWidth;
  const h = canvas.clientHeight;
  cx = cx ?? w / 2; cy = cy ?? h / 2;
  const min = Math.min(w / MAPPA.larghezza, h / MAPPA.altezza) * 0.9;
  const ns = Math.max(min, Math.min(vista.s * f, 1.2));
  vista.x = cx - (cx - vista.x) * (ns / vista.s);
  vista.y = cy - (cy - vista.y) * (ns / vista.s);
  vista.s = ns;
  disegnaMappa();
}
function centra(aree) {
  if (!canvas || !aree.length) return;
  const w = canvas.clientWidth;
  const h = canvas.clientHeight;
  let x0 = 1e9; let y0 = 1e9; let x1 = -1e9; let y1 = -1e9;
  for (const a of aree) {
    const d = MAPPA.aree[a - 1];
    x0 = Math.min(x0, d.x - 160); y0 = Math.min(y0, d.y - 160); x1 = Math.max(x1, d.x + 160); y1 = Math.max(y1, d.y + 160);
  }
  vista.s = Math.min(w / (x1 - x0), h / (y1 - y0), 0.5);
  vista.x = w / 2 - ((x0 + x1) / 2) * vista.s;
  vista.y = h / 2 - ((y0 + y1) / 2) * vista.s;
  vista.pronta = true;
}
function agganciaGesti(c) {
  const dita = new Map();
  let mosso = 0;
  let pinch = null;
  c.addEventListener('pointerdown', (e) => { c.setPointerCapture(e.pointerId); dita.set(e.pointerId, [e.offsetX, e.offsetY]); mosso = 0; pinch = null; });
  c.addEventListener('pointermove', (e) => {
    if (!dita.has(e.pointerId)) return;
    const prima = dita.get(e.pointerId);
    dita.set(e.pointerId, [e.offsetX, e.offsetY]);
    if (dita.size === 1) {
      vista.x += e.offsetX - prima[0];
      vista.y += e.offsetY - prima[1];
      mosso += Math.abs(e.offsetX - prima[0]) + Math.abs(e.offsetY - prima[1]);
      disegnaMappa();
    } else if (dita.size === 2) {
      const [a, b] = [...dita.values()];
      const d = Math.hypot(a[0] - b[0], a[1] - b[1]);
      const cx = (a[0] + b[0]) / 2;
      const cy = (a[1] + b[1]) / 2;
      if (pinch) {
        vista.x += cx - pinch.cx; vista.y += cy - pinch.cy;
        zoomA(d / pinch.d, cx, cy);
      }
      pinch = { d, cx, cy };
      mosso = 99;
    }
  });
  const su = (e) => {
    if (!dita.has(e.pointerId)) return;
    dita.delete(e.pointerId);
    // staccando un dito la mappa non salta: si riparte dal dito rimasto
    pinch = null;
    if (dita.size === 0 && mosso < 10 && mappaTocca) {
      const a = areaIn((e.offsetX - vista.x) / vista.s, (e.offsetY - vista.y) / vista.s);
      if (a > 0) mappaTocca(a);
    }
  };
  c.addEventListener('pointerup', su);
  c.addEventListener('pointercancel', (e) => { dita.delete(e.pointerId); pinch = null; });
  c.addEventListener('wheel', (e) => { e.preventDefault(); zoomA(e.deltaY < 0 ? 1.15 : 1 / 1.15, e.offsetX, e.offsetY); }, { passive: false });
}
function disegnaMappa() {
  if (!canvas || !s || !MAPPA) return;
  const w = canvas.clientWidth;
  const h = canvas.clientHeight;
  if (!w || !h) return;
  const dpr = window.devicePixelRatio || 1;
  if (canvas.width !== Math.round(w * dpr)) { canvas.width = Math.round(w * dpr); canvas.height = Math.round(h * dpr); }
  if (!vista.pronta) {
    const io = mio();
    const mie = io >= 0 ? areeDi(io) : [];
    if (mie.length) centra(mie);
    else { vista.s = Math.min(w / MAPPA.larghezza, h / MAPPA.altezza); vista.x = (w - MAPPA.larghezza * vista.s) / 2; vista.y = (h - MAPPA.altezza * vista.s) / 2; vista.pronta = true; }
  }
  // la mappa non esce dallo schermo: niente spazi vuoti ai bordi
  const MW = MAPPA.larghezza * vista.s;
  const MH = MAPPA.altezza * vista.s;
  vista.x = MW <= w ? (w - MW) / 2 : Math.min(0, Math.max(w - MW, vista.x));
  vista.y = MH <= h ? (h - MH) / 2 : Math.min(0, Math.max(h - MH, vista.y));
  const x = canvas.getContext('2d');
  x.setTransform(dpr, 0, 0, dpr, 0, 0);
  x.fillStyle = '#1f5b78';
  x.fillRect(0, 0, w, h);
  x.save();
  x.translate(vista.x, vista.y);
  x.scale(vista.s, vista.s);
  if (imgMappa.complete && imgMappa.naturalWidth) x.drawImage(imgMappa, 0, 0, MAPPA.larghezza, MAPPA.altezza);
  // aree fuori gioco più scure
  const dentroGioco = new Set(s.in_gioco);
  x.fillStyle = 'rgba(20,10,5,0.55)';
  for (const d of MAPPA.aree) {
    if (!dentroGioco.has(d.id) && d.tipo !== 'mare') { x.beginPath(); x.arc(d.x, d.y, d.r * 0.8, 0, 7); x.fill(); }
  }
  for (const [a, col] of Object.entries(evidenzia)) {
    const d = MAPPA.aree[a - 1];
    x.fillStyle = col;
    x.beginPath(); x.arc(d.x, d.y, Math.max(70, d.r * 0.55), 0, 7); x.fill();
    x.strokeStyle = col.replace(/[\d.]+\)$/, '1)'); x.lineWidth = 10; x.stroke();
  }
  if (scelta > 0) {
    const d = MAPPA.aree[scelta - 1];
    x.strokeStyle = '#c01a10'; x.lineWidth = 16;
    x.beginPath(); x.arc(d.x, d.y, Math.max(80, d.r * 0.6), 0, 7); x.stroke();
  }
  // città e pedine
  const L = 86;
  for (const a of s.in_gioco) {
    const ar = s.aree[a];
    const d = MAPPA.aree[a - 1];
    const occ = [];
    ar.p.forEach((n, g) => { if (n > 0) occ.push([g, n]); });
    let ox = d.x - ((occ.length + (ar.c >= 0 ? 1 : 0)) * L) / 2;
    if (ar.c >= 0) {
      const i = imgPed[nazDi(ar.c) + '_citta'];
      if (i?.complete) x.drawImage(i, ox, d.y - L / 2, L, L);
      ox += L;
    }
    for (const [g, n] of occ) {
      const i = imgPed[nazDi(g) + '_pedina'];
      if (i?.complete) x.drawImage(i, ox + 6, d.y - L / 2 + 6, L - 12, L - 12);
      x.fillStyle = '#f3e3bd'; x.strokeStyle = '#2b1a10'; x.lineWidth = 5;
      x.beginPath(); x.arc(ox + L - 12, d.y - L / 2 + 10, 26, 0, 7); x.fill(); x.stroke();
      x.fillStyle = '#2b1a10'; x.font = 'bold 36px serif'; x.textAlign = 'center'; x.textBaseline = 'middle';
      x.fillText(String(n), ox + L - 12, d.y - L / 2 + 12);
      ox += L;
    }
  }
  for (const n of s.navi || []) {
    const ac = MAPPA.acque[n.n - 1];
    if (!ac) continue;
    x.fillStyle = coloreNaz(nazDi(n.g)); x.strokeStyle = '#f3e3bd'; x.lineWidth = 6;
    x.beginPath(); x.moveTo(ac.x - 40, ac.y - 10); x.lineTo(ac.x + 40, ac.y - 10); x.lineTo(ac.x + 26, ac.y + 16); x.lineTo(ac.x - 26, ac.y + 16); x.closePath(); x.fill(); x.stroke();
  }
  x.restore();
}
function areeDi(g) {
  const r = [];
  for (const a of s.in_gioco) if (s.aree[a].p[g] > 0 || s.aree[a].c === g) r.push(a);
  return r;
}

// ---------------------------------------------------------------- disegno
function disegna() {
  if (ditoGiu) { daRifare = true; return; }
  daRifare = false;
  const scorri = vera.querySelector('.corpo')?.scrollTop || 0;
  mappaTocca = null; evidenzia = {}; canvas = null; scelta = -1;
  vera.innerHTML = '';
  app = vera;
  if (!dentro) paginaIngresso();
  else if (!s) paginaAttesa();
  else paginaGioco();
  if (grande) {
    app.appendChild(el('div', { id: 'grande', tocca: () => { grande = null; disegna(); } }, [
      el('img', { src: grande.img }), grande.titolo ? nota(grande.titolo, grande.testo) : null]));
  }
  const c = vera.querySelector('.corpo');
  if (c) c.scrollTop = scorri;
  requestAnimationFrame(disegnaMappa);
}
document.addEventListener('pointerdown', (e) => { if (!e.target.closest('canvas')) ditoGiu = true; }, true);
const alza = () => setTimeout(() => { ditoGiu = false; if (daRifare) disegna(); }, 40);
document.addEventListener('pointerup', alza, true);
document.addEventListener('pointercancel', alza, true);
document.addEventListener('contextmenu', (e) => e.preventDefault());
window.addEventListener('resize', () => disegna());

function paginaIngresso() {
  const b = el('div', { classe: 'ingresso' });
  b.appendChild(el('h1', { testo: 'Advanced Civilization' }));
  b.appendChild(el('div', { classe: 'sott', testo: 'Guida la tua nazione dal telefono: la mappa grande è sulla TV.' }));
  const ic = el('input', { placeholder: 'Codice di 4 lettere', maxlength: '4', value: codice, autocapitalize: 'characters', autocomplete: 'off' });
  ic.addEventListener('input', () => { codice = ic.value.toUpperCase().trim(); });
  const inn = el('input', { placeholder: 'Il tuo nome', maxlength: '16', value: nome, autocomplete: 'off' });
  inn.addEventListener('input', () => { nome = inn.value; });
  b.appendChild(ic); b.appendChild(inn);
  if (errore) b.appendChild(el('div', { classe: 'errore', testo: errore }));
  b.appendChild(bottone('Entra', () => {
    if (codice.length !== 4) { errore = 'Scrivi le 4 lettere che vedi sulla TV'; disegna(); return; }
    if (!nome.trim()) { errore = 'Scrivi il tuo nome'; disegna(); return; }
    entra();
  }, 'ok'));
  app.appendChild(b);
}
function paginaAttesa() {
  app.appendChild(el('div', { classe: 'ingresso' }, [el('h1', { testo: 'Ci sei, ' + (nome.trim() || 'Giocatore') + '!' }),
    nota('Stanza ' + codice, 'La partita comincia quando il tavolo dà il via. Qui arriveranno le tue carte e le tue scelte.')]));
}

function paginaGioco() {
  const g = mio();
  if (g < 0) {
    app.appendChild(el('div', { classe: 'ingresso' }, [nota('Sei nella stanza ' + codice, 'In questa partita non hai un posto: guarda la TV. Se è un errore, chi gestisce il tavolo può liberare un posto.')]));
    return;
  }
  const me = s.g[g];
  app.appendChild(el('div', { classe: 'testa' }, [el('img', { src: `img/pedine/${me.naz}_pedina.webp`, alt: '' }),
    el('div', { style: 'flex:1;min-width:0' }, [el('div', { classe: 'nome', testo: me.nome + ' - ' + nomeNaz(me.naz) }),
      el('div', { classe: 'sotto', testo: `Turno ${s.turno} - ${NOMI_FASI[s.fase] || s.fase} - Tesoro ${me.tesoro} - Riserva ${me.riserva} - Città ${9 - me.citta_r} - AST ${me.ast}` })])]));
  const tocca = toccaA(g) && !s.fine;
  const at = s.attesa || {};
  let cosa;
  if (s.fine) cosa = 'La partita è finita: guarda i punteggi.';
  else if (tocca && inviato === chiaveAttesa) cosa = 'Inviato: aspetta la TV...';
  else if (tocca) cosa = 'Tocca a te: ' + (NOMI_FASI[at.tipo] || (at.tipo === 'cal_ripartisci' ? 'Calamità' : at.tipo === 'monoteismo' ? 'Monoteismo' : 'scegli'));
  else if (at.tipo && at.g !== undefined) cosa = `Aspetta: tocca a ${nomeG(at.g)} (${NOMI_FASI[at.tipo] || 'scelta'})`;
  else cosa = 'Aspetta: la TV sta svolgendo ' + (NOMI_FASI[s.fase] || 'il turno');
  app.appendChild(el('div', { classe: 'cosa' + (tocca && inviato !== chiaveAttesa ? '' : ' fermo'), testo: cosa }));
  const corpo = el('div', { classe: 'corpo' });
  const piede = el('div', { classe: 'piede' });
  app.appendChild(corpo);
  const err = s.errori?.[String(g)];
  if (err && tocca) corpo.appendChild(el('div', { classe: 'errore', testo: err }));
  if (scheda === 'gioca') {
    if (s.fine) finePartita(corpo);
    else if (tocca && inviato !== chiaveAttesa) azione(g, at, corpo, piede);
    else attesaGenerale(g, corpo);
  } else if (scheda === 'mappa') {
    corpo.style.padding = '4px';
    corpo.appendChild(mappaBox());
  } else if (scheda === 'carte') miaMano(g, corpo);
  else if (scheda === 'diario') diario(corpo);
  if (piede.children.length) app.appendChild(piede);
  app.appendChild(el('div', { classe: 'schede' }, [['gioca', 'Gioca'], ['mappa', 'Mappa'], ['carte', 'Carte'], ['diario', 'Diario']].map(([k, t]) =>
    el('div', { classe: scheda === k ? 'qui' : '', testo: t, tocca: () => { scheda = k; disegna(); } }))));
}
function attesaGenerale(g, corpo) {
  corpo.appendChild(mappaBox(Math.min(360, window.innerHeight * 0.45)));
  const p = s.tel?.[String(g)]?.punti;
  if (p) corpo.appendChild(nota('I tuoi punti adesso', `Civiltà ${p.civ}, merci ${p.merci}, Tesoro ${p.tesoro}, AST ${p.ast}, città ${p.citta}: totale ${p.tot}.`));
  const ultime = (s.log || []).slice(-5).reverse();
  corpo.appendChild(el('div', { classe: 'nota diario' }, ultime.map((l) => el('div', { testo: l.m }))));
}
function finePartita(corpo) {
  const r = s.g.map((x, g) => [g, s.punteggi?.[g]?.tot ?? s.tel?.[String(g)]?.punti?.tot ?? 0]).sort((a, b) => b[1] - a[1]);
  corpo.appendChild(nota('Classifica', null));
  corpo.appendChild(el('div', { classe: 'nota punti' }, r.flatMap(([g, t]) => [el('div', { testo: `${nomeG(g)} (${nomeNaz(s.g[g].naz)})` }), el('b', { testo: String(t) })])));
}
function diario(corpo) {
  corpo.appendChild(el('div', { classe: 'nota diario' }, (s.log || []).slice().reverse().map((l) => el('div', { testo: l.m, style: l.g >= 0 && l.g < s.g.length ? `color:${coloreNaz(s.g[l.g].naz)}` : '' }))));
}
function miaMano(g, corpo) {
  const me = s.g[g];
  const t = s.tel?.[String(g)];
  corpo.appendChild(nota('Carte commercio', `${me.mano.length} carte${t ? `, valore ${t.val}` : ''}. Tieni premuta una carta per leggerla.`));
  corpo.appendChild(el('div', { classe: 'mani' }, ordina(me.mano).map((c) => cartaMerce(c))));
  corpo.appendChild(nota('Carte Civiltà', me.civ.length ? `${me.civ.length} carte` : 'Non ne hai ancora.'));
  if (me.civ.length) corpo.appendChild(el('div', { classe: 'mani civ' }, me.civ.map((c) => cartaCiv(c))));
}
const ordina = (m) => m.slice().sort((a, b) => (eCal(a) - eCal(b)) || (valoreTipo(tipoCarta(b)) - valoreTipo(tipoCarta(a))) || a.localeCompare(b));

// ---------------------------------------------------------------- le scelte
function azione(g, at, corpo, piede) {
  const t = s.tel?.[String(g)] || {};
  const me = s.g[g];
  switch (at.tipo) {
    case 'partenza': {
      corpo.appendChild(nota(null, 'Tocca sulla mappa l\'area dorata dove comincia la tua nazione.'));
      for (const a of at.aree) evidenzia[a] = 'rgba(224,168,46,0.55)';
      corpo.appendChild(mappaBox());
      if (!sel.centrato) { sel.centrato = true; requestAnimationFrame(() => { centra(at.aree); disegnaMappa(); }); }
      mappaTocca = (a) => { if (at.aree.includes(a)) { sel.area = a; disegna(); } };
      scelta = sel.area ?? -1;
      piede.appendChild(bottone('Comincia qui', () => chiudi('partenza', { area: sel.area }), 'ok', sel.area === undefined));
      break;
    }
    case 'tasse': {
      corpo.appendChild(nota('Tasse', `Hai ${at.citta} città. Ogni città versa nel Tesoro le pedine che scegli (di solito 2). Più tasse = più Tesoro ma meno pedine sulla mappa.`));
      const r = el('div', { classe: 'riga b' });
      for (const n of [1, 2, 3]) r.appendChild(bottone(`${n} per città`, () => chiudi('tasse', { aliquota: n }), n === 2 ? 'ok' : ''));
      corpo.appendChild(r);
      break;
    }
    case 'navi': {
      const mie = (s.navi || []).map((n, i) => [i, n]).filter(([, n]) => n.g === g);
      if (sel.tieni === undefined) { sel.tieni = mie.map(([i]) => i); sel.nuove = []; }
      corpo.appendChild(nota('Navi', 'Una nave nuova costa 2 pedine (dal Tesoro o dall\'area), mantenerla 1. Al massimo 4 navi. Tocca le aree dorate sulla mappa per costruirne una.'));
      for (const [i, n] of mie) {
        const a = MAPPA.acque[n.n - 1].area;
        const on = sel.tieni.includes(i);
        corpo.appendChild(bottone(`${on ? 'Tieni' : 'Lascia'} la nave presso un'area con ${s.aree[a].p[g]} pedine`, () => { if (on) sel.tieni = sel.tieni.filter((x) => x !== i); else sel.tieni.push(i); disegna(); }, on ? 'verde' : 'chiaro'));
      }
      for (const a of t.nav || []) evidenzia[a] = 'rgba(224,168,46,0.5)';
      for (const a of sel.nuove) evidenzia[a] = 'rgba(192,26,16,0.55)';
      corpo.appendChild(mappaBox(Math.min(340, window.innerHeight * 0.42)));
      mappaTocca = (a) => {
        if (!(t.nav || []).includes(a)) return;
        if (sel.tieni.length + sel.nuove.length >= 4) return;
        sel.nuove.push(a); disegna();
      };
      if (sel.nuove.length) corpo.appendChild(bottone(`Togli le ${sel.nuove.length} navi nuove`, () => { sel.nuove = []; disegna(); }, 'chiaro'));
      piede.appendChild(bottone('Conferma le navi', () => chiudi('navi', { tieni: sel.tieni, nuove: sel.nuove }), 'ok'));
      break;
    }
    case 'movimento': {
      const mv = t.mov || {};
      corpo.appendChild(nota(null, sel.da ? 'Ora tocca l\'area di arrivo (dorata), scegli quante pedine e premi Muovi.' : 'Tocca una tua area (verde) da cui muovere le pedine.'));
      if (!sel.da) for (const a of Object.keys(mv)) evidenzia[a] = 'rgba(80,170,50,0.5)';
      else {
        for (const [b, modo] of Object.entries(mv[sel.da]?.d || {})) evidenzia[b] = modo === 'mare' ? 'rgba(47,127,168,0.6)' : 'rgba(224,168,46,0.55)';
        evidenzia[sel.da] = 'rgba(80,170,50,0.5)';
      }
      scelta = sel.a || -1;
      corpo.appendChild(mappaBox());
      mappaTocca = (a) => {
        if (!sel.da || a === sel.da) { if (mv[a]) { sel = { da: a, n: mv[a].l }; scelta = -1; disegna(); } else if (a === sel.da) { sel = {}; disegna(); } return; }
        if (mv[sel.da].d[a]) { sel.a = a; disegna(); } else if (mv[a]) { sel = { da: a, n: mv[a].l }; disegna(); }
      };
      if (sel.da) {
        const max = Math.min(mv[sel.da].l, mv[sel.da].d[sel.a] === 'mare' ? 5 : 99);
        sel.n = Math.min(sel.n || max, max);
        corpo.appendChild(el('div', { classe: 'passo' }, [bottone('-', () => { sel.n = Math.max(1, sel.n - 1); disegna(); }), el('div', { classe: 'n', testo: String(sel.n) }),
          bottone('+', () => { sel.n = Math.min(max, sel.n + 1); disegna(); }), el('div', { testo: `pedine (puoi muoverne ${max})${mv[sel.da].d[sel.a] === 'mare' ? ', in nave' : ''}` })]));
        piede.appendChild(bottone('Annulla', () => { sel = {}; disegna(); }));
        piede.appendChild(bottone('Muovi', () => { manda('mossa', { da: sel.da, a: sel.a, n: sel.n }); sel = {}; disegna(); }, 'ok', !sel.a));
      } else piede.appendChild(bottone('Ho finito di muovere', () => chiudi('fine_movimento', {}), 'ok'));
      break;
    }
    case 'citta': {
      const cb = t.cb || {};
      corpo.appendChild(nota(null, `Tocca un'area dorata per costruirci una città (6 pedine su un sito, 12 senza). Ti restano ${me.citta_r} città.`));
      for (const a of Object.keys(cb)) evidenzia[a] = 'rgba(224,168,46,0.6)';
      corpo.appendChild(mappaBox());
      mappaTocca = (a) => { if (cb[a] !== undefined) manda('costruisci', { area: a }); };
      piede.appendChild(bottone('Ho finito con le città', () => chiudi('fine_citta', {}), 'ok'));
      break;
    }
    case 'oro': {
      const max = Math.floor(me.tesoro / 18);
      corpo.appendChild(nota('Carte del mazzo IX', `Ogni carta costa 18 pedine del Tesoro (ne hai ${me.tesoro}). Quante ne compri?`));
      const r = el('div', { classe: 'riga b' });
      for (let n = 0; n <= Math.min(max, 4); n++) r.appendChild(bottone(n === 0 ? 'Nessuna' : String(n), () => chiudi('oro', { n }), n === 0 ? '' : 'ok'));
      corpo.appendChild(r);
      break;
    }
    case 'commercio': commercio(g, corpo, piede); break;
    case 'civilta': civilta(g, t, corpo, piede); break;
    case 'monoteismo': {
      corpo.appendChild(nota('Monoteismo', 'Puoi convertire le unità di un altro giocatore in un\'area dorata: tocca l\'area, oppure rinuncia.'));
      for (const a of at.aree) evidenzia[a] = 'rgba(224,168,46,0.6)';
      corpo.appendChild(mappaBox());
      if (!sel.centrato) { sel.centrato = true; requestAnimationFrame(() => { centra(at.aree); disegnaMappa(); }); }
      scelta = sel.area ?? -1;
      mappaTocca = (a) => { if (at.aree.includes(a)) { sel.area = a; disegna(); } };
      piede.appendChild(bottone('Rinuncio', () => chiudi('scelta', { area: -1 })));
      piede.appendChild(bottone('Converti', () => chiudi('scelta', { area: sel.area }), 'ok', sel.area === undefined));
      break;
    }
    case 'cal_ripartisci': {
      if (!sel.rip) sel.rip = {};
      const tot = Object.values(sel.rip).reduce((x, y) => x + y, 0);
      corpo.appendChild(nota('Calamità: chi colpire', `Devi assegnare in tutto ${at.totale} ${at.unita === 'citta' ? 'città' : 'punti'} agli altri giocatori, al massimo ${at.max} a testa.`));
      for (const h of at.candidati) {
        const n = sel.rip[h] || 0;
        corpo.appendChild(el('div', { classe: 'passo nota' }, [el('div', { style: 'flex:1', testo: `${nomeG(h)} (${nomeNaz(s.g[h].naz)})` }),
          bottone('-', () => { sel.rip[h] = Math.max(0, n - 1); disegna(); }), el('div', { classe: 'n', testo: String(n) }),
          bottone('+', () => { if (n < at.max && tot < at.totale) { sel.rip[h] = n + 1; disegna(); } })]));
      }
      piede.appendChild(bottone(`Conferma (${tot} su ${at.totale})`, () => chiudi('scelta', { rip: sel.rip }), 'ok', tot !== at.totale));
      break;
    }
    default:
      corpo.appendChild(nota(null, 'Guarda la TV.'));
  }
}

// ---------------------------------------------------------------- commercio
function commercio(g, corpo, piede) {
  const me = s.g[g];
  const comm = s.comm || {};
  const prop = comm.proposte || [];
  const perMe = prop.filter((p) => p.a === g && p.stato === 'aperta');
  const mie = prop.filter((p) => p.da === g && p.stato === 'aperta');
  // proposta in arrivo che sto accettando
  if (sel.risp !== undefined) {
    const p = prop.find((x) => x.id === sel.risp);
    if (!p || p.stato !== 'aperta') { sel = {}; } else {
      sel.carte = sel.carte || [];
      corpo.appendChild(nota(`Accetti da ${nomeG(p.da)}`, `Scegli ${p.chiedi_n} carte da dare: fra queste devono esserci ${p.chiedi.map((x) => CARTE.merci[x]?.nome || x).join(' e ')}.`));
      corpo.appendChild(el('div', { classe: 'mani' }, ordina(me.mano).map((c) => cartaMerce(c, { classe: sel.carte.includes(c) ? 'sel' : '', tocca: () => {
        if (sel.carte.includes(c)) sel.carte = sel.carte.filter((x) => x !== c); else sel.carte.push(c); disegna();
      } }))));
      piede.appendChild(bottone('Indietro', () => { sel = {}; disegna(); }));
      piede.appendChild(bottone(`Dai ${sel.carte.length} carte`, () => { manda('rispondi', { id: p.id, accetta: true, carte: sel.carte }); sel = {}; disegna(); }, 'ok', sel.carte.length !== p.chiedi_n));
      return;
    }
  }
  if (sel.nuova) {
    nuovaProposta(g, corpo, piede);
    return;
  }
  for (const p of perMe) {
    const desc = `${nomeG(p.da)} ti offre ${p.dare.length} carte, fra cui ${p.dich.map((x) => CARTE.merci[x]?.nome || x).join(' e ')}. In cambio chiede ${p.chiedi_n} carte, fra cui ${p.chiedi.map((x) => CARTE.merci[x]?.nome || x).join(' e ')}.`;
    corpo.appendChild(el('div', { classe: 'nota' }, [el('div', { classe: 'titoletto', testo: 'Proposta per te' }), el('div', { testo: desc }),
      el('div', { classe: 'riga b', style: 'margin-top:6px' }, [bottone('Rifiuta', () => manda('rispondi', { id: p.id, accetta: false })), bottone('Accetta', () => { sel = { risp: p.id, carte: [] }; disegna(); }, 'ok')])]));
  }
  for (const p of mie) {
    corpo.appendChild(el('div', { classe: 'nota' }, [el('div', { testo: `In attesa di ${nomeG(p.a)}: offri ${p.dare.length} carte, chiedi ${p.chiedi_n}.` }),
      bottone('Ritira la proposta', () => manda('ritira', { id: p.id }), 'chiaro')]));
  }
  const des = Object.entries(comm.desideri || {}).filter(([h]) => Number(h) !== g && (comm.chi || []).includes(Number(h)));
  if (des.length) corpo.appendChild(nota('Cosa cercano gli altri', des.map(([h, d]) => {
    const off = (comm.offerte || {})[h] || [];
    return `${nomeG(h)}: ${(d || []).map((x) => CARTE.merci[x]?.nome || x).join(', ') || '-'}` + (off.length ? ` (offre ${off.map((x) => CARTE.merci[x]?.nome || x).join(', ')})` : '');
  }).join('. ')));
  corpo.appendChild(nota('La tua mano', `${me.mano.length} carte. Tieni premuta per leggere.`));
  corpo.appendChild(el('div', { classe: 'mani' }, ordina(me.mano).map((c) => cartaMerce(c))));
  piede.appendChild(bottone('Ho finito', () => chiudi('fine_commercio', {})));
  piede.appendChild(bottone('Nuova proposta', () => { sel = { nuova: true, dare: [], dich: [], chiedi: [], chiedi_n: 3, a: -1 }; disegna(); }, 'ok', me.mano.length < 3));
}
function nuovaProposta(g, corpo, piede) {
  const me = s.g[g];
  const comm = s.comm || {};
  const altri = (comm.chi || []).filter((h) => h !== g && !(comm.finito || []).includes(h));
  corpo.appendChild(nota('1. Con chi?', null));
  corpo.appendChild(el('div', { classe: 'riga b' }, altri.map((h) => bottone(nomeG(h), () => { sel.a = h; disegna(); }, sel.a === h ? 'ok' : 'chiaro'))));
  corpo.appendChild(nota('2. Le carte che dai (almeno 3)', 'Tocca le carte. Puoi anche passare calamità scambiabili.'));
  corpo.appendChild(el('div', { classe: 'mani' }, ordina(me.mano).map((c) => cartaMerce(c, { classe: sel.dare.includes(c) ? 'sel' : '', tocca: () => {
    if (sel.dare.includes(c)) sel.dare = sel.dare.filter((x) => x !== c); else sel.dare.push(c);
    sel.dich = []; sel.chiedi_n = Math.max(3, sel.dare.length); disegna();
  } }))));
  const tipiDati = [];
  for (const c of sel.dare) if (!eCal(c)) tipiDati.push(tipoCarta(c));
  corpo.appendChild(nota('3. Le due carte che dichiari', 'Devono essere davvero fra quelle che dai.'));
  const r = el('div', { classe: 'riga' });
  tipiDati.forEach((t, i) => {
    const k = t + '#' + i;
    const on = sel.dich.includes(k);
    r.appendChild(el('span', { classe: 'tag' + (on ? ' on' : ''), testo: CARTE.merci[t].nome, tocca: () => {
      if (on) sel.dich = sel.dich.filter((x) => x !== k); else if (sel.dich.length < 2) sel.dich.push(k); disegna();
    } }));
  });
  corpo.appendChild(r);
  corpo.appendChild(nota('4. Le due carte che chiedi', null));
  const r2 = el('div', { classe: 'riga' });
  for (const t of Object.keys(CARTE.merci)) {
    const n = sel.chiedi.filter((x) => x === t).length;
    r2.appendChild(el('span', { classe: 'tag' + (n ? ' on' : ''), testo: CARTE.merci[t].nome + (n > 1 ? ' x2' : ''), tocca: () => {
      if (sel.chiedi.length < 2) sel.chiedi.push(t); else sel.chiedi = [t]; disegna();
    } }));
  }
  corpo.appendChild(r2);
  corpo.appendChild(el('div', { classe: 'passo nota' }, [el('div', { style: 'flex:1', testo: 'Carte che chiedi in tutto' }),
    bottone('-', () => { sel.chiedi_n = Math.max(3, sel.chiedi_n - 1); disegna(); }), el('div', { classe: 'n', testo: String(sel.chiedi_n) }), bottone('+', () => { sel.chiedi_n += 1; disegna(); })]));
  const ok = sel.a >= 0 && sel.dare.length >= 3 && sel.dich.length === 2 && sel.chiedi.length === 2;
  piede.appendChild(bottone('Indietro', () => { sel = {}; disegna(); }));
  piede.appendChild(bottone('Proponi', () => {
    manda('proponi', { a: sel.a, dare: sel.dare, dich: sel.dich.map((k) => k.split('#')[0]), chiedi: sel.chiedi, chiedi_n: sel.chiedi_n });
    sel = {}; disegna();
  }, 'ok', !ok));
}

// ---------------------------------------------------------------- carte Civiltà
function civilta(g, t, corpo, piede) {
  const me = s.g[g];
  const cv = t.civ || {};
  sel.carte = sel.carte || [];
  const tot = sel.carte.reduce((x, c) => x + (cv[c]?.[0] || 0), 0);
  const disp = (t.val || 0) + me.tesoro;
  corpo.appendChild(nota('Compra carte Civiltà', `Puoi spendere carte merce (valore ${t.val || 0}) e Tesoro (${me.tesoro}): in tutto circa ${disp}. Il costo sotto ogni carta tiene già conto dei crediti. Tieni premuta una carta per leggerla.`));
  corpo.appendChild(el('div', { classe: 'mani civ' }, ORDINE_CIV.map((c) => {
    const pos = me.civ.includes(c);
    const [costo, ok] = cv[c] || [CARTE.civilta[c].costo, false];
    return cartaCiv(c, { classe: (sel.carte.includes(c) ? 'sel' : '') + (pos || !ok ? ' no' : ''), eti: pos ? 'tua' : String(costo), etiClasse: !pos && costo > disp ? 'rossa' : '',
      tocca: pos || !ok ? null : () => { if (sel.carte.includes(c)) sel.carte = sel.carte.filter((x) => x !== c); else sel.carte.push(c); disegna(); } });
  })));
  piede.appendChild(bottone('Non compro', () => chiudi('compra', { carte: [] })));
  piede.appendChild(bottone(sel.carte.length ? `Compra (${tot})` : 'Compra', () => chiudi('compra', { carte: sel.carte }), 'ok', !sel.carte.length || tot > disp));
}

disegna();
if (codice.length === 4 && nome.trim()) entra();
