class_name Regole
extends RefCounted
## Il regolamento illustrato, tradotto e riordinato dal «Rules of Play and Gamer's Guide» (Avalon Hill, 1991).

const C := "res://assets/img/carte/"

static func pagine() -> Array:
	var p: Array = []
	p.append({"t": "Lo scopo del gioco", "img": ["res://assets/img/avvio.webp"], "b": """[b]Advanced Civilization[/b] racconta otto millenni di storia del Mediterraneo e del Vicino Oriente, dall'invenzione dell'agricoltura all'ascesa di Roma. Ogni giocatore guida una nazione: la fa crescere, costruisce città, commercia e acquista le carte Civiltà, che rappresentano i progressi culturali, economici, politici e religiosi.

Non è un gioco di guerra: i conflitti nascono dalla mancanza di terra, non dalla voglia di eliminare gli altri. Vince chi alla fine ha più [b]punti[/b]:
• il valore delle [b]carte Civiltà[/b] acquistate (il numero grande sulla carta);
• il valore delle [b]carte merce[/b] in mano (in serie);
• le pedine nel [b]Tesoro[/b] (1 punto l'una);
• la posizione sulla [b]tabella AST[/b] (100 punti per casella);
• le [b]città[/b] sulla mappa (50 punti l'una).

La partita finisce quando un giocatore arriva in fondo alla tabella AST (si completa il turno), oppure dopo il numero di turni scelto all'inizio."""})
	p.append({"t": "I materiali", "img": ["res://assets/img/pedine/egitto_pedina.webp", "res://assets/img/pedine/egitto_citta.webp", "res://assets/img/pedine/egitto_nave.webp", "res://assets/img/pedine/egitto_moneta.webp"], "b": """[b]Nove nazioni[/b]: Africa, Italia, Illiria, Tracia, Creta, Asia, Assiria, Babilonia ed Egitto. Ognuna ha 55 [b]pedine[/b] (la popolazione rurale), 9 [b]città[/b] e 4 [b]navi[/b], più un segnalino per la tabella AST.

Le pedine che non sono sulla mappa stanno nella [b]riserva[/b]; quelle pagate come tasse vanno nel [b]Tesoro[/b] (si girano sul lato della moneta) e servono come denaro. Nessun pezzo esce mai dal gioco: ciò che si toglie dalla mappa torna in riserva.

Il termine [b]unità[/b] indica pedine e città (non le navi). I [b]punti unità[/b] servono per le calamità: una città vale 5, una pedina 1.

Le [b]carte commercio[/b] sono 114 merci divise in 9 mazzi, più 12 calamità. Le [b]carte Civiltà[/b] sono 24, in cinque gruppi. Ogni giocatore ha la sua [b]plancia[/b] con Tesoro, Riserva e la sequenza del turno."""})
	p.append({"t": "La mappa", "img": ["res://assets/img/mappa.webp"], "b": """La mappa è divisa in [b]aree[/b] dai confini bianchi.
• Le [b]aree di terra[/b] contengono territorio verde o giallo; più isole nella stessa area contano come un'isola sola.
• Le [b]aree d'acqua[/b] contengono mare o laghi. Un'area con terra e acqua è sia di terra sia d'acqua: è [b]costiera[/b] se l'acqua è di mare.
• Il [b]mare aperto[/b] è un'area tutta azzurra: le navi possono attraversarlo solo con l'Astronomia e non possono mai fermarcisi.

Il numero nel cerchio è il [b]limite di popolazione[/b]: quante pedine l'area può mantenere (ogni valore ha il suo colore). I [b]quadratini[/b] sono i siti città: neri, oppure bianchi sulle [b]pianure alluvionali[/b] (il verde più scuro), dove le alluvioni li possono colpire. I [b]triangoli bianchi[/b] sono i vulcani: quello dell'Egeo occupa un'area, quelli di Sicilia e Italia stanno a cavallo di due.

Le [b]aree di partenza[/b] sono segnate dalle barre colorate sul bordo della mappa (Creta ha il contorno verde intorno all'isola). In alcune zone della Grecia un'area ha due coste: una nave entra da un lato e deve uscire dallo stesso."""})
	p.append({"t": "Quanti giocatori", "b": """La mappa usata e le pedine di ciascuno dipendono dal numero di giocatori, come nel foglio delle configurazioni:
• [b]2 giocatori[/b] (Africa, Italia, Illiria, Tracia): parte centrale della mappa, 55 pedine. I siti città sulle isole non contano: servono 12 pedine per costruire una città su un'isola.
• [b]3 giocatori[/b] (fra Africa, Italia, Illiria, Tracia, Creta): parte centrale, 47 pedine.
• [b]4 giocatori[/b]: l'Occidente (Africa, Italia, Illiria, Tracia, Creta; l'Italia parte dal lato occidentale dell'estensione) oppure l'Oriente (Asia, Assiria, Babilonia, Egitto); 55 pedine.
• [b]5 giocatori[/b]: Occidente, Centro o Oriente; 47 pedine.
• [b]6 giocatori[/b]: tutta la mappa tranne l'estremo Oriente, oppure tutta la mappa senza l'estensione ovest; 55 pedine.
• [b]7 giocatori[/b]: tutta la mappa, 55 pedine. [b]8 giocatori[/b]: tutta la mappa, 47 pedine.

Le aree fuori gioco sono scurite. Le pedine delle nazioni che non giocano servono per i barbari e i pirati."""})
	p.append({"t": "La sequenza del turno", "img": ["res://assets/img/plance/egitto.webp"], "b": """Ogni turno ha 13 fasi (quelle senza niente da fare si saltano):
[b]1. Tasse[/b] — se hai città (ordine AST).
[b]2. Espansione della popolazione[/b] — sempre.
[b]3. Censimento[/b] — sempre.
[b]4. Navi[/b] — costruzione e mantenimento (ordine del censimento).
[b]5. Movimento[/b] — ordine del censimento, chi ha più pedine muove per primo.
[b]6. Conflitti[/b] — dove serve.
[b]7. Costruzione delle città[/b] — ordine AST.
[b]8. Eccedenze[/b] — si toglie la popolazione in più e si controlla il sostegno delle città.
[b]9. Carte commercio[/b] — chi ha meno città pesca per primo; si possono comprare carte d'Oro e Avorio.
[b]10. Commercio[/b] — fra chi ha almeno 3 carte.
[b]11. Calamità[/b] — in ordine di livello; poi il Monoteismo e un nuovo controllo del sostegno.
[b]12. Carte Civiltà[/b] — acquisti in ordine AST; si rendono le carte oltre le otto.
[b]13. Tabella AST[/b] — i marcatori avanzano.

L'[b]ordine AST[/b] è quello delle nazioni sulla tabella: Africa, Italia, Illiria, Tracia, Creta, Asia, Assiria, Babilonia, Egitto. Serve anche a risolvere i pareggi (tranne nei conflitti)."""})
	p.append({"t": "1. Tasse e rivolte", "b": """Ogni giocatore sposta [b]2 pedine dalla riserva al Tesoro per ogni sua città[/b]. È l'unico modo per riempire il Tesoro, oltre al saccheggio.

Con la [b]Monetazione[/b] si può fissare la tassa a 1 o 3 pedine per città (la stessa per tutte).

[b]Rivolte[/b]: se nella riserva non ci sono abbastanza pedine per pagare, le città che non si possono pagare si ribellano. Il giocatore con più unità in riserva (le pedine contano 1, le città 5) ne diventa padrone: sceglie quali città prendere e le sostituisce con le sue. Se non ha città libere, tocca al successivo; se nessuno può prenderle, spariscono. Le tasse non pagate non le paga nessuno.

Chi ha la [b]Democrazia[/b] non ha mai rivolte."""})
	p.append({"t": "2-3. Crescita e censimento", "b": """[b]Espansione[/b]: ogni giocatore aggiunge [b]una pedina[/b] in ogni area dove ne ha una sola e [b]due pedine[/b] dove ne ha due o più. Mai nelle aree con città. Si può superare il limite di popolazione (l'eccesso si toglierà più tardi). Se la riserva non basta, si distribuiscono quelle che ci sono.

[b]Censimento[/b]: si contano le pedine di ognuno sulla mappa (non città e navi). Chi ne ha di più costruisce le navi e muove per primo, poi gli altri in ordine decrescente. Chi ha l'[b]Esercito[/b] muove dopo tutti quelli che non ce l'hanno.

Questa versione del gioco fa i conti da sola e li scrive nel diario."""})
	p.append({"t": "4. Le navi", "img": ["res://assets/img/pedine/creta_nave.webp"], "b": """Costruire una nave costa [b]2 pedine[/b], prese dal Tesoro, dall'area dove la si costruisce o in parte dall'uno e dall'altra. Una nave pagata tutta dal Tesoro va in un'area dove hai unità; pagata anche con le pedine dell'area, va in quell'area.

Le navi già in gioco si [b]mantengono[/b] pagando 1 pedina per turno (dal Tesoro o dall'area dove si trovano); quelle non mantenute tornano in riserva. Al massimo [b]4 navi[/b] a testa.

Nel gioco: spunta le navi da tenere, tocca le aree costiere blu per costruirne di nuove e conferma. Il pagamento lo sceglie il gioco: prima le pedine in più nell'area, poi il Tesoro."""})
	p.append({"t": "5. Il movimento", "b": """Nel movimento puoi spostare quante pedine e navi vuoi (le città non si muovono). Ogni pedina si muove [b]una volta sola[/b]:
• [b]a piedi[/b]: attraversa un confine di terra ed entra in un'area vicina;
• [b]in nave[/b]: sale su una tua nave nella sua area, viaggia e scende; non si può combinare terra e mare nello stesso turno.

Una nave porta fino a [b]5 pedine[/b] per viaggio ed entra in [b]4 aree d'acqua[/b] (5 con la [b]Tessitura[/b]). Può fare più viaggi avanti e indietro finché ha movimento, ma le pedine devono scendere nello stesso turno. Senza l'[b]Astronomia[/b] non si entra nel mare aperto, e nessuno può fermarsi in mare aperto.

Con le [b]Strade[/b] una pedina può attraversare un'area di terra libera da altri giocatori ed entrare in una seconda.

Si può entrare in aree occupate da altri o con città, e si può superare il limite: ci saranno conflitti o eccedenze.

Nel gioco: tocca una tua area, scegli quante pedine e tocca la destinazione (verde a piedi, azzurro in nave, giallo con le Strade). Il gioco sceglie da solo la nave e il percorso migliore. Puoi annullare l'ultima mossa."""})
	p.append({"t": "6. I conflitti", "b": """C'è conflitto quando in un'area di terra ci sono pedine di più nazioni e [b]superano insieme il limite[/b]; un'area con una città conta come piena. Se non si supera il limite, le pedine convivono.

[b]Pedine contro pedine[/b]: si tolgono una alla volta, a turno, finché resta un solo giocatore o si rientra nel limite. Comincia chi ha meno pedine; con forze uguali si tolgono insieme. Con più di due giocatori si va in ordine di forza crescente. Chi ha la [b]Metallurgia[/b] toglie dopo chi non ce l'ha.

[b]Attacco a una città[/b]: servono almeno [b]7 pedine[/b] della stessa nazione; con meno, gli attaccanti si tolgono e la città resta. Se bastano, la città è sostituita da [b]6 pedine[/b] del difensore e si combatte. Con l'[b]Ingegneria[/b] l'attaccante ne usa 6 (la città diventa 5); contro una città di chi ha l'Ingegneria ne servono 8 (diventa 7); se l'hanno entrambi non conta. Prima si eliminano le pedine che difendono, poi si attacca la città; due nazioni non possono attaccare insieme la stessa città.

Chi distrugge una città pesca a caso una [b]carta commercio[/b] del difensore e [b]saccheggia[/b] fino a 3 pedine dalla sua riserva al suo Tesoro. Niente di tutto questo per le città perse per calamità o rivolte."""})
	p.append({"t": "7-8. Città, eccedenze, sostegno", "img": ["res://assets/img/pedine/italia_citta.webp"], "b": """[b]Costruzione[/b]: con [b]6 pedine[/b] in un'area con un sito città (o [b]12[/b] in un'area senza) le sostituisci con una città; le pedine tornano in riserva. Una città per area, al massimo [b]9[/b] a testa. Con l'[b]Architettura[/b], una volta per turno, fino a metà delle pedine possono venire dal Tesoro (non se nell'area ci sono altri giocatori o barbari).

[b]Eccedenze[/b]: poi si toglie la popolazione in più. Nelle aree con città non possono restare pedine; nelle altre non più del limite. Con l'[b]Agricoltura[/b] il limite è più alto di uno nelle aree dove sei da solo.

[b]Sostegno[/b]: ogni città ha bisogno di [b]2 pedine sulla mappa[/b]. Se non bastano, si riducono le città una alla volta (prima quelle costruite in questo turno) finché le altre sono sostenute.

[b]Ridurre una città[/b]: la città si toglie e al suo posto si mettono tante pedine quante il limite dell'area (una in più con l'Agricoltura), che possono subito sostenere le altre città. Il sostegno si controlla solo qui, dopo le calamità e durante la Rivolta degli schiavi."""})
	p.append({"t": "9. Le carte commercio", "img": [C + "merci/pelli.webp", C + "merci/sale.webp", C + "merci/bronzo.webp", C + "merci/oro.webp"], "b": """Ogni giocatore pesca una carta da tanti mazzi quante sono le sue città, partendo dal mazzo I: con 3 città prende una carta dal I, una dal II e una dal III. Chi ha meno città pesca per primo. Un mazzo vuoto non si sostituisce.

Chiunque, subito dopo aver pescato, può [b]comprare carte dal mazzo IX[/b] (Oro e Avorio) pagando 18 pedine del Tesoro l'una.

Le carte in mano sono segrete (solo il numero è pubblico). Le merci valgono di più in [b]serie[/b]: il valore è il quadrato del numero di carte per il valore della merce: 3 Grano (valore 4) valgono 3 × 3 × 4 = 36. Il valore delle serie è stampato su ogni carta; merci diverse dello stesso valore non fanno serie.

All'inizio le calamità scambiabili sono mescolate sotto alle prime carte di ogni mazzo, così nessuno le pesca subito; quelle non scambiabili stanno in fondo."""})
	p.append({"t": "10. Il commercio", "b": """Chi ha almeno 3 carte può commerciare. Ogni scambio è fra due giocatori, solo con carte commercio (niente Tesoro né carte Civiltà), e ha [b]almeno 3 carte per parte[/b].

Quando si propone uno scambio bisogna dire [b]onestamente[/b] quante carte si danno e [b]due[/b] di quelle carte. Le altre possono essere qualsiasi merce... o una [b]calamità scambiabile[/b]! Non si mostrano le carte e non si racconta agli altri che cosa si è scambiato.

Le calamità non scambiabili (Eruzione o Terremoto, Carestia, Guerra civile, Alluvione) restano in mano a chi le ha pescate.

[b]Nel gioco[/b]: apri il banco del commercio, tocca le carte da dare, segna le due dichiarate, scegli con chi e quali due merci chiedi, e quante carte vuoi in tutto. Chi riceve la proposta la accetta o la rifiuta; accettando dà le due merci richieste più altre carte a sua scelta. Accanto ai nomi vedi che cosa cerca ciascuno (lo annuncia, come al tavolo). Quando hai finito tocca «Ho finito di commerciare»."""})
	p.append({"t": "11. Le calamità", "img": [C + "calamita/eruzione.webp", C + "calamita/tradimento.webp", C + "calamita/carestia.webp", C + "calamita/superstizione.webp"], "b": """Finito il commercio, si rivelano le calamità e si risolvono in ordine di livello (dalla II alla IX; a pari livello prima quella non scambiabile).

Chi ha in mano la carta è la [b]vittima principale[/b]. Chi gli ha passato una calamità scambiabile non può essere scelto come vittima secondaria. Nessuno subisce più di [b]due[/b] calamità come vittima principale nello stesso turno: se ne ha di più, se ne estraggono due a caso.

Nelle perdite le città valgono fino a 5 punti unità e le pedine 1; se una città è ridotta, contano 5 meno le pedine messe al suo posto. Le perdite vanno coperte esattamente, se possibile. Barbari e città pirata non subiscono calamità.

Dopo le calamità si controlla di nuovo il sostegno delle città. In questa versione la vittima principale sceglie chi colpire; quali unità togliere lo sceglie il gioco, cercando il danno minore."""})
	p.append({"t": "Calamità dalla II alla IV", "img": [C + "calamita/guerra_civile.webp", C + "calamita/rivolta_schiavi.webp"], "b": """[b]Eruzione vulcanica o Terremoto (II, non scambiabile)[/b] — Se la vittima ha città in un'area toccata da un vulcano, il vulcano erutta e distrugge tutte le unità delle aree che tocca. Altrimenti un terremoto distrugge una sua città e ne riduce una di un altro giocatore in un'area adiacente (anche via mare). Con l'Ingegneria il terremoto riduce soltanto, e chi ha l'Ingegneria non può esserne vittima secondaria.

[b]Tradimento (II)[/b] — Una città della vittima è sostituita da una di chi le ha dato la carta (che sceglie la città). Se la carta non è stata scambiata, una città della vittima è ridotta.

[b]Carestia (III, non scambiabile)[/b] — La vittima perde 10 punti unità e fa perdere 20 punti agli altri (non più di 8 a testa). Con la Ceramica si perdono 4 punti in meno per ogni carta Grano mostrata (che non si può spendere fino al turno dopo).

[b]Superstizione (III)[/b] — Tre città della vittima sono ridotte; due con il Misticismo, una con il Deismo, nessuna con l'Illuminazione.

[b]Guerra civile (IV, non scambiabile)[/b] — Chi ha più unità in riserva ne approfitta. La vittima sceglie 15 punti unità (+5 con la Musica, +5 con Teatro e Poesia, +10 con la Democrazia), l'avversario ne aggiunge 20: è la prima fazione; il resto è la seconda. La vittima tiene una fazione, l'altra passa all'avversario. Con la Filosofia la prima fazione è di 15 punti scelti dall'avversario. Con l'Esercito ogni fazione perde altri 5 punti.

[b]Rivolta degli schiavi (IV)[/b] — 15 pedine della vittima non sostengono le città per questa fase (+5 con le Miniere, −5 con l'Illuminazione)."""})
	p.append({"t": "Calamità dalla V alla IX", "img": [C + "calamita/alluvione.webp", C + "calamita/orde_barbariche.webp", C + "calamita/epidemia.webp", C + "calamita/pirateria.webp"], "b": """[b]Alluvione (V, non scambiabile)[/b] — Se la vittima ha unità su una pianura alluvionale, perde fino a 17 punti su quella dove ne ha di più; gli altri lì perdono 10 punti in tutto. Le città sui siti neri sono al sicuro. Senza unità in pianura perde una città costiera. Con l'Ingegneria si perdono al massimo 7 punti e la città costiera è solo ridotta.

[b]Orde barbariche (V)[/b] — 15 pedine barbariche entrano nell'area di partenza della vittima dove fanno più danno, combattono e avanzano con le pedine in eccesso verso le sue terre. Restano sulla mappa finché qualcuno le elimina. Creta non può esserne vittima.

[b]Epidemia (VI)[/b] — La vittima perde 16 punti unità e fa perdere 25 punti agli altri (al massimo 10 a testa). In ogni area colpita resta una pedina (una città distrutta vale 4). Medicina: −8 per la vittima, −5 per le altre; Strade: +5.

[b]Disordini civili (VII)[/b] — Tutte le città della vittima tranne 3 sono ridotte. Una in meno per ciascuna fra Musica, Teatro e Poesia, Diritto e Democrazia; una in più per l'Esercito e una per le Strade.

[b]Iconoclastia ed eresia (VIII)[/b] — Quattro città della vittima sono ridotte (−1 Diritto, −1 Filosofia, −3 Teologia, +1 Monoteismo, +1 Strade); poi la vittima fa ridurre due città degli altri (non a chi ha la Teologia; chi ha la Filosofia ne perde al massimo una).

[b]Pirateria (IX)[/b] — Due città costiere della vittima (scelte da chi le ha dato la carta) diventano città pirata, e così una città costiera ciascuno di due altri giocatori scelti dalla vittima. Le città pirata restano finché qualcuno le conquista (6 difensori) e si possono saccheggiare."""})
	p.append({"t": "12. Le carte Civiltà", "img": [C + "civilta/ceramica.webp", C + "civilta/misticismo.webp", C + "civilta/ingegneria.webp", C + "civilta/diritto.webp"], "b": """In ordine AST ognuno può acquistare carte Civiltà pagando con:
• [b]serie di merci[/b] (valore delle serie);
• pedine del [b]Tesoro[/b] (non più del necessario);
• i [b]crediti[/b] delle carte che possiede già.

Ogni carta dà crediti verso le altre carte del suo gruppo e verso alcune carte speciali (stampati nelle fasce colorate). Un credito vale una volta per ogni carta nuova, ma su più carte nello stesso turno; i crediti delle carte appena comprate valgono dal turno dopo. Le carte con due colori appartengono a due gruppi e prendono e danno i crediti di entrambi. Se i crediti bastano, la carta è gratis; il resto non si restituisce.

Ogni carta si può avere una volta sola e non si cede mai. Alcune richiedono un'altra carta comprata in un turno precedente: [b]Ingegneria[/b] prima di Strade e Miniere, [b]Diritto[/b] prima di Democrazia e Filosofia, [b]Illuminazione[/b] prima di Monoteismo e Teologia.

Dopo gli acquisti si tengono al massimo [b]8 carte merce[/b]: le altre si rendono (il numero di quelle tenute è pubblico).

Nel gioco: tocca le carte da comprare; il gioco calcola il pagamento migliore (meno avanzo, meno carte) e te lo mostra prima di confermare."""})
	p.append({"t": "I cinque gruppi di carte", "b": """[color=#e88a1a][b]Artigianato[/b][/color] — Ceramica 45, Tessitura 45, Metallurgia 80, Agricoltura 110, Strade 140, Miniere 180, Ingegneria 140 (anche Scienze).
[color=#4f9a3c][b]Scienze[/b][/color] — Astronomia 80, Monetazione 110, Medicina 140, Ingegneria 140, Matematica 230 (anche Arti).
[color=#1a9fbf][b]Arti[/b][/color] — Teatro e Poesia 60, Musica 60, Architettura 120, Scrittura 110 (anche Civica), Matematica 230, Misticismo 50 (anche Religione).
[color=#b0242c][b]Civica[/b][/color] — Diritto 170, Democrazia 200, Esercito 180, Filosofia 240, Scrittura 110.
[color=#6e2a8a][b]Religione[/b][/color] — Misticismo 50, Deismo 80, Illuminazione 150, Monoteismo 220, Teologia 250.

[b]Monoteismo[/b]: dopo le calamità puoi convertire un'area adiacente via terra a una tua: le sue unità (città o pedine) diventano tue, se hai abbastanza unità in riserva e se il padrone non ha Monoteismo o Teologia. Barbari e pirati non si convertono.

Tutti gli effetti sono scritti sulle carte: tocca «Carte Civiltà» in alto per vederle ingrandite con i crediti."""})
	p.append({"t": "13. La tabella AST", "img": ["res://assets/img/ast.webp"], "b": """A fine turno ogni marcatore avanza di una casella sulla tabella di avanzamento archeologico (AST), se la nazione ha i requisiti dell'epoca in cui entra:
• [b]Età della pietra[/b]: nessun requisito.
• [b]Bronzo antico[/b]: 2 città.
• [b]Bronzo tardo[/b]: 3 città e carte Civiltà di almeno 3 gruppi.
• [b]Ferro antico[/b]: 4 città e almeno 9 carte Civiltà di tutti e 5 i gruppi.
• [b]Ferro tardo[/b]: 5 città; ogni casella chiede anche il valore totale delle carte Civiltà scritto sopra.

Le carte a due colori contano per due gruppi. Con meno città di quante ne chiede l'epoca il marcatore resta fermo; chi finisce un turno senza città arretra di una casella (tranne nell'età della pietra). Le nazioni non attraversano le epoche tutte insieme: l'Egitto e Babilonia entrano prima nel bronzo, l'Illiria e la Tracia più tardi."""})
	p.append({"t": "Fine della partita e vittoria", "img": [C + "civilta/teologia.webp", C + "civilta/filosofia.webp"], "b": """La partita finisce:
• quando almeno un giocatore porta il marcatore nell'ultima casella della tabella AST (si completa il turno);
• oppure dopo il numero di turni scelto all'inizio.

Il primo ad arrivare in fondo non vince per forza. Si sommano:
• il valore delle carte Civiltà;
• le carte merce in mano (in serie);
• le pedine nel Tesoro;
• 100 punti per ogni casella della tabella AST;
• 50 punti per ogni città sulla mappa.

Vince chi ha più punti; a pari punti la partita è pari.

A fine partita puoi rivedere tutta la partita sulla mappa e scaricare il LOG (con tutte le mosse), utile anche per migliorare la IA."""})
	p.append({"t": "Consigli di strategia", "b": """Dalla «Gamer's Guide» del regolamento originale:
• La [b]Ceramica[/b] presto è una scelta prudente: la Carestia sta nel mazzo III e arriva presto e spesso.
• Le carte con [b]due gruppi[/b] (Ingegneria, Matematica, Scrittura, Misticismo) danno più crediti e aiutano con i requisiti della tabella AST.
• La [b]Tessitura[/b] conviene presto solo a Creta; per gli altri è meglio più avanti.
• L'[b]Agricoltura[/b] è quasi indispensabile per Creta e l'Africa; l'Egitto e Babilonia hanno già aree grandi e temono di più le alluvioni.
• L'[b]Astronomia[/b] ha anche valore difensivo: le città sulla costa sono esposte agli sbarchi.
• L'[b]Architettura[/b] dovrebbe essere in alto nella lista di tutti; la [b]Medicina[/b] è un lusso da fine partita.
• Le [b]città[/b] valgono 50 punti, ma soprattutto fanno pescare carte commercio, la base di ogni ricchezza.
• Tieni sempre [b]pedine in riserva[/b] per le tasse: le rivolte regalano città agli avversari.
• Una calamità scambiabile in mano è meglio passarla durante il commercio... ma anche gli altri ci proveranno con te!"""})
	p.append({"t": "Come si gioca in questa versione", "b": """[b]Su un solo dispositivo[/b]: scegli quante persone e quante IA. Con più persone sullo stesso schermo, prima di mostrare le carte il gioco chiede di passare il dispositivo.

[b]TV e telefoni[/b]: lo schermo grande mostra la mappa; ogni persona inquadra il QR code e gioca dal telefono, che mostra le sue carte e le sue decisioni (anche i movimenti, toccando la mappa piccola).

[b]Online[/b]: apri una stanza e comunica il codice di 4 lettere; gli amici entrano con «Entra nella stanza di un amico».

[b]Solo IA[/b]: metti tutti i posti come IA e guarda la partita.

[b]Mappa[/b]: trascina per spostarla, rotella o due dita per ingrandirla; tocca un'area per vederne i dati. [b]Salvataggi[/b]: la partita si salva da sola nel browser e su Firebase; con il codice di 6 lettere del menu la riprendi da un altro dispositivo.

[b]Scelte di questa versione[/b]: quali unità togliere nelle calamità e nelle riduzioni lo sceglie il gioco cercando il danno minore; l'espansione con riserva insufficiente si distribuisce da sola; i pagamenti di navi e carte li calcola il gioco. L'area della Catalogna, senza numero nel remake, ha limite 2."""})
	return p

var velo: ColorRect
var indice: VBoxContainer
var corpo: VBoxContainer
var pag: Array
var dim: Vector2

static func apri(genitore: Control) -> void:
	var r := Regole.new()
	r._costruisci(genitore)

func _costruisci(genitore: Control) -> void:
	velo = ColorRect.new()
	velo.color = Color(0, 0, 0, 0.6)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.set_meta("regole", self)
	genitore.add_child(velo)
	dim = genitore.get_viewport_rect().size
	var p := PanelContainer.new()
	p.position = dim * 0.03
	p.size = dim * 0.94
	velo.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	indice = VBoxContainer.new()
	indice.custom_minimum_size = Vector2(330, 0)
	indice.add_theme_constant_override("separation", 2)
	h.add_child(indice)
	corpo = VBoxContainer.new()
	corpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corpo.add_theme_constant_override("separation", 10)
	h.add_child(corpo)
	pag = pagine()
	indice.add_child(Stile.titolo("Regolamento", 30))
	for i in pag.size():
		var b := Stile.bottone(pag[i]["t"], mostra.bind(i), 17)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 36)
		indice.add_child(b)
	mostra(0)

func mostra(i: int) -> void:
	for c in corpo.get_children():
		c.queue_free()
	for k in indice.get_child_count():
		var b := indice.get_child(k) as Button
		if b != null:
			b.add_theme_color_override("font_color", Color("#ffd75a") if k == i + 1 else Color("#f3e3bd"))
	var pg: Dictionary = pag[i]
	var testa := HBoxContainer.new()
	corpo.add_child(testa)
	var t := Stile.titolo(pg["t"], 34, Stile.ROSSO)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(t)
	testa.add_child(Stile.bottone("‹ Indietro", mostra.bind(maxi(0, i - 1)), 18))
	testa.add_child(Stile.bottone("Avanti ›", mostra.bind(mini(pag.size() - 1, i + 1)), 18))
	testa.add_child(Stile.bottone("Chiudi", velo.queue_free, 18))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	corpo.add_child(sc)
	var dentro := HBoxContainer.new()
	dentro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dentro.add_theme_constant_override("separation", 18)
	sc.add_child(dentro)
	var r := Stile.ricco(pg["b"], 24)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dentro.add_child(r)
	var imgs: Array = pg.get("img", [])
	if imgs.is_empty():
		return
	var col := VBoxContainer.new()
	var largo := minf(520.0, dim.x * 0.3)
	col.custom_minimum_size = Vector2(largo, 0)
	dentro.add_child(col)
	if imgs.size() == 1:
		var tr := TextureRect.new()
		tr.texture = Stile.tex(imgs[0])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(largo, largo * 0.7)
		col.add_child(tr)
	else:
		var gr := GridContainer.new()
		gr.columns = 2
		col.add_child(gr)
		for x in imgs:
			var tr := TextureRect.new()
			tr.texture = Stile.tex(x)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(largo / 2.0 - 6, (largo / 2.0) * (1.55 if "carte" in x else 0.8))
			gr.add_child(tr)
