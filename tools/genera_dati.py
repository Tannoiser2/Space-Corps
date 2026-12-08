#!/usr/bin/env python3
"""Genera i file JSON dei dati di gioco di Space Corps (carte, tessere, tabelloni).
Trascrizione dal materiale originale: i valori sono quelli stampati sulle carte."""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dati_ventures
QUI = os.path.dirname(os.path.abspath(__file__))
DATI = os.path.join(QUI, "..", "dati")

# ---------------------------------------------------------------- carte azione
# Sintassi: "M3" movimento 3, "sM2" movimento schermato 2, "Mx3" moltiplicatore,
# E esplorazione, B costruzione, P produzione, R ricerca, G genetica, V rivelazione,
# "sp:chiave" azione speciale, "ed:chiave" vantaggio. "!" = puo' diventare Infra.
CARTE = """
M01-04|Chemical Drive|Motore chimico|M1|!|start
M05-08|Cargo Pod|Modulo cargo|M1 B1||start
M09-12|Science Module|Modulo scientifico|M1 E1||start
M13-15|Solid Nuclear Drive|Motore nucleare a nocciolo solido|M2 E1|!
M16-17|Reusable Solid Nuclear Drive|Motore nucleare solido riutilizzabile|M3|!
M18-22|Heavy Lifter|Vettore pesante|M2 B2
M23-25|Build Module|Modulo di costruzione|B1|!
M26-27|Survey Module|Modulo di rilevamento|E1 B1|!
M28-29|Survey Pod|Capsula di rilevamento|E1|!
M30-32|Processors|Impianti di lavorazione|P1 B2
M33|Excavators|Escavatori|E1 B2
M34-35|Core Driller|Trivella di carotaggio|P1 E2
M36|Construction Rover|Rover da costruzione|B2 E2
M37-38|Genome Accelerator|Acceleratore genomico|R2 G1
M39|Excavators|Escavatori|E1 B2
M40-41|Near Space Probe|Sonda per lo spazio vicino|M2 sp:sonda
M42|Intercept|Intercettazione|M3 ed:intercettazione
M43|Salvage|Recupero|P1 ed:recupero_nome
M44|Poach|Rubare|E2 ed:rubare
M45|Hack|Piratare|R2 ed:piratare
M46|Sabotage|Sabotaggio|B3 ed:sabotaggio
P01|Closed Gas Core Nuclear Drive|Motore nucleare a gas a ciclo chiuso|M3 sM2|!|start
P02-04|Closed Gas Core Nuclear Booster|Propulsore nucleare a gas a ciclo chiuso|M4|!|start
P05-06|Science Booster|Propulsore scientifico|M4 E1||start
P07-09|Grown Mesh|Rete coltivata|B2 sB1|!|start
P10-11|Engineers|Ingegneri|E2 B3||start
P12|Survey Drones|Droni da rilevamento|E2|!|start
P13-14|Closed Gas Core Nuclear Drive|Motore nucleare a gas a ciclo chiuso|M3 sM2|!
P15-17|Open Gas Core Nuclear Drive|Motore nucleare a gas a ciclo aperto|M6|!
P18-19|Open Gas Core Nuclear Booster|Propulsore nucleare a gas a ciclo aperto|sM4 sB2
P20|Extruders|Estrusori|B3 sB2|!
P21-23|Micro Mesh|Micro rete|E2 B3|!
P24|Extruders|Estrusori|B3 sB2|!
P25-27|Survey Drones|Droni da rilevamento|M4 E2|!
P28-30|Fusion Drive|Motore a fusione|M8 E3
P31-33|Nuclear Mass Driver|Catapulta nucleare|M5 B3
P34-36|Zero G Factory|Fabbrica a gravità zero|B4 P1
P37-38|Mobile Labs|Laboratori mobili|R2 E2
P39|Genome Accelerator|Acceleratore genomico|R2 G1
P40|Quantum Leap|Salto quantico|R2 V1
P41-42|Clone Forge|Forgia di cloni|P1 G1
P43-44|Analytic Excavators|Escavatori analitici|P2 V1
P45|Survey Cyborgs|Cyborg da rilevamento|E3 G1
P46|Micro Splicers|Micro ricombinatori|B4 G1
P47|Survey Miner|Minatore da rilevamento|E3 P1
P48|Antimatter Prototype|Prototipo ad antimateria|B5 sp:prototipo
P49|Antimatter Patent|Brevetto dell'antimateria|B5 sp:brevetto
P50-51|Deep Space Probe|Sonda per lo spazio profondo|E3 sp:sonda
P52|Hostile Microbes|Microbi ostili|G1 ed:microbi
P53|Sabotage|Sabotaggio|B4 ed:sabotaggio
P54|Poach|Rubare|E3 ed:rubare
P55|Hack|Piratare|R2 ed:piratare
P56|Intercept|Intercettazione|M6 ed:intercettazione
P57|Competitors|Competitori|B4 ed:competitori
P58|Market Influence|Influenza sul mercato|P1 ed:mercato21
P59|Salvage|Recupero|B4 ed:recupero_nome
S01-03|Fusion Booster|Propulsore a fusione|M5 sM3|!|start
S04-06|1st Gen Antimatter Drive|Motore ad antimateria di 1ª generazione|Mx3 E3||start
S07-09|Fusion Lifter|Vettore a fusione|M5 sB3||start
S10-12|Interstellar Engineers|Ingegneri interstellari|E3 B3||start
S13-15|Antimatter Booster|Propulsore ad antimateria|Mx3 sMx2|!
S16-17|Advanced Fusion Drive|Motore a fusione avanzato|M6 E2|!
S18-20|Advanced Antimatter Drive|Motore ad antimateria avanzato|Mx4 B5
S21-24|Antimatter Surveyor|Esploratore ad antimateria|Mx4 E4
S25-27|Antimatter Lifter|Vettore ad antimateria|Mx3 B4
S28-31|Extruders|Estrusori|B3 sB2|!
S32-33|Mega Structures|Megastrutture|B5|!
S34-36|Matter Manipulators|Manipolatori di materia|Mx2 B4|!
S37-39|Nano Miners|Nano minatori|B5 P2
S40-41|Stellar Foundry|Fonderia stellare|E3 B4|!
S42-43|Star Scanner|Scanner stellare|E4|!
S44-45|Exo Investigators|Eso investigatori|E3 V1
S46-47|Survey Cyborgs|Cyborg da rilevamento|E3 G1
S48-50|Survey Miner|Minatore da rilevamento|E3 P1
S51-52|R&D Network|Rete di ricerca e sviluppo|R2 E3
S53-54|Genome Accelerator|Acceleratore genomico|R2 G1
S55|Quantum Leap|Salto quantico|R2 V1
S56-57|Clone Forge|Forgia di cloni|P1 G1
S58-59|Analytic Excavators|Escavatori analitici|P2 V1
S60|DNA Synthesis|Sintesi del DNA|P2 G2
S61-62|Evo Accelerators|Acceleratori evolutivi|G2 V1
S63|Nano Miners|Nano minatori|B5 P2
S64|Nano Splicers|Nano ricombinatori|B5 G1
S65|Meta Investigators|Meta investigatori|Mx4 V1
S66-67|FTL Prototype|Prototipo superluminale|Mx5 E6
S68|Leak|Fuga di notizie|V1 ed:fuga
S69|Market Influence|Influenza sul mercato|P1 ed:mercato32
S70|Divert|Diversione|P1 ed:diversione
S71|Intercept|Intercettazione|Mx4 ed:intercettazione
S72|Sabotage|Sabotaggio|B5 ed:sabotaggio
S73|Poach|Rubare|E4 ed:rubare
S74|Hack|Piratare|R2 ed:piratare
S75|Competitors|Competitori|B5 ed:competitori
S76|Incompatible|Incompatibile|Mx4 ed:incompatibile
S77|Negotiations|Trattative|B5 ed:trattative
"""
TESTI = {
 "sp:sonda": "Poni una tessera Scoperta in un sito vuoto. Ottieni ogni premio immediato.",
 "sp:prototipo": "Sposta uno dei tuoi team che si trova nel Sistema Solare Interno in un sito qualsiasi.",
 "sp:brevetto": "Ottieni 2Ŧ.",
 "ed:intercettazione": "Giocala all'inizio del tuo turno. Fai due turni di fila.",
 "ed:recupero": "Giocala all'inizio del tuo turno. Ottieni 1Ŧ, poi prendi tutte le carte Iniziali dalle offerte.",
 "ed:recupero_nome": "All'inizio del tuo turno, nomina un'azione. Prendi dalle offerte tutte le carte con quell'azione.",
 "ed:rubare": "Alla fine del turno di un avversario, prendi in mano tutte le carte che ha scartato.",
 "ed:piratare": "All'inizio del turno di un avversario, prendi una carta dalle offerte.",
 "ed:sabotaggio": "All'inizio di un turno qualsiasi, nomina un'azione. Fino all'inizio del tuo prossimo turno quell'azione non può essere effettuata.",
 "ed:microbi": "Giocala alla fine di un turno qualsiasi. Per ogni base su una tessera Scoperta con vita, il proprietario perde 1Ŧ.",
 "ed:competitori": "Quando effettui un'azione in questo turno, puoi usare le Infra di due HQ e gli avversari non ricevono ricompense per le loro Infra.",
 "ed:mercato21": "Quando un contratto viene completato: se era tuo ottieni 2Ŧ; se era di un avversario ottieni 1Ŧ.",
 "ed:mercato32": "Quando un contratto viene completato: se era tuo ottieni 3Ŧ; se era di un avversario ottieni 2Ŧ.",
 "ed:fuga": "Quando un avversario sceglie una carta Avanzamento con premio 2Ŧ, ricevi tu la copia senza premio, se disponibile.",
 "ed:diversione": "Quando un avversario Produce, ottieni anche tu XŦ, dove X è la metà di quanto ha ottenuto (arrotonda per eccesso).",
 "ed:incompatibile": "Giocala all'inizio del tuo turno. Ogni giocatore deve scartare dal proprio HQ una carta Infra di un'era precedente.",
 "ed:trattative": "Giocala quando completi il Contratto 2, 4 o 7. Riduci di uno il requisito numerico del contratto.",
}
TIPI = {"M":"movimento","E":"esplorazione","B":"costruzione","P":"produzione","R":"ricerca","G":"genetica","V":"rivelazione"}
ERE = {"M":1,"P":2,"S":3}

def carte():
    out = []
    for riga in CARTE.strip().splitlines():
        p = riga.split("|") + ["", ""]
        ids, titolo, titolo_it, az = p[0], p[1], p[2], p[3]
        infra, start = p[4] == "!", p[5] == "start"
        m = re.match(r"([MPS])(\d+)(?:-(\d+))?", ids)
        a, b = int(m.group(2)), int(m.group(3) or m.group(2))
        opzioni, vantaggio, speciale = [], "", ""
        for tok in az.split():
            if tok.startswith("ed:"): vantaggio = tok[3:]
            elif tok.startswith("sp:"): speciale = tok[3:]
            else:
                mm = re.match(r"(s?)([MEBPRGV])(x?)(\d+)", tok)
                opzioni.append({"tipo": TIPI[mm.group(2)], "valore": int(mm.group(4)),
                                "schermato": mm.group(1) == "s", "moltiplica": mm.group(3) == "x"})
        for n in range(a, b + 1):
            cid = "%s%02d" % (m.group(1), n)
            out.append({"id": cid, "era": ERE[m.group(1)], "titolo": titolo_it, "titolo_orig": titolo,
                        "opzioni": opzioni, "infra": infra, "iniziale": start,
                        "vantaggio": vantaggio, "speciale": speciale,
                        "testo": TESTI.get(("ed:" + vantaggio) if vantaggio else ("sp:" + speciale), "")})
    for n in range(1, 9):
        out.append({"id": "T%d" % n, "era": 0, "titolo": "Tempo", "titolo_orig": "Time", "opzioni": [],
                    "infra": False, "iniziale": False, "vantaggio": "", "speciale": "", "tempo": True,
                    "testo": "Quando effettui un'azione di Movimento, Esplorazione o Costruzione, scegli: raddoppia il valore totale dell'azione, oppure usa il valore totale due volte, una per ciascuno di due team."})
    return out

# ---------------------------------------------------------------- tessere Scoperta
# foglio principale 10x7 (indice = riga*10+colonna); foglio "primarie" 10x2.
# campi: nome | icone (a acqua, v vita, m minerali, x elementi esotici, w meraviglia,
# r manufatto/avamposto/rovine, c cultura aliena, n anomalia, p polvere) | T | P | base | gen | riv | col | speciale
T = {}
def t(i, nome, icone="", T_=0, P=None, base=0, gen=0, riv=0, col=0, sp=""):
    T[i] = {"img": i, "nome": nome, "icone": icone, "premio": T_, "P": P, "base": base,
            "gen": gen, "riv": riv, "col": col, "speciale": sp}
t(0,"Minerali abbondanti","m",P=0,base=-2); t(1,"Minerali abbondanti","m",P=0,base=-2)
t(2,"Elementi esotici","x",1,1); t(3,"Meraviglia naturale","w",2)
t(4,"Acqua","a",1,base=-1); t(5,"Eso-microbi","v",2,1); t(6,"Elementi esotici","x",2,1,1)
t(7,"Acqua","a",1,base=-1)
t(8,"Scoperta speciale",sp="pesca:e2"); t(9,"Acqua","a",1,base=-1)
t(10,"Minerali abbondanti","m",P=1,base=-1); t(11,"Minerali abbondanti","m",P=2)
t(12,"Elementi esotici","x",1,1); t(13,"Meraviglia naturale","w",2)
t(14,"Scoperta speciale",sp="pesca:e3")
t(15,"Acqua e minerali abbondanti","am",1,2,-1)
t(16,"Acqua ed eso-microbi","av",2,1,2,gen=1)
t(17,"Acqua","a",1,base=-3); t(19,"Pirati!",base=2,sp="pirati")
t(21,"Acqua abbondante","a",2,base=-2); t(22,"Manufatto alieno","r",2,riv=1)
t(23,"Elementi esotici e meraviglia naturale","xw",3,0); t(24,"Elementi esotici","x",2,1)
t(26,"Minerali abbondanti","m",P=1,base=-3); t(27,"Eso-microbi","v",2,gen=1); t(28,"Eso-microbi","v",2,gen=1)
t(31,"Elementi esotici","x",2,2,2); t(32,"Scoperta speciale",sp="pesca:e3")
t(33,"Minerali abbondanti e meraviglia naturale","mw",2,base=-3)
t(34,"Minerali abbondanti e acqua","ma",1,2,-2)
t(35,"Acqua abbondante e vita acquatica","av",2,gen=1)
t(36,"Manufatto alieno","ra",riv=2)
t(37,"Ritardo critico della missione!",sp="ritardo")
t(38,"Eso-microbi","v",2,1,gen=1); t(39,"Eso-microbi ed elementi esotici","vx",2,2,2,gen=1)
t(40,"Oceani","a",2,1,-3)
t(41,"Econi","cv",3,2,6,riv=1); t(42,"Introversi","vca",2,2,0,gen=1,riv=1,col=1,sp="introversi")
t(43,"Menti","cav",2,gen=1,riv=2); t(44,"Fili","cav",2,gen=1,riv=1,col=2)
t(45,"Fobi","cv",3,base=10,gen=1,riv=1,col=1,sp="fobi")
t(52,"Avamposto alieno","r",1,base=4,gen=1,riv=1); t(53,"Rovine aliene","r",2,base=4,riv=1)
t(54,"Campo di asteroidi ghiacciati","a",P=1,col=1); t(55,"Campo di asteroidi",P=2)
t(56,"Ritardo critico della missione!",sp="ritardo"); t(57,"Vita esotica","v",2,gen=1)
t(58,"Abitabile","a",2,base=4,col=1); t(59,"Oceani","a",base=4,gen=1,col=1)
t(60,"Planetesimi",P=2); t(61,"Anelli",P=2); t(62,"Scoperta speciale",sp="pesca:primaria"); t(63,"Planetesimi",P=2)
PRI = {}
def pr(i, nome, icone="", T_=0, P=None, base=0, gen=0, riv=0, col=0, sp=""):
    PRI[i] = {"img": 100 + i, "nome": nome, "icone": icone, "premio": T_, "P": P, "base": base,
              "gen": gen, "riv": riv, "col": col, "speciale": sp}
pr(0,"Fascia di asteroidi ricca","",1,3); pr(1,"Polvere preziosa","p",P=2,base=4)
pr(2,"Abitabile","a",2,gen=1,col=1); pr(3,"Abitabile e ricco","am",2,1,8,col=2)
pr(4,"Sistema planetario e vita esotica","v",1,1,4,gen=1,col=1)
pr(5,"Sistema planetario","",P=2,riv=1); pr(6,"Sistema planetario","",P=2,col=1)
pr(7,"Cultura primitiva","va",2,base=4,gen=1,col=1); pr(8,"Vita abbondante","va",1,gen=1,col=1)
pr(9,"Contatto con cultura aliena",sp="pesca:aliena"); pr(10,"Anomalia","n",2,base=4,riv=1)
pr(11,"Fascia di asteroidi esotica","x",2,2,4,riv=1)
PILE = {
 "1:e1": [0,1,2,3,4,4], "1:e2": [5,6,7],
 "2:e1": [8,9,10,11,12,13], "2:e2": [14,15,16,17,19,21,22,23,24,26,27,28,31,32], "2:e3": [33,34,35,36,37,38,39,40],
 "3:aliena": [41,42,43,44,45], "3:secondaria": [52,53,54,55,56,57,58,59,60,61,62,63],
 "3:primaria": [100+i for i in [2,8,9,4,9,7,0,2,1,3,10,11,8,6,10,5]],
}
def tessere():
    tipi = {}
    for k, v in T.items(): tipi[str(k)] = v
    for k, v in PRI.items(): tipi[str(100 + k)] = v
    return {"tipi": tipi, "pile": PILE}

# ---------------------------------------------------------------- carte Progresso
def progresso():
    A = [("massa","Bassa massa corporea","Le tue azioni di Movimento ottengono Movimento 5.",2,""),
         ("efficienza","Efficienza energetica","Le tue azioni di Costruzione ottengono Costruzione 3.",2,""),
         ("radiazioni","Resistenza alle radiazioni","Le tue azioni di Movimento e Costruzione sono schermate dalle radiazioni.",2,"adattamento"),
         ("empatia","Empatia cooperativa","Quando usi un'Infra o una base di un avversario, quel giocatore non riceve la ricompensa.",2,""),
         ("focus","Focus sensoriale","Quando devi pescare una tessera Scoperta e3 o Primaria, pescane due: scegline una e rimetti l'altra in cima alla sua pila.",2,""),
         ("tolleranza","Tolleranza ambientale","Vale 1 Punto Colonia.",3,""),
         ("ibridi","Ibridi","Quando Costruisci una base su una tessera Primaria, puoi porvi una seconda base diversa. Gli effetti delle due basi si sommano.",3,""),
         ("socio","Socio occulto","Quando effettui un'azione di Produzione, l'avversario con più profitto perde 1Ŧ (a tua scelta in caso di parità).",3,""),
         ("figli","Figli delle stelle","Ottieni subito un nuovo team. Ponilo sulla stella di una regione senza team.",3,"due_avanzamenti")]
    B = [("quantistica","Meccanica quantistica","Le tue azioni di Ricerca ottengono Ricerca 1.",2,""),
         ("campi","Campi di energia","Tutte le tue basi sono considerate anche basi Sicurezza. Protegge dai Fobi.",2,""),
         ("rete","Rete di sonde","Le tue azioni di Esplorazione ottengono Esplorazione x2.",2,""),
         ("trasmettitore","Trasmettitore entangled","Trasferisci subito uno dei tuoi team da Sol o da un sistema stellare a un sistema stellare vuoto, direttamente sulla stella.",3,""),
         ("salto","Motore a salto","Le tue azioni di Movimento ottengono Movimento x4.",3,"trasmettitore"),
         ("materia","Trasmutazione della materia","Avanza subito di 2 spazi ciascuno i tuoi segnalini Genetica e Rivelazione.",3,""),
         ("trasferimento","Trasferimento di Infra","Alla fine delle tue azioni puoi fare automaticamente Progresso con una carta idonea che hai giocato dalla mano.",3,"")]
    out = []
    for i, (k, nome, testo, era, pre) in enumerate(A):
        for j in (0, 1):
            out.append({"id": "A%02d" % (2*i + j + 1), "tipo": "adattamento", "chiave": k, "nome": nome,
                        "testo": testo, "era": era, "premio": 1 if j == 0 else 0, "prerequisito": pre, "img": 2*i + j})
    for i, (k, nome, testo, era, pre) in enumerate(B):
        for j in (0, 1):
            out.append({"id": "B%02d" % (2*i + j + 1), "tipo": "avanzamento", "chiave": k, "nome": nome,
                        "testo": testo, "era": era, "premio": 2 if j == 0 else 0, "prerequisito": pre, "img": 18 + 2*i + j})
    return out

# ---------------------------------------------------------------- colonie
# nome | valore | effetto | giocatori ammessi | file immagine (coda)
COLONIE = """
Anderson|4|avv_colonizza_1|2|6097F03330E7
Butterfield|3|nessuno|234|10A32FA268BA
Cohen|4|sicurezza|2|DDC0C1C0B910
Fernandez|5|avv_produce_1|2|6C228982432D
Fulsang|3|nessuno|34|060EDE2CD20C
Garcia|4|avv_contratto_1|34|DA71F7C30791
Gonzalez|4|sicurezza|34|4FF011D84C80
Hernandez|4|avanzamenti_in_gioco|4|EA715E172B66
Ivanov|6|avv_colonizza_2|2|58D1A3203EF5
Jensen|3|nessuno|234|F588CE932213
Kumar|4|adattamenti_in_gioco|3|1EBB529992EC
Lee|6|contratto_fine_era|2|36DE89509322
Li|6|tu_colonizzi_n|234|32FBAEB39439
Lopez|6|tu_colonizzi_n|34|4ADE74C797CD
Martin|4|avanzamenti_in_gioco|4|D2F055B7872A
Muller|4|avv_contratto_1|34|73E1147A43DD
Nguyen|6|tuoi_progressi|234|C44E9A73A135
Novak|4|adattamenti_in_gioco|3|B5DB1C6011B9
Rodriguez|5|avv_colonizza_1|34|BBA32F1AF122
Rossi|5|adattamenti_in_gioco|4|D98EF74DE986
Silva|5|adattamenti_in_gioco|4|88818EB96303
Smirnov|6|premio_contratto|34|C425248B0ADB
Smith|4|tu_colonizzi_1|234|7A4AE1D17BA3
Toppen|3|nessuno|4|8C35C34E5156
Traore|5|avv_colonizza_1|34|7D9A954A755F
Wang|4|tu_colonizzi_1|234|DE309B294F8A
Zhang|6|tuoi_progressi|234|B24C39E9B6CA
"""
EFFETTI_COLONIE = {
 "nessuno": "Nessun beneficio speciale.",
 "avv_colonizza_1": "Ogni volta che un avversario Colonizza, ottieni 1Ŧ.",
 "avv_colonizza_2": "Ogni volta che il tuo avversario Colonizza, ottieni 2Ŧ.",
 "tu_colonizzi_1": "Ogni volta che Colonizzi, questa compresa, ottieni 1Ŧ.",
 "tu_colonizzi_n": "Ogni volta che Colonizzi, questa compresa, ottieni Ŧ pari al numero di colonie che controlli.",
 "avv_contratto_1": "Ogni volta che un avversario completa un contratto, ottieni 1Ŧ.",
 "premio_contratto": "Ottieni Ŧ pari al premio stampato di un contratto Viaggiatori delle Stelle non completato.",
 "contratto_fine_era": "Alla fine dell'era reclama un contratto non completato.",
 "avanzamenti_in_gioco": "Ottieni 1Ŧ per ogni Avanzamento in gioco.",
 "adattamenti_in_gioco": "Ottieni 1Ŧ ogni due Adattamenti in gioco.",
 "tuoi_progressi": "Ottieni 1Ŧ per ogni Adattamento e Avanzamento che possiedi.",
 "avv_produce_1": "Ogni volta che il tuo avversario Produce, ottieni 1Ŧ.",
 "sicurezza": "Ottieni 1Ŧ per ogni sito in cui hai una base Sicurezza.",
}
# colonie del solitario: cifra 1 a sinistra e numero di scelta cerchiato (dalle tessere)
SOLO_COLONIE = {"Butterfield": 0, "Jensen": 0, "Smith": 2, "Cohen": 3, "Zhang": 6, "Li": 8}
def colonie():
    out = []
    for r in COLONIE.strip().splitlines():
        n, v, e, g, img = r.split("|")
        gioc = [int(c) for c in g]
        if n in SOLO_COLONIE: gioc = [1] + gioc
        out.append({"nome": n, "valore": int(v), "effetto": e, "giocatori": gioc, "img": img,
                    "testo": EFFETTI_COLONIE[e], "solo": SOLO_COLONIE.get(n, -1)})
    return out

# ---------------------------------------------------------------- tabelloni
def sito(i, nome, x, y, e=0, b=0, g=0, box=None, tipo="", solo=0):
    return {"id": i, "nome": nome, "x": x, "y": y, "e": e, "b": b, "gravita": g,
            "caselle": box or [], "tipo": tipo, "solo": solo}
def tabelloni():
    mar = {"immagine": "marinai", "lato": 1869, "regioni": {
        "terra": {"nome": "Terra", "siti": ["terra", "luna", "llp4", "llp5"]},
        "nw": {"nome": "Punto di Lagrange solare 4", "siti": ["slp4"]},
        "ne": {"nome": "Punto di Lagrange solare 2", "siti": ["slp2"]},
        "se": {"nome": "Punto di Lagrange solare 5", "siti": ["slp5"]},
        "sw": {"nome": "Punto di Lagrange solare 1", "siti": ["slp1"]},
        "halley": {"nome": "Cometa di Halley", "siti": ["halley"]},
        "marte": {"nome": "Marte", "siti": ["phobos", "marte_s", "marte_n", "deimos"]},
        "sisifo": {"nome": "Sisyphus", "siti": ["sisifo"]},
        "fascia": {"nome": "Fascia degli asteroidi", "siti": ["oltre"]}},
      "confini": [["terra","nw",1],["terra","ne",1],["terra","se",1],["terra","sw",1],
                  ["nw","ne",1],["ne","se",1],["se","sw",1],["sw","nw",1],
                  ["nw","halley",1],["ne","marte",3],["se","sisifo",1],["halley","marte",3],["marte","sisifo",3],["marte","fascia",2]],
      "siti": [
        sito("terra","Terra",765,1130,g=2,tipo="casa"),
        sito("luna","Luna",980,935,1,2,box=[[902,968]],solo=11),
        sito("llp4","Punto di Lagrange lunare 4",755,893,0,1,tipo="lagrange",solo=3),
        sito("llp5","Punto di Lagrange lunare 5",1000,1127,0,1,tipo="lagrange",solo=2),
        sito("slp4","Punto di Lagrange solare 4",547,685,0,2,tipo="lagrange",solo=4),
        sito("slp2","Punto di Lagrange solare 2",1195,685,0,2,tipo="lagrange",solo=6),
        sito("slp5","Punto di Lagrange solare 5",1180,1320,0,2,tipo="lagrange",solo=5),
        sito("slp1","Punto di Lagrange solare 1",537,1352,0,2,tipo="lagrange",solo=1),
        sito("halley","Cometa di Halley",565,205,1,4,box=[[571,290]],solo=9),
        sito("phobos","Phobos",1287,277,1,5,box=[[1212,290]],solo=7),
        sito("marte_s","Marte Sud",1430,440,2,6,1,box=[[1428,560]],tipo="marte",solo=12),
        sito("marte_n","Marte Nord",1482,428,2,6,1,box=[[1470,343]],tipo="marte",solo=13),
        sito("deimos","Deimos",1578,612,1,5,box=[[1660,600]],solo=8),
        sito("sisifo","Sisyphus",1625,1270,1,4,box=[[1710,1270]],solo=10),
        sito("oltre","Fascia degli asteroidi",1700,170,tipo="oltre")],
      "speciali": {"marte_marte": 3}, "offerte": [[160,225],[160,632],[160,1045],[160,1457]]}
    pla = {"immagine": "cercatori", "lato": 1867, "regioni": {
        "interno": {"nome": "Sistema Solare Interno", "siti": ["interno"]},
        "vicini": {"nome": "Asteroidi vicini", "siti": ["hygiea","vesta"]},
        "interamnia": {"nome": "Interamnia", "siti": ["interamnia"]},
        "ceres": {"nome": "Ceres", "siti": ["ceres"]},
        "pallas": {"nome": "Pallas", "siti": ["pallas"]},
        "giove": {"nome": "Giove", "siti": ["europa","callisto","io","ganimede"], "radiazioni": True},
        "saturno": {"nome": "Saturno", "siti": ["giapeto","dione","rhea","encelado","titano"], "radiazioni": True, "transito": {"urano":6,"nettuno":6,"plutone":6}},
        "urano": {"nome": "Urano", "siti": ["oberon","titania","ariel","umbriel"], "radiazioni": True, "transito": {"saturno":6,"nettuno":12,"plutone":12}},
        "nettuno": {"nome": "Nettuno", "siti": ["tritone"], "radiazioni": True, "transito": {"saturno":6,"urano":12,"plutone":18}},
        "plutone": {"nome": "Plutone", "siti": ["caronte","plutone"], "radiazioni": True, "transito": {"saturno":6,"urano":12,"nettuno":18}},
        "oort": {"nome": "Nube di Oort", "siti": ["oltre"], "radiazioni": True}},
      "confini": [["interno","vicini",1],["vicini","interamnia",1],["vicini","ceres",1],["vicini","pallas",1],
                  ["interamnia","ceres",1],["ceres","pallas",1],["interamnia","giove",1],["ceres","giove",1],["pallas","giove",1],
                  ["giove","saturno",2],["saturno","urano",4],["urano","nettuno",6],["nettuno","plutone",6],["plutone","oort",6]],
      "siti": [
        sito("interno","Sistema Solare Interno",385,1480,tipo="casa"),
        sito("hygiea","Hygiea",590,1418,1,3,box=[[585,1500]],tipo="asteroide",solo=1),
        sito("vesta","Vesta",462,1283,1,3,box=[[392,1270]],tipo="asteroide",solo=2),
        sito("pallas","Pallas",780,1408,1,3,box=[[785,1490]],tipo="asteroide",solo=3),
        sito("ceres","Ceres",695,1240,1,3,box=[[660,1190]],tipo="asteroide",solo=4),
        sito("interamnia","Interamnia",395,1050,1,3,box=[[475,1075]],tipo="asteroide",solo=5),
        sito("europa","Europa",455,850,3,4,box=[[415,790]],solo=6),
        sito("callisto","Callisto",580,685,3,5,1,box=[[543,735]],solo=20),
        sito("io","Io",835,845,2,6,1,box=[[782,790]],solo=15),
        sito("ganimede","Ganimede",793,1018,3,5,1,box=[[857,1078]],solo=19),
        sito("giapeto","Giapeto",1195,925,2,5,box=[[1135,955]],solo=8),
        sito("dione","Dione",1323,935,2,5,box=[[1352,1003]],solo=11),
        sito("rhea","Rhea",1060,1027,2,5,box=[[1095,1093]],solo=7),
        sito("encelado","Encelado",1415,1187,2,5,box=[[1387,1245]],solo=12),
        sito("titano","Titano",1290,1345,3,6,1,box=[[1252,1400]],solo=21),
        sito("oberon","Oberon",878,238,2,7,box=[[800,225]],solo=10),
        sito("titania","Titania",1015,340,2,7,box=[[1077,378]],solo=14),
        sito("ariel","Ariel",748,395,2,7,box=[[672,377]],solo=9),
        sito("umbriel","Umbriel",943,472,2,7,box=[[985,532]],solo=13),
        sito("tritone","Tritone",1640,820,2,10,box=[[1627,735]],solo=18),
        sito("caronte","Caronte",1405,145,2,12,box=[[1345,98]],solo=16),
        sito("plutone","Plutone",1520,262,2,12,box=[[1580,310]],solo=17),
        sito("oltre","Nube di Oort",1750,120,tipo="oltre")],
      "speciali": {}, "offerte": [[152,225],[152,632],[152,1045],[152,1457]]}
    def stella(i, nome, x, y, e, b, pri, sec, multi, solo, pista):
        s = sito(i, nome, x, y, e, b, box=[p for p in pri] + [p for p in sec], tipo="stella", solo=solo)
        s["primarie"] = len(pri); s["multi"] = multi; s["pista"] = pista
        return s
    stelle = [
        stella("luhman","Luhman 16",540,705,4,8,[[517,800]],[],True,1,[[398,705],[442,705],[486,705]]),
        stella("centauri","Alpha Centauri",865,1125,4,8,[[873,1215]],[],True,2,[[722,1130],[767,1130],[812,1130]]),
        stella("groom34","Groombridge 34",1492,1210,4,4,[[1430,1300]],[],False,3,[[1347,1210],[1392,1210],[1437,1210]]),
        stella("lac9352","Lacaille 9352",1730,714,4,4,[[1608,622]],[],False,4,[[1587,714],[1631,714],[1675,714]]),
        stella("ross","Ross 780",1787,410,4,6,[[1733,315]],[],False,5,[[1647,410],[1692,410],[1736,410]]),
        stella("gliese","Gliese 1",1553,172,4,6,[[1492,264]],[],False,6,[[1412,172],[1456,172],[1500,172]]),
        stella("cygni","61 Cygni",1175,1385,7,14,[[1133,1288]],[[1163,1485]],True,7,[[1035,1395],[1079,1395],[1123,1395]]),
        stella("indi","Epsilon Indi",1380,493,10,20,[[1348,405]],[[1293,583],[1408,583]],True,8,[[1225,493],[1269,493],[1313,493]]),
        stella("ceti","Tau Ceti",1235,158,7,6,[[1107,256]],[[1220,256]],False,9,[[1087,158],[1132,158],[1177,158]]),
        stella("lac8760","Lacaille 8760",1705,935,7,6,[[1614,1028]],[[1738,1028]],False,10,[[1562,935],[1607,935],[1652,935]]),
        stella("groom1618","Groombridge 1618",528,1055,7,8,[[419,1147]],[[533,1147]],False,11,[[378,1055],[423,1055],[468,1055]]),
        stella("wolf","Wolf 1061",713,1418,7,8,[[693,1328]],[[703,1500]],False,12,[[573,1418],[618,1418],[662,1418]]),
        stella("kapteyn","Stella di Kapteyn",518,433,7,8,[[440,340]],[[553,340]],False,13,[[372,433],[416,433],[460,433]]),
        stella("eridani","Epsilon Eridani",862,205,10,8,[[773,287]],[[776,113],[885,113]],False,14,[[713,205],[757,205],[800,205]]),
    ]
    reg = {"sol": {"nome": "Sol", "siti": ["sol"]}}
    for s in stelle: reg[s["id"]] = {"nome": s["nome"], "siti": [s["id"]], "multi": s["multi"]}
    for k in ("vuota_o","vuota_n","vuota_e","vuota_se"): reg[k] = {"nome": "Spazio vuoto", "siti": [], "vuota": True}
    for k, (x, y) in {"orione_no": (455,165), "orione_ne": (1735,115), "orione_so": (410,1330)}.items():
        reg[k] = {"nome": "Verso il Braccio di Orione", "siti": [k], "orione": True}
    siti = [sito("sol","Sol",905,797,tipo="casa")] + stelle + [
        sito("orione_no","Braccio di Orione",455,165,tipo="orione"),
        sito("orione_ne","Braccio di Orione",1735,115,tipo="orione"),
        sito("orione_so","Braccio di Orione",410,1330,tipo="orione")]
    sta = {"immagine": "viaggiatori", "lato": 1866, "regioni": reg,
      "confini": [["sol","luhman",30],["sol","vuota_o",30],["luhman","vuota_o",20],["vuota_o","groom1618",50],
                  ["sol","centauri",20],["sol","vuota_n",30],["luhman","kapteyn",50],["kapteyn","vuota_n",40],
                  ["eridani","vuota_n",20],["ceti","vuota_n",30],["eridani","ceti",20],["kapteyn","orione_no",120],
                  ["sol","vuota_e",30],["vuota_e","indi",30],["vuota_e","lac9352",20],["lac9352","lac8760",10],
                  ["indi","lac9352",20],["lac9352","ross",30],["indi","gliese",20],["gliese","ross",20],
                  ["gliese","orione_ne",100],["ross","orione_ne",100],["sol","vuota_se",30],["vuota_se","cygni",30],
                  ["vuota_se","groom34",30],["cygni","groom34",20],["centauri","wolf",50],
                  ["groom1618","orione_so",100],["wolf","orione_so",120]],
      "siti": siti, "speciali": {}, "offerte": [[145,225],[145,632],[145,1045],[145,1457]]}
    return {"1": mar, "2": pla, "3": sta}

# ---------------------------------------------------------------- contratti
def contratti():
    def riga(n, m, p, s): return {"n": n, "marinai": m, "cercatori": p, "viaggiatori": s}
    c34 = [
      riga(1, ["prima_produzione",0,2], ["progressi",2,3], ["prima_colonia",0,3]),
      riga(2, ["basi_lagrange",3,3], ["basi_asteroide",3,2], ["valore_colonie",15,4]),
      riga(3, ["basi_non_lagrange",3,2], ["regioni_oltre_giove",3,3], ["regioni_non_adiacenti",3,3]),
      riga(4, ["prima_base_marte",0,3], ["basi_oltre_urano",2,3], ["regioni_multistella",3,4]),
      riga(5, ["genetica",2,2], ["basi_in_regione",3,3], ["progressi",6,4]),
      riga(6, ["infra",3,2], ["infra_era",3,2], ["infra_era",3,2]),
      riga(7, ["regioni",4,2], ["siti_acqua_vita",4,3], ["regioni",5,4])]
    c12 = json.loads(json.dumps(c34))
    c12[1]["marinai"][1] = 4; c12[1]["cercatori"][1] = 4; c12[1]["viaggiatori"][1] = 16
    c12[2]["marinai"][1] = 4; c12[2]["viaggiatori"][1] = 4
    c12[4]["viaggiatori"][1] = 7; c12[6]["marinai"][1] = 5; c12[6]["viaggiatori"][1] = 6
    testi = {
      "prima_produzione": "Prima azione di Produzione", "basi_lagrange": "{n} basi Lagrange",
      "basi_non_lagrange": "{n} basi non Lagrange", "prima_base_marte": "Prima base su Marte",
      "genetica": "Il tuo cubo Genetica è avanzato di {n} spazi", "infra": "Carte in {n} caselle Infra",
      "regioni": "Basi in {n} regioni", "progressi": "{n} carte Progresso", "basi_asteroide": "{n} basi su asteroidi",
      "regioni_oltre_giove": "Basi in {n} regioni oltre Giove", "basi_oltre_urano": "{n} basi oltre Urano",
      "basi_in_regione": "{n} basi in una regione", "infra_era": "Carte non Iniziali dell'era in {n} caselle Infra",
      "siti_acqua_vita": "Basi su {n} siti con acqua o vita", "prima_colonia": "Prima colonia",
      "valore_colonie": "Colonie con valore totale di almeno {n}", "regioni_non_adiacenti": "Basi in {n} regioni non adiacenti",
      "regioni_multistella": "Basi in {n} regioni multi-stella"}
    return {"34": c34, "12": c12, "testi": testi}

if __name__ == "__main__":
    os.makedirs(DATI, exist_ok=True)
    for nome, dati in [("carte", carte()), ("tessere", tessere()), ("progresso", progresso()),
                       ("colonie", colonie()), ("tabelloni", tabelloni()), ("contratti", contratti()),
                       ("ventures", {"hq": dati_ventures.HQ, "contratti8": dati_ventures.CONTRATTI8})]:
        with open(os.path.join(DATI, nome + ".json"), "w", encoding="utf-8") as f:
            json.dump(dati, f, ensure_ascii=False, indent=1)
        print(nome, len(dati))
