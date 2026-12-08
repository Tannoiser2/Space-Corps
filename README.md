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

## Non ancora fatto

- Espansione **Ventures**: le 14 plance HQ, l'ottavo contratto e i punteggi alternativi sono trascritti e tradotti in
  `tools/dati_ventures.py`, ma le loro regole speciali non sono ancora nel motore (si gioca con la plancia standard).
- **Solitario ufficiale** contro la Competizione.
- Tessere Scoperta, carte Progresso e plance ancora con i testi inglesi originali.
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
python3 tools/controlla_glifi.py
tools/costruisci_web.sh godot
python3 tests/web.py
```

## Pubblicazione

Il workflow `Pubblica` parte a mano (Actions → Pubblica → Run workflow) oppure con un commit che contiene `[pubblica]` nel messaggio.

Grafica del gioco originale (Kurt Miller, Shrox, Chad Jensen, Mark Simonitch), usata per uso personale.
