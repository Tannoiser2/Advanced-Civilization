class_name Guida
extends RefCounted
## Il tutorial: una partita vera a tre (tu con l'Illiria, la IA con Africa e Tracia). A ogni momento nuovo
## compare una spiegazione: la partita resta ferma finché non tocchi «Ho capito».

var ctl
var visti := {}
var attiva := false
var pannello: Control

const TESTI := {
	"benvenuto": ["Benvenuto in Advanced Civilization!",
		"Guidi l'[b]Illiria[/b] (gialla, sulla costa dell'Adriatico) contro l'[b]Africa[/b] e la [b]Tracia[/b], giocate dal computer.\n\nIn Advanced Civilization non vince chi conquista, ma chi fa crescere meglio la propria civiltà: a fine partita contano le [b]carte Civiltà[/b] acquistate, la posizione sulla [b]tabella AST[/b] (100 punti a casella), le [b]città[/b] (50 punti l'una), il [b]Tesoro[/b] e le merci in mano.\n\nIn alto vedi le 13 fasi del turno: quella illuminata è quella in corso. A sinistra ci sono i giocatori, a destra il pannello che ti dice che cosa fare e il diario.\n\nSulla mappa ogni area ha un numero nel cerchio: è il [b]limite di popolazione[/b], quante pedine ci stanno. I quadratini sono i [b]siti città[/b]. Trascina la mappa per spostarla, usa la rotella o due dita per ingrandirla.", ""],
	"partenza": ["La prima pedina",
		"Ogni nazione comincia con una sola pedina in una delle sue [b]aree di partenza[/b], segnate sul bordo della mappa con il colore della nazione (per l'Illiria la barra gialla in alto).\n\nTocca una delle aree evidenziate in verde: conviene quella con più spazio intorno.", ""],
	"movimento1": ["Muovere le pedine",
		"Nella fase di [b]Espansione[/b] ogni area con una tua pedina ne ha ricevuta un'altra; le aree con due o più pedine ne ricevono due. Per crescere in fretta bisogna [b]occupare molte aree[/b].\n\nOra puoi muovere: tocca la tua area (in giallo), poi tocca un'area vicina evidenziata in verde. Il numero di pedine da muovere si sceglie con − e + nel pannello a destra.\n\nOgni pedina si muove di un'area sola per turno. Quando hai finito tocca [b]Ho finito di muovere[/b].", "res://assets/img/pedine/illiria_pedina.webp"],
	"movimento2": ["Il limite di popolazione",
		"Attenzione al numero nei cerchi: dopo la costruzione delle città, [b]le pedine oltre il limite dell'area si tolgono[/b] e tornano nella riserva. Se un'area ha più pedine del suo limite, sposta l'eccesso (il pulsante «Eccesso» le sceglie per te) nelle aree vuote vicine.\n\nSe entri in un'area di un'altra nazione e insieme superate il limite, c'è un [b]conflitto[/b]: si tolgono pedine a turno, comincia chi ne ha meno.", ""],
	"citta": ["Costruire le città",
		"Ora puoi costruire una [b]città[/b]: servono [b]6 pedine[/b] in un'area con un sito città (il quadratino) oppure 12 dove non c'è. Le pedine tornano in riserva e al loro posto va la città.\n\nLe città sono il cuore del gioco: ognuna fa pescare una carta commercio a ogni turno (con 3 città peschi dai mazzi I, II e III), paga 2 pedine di tasse e vale 50 punti.\n\nMa ogni città ha bisogno di [b]2 pedine sulla mappa[/b] per essere sostenuta: se non bastano, a fine fase le città si riducono. Tocca le aree dorate per costruire.", "res://assets/img/pedine/illiria_citta.webp"],
	"navi": ["Le navi",
		"Puoi costruire navi nelle aree costiere dove hai pedine: costano 2 pedine (prese dal Tesoro o dall'area stessa) e 1 per turno di mantenimento. Una nave porta fino a 5 pedine attraverso 4 aree d'acqua; senza l'Astronomia non può entrare nel mare aperto.\n\nAll'inizio non servono: se non vuoi navi tocca [b]Conferma le navi[/b] senza sceglierne.", "res://assets/img/pedine/illiria_nave.webp"],
	"tasse": ["Le tasse",
		"A ogni turno ogni città paga [b]2 pedine[/b] dalla riserva al [b]Tesoro[/b]. Il Tesoro serve per comprare le carte Civiltà.\n\nSe nella riserva non ci sono abbastanza pedine, le città in più si [b]ribellano[/b] e passano a chi ha più pedine in riserva. Tieni sempre qualche pedina in riserva! (Un trucco: le pedine mandate dentro una tua città vengono tolte e tornano in riserva.)", ""],
	"carte": ["Le carte commercio",
		"Ogni città fa pescare una carta: la prima dal mazzo I, la seconda dal II, e così via. Più città hai, più preziose sono le carte.\n\nLe carte merce valgono di più in serie: il valore è il numero di carte al quadrato per il valore della merce (3 Grano valgono 3×3×4 = 36, non 12).\n\nFra le carte ci sono anche le [b]calamità[/b]: alcune si possono passare agli altri durante il commercio, altre no.", ""],
	"commercio": ["Il commercio",
		"Ora si commercia: ogni scambio è di [b]almeno 3 carte per parte[/b] e bisogna dire la verità su [b]due[/b] delle carte che si danno. La terza può essere qualsiasi cosa... anche una calamità scambiabile!\n\nApri il banco del commercio: tocca le carte che vuoi dare, segna le due dichiarate, scegli il compagno di scambio e le due merci che chiedi. Accanto ai nomi vedi che cosa cercano gli altri.\n\nQuando hai finito tocca [b]Ho finito di commerciare[/b].", ""],
	"calamita": ["Le calamità",
		"Dopo il commercio si rivelano le calamità. Ogni calamità colpisce chi ha la carta in mano (la [b]vittima principale[/b]) e spesso anche altri giocatori scelti da lei.\n\nMolte carte Civiltà riducono i danni: la Ceramica protegge dalla Carestia, il Misticismo dalla Superstizione, la Medicina dall'Epidemia. Nel regolamento trovi tutti gli effetti.", "res://assets/img/carte/calamita/carestia.webp"],
	"civilta": ["Le carte Civiltà",
		"Ecco il momento di far progredire la tua civiltà! Le carte si pagano con le merci (in serie) e con il Tesoro.\n\nOgni carta dà [b]crediti[/b] per comprare quelle dello stesso gruppo e alcune altre: per esempio il Misticismo fa risparmiare 5 sulle Arti e 15 sulle Religioni. I crediti si usano dal turno dopo.\n\nPer avanzare sulla tabella AST servono carte di più gruppi (colori): conviene cominciare da quelle economiche, come Ceramica, Tessitura, Misticismo, Teatro e Poesia, Musica.\n\nTocca le carte da comprare e poi [b]Compra le carte scelte[/b]. Se non hai abbastanza, puoi anche non comprare niente.", "res://assets/img/carte/civilta/misticismo.webp"],
	"ast": ["La tabella AST",
		"A fine turno ogni marcatore avanza di una casella sulla tabella AST, se la nazione ha i requisiti dell'epoca: 2 città per il Bronzo antico, 3 città e carte di 3 gruppi per il Bronzo tardo, 4 città e 9 carte di tutti i gruppi per il Ferro antico, 5 città e un certo valore di carte Civiltà per il Ferro tardo.\n\nLa partita finisce quando qualcuno arriva in fondo: tocca «Tabella AST» in alto per vederla.", "res://assets/img/ast.webp"],
	"fine": ["Ora sai giocare!",
		"Hai visto tutte le fasi. Continua la partita: il pannello a destra ti dirà sempre che cosa fare, e il regolamento illustrato (in alto) spiega ogni dettaglio.\n\nBuona fortuna con l'Illiria!", ""],
}

func inizia() -> void:
	mostra("benvenuto")

func attesa(at: Dictionary) -> void:
	if at.is_empty() or ctl == null or ctl.m == null:
		return
	var m: Motore = ctl.m
	var g := int(at.get("g", -1))
	var mio: bool = ctl.io.has(g) or (at.has("tutti") and at["tutti"].any(func(x): return ctl.io.has(int(x))))
	if not mio:
		return
	var t: String = at["tipo"]
	var k := ""
	match t:
		"partenza":
			k = "partenza"
		"movimento":
			k = "movimento1" if not visti.has("movimento1") else ("movimento2" if int(m.s["turno"]) >= 2 else "")
		"citta":
			k = "citta"
		"navi":
			k = "navi"
		"commercio":
			k = "commercio" if visti.has("carte") else "carte"
		"civilta":
			k = "civilta"
	if k == "" and t == "commercio" and not visti.has("commercio"):
		k = "commercio"
	if k != "" and not visti.has(k):
		mostra(k)
		return
	if int(m.s["turno"]) >= 2 and not visti.has("ast"):
		mostra("ast")
	elif m.n_citta(g if g >= 0 else ctl.io[0]) > 0 and not visti.has("tasse") and t != "partenza":
		mostra("tasse")
	elif visti.size() >= TESTI.size() - 2 and not visti.has("fine"):
		mostra("fine")

func evento_calamita() -> void:
	if not visti.has("calamita"):
		mostra("calamita")

func mostra(k: String) -> void:
	if visti.has(k) or ctl.tav == null:
		return
	visti[k] = true
	var tav: Tavolo = ctl.tav
	if pannello != null:
		pannello.queue_free()
	attiva = true
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Stile.riquadro(Color("#f8ecc9"), Color("#8c1c13"), 3, 12))
	var w := minf(880.0, tav.mappa.size.x - 40.0)
	p.position = tav.mappa.position + Vector2((tav.mappa.size.x - w) / 2.0, 24)
	p.custom_minimum_size = Vector2(w, 0)
	tav.add_child(p)
	pannello = p
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var dati: Array = TESTI[k]
	if dati[2] != "":
		var img := TextureRect.new()
		img.texture = Stile.tex(dati[2])
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(150, 200)
		h.add_child(img)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Stile.titolo(dati[0], 30, Stile.ROSSO))
	var r := Stile.ricco(dati[1], 22)
	r.custom_minimum_size = Vector2(w - (190 if dati[2] != "" else 40), 0)
	v.add_child(r)
	v.add_child(Stile.bottone("Ho capito", chiudi, 24))

func chiudi() -> void:
	attiva = false
	if pannello != null:
		pannello.queue_free()
		pannello = null
