# Advanced Civilization

Versione digitale in italiano del gioco di Francis Tresham (Avalon Hill, 1991), fatta in Godot 4.7.

**Si gioca qui:** https://tannoiser2.github.io/Advanced-Civilization/

## Cosa c'è

- Il gioco completo da 2 a 8 giocatori, con la mappa dell'Ovest (Italia e Africa) e tutte le configurazioni ufficiali: 2, 3, 4, 5, 6 giocatori a Est, a Ovest o al centro, 7 e 8.
- Tutte le 24 carte Civiltà, le 18 merci, le 12 calamità, le plance e la tabella AST tradotte in italiano sulla grafica originale.
- Contro la IA (tre livelli), anche partite di sole IA da guardare; online con un codice di 4 lettere; oppure sulla TV: lo schermo fa da tavolo e ognuno gioca dal telefono con il QR code.
- Tutorial con turni guidati, regolamento completo illustrato (22 capitoli), consigli durante il gioco.
- Commercio con proposte guidate: scegli le carte, dichiari le due vere, l'altro accetta o rifiuta.
- Replay continuo della partita e LOG scaricabile a fine partita, per allenare la IA.
- La partita si salva da sola nel browser e su Firebase: con il codice di 6 lettere (nel Menu) si riprende da un altro dispositivo.

## Scelte di questa versione

- La mappa è stata digitalizzata dal modulo di Tabletop Simulator: 160 aree. L'area 64 (Catalogna) sulla mappa non ha il numero: vale 2.
- Il commercio è a proposte: ogni scambio è di almeno 3 carte per parte, due delle quali dichiarate (e vere). La terza carta può essere qualsiasi cosa, anche una calamità scambiabile.
- Il trasporto via mare sceglie da solo la nave e il percorso più breve.
- Le perdite delle calamità si tolgono da sole partendo dalle unità meno preziose; dove le regole fanno scegliere a chi subisce la calamità come colpire gli altri, il gioco lo chiede.

## Com'è fatto

| Cartella | Contenuto |
| --- | --- |
| `scripts/motore.gd`, `calamita.gd` | tutte le regole: fasi, battaglie, città, commercio, calamità, carte Civiltà, AST |
| `scripts/ia.gd` | giocatori artificiali (priorità dal Gamer's Guide ufficiale) |
| `scripts/tavolo.gd`, `mappa_vista.gd`, `main.gd`, `stile.gd` | interfaccia |
| `scripts/guida.gd`, `regole.gd` | tutorial e regolamento |
| `web/` | pagina del gioco, pagina del telefono, collegamento a Firebase (radice `advciv/`) |
| `assets/dati/mappa.json` | aree, adiacenze, acque, vulcani, partenze e configurazioni |
| `assets/dati/carte.json` | carte Civiltà con crediti, merci, calamità, nazioni con le caselle AST |
| `tools/` | script Python che hanno digitalizzato mappa e carte; costruzione della versione web |
| `tests/` | partite di sole IA (`partita_ia.gd`), fotografie dell'interfaccia (`foto.gd`) |

Costruire: `tools/costruisci_web.sh godot` (risultato in `build/web`). Con `?rete=locale` nell'indirizzo la stanza vive fra le schede dello stesso browser, senza Firebase: serve per le prove.
Partita di sole IA: `godot --headless --path . -s tests/partita_ia.gd -- 4e 30 7` (configurazione, turni, seme).

La pubblicazione parte da Actions, "Pubblica", oppure con un commit che contiene `[pubblica]`.
