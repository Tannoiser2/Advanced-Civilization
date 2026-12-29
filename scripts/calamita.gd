class_name Calamita
extends RefCounted
## Fase 11: le calamità, in ordine di livello, e poi le conversioni del Monoteismo.
## Le scelte delle vittime principali umane (chi colpire) arrivano come azioni "scelta";
## quali unità perdere lo decide il gioco, togliendo prima quello che fa meno danno.

static func fase(m: Motore) -> void:
	var s := m.s
	if int(s["sub"]) == 0:
		_prepara(m)
		s["sub"] = 1
	if int(s["sub"]) == 1:
		var coda: Array = s["cal"]["coda"]
		while int(s["cal"]["i"]) < coda.size():
			var e: Dictionary = coda[s["cal"]["i"]]
			if not _risolvi(m, e):
				return  # in attesa di una scelta
			s["cal"]["i"] = int(s["cal"]["i"]) + 1
		m.togli_eccedenze_barbari()
		m.controlla_sostegno()
		s["sub"] = 2
		s["ordine"] = m.ordine_ast()
		s["cur"] = 0
	if int(s["sub"]) == 2:
		var o: Array = s["ordine"]
		while int(s["cur"]) < o.size():
			var g: int = o[s["cur"]]
			if m.ha(g, "monoteismo"):
				var bersagli := bersagli_monoteismo(m, g)
				if not bersagli.is_empty():
					m._chiedi({"tipo": "monoteismo", "g": g, "aree": bersagli})
					return
			s["cur"] = int(s["cur"]) + 1
		m._istantanea("calamita")
		m._vai("civilta")

static func _prepara(m: Motore) -> void:
	var s := m.s
	var coda: Array = []
	if not s.has("scarti"):
		s["scarti"] = []
	for g in m.np():
		var mie: Array = []
		for c in s["g"][g]["mano"].duplicate():
			if Dati.e_calamita(c):
				s["g"][g]["mano"].erase(c)
				s["scarti"].append(c)
				mie.append(c)
		if mie.size() > 2:
			m._mescola(mie)
			m._log(g, "%s ha più di due calamità: ne subisce due estratte a caso." % m.nome(g))
			mie = mie.slice(0, 2)
		for c in mie:
			var t := Dati.tipo_carta(c)
			var da := int(s["dato_da"].get(c, -1))
			if da == g:
				da = -1
			coda.append({"t": t, "v": g, "da": da})
	coda.sort_custom(func(a, b): return Dati.ORDINE_CAL.find(a["t"]) < Dati.ORDINE_CAL.find(b["t"]))
	s["cal"] = {"coda": coda, "i": 0}
	if coda.is_empty():
		m._log(-1, "Nessuna calamità in questo turno.")
	for e in coda:
		var testo := "%s: colpisce %s" % [Dati.calamita[e["t"]]["nome"], m.nome(int(e["v"]))]
		if int(e["da"]) >= 0:
			testo += " (carta ricevuta da %s)" % m.nome(int(e["da"]))
		m._log(int(e["v"]), testo + ".", "calamita")

# =====================================================================================
# SCELTE
# =====================================================================================

static func azione(m: Motore, g: int, a: Dictionary) -> String:
	var at: Dictionary = m.s["attesa"]
	if at.get("tipo") == "monoteismo":
		var area := int(a.get("area", -1))
		if area >= 0 and not at["aree"].has(area):
			return "Quell'area non si può convertire."
		if area >= 0:
			converti(m, g, area)
		m.s["attesa"] = {}
		m.s["cur"] = int(m.s["cur"]) + 1
		return ""
	var e: Dictionary = m.s["cal"]["coda"][m.s["cal"]["i"]]
	if at.get("tipo") == "cal_ripartisci":
		var rip: Dictionary = a.get("rip", {})
		var tot := 0
		for k in rip:
			var n := int(rip[k])
			if n < 0 or n > int(at["max"]):
				return "Al massimo %d per giocatore." % at["max"]
			if n > 0 and not at["candidati"].has(int(k)):
				return "Non puoi colpire %s." % m.nome(int(k))
			tot += n
		if tot != int(at["totale"]) and tot != _massimo_ripartibile(at):
			return "Devi assegnare in tutto %d." % at["totale"]
		e["rip"] = rip
		m.s["attesa"] = {}
		return ""
	return "Scelta non attesa."

static func _massimo_ripartibile(at: Dictionary) -> int:
	return mini(int(at["totale"]), int(at["max"]) * at["candidati"].size())

## Chiede (o decide per la IA) come ripartire un danno fra gli altri giocatori. null = in attesa
static func ripartisci(m: Motore, e: Dictionary, totale: int, massimo: int, candidati: Array, unita: String) -> Variant:
	if e.has("rip"):
		var r := {}
		for k in e["rip"]:
			r[int(k)] = int(e["rip"][k])
		return r
	if candidati.is_empty() or totale <= 0:
		return {}
	var v := int(e["v"])
	var at := {"tipo": "cal_ripartisci", "g": v, "totale": mini(totale, massimo * candidati.size()), "max": massimo,
		"candidati": candidati, "unita": unita, "cal": e["t"]}
	if m.s["g"][v]["tipo"] != "ia":
		m._chiedi(at)
		return null
	# la IA colpisce prima chi è più avanti
	var l: Array = candidati.duplicate()
	l.sort_custom(func(a, b): return _forza(m, a) > _forza(m, b))
	var r := {}
	var resto := totale
	for g in l:
		if resto <= 0:
			break
		var n := mini(massimo, resto)
		r[g] = n
		resto -= n
	return r

static func _forza(m: Motore, g: int) -> int:
	return m.punti_civ(g) + int(m.s["g"][g]["ast"]) * 100 + m.n_citta(g) * 60 + m.pedine_tot(g) * 3

# =====================================================================================
# PERDITE
# =====================================================================================

## Toglie a g circa "punti" punti unità (città = 5, pedina = 1), in modo esatto se possibile.
## aree: se non vuoto, solo in quelle aree. epidemia: lascia una pedina per area e le città valgono 4.
static func perdi(m: Motore, g: int, punti: int, aree: Array = [], epidemia := false, solo_citta_rovinabili := []) -> int:
	if punti <= 0 or g < 0 or g >= m.np():
		return 0
	var tolti := 0
	var dove: Array = aree if not aree.is_empty() else m.s["in_gioco"]
	# Si tolgono pedine finché restano 2 pedine per città; arrivati a quel punto conviene cedere una città
	# (che vale 5 punti) invece di altre pedine: altrimenti le città cadrebbero comunque per mancanza di sostegno,
	# senza contare per la calamità.
	var sic := 0
	while tolti < punti and sic < 300:
		sic += 1
		var cit: Array = []
		for a in dove:
			if m.citta(a) == g and (solo_citta_rovinabili.is_empty() or solo_citta_rovinabili.has(a)):
				cit.append(a)
		var best := -1
		var bv := -1
		for a in dove:
			var p := m.pedine(a, g)
			if p <= 0 or m.citta(a) == g:
				continue
			if epidemia and p <= 1:
				continue
			if p > bv:
				bv = p
				best = a
		var al_limite := m.n_citta(g) > 0 and m.pedine_tot(g) <= 2 * m.n_citta(g)
		if best >= 0 and not (al_limite and not cit.is_empty()):
			m._togli(best, g, 1)
			tolti += 1
			continue
		if cit.is_empty():
			if best < 0:
				break
			m._togli(best, g, 1)
			tolti += 1
			continue
		var manca := punti - tolti
		# si cede la città dell'area più fertile: lascia più pedine e si ricostruisce prima
		cit.sort_custom(func(x, y): return m.limite_base(x) > m.limite_base(y))
		var a: int = cit[0]
		var valore_rid := 5 - mini(m.limite_base(a) + (1 if m.ha(g, "agricoltura") else 0), int(m.s["g"][g]["riserva"]))
		if epidemia:
			m.elimina_citta(a)
			m._metti(a, g, 1)
			tolti += 4
		elif valore_rid <= 0:
			m.elimina_citta(a)
			tolti += 5
		else:
			var messe := m.riduci_citta(a)
			tolti += 5 - messe
	return tolti

static func citta_costiere(m: Motore, g: int) -> Array:
	var r: Array = []
	for a in m.citta_di(g):
		if m.e_costa(a):
			r.append(a)
	return r

## Riduce n città di g (sceglie lui: le meno preziose, cioè con limite più basso)
static func riduci_n(m: Motore, g: int, n: int) -> int:
	var cit := m.citta_di(g)
	cit.sort_custom(func(a, b): return m.limite_base(a) > m.limite_base(b))
	var fatte := 0
	for a in cit:
		if fatte >= n:
			break
		m.riduci_citta(a)
		fatte += 1
	return fatte

# =====================================================================================
# RISOLUZIONE
# =====================================================================================

## true = risolta; false = in attesa di una scelta
static func _risolvi(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	var t: String = e["t"]
	m._evento({"e": "calamita", "t": t, "g": v})
	match t:
		"eruzione":
			_eruzione(m, e)
		"tradimento":
			_tradimento(m, e)
		"carestia":
			return _carestia(m, e)
		"superstizione":
			var n := 3
			if m.ha(v, "illuminazione"):
				n = 0
			elif m.ha(v, "deismo"):
				n = 1
			elif m.ha(v, "misticismo"):
				n = 2
			var f := riduci_n(m, v, n)
			m._log(v, "Superstizione: %s riduce %s." % [m.nome(v), Util.plurale(f, "città", "città")], "calamita")
		"guerra_civile":
			_guerra_civile(m, e)
		"rivolta_schiavi":
			var bl := 15 + (5 if m.ha(v, "miniere") else 0) - (5 if m.ha(v, "illuminazione") else 0)
			bl = mini(bl, m.pedine_tot(v))
			var prima := m.n_citta(v)
			m.controlla_sostegno({v: bl})
			m._log(v, "Rivolta degli schiavi: %d pedine di %s non sostengono le città (%s ridotte)." % [bl, m.nome(v), Util.plurale(prima - m.n_citta(v), "città", "città")], "calamita")
		"alluvione":
			return _alluvione(m, e)
		"orde_barbariche":
			_barbari(m, e)
		"epidemia":
			return _epidemia(m, e)
		"disordini_civili":
			var nc := m.n_citta(v)
			var n := nc - 3
			for c in ["musica", "teatro", "diritto", "democrazia"]:
				if m.ha(v, c):
					n -= 1
			if m.ha(v, "esercito"):
				n += 1
			if m.ha(v, "strade"):
				n += 1
			n = clampi(n, 0, nc)
			var f := riduci_n(m, v, n)
			m._log(v, "Disordini civili: %s riduce %s." % [m.nome(v), Util.plurale(f, "città", "città")], "calamita")
		"iconoclastia":
			return _iconoclastia(m, e)
		"pirateria":
			return _pirateria(m, e)
	return true

static func _eruzione(m: Motore, e: Dictionary) -> void:
	var v := int(e["v"])
	var best := {}
	for vu in Dati.mappa["vulcani"]:
		var aree: Array = []
		for a in vu["aree"]:
			if m.in_gioco(int(a)):
				aree.append(int(a))
		var colpita := false
		for a in aree:
			if m.citta(a) == v:
				colpita = true
		if not colpita:
			continue
		var danno := 0
		for a in aree:
			danno += m.totale(a) + (5 if m.citta(a) >= 0 else 0)
		if best.is_empty() or danno > int(best["d"]):
			best = {"d": danno, "aree": aree}
	if not best.is_empty():
		for a in best["aree"]:
			if m.citta(a) >= 0:
				m.elimina_citta(a)
			for g in m.occupanti(a):
				if g == m.np():
					m.s["aree"][a]["p"][g] = 0
				else:
					m._togli(a, g, m.pedine(a, g))
		m._log(v, "Il vulcano erutta e distrugge tutto nelle aree intorno!", "calamita")
		m._evento({"e": "vulcano", "aree": best["aree"]})
		return
	# terremoto
	var cit := m.citta_di(v)
	if cit.is_empty():
		m._log(v, "Terremoto: %s non ha città, nessun danno." % m.nome(v), "calamita")
		return
	var scelta: int = cit[0]
	var altra := -1
	for a in cit:
		for b in m.adiacenti_tutti(a):
			var c := m.citta(b)
			if c >= 0 and c != v and c < m.np() and not m.ha(c, "ingegneria"):
				scelta = a
				altra = b
				break
		if altra >= 0:
			break
	if m.ha(v, "ingegneria"):
		m.riduci_citta(scelta)
		m._log(v, "Terremoto: una città di %s è ridotta (Ingegneria)." % m.nome(v), "calamita")
	else:
		m.elimina_citta(scelta)
		m._log(v, "Terremoto: una città di %s è distrutta." % m.nome(v), "calamita")
	if altra >= 0:
		var c2 := m.citta(altra)
		m.riduci_citta(altra)
		m._log(c2, "Il terremoto riduce anche una città di %s." % m.nome(c2), "calamita")

static func _tradimento(m: Motore, e: Dictionary) -> void:
	var v := int(e["v"])
	var da := int(e["da"])
	var cit := m.citta_di(v)
	if cit.is_empty():
		m._log(v, "Tradimento: %s non ha città." % m.nome(v), "calamita")
		return
	if da < 0:
		riduci_n(m, v, 1)
		m._log(v, "Tradimento: una città di %s è ridotta." % m.nome(v), "calamita")
		return
	# chi ha dato la carta sceglie la città migliore per sé
	cit.sort_custom(func(a, b):
		var va := m.limite_base(a) * 2
		var vb := m.limite_base(b) * 2
		for x in m.adiacenti(a):
			va += m.pedine(x, da) + (5 if m.citta(x) == da else 0)
		for x in m.adiacenti(b):
			vb += m.pedine(x, da) + (5 if m.citta(x) == da else 0)
		return va > vb)
	var a: int = cit[0]
	m._togli_citta(a)
	if m._metti_citta(a, da):
		m._log(da, "Tradimento: una città di %s passa a %s." % [m.nome(v), m.nome(da)], "calamita")
	else:
		m._log(v, "Tradimento: una città di %s è distrutta." % m.nome(v), "calamita")
	m._evento({"e": "citta", "a": a})

static func _riduzione_ceramica(m: Motore, g: int, perdita: int) -> int:
	if not m.ha(g, "ceramica"):
		return perdita
	var grani: Array = []
	for c in m.s["g"][g]["mano"]:
		if Dati.tipo_carta(c) == "grano":
			grani.append(c)
	if grani.is_empty():
		return perdita
	var servono := mini(grani.size(), ceili(perdita / 4.0))
	for k in servono:
		if not m.s["g"][g]["grano_mostrato"].has(grani[k]):
			m.s["g"][g]["grano_mostrato"].append(grani[k])
	m._log(g, "%s mostra %s con la Ceramica." % [m.nome(g), Util.plurale(servono, "carta Grano", "carte Grano")])
	return maxi(0, perdita - 4 * servono)

static func _carestia(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	if not e.get("fatto_v", false):
		var p := _riduzione_ceramica(m, v, 10)
		var t := perdi(m, v, p)
		m._log(v, "Carestia: %s perde %d punti unità." % [m.nome(v), t], "calamita")
		e["fatto_v"] = true
	var cand: Array = []
	for g in m.np():
		if g != v and (m.pedine_tot(g) > 0 or m.n_citta(g) > 0):
			cand.append(g)
	var rip = ripartisci(m, e, 20, 8, cand, "punti")
	if rip == null:
		return false
	for g in rip:
		var p := _riduzione_ceramica(m, int(g), int(rip[g]))
		var t := perdi(m, int(g), p)
		if t > 0:
			m._log(int(g), "La carestia si allarga: %s perde %d punti unità." % [m.nome(int(g)), t], "calamita")
	return true

static func _guerra_civile(m: Motore, e: Dictionary) -> void:
	var v := int(e["v"])
	var ben := m.beneficiario(v)
	if ben < 0 or m.punti_unita_riserva(v) >= m.punti_unita_riserva(ben):
		m._log(v, "Guerra civile: nessuno ne approfitta, la nazione di %s resta unita." % m.nome(v), "calamita")
		return
	# unità della vittima: [area, tipo, punti]
	var unita: Array = []
	var centro := Vector2.ZERO
	var n := 0
	for a in m.s["in_gioco"]:
		if m.citta(a) == v:
			unita.append([a, "c", 5])
			centro += Vector2(Dati.aree[a]["x"], Dati.aree[a]["y"]) * 5
			n += 5
		var p := m.pedine(a, v)
		if p > 0:
			unita.append([a, "p", p])
			centro += Vector2(Dati.aree[a]["x"], Dati.aree[a]["y"]) * p
			n += p
	if n == 0:
		return
	centro /= n
	# la prima fazione: le unità più lontane dal centro (scelte dalla vittima) più 20 punti scelti dall'avversario
	unita.sort_custom(func(x, y):
		var dx := Vector2(Dati.aree[x[0]]["x"], Dati.aree[x[0]]["y"]).distance_to(centro)
		var dy := Vector2(Dati.aree[y[0]]["x"], Dati.aree[y[0]]["y"]).distance_to(centro)
		return dx > dy)
	var prima := 15
	if m.ha(v, "filosofia"):
		prima = 15
	else:
		if m.ha(v, "musica"):
			prima += 5
		if m.ha(v, "teatro"):
			prima += 5
		if m.ha(v, "democrazia"):
			prima += 10
		prima += 20
	var fazione: Array = []
	var pt := 0
	for u in unita:
		if pt >= prima:
			break
		fazione.append(u)
		pt += int(u[2])
	if fazione.size() >= unita.size():
		m._log(v, "Guerra civile: la nazione di %s è troppo piccola per dividersi." % m.nome(v), "calamita")
		return
	var seconda: Array = []
	var pt2 := 0
	for u in unita:
		if not fazione.has(u):
			seconda.append(u)
			pt2 += int(u[2])
	# la vittima tiene la fazione più grande, l'altra passa al beneficiario
	var cedute: Array = fazione if pt <= pt2 else seconda
	var punti_ceduti := 0
	for u in cedute:
		var a: int = u[0]
		if u[1] == "c":
			m._togli_citta(a)
			var chi := ben
			if int(m.s["g"][chi]["citta_r"]) <= 0:
				chi = m.beneficiario(v, true)
			if chi >= 0:
				m._metti_citta(a, chi)
			punti_ceduti += 5
		else:
			var q: int = m.pedine(a, v)
			m._togli(a, v, q)
			m._metti(a, ben, q)
			punti_ceduti += q
		m._evento({"e": "citta", "a": a})
	if m.ha(v, "esercito"):
		perdi(m, v, 5)
		perdi(m, ben, 5)
	m._log(v, "Guerra civile! %s perde %d punti unità, che passano a %s." % [m.nome(v), punti_ceduti, m.nome(ben)], "calamita")

static func _alluvione(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	var pianure := {}
	for a in m.s["in_gioco"]:
		var pl := int(Dati.aree[a].get("pianura", 0))
		if pl > 0:
			if not pianure.has(pl):
				pianure[pl] = []
			pianure[pl].append(a)
	# la pianura dove la vittima ha più punti
	var best := -1
	var bv := 0
	for pl in pianure:
		var pts := 0
		for a in pianure[pl]:
			pts += m.pedine(a, v) + (5 if m.citta(a) == v and Dati.aree[a].get("sito", "") != "nero" else 0)
		if pts > bv:
			bv = pts
			best = pl
	var ing := m.ha(v, "ingegneria")
	if best < 0:
		if not e.get("fatto_v", false):
			var cc := citta_costiere(m, v)
			if not cc.is_empty():
				cc.sort_custom(func(a, b): return m.limite_base(a) < m.limite_base(b))
				if ing:
					m.riduci_citta(cc[0])
				else:
					m.elimina_citta(cc[0])
				m._log(v, "Alluvione: una città costiera di %s è %s." % [m.nome(v), "ridotta" if ing else "distrutta"], "calamita")
			else:
				m._log(v, "Alluvione: %s non ha unità in pianura né città costiere." % m.nome(v), "calamita")
		return true
	var aree: Array = pianure[best]
	var rovinabili: Array = []
	for a in aree:
		if Dati.aree[a].get("sito", "") != "nero":
			rovinabili.append(a)
	if not e.get("fatto_v", false):
		var t := perdi(m, v, 7 if ing else 17, aree, false, rovinabili)
		m._log(v, "Alluvione: %s perde %d punti unità sulla pianura." % [m.nome(v), t], "calamita")
		m._evento({"e": "alluvione", "aree": aree})
		e["fatto_v"] = true
	# gli altri sulla stessa pianura: 10 punti in tutto
	var altri := {}
	var tot_altri := 0
	for a in aree:
		for g in m.occupanti(a):
			if g != v and g < m.np():
				altri[g] = int(altri.get(g, 0)) + m.pedine(a, g)
		var c := m.citta(a)
		if c >= 0 and c != v and c < m.np() and rovinabili.has(a):
			altri[c] = int(altri.get(c, 0)) + 5
	for g in altri:
		tot_altri += int(altri[g])
	if tot_altri == 0:
		return true
	var rip
	if tot_altri <= 10:
		rip = altri
	else:
		rip = ripartisci(m, e, 10, 10, altri.keys(), "punti")
		if rip == null:
			return false
	for g in rip:
		var lim := 7 if m.ha(int(g), "ingegneria") else int(rip[g])
		var t := perdi(m, int(g), mini(lim, int(rip[g])), aree, false, rovinabili)
		if t > 0:
			m._log(int(g), "L'alluvione colpisce anche %s: %d punti unità." % [m.nome(int(g)), t], "calamita")
	return true

static func _barbari(m: Motore, e: Dictionary) -> void:
	var v := int(e["v"])
	var B := m.np()
	if m.s["g"][v]["naz"] == "creta":
		m._log(v, "Le orde barbariche non arrivano a Creta.", "calamita")
		return
	var start := m.partenze(v)
	if start.is_empty():
		return
	var danno := func(a: int) -> int:
		return m.pedine(a, v) + (5 if m.citta(a) == v else 0)
	start.sort_custom(func(a, b): return danno.call(a) > danno.call(b))
	var dove: int = start[0]
	if danno.call(dove) == 0:
		# un'area di partenza vuota, se c'è
		for a in start:
			if m.occupanti(a).is_empty() and m.citta(a) < 0:
				dove = a
				break
	m.s["aree"][dove]["p"][B] = m.pedine(dove, B) + 15
	m._log(v, "Quindici barbari invadono le terre di %s!" % m.nome(v), "calamita")
	m._evento({"e": "barbari", "a": dove})
	m.risolvi_conflitto(dove)
	var visitate := [dove]
	var sic := 0
	while sic < 30:
		sic += 1
		var qui := m.pedine(dove, B)
		var lim := m.limite_base(dove) if m.citta(dove) < 0 else 0
		if m.citta(dove) == B:
			lim = 0
		var surplus := qui - lim
		if surplus <= 0:
			break
		# l'area vicina dove fanno più danno; se nessuna, verso la più vicina con unità della vittima
		var vicine: Array = []
		for b in m.adiacenti_tutti(dove):
			if m.e_terra(b):
				vicine.append(b)
		var best := -1
		var bv := 0
		for b in vicine:
			var d: int = danno.call(b)
			var altri := false
			for g in m.occupanti(b):
				if g != v and g != B:
					altri = true
			if m.citta(b) >= 0 and m.citta(b) != v:
				altri = true
			if d > bv and not altri:
				bv = d
				best = b
		if best < 0:
			best = _passo_verso_vittima(m, dove, v, visitate)
		if best < 0:
			break
		m.s["aree"][dove]["p"][B] = qui - surplus
		m.s["aree"][best]["p"][B] = m.pedine(best, B) + surplus
		visitate.append(best)
		m.risolvi_conflitto(best)
		dove = best

static func _passo_verso_vittima(m: Motore, da: int, v: int, visitate: Array) -> int:
	var prec := {da: -1}
	var coda: Array = [da]
	while not coda.is_empty():
		var x: int = coda.pop_front()
		if x != da and (m.pedine(x, v) > 0 or m.citta(x) == v):
			var y := x
			while prec[y] != da:
				y = prec[y]
			return y
		for b in m.adiacenti_tutti(x):
			if not prec.has(b) and m.e_terra(b):
				prec[b] = x
				coda.append(b)
	return -1

static func _epidemia(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	if not e.get("fatto_v", false):
		var p := 16 - (8 if m.ha(v, "medicina") else 0) + (5 if m.ha(v, "strade") else 0)
		var t := perdi(m, v, p, [], true)
		m._log(v, "Epidemia: %s perde %d punti unità." % [m.nome(v), t], "calamita")
		e["fatto_v"] = true
	var cand: Array = []
	for g in m.np():
		if g != v and g != int(e["da"]) and (m.pedine_tot(g) > 0 or m.n_citta(g) > 0):
			cand.append(g)
	var rip = ripartisci(m, e, 25, 10, cand, "punti")
	if rip == null:
		return false
	for g in rip:
		var p := int(rip[g]) - (5 if m.ha(int(g), "medicina") else 0) + (5 if m.ha(int(g), "strade") else 0)
		var t := perdi(m, int(g), maxi(0, p), [], true)
		if t > 0:
			m._log(int(g), "L'epidemia colpisce anche %s: %d punti unità." % [m.nome(int(g)), t], "calamita")
	return true

static func _iconoclastia(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	if not e.get("fatto_v", false):
		var n := 4
		if m.ha(v, "diritto"):
			n -= 1
		if m.ha(v, "filosofia"):
			n -= 1
		if m.ha(v, "teologia"):
			n -= 3
		if m.ha(v, "monoteismo"):
			n += 1
		if m.ha(v, "strade"):
			n += 1
		var f := riduci_n(m, v, maxi(0, n))
		m._log(v, "Iconoclastia ed eresia: %s riduce %s." % [m.nome(v), Util.plurale(f, "città", "città")], "calamita")
		e["fatto_v"] = true
	var cand: Array = []
	for g in m.np():
		if g != v and g != int(e["da"]) and not m.ha(g, "teologia") and m.n_citta(g) > 0:
			cand.append(g)
	var rip = ripartisci(m, e, 2, 2, cand, "citta")
	if rip == null:
		return false
	for g in rip:
		var n := int(rip[g])
		if m.ha(int(g), "filosofia"):
			n = mini(n, 1)
		var f := riduci_n(m, int(g), n)
		if f > 0:
			m._log(int(g), "L'eresia si diffonde: %s riduce %s." % [m.nome(int(g)), Util.plurale(f, "città", "città")], "calamita")
	return true

static func _pirateria(m: Motore, e: Dictionary) -> bool:
	var v := int(e["v"])
	if not e.get("fatto_v", false):
		var cc := citta_costiere(m, v)
		cc.sort_custom(func(a, b): return m.limite_base(a) > m.limite_base(b))
		var prese := 0
		for a in cc.slice(0, 2):
			_pirata(m, a)
			prese += 1
		m._log(v, "Pirateria: %s perde %s costiere, ora dei pirati." % [m.nome(v), Util.plurale(prese, "città", "città")], "calamita")
		e["fatto_v"] = true
	var cand: Array = []
	for g in m.np():
		if g != v and g != int(e["da"]) and not citta_costiere(m, g).is_empty():
			cand.append(g)
	var rip = ripartisci(m, e, 2, 1, cand, "citta")
	if rip == null:
		return false
	for g in rip:
		if int(rip[g]) <= 0:
			continue
		var cc := citta_costiere(m, int(g))
		if cc.is_empty():
			continue
		cc.sort_custom(func(a, b): return m.limite_base(a) > m.limite_base(b))
		_pirata(m, cc[0])
		m._log(int(g), "I pirati prendono anche una città costiera di %s." % m.nome(int(g)), "calamita")
	return true

static func _pirata(m: Motore, a: int) -> void:
	m._togli_citta(a)
	m.s["aree"][a]["c"] = m.np()
	if not m.s["pirati"].has(a):
		m.s["pirati"].append(a)
	m._evento({"e": "pirati", "a": a})

# =====================================================================================
# MONOTEISMO
# =====================================================================================

static func bersagli_monoteismo(m: Motore, g: int) -> Array:
	var mie: Array = []
	for a in m.s["in_gioco"]:
		if m.pedine(a, g) > 0 or m.citta(a) == g:
			mie.append(a)
	var r: Array = []
	for a in mie:
		for b in m.adiacenti(a):
			if r.has(b) or mie.has(b):
				continue
			var c := m.citta(b)
			var occ := m.occupanti(b)
			if c == m.np() or occ.has(m.np()):
				continue
			var vittime: Array = []
			if c >= 0:
				vittime.append(c)
			for h in occ:
				if not vittime.has(h):
					vittime.append(h)
			if vittime.is_empty():
				continue
			var ok := true
			for h in vittime:
				if h == g or m.ha(h, "monoteismo") or m.ha(h, "teologia"):
					ok = false
			if not ok:
				continue
			# servono abbastanza unità in riserva
			if c >= 0 and int(m.s["g"][g]["citta_r"]) <= 0:
				continue
			if c < 0 and m.totale(b) > int(m.s["g"][g]["riserva"]):
				continue
			r.append(b)
	return r

static func converti(m: Motore, g: int, a: int) -> void:
	var c := m.citta(a)
	var vittima := c
	if c >= 0:
		m._togli_citta(a)
		m._metti_citta(a, g)
	else:
		var n := 0
		for h in m.occupanti(a):
			vittima = h
			n += m.pedine(a, h)
			m._togli(a, h, m.pedine(a, h))
		m._metti(a, g, n)
	m._log(g, "Monoteismo: %s converte un'area di %s." % [m.nome(g), m.nome(vittima)], "civ")
	m._evento({"e": "citta", "a": a})
