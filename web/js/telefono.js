// Il telefono del giocatore: entra nella stanza con il QR code, vede la propria mano e decide da qui.
// Il tabellone resta sullo schermo grande (TV, iPad o computer): qui niente mappa.
import { creaRete, RADICE, unisci } from './rete.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const COLORI = ['#9e5cc7', '#edd438', '#33b85c', '#339ef2'];
const ERE = ['', 'Marinai', 'Cercatori di Pianeti', 'Viaggiatori delle Stelle'];
const GRUPPI = [['ricerca', 'Ricerca'], ['produzione', 'Produzione'], ['genetica', 'Genetica'], ['rivelazione', 'Rivelazione'], ['movimento', 'Movimento'],
  ['esplorazione', 'Esplorazione'], ['costruzione', 'Costruzione'], ['progresso', 'Progresso (la carta diventa Infra)'], ['speciale', 'Azione speciale'],
  ['riconverti', 'Riconversione'], ['razzia', 'Razzia'], ['colonizza', 'Colonizzare'], ['passa', '']];

let rete = null;
let uid = '';
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let nome = '';
try { nome = localStorage.getItem('spacecorps_nome') || ''; } catch (e) { /* ok */ }
let pacco = null;       // ultimo stato arrivato dal tavolo
let dentro = false;
let inviata = -1;       // numero dello stato a cui ho gia' risposto
let errore = '';
let grande = '';
let conferma = -1;      // indice della mossa da confermare
let scelte = [];        // carte selezionate

function el(tag, attr, figli) {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attr || {})) {
    if (k === 'testo') e.textContent = v;
    else if (k === 'tocca') e.addEventListener('click', v);
    else if (k === 'classe') e.className = v;
    else if (k === 'spento') { if (v) e.disabled = true; }
    else e.setAttribute(k, v);
  }
  for (const f of figli || []) if (f) e.appendChild(f);
  return e;
}
const carta = (id) => `img/carte/${id}.webp`;

async function entra() {
  errore = '';
  try {
    if (!rete) { rete = creaRete(); uid = await rete.init(); }
    const h = await rete.get(`${RADICE}/${codice}/host`);
    if (!h) { errore = 'La stanza ' + codice + ' non esiste. Controlla il codice sullo schermo grande.'; disegna(); return; }
    try { localStorage.setItem('spacecorps_nome', nome); } catch (e) { /* ok */ }
    await rete.set(`${RADICE}/${codice}/seats/${uid}`, { uid, name: nome.slice(0, 16) || 'Giocatore' });
    dentro = true;
    rete.on(`${RADICE}/${codice}/game`, (v) => {
      const j = unisci(v);
      if (!j) return;
      let nuovo = null;
      try { nuovo = JSON.parse(j); } catch (e) { return; }
      if (!pacco || pacco.n !== nuovo.n) {
        conferma = -1;
        scelte = (nuovo.tel && nuovo.tel.filtro) ? nuovo.tel.filtro.slice() : [];
      }
      pacco = nuovo;
      disegna();
    });
    disegna();
  } catch (e) {
    errore = 'Non riesco a collegarmi: ' + (e?.message || e);
    disegna();
  }
}

function manda(k, v) {
  if (!pacco) return;
  inviata = pacco.n;
  rete.push(`${RADICE}/${codice}/acts`, { s: uid, k, v: JSON.stringify(Object.assign({ n: pacco.n }, v)) });
  disegna();
}

function schermataIngresso() {
  const inC = el('input', { placeholder: 'Codice della stanza', maxlength: 4, value: codice, autocapitalize: 'characters' });
  const inN = el('input', { placeholder: 'Il tuo nome', maxlength: 16, value: nome });
  return [el('h1', { testo: 'SPACE CORPS' }), el('div', { classe: 'box' }, [
    el('div', { classe: 'titolo', testo: 'Entra al tavolo' }),
    el('div', { classe: 'piccolo', testo: 'Codice della stanza (sullo schermo grande)' }), inC,
    el('div', { classe: 'piccolo', testo: 'Il tuo nome' }), inN,
    el('button', { classe: 'ok', testo: 'Entra', tocca: () => { codice = inC.value.toUpperCase().trim(); nome = inN.value.trim(); if (codice.length === 4) entra(); } }),
    errore ? el('div', { classe: 'errore', testo: errore }) : null,
  ])];
}

function mioPosto() {
  return pacco && pacco.posti ? pacco.posti.indexOf(uid) : -1;
}

function boxGiocatori(s, io) {
  const righe = s.giocatori.map((p, i) => el('div', { classe: 'riga' }, [
    el('span', { classe: 'disco', style: `background:${COLORI[p.colore]}` }),
    el('span', { classe: 'n', testo: p.nome + (i === s.turno ? '  (di turno)' : '') }),
    el('span', { classe: 'piccolo', testo: `carte ${p.mano.length}` }),
    el('span', { style: 'color:#fad04d;min-width:52px;text-align:right', testo: p.profitto + 'Ŧ' }),
  ]));
  return el('div', { classe: 'box' }, righe);
}

function boxMano(s, io, attiva) {
  const p = s.giocatori[io];
  const carte = p.mano.map((id) => {
    const c = el('div', { classe: 'c' + (scelte.includes(id) ? ' sel' : '') }, [el('img', { src: carta(id), alt: id })]);
    c.addEventListener('click', () => {
      if (!attiva) { grande = carta(id); disegna(); return; }
      if (scelte.includes(id)) scelte = scelte.filter((x) => x !== id); else scelte.push(id);
      conferma = -1;
      manda('filtro', { carte: scelte });
      inviata = -1;
      disegna();
    });
    return c;
  });
  return el('div', { classe: 'box' }, [
    el('h2', { testo: attiva ? 'La tua mano: tocca le carte che vuoi giocare' : 'La tua mano' }),
    el('div', { classe: 'mano' }, carte),
    attiva && scelte.length ? el('button', { classe: 'no', testo: 'Deseleziona tutto', tocca: () => { scelte = []; manda('filtro', { carte: [] }); inviata = -1; disegna(); } }) : null,
  ]);
}

function dettagli(m, s) {
  const parti = [];
  if (m.spesa) parti.push(`spendi ${m.spesa}Ŧ`);
  if (m.penale) parti.push(`non schermato: perdi ${m.penale}Ŧ`);
  const io = mioPosto();
  if (m.hq !== undefined && m.hq !== io) parti.push(`usi l'Infra di ${s.giocatori[m.hq].nome}`);
  return parti.join(', ');
}

function boxScelta(s, tel, io) {
  const figli = [];
  if (conferma >= 0 && tel.mosse[conferma]) {
    const m = tel.mosse[conferma];
    figli.push(el('div', { classe: 'titolo', testo: m.x }));
    const d = dettagli(m, s);
    if (d) figli.push(el('div', { classe: 'piccolo', testo: d }));
    if (m.carte && m.carte.length) figli.push(el('div', { classe: 'mini' }, m.carte.map((id) => el('img', { src: carta(id) }))));
    figli.push(el('button', { classe: 'ok', testo: 'Conferma', tocca: () => manda('indice', { i: conferma }) }));
    figli.push(el('button', { classe: 'no', testo: 'Annulla', tocca: () => { conferma = -1; disegna(); } }));
    return el('div', { classe: 'box' }, figli);
  }
  if (tel.tipo !== 'azione') {
    figli.push(el('div', { classe: 'titolo', testo: tel.titolo || 'Scegli' }));
    if (tel.carta) figli.push(el('div', { classe: 'carte' }, [el('div', { classe: 'c' }, [el('img', { src: carta(tel.carta) })])]));
    const conCarta = []; const altri = [];
    tel.mosse.forEach((m, i) => {
      if ((m.t === 'ricerca' || m.t === 'offerta') && m.da >= 0) {
        conCarta.push(el('div', { classe: 'c' }, [el('img', { src: carta(s.offerte[m.da]), tocca: () => manda('indice', { i }) })]));
      } else if (m.t === 'progresso_scelta' && m.img !== undefined) {
        altri.push(el('img', { src: `img/progresso/${String(m.img).padStart(2, '0')}.webp`, style: 'width:100%;border-radius:8px;margin:4px 0', tocca: () => manda('indice', { i }) }));
      } else {
        altri.push(el('button', { classe: m.t === 'vantaggio' && m.si ? 'no' : '', testo: m.x, tocca: () => manda('indice', { i }) }));
      }
    });
    if (conCarta.length) figli.push(el('div', { classe: 'carte' }, conCarta));
    figli.push(...altri);
    return el('div', { classe: 'box' }, figli);
  }
  figli.push(el('div', { classe: 'titolo', testo: scelte.length ? 'Con le carte scelte puoi:' : 'Tocca a te: scegli un\'azione (o prima le carte)' }));
  for (const [t, titolo] of GRUPPI) {
    const lista = [];
    tel.mosse.forEach((m, i) => { if (m.t === t) lista.push([m, i]); });
    if (!lista.length) continue;
    if (titolo) figli.push(el('h2', { testo: titolo }));
    for (const [m, i] of lista) {
      const serve = (m.carte && m.carte.length && !scelte.length) || m.spesa || m.penale;
      const b = el('button', { classe: t, testo: m.x + (dettagli(m, s) ? '  (' + dettagli(m, s) + ')' : ''), tocca: () => { if (serve) { conferma = i; disegna(); } else manda('indice', { i }); } });
      figli.push(b);
    }
  }
  return el('div', { classe: 'box' }, figli);
}

function disegna() {
  app.innerHTML = '';
  let figli = [];
  if (!dentro) figli = schermataIngresso();
  else if (!pacco || !pacco.s) {
    figli = [el('h1', { testo: 'SPACE CORPS' }), el('div', { classe: 'box' }, [el('div', { classe: 'titolo', testo: 'Sei al tavolo ' + codice }),
      el('div', { classe: 'piccolo', testo: 'Aspetta che la partita cominci sullo schermo grande.' })])];
  } else {
    const s = pacco.s;
    const io = mioPosto();
    figli.push(el('div', { classe: 'piccolo', style: 'text-align:center', testo: 'Era ' + ERE[s.era] + '  -  stanza ' + codice }));
    if (io < 0) {
      figli.push(el('div', { classe: 'box' }, [el('div', { classe: 'titolo', testo: 'La partita è già cominciata: stai guardando.' })]));
      figli.push(boxGiocatori(s, io));
    } else {
      const p = s.giocatori[io];
      figli.push(el('div', { classe: 'box testa' }, [el('span', { classe: 'disco', style: `background:${COLORI[p.colore]}` }),
        el('span', { classe: 'nome', testo: p.nome }), el('span', { classe: 'prof', testo: p.profitto + 'Ŧ' })]));
      const tel = pacco.tel || {};
      const tocca = tel.g === io && !s.finita;
      if (s.finita) {
        const nomi = s.vincitori.map((g) => s.giocatori[g].nome).join(' e ');
        figli.push(el('div', { classe: 'box' }, [el('div', { classe: 'titolo', testo: 'Partita finita. Vince ' + nomi + '.' })]));
      } else if (tocca && inviata === pacco.n) {
        figli.push(el('div', { classe: 'box' }, [el('div', { classe: 'titolo', testo: 'Inviato...' })]));
      } else if (tocca) {
        if (tel.tipo === 'azione' && conferma < 0) figli.push(boxMano(s, io, true));
        figli.push(boxScelta(s, tel, io));
      } else {
        const chi = s.attesa ? s.giocatori[s.attesa.g].nome : '';
        figli.push(el('div', { classe: 'box' }, [el('div', { classe: 'titolo', testo: chi ? 'Sta decidendo ' + chi + '.' : 'Attendi.' })]));
      }
      if (!(tocca && tel.tipo === 'azione' && conferma < 0 && inviata !== pacco.n)) figli.push(boxMano(s, io, false));
      figli.push(boxGiocatori(s, io));
    }
    const ult = (s.diario || []).slice(-5).map((d) => el('div', { classe: 'diario', testo: d.t }));
    figli.push(el('div', { classe: 'box' }, [el('h2', { testo: 'Diario' }), ...ult]));
  }
  for (const f of figli) app.appendChild(f);
  if (grande) app.appendChild(el('div', { classe: 'grande', tocca: () => { grande = ''; disegna(); } }, [el('img', { src: grande })]));
}

disegna();
if (codice && nome) entra();
