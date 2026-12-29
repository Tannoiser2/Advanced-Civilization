extends Control
## Advanced Civilization: avvio, menu, scelta dei posti, stanza online e conduzione della partita.

const NOMI_IA := {"africa": "Annone", "italia": "Tarquinio", "illiria": "Teuta", "tracia": "Sitalce", "creta": "Minosse",
	"asia": "Creso", "assiria": "Assurbanipal", "babilonia": "Hammurabi", "egitto": "Hatshepsut"}
const FORZE := ["", "Principiante", "Esperto", "Maestro"]
const RITMI := {"lento": 1.1, "normale": 0.55, "veloce": 0.18}

var rete: Rete
var tav: Tavolo
var strato: Control
var m: Motore
var modo := ""                 # locale, tv, online, ospite, tutorial
var io: Array = []             # posti che si giocano da questo dispositivo
var scelte := {"conf": "3", "nome": "Giocatore", "ritmo": "normale", "fine": 0, "aiuti": true}
var posti: Array = []          # configurazione dei posti: {naz, nome, tipo, forza, uid}
var ospiti: Array = []         # nella stanza: {uid, nome}
var url_stanza := ""
var codice_partita := ""
var guida: Guida
var _pausa := 0.0
var _pubblica := 0.0
var _salva := 0.0
var _ultima_attesa := ""
var _stato_ospite := ""
var _dim_prec := Vector2.ZERO

func _ready() -> void:
	theme = Stile.tema()
	Dati.carica()
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	var sfondo := TextureRect.new()
	sfondo.texture = Stile.tex("res://assets/img/legno.webp")
	sfondo.stretch_mode = TextureRect.STRETCH_TILE
	sfondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	sfondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sfondo)
	strato = Control.new()
	strato.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(strato)
	var s := rete.carica("advciv_scelte")
	if s != "":
		var d = JSON.parse_string(s)
		if d is Dictionary:
			scelte.merge(d, true)
	get_viewport().size_changed.connect(_ridimensiona)
	var par := rete.parametri()
	if par.has("ospite"):
		_entra_ospite(str(par["ospite"]))
		return
	_avvio()

func _ridimensiona() -> void:
	if tav == null and strato.get_child_count() > 0 and modo == "":
		var dim := get_viewport_rect().size
		if dim.distance_to(_dim_prec) > 20:
			_dim_prec = dim
			_menu()

func _pulisci() -> void:
	for c in strato.get_children():
		c.queue_free()
	tav = null

func _salva_scelte() -> void:
	rete.salva("advciv_scelte", JSON.stringify(scelte))

# =====================================================================================
# SCHERMATE
# =====================================================================================

func _avvio() -> void:
	_pulisci()
	var img := TextureRect.new()
	img.texture = Stile.tex("res://assets/img/avvio.webp")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	strato.add_child(img)
	var b := Stile.bottone("  Entra nel mondo antico  ", _menu, 30)
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	b.position = Vector2(-220, -150)
	b.size = Vector2(440, 70)
	strato.add_child(b)
	var t := Stile.etichetta("Avalon Hill, 1991 · versione digitale amatoriale in italiano", 20, Stile.corsivo(), Color("#e6cf9a"))
	t.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	t.position = Vector2(-300, -60)
	t.size = Vector2(600, 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strato.add_child(t)

func _foglio(larghezza: float = 900.0) -> VBoxContainer:
	_pulisci()
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strato.add_child(sc)
	var cc := CenterContainer.new()
	cc.custom_minimum_size = get_viewport_rect().size
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(minf(larghezza, get_viewport_rect().size.x - 40), 0)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	return v

func _menu() -> void:
	modo = ""
	m = null
	io = []
	var v := _foglio(820)
	var t := Stile.titolo("Advanced Civilization", 46)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var st := Stile.etichetta("Guida la tua nazione dall'età della pietra all'età del ferro: popolazione, città, commercio, calamità e le 24 carte Civiltà.", 22, Stile.corsivo())
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	var salvata := rete.carica("advciv_partita")
	if salvata != "":
		v.add_child(Stile.bottone("Riprendi la partita", func(): _riprendi(salvata), 26))
	v.add_child(Stile.bottone("Nuova partita su questo dispositivo", func(): _posti("locale"), 26))
	v.add_child(Stile.bottone("Tavolo sulla TV, si gioca dai telefoni", func(): _posti("tv"), 26))
	v.add_child(Stile.bottone("Online: apri una stanza per gli amici", func(): _posti("online"), 26))
	v.add_child(Stile.bottone("Entra nella stanza di un amico", _chiedi_stanza, 26))
	v.add_child(Stile.bottone("Tutorial con turni guidati", _avvia_tutorial, 26))
	v.add_child(Stile.bottone("Regolamento illustrato", func(): Regole.apri(strato), 26))
	v.add_child(Stile.bottone("Riprendi con un codice di partita", _chiedi_codice, 22))
	var nota := Stile.etichetta("Le partite si salvano da sole. Il codice di 6 lettere che vedi nel menu della partita serve a riprenderla da un altro dispositivo.", 18, Stile.corsivo())
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nota)

func _riga(v: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	return h

func _opzioni(voci: Array, scelta: int, f: Callable) -> OptionButton:
	var o := OptionButton.new()
	for x in voci:
		o.add_item(x)
	o.select(scelta)
	o.item_selected.connect(f)
	o.custom_minimum_size = Vector2(0, 46)
	return o

## Configurazione della partita: numero di giocatori, nazioni, chi gioca, durata
func _posti(q: String) -> void:
	modo = q
	var cf: Dictionary = Dati.CONFIG[scelte["conf"]]
	if posti.size() != int(cf["n"]) or posti.is_empty() or not cf["naz"].has(posti[0]["naz"]):
		posti = []
		for i in int(cf["n"]):
			var n: String = cf["naz"][i]
			var umano := i == 0 and q == "locale"
			posti.append({"naz": n, "nome": scelte["nome"] if umano else NOMI_IA[n], "tipo": "umano" if (umano or q != "locale" and i == 0) else "ia", "forza": 2})
	var v := _foglio(1060)
	var titolo: String = {"locale": "Nuova partita", "tv": "Partita sulla TV", "online": "Partita online"}[q]
	v.add_child(Stile.titolo(titolo, 38))
	var chiavi: Array = Dati.CONFIG.keys()
	var nomi: Array = []
	for k in chiavi:
		nomi.append(Dati.CONFIG[k]["nome"])
	var h := _riga(v)
	h.add_child(Stile.etichetta("Giocatori e mappa:", 24))
	var o := _opzioni(nomi, chiavi.find(scelte["conf"]), func(i):
		scelte["conf"] = chiavi[i]
		posti = []
		_posti(q))
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(o)
	var info := Stile.etichetta("%d pedine a testa. %s" % [cf["pedine"], _nota_conf(scelte["conf"])], 20, Stile.corsivo())
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info)
	for i in posti.size():
		var p: Dictionary = posti[i]
		var r := _riga(v)
		var em := TextureRect.new()
		em.texture = Stile.tex("res://assets/img/pedine/%s_pedina.webp" % p["naz"])
		em.custom_minimum_size = Vector2(46, 46)
		em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.add_child(em)
		var disp: Array = []
		for n in cf["naz"]:
			var usata := false
			for j in posti.size():
				if j != i and posti[j]["naz"] == n:
					usata = true
			if not usata:
				disp.append(n)
		var nomi_n: Array = []
		for n in disp:
			nomi_n.append(Dati.nome_naz(n))
		var on := _opzioni(nomi_n, disp.find(p["naz"]), func(k):
			p["naz"] = disp[k]
			if p["tipo"] == "ia":
				p["nome"] = NOMI_IA[p["naz"]]
			_posti(q))
		on.custom_minimum_size = Vector2(190, 46)
		r.add_child(on)
		var le := LineEdit.new()
		le.text = p["nome"]
		le.max_length = 16
		le.custom_minimum_size = Vector2(220, 46)
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_changed.connect(func(t): p["nome"] = t)
		r.add_child(le)
		var tipi: Array = ["Persona", "IA principiante", "IA esperta", "IA maestra"]
		var idx := 0 if p["tipo"] == "umano" else int(p["forza"])
		var ot := _opzioni(tipi, idx, func(k):
			if k == 0:
				p["tipo"] = "umano"
				if p["nome"] == NOMI_IA.get(p["naz"], ""):
					p["nome"] = scelte["nome"] if q == "locale" else "Giocatore %d" % (i + 1)
			else:
				p["tipo"] = "ia"
				p["forza"] = k
				p["nome"] = NOMI_IA[p["naz"]]
			_posti(q))
		ot.custom_minimum_size = Vector2(220, 46)
		r.add_child(ot)
	var h2 := _riga(v)
	h2.add_child(Stile.etichetta("Fine della partita:", 24))
	var fini := [0, 15, 20, 25, 30, 40]
	var nomi_f := ["quando qualcuno arriva in fondo alla tabella AST", "dopo 15 turni", "dopo 20 turni", "dopo 25 turni", "dopo 30 turni", "dopo 40 turni"]
	var of := _opzioni(nomi_f, maxi(0, fini.find(int(scelte["fine"]))), func(k): scelte["fine"] = fini[k])
	of.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(of)
	var h3 := _riga(v)
	h3.add_child(Stile.etichetta("Ritmo delle IA:", 24))
	var ritmi: Array = RITMI.keys()
	var orr := _opzioni(["lento", "normale", "veloce"], ritmi.find(scelte["ritmo"]), func(k): scelte["ritmo"] = ritmi[k])
	h3.add_child(orr)
	var aiuto := CheckBox.new()
	aiuto.text = "Suggerimenti durante il gioco"
	aiuto.button_pressed = scelte["aiuti"]
	aiuto.add_theme_color_override("font_color", Stile.INCHIOSTRO)
	aiuto.toggled.connect(func(b): scelte["aiuti"] = b)
	h3.add_child(aiuto)
	if q != "locale":
		var nota := Stile.etichetta("Le «Persone» entrano con il telefono (QR code) o dal proprio computer con il codice della stanza.", 20, Stile.corsivo())
		nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nota)
	var hb := _riga(v)
	hb.add_child(Stile.bottone("Indietro", _menu))
	var go := Stile.bottone("Comincia" if q == "locale" else "Apri la stanza", func(): _comincia(), 26)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(go)

func _nota_conf(k: String) -> String:
	match k:
		"2": return "Solo la parte centrale della mappa. Sulle isole i siti non contano: servono 12 pedine per una città."
		"3": return "Parte centrale della mappa, nazioni dell'Occidente."
		"4o": return "Occidente con l'estensione ovest; l'Italia parte dal lato occidentale."
		"4e": return "Le quattro grandi nazioni d'Oriente."
		"5o": return "Occidente con l'estensione ovest; l'Italia parte dal lato occidentale."
		"5c": return "Centro della mappa, senza estensione ovest."
		"5e": return "Oriente e Mediterraneo orientale."
		"6o": return "Tutta la mappa tranne l'estremo Oriente."
		"6c": return "Tutta la mappa senza l'estensione ovest."
		"7": return "Tutta la mappa; l'Italia parte dal lato occidentale."
		"8": return "Tutta la mappa con l'estensione ovest; l'Italia parte dal lato occidentale."
	return ""

func _comincia() -> void:
	scelte["nome"] = posti[0]["nome"] if posti[0]["tipo"] == "umano" else scelte["nome"]
	_salva_scelte()
	if modo == "locale":
		_avvia_partita()
	else:
		_apri_stanza()

func _avvia_partita(seme: int = 0) -> void:
	m = Motore.new()
	var gs: Array = []
	for p in posti:
		gs.append(p.duplicate())
	m.nuova(scelte["conf"], gs, seme)
	m.s["turni_max"] = int(scelte["fine"])
	codice_partita = _nuovo_codice()
	m.s["codice"] = codice_partita
	_calcola_io()
	_entra_gioco()

func _nuovo_codice() -> String:
	var l := "ABCDEFGHJKLMNPQRSTUVWXYZ"
	var c := ""
	for i in 6:
		c += l[randi() % l.length()]
	return c

func _calcola_io() -> void:
	io = []
	if modo == "ospite":
		for g in m.np():
			if m.s["g"][g]["uid"] == rete.uid and rete.uid != "":
				io.append(g)
		return
	for g in m.np():
		if m.s["g"][g]["tipo"] == "umano":
			io.append(g)

func _avvia_tutorial() -> void:
	modo = "tutorial"
	scelte["conf"] = "3"
	posti = [{"naz": "africa", "nome": NOMI_IA["africa"], "tipo": "ia", "forza": 1},
		{"naz": "illiria", "nome": scelte["nome"] if scelte["nome"] != "" else "Tu", "tipo": "umano", "forza": 2},
		{"naz": "tracia", "nome": NOMI_IA["tracia"], "tipo": "ia", "forza": 1}]
	var fine_prec: int = scelte["fine"]
	scelte["fine"] = 0
	_avvia_partita(20261229)
	scelte["fine"] = fine_prec
	guida = Guida.new()
	guida.ctl = self
	tav.guida = guida
	guida.inizia()

func _entra_gioco() -> void:
	_pulisci()
	tav = Tavolo.new()
	tav.ctl = self
	tav.set_anchors_preset(Control.PRESET_FULL_RECT)
	strato.add_child(tav)
	tav.prepara()
	_ultima_attesa = ""
	_dopo_cambio()

func _riprendi(testo: String) -> void:
	var nuovo := Motore.new()
	if not nuovo.carica(testo):
		return
	m = nuovo
	modo = str(m.s.get("modo", "locale"))
	if modo == "tv" or modo == "online":
		modo = "locale"  # la stanza si riapre dal menu della partita
		for g in m.s["g"]:
			if g["tipo"] == "remoto":
				g["tipo"] = "umano"
	codice_partita = str(m.s.get("codice", _nuovo_codice()))
	_calcola_io()
	_entra_gioco()

func _chiedi_codice() -> void:
	_domanda("Codice della partita (6 lettere):", "", func(t):
		var c: String = str(t).strip_edges().to_upper()
		if c.length() == 6:
			rete.chiedi_campionato(c))

func _chiedi_stanza() -> void:
	_domanda("Codice della stanza (4 lettere):", "", func(t):
		var c: String = str(t).strip_edges().to_upper()
		if c.length() == 4:
			_entra_ospite(c))

func _domanda(testo: String, iniziale: String, f: Callable) -> void:
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	strato.add_child(velo)
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(560, 0)
	p.position = get_viewport_rect().size / 2.0 - Vector2(280, 110)
	velo.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(Stile.etichetta(testo, 26))
	var le := LineEdit.new()
	le.text = iniziale
	v.add_child(le)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(Stile.bottone("Annulla", func(): velo.queue_free()))
	var ok := Stile.bottone("Conferma", func():
		velo.queue_free()
		f.call(le.text))
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ok)
	le.text_submitted.connect(func(_t): ok.pressed.emit())
	le.grab_focus()

# =====================================================================================
# STANZA (TV + TELEFONI, ONLINE)
# =====================================================================================

func _apri_stanza() -> void:
	ospiti = []
	rete.avvia()
	_mostra_stanza()

func _mostra_stanza() -> void:
	var v := _foglio(1100)
	v.add_child(Stile.titolo("La stanza", 38))
	if rete.codice == "":
		v.add_child(Stile.etichetta("Apro la stanza..." if rete.web else "Le stanze funzionano nella versione web del gioco.", 24))
		v.add_child(Stile.bottone("Indietro", _menu))
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	v.add_child(h)
	var qr := QR.new()
	qr.dati = rete.qr(rete.url)
	qr.custom_minimum_size = Vector2(300, 300)
	h.add_child(qr)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	col.add_child(Stile.titolo("Codice: %s" % rete.codice, 40, Stile.ROSSO))
	var istr := Stile.etichetta("Inquadra il QR code con il telefono, oppure apri il gioco su un altro computer e scegli «Entra nella stanza di un amico» con questo codice.", 22)
	istr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(istr)
	col.add_child(Stile.etichetta("Posti:", 26, Stile.titoli_leggeri()))
	for i in posti.size():
		var p: Dictionary = posti[i]
		var r := HBoxContainer.new()
		col.add_child(r)
		var em := TextureRect.new()
		em.texture = Stile.tex("res://assets/img/pedine/%s_pedina.webp" % p["naz"])
		em.custom_minimum_size = Vector2(40, 40)
		em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.add_child(em)
		var chi := "IA %s" % FORZE[int(p["forza"])].to_lower() if p["tipo"] == "ia" else ("%s" % p["nome"] if p.get("uid", "") != "" else "in attesa di una persona...")
		if modo == "online" and p["tipo"] != "ia" and p.get("uid", "") == "" and _primo_libero() == i:
			chi = "tu, da questo schermo"
		r.add_child(Stile.etichetta("%s — %s" % [Dati.nome_naz(p["naz"]), chi], 24))
		if p["tipo"] != "ia" and p.get("uid", "") != "":
			var b := Stile.bottone("Libera", func():
				p["uid"] = ""
				p["nome"] = "Giocatore %d" % (i + 1)
				_mostra_stanza(), 18)
			r.add_child(b)
	var liberi := 0
	for p in posti:
		if p["tipo"] != "ia" and p.get("uid", "") == "":
			liberi += 1
	var hb := HBoxContainer.new()
	v.add_child(hb)
	hb.add_child(Stile.bottone("Indietro", func():
		rete.chiudi()
		_menu()))
	var go := Stile.bottone("Comincia la partita" if liberi == 0 else "Comincia (i posti liberi li gioca la IA)", _avvia_da_stanza, 26)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(go)

func _primo_libero() -> int:
	for i in posti.size():
		if posti[i]["tipo"] != "ia" and posti[i].get("uid", "") == "":
			return i
	return -1

func _avvia_da_stanza() -> void:
	# online: chi apre la stanza gioca dal suo schermo il primo posto umano rimasto libero
	if modo == "online":
		var j := _primo_libero()
		if j >= 0:
			posti[j]["uid"] = "locale"
			posti[j]["nome"] = scelte["nome"] if scelte["nome"] != "" else "Tu"
	for p in posti:
		if p.get("uid", "") == "locale":
			p["uid"] = rete.uid
			continue
		if p["tipo"] != "ia" and p.get("uid", "") == "":
			p["tipo"] = "ia"
			p["nome"] = NOMI_IA[p["naz"]]
		elif p["tipo"] != "ia":
			p["tipo"] = "remoto"
	_avvia_partita()
	m.s["modo"] = modo
	_calcola_io()
	if tav != null:
		tav.aggiorna()
	_pubblica_stato(true)

func _evento_rete(e: Dictionary) -> void:
	match e.get("e"):
		"stanza":
			if tav == null and modo != "ospite":
				_mostra_stanza()
		"entra":
			if m == null and modo != "ospite":
				var uid: String = e["uid"]
				var gia := false
				for p in posti:
					if p.get("uid", "") == uid:
						p["nome"] = str(e.get("nome", "Giocatore"))
						gia = true
				if not gia:
					var salta := _primo_libero() if modo == "online" else -1
					for j in posti.size():
						var p: Dictionary = posti[j]
						if j == salta:
							continue
						if p["tipo"] != "ia" and p.get("uid", "") == "":
							p["uid"] = uid
							p["nome"] = str(e.get("nome", "Giocatore"))
							break
				_mostra_stanza()
			elif m != null:
				_pubblica_stato(true)
		"esce":
			pass
		"azione":
			_azione_remota(str(e.get("uid", "")), str(e.get("k", "")), e.get("p", ""))
		"stato":
			if modo == "ospite":
				_ricevi_stato(str(e.get("j", "")))
		"dentro":
			pass
		"campionato":
			var d: String = str(e.get("dati", ""))
			if d != "":
				_riprendi(d)
		"errore":
			_avviso(str(e.get("msg", "Errore di rete")))

func _avviso(t: String) -> void:
	if tav != null:
		tav.avviso(t)
	else:
		var l := Stile.etichetta(t, 24, null, Color("#f3e3bd"))
		l.position = Vector2(30, 20)
		strato.add_child(l)

## Un telefono o un ospite manda la sua mossa: {uid, k, p}
func _azione_remota(uid: String, k: String, p: Variant) -> void:
	if m == null or modo == "ospite":
		return
	var d: Dictionary = {}
	if p is String and p != "":
		var x = JSON.parse_string(p)
		if x is Dictionary:
			d = x
	elif p is Dictionary:
		d = p
	d = Util.interi(d)
	var g := -1
	for i in m.np():
		if m.s["g"][i]["uid"] == uid:
			g = i
	if g < 0:
		return
	if k == "consiglio":
		return
	d["k"] = k
	var err := m.azione(g, d)
	if err != "":
		m.s["errori"] = {str(g): err}
	else:
		m.s.erase("errori")
	_dopo_cambio()

## Quello che vedono telefoni e ospiti (senza la storia completa)
func vista() -> Dictionary:
	var v := {}
	for k in m.s:
		if k in ["storia", "azioni"]:
			continue
		v[k] = m.s[k]
	var lg: Array = m.s["log"]
	v["log"] = lg.slice(maxi(0, lg.size() - 40))
	v["ultima"] = Time.get_ticks_msec()
	v["tel"] = _aiuti_telefoni()
	return v

## Quello che un telefono non può calcolare da solo (per i posti giocati da telefono)
func _aiuti_telefoni() -> Dictionary:
	var r := {}
	for g in m.np():
		if m.s["g"][g]["tipo"] == "remoto":
			r[str(g)] = m.aiuti_telefono(g)
	return r

func _pubblica_stato(subito := false) -> void:
	if m == null or (modo != "tv" and modo != "online") or rete.codice == "":
		return
	if not subito and _pubblica > 0:
		return
	_pubblica = 0.35
	rete.stato(vista())

# ------------------------------------------------------------------ ospite (gioco completo su un altro computer)
func _entra_ospite(codice: String) -> void:
	modo = "ospite"
	_pulisci()
	var v := _foglio(700)
	v.add_child(Stile.titolo("Entro nella stanza %s..." % codice, 32))
	v.add_child(Stile.bottone("Indietro", _menu))
	rete.entra(codice, scelte["nome"], 0)

func _ricevi_stato(j: String) -> void:
	if j == "" or j == _stato_ospite:
		return
	_stato_ospite = j
	var d = JSON.parse_string(j)
	if not (d is Dictionary):
		return
	if m == null:
		m = Motore.new()
	m.s = Util.interi(d)
	if not m.s.has("storia"):
		m.s["storia"] = []
	if not m.s.has("azioni"):
		m.s["azioni"] = []
	_calcola_io()
	if tav == null:
		_entra_gioco()
	else:
		tav.aggiorna()

# =====================================================================================
# CONDUZIONE DELLA PARTITA
# =====================================================================================

## Il giocatore (locale) g compie un'azione
func invia(g: int, a: Dictionary) -> String:
	if modo == "ospite":
		var k: String = a["k"]
		var d := a.duplicate()
		d.erase("k")
		rete.azione(k, d)
		return ""
	var err := m.azione(g, a)
	if err == "":
		_dopo_cambio()
	return err

func _dopo_cambio() -> void:
	if m == null:
		return
	if modo != "ospite":
		m.avanza()
	if tav != null:
		tav.eventi(m.nuovi_eventi)
		m.nuovi_eventi.clear()
		tav.aggiorna()
	_pubblica_stato()
	_salva = 1.5

func ritmo() -> float:
	var r: float = RITMI.get(scelte["ritmo"], 0.55)
	if io.is_empty() and (modo == "locale" or modo == "tutorial"):
		r *= 0.4  # solo IA: si guarda e basta
	return r

func _process(dt: float) -> void:
	if _pubblica > 0:
		_pubblica -= dt
	if m == null or modo == "ospite":
		return
	if _salva > 0:
		_salva -= dt
		if _salva <= 0:
			_scrivi_salvataggio()
	if tav != null and tav.in_pausa():
		return
	if m.s["fine"]:
		return
	_pausa -= dt
	if _pausa > 0:
		return
	var at := m.attesa()
	if at.is_empty():
		m.avanza()
		return
	var chi: Array = at.get("tutti", [at.get("g", -1)])
	for g in chi:
		g = int(g)
		if g < 0 or not m.in_attesa_di(g):
			continue
		if m.s["g"][g]["tipo"] == "ia":
			IA.gioca(m, g)
			_pausa = ritmo() * (1.6 if at["tipo"] == "movimento" else 1.0)
			_dopo_cambio()
			return

func _scrivi_salvataggio() -> void:
	if m == null or modo == "ospite":
		return
	m.s["modo"] = modo
	var testo := m.serializza()
	# la storia completa può diventare grande: nel salvataggio se ne tiene una parte
	if testo.length() > 900000:
		var st: Array = m.s["storia"]
		m.s["storia"] = st.slice(maxi(0, st.size() - 120))
		testo = m.serializza()
	rete.salva("advciv_partita", testo)
	rete.salva_campionato(codice_partita, testo)

func nuova_partita_stessi_posti() -> void:
	rete.salva("advciv_partita", "")
	if modo == "tutorial":
		_avvia_tutorial()
	else:
		_avvia_partita()

func esci_al_menu() -> void:
	_scrivi_salvataggio()
	if modo == "tv" or modo == "online" or modo == "ospite":
		rete.chiudi()
	_menu()

func scarica_log() -> void:
	var d := {"gioco": "Advanced Civilization", "configurazione": m.s["conf"], "seme": m.s["seme"],
		"giocatori": m.s["g"].map(func(g): return {"naz": g["naz"], "nome": g["nome"], "tipo": g["tipo"], "forza": g["forza"]}),
		"turni": m.s["turno"], "punteggi": m.s.get("punteggi", []), "azioni": m.s["azioni"], "registro": m.s["log"],
		"storia": m.s["storia"]}
	var p := rete.scarica("advciv_log_%s_t%d.json" % [m.s["conf"], m.s["turno"]], JSON.stringify(d))
	if p != "" and tav != null:
		tav.avviso("Log salvato in " + p)
