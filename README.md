# Space Corps

Versione digitale di **SpaceCorp: 2025-2300 AD** (John Butterfield, GMT Games 2018) fatta con Godot 4.7, da 2 a 4 giocatori.
Si gioca qui: https://tannoiser2.github.io/Space-Corps/

## Cosa c'è

- **Le tre ere complete** (Marinai, Cercatori di Pianeti, Viaggiatori delle Stelle) con le regole multigiocatore: tutte le carte azione,
  i Vantaggi, le carte Tempo, basi specializzate, radiazioni e schermatura, aggiunte al transito, carte Progresso, colonie,
  contratti con i premi che si accumulano, Produzione ereditata, segnalini Oltre, Braccio di Orione, punteggio finale.
- **Carte in italiano con la grafica originale**: illustrazione e fondo delle carte del gioco, testi ricomposti (`tools/carte_it.py`).
- **Tabellone 3D** con i modellini delle basi (dagli STL di Stefano), i team, le tessere Scoperta e le colonie; **vista 2D** dall'alto.
  Camera: trascinare per spostarsi, rotella o pizzico per lo zoom, tasto destro o due dita per girare e inclinare.
- **Le carte sono i comandi**: si toccano le carte da giocare e poi l'azione o il sito sulla mappa; oppure si tocca direttamente
  un sito e il gioco propone le carte meno preziose che bastano. La mano sta sotto il tavolo o in un pannello a lato.
- **IA** per i posti senza giocatore (tre livelli) e partite a turni sullo stesso schermo.
- **Tavolo sulla TV con i telefoni**: la TV (o l'iPad, o il computer) apre una stanza e mostra il codice QR; ogni giocatore vede la
  propria mano e decide dal telefono con una pagina semplice, senza mappa. Chi ha un computer o un iPad può entrare nella stanza
  anche con il gioco completo.
- **Salvataggi**: la partita si riprende dal menu; le stanze stanno su Firebase in `spacecorps/rooms`.
- **Scheda del Business e Plancia laterale** sul tavolo, accanto al tabellone e tradotte in italiano
  (`tools/scheda_it.py`, `tools/laterale_it.py`): pista del profitto con i segnalini, segnalini dei contratti completati,
  carte Progresso e colonie ancora disponibili. In alto i pulsanti Tabellone, Contratti e Tecnologie spostano la vista.
- **Ventures**: i 14 quartier generali con le loro regole speciali (per era, con il Leader), mani iniziali e team propri,
  il Passo 6 di ogni HQ, l'ottavo contratto scelto a ogni era, la scelta del profitto finale standard o alternativo
  al secondo contratto dei Viaggiatori. Dal menu: Espansione, Ventures; l'HQ si sceglie o si estrae a caso.

- **Solitario ufficiale** contro la Competizione: mazzo della Competizione con l'era successiva (Marinai e carte Tempo
  nei Viaggiatori), Azioni Sito, Scoperta e Contratto, Offerte con le icone e la legenda di ogni tabellone, Progresso,
  tazza delle basi con gli Eventi Corrispondenza, colonie della Competizione, i Vantaggi con gli effetti del solitario,
  1º Oltre, fine dell'era e giudizio finale. Le azioni stampate su ogni carta sono in `tools/competizione.txt`.

## Non ancora fatto

- **Solitario di Ventures** (giocatore con il lato 1P di un HQ contro uno dei 4 HQ della Competizione, aiuto di gioco
  aggiornato): servono le scansioni del lato 1P delle 10 plance, delle 4 plance della Competizione e dell'aiuto di gioco,
  che non sono nel modulo TTS. Le regole aggiornate delle Azioni Sito ci sono già, come opzione del solitario base.
- Solitario: le **5 colonie del solitario** che non sono nel modulo TTS (ce ne sono 6 su 11) e le carte opzionali
  Situazioni delle Ere.
- Ventures, D.P. Roberts: la Missione furtiva (Pista Stellare Furtiva) non c'è.
- Testi inglesi stampati sui tre tabelloni (i nomi dei siti compaiono in italiano nell'interfaccia).
- Scelte rese automatiche: piazzamento con i segnalini Oltre a inizio era, Focus sensoriale (sceglie la tessera migliore),
  Socio occulto in caso di parità, modo di pagare i Punti Colonia (usa prima ciò che non costa).

## Struttura

- `dati/*.json` carte, tessere, tabelloni, contratti (generati da `tools/genera_dati.py`)
- `scripts/motore.gd` regole: lo stato è un dizionario salvabile in JSON, `mosse()` elenca le scelte lecite, `applica()` ne esegue una
- `scripts/ia.gd` avversario artificiale
- `scripts/tavolo.gd` tabellone 3D e 2D, camera con mouse e tocco
- `scripts/main.gd` menu, schermata di gioco, stanza online
- `scripts/rete.gd` + `web/js/` ponte con Firebase e pagina dei telefoni (`web/telefono.html`)
- `tools/` estrazione della grafica dal modulo di Tabletop Simulator, carte in italiano, controllo dei caratteri, costruzione web
- `tests/sim.gd` partite automatiche, `tests/regole.gd` verifiche delle regole, `tests/foto.gd` fotografie dell'interfaccia,
  `tests/web.py` prova con TV e telefoni nel browser

## Prove

```
godot --headless --path . -s tests/regole.gd
godot --headless --path . -s tests/sim.gd -- 30 ia
godot --headless --path . -s tests/sim.gd -- 30 ia v      # con Ventures e HQ a caso
godot --headless --path . -s tests/ventures.gd           # ogni HQ con 2, 3 e 4 giocatori
godot --headless --path . -s tests/solo.gd -- 10          # solitario contro la Competizione
python3 tools/controlla_glifi.py
tools/costruisci_web.sh godot
python3 tests/web.py
```

## Pubblicazione

Il workflow `Pubblica` parte a mano (Actions → Pubblica → Run workflow) oppure con un commit che contiene `[pubblica]` nel messaggio.

Grafica del gioco originale (Kurt Miller, Shrox, Chad Jensen, Mark Simonitch), usata per uso personale.
