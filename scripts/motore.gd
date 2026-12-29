class_name Motore
extends RefCounted
## Tutte le regole di Advanced Civilization (Avalon Hill, 1991), fase per fase.
## Lo stato è un Dictionary serializzabile in JSON: s. Il motore avanza da solo finché serve
## una decisione di un giocatore: allora mette in s.attesa chi deve decidere e che cosa.

const BARB_NAZ := "barbari"
const MAX_CITTA := 9
const MAX_NAVI := 4

var s: Dictionary = {}
var rng := RandomNumberGenerator.new()
var nuovi_eventi: Array = []   # eventi per l'interfaccia (animazioni, suoni), svuotati da chi li legge

func _init() -> void:
	Dati.carica()

# =====================================================================================
# CREAZIONE E SALVATAGGIO
# =====================================================================================

## giocatori: Array di {naz, nome, tipo ("umano"/"ia"/"remoto"), forza (1-3), uid}
func nuova(conf_key: String, giocatori: Array, seme: int = 0) -> void:
	var cf: Dictionary = Dati.CONFIG[conf_key]
	if seme == 0:
		seme = int(Time.get_unix_time_from_system() * 1000.0) % 2147483647
	rng.seed = seme
	var gs: Array = []
	var ordinati: Array = giocatori.duplicate(true)
	ordinati.sort_custom(func(a, b): return Dati.naz_idx[a["naz"]] < Dati.naz_idx[b["naz"]])
	for g in ordinati:
		gs.append({"naz": g["naz"], "nome": g.get("nome", Dati.nome_naz(g["naz"])), "tipo": g.get("tipo", "ia"),
			"forza": int(g.get("forza", 2)), "uid": g.get("uid", ""),
			"riserva": int(cf["pedine"]), "tesoro": 0, "citta_r": MAX_CITTA, "civ": [], "civ_nuove": [],
			"mano": [], "ast": 0, "censo": 0, "grano_mostrato": [], "miniere_usata": false,
			"tasse": 2, "partito": false})
	var na: int = Dati.aree.size()
	var aree: Array = []
	for i in na:
		var p: Array = []
		p.resize(gs.size() + 1)
		p.fill(0)
		aree.append({"p": p, "c": -1, "cn": false})
	s = {"v": 1, "conf": conf_key, "seme": seme, "g": gs, "aree": aree, "navi": [], "mazzi": [],
		"turno": 0, "fase": "partenza", "attesa": {}, "log": [], "storia": [], "fine": false,
		"in_gioco": Dati.mappa["in_gioco"][cf["mappa"]].duplicate(), "turni_max": 0,
		"ordine": [], "cur": 0, "mov": {}, "comm": {}, "cal": {}, "dato_da": {}, "pirati": [],
		"punteggi": [], "azioni": [], "barbari": gs.size()}
	_prepara_mazzi()
	_log(-1, "Inizia la partita: %s. Ogni giocatore mette la sua prima pedina in un'area di partenza." % cf["nome"])
	s["ordine"] = range(gs.size())
	s["cur"] = 0
	_chiedi_partenza()

func np() -> int:
	return s["g"].size()

func serializza() -> String:
	return JSON.stringify(s)

func carica(testo: String) -> bool:
	var d = JSON.parse_string(testo)
	if not (d is Dictionary) or not d.has("g"):
		return false
	s = Util.interi(d)
	rng.seed = int(s.get("seme", 1)) + int(s.get("turno", 0)) * 7919 + s["azioni"].size()
	return true

# =====================================================================================
# MAZZI DELLE CARTE COMMERCIO
# =====================================================================================

func _prepara_mazzi() -> void:
	var n := np()
	var mazzi: Array = []
	for lv in range(1, 10):
		var carte: Array = []
		for m in Dati.merci:
			if int(Dati.merci[m]["valore"]) == lv:
				for k in int(Dati.merci[m]["quante"]):
					carte.append("%s%d" % [m, k + 1])
		_mescola(carte)
		var stack: Array = []
		if lv == 1:
			stack = carte
		else:
			# tante carte quanti i giocatori restano sopra: niente calamità scambiabili all'inizio
			var sopra: Array = carte.slice(0, mini(n, carte.size()))
			var resto: Array = carte.slice(mini(n, carte.size()))
			for c in Dati.calamita:
				var cd: Dictionary = Dati.calamita[c]
				if int(cd["livello"]) == lv and cd["scambiabile"]:
					resto.append("cal_" + c)
			_mescola(resto)
			stack = sopra + resto
			for c in Dati.calamita:
				var cd: Dictionary = Dati.calamita[c]
				if int(cd["livello"]) == lv and not cd["scambiabile"]:
					stack.append("cal_" + c)
		mazzi.append(stack)
	s["mazzi"] = mazzi

func _mescola(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

# =====================================================================================
# INTERROGAZIONI SULLA MAPPA
# =====================================================================================

func in_gioco(a: int) -> bool:
	return s["in_gioco"].has(a)

func ar(a: int) -> Dictionary:
	return s["aree"][a]

func pedine(a: int, g: int) -> int:
	return int(s["aree"][a]["p"][g])

func totale(a: int) -> int:
	var t := 0
	for v in s["aree"][a]["p"]:
		t += int(v)
	return t

func occupanti(a: int) -> Array:
	var r: Array = []
	var p: Array = s["aree"][a]["p"]
	for g in p.size():
		if int(p[g]) > 0:
			r.append(g)
	return r

func citta(a: int) -> int:
	return int(s["aree"][a]["c"])

func ha(g: int, carta: String) -> bool:
	if g < 0 or g >= np():
		return false
	return s["g"][g]["civ"].has(carta)

func limite_base(a: int) -> int:
	return int(Dati.aree[a]["pop"])

## Limite di popolazione per il giocatore g: con Agricoltura +1 se è da solo nell'area
func limite(a: int, g: int = -1) -> int:
	var l := limite_base(a)
	if g >= 0 and g < np() and ha(g, "agricoltura"):
		var soli := true
		for h in occupanti(a):
			if h != g:
				soli = false
		if soli and citta(a) < 0:
			l += 1
	return l

func e_terra(a: int) -> bool:
	return Dati.aree[a]["tipo"] != "mare"

func e_costa(a: int) -> bool:
	return Dati.aree[a]["tipo"] == "costa"

func adiacenti(a: int) -> Array:
	var r: Array = []
	for b in Dati.aree[a]["adj"]:
		if in_gioco(int(b)):
			r.append(int(b))
	return r

## Adiacenti anche attraverso l'acqua (terremoto, barbari)
func adiacenti_tutti(a: int) -> Array:
	var r: Array = adiacenti(a)
	for b in Dati.aree[a]["adj_acqua"]:
		if in_gioco(int(b)) and not r.has(int(b)):
			r.append(int(b))
	return r

func sito(a: int) -> String:
	var t: String = Dati.aree[a].get("sito", "")
	if t != "" and s["conf"] == "2" and Dati.aree[a]["isola"]:
		return ""  # due giocatori: i siti sulle isole non contano
	return t

func citta_di(g: int) -> Array:
	var r: Array = []
	for a in s["in_gioco"]:
		if citta(a) == g:
			r.append(a)
	return r

func n_citta(g: int) -> int:
	return citta_di(g).size()

func pedine_tot(g: int) -> int:
	var t := 0
	for a in s["in_gioco"]:
		t += pedine(a, g)
	return t

func aree_di(g: int) -> Array:
	var r: Array = []
	for a in s["in_gioco"]:
		if pedine(a, g) > 0:
			r.append(a)
	return r

func navi_di(g: int) -> Array:
	var r: Array = []
	for i in s["navi"].size():
		if int(s["navi"][i]["g"]) == g:
			r.append(i)
	return r

func punti_unita_riserva(g: int) -> int:
	return int(s["g"][g]["riserva"]) + 5 * int(s["g"][g]["citta_r"])

func punti_civ(g: int) -> int:
	var t := 0
	for c in s["g"][g]["civ"]:
		t += int(Dati.civ[c]["costo"])
	return t

func gruppi_civ(g: int) -> Array:
	var r: Array = []
	for c in s["g"][g]["civ"]:
		for gr in Dati.civ[c]["gruppi"]:
			if not r.has(gr):
				r.append(gr)
	return r

func nome(g: int) -> String:
	if g == np():
		return "i Barbari"
	return s["g"][g]["nome"]

func naz(g: int) -> String:
	if g == np():
		return BARB_NAZ
	return s["g"][g]["naz"]

func partenze(g: int) -> Array:
	var n: String = s["g"][g]["naz"]
	var cf: Dictionary = Dati.CONFIG[s["conf"]]
	var lista: Array = []
	if (n == "italia" or n == "africa") and not cf["ovest"] and Dati.mappa["partenze_senza_ovest"].has(cf["mappa"]):
		lista = Dati.mappa["partenze_senza_ovest"][cf["mappa"]][n]
	elif (n == "italia" or n == "africa") and not cf["ovest"]:
		lista = Dati.mappa["partenze_senza_ovest"]["3"][n]
	else:
		lista = Dati.mappa["partenze"].get(n, [])
	var r: Array = []
	for a in lista:
		if in_gioco(int(a)):
			r.append(int(a))
	return r

# =====================================================================================
# REGISTRO
# =====================================================================================

func _log(g: int, testo: String, tipo: String = "") -> void:
	s["log"].append({"t": s["turno"], "f": s["fase"], "g": g, "m": testo, "k": tipo})
	nuovi_eventi.append({"e": "log", "g": g, "m": testo, "k": tipo})

func _evento(e: Dictionary) -> void:
	nuovi_eventi.append(e)

func _istantanea(etichetta: String) -> void:
	var ar_c: Array = []
	for a in s["in_gioco"]:
		var x: Dictionary = s["aree"][a]
		var t := 0
		for v in x["p"]:
			t += int(v)
		if t > 0 or int(x["c"]) >= 0:
			ar_c.append([a, x["p"].duplicate(), int(x["c"])])
	var nv: Array = []
	for n in s["navi"]:
		nv.append([int(n["g"]), int(n["n"])])
	s["storia"].append({"t": s["turno"], "f": etichetta, "a": ar_c, "n": nv})

# =====================================================================================
# AVANZAMENTO DELLE FASI
# =====================================================================================

func attesa() -> Dictionary:
	return s["attesa"]

func in_attesa_di(g: int) -> bool:
	var at: Dictionary = s["attesa"]
	if at.is_empty():
		return false
	if at.has("tutti"):
		return at["tutti"].has(g)
	return int(at.get("g", -1)) == g

func _chiedi(d: Dictionary) -> void:
	s["attesa"] = d

## Fa andare avanti la partita finché serve una decisione o finisce.
func avanza() -> void:
	var giri := 0
	while s["attesa"].is_empty() and not s["fine"] and giri < 500:
		giri += 1
		_passo()

func _passo() -> void:
	match s["fase"]:
		"partenza":
			_inizia_turno()
		"tasse":
			_fase_tasse()
		"espansione":
			_fase_espansione()
		"censimento":
			_fase_censimento()
		"navi":
			_fase_navi()
		"movimento":
			_fase_movimento()
		"conflitti":
			_fase_conflitti()
		"citta":
			_fase_citta()
		"eccedenza":
			_fase_eccedenza()
		"carte":
			_fase_carte()
		"commercio":
			_fase_commercio()
		"calamita":
			Calamita.fase(self)
		"civilta":
			_fase_civilta()
		"ast":
			_fase_ast()

func _vai(fase: String) -> void:
	s["fase"] = fase
	s["ordine"] = []
	s["cur"] = 0
	s["sub"] = 0

func _inizia_turno() -> void:
	s["turno"] = int(s["turno"]) + 1
	for g in s["g"]:
		g["civ_nuove"] = []
		g["miniere_usata"] = false
		g["grano_mostrato"] = []
	for a in s["in_gioco"]:
		s["aree"][a]["cn"] = false
	_log(-1, "— Turno %d —" % s["turno"], "turno")
	_vai("tasse")

func ordine_ast() -> Array:
	return range(np())

func ordine_censimento(con_esercito := true) -> Array:
	var l: Array = range(np())
	l.sort_custom(func(a, b):
		if con_esercito:
			var ea := ha(a, "esercito")
			var eb := ha(b, "esercito")
			if ea != eb:
				return not ea
		var ca := int(s["g"][a]["censo"])
		var cb := int(s["g"][b]["censo"])
		if ca != cb:
			return ca > cb
		return a < b)
	return l

# ------------------------------------------------------------------- PARTENZA
func _chiedi_partenza() -> void:
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		if int(s["g"][g]["ast"]) == 0 and pedine_tot(g) == 0:
			_chiedi({"tipo": "partenza", "g": g, "aree": partenze(g)})
			return
		s["cur"] = int(s["cur"]) + 1
	_log(-1, "Tutti hanno scelto l'area di partenza.")
	_istantanea("partenza")
	s["fase"] = "partenza"

func _azione_partenza(g: int, a: Dictionary) -> String:
	var area := int(a.get("area", -1))
	if not partenze(g).has(area):
		return "Scegli una delle aree di partenza evidenziate."
	_metti(area, g, 1)
	_log(g, "%s comincia in un'area di partenza." % nome(g))
	_evento({"e": "pedine", "a": area, "g": g})
	s["attesa"] = {}
	s["cur"] = int(s["cur"]) + 1
	_chiedi_partenza()
	return ""

# ------------------------------------------------------------------- PEDINE
func _metti(a: int, g: int, n: int) -> int:
	if g == np():
		s["aree"][a]["p"][g] = pedine(a, g) + n
		return n
	n = mini(n, int(s["g"][g]["riserva"]))
	if n <= 0:
		return 0
	s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) - n
	s["aree"][a]["p"][g] = pedine(a, g) + n
	return n

func _togli(a: int, g: int, n: int) -> int:
	n = mini(n, pedine(a, g))
	if n <= 0:
		return 0
	s["aree"][a]["p"][g] = pedine(a, g) - n
	if g < np():
		s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) + n
	return n

func _metti_citta(a: int, g: int) -> bool:
	if g == np():
		s["aree"][a]["c"] = g
		return true
	if int(s["g"][g]["citta_r"]) <= 0:
		return false
	s["g"][g]["citta_r"] = int(s["g"][g]["citta_r"]) - 1
	s["aree"][a]["c"] = g
	return true

func _togli_citta(a: int) -> int:
	var c := citta(a)
	if c < 0:
		return -1
	if c < np():
		s["g"][c]["citta_r"] = int(s["g"][c]["citta_r"]) + 1
	s["aree"][a]["c"] = -1
	s["aree"][a]["cn"] = false
	if s["pirati"].has(a):
		s["pirati"].erase(a)
	return c

## Riduce una città: al suo posto tante pedine quante il limite (fino alla riserva).
func riduci_citta(a: int) -> int:
	var c := citta(a)
	if c < 0 or c >= np():
		return 0
	_togli_citta(a)
	var n := limite_base(a) + (1 if ha(c, "agricoltura") else 0)
	var messe := _metti(a, c, n)
	_evento({"e": "riduci", "a": a, "g": c})
	return messe

func elimina_citta(a: int) -> void:
	var c := citta(a)
	_togli_citta(a)
	_evento({"e": "distruggi", "a": a, "g": c})

# ------------------------------------------------------------------- 1. TASSE
func _fase_tasse() -> void:
	if int(s["sub"]) == 0:
		s["ordine"] = ordine_ast()
		s["cur"] = 0
		s["sub"] = 1
		s["rivolte"] = []
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		var nc := n_citta(g)
		if nc > 0 and ha(g, "monetazione") and not s.get("tassa_scelta", {}).has(str(g)):
			_chiedi({"tipo": "tasse", "g": g, "citta": nc})
			return
		if nc > 0:
			var aliquota := int(s.get("tassa_scelta", {}).get(str(g), 2))
			var dovute := aliquota * nc
			var pagate := mini(dovute, int(s["g"][g]["riserva"]))
			if ha(g, "democrazia"):
				pagate = mini(dovute, int(s["g"][g]["riserva"]))
			s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) - pagate
			s["g"][g]["tesoro"] = int(s["g"][g]["tesoro"]) + pagate
			var mancano := dovute - pagate
			if mancano > 0 and not ha(g, "democrazia"):
				var ribelli := ceili(float(mancano) / float(aliquota))
				s["rivolte"].append([g, ribelli])
				_log(g, "%s non può pagare tutte le tasse: %s in rivolta." % [nome(g), Util.plurale(ribelli, "città", "città")], "male")
			else:
				_log(g, "%s riscuote %d pedine di tasse (%d per città)." % [nome(g), pagate, aliquota])
		s["cur"] = int(s["cur"]) + 1
	# rivolte: le città passano a chi ha più unità in riserva
	for r in s["rivolte"]:
		_rivolta(int(r[0]), int(r[1]))
	s.erase("tassa_scelta")
	_vai("espansione")

func _rivolta(g: int, quante: int) -> void:
	var lista := citta_di(g)
	for k in quante:
		if lista.is_empty():
			break
		var ben := beneficiario(g, true)
		# il beneficiario sceglie: la città che gli conviene di più (vicina alle sue)
		var scelta: int = lista[0]
		var meglio := -999
		for a in lista:
			var v := 0
			if ben >= 0:
				for b in adiacenti(a):
					v += pedine(b, ben) + (5 if citta(b) == ben else 0)
			v += limite_base(a)
			if v > meglio:
				meglio = v
				scelta = a
		lista.erase(scelta)
		_togli_citta(scelta)
		if ben >= 0:
			_metti_citta(scelta, ben)
			_log(ben, "Una città di %s si ribella e passa a %s." % [nome(g), nome(ben)], "male")
		else:
			_log(g, "Una città di %s si ribella e scompare." % nome(g), "male")
		_evento({"e": "citta", "a": scelta})

## Chi ha più unità in riserva (escluso g); -1 se nessuno ha città disponibili quando servono
func beneficiario(g: int, serve_citta := false) -> int:
	var best := -1
	var bv := -1
	for h in ordine_ast():
		if h == g:
			continue
		if serve_citta and int(s["g"][h]["citta_r"]) <= 0:
			continue
		var v := punti_unita_riserva(h)
		if v > bv:
			bv = v
			best = h
	return best

func _azione_tasse(g: int, a: Dictionary) -> String:
	var al := int(a.get("aliquota", 2))
	if al < 1 or al > 3:
		return "Le tasse possono essere 1, 2 o 3 pedine per città."
	if not s.has("tassa_scelta"):
		s["tassa_scelta"] = {}
	s["tassa_scelta"][str(g)] = al
	s["g"][g]["tasse"] = al
	s["attesa"] = {}
	return ""

# ------------------------------------------------------------------- 2. ESPANSIONE
func _fase_espansione() -> void:
	for g in ordine_ast():
		var richieste: Array = []
		var tot := 0
		for a in s["in_gioco"]:
			var p := pedine(a, g)
			if p > 0 and citta(a) < 0:
				var add := 1 if p == 1 else 2
				richieste.append([a, add])
				tot += add
		var ris := int(s["g"][g]["riserva"])
		if tot > ris:
			# non bastano: prima le aree con più spazio libero (scelta automatica)
			richieste.sort_custom(func(x, y): return (limite(x[0], g) - pedine(x[0], g)) > (limite(y[0], g) - pedine(y[0], g)))
		var messe := 0
		for r in richieste:
			var n := mini(int(r[1]), int(s["g"][g]["riserva"]))
			if n > 0:
				_metti(int(r[0]), g, n)
				messe += n
		if messe > 0:
			_log(g, "%s cresce di %d pedine." % [nome(g), messe])
	_evento({"e": "espansione"})
	_vai("censimento")

# ------------------------------------------------------------------- 3. CENSIMENTO
func _fase_censimento() -> void:
	var testo: Array = []
	for g in np():
		s["g"][g]["censo"] = pedine_tot(g)
	for g in ordine_censimento(false):
		testo.append("%s %d" % [nome(g), s["g"][g]["censo"]])
	_log(-1, "Censimento: " + ", ".join(testo) + ".")
	_istantanea("espansione")
	_vai("navi")

# ------------------------------------------------------------------- 4. NAVI
func _fase_navi() -> void:
	if int(s["sub"]) == 0:
		s["ordine"] = ordine_censimento()
		s["cur"] = 0
		s["sub"] = 1
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		# chiede solo a chi ha navi o può costruirne
		if navi_di(g).size() > 0 or not aree_navali(g).is_empty():
			_chiedi({"tipo": "navi", "g": g})
			return
		s["cur"] = int(s["cur"]) + 1
	_vai("movimento")

## Aree dove g può costruire una nave (ha unità e l'area ha acqua navigabile non d'alto mare)
func aree_navali(g: int) -> Array:
	var r: Array = []
	for a in s["in_gioco"]:
		if (pedine(a, g) > 0 or citta(a) == g) and nodo_porto(a) > 0:
			r.append(a)
	return r

func nodo_porto(a: int) -> int:
	var nodi: Array = Dati.aree[a]["acqua"]
	for n in nodi:
		return int(n)
	return 0

## tieni: indici delle navi da mantenere; nuove: aree in cui costruirne
func _azione_navi(g: int, a: Dictionary) -> String:
	var tieni: Array = a.get("tieni", navi_di(g))
	var nuove: Array = a.get("nuove", [])
	var mie := navi_di(g)
	var togli: Array = []
	for i in mie:
		if not tieni.has(i):
			togli.append(i)
	if mie.size() - togli.size() + nuove.size() > MAX_NAVI:
		return "Non puoi avere più di 4 navi."
	var navali := aree_navali(g)
	for x in nuove:
		if not navali.has(int(x)):
			return "Puoi costruire navi solo nelle aree costiere dove hai unità."
	# costi: mantenimento 1, costruzione 2 (dal tesoro o prelevando pedine dall'area)
	var tesoro := int(s["g"][g]["tesoro"])
	var prelievi: Dictionary = {}
	var costo_tesoro := 0
	for i in mie:
		if togli.has(i):
			continue
		var area := int(Dati.acque[int(s["navi"][i]["n"])]["area"])
		var disp := pedine(area, g) - int(prelievi.get(area, 0))
		if disp > 1:
			prelievi[area] = int(prelievi.get(area, 0)) + 1
		else:
			costo_tesoro += 1
	for x in nuove:
		var area := int(x)
		var disp := pedine(area, g) - int(prelievi.get(area, 0))
		var dalle := clampi(disp - 1, 0, 2)
		if dalle > 0:
			prelievi[area] = int(prelievi.get(area, 0)) + dalle
		costo_tesoro += 2 - dalle
	if costo_tesoro > tesoro:
		# prova a prendere anche l'ultima pedina dalle aree
		return "Non hai abbastanza pedine nel Tesoro o nelle aree per mantenere e costruire queste navi."
	# esegue
	togli.sort()
	togli.reverse()
	for i in togli:
		s["navi"].remove_at(i)
	for area in prelievi:
		_togli(int(area), g, int(prelievi[area]))
	s["g"][g]["tesoro"] = tesoro - costo_tesoro
	s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) + costo_tesoro
	for x in nuove:
		s["navi"].append({"g": g, "n": nodo_porto(int(x))})
	if nuove.size() > 0 or togli.size() > 0:
		var parti: Array = []
		if nuove.size() > 0:
			parti.append("costruisce %s" % Util.plurale(nuove.size(), "nave", "navi"))
		if togli.size() > 0:
			parti.append("lascia %s" % Util.plurale(togli.size(), "nave", "navi"))
		_log(g, "%s %s." % [nome(g), " e ".join(parti)])
		_evento({"e": "navi", "g": g})
	s["attesa"] = {}
	s["cur"] = int(s["cur"]) + 1
	return ""

# ------------------------------------------------------------------- 5. MOVIMENTO
func _fase_movimento() -> void:
	if int(s["sub"]) == 0:
		s["ordine"] = ordine_censimento()
		s["cur"] = 0
		s["sub"] = 1
		s["mov"] = {}
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		if not aree_di(g).is_empty() or not navi_di(g).is_empty():
			if s["mov"].get("g", -1) != g:
				s["mov"] = {"g": g, "arrivate": {}, "usate": {}}
			_chiedi({"tipo": "movimento", "g": g})
			return
		s["cur"] = int(s["cur"]) + 1
	s["mov"] = {}
	_istantanea("movimento")
	_vai("conflitti")

func arrivate(a: int) -> int:
	return int(s["mov"].get("arrivate", {}).get(str(a), 0))

## Pedine di g in a che possono ancora muovere in questa fase
func libere(a: int, g: int) -> int:
	if s["mov"].get("g", -1) != g:
		return pedine(a, g)
	return maxi(0, pedine(a, g) - arrivate(a))

func movimento_nave(g: int) -> int:
	return 5 if ha(g, "tessitura") else 4

func nave_restante(i: int) -> int:
	var g := int(s["navi"][i]["g"])
	return movimento_nave(g) - int(s["mov"].get("usate", {}).get(str(i), 0))

func _mare_aperto(nodo: int) -> bool:
	return Dati.aree[int(Dati.acque[nodo]["area"])]["tipo"] == "mare"

## Distanze via mare dal nodo n (in numero di aree d'acqua entrate)
func distanze_mare(g: int, n: int, massimo: int) -> Dictionary:
	var astr := ha(g, "astronomia")
	var dist := {n: 0}
	var coda: Array = [n]
	while not coda.is_empty():
		var x: int = coda.pop_front()
		var d: int = dist[x]
		if d >= massimo:
			continue
		if _mare_aperto(x) and x != n and not astr:
			continue
		for y in Dati.acque[x]["adj"]:
			y = int(y)
			if dist.has(y):
				continue
			if not in_gioco(int(Dati.acque[y]["area"])):
				continue
			if _mare_aperto(y) and not astr:
				continue
			dist[y] = d + 1
			coda.append(y)
	return dist

## Le destinazioni raggiungibili dalle pedine di g in a: {area: "terra"/"strade"/"mare"}
func destinazioni(g: int, a: int) -> Dictionary:
	var r := {}
	if libere(a, g) <= 0:
		return r
	for b in adiacenti(a):
		r[b] = "terra"
	if ha(g, "strade"):
		for b in adiacenti(a):
			if _libera_per_strade(b, g):
				for c in adiacenti(b):
					if c != a and not r.has(c):
						r[c] = "strade"
	# via mare: una nave di g che passa da a e porta a destinazione
	for i in navi_di(g):
		var rest := nave_restante(i)
		if rest <= 0:
			continue
		var da_nave := distanze_mare(g, int(s["navi"][i]["n"]), rest)
		for na in Dati.aree[a]["acqua"]:
			na = int(na)
			if not da_nave.has(na):
				continue
			var resto: int = rest - int(da_nave[na])
			var da_area := distanze_mare(g, na, resto)
			for nb in da_area:
				var b := int(Dati.acque[nb]["area"])
				if b != a and e_terra(b) and in_gioco(b) and not r.has(b):
					r[b] = "mare"
	return r

func _libera_per_strade(b: int, g: int) -> bool:
	if not e_terra(b):
		return false
	var c := citta(b)
	if c >= 0 and c != g:
		return false
	for h in occupanti(b):
		if h != g:
			return false
	return true

## Trova la nave e il percorso più corto per portare pedine da a a b. {nave, costo, arrivo}
func trasporto(g: int, a: int, b: int) -> Dictionary:
	var best := {}
	for i in navi_di(g):
		var rest := nave_restante(i)
		if rest <= 0:
			continue
		var da_nave := distanze_mare(g, int(s["navi"][i]["n"]), rest)
		for na in Dati.aree[a]["acqua"]:
			na = int(na)
			if not da_nave.has(na):
				continue
			var resto: int = rest - int(da_nave[na])
			var da_area := distanze_mare(g, na, resto)
			for nb in Dati.aree[b]["acqua"]:
				nb = int(nb)
				if not da_area.has(nb) or _mare_aperto(nb):
					continue
				var costo: int = int(da_nave[na]) + int(da_area[nb])
				if best.is_empty() or costo < int(best["costo"]):
					best = {"nave": i, "costo": costo, "arrivo": nb}
	return best

func _azione_mossa(g: int, a: Dictionary) -> String:
	if a.has("nave"):
		return _muovi_nave(g, int(a["nave"]), int(a.get("nodo", 0)))
	var da := int(a.get("da", -1))
	var verso := int(a.get("a", -1))
	var n := int(a.get("n", 1))
	if da < 0 or verso < 0 or n <= 0:
		return "Mossa non valida."
	if libere(da, g) < n:
		return "In quell'area hai solo %d pedine che possono muovere." % libere(da, g)
	var dest := destinazioni(g, da)
	if not dest.has(verso):
		return "Le pedine non possono arrivare lì in questo turno."
	var modo: String = dest[verso]
	if modo == "mare":
		var t := trasporto(g, da, verso)
		if t.is_empty():
			return "Nessuna nave può fare questo viaggio."
		if n > 5:
			return "Una nave porta al massimo 5 pedine alla volta."
		var i := int(t["nave"])
		s["mov"]["usate"][str(i)] = int(s["mov"]["usate"].get(str(i), 0)) + int(t["costo"])
		s["navi"][i]["n"] = int(t["arrivo"])
		_evento({"e": "nave", "i": i, "da": da, "a": verso, "g": g, "n": n})
	else:
		_evento({"e": "marcia", "da": da, "a": verso, "g": g, "n": n})
	s["aree"][da]["p"][g] = pedine(da, g) - n
	s["aree"][verso]["p"][g] = pedine(verso, g) + n
	s["mov"]["arrivate"][str(verso)] = arrivate(verso) + n
	if not s["mov"].has("mosse"):
		s["mov"]["mosse"] = []
	s["mov"]["mosse"].append([da, verso, n, modo])
	return ""

func _muovi_nave(g: int, i: int, nodo: int) -> String:
	if i < 0 or i >= s["navi"].size() or int(s["navi"][i]["g"]) != g:
		return "Nave non valida."
	var rest := nave_restante(i)
	var d := distanze_mare(g, int(s["navi"][i]["n"]), rest)
	if not d.has(nodo) or _mare_aperto(nodo):
		return "La nave non arriva fin lì (o non può fermarsi in mare aperto)."
	s["mov"]["usate"][str(i)] = int(s["mov"]["usate"].get(str(i), 0)) + int(d[nodo])
	s["navi"][i]["n"] = nodo
	_evento({"e": "nave_sola", "i": i, "g": g})
	return ""

func _azione_fine_movimento(g: int) -> String:
	var n := 0
	for m in s["mov"].get("mosse", []):
		n += int(m[2])
	_log(g, "%s muove %s." % [nome(g), Util.plurale(n, "pedina", "pedine")] if n > 0 else "%s non muove." % nome(g))
	s["attesa"] = {}
	s["mov"] = {}
	s["cur"] = int(s["cur"]) + 1
	return ""

# ------------------------------------------------------------------- 6. CONFLITTI
func _fase_conflitti() -> void:
	for a in s["in_gioco"]:
		if not e_terra(a):
			continue
		risolvi_conflitto(a)
	_vai("citta")

## Risolve il conflitto in un'area (anche per i barbari durante le calamità)
func risolvi_conflitto(a: int) -> void:
	var occ := occupanti(a)
	var c := citta(a)
	var lim := limite_base(a)
	if occ.size() >= 2:
		var tot := totale(a)
		if c >= 0 or tot > lim:
			_battaglia(a, lim if c < 0 else 0)
			occ = occupanti(a)
			if occ.size() >= 2:
				return  # coesistono entro il limite
	c = citta(a)
	if c >= 0 and occ.size() == 1 and occ[0] != c:
		_attacco_citta(a, int(occ[0]))

func _ordine_rimozione(a: int, partecipanti: Array) -> Array:
	# gruppi di chi toglie insieme: prima chi non ha Metallurgia, poi i meno numerosi
	var l: Array = partecipanti.duplicate()
	l.sort_custom(func(x, y):
		var mx := ha(x, "metallurgia")
		var my := ha(y, "metallurgia")
		if mx != my:
			return not mx
		var px := pedine(a, x)
		var py := pedine(a, y)
		if px != py:
			return px < py
		return x < y)
	var gruppi: Array = []
	for g in l:
		if not gruppi.is_empty():
			var ult: int = gruppi[-1][0]
			if ha(ult, "metallurgia") == ha(g, "metallurgia") and pedine(a, ult) == pedine(a, g):
				gruppi[-1].append(g)
				continue
		gruppi.append([g])
	return gruppi

func _battaglia(a: int, lim: int) -> void:
	var tolte := {}
	var sicurezza := 0
	while sicurezza < 300:
		sicurezza += 1
		var occ := occupanti(a)
		if occ.size() <= 1 or totale(a) <= lim:
			break
		var gruppi := _ordine_rimozione(a, occ)
		var fermo := false
		for gr in gruppi:
			for g in gr:
				if pedine(a, g) > 0:
					_togli(a, g, 1)
					tolte[g] = int(tolte.get(g, 0)) + 1
			var occ2 := occupanti(a)
			if occ2.size() <= 1 or totale(a) <= lim:
				fermo = true
				break
		if fermo:
			break
	if not tolte.is_empty():
		var parti: Array = []
		for g in tolte:
			parti.append("%s %d" % [nome(g), tolte[g]])
		_log(-1, "Battaglia: perdite " + ", ".join(parti) + ".", "battaglia")
		_evento({"e": "battaglia", "a": a})

func _attacco_citta(a: int, att: int) -> void:
	var dif := citta(a)
	var pirata := dif == np()
	var serve := 7
	var sostituite := 6
	var att_ing := ha(att, "ingegneria")
	var dif_ing := false if pirata else ha(dif, "ingegneria")
	if att_ing and not dif_ing:
		serve = 6
		sostituite = 5
	elif dif_ing and not att_ing:
		serve = 8
		sostituite = 7
	var n := pedine(a, att)
	if n < serve:
		_togli(a, att, n)
		_log(att, "Le pedine di %s non bastano ad assediare la città di %s e si ritirano." % [nome(att), nome(dif)], "battaglia")
		return
	_togli_citta(a)
	var difensori := sostituite
	if pirata:
		s["aree"][a]["p"][dif] = sostituite
	else:
		difensori = _metti(a, dif, sostituite)
	_battaglia(a, 0)
	if pedine(a, att) > 0 and pedine(a, dif) == 0:
		_log(att, "%s conquista e distrugge la città %s." % [nome(att), "pirata" if pirata else "di " + nome(dif)], "battaglia")
		_evento({"e": "distruggi", "a": a, "g": dif})
		if not pirata and att < np():
			var mano: Array = s["g"][dif]["mano"]
			if not mano.is_empty():
				var k := rng.randi_range(0, mano.size() - 1)
				var carta: String = mano[k]
				mano.remove_at(k)
				s["g"][att]["mano"].append(carta)
				if Dati.e_calamita(carta):
					s["dato_da"][carta] = dif
				_log(att, "%s prende a caso una carta commercio di %s." % [nome(att), nome(dif)])
		var bottino := 0
		if att < np():
			bottino = mini(3, int(s["g"][att]["riserva"]))
			s["g"][att]["riserva"] = int(s["g"][att]["riserva"]) - bottino
			s["g"][att]["tesoro"] = int(s["g"][att]["tesoro"]) + bottino
		if bottino > 0:
			_log(att, "%s saccheggia la città: %d pedine nel Tesoro." % [nome(att), bottino])
	elif pirata:
		s["aree"][a]["p"][dif] = 0
		_log(att, "L'attacco di %s alla città pirata fallisce." % nome(att), "battaglia")
	else:
		_log(dif, "%s difende la sua gente, ma la città è perduta." % nome(dif), "battaglia")
	if pirata:
		s["aree"][a]["p"][dif] = 0

# ------------------------------------------------------------------- 7. CITTÀ
func _fase_citta() -> void:
	if int(s["sub"]) == 0:
		s["ordine"] = ordine_ast()
		s["cur"] = 0
		s["sub"] = 1
		s["arch_usata"] = {}
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		if not costruibili(g).is_empty():
			_chiedi({"tipo": "citta", "g": g})
			return
		s["cur"] = int(s["cur"]) + 1
	_istantanea("citta")
	_vai("eccedenza")

## Quante pedine servono per una città in a
func pedine_per_citta(a: int) -> int:
	return 6 if sito(a) != "" else 12

## Aree dove g può costruire una città ora: {area: pedine dal tesoro necessarie (0 se nessuna)}
func costruibili(g: int) -> Dictionary:
	var r := {}
	if int(s["g"][g]["citta_r"]) <= 0:
		return r
	var arch: bool = ha(g, "architettura") and not s.get("arch_usata", {}).has(str(g))
	for a in s["in_gioco"]:
		if not e_terra(a) or citta(a) >= 0:
			continue
		var p := pedine(a, g)
		if p <= 0:
			continue
		var serve := pedine_per_citta(a)
		if p >= serve:
			r[a] = 0
		elif arch and p * 2 >= serve and occupanti(a).size() == 1:
			var dal_tesoro := serve - p
			if int(s["g"][g]["tesoro"]) >= dal_tesoro:
				r[a] = dal_tesoro
	return r

func _azione_costruisci(g: int, a: Dictionary) -> String:
	var area := int(a.get("area", -1))
	var cb := costruibili(g)
	if not cb.has(area):
		return "Qui non puoi costruire una città."
	var dal_tesoro := int(cb[area])
	var serve := pedine_per_citta(area)
	var dalle := serve - dal_tesoro
	_togli(area, g, dalle)
	if dal_tesoro > 0:
		s["g"][g]["tesoro"] = int(s["g"][g]["tesoro"]) - dal_tesoro
		s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) + dal_tesoro
		s["arch_usata"][str(g)] = true
	# le pedine in più restano: saranno tolte con le eccedenze
	_metti_citta(area, g)
	s["aree"][area]["cn"] = true
	_log(g, "%s costruisce una città%s." % [nome(g), " (con l'Architettura)" if dal_tesoro > 0 else ""], "citta")
	_evento({"e": "citta_nuova", "a": area, "g": g})
	return ""

func _azione_fine_citta(g: int) -> String:
	s["attesa"] = {}
	s["cur"] = int(s["cur"]) + 1
	return ""

# ------------------------------------------------------------------- 8. ECCEDENZE
func _fase_eccedenza() -> void:
	togli_eccedenze()
	controlla_sostegno()
	_vai("carte")

func togli_eccedenze() -> void:
	for a in s["in_gioco"]:
		if not e_terra(a):
			continue
		if citta(a) >= 0:
			for g in occupanti(a):
				if g == np():
					s["aree"][a]["p"][g] = 0
				else:
					_togli(a, g, pedine(a, g))
			continue
		var occ := occupanti(a)
		if occ.size() == 1:
			var g: int = occ[0]
			var lim := limite(a, g) if g < np() else limite_base(a)
			var extra := pedine(a, g) - lim
			if extra > 0:
				if g == np():
					s["aree"][a]["p"][g] = lim
				else:
					_togli(a, g, extra)
		elif occ.size() > 1:
			var extra := totale(a) - limite_base(a)
			while extra > 0:
				# il più numeroso cede
				var mx := -1
				for g in occ:
					if mx < 0 or pedine(a, g) > pedine(a, mx):
						mx = g
				if mx == np():
					s["aree"][a]["p"][mx] = pedine(a, mx) - 1
				else:
					_togli(a, mx, 1)
				extra -= 1

## Alla fine delle calamità i barbari non possono superare il limite dell'area
func togli_eccedenze_barbari() -> void:
	var B := np()
	for a in s["in_gioco"]:
		var b := pedine(a, B)
		if b > 0:
			var lim := 0 if citta(a) >= 0 else limite_base(a)
			if b > lim:
				s["aree"][a]["p"][B] = lim

## Controllo del sostegno: 2 pedine sulla mappa per ogni città. bloccate: pedine che non contano (rivolta degli schiavi)
func controlla_sostegno(bloccate: Dictionary = {}) -> void:
	for g in ordine_ast():
		var sic := 0
		while sic < 20:
			sic += 1
			var cit := citta_di(g)
			if cit.is_empty():
				break
			var sost := pedine_tot(g) - int(bloccate.get(g, 0))
			if sost >= 2 * cit.size():
				break
			# prima le città nuove; fra queste quella che lascia più pedine
			var candidati: Array = []
			for a in cit:
				if s["aree"][a]["cn"]:
					candidati.append(a)
			if candidati.is_empty():
				candidati = cit
			candidati.sort_custom(func(x, y): return limite_base(x) > limite_base(y))
			var a: int = candidati[0]
			riduci_citta(a)
			_log(g, "%s non sostiene tutte le sue città: una è ridotta." % nome(g), "male")
		# se non ci sono più pedine in riserva, le città non sostenute spariscono (regola 26.41)

# ------------------------------------------------------------------- 9. CARTE COMMERCIO
func _fase_carte() -> void:
	if int(s["sub"]) == 0:
		var l: Array = range(np())
		l.sort_custom(func(x, y):
			var cx := n_citta(x)
			var cy := n_citta(y)
			if cx != cy:
				return cx < cy
			return x < y)
		s["ordine"] = l
		s["cur"] = 0
		s["sub"] = 1
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		if not s.get("pescato", {}).has(str(g)):
			var nc := n_citta(g)
			var prese := 0
			for lv in mini(nc, 9):
				var st: Array = s["mazzi"][lv]
				if st.is_empty():
					continue
				var c: String = st.pop_front()
				s["g"][g]["mano"].append(c)
				prese += 1
			if not s.has("pescato"):
				s["pescato"] = {}
			s["pescato"][str(g)] = true
			if prese > 0:
				_log(g, "%s prende %s." % [nome(g), Util.plurale(prese, "carta commercio", "carte commercio")])
				_evento({"e": "pesca", "g": g, "n": prese})
		if int(s["g"][g]["tesoro"]) >= 18 and not s["mazzi"][8].is_empty():
			_chiedi({"tipo": "oro", "g": g})
			return
		s["cur"] = int(s["cur"]) + 1
	s.erase("pescato")
	_vai("commercio")

func _azione_oro(g: int, a: Dictionary) -> String:
	var n := int(a.get("n", 0))
	if n * 18 > int(s["g"][g]["tesoro"]):
		return "Ogni carta costa 18 pedine del Tesoro."
	for k in n:
		if s["mazzi"][8].is_empty():
			break
		s["g"][g]["mano"].append(s["mazzi"][8].pop_front())
		s["g"][g]["tesoro"] = int(s["g"][g]["tesoro"]) - 18
		s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) + 18
	if n > 0:
		_log(g, "%s compra %s dal mazzo IX." % [nome(g), Util.plurale(n, "carta", "carte")])
	s["attesa"] = {}
	s["cur"] = int(s["cur"]) + 1
	return ""

# ------------------------------------------------------------------- 10. COMMERCIO
## Proposta: {id, da, a, dare:[carte], dich:[tipo, tipo], chiedi_n, chiedi:[tipo, tipo], stato}
func _fase_commercio() -> void:
	if int(s["sub"]) == 0:
		s["sub"] = 1
		var chi: Array = []
		for g in np():
			if s["g"][g]["mano"].size() >= 3:
				chi.append(g)
		s["comm"] = {"proposte": [], "finito": [], "chi": chi, "n": 0, "giro": 0, "desideri": {}, "offerte": {}}
		for g in chi:
			s["comm"]["desideri"][str(g)] = desideri_automatici(g)
			# le IA dicono anche che cosa hanno da dare («ho sale, cerco grano»); le persone lo decidono da sé
			if s["g"][g]["tipo"] == "ia":
				s["comm"]["offerte"][str(g)] = offerte_automatiche(g)
		if chi.size() < 2:
			_chiudi_commercio()
			return
		_log(-1, "Si apre il commercio: ogni scambio è di almeno 3 carte per parte, due delle quali dichiarate.")
	var restano: Array = []
	for g in s["comm"]["chi"]:
		if not s["comm"]["finito"].has(g):
			restano.append(g)
	if restano.size() < 2 and _proposte_aperte().is_empty():
		_chiudi_commercio()
		return
	_chiedi({"tipo": "commercio", "tutti": restano})

## Le merci che g cerca: quelle di cui ha già più carte (le dichiara a tutti, come al tavolo)
func desideri_automatici(g: int) -> Array:
	var tipi := tipi_in_mano(g)
	var l: Array = []
	for t in tipi:
		if Dati.merci.has(t):
			l.append(t)
	l.sort_custom(func(a, b):
		var ga := Util.valore_serie(a, int(tipi[a]) + 1) - Util.valore_serie(a, int(tipi[a]))
		var gb := Util.valore_serie(b, int(tipi[b]) + 1) - Util.valore_serie(b, int(tipi[b]))
		return ga > gb)
	return l.slice(0, 3)

## Le merci che g è disposto a dare: quelle che non sta collezionando, a partire da quelle che gli costano meno
func offerte_automatiche(g: int) -> Array:
	var tipi := tipi_in_mano(g)
	var cerca := desideri_automatici(g)
	var l: Array = []
	for t in tipi:
		if Dati.merci.has(t) and not cerca.has(t):
			l.append(t)
	l.sort_custom(func(a, b):
		var pa := Util.valore_serie(a, int(tipi[a])) - Util.valore_serie(a, int(tipi[a]) - 1)
		var pb := Util.valore_serie(b, int(tipi[b])) - Util.valore_serie(b, int(tipi[b]) - 1)
		return pa < pb)
	return l.slice(0, 5)

func _proposte_aperte() -> Array:
	var r: Array = []
	for p in s["comm"].get("proposte", []):
		if p["stato"] == "aperta":
			r.append(p)
	return r

func scambiabile(c: String) -> bool:
	if not Dati.e_calamita(c):
		return true
	return bool(Dati.calamita[Dati.tipo_carta(c)]["scambiabile"])

func tipi_in_mano(g: int) -> Dictionary:
	var r := {}
	for c in s["g"][g]["mano"]:
		var t := Dati.tipo_carta(c)
		r[t] = int(r.get(t, 0)) + 1
	return r

func _azione_proponi(g: int, a: Dictionary) -> String:
	var verso := int(a.get("a", -1))
	var dare: Array = a.get("dare", [])
	var dich: Array = a.get("dich", [])
	var chiedi: Array = a.get("chiedi", [])
	var chiedi_n := int(a.get("chiedi_n", 3))
	if verso < 0 or verso >= np() or verso == g:
		return "Scegli con chi commerciare."
	if not s["comm"]["chi"].has(verso):
		return "%s non ha abbastanza carte per commerciare." % nome(verso)
	if dare.size() < 3 or chiedi_n < 3:
		return "Ogni scambio ha almeno 3 carte per parte."
	for c in dare:
		if not s["g"][g]["mano"].has(c):
			return "Non hai quella carta."
		if not scambiabile(c):
			return "Questa calamità non si può scambiare."
	if dich.size() != 2 or chiedi.size() != 2:
		return "Bisogna dichiarare due carte che dai e due che chiedi."
	# le due dichiarate devono essere davvero fra quelle date
	var resto: Array = dare.duplicate()
	for t in dich:
		var trovata := false
		for c in resto:
			if Dati.tipo_carta(c) == t and not Dati.e_calamita(c):
				resto.erase(c)
				trovata = true
				break
		if not trovata:
			return "Le due carte dichiarate devono essere davvero fra quelle che dai."
	s["comm"]["n"] = int(s["comm"]["n"]) + 1
	var p := {"id": int(s["comm"]["n"]), "da": g, "a": verso, "dare": dare.duplicate(), "dich": dich.duplicate(),
		"chiedi_n": chiedi_n, "chiedi": chiedi.duplicate(), "stato": "aperta"}
	s["comm"]["proposte"].append(p)
	_evento({"e": "proposta", "da": g, "a": verso})
	return ""

func _trova_proposta(id: int) -> Dictionary:
	for p in s["comm"]["proposte"]:
		if int(p["id"]) == id:
			return p
	return {}

## Chi riceve accetta dando le carte richieste (le due chieste + altre a scelta), o rifiuta
func _azione_rispondi(g: int, a: Dictionary) -> String:
	var p := _trova_proposta(int(a.get("id", -1)))
	if p.is_empty() or p["stato"] != "aperta" or int(p["a"]) != g:
		return "Proposta non più valida."
	if not a.get("accetta", false):
		p["stato"] = "rifiutata"
		return ""
	var da := int(p["da"])
	var carte: Array = a.get("carte", [])
	if carte.size() != int(p["chiedi_n"]):
		return "Devi dare esattamente %d carte." % p["chiedi_n"]
	var resto: Array = carte.duplicate()
	for t in p["chiedi"]:
		var ok := false
		for c in resto:
			if Dati.tipo_carta(c) == t and not Dati.e_calamita(c):
				resto.erase(c)
				ok = true
				break
		if not ok:
			return "Fra le carte che dai devono esserci le due richieste."
	for c in carte:
		if not s["g"][g]["mano"].has(c) or not scambiabile(c):
			return "Non puoi dare quella carta."
	for c in p["dare"]:
		if not s["g"][da]["mano"].has(c):
			p["stato"] = "annullata"
			return "Chi ha proposto non ha più quelle carte."
	for c in p["dare"]:
		s["g"][da]["mano"].erase(c)
		s["g"][g]["mano"].append(c)
		if Dati.e_calamita(c):
			s["dato_da"][c] = da
	for c in carte:
		s["g"][g]["mano"].erase(c)
		s["g"][da]["mano"].append(c)
		if Dati.e_calamita(c):
			s["dato_da"][c] = g
	p["stato"] = "fatta"
	p["ricevute"] = carte.duplicate()
	# le altre proposte che usano le stesse carte decadono
	for q in s["comm"]["proposte"]:
		if q["stato"] == "aperta":
			for c in q["dare"]:
				if not s["g"][int(q["da"])]["mano"].has(c):
					q["stato"] = "annullata"
					break
	_log(-1, "%s e %s si scambiano %d e %d carte." % [nome(da), nome(g), p["dare"].size(), carte.size()], "scambio")
	_evento({"e": "scambio", "da": da, "a": g})
	return ""

func _azione_ritira(g: int, a: Dictionary) -> String:
	var p := _trova_proposta(int(a.get("id", -1)))
	if not p.is_empty() and int(p["da"]) == g and p["stato"] == "aperta":
		p["stato"] = "ritirata"
	return ""

func _azione_fine_commercio(g: int) -> String:
	if not s["comm"]["finito"].has(g):
		s["comm"]["finito"].append(g)
	# le sue proposte aperte decadono, quelle rivolte a lui sono rifiutate
	for p in s["comm"]["proposte"]:
		if p["stato"] == "aperta" and (int(p["da"]) == g or int(p["a"]) == g):
			p["stato"] = "rifiutata"
	s["attesa"] = {}
	return ""

func _chiudi_commercio() -> void:
	s["attesa"] = {}
	_vai("calamita")

# ------------------------------------------------------------------- 12. CARTE CIVILTÀ
func credito(g: int, carta: String) -> int:
	var t := 0
	for c in s["g"][g]["civ"]:
		if s["g"][g]["civ_nuove"].has(c):
			continue
		t += int(Dati.civ[c]["crediti"].get(carta, 0))
	return t

func costo_netto(g: int, carta: String) -> int:
	return maxi(0, int(Dati.civ[carta]["costo"]) - credito(g, carta))

func acquistabile(g: int, carta: String) -> bool:
	if ha(g, carta):
		return false
	var pre = Dati.civ[carta]["pre"]
	if pre != null and pre != "":
		if not ha(g, pre) or s["g"][g]["civ_nuove"].has(pre):
			return false
	return true

## Le merci di g utilizzabili per pagare (non le carte Grano mostrate per la Carestia)
func merci_pagabili(g: int) -> Dictionary:
	var r := {}
	for c in s["g"][g]["mano"]:
		if Dati.e_calamita(c) or s["g"][g]["grano_mostrato"].has(c):
			continue
		var t := Dati.tipo_carta(c)
		if not r.has(t):
			r[t] = []
		r[t].append(c)
	return r

## Valore della mano per il pagamento, con le Miniere su una serie
func valore_mano(g: int) -> int:
	var tipi := merci_pagabili(g)
	var tot := 0
	var bonus := 0
	for t in tipi:
		var n: int = tipi[t].size()
		tot += Util.valore_serie(t, n)
		if ha(g, "miniere") and Dati.merci[t]["miniera"]:
			bonus = maxi(bonus, Util.valore_serie(t, n + 1) - Util.valore_serie(t, n))
	return tot + bonus

## Il pagamento migliore per un insieme di carte Civiltà: {ok, carte:[carte commercio], tesoro, avanzo, miniere}
## tesoro_prima: usa il Tesoro prima delle carte merce (per rimettere pedine in riserva)
func pagamento(g: int, carte: Array, tesoro_prima := false) -> Dictionary:
	var dovuto := 0
	for c in carte:
		dovuto += costo_netto(g, c)
	var tesoro := int(s["g"][g]["tesoro"])
	if dovuto == 0:
		return {"ok": true, "carte": [], "tesoro": 0, "avanzo": 0, "dovuto": 0, "miniere": ""}
	var tipi := merci_pagabili(g)
	var chiavi: Array = tipi.keys()
	# combinazioni: per ogni tipo quante carte dare (0..n). Si cerca il minimo avanzo, poi meno carte.
	var opzioni: Array = []  # [valore, carte usate, miniere]
	opzioni.append([0, [], ""])
	for t in chiavi:
		var nuove: Array = []
		var lista: Array = tipi[t]
		for o in opzioni:
			for k in range(lista.size() + 1):
				var v: int = int(o[0]) + Util.valore_serie(t, k)
				nuove.append([v, o[1] + lista.slice(0, k), o[2], t, k])
		# potatura: per ogni valore tiene la versione con meno carte
		var mappa := {}
		for x in nuove:
			var key := int(x[0])
			if not mappa.has(key) or x[1].size() < mappa[key][1].size():
				mappa[key] = [x[0], x[1], x[2]]
		opzioni = mappa.values()
		if opzioni.size() > 4000:
			opzioni.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
			opzioni = opzioni.slice(0, 4000)
	var best := {}
	for o in opzioni:
		var v := int(o[0])
		var usate: Array = o[1]
		var bonus := 0
		var mt := ""
		if ha(g, "miniere") and not s["g"][g]["miniere_usata"]:
			var cont := {}
			for c in usate:
				var t2 := Dati.tipo_carta(c)
				cont[t2] = int(cont.get(t2, 0)) + 1
			for t2 in cont:
				if Dati.merci[t2]["miniera"]:
					var b := Util.valore_serie(t2, int(cont[t2]) + 1) - Util.valore_serie(t2, int(cont[t2]))
					if b > bonus:
						bonus = b
						mt = t2
		v += bonus
		var dal_tesoro := maxi(0, dovuto - v)
		if dal_tesoro > tesoro:
			continue
		var avanzo := maxi(0, v - dovuto)
		var chiave := avanzo * 100 + usate.size() * 3 + (-dal_tesoro * 4 if tesoro_prima else dal_tesoro)
		if best.is_empty() or chiave < int(best["k"]):
			best = {"k": chiave, "ok": true, "carte": usate, "tesoro": dal_tesoro, "avanzo": avanzo, "dovuto": dovuto, "miniere": mt}
	if best.is_empty():
		return {"ok": false, "dovuto": dovuto}
	return best

func _fase_civilta() -> void:
	if int(s["sub"]) == 0:
		s["ordine"] = ordine_ast()
		s["cur"] = 0
		s["sub"] = 1
	var o: Array = s["ordine"]
	while int(s["cur"]) < o.size():
		var g: int = o[s["cur"]]
		var puo := false
		for c in Dati.civ:
			if acquistabile(g, c):
				var p := pagamento(g, [c])
				if p["ok"]:
					puo = true
					break
		if puo:
			_chiedi({"tipo": "civilta", "g": g})
			return
		_scarta_eccesso(g)
		s["cur"] = int(s["cur"]) + 1
	_restituisci_carte()
	_vai("ast")

func _azione_compra(g: int, a: Dictionary) -> String:
	var carte: Array = a.get("carte", [])
	for c in carte:
		if not Dati.civ.has(c) or not acquistabile(g, c):
			return "Non puoi comprare %s." % (Dati.civ[c]["nome"] if Dati.civ.has(c) else c)
	if not carte.is_empty():
		var p := pagamento(g, carte, bool(a.get("tesoro_prima", false)))
		if not p["ok"]:
			return "Non hai abbastanza merci e Tesoro per queste carte."
		if not s.has("scarti"):
			s["scarti"] = []
		for c in p["carte"]:
			s["g"][g]["mano"].erase(c)
			s["scarti"].append(c)
		s["g"][g]["tesoro"] = int(s["g"][g]["tesoro"]) - int(p["tesoro"])
		s["g"][g]["riserva"] = int(s["g"][g]["riserva"]) + int(p["tesoro"])
		if p["miniere"] != "":
			s["g"][g]["miniere_usata"] = true
		var nomi: Array = []
		for c in carte:
			s["g"][g]["civ"].append(c)
			s["g"][g]["civ_nuove"].append(c)
			nomi.append(Dati.civ[c]["nome"])
		_log(g, "%s acquista %s." % [nome(g), ", ".join(nomi)], "civ")
		_evento({"e": "civ", "g": g, "carte": carte})
	_scarta_eccesso(g, a.get("tieni", []))
	s["attesa"] = {}
	s["cur"] = int(s["cur"]) + 1
	return ""

## Tiene al massimo 8 carte merce: scarta quelle che valgono meno (o tiene quelle indicate)
func _scarta_eccesso(g: int, tieni: Array = []) -> void:
	var mano: Array = s["g"][g]["mano"]
	var merci: Array = []
	for c in mano:
		if not Dati.e_calamita(c):
			merci.append(c)
	if merci.size() <= 8:
		return
	var scelte: Array = []
	if tieni.size() == 8:
		scelte = tieni
	else:
		scelte = migliori_otto(merci)
	var via := 0
	for c in merci:
		if not scelte.has(c):
			mano.erase(c)
			if not s.has("scarti"):
				s["scarti"] = []
			s["scarti"].append(c)
			via += 1
	if via > 0:
		_log(g, "%s rende %s in più." % [nome(g), Util.plurale(via, "carta", "carte")])

func migliori_otto(merci: Array) -> Array:
	var per_tipo := {}
	for c in merci:
		var t := Dati.tipo_carta(c)
		if not per_tipo.has(t):
			per_tipo[t] = []
		per_tipo[t].append(c)
	var tenute: Array = []
	# aggiunge una carta alla volta, quella che aumenta di più il valore
	var conta := {}
	for k in 8:
		var best := ""
		var bv := -1
		for t in per_tipo:
			var n := int(conta.get(t, 0))
			if n >= per_tipo[t].size():
				continue
			var guad := Util.valore_serie(t, n + 1) - Util.valore_serie(t, n)
			if guad > bv:
				bv = guad
				best = t
		if best == "":
			break
		tenute.append(per_tipo[best][int(conta.get(best, 0))])
		conta[best] = int(conta.get(best, 0)) + 1
	return tenute

func _restituisci_carte() -> void:
	# le carte usate, scartate e le calamità del turno tornano in fondo ai loro mazzi
	var scarti: Array = s.get("scarti", [])
	var cal_non: Array = []
	var per_liv := {}
	for c in scarti:
		if Dati.e_calamita(c) and not scambiabile(c):
			cal_non.append(c)
			continue
		var lv := Dati.livello_carta(c)
		if not per_liv.has(lv):
			per_liv[lv] = []
		per_liv[lv].append(c)
	for lv in per_liv:
		var l: Array = per_liv[lv]
		_mescola(l)
		s["mazzi"][lv - 1].append_array(l)
	for c in cal_non:
		s["mazzi"][Dati.livello_carta(c) - 1].append(c)
	s["scarti"] = []
	s["dato_da"] = {}

# ------------------------------------------------------------------- 13. AST
func requisiti(g: int, casella: int) -> Dictionary:
	var cs: Dictionary = Dati.nazioni[Dati.naz_idx[naz(g)]]["caselle"][casella]
	var e := int(cs["e"])
	var r := {"e": e, "citta": [0, 2, 3, 4, 5][e], "punti": int(cs["p"])}
	if e == 2:
		r["gruppi"] = 3
	if e == 3:
		r["gruppi"] = 5
		r["carte"] = 9
	return r

func puo_avanzare(g: int) -> bool:
	var pos := int(s["g"][g]["ast"])
	if pos >= 16:
		return false
	var r := requisiti(g, pos + 1)
	var attuale := int(requisiti(g, pos)["e"])
	if n_citta(g) < int(r["citta"]):
		return false
	if int(r["e"]) > attuale:
		if r.has("gruppi") and gruppi_civ(g).size() < int(r["gruppi"]):
			return false
		if r.has("carte") and s["g"][g]["civ"].size() < int(r["carte"]):
			return false
	if int(r["punti"]) > 0 and punti_civ(g) < int(r["punti"]):
		return false
	return true

func _fase_ast() -> void:
	var arrivato := false
	for g in np():
		var pos := int(s["g"][g]["ast"])
		if puo_avanzare(g):
			s["g"][g]["ast"] = pos + 1
			if pos + 1 >= 16:
				arrivato = true
				_log(g, "%s raggiunge la fine della tabella AST!" % nome(g), "civ")
		elif n_citta(g) == 0 and pos > 0 and int(requisiti(g, pos)["e"]) > 0:
			s["g"][g]["ast"] = pos - 1
			_log(g, "%s non ha città e arretra sulla tabella AST." % nome(g), "male")
	_istantanea("fine turno")
	_evento({"e": "ast"})
	var limite_turni := int(s.get("turni_max", 0))
	if arrivato or (limite_turni > 0 and int(s["turno"]) >= limite_turni):
		_fine_partita()
		return
	s["fase"] = "partenza"
	s["sub"] = 0

func punteggio(g: int) -> Dictionary:
	var civ := punti_civ(g)
	var merci := 0
	var tipi := tipi_in_mano(g)
	for t in tipi:
		if Dati.merci.has(t):
			merci += Util.valore_serie(t, int(tipi[t]))
	var tes := int(s["g"][g]["tesoro"])
	var ast := int(s["g"][g]["ast"]) * 100
	var cit := n_citta(g) * 50
	return {"civ": civ, "merci": merci, "tesoro": tes, "ast": ast, "citta": cit, "tot": civ + merci + tes + ast + cit}

func _fine_partita() -> void:
	s["fine"] = true
	s["fase"] = "fine"
	var pt: Array = []
	for g in np():
		var p := punteggio(g)
		p["g"] = g
		pt.append(p)
	pt.sort_custom(func(a, b): return int(a["tot"]) > int(b["tot"]))
	s["punteggi"] = pt
	_log(-1, "Fine della partita! Vince %s con %d punti." % [nome(int(pt[0]["g"])), pt[0]["tot"]], "fine")
	s["attesa"] = {}

# =====================================================================================
# AZIONI DEI GIOCATORI
# =====================================================================================

## Esegue l'azione del giocatore g. Restituisce "" se va bene, altrimenti il motivo.
func azione(g: int, a: Dictionary) -> String:
	var k: String = a.get("k", "")
	var at: Dictionary = s["attesa"]
	var err := ""
	if s["fine"]:
		return "La partita è finita."
	if not in_attesa_di(g):
		return "Non è il tuo momento."
	var tipo: String = at.get("tipo", "")
	match k:
		"partenza":
			err = _azione_partenza(g, a) if tipo == "partenza" else "Non ora."
		"tasse":
			err = _azione_tasse(g, a) if tipo == "tasse" else "Non ora."
		"navi":
			err = _azione_navi(g, a) if tipo == "navi" else "Non ora."
		"mossa":
			err = _azione_mossa(g, a) if tipo == "movimento" else "Non ora."
		"fine_movimento":
			err = _azione_fine_movimento(g) if tipo == "movimento" else "Non ora."
		"costruisci":
			err = _azione_costruisci(g, a) if tipo == "citta" else "Non ora."
		"fine_citta":
			err = _azione_fine_citta(g) if tipo == "citta" else "Non ora."
		"oro":
			err = _azione_oro(g, a) if tipo == "oro" else "Non ora."
		"proponi":
			err = _azione_proponi(g, a) if tipo == "commercio" else "Non ora."
		"rispondi":
			err = _azione_rispondi(g, a) if tipo == "commercio" else "Non ora."
		"ritira":
			err = _azione_ritira(g, a) if tipo == "commercio" else "Non ora."
		"fine_commercio":
			err = _azione_fine_commercio(g) if tipo == "commercio" else "Non ora."
		"compra":
			err = _azione_compra(g, a) if tipo == "civilta" else "Non ora."
		"scelta":
			err = Calamita.azione(self, g, a) if tipo.begins_with("cal_") or tipo == "monoteismo" else "Non ora."
		_:
			err = "Azione sconosciuta."
	if err == "":
		var reg := a.duplicate()
		reg["g"] = g
		reg["t"] = s["turno"]
		s["azioni"].append(reg)
	return err

## Per la pagina del telefono: mosse possibili, città costruibili, costi delle carte Civiltà
func aiuti_telefono(g: int) -> Dictionary:
	var at: Dictionary = s["attesa"]
	var t := {"val": valore_mano(g), "punti": punteggio(g)}
	if not in_attesa_di(g):
		return t
	match at.get("tipo", ""):
		"movimento":
			var mv := {}
			for a in aree_di(g):
				var l := libere(a, g)
				if l > 0:
					mv[str(a)] = {"l": l, "d": destinazioni(g, a)}
			t["mov"] = mv
		"citta":
			t["cb"] = costruibili(g)
		"navi":
			t["nav"] = aree_navali(g)
		"civilta":
			var cv := {}
			for c in Dati.ordine_civ:
				cv[c] = [costo_netto(g, c), acquistabile(g, c)]
			t["civ"] = cv
	return t
