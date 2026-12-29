class_name Tavolo
extends Control
## La schermata della partita.

var ctl
var m: Motore
var guida: Guida
var mappa: MappaVista
var barra: HBoxContainer
var fasi_box: HBoxContainer
var turno_lbl: Label
var giocatori_box: VBoxContainer
var colonna_sx: PanelContainer
var colonna_dx: PanelContainer
var azione_box: VBoxContainer
var diario_lbl: RichTextLabel
var mano_box: Control
var finestra: Control
var banner: Control
var _banner_t := 0.0
var _avvisi: Array = []
var _chiave_attesa := ""
var sel_area := -1
var sel_n := 1
var sel_nave := -1
var navi_nuove: Array = []
var navi_tieni: Array = []
var annulla: Array = []
var _visto_privato := -1
var _mostra_mano := false
var sel_carte: Array = []      # carte commercio scelte nella mano
var dich: Array = []           # carte dichiarate
var chiedi_tipi: Array = []
var chiedi_n := 3
var partner := -1
var sel_civ: Array = []
var _ripart := {}
var _replay := false
var _replay_i := 0.0

const NOMI_BREVI := {"tasse": "Tasse", "espansione": "Crescita", "censimento": "Censimento", "navi": "Navi",
	"movimento": "Movimento", "conflitti": "Conflitti", "citta": "Città", "eccedenza": "Eccedenze",
	"carte": "Carte", "commercio": "Commercio", "calamita": "Calamità", "civilta": "Civiltà", "ast": "AST"}

func prepara() -> void:
	m = ctl.m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mappa = MappaVista.new()
	add_child(mappa)
	mappa.area_toccata.connect(_area_toccata)
	mappa.nave_toccata.connect(_nave_toccata)
	# barra in alto
	var pb := PanelContainer.new()
	pb.name = "barra"
	pb.add_theme_stylebox_override("panel", Stile.riquadro(Color("#2a1a0e"), Color("#120a04"), 0, 0))
	add_child(pb)
	barra = HBoxContainer.new()
	barra.add_theme_constant_override("separation", 8)
	pb.add_child(barra)
	turno_lbl = Stile.titolo("Turno 1", 26, Color("#f3e3bd"))
	turno_lbl.custom_minimum_size = Vector2(150, 0)
	barra.add_child(turno_lbl)
	fasi_box = HBoxContainer.new()
	fasi_box.add_theme_constant_override("separation", 3)
	fasi_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_child(fasi_box)
	for f in Dati.FASI:
		var l := Label.new()
		l.name = f
		l.text = NOMI_BREVI[f]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(40, 40)
		l.clip_text = true
		l.add_theme_font_override("font", Stile.titoli_leggeri())
		l.add_theme_font_size_override("font_size", 14)
		fasi_box.add_child(l)
	for x in [["AST", _finestra_ast], ["Civiltà", _finestra_catalogo], ["Regole", func(): Regole.apri(self)], ["Diario", _finestra_diario], ["Menu", _finestra_menu]]:
		var b := Stile.bottone(x[0], x[1], 17)
		b.custom_minimum_size = Vector2(0, 42)
		barra.add_child(b)
	# colonne
	colonna_sx = PanelContainer.new()
	add_child(colonna_sx)
	giocatori_box = VBoxContainer.new()
	giocatori_box.add_theme_constant_override("separation", 4)
	colonna_sx.add_child(giocatori_box)
	colonna_dx = PanelContainer.new()
	add_child(colonna_dx)
	var vdx := VBoxContainer.new()
	vdx.add_theme_constant_override("separation", 8)
	colonna_dx.add_child(vdx)
	azione_box = VBoxContainer.new()
	azione_box.add_theme_constant_override("separation", 8)
	vdx.add_child(azione_box)
	var sep := HSeparator.new()
	vdx.add_child(sep)
	vdx.add_child(Stile.etichetta("Diario", 22, Stile.titoli_leggeri()))
	diario_lbl = RichTextLabel.new()
	diario_lbl.bbcode_enabled = true
	diario_lbl.scroll_active = false
	diario_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diario_lbl.clip_contents = true
	diario_lbl.add_theme_font_size_override("normal_font_size", 19)
	diario_lbl.add_theme_font_size_override("bold_font_size", 19)
	vdx.add_child(diario_lbl)
	# mano (in basso sopra la mappa)
	mano_box = Control.new()
	mano_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mano_box)
	resized.connect(_layout)
	_layout()
	mappa.imposta(m)
	aggiorna()

func _layout() -> void:
	var W := size.x
	var H := size.y
	if W < 10:
		return
	var bh := 62.0
	var sx := clampf(W * 0.17, 290, 350)
	var dx := clampf(W * 0.22, 360, 440)
	get_node("barra").position = Vector2(0, 0)
	get_node("barra").size = Vector2(W, bh)
	colonna_sx.position = Vector2(0, bh)
	colonna_sx.size = Vector2(sx, H - bh)
	colonna_dx.position = Vector2(W - dx, bh)
	colonna_dx.size = Vector2(dx, H - bh)
	mappa.position = Vector2(sx, bh)
	mappa.size = Vector2(W - sx - dx, H - bh)
	mano_box.position = mappa.position
	mano_box.size = mappa.size
	if m != null:
		_mano()

func in_pausa() -> bool:
	return _banner_t > 0 or (finestra != null and finestra.has_meta("pausa")) or _replay or (guida != null and guida.attiva)

func _process(dt: float) -> void:
	if _banner_t > 0:
		_banner_t -= dt
		if _banner_t <= 0 and banner != null:
			banner.queue_free()
			banner = null
	if _replay:
		_avanza_replay(dt)

# =====================================================================================
# AGGIORNAMENTO
# =====================================================================================

func io_attivo() -> int:
	## il posto locale che deve decidere adesso (-1 se nessuno)
	var at: Dictionary = m.attesa()
	if at.is_empty():
		return -1
	var chi: Array = at.get("tutti", [at.get("g", -1)])
	for g in ctl.io:
		if chi.has(g) and m.in_attesa_di(g):
			return g
	return -1

func aggiorna() -> void:
	m = ctl.m
	mappa.m = m
	turno_lbl.text = "Turno %d" % m.s["turno"]
	for l in fasi_box.get_children():
		var att: bool = l.name == m.s["fase"]
		l.add_theme_color_override("font_color", Color("#2b1b10") if att else Color("#cdb98c"))
		var sb := Stile.riquadro(Color("#e8c97a") if att else Color(0, 0, 0, 0), Color("#e8c97a") if att else Color("#4a3420"), 1, 6)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.shadow_size = 0
		l.add_theme_stylebox_override("normal", sb)
	_giocatori()
	_diario()
	var at := m.attesa()
	var chiave := "%s|%s|%s|%d" % [m.s["turno"], m.s["fase"], at.get("tipo", ""), int(at.get("g", -1))]
	if chiave != _chiave_attesa:
		_chiave_attesa = chiave
		sel_area = -1
		sel_nave = -1
		navi_nuove = []
		navi_tieni = []
		annulla = []
		sel_civ = []
		_ripart = {}
		if finestra != null and not finestra.has_meta("resta"):
			_chiudi_finestra()
		if guida != null:
			guida.attesa(at)
	_azione()
	_evidenzia()
	_mano()
	if m.s["fine"] and (finestra == null or not finestra.has_meta("fine")):
		_finestra_fine()
	mappa.aggiorna_tavolozza()
	mappa.sopra.queue_redraw()

func _giocatori() -> void:
	for c in giocatori_box.get_children():
		c.queue_free()
	var at := m.attesa()
	var chi: Array = at.get("tutti", [at.get("g", -1)])
	var alto := maxf(80.0, (size.y - 62.0 - 24.0) / maxf(4.0, float(m.np())) - 6.0)
	for g in m.np():
		var gi: Dictionary = m.s["g"][g]
		var col := Dati.colore_naz(gi["naz"])
		var p := PanelContainer.new()
		var attivo: bool = chi.has(g) and m.in_attesa_di(g)
		var sb := Stile.riquadro(Color(col.r, col.g, col.b, 0.22) if not attivo else Color("#f7e7b4"), col.darkened(0.3), 3 if attivo else 2, 8)
		sb.shadow_size = 2
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(0, minf(alto, 150))
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				_finestra_giocatore(g))
		giocatori_box.add_child(p)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(h)
		var em := TextureRect.new()
		em.texture = Stile.tex("res://assets/img/pedine/%s_pedina.webp" % gi["naz"])
		em.custom_minimum_size = Vector2(56, 56)
		em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		em.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(em)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		var tipo := ""
		if gi["tipo"] == "ia":
			tipo = " · IA"
		elif gi["tipo"] == "remoto":
			tipo = " · telefono"
		var n := Stile.etichetta("%s%s" % [gi["nome"], tipo], 21, Stile.grassetto())
		n.clip_text = true
		v.add_child(n)
		var epoca: String = Dati.epoche[int(m.requisiti(g, int(gi["ast"]))["e"])]
		v.add_child(Stile.etichetta("%s · AST %d · %s" % [Dati.nome_naz(gi["naz"]), gi["ast"], epoca.replace("Età ", "")], 17, Stile.corsivo()))
		v.add_child(Stile.etichetta("Città %d · Pedine %d · Navi %d" % [m.n_citta(g), m.pedine_tot(g), m.navi_di(g).size()], 18))
		v.add_child(Stile.etichetta("Tesoro %d · Riserva %d · Carte %d" % [gi["tesoro"], gi["riserva"], gi["mano"].size()], 18))
		v.add_child(Stile.etichetta("Civiltà %d (%d punti)" % [gi["civ"].size(), m.punti_civ(g)], 18))
		for c in v.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _diario() -> void:
	var lg: Array = m.s["log"]
	var righe: Array = []
	var alt := diario_lbl.size.y if diario_lbl.size.y > 20 else 300.0
	var max_righe := int(alt / 24.0)
	for i in range(lg.size() - 1, maxi(-1, lg.size() - 1 - max_righe), -1):
		righe.append(_riga_diario(lg[i]))
	diario_lbl.text = "\n".join(righe)

func _riga_diario(l: Dictionary) -> String:
	var t: String = l["m"]
	var g := int(l.get("g", -1))
	var col := "#2b1b10"
	if g >= 0 and g < m.np():
		col = Dati.colore_naz(m.naz(g)).darkened(0.35).to_html(false)
	match l.get("k", ""):
		"turno":
			return "[b]%s[/b]" % t
		"calamita":
			return "[color=#8c1c13]%s[/color]" % t
		"civ":
			return "[color=#1f5f7a]%s[/color]" % t
	return "[color=#%s]%s[/color]" % [col, t]

# =====================================================================================
# PANNELLO DELLE AZIONI
# =====================================================================================

func _pulisci_azione() -> void:
	for c in azione_box.get_children():
		c.queue_free()

func _titolo_azione(t: String, sotto: String = "") -> void:
	azione_box.add_child(Stile.titolo(t, 26))
	if sotto != "":
		var r := Stile.ricco(sotto, 21)
		azione_box.add_child(r)

func _azione() -> void:
	_pulisci_azione()
	if m.s["fine"]:
		_titolo_azione("Partita finita", "Guarda i punteggi nella finestra.")
		azione_box.add_child(Stile.bottone("Punteggi", _finestra_fine))
		return
	var at := m.attesa()
	if at.is_empty():
		_titolo_azione(Dati.NOMI_FASI.get(m.s["fase"], ""), "...")
		return
	var g := io_attivo()
	if g < 0:
		var chi: Array = at.get("tutti", [at.get("g", -1)])
		var nomi: Array = []
		for x in chi:
			if m.in_attesa_di(int(x)):
				nomi.append(m.nome(int(x)))
		var dove := ""
		for x in chi:
			if int(x) >= 0 and m.s["g"][int(x)]["tipo"] == "remoto":
				dove = " (dal telefono)"
		_titolo_azione(Dati.NOMI_FASI.get(m.s["fase"], ""), "Tocca a [b]%s[/b]%s." % [", ".join(nomi), dove])
		if ctl.modo == "tv" and ctl.rete.codice != "":
			azione_box.add_child(Stile.etichetta("Stanza %s" % ctl.rete.codice, 22, Stile.titoli_leggeri(), Stile.ROSSO))
		var err: Dictionary = m.s.get("errori", {})
		for k in err:
			azione_box.add_child(Stile.ricco("[i]%s: %s[/i]" % [m.nome(int(k)), err[k]], 19))
		return
	# privacy: con più persone sullo stesso schermo si passa il dispositivo
	if ctl.io.size() > 1 and _visto_privato != g and at["tipo"] in ["commercio", "civilta", "oro", "cal_ripartisci", "navi", "movimento"]:
		_titolo_azione("Tocca a %s" % m.nome(g), "Passa il dispositivo a [b]%s[/b]: vedrà le sue carte." % m.nome(g))
		azione_box.add_child(Stile.bottone("Sono %s, mostra" % m.nome(g), func():
			_visto_privato = g
			aggiorna(), 24))
		return
	_visto_privato = g
	var colore := Dati.colore_naz(m.naz(g))
	var chi := Stile.etichetta(m.nome(g), 22, Stile.grassetto(), colore.darkened(0.4))
	azione_box.add_child(chi)
	match at["tipo"]:
		"partenza":
			_titolo_azione("Partenza", "Tocca un'area di partenza evidenziata per mettere la tua prima pedina.")
		"tasse":
			_titolo_azione("Tasse", "Con la Monetazione scegli quante pedine prelevare per ogni città (le città sono %d)." % at["citta"])
			var h := HBoxContainer.new()
			azione_box.add_child(h)
			for al in [1, 2, 3]:
				h.add_child(Stile.bottone("%d per città" % al, func(): _invia(g, {"k": "tasse", "aliquota": al})))
		"navi":
			_pannello_navi(g)
		"movimento":
			_pannello_movimento(g)
		"citta":
			var cb := m.costruibili(g)
			_titolo_azione("Città", "Tocca le aree dorate per costruire una città (6 pedine su un sito, 12 senza). Hai %d città, ne restano %d in riserva." % [m.n_citta(g), m.s["g"][g]["citta_r"]])
			if ctl.scelte["aiuti"]:
				azione_box.add_child(Stile.ricco("[i]Ricorda: per ogni città servono 2 pedine sulla mappa, altrimenti a fine fase le città si riducono.[/i]", 19))
			if not annulla.is_empty():
				azione_box.add_child(Stile.bottone("Annulla l'ultima città", _annulla))
			azione_box.add_child(Stile.bottone("Ho finito con le città", func(): _invia(g, {"k": "fine_citta"}), 24))
		"oro":
			_titolo_azione("Oro e Avorio", "Puoi comprare carte dal mazzo IX a 18 pedine del Tesoro l'una (ne hai %d)." % m.s["g"][g]["tesoro"])
			var h := HBoxContainer.new()
			azione_box.add_child(h)
			for n in range(0, mini(3, int(m.s["g"][g]["tesoro"]) / 18) + 1):
				h.add_child(Stile.bottone("Compra %d" % n if n > 0 else "Niente", func(): _invia(g, {"k": "oro", "n": n})))
		"commercio":
			_titolo_azione("Commercio", "Proponi scambi di almeno 3 carte, due delle quali dichiarate. Le calamità scambiabili possono nascondersi fra le carte non dichiarate.")
			var arrivate := 0
			for p in m.s["comm"]["proposte"]:
				if p["stato"] == "aperta" and int(p["a"]) == g:
					arrivate += 1
			azione_box.add_child(Stile.bottone("Apri il banco del commercio%s" % (" (%d proposte!)" % arrivate if arrivate > 0 else ""), func(): _finestra_commercio(g), 24))
			azione_box.add_child(Stile.bottone("Ho finito di commerciare", func(): _invia(g, {"k": "fine_commercio"})))
			if finestra == null and arrivate > 0:
				_finestra_commercio(g)
		"civilta":
			_titolo_azione("Carte Civiltà", "Scegli le carte da acquistare con le tue merci e il Tesoro.")
			azione_box.add_child(Stile.bottone("Apri le carte Civiltà", func(): _finestra_acquisto(g), 24))
			if finestra == null:
				_finestra_acquisto(g)
		"cal_ripartisci":
			_titolo_azione(Dati.calamita[at["cal"]]["nome"], "Scegli chi subisce il resto della calamità.")
			azione_box.add_child(Stile.bottone("Scegli le vittime", func(): _finestra_ripartisci(g), 24))
			if finestra == null:
				_finestra_ripartisci(g)
		"monoteismo":
			_titolo_azione("Monoteismo", "Tocca un'area viola da convertire alla tua fede, oppure rinuncia.")
			azione_box.add_child(Stile.bottone("Nessuna conversione", func(): _invia(g, {"k": "scelta", "area": -1})))
	if ctl.scelte["aiuti"] and guida == null:
		var cons := _consiglio(g, at)
		if cons != "":
			azione_box.add_child(Stile.ricco("[i][color=#5a3a20]Consiglio: %s[/color][/i]" % cons, 19))

func _consiglio(g: int, at: Dictionary) -> String:
	match at["tipo"]:
		"movimento":
			var nc := m.n_citta(g)
			if nc == 0 and m.s["turno"] > 3:
				return "porta 6 pedine su un sito città (quadratino nero o bianco): le città danno carte commercio."
			if int(m.s["g"][g]["riserva"]) < 2 * nc + 4:
				return "la riserva è quasi vuota: se non bastano per le tasse le città si ribellano. Le pedine mandate dentro una tua città tornano in riserva."
			return "le pedine oltre il limite dell'area si perdono: spostale dove c'è spazio."
		"civilta":
			if m.s["g"][g]["civ"].is_empty():
				return "Ceramica e Misticismo costano poco e proteggono da Carestia e Superstizione."
	return ""

func _invia(g: int, a: Dictionary) -> void:
	var err: String = ctl.invia(g, a)
	if err != "":
		avviso(err)

func _annulla() -> void:
	if annulla.is_empty() or ctl.modo == "ospite":
		return
	m.s = annulla.pop_back()
	ctl.m.s = m.s
	aggiorna()

# ------------------------------------------------------------------ movimento
func _pannello_movimento(g: int) -> void:
	_titolo_azione("Movimento", "Tocca una tua area, scegli quante pedine e poi tocca la destinazione. Verde: a piedi; azzurro: in nave; giallo: con le Strade. Tocca una nave per spostarla da sola.")
	if sel_area > 0:
		var lib := m.libere(sel_area, g)
		sel_n = clampi(sel_n, 1, maxi(1, lib))
		azione_box.add_child(Stile.etichetta("Pedine da muovere: %d di %d" % [sel_n, lib], 22, Stile.grassetto()))
		var h := HBoxContainer.new()
		azione_box.add_child(h)
		h.add_child(Stile.bottone(" − ", func():
			sel_n = maxi(1, sel_n - 1)
			aggiorna(), 26))
		h.add_child(Stile.bottone(" + ", func():
			sel_n = mini(lib, sel_n + 1)
			aggiorna(), 26))
		h.add_child(Stile.bottone("Tutte", func():
			sel_n = lib
			aggiorna()))
		var lim := m.limite(sel_area, g)
		if m.pedine(sel_area, g) > lim:
			h.add_child(Stile.bottone("Eccesso", func():
				sel_n = clampi(m.pedine(sel_area, g) - lim, 1, lib)
				aggiorna()))
	elif sel_nave >= 0:
		azione_box.add_child(Stile.etichetta("Nave scelta: tocca dove portarla (movimenti rimasti %d)" % m.nave_restante(sel_nave), 20, Stile.grassetto()))
	if not annulla.is_empty():
		azione_box.add_child(Stile.bottone("Annulla l'ultima mossa", _annulla))
	azione_box.add_child(Stile.bottone("Ho finito di muovere", func(): _invia(g, {"k": "fine_movimento"}), 24))

func _pannello_navi(g: int) -> void:
	var mie := m.navi_di(g)
	if navi_tieni.is_empty() and not mie.is_empty() and not has_meta("navi_toccate"):
		navi_tieni = mie.duplicate()
	_titolo_azione("Navi", "Una nave costa 2 pedine (dal Tesoro o prese nell'area), mantenerla 1 per turno. Massimo 4. Tocca le aree costiere blu per costruirne una nuova.")
	for i in mie:
		var area := int(Dati.acque[int(m.s["navi"][i]["n"])]["area"])
		var cb := CheckBox.new()
		cb.text = "Tieni la nave vicino a un'area con %d tue pedine" % m.pedine(area, g)
		cb.button_pressed = navi_tieni.has(i)
		cb.add_theme_color_override("font_color", Stile.INCHIOSTRO)
		cb.toggled.connect(func(b):
			set_meta("navi_toccate", true)
			if b and not navi_tieni.has(i):
				navi_tieni.append(i)
			elif not b:
				navi_tieni.erase(i))
		azione_box.add_child(cb)
	if not navi_nuove.is_empty():
		azione_box.add_child(Stile.etichetta("Navi nuove: %d" % navi_nuove.size(), 22, Stile.grassetto()))
		azione_box.add_child(Stile.bottone("Togli le navi nuove", func():
			navi_nuove = []
			aggiorna()))
	azione_box.add_child(Stile.bottone("Conferma le navi", func():
		if has_meta("navi_toccate"):
			remove_meta("navi_toccate")
		_invia(g, {"k": "navi", "tieni": navi_tieni, "nuove": navi_nuove}), 24))

# =====================================================================================
# MAPPA: EVIDENZIAZIONI E TOCCHI
# =====================================================================================

func _evidenzia() -> void:
	var d := {}
	var g := io_attivo()
	var at := m.attesa()
	if g >= 0 and not at.is_empty():
		match at["tipo"]:
			"partenza":
				for a in at["aree"]:
					d[int(a)] = Color(0.3, 0.9, 0.3, 0.45)
			"movimento":
				if sel_area > 0:
					var dest := m.destinazioni(g, sel_area)
					for a in dest:
						var mo: String = dest[a]
						d[int(a)] = Color(0.25, 0.85, 0.3, 0.42) if mo == "terra" else (Color(0.2, 0.7, 1.0, 0.42) if mo == "mare" else Color(1.0, 0.85, 0.2, 0.42))
				elif sel_nave >= 0:
					var dist := m.distanze_mare(g, int(m.s["navi"][sel_nave]["n"]), m.nave_restante(sel_nave))
					for nodo in dist:
						var a := int(Dati.acque[int(nodo)]["area"])
						if Dati.aree[a]["tipo"] != "mare":
							d[a] = Color(0.2, 0.7, 1.0, 0.42)
				else:
					for a in m.aree_di(g):
						if m.libere(a, g) > 0:
							d[a] = Color(1.0, 0.95, 0.6, 0.25)
			"citta":
				for a in m.costruibili(g):
					d[int(a)] = Color(1.0, 0.8, 0.15, 0.5)
			"navi":
				for a in m.aree_navali(g):
					d[int(a)] = Color(0.2, 0.6, 1.0, 0.35)
				for a in navi_nuove:
					d[int(a)] = Color(0.1, 0.4, 1.0, 0.6)
			"monoteismo":
				for a in at["aree"]:
					d[int(a)] = Color(0.6, 0.2, 0.8, 0.5)
	mappa.nave_scelta = sel_nave
	mappa.evidenzia(d, sel_area)

func _area_toccata(a: int) -> void:
	var g := io_attivo()
	if g < 0:
		_info_area(a)
		return
	var at := m.attesa()
	match at["tipo"]:
		"partenza":
			if at["aree"].has(a):
				_invia(g, {"k": "partenza", "area": a})
		"movimento":
			if sel_nave >= 0:
				var dist := m.distanze_mare(g, int(m.s["navi"][sel_nave]["n"]), m.nave_restante(sel_nave))
				for nodo in Dati.aree[a]["acqua"]:
					if dist.has(int(nodo)):
						_salva_annulla()
						var err: String = ctl.invia(g, {"k": "mossa", "nave": sel_nave, "nodo": int(nodo)})
						if err != "":
							annulla.pop_back()
							avviso(err)
						break
				sel_nave = -1
				aggiorna()
				return
			if sel_area > 0 and a != sel_area:
				var dest := m.destinazioni(g, sel_area)
				if dest.has(a):
					_salva_annulla()
					var err: String = ctl.invia(g, {"k": "mossa", "da": sel_area, "a": a, "n": sel_n})
					if err != "":
						annulla.pop_back()
						avviso(err)
					sel_area = -1 if m.libere(sel_area, g) <= 0 else sel_area
					aggiorna()
					return
			if m.libere(a, g) > 0:
				sel_area = a if sel_area != a else -1
				sel_n = m.libere(a, g)
				var lim := m.limite(a, g)
				if m.pedine(a, g) > lim:
					sel_n = mini(sel_n, m.pedine(a, g) - lim)
				else:
					sel_n = 1
				aggiorna()
			else:
				_info_area(a)
		"citta":
			if m.costruibili(g).has(a):
				_salva_annulla()
				var err: String = ctl.invia(g, {"k": "costruisci", "area": a})
				if err != "":
					annulla.pop_back()
					avviso(err)
			else:
				_info_area(a)
		"navi":
			if m.aree_navali(g).has(a):
				if navi_nuove.has(a):
					navi_nuove.erase(a)
				elif navi_nuove.size() + navi_tieni.size() < 4:
					navi_nuove.append(a)
				aggiorna()
		"monoteismo":
			if at["aree"].has(a):
				_invia(g, {"k": "scelta", "area": a})
		_:
			_info_area(a)

func _salva_annulla() -> void:
	if ctl.modo != "ospite":
		annulla.append(m.s.duplicate(true))

func _nave_toccata(i: int) -> void:
	var g := io_attivo()
	var at := m.attesa()
	if g < 0 or at.is_empty() or at["tipo"] != "movimento":
		return
	if int(m.s["navi"][i]["g"]) != g:
		return
	sel_nave = i if sel_nave != i else -1
	sel_area = -1
	aggiorna()

func _info_area(a: int) -> void:
	var ar: Dictionary = Dati.aree[a]
	var t := "[b]Area %d[/b] · limite %d" % [a, ar["pop"]]
	if m.sito(a) != "":
		t += " · sito città" + (" (pianura alluvionale)" if m.sito(a) == "bianco" else "")
	elif ar.get("sito", "") != "":
		t += " · sito non valido in 2 giocatori"
	if ar.get("pianura", 0) > 0:
		t += " · pianura alluvionale"
	if ar.has("vulcani"):
		t += " · vulcano"
	if ar["isola"]:
		t += " · isola"
	var c := m.citta(a)
	if c >= 0:
		t += "\nCittà di %s" % m.nome(c)
	for g in m.occupanti(a):
		t += "\n%s: %d pedine" % [m.nome(g), m.pedine(a, g)]
	avviso(t, 3.5)

# =====================================================================================
# MANO
# =====================================================================================

func _mano() -> void:
	for c in mano_box.get_children():
		c.queue_free()
	var g := io_attivo()
	if g < 0 and ctl.io.size() == 1:
		g = ctl.io[0]
	if g < 0 or (ctl.io.size() > 1 and _visto_privato != g):
		return
	var mano: Array = m.s["g"][g]["mano"]
	var bt := Stile.bottone("Le mie carte (%d)" % mano.size() if not _mostra_mano else "Nascondi le carte", func():
		_mostra_mano = not _mostra_mano
		_mano(), 18)
	bt.position = Vector2(12, mano_box.size.y - 58)
	mano_box.add_child(bt)
	if not _mostra_mano or mano.is_empty():
		return
	var ch := minf(260.0, mano_box.size.y * 0.32)
	var cw := ch * 0.65
	var passo := minf(cw + 8.0, (mano_box.size.x - 40.0 - cw) / maxf(1.0, mano.size() - 1))
	var x0 := (mano_box.size.x - (passo * (mano.size() - 1) + cw)) / 2.0
	for i in mano.size():
		var c: String = mano[i]
		var tr := TextureRect.new()
		tr.texture = Stile.tex(Dati.img_carta(c))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		tr.position = Vector2(x0 + passo * i, mano_box.size.y - ch - 70)
		tr.size = Vector2(cw, ch)
		tr.tooltip_text = Dati.nome_carta(c)
		mano_box.add_child(tr)

# =====================================================================================
# FINESTRE
# =====================================================================================

func _chiudi_finestra() -> void:
	if finestra != null:
		finestra.queue_free()
		finestra = null

func _apri_finestra(titolo: String, larghezza := 0.8, altezza := 0.85, resta := false) -> VBoxContainer:
	_chiudi_finestra()
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.5)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	finestra = velo
	if resta:
		velo.set_meta("resta", true)
	var p := PanelContainer.new()
	var w := size.x * larghezza
	var h := size.y * altezza
	p.position = (size - Vector2(w, h)) / 2.0
	p.size = Vector2(w, h)
	velo.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var testa := HBoxContainer.new()
	v.add_child(testa)
	var t := Stile.titolo(titolo, 32)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	testa.add_child(t)
	testa.add_child(Stile.bottone("Chiudi", _chiudi_finestra))
	return v

func avviso(t: String, durata := 2.6) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Stile.riquadro(Color("#f6e9c8"), Color("#5a3a20"), 2, 8))
	var r := Stile.ricco(t, 22)
	r.custom_minimum_size = Vector2(minf(700, mappa.size.x - 40), 0)
	p.add_child(r)
	p.position = mappa.position + Vector2(20, 20 + 70 * _avvisi.size())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	_avvisi.append(p)
	var tw := create_tween()
	tw.tween_interval(durata)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		_avvisi.erase(p)
		p.queue_free())

func _riga_h(v: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	return h

func _img(p: String, dim: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = Stile.tex(p)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = dim
	return tr

# ------------------------------------------------------------------ commercio
func _finestra_commercio(g: int) -> void:
	var v := _apri_finestra("Il banco del commercio", 0.92, 0.92, true)
	var mano: Array = m.s["g"][g]["mano"]
	sel_carte = sel_carte.filter(func(c): return mano.has(c))
	dich = dich.filter(func(c): return sel_carte.has(c))
	# 1. proposte ricevute
	var ricevute: Array = []
	for p in m.s["comm"]["proposte"]:
		if p["stato"] == "aperta" and int(p["a"]) == g:
			ricevute.append(p)
	if not ricevute.is_empty():
		v.add_child(Stile.etichetta("Proposte per te", 26, Stile.titoli_leggeri(), Stile.ROSSO))
		for p in ricevute:
			var h := _riga_h(v)
			var testo := "[b]%s[/b] ti offre %d carte, fra cui [b]%s[/b] e [b]%s[/b]; chiede %d carte, fra cui [b]%s[/b] e [b]%s[/b]." % [
				m.nome(int(p["da"])), p["dare"].size(), Dati.merci[p["dich"][0]]["nome"], Dati.merci[p["dich"][1]]["nome"],
				p["chiedi_n"], Dati.merci[p["chiedi"][0]]["nome"], Dati.merci[p["chiedi"][1]]["nome"]]
			var r := Stile.ricco(testo, 22)
			r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(r)
			var date := IA.carte_da_dare(m, g, p)
			var ok := date.size() == int(p["chiedi_n"])
			for t in p["chiedi"]:
				if not date.any(func(c): return Dati.tipo_carta(c) == t):
					ok = false
			var b := Stile.bottone("Accetta", func():
				_invia(g, {"k": "rispondi", "id": p["id"], "accetta": true, "carte": date})
				_finestra_commercio(g))
			b.disabled = not ok
			b.tooltip_text = "Darai: " + ", ".join(date.map(func(c): return Dati.nome_carta(c)))
			h.add_child(b)
			h.add_child(Stile.bottone("Rifiuta", func():
				_invia(g, {"k": "rispondi", "id": p["id"], "accetta": false})
				_finestra_commercio(g)))
			if ok:
				v.add_child(Stile.ricco("[i]Se accetti darai: %s[/i]" % ", ".join(date.map(func(c): return Dati.nome_carta(c))), 19))
			else:
				v.add_child(Stile.ricco("[i]Non hai le due carte che chiede.[/i]", 19))
	# 2. la mano: tocca per scegliere le carte da dare; tocca di nuovo per dichiararla
	v.add_child(Stile.etichetta("La tua mano: tocca le carte da offrire (almeno 3) e segna le due dichiarate", 22, Stile.grassetto()))
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 6)
	v.add_child(fila)
	var ch := clampf(size.y * 0.2, 150, 230)
	for c in mano:
		var box := VBoxContainer.new()
		fila.add_child(box)
		var tr := _img(Dati.img_carta(c), Vector2(ch * 0.65, ch))
		var scelta := sel_carte.has(c)
		if scelta:
			tr.modulate = Color(1, 1, 0.75)
		tr.mouse_filter = Control.MOUSE_FILTER_STOP
		var scambiabile := m.scambiabile(c)
		if not scambiabile:
			tr.modulate = Color(0.55, 0.5, 0.5)
		tr.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				if not scambiabile:
					avviso("Questa calamità non si può scambiare.")
					return
				if sel_carte.has(c):
					sel_carte.erase(c)
					dich.erase(c)
				else:
					sel_carte.append(c)
				_finestra_commercio(g))
		box.add_child(tr)
		if scelta:
			var cb := CheckBox.new()
			cb.text = "dichiarata"
			cb.disabled = Dati.e_calamita(c)
			cb.button_pressed = dich.has(c)
			cb.add_theme_color_override("font_color", Stile.INCHIOSTRO)
			cb.toggled.connect(func(b):
				if b and not dich.has(c):
					dich.append(c)
					if dich.size() > 2:
						dich.pop_front()
				elif not b:
					dich.erase(c)
				_finestra_commercio(g))
			box.add_child(cb)
	# 3. a chi e che cosa chiedere
	var h2 := _riga_h(v)
	h2.add_child(Stile.etichetta("Con chi:", 22, Stile.grassetto()))
	for x in m.s["comm"]["chi"]:
		if int(x) == g or m.s["comm"]["finito"].has(x):
			continue
		var b := Stile.bottone(m.nome(int(x)), func():
			partner = int(x)
			_finestra_commercio(g), 18)
		if partner == int(x):
			b.add_theme_color_override("font_color", Color("#ffd75a"))
			b.text = "» " + b.text
		h2.add_child(b)
		var cerca: Array = m.s["comm"].get("desideri", {}).get(str(x), [])
		if not cerca.is_empty():
			var testo := "cerca %s" % ", ".join(cerca.map(func(t): return Dati.merci[t]["nome"]))
			var offre: Array = m.s["comm"].get("offerte", {}).get(str(x), [])
			if not offre.is_empty():
				testo += "; offre %s" % ", ".join(offre.map(func(t): return Dati.merci[t]["nome"]))
			h2.add_child(Stile.etichetta("(%s)" % testo, 17, Stile.corsivo()))
	var h3 := _riga_h(v)
	h3.add_child(Stile.etichetta("Chiedi:", 22, Stile.grassetto()))
	var tipi: Array = Dati.merci.keys()
	tipi.sort_custom(func(a, b): return int(Dati.merci[a]["valore"]) < int(Dati.merci[b]["valore"]))
	var flusso := HFlowContainer.new()
	flusso.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h3.add_child(flusso)
	for t in tipi:
		var b := Stile.bottone(Dati.merci[t]["nome"], func():
			if chiedi_tipi.size() >= 2:
				chiedi_tipi.pop_front()
			chiedi_tipi.append(t)
			_finestra_commercio(g), 16)
		b.custom_minimum_size = Vector2(0, 38)
		var n := chiedi_tipi.count(t)
		if n > 0:
			b.text = ("%d× " % n if n > 1 else "» ") + b.text
			b.add_theme_color_override("font_color", Color("#ffd75a"))
		flusso.add_child(b)
	var h4 := _riga_h(v)
	h4.add_child(Stile.etichetta("Carte chieste in tutto: %d" % chiedi_n, 22))
	h4.add_child(Stile.bottone(" − ", func():
		chiedi_n = maxi(3, chiedi_n - 1)
		_finestra_commercio(g)))
	h4.add_child(Stile.bottone(" + ", func():
		chiedi_n = mini(8, chiedi_n + 1)
		_finestra_commercio(g)))
	var pronto := partner >= 0 and sel_carte.size() >= 3 and dich.size() == 2 and chiedi_tipi.size() == 2
	var prop := Stile.bottone("Proponi lo scambio", func():
		var err: String = ctl.invia(g, {"k": "proponi", "a": partner, "dare": sel_carte.duplicate(), "dich": dich.map(func(c): return Dati.tipo_carta(c)), "chiedi_n": chiedi_n, "chiedi": chiedi_tipi.duplicate()})
		if err != "":
			avviso(err)
		else:
			avviso("Proposta inviata a %s." % m.nome(partner))
			sel_carte = []
			dich = []
		_finestra_commercio(g), 24)
	prop.disabled = not pronto
	h4.add_child(prop)
	# 4. le mie proposte in sospeso
	for p in m.s["comm"]["proposte"]:
		if int(p["da"]) == g and p["stato"] in ["aperta", "fatta", "rifiutata"]:
			var st: String = {"aperta": "in attesa", "fatta": "ACCETTATA", "rifiutata": "rifiutata"}[p["stato"]]
			var hh := _riga_h(v)
			hh.add_child(Stile.ricco("A %s: %d carte per %d — [b]%s[/b]" % [m.nome(int(p["a"])), p["dare"].size(), p["chiedi_n"], st], 20))
			if p["stato"] == "aperta":
				hh.add_child(Stile.bottone("Ritira", func():
					_invia(g, {"k": "ritira", "id": p["id"]})
					_finestra_commercio(g), 16))
	v.add_child(Stile.bottone("Ho finito di commerciare", func():
		_chiudi_finestra()
		_invia(g, {"k": "fine_commercio"}), 24))

# ------------------------------------------------------------------ acquisto delle carte Civiltà
func _finestra_acquisto(g: int) -> void:
	var v := _apri_finestra("Carte Civiltà: che cosa compri?", 0.94, 0.94, true)
	var tes := int(m.s["g"][g]["tesoro"])
	var pag := m.pagamento(g, sel_civ)
	var testo := "Tesoro: [b]%d[/b] · valore delle merci: [b]%d[/b]" % [tes, m.valore_mano(g)]
	if not sel_civ.is_empty():
		if pag["ok"]:
			testo += "\nCosto %d: paghi con %s%s." % [pag["dovuto"], ", ".join(pag["carte"].map(func(c): return Dati.nome_carta(c))) if not pag["carte"].is_empty() else "nessuna carta", (" e %d dal Tesoro" % pag["tesoro"]) if int(pag["tesoro"]) > 0 else ""]
			if int(pag["avanzo"]) > 0:
				testo += " [color=#8c1c13]Avanzo perso: %d.[/color]" % pag["avanzo"]
		else:
			testo += "\n[color=#8c1c13]Non basta: servono %d punti.[/color]" % pag["dovuto"]
	v.add_child(Stile.ricco(testo, 22))
	var griglia := GridContainer.new()
	griglia.columns = 12
	griglia.add_theme_constant_override("h_separation", 6)
	griglia.add_theme_constant_override("v_separation", 6)
	v.add_child(griglia)
	var cw := minf((size.x * 0.94 - 120) / 12.0, (size.y * 0.94 - 260) / 2.0 / 2.3)
	cw = clampf(cw, 80, 190)
	for c in Dati.ordine_civ:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		griglia.add_child(box)
		var tr := _img("res://assets/img/carte/civilta/%s.webp" % c, Vector2(cw, cw * 2.19))
		tr.mouse_filter = Control.MOUSE_FILTER_STOP
		var posseduta := m.ha(g, c)
		var ok := m.acquistabile(g, c)
		if posseduta:
			tr.modulate = Color(0.55, 0.75, 0.55)
		elif not ok:
			tr.modulate = Color(0.5, 0.45, 0.42)
		elif sel_civ.has(c):
			tr.modulate = Color(1, 1, 0.7)
		tr.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				if not ok:
					var pre = Dati.civ[c]["pre"]
					avviso("La hai già." if posseduta else ("Serve prima %s." % Dati.civ[pre]["nome"] if pre != null and pre != "" else "Non disponibile."))
					return
				if sel_civ.has(c):
					sel_civ.erase(c)
				else:
					sel_civ.append(c)
				_finestra_acquisto(g))
		box.add_child(tr)
		var et := "posseduta" if posseduta else "costo %d" % m.costo_netto(g, c)
		if sel_civ.has(c):
			et = "» " + et
		var alla_portata: bool = posseduta or (ok and m.pagamento(g, [c]).get("ok", false))
		var l := Stile.etichetta(et, 17, Stile.grassetto(), Stile.INCHIOSTRO if alla_portata else Color("#8c1c13"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	var h := _riga_h(v)
	h.add_child(Stile.bottone("Non compro niente", func():
		_chiudi_finestra()
		_invia(g, {"k": "compra", "carte": []}), 22))
	var b := Stile.bottone("Compra le carte scelte", func():
		_chiudi_finestra()
		_invia(g, {"k": "compra", "carte": sel_civ.duplicate()}), 24)
	b.disabled = sel_civ.is_empty() or not pag.get("ok", false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(b)
	if ctl.scelte["aiuti"]:
		var sug := IA.scegli_civilta(m, g, 2)
		if not sug.is_empty():
			h.add_child(Stile.bottone("Consiglio", func():
				sel_civ = sug.duplicate()
				_finestra_acquisto(g), 18))

# ------------------------------------------------------------------ vittime delle calamità
func _finestra_ripartisci(g: int) -> void:
	var at := m.attesa()
	var v := _apri_finestra(Dati.calamita[at["cal"]]["nome"], 0.6, 0.7, true)
	var unita := "punti unità" if at["unita"] == "punti" else "città"
	v.add_child(Stile.ricco("Devi assegnare [b]%d %s[/b] agli altri giocatori (al massimo %d a testa). Le unità da togliere le sceglie ciascuno di loro." % [at["totale"], unita, at["max"]], 22))
	var tot := 0
	for k in _ripart:
		tot += int(_ripart[k])
	for x in at["candidati"]:
		var h := _riga_h(v)
		h.add_child(_img("res://assets/img/pedine/%s_pedina.webp" % m.naz(int(x)), Vector2(40, 40)))
		var l := Stile.etichetta("%s: %d" % [m.nome(int(x)), int(_ripart.get(int(x), 0))], 24)
		l.custom_minimum_size = Vector2(320, 0)
		h.add_child(l)
		h.add_child(Stile.bottone(" − ", func():
			_ripart[int(x)] = maxi(0, int(_ripart.get(int(x), 0)) - 1)
			_finestra_ripartisci(g)))
		h.add_child(Stile.bottone(" + ", func():
			if tot < int(at["totale"]):
				_ripart[int(x)] = mini(int(at["max"]), int(_ripart.get(int(x), 0)) + 1)
			_finestra_ripartisci(g)))
	v.add_child(Stile.etichetta("Assegnati %d su %d" % [tot, at["totale"]], 24, Stile.grassetto()))
	var b := Stile.bottone("Conferma", func():
		var r := {}
		for k in _ripart:
			r[str(k)] = int(_ripart[k])
		_chiudi_finestra()
		_invia(g, {"k": "scelta", "rip": r}), 24)
	b.disabled = tot != int(at["totale"])
	v.add_child(b)

# ------------------------------------------------------------------ tabella AST, catalogo, giocatore, diario
func _finestra_ast() -> void:
	var v := _apri_finestra("Tabella di avanzamento (AST)", 0.9, 0.92)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(area)
	var tr := TextureRect.new()
	tr.texture = Stile.tex("res://assets/img/ast.webp")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	area.add_child(tr)
	var segni := Control.new()
	segni.set_anchors_preset(Control.PRESET_FULL_RECT)
	segni.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(segni)
	segni.draw.connect(func():
		var dim := segni.size
		var tw := 3254.0
		var th := 2134.0
		var sc := minf(dim.x / tw, dim.y / th)
		var off := (dim - Vector2(tw, th) * sc) / 2.0
		var s2 := tw / 1400.0
		for g in m.np():
			var naz: String = m.naz(g)
			var riga := int(Dati.naz_idx[naz])
			var pos := int(m.s["g"][g]["ast"])
			var x := (353.0 + 60.1 * pos) * s2 if pos > 0 else 353.0 * s2
			var y := (268.0 + 60.0 * riga) * s2
			var p := off + Vector2(x, y) * sc
			var t := Stile.tex("res://assets/img/pedine/%s_segnalino.webp" % naz)
			var d := 52.0 * sc * s2
			segni.draw_texture_rect(t, Rect2(p - Vector2(d, d) / 2.0, Vector2(d, d)), false))
	v.add_child(Stile.ricco("Epoche: pietra (nessun requisito), bronzo antico (2 città), bronzo tardo (3 città e carte di 3 gruppi), ferro antico (4 città, 9 carte di tutti e 5 i gruppi), ferro tardo (5 città e i punti in carte Civiltà scritti nella casella). Senza città si arretra.", 20))

func _finestra_catalogo() -> void:
	var v := _apri_finestra("Le 24 carte Civiltà", 0.94, 0.94)
	var g := io_attivo()
	if g < 0 and not ctl.io.is_empty():
		g = ctl.io[0]
	var griglia := GridContainer.new()
	griglia.columns = 12
	v.add_child(griglia)
	var cw := clampf((size.x * 0.94 - 120) / 12.0, 90, 150)
	for c in Dati.ordine_civ:
		var box := VBoxContainer.new()
		griglia.add_child(box)
		var tr := _img("res://assets/img/carte/civilta/%s.webp" % c, Vector2(cw, cw * 2.19))
		tr.mouse_filter = Control.MOUSE_FILTER_STOP
		tr.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
				_lente_civ(c))
		box.add_child(tr)
		if g >= 0:
			var l := Stile.etichetta("posseduta" if m.ha(g, c) else "costo %d" % m.costo_netto(g, c), 17, Stile.grassetto())
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(l)
	v.add_child(Stile.ricco("[i]Tocca una carta per ingrandirla e leggere i crediti.[/i]", 19))

func _lente_civ(c: String) -> void:
	var v := _apri_finestra(Dati.civ[c]["nome"], 0.7, 0.9)
	var h := _riga_h(v)
	h.add_child(_img("res://assets/img/carte/civilta/%s.webp" % c, Vector2(340, 745)))
	var cd: Dictionary = Dati.civ[c]
	var t := "[b]Costo:[/b] %d\n[b]Gruppi:[/b] %s\n" % [cd["costo"], ", ".join(cd["gruppi"].map(func(x): return Dati.mappa.get("gruppi", {}).get(x, {"A": "Arti", "C": "Artigianato", "S": "Scienze", "V": "Civica", "R": "Religione"}[x])))]
	if cd["pre"] != null and cd["pre"] != "":
		t += "[b]Serve prima:[/b] %s\n" % Dati.civ[cd["pre"]]["nome"]
	t += "\n%s\n\n[b]Crediti verso altre carte:[/b]\n" % cd["effetto"]
	var cr: Dictionary = cd["crediti"]
	var ks: Array = cr.keys()
	ks.sort_custom(func(a, b): return int(cr[a]) > int(cr[b]))
	for k in ks:
		t += "%s +%d\n" % [Dati.civ[k]["nome"], cr[k]]
	var r := Stile.ricco(t, 22)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(r)

func _finestra_giocatore(g: int) -> void:
	var gi: Dictionary = m.s["g"][g]
	var v := _apri_finestra("%s · %s" % [gi["nome"], Dati.nome_naz(gi["naz"])], 0.85, 0.9)
	var h := _riga_h(v)
	var tr := _img("res://assets/img/plance/%s.webp" % gi["naz"], Vector2(620, 395))
	h.add_child(tr)
	var p := m.punteggio(g)
	var info := "[b]Punti ora:[/b] %d (carte Civiltà %d, merci %d, Tesoro %d, AST %d, città %d)\n" % [p["tot"], p["civ"], p["merci"], p["tesoro"], p["ast"], p["citta"]]
	info += "[b]Tesoro:[/b] %d · [b]Riserva:[/b] %d pedine, %d città · [b]Navi:[/b] %d\n" % [gi["tesoro"], gi["riserva"], gi["citta_r"], m.navi_di(g).size()]
	info += "[b]Carte commercio in mano:[/b] %d (segrete)\n" % gi["mano"].size()
	var prossima := int(gi["ast"]) + 1
	if prossima <= 16:
		var r := m.requisiti(g, prossima)
		info += "[b]Prossima casella AST:[/b] %s, servono %d città%s%s" % [Dati.epoche[int(r["e"])], r["citta"], (", %d gruppi" % r["gruppi"]) if r.has("gruppi") else "", (", %d punti Civiltà" % r["punti"]) if int(r["punti"]) > 0 else ""]
	var ri := Stile.ricco(info, 21)
	ri.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ri)
	v.add_child(Stile.etichetta("Carte Civiltà", 24, Stile.titoli_leggeri()))
	var fila := HFlowContainer.new()
	v.add_child(fila)
	for c in gi["civ"]:
		var t := _img("res://assets/img/carte/civilta/%s.webp" % c, Vector2(100, 219))
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
				_lente_civ(c))
		fila.add_child(t)
	if gi["civ"].is_empty():
		v.add_child(Stile.etichetta("Nessuna, per ora.", 20, Stile.corsivo()))

func _finestra_diario() -> void:
	var v := _apri_finestra("Diario della partita", 0.7, 0.9)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.scroll_following = true
	r.add_theme_font_size_override("normal_font_size", 21)
	var righe: Array = []
	var lg: Array = m.s["log"]
	for i in range(maxi(0, lg.size() - 400), lg.size()):
		righe.append(_riga_diario(lg[i]))
	r.text = "\n".join(righe)
	v.add_child(r)

func _finestra_menu() -> void:
	var v := _apri_finestra("Menu", 0.42, 0.75)
	v.add_child(Stile.ricco("Codice della partita: [b]%s[/b]\n[i]Serve per riprenderla da un altro dispositivo.[/i]" % ctl.codice_partita, 22))
	v.add_child(Stile.bottone("Torna al gioco", _chiudi_finestra, 24))
	if ctl.modo == "locale" or ctl.modo == "tutorial":
		v.add_child(Stile.bottone("Apri una stanza per i telefoni", func():
			_chiudi_finestra()
			_apri_stanza_in_partita(), 22))
	if ctl.modo == "tv":
		v.add_child(Stile.bottone("Mostra il QR code della stanza", func(): _finestra_qr(), 22))
	v.add_child(Stile.bottone("Scarica il LOG della partita", ctl.scarica_log, 22))
	v.add_child(Stile.bottone("Schermo intero", ctl.rete.schermo_intero, 22))
	var r := OptionButton.new()
	for x in ["lento", "normale", "veloce"]:
		r.add_item("IA: ritmo " + x)
	r.select(["lento", "normale", "veloce"].find(ctl.scelte["ritmo"]))
	r.item_selected.connect(func(i): ctl.scelte["ritmo"] = ["lento", "normale", "veloce"][i])
	v.add_child(r)
	v.add_child(Stile.bottone("Nuova partita con gli stessi posti", func():
		_chiudi_finestra()
		ctl.nuova_partita_stessi_posti(), 22))
	v.add_child(Stile.bottone("Esci al menu principale", ctl.esci_al_menu, 22))

func _apri_stanza_in_partita() -> void:
	ctl.modo = "tv"
	ctl.rete.avvia(ctl.rete.codice)
	avviso("Apro la stanza: i giocatori umani potranno entrare dal telefono.")
	_finestra_qr()

func _finestra_qr() -> void:
	var v := _apri_finestra("Entra con il telefono", 0.5, 0.8)
	if ctl.rete.codice == "":
		v.add_child(Stile.etichetta("Sto aprendo la stanza..." if ctl.rete.web else "La stanza funziona nella versione web.", 24))
		return
	var qr := QR.new()
	qr.dati = ctl.rete.qr(ctl.rete.url)
	qr.custom_minimum_size = Vector2(380, 380)
	v.add_child(qr)
	v.add_child(Stile.titolo("Stanza %s" % ctl.rete.codice, 36, Stile.ROSSO))
	v.add_child(Stile.ricco("Ogni persona inquadra il codice e sceglie la sua nazione dal telefono.", 22))

# ------------------------------------------------------------------ fine partita e replay
func _finestra_fine() -> void:
	var v := _apri_finestra("Fine della partita", 0.7, 0.9, true)
	finestra.set_meta("fine", true)
	var pt: Array = m.s.get("punteggi", [])
	if pt.is_empty():
		return
	v.add_child(Stile.titolo("Vince %s!" % m.nome(int(pt[0]["g"])), 40, Stile.ROSSO))
	for p in pt:
		var h := _riga_h(v)
		h.add_child(_img("res://assets/img/pedine/%s_pedina.webp" % m.naz(int(p["g"])), Vector2(44, 44)))
		h.add_child(Stile.ricco("[b]%s[/b] — %d punti: carte Civiltà %d, merci %d, Tesoro %d, AST %d, città %d" % [m.nome(int(p["g"])), p["tot"], p["civ"], p["merci"], p["tesoro"], p["ast"], p["citta"]], 22))
	var h2 := _riga_h(v)
	h2.add_child(Stile.bottone("Rivedi la partita", func():
		_chiudi_finestra()
		_avvia_replay(), 24))
	h2.add_child(Stile.bottone("Scarica il LOG", ctl.scarica_log, 22))
	h2.add_child(Stile.bottone("Nuova partita", ctl.nuova_partita_stessi_posti, 22))
	h2.add_child(Stile.bottone("Menu", ctl.esci_al_menu, 22))

func _avvia_replay() -> void:
	if m.s["storia"].is_empty():
		return
	_replay = true
	_replay_i = 0.0
	avviso("Replay della partita: tocca la mappa per fermarlo.", 3.0)
	mappa.area_toccata.connect(_ferma_replay, CONNECT_ONE_SHOT)

func _ferma_replay(_a: int = 0) -> void:
	_replay = false
	mappa.replay_stato = {}
	mappa.sopra.queue_redraw()
	turno_lbl.text = "Turno %d" % m.s["turno"]

func _avanza_replay(dt: float) -> void:
	var st: Array = m.s["storia"]
	_replay_i += dt * 2.2
	var i := int(_replay_i)
	if i >= st.size():
		_ferma_replay()
		return
	var fotogramma: Dictionary = st[i]
	var aree: Array = []
	var np := m.np()
	for a in Dati.aree.size():
		var p: Array = []
		p.resize(np + 1)
		p.fill(0)
		aree.append({"p": p, "c": -1})
	for x in fotogramma["a"]:
		aree[int(x[0])] = {"p": x[1], "c": int(x[2])}
	var navi: Array = []
	for n in fotogramma["n"]:
		navi.append({"g": int(n[0]), "n": int(n[1])})
	mappa.replay_stato = {"aree": aree, "navi": navi}
	turno_lbl.text = "Turno %d" % fotogramma["t"]
	mappa.sopra.queue_redraw()

# =====================================================================================
# EVENTI DEL MOTORE (ANIMAZIONI)
# =====================================================================================

func eventi(lista: Array) -> void:
	for e in lista:
		match e.get("e"):
			"marcia":
				mappa.anima_marcia(int(e["da"]), int(e["a"]), m.naz(int(e["g"])), int(e["n"]))
			"nave":
				mappa.anima_marcia(int(e["da"]), int(e["a"]), m.naz(int(e["g"])), int(e["n"]), true)
			"battaglia":
				mappa.lampo(int(e["a"]), Color(0.9, 0.15, 0.1))
			"citta_nuova":
				mappa.lampo(int(e["a"]), Color(1.0, 0.85, 0.2), 1.5)
			"distruggi", "riduci":
				mappa.lampo(int(e["a"]), Color(0.3, 0.2, 0.15))
			"pirati", "barbari":
				mappa.lampo(int(e["a"]), Color(0.1, 0.05, 0.05), 2.0)
			"calamita":
				_mostra_banner_calamita(str(e["t"]), int(e["g"]))
				if guida != null:
					guida.evento_calamita()
			"civ":
				if not ctl.io.has(int(e["g"])) and ctl.io.size() <= 1:
					pass

func _mostra_banner_calamita(t: String, g: int) -> void:
	if banner != null:
		banner.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Stile.riquadro(Color("#2a0d08"), Color("#c9a227"), 3, 10))
	var h := HBoxContainer.new()
	p.add_child(h)
	h.add_child(_img("res://assets/img/carte/calamita/%s.webp" % t, Vector2(150, 232)))
	var v := VBoxContainer.new()
	h.add_child(v)
	v.add_child(Stile.titolo(Dati.calamita[t]["nome"], 36, Color("#f6d98a")))
	v.add_child(Stile.etichetta("colpisce %s" % m.nome(g), 26, Stile.corsivo(), Color("#f3e3bd")))
	var r := Stile.ricco("[color=#f3e3bd]%s[/color]" % Dati.calamita[t]["effetto"], 20)
	r.custom_minimum_size = Vector2(560, 0)
	v.add_child(r)
	p.position = mappa.position + Vector2(maxf(20.0, (mappa.size.x - 760) / 2.0), 30)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_banner_t = 0.01)
	add_child(p)
	banner = p
	_banner_t = 3.2 if ctl.ritmo() > 0.3 else 1.5
