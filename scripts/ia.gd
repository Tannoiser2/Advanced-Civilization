class_name IA
extends RefCounted
## Giocatori artificiali. Le priorità delle carte Civiltà vengono dalla «Gamer's Guide» del regolamento
## (Ceramica presto contro la Carestia, carte a doppio gruppo convenienti, Tessitura tardi tranne Creta,
## Agricoltura per Creta e Africa, Architettura in alto, Medicina a fine partita...).
## forza: 1 = principiante, 2 = esperto, 3 = maestro (più aggressivo, scarica meglio le calamità).

const PRIORITA := {"ceramica": 9, "misticismo": 9, "teatro": 7, "musica": 6, "tessitura": 3, "metallurgia": 4,
	"agricoltura": 5, "astronomia": 6, "ingegneria": 7, "architettura": 8, "monetazione": 6, "scrittura": 5,
	"deismo": 5, "illuminazione": 6, "matematica": 4, "medicina": 3, "strade": 3, "miniere": 3, "diritto": 5,
	"democrazia": 5, "filosofia": 6, "esercito": 2, "monoteismo": 8, "teologia": 6}

## Decide e gioca per il giocatore g. Restituisce true se ha fatto qualcosa.
static func gioca(m: Motore, g: int) -> bool:
	var at := m.attesa()
	if at.is_empty() or not m.in_attesa_di(g):
		return false
	var forza := int(m.s["g"][g].get("forza", 2))
	match at["tipo"]:
		"partenza":
			m.azione(g, {"k": "partenza", "area": scegli_partenza(m, g, at["aree"])})
		"tasse":
			var nc := int(at["citta"])
			var ris := int(m.s["g"][g]["riserva"])
			var al := 2
			if ris >= 3 * nc + 12 and m.s["turno"] > 6:
				al = 3
			elif ris < 2 * nc:
				al = 1
			m.azione(g, {"k": "tasse", "aliquota": al})
		"navi":
			m.azione(g, decidi_navi(m, g))
		"movimento":
			muovi(m, g, forza)
			m.azione(g, {"k": "fine_movimento"})
		"citta":
			costruisci(m, g)
			m.azione(g, {"k": "fine_citta"})
		"oro":
			var n := 0
			if int(m.s["g"][g]["tesoro"]) >= 50:
				n = 1
			m.azione(g, {"k": "oro", "n": n})
		"commercio":
			commercia(m, g, forza)
		"civilta":
			# con poche pedine in riserva si paga col Tesoro, così le pedine tornano disponibili
			var tp := int(m.s["g"][g]["riserva"]) < 2 * m.n_citta(g) + 8
			var compra := scegli_civilta(m, g, forza, tp)
			m.azione(g, {"k": "compra", "carte": compra, "tesoro_prima": tp})
		"monoteismo":
			var best := -1
			var bv := 0
			for a in at["aree"]:
				var v := m.totale(a) + (8 if m.citta(a) >= 0 else 0)
				if v > bv:
					bv = v
					best = a
			m.azione(g, {"k": "scelta", "area": best})
		_:
			return false
	return true

# =====================================================================================
# PARTENZA
# =====================================================================================

static func valore_zona(m: Motore, a: int) -> float:
	var v := float(m.limite_base(a)) * 2.0 + (4.0 if m.sito(a) != "" else 0.0)
	for b in m.adiacenti(a):
		v += float(m.limite_base(b)) + (2.0 if m.sito(b) != "" else 0.0)
		if not m.occupanti(b).is_empty():
			v -= 2.0
	return v

static func scegli_partenza(m: Motore, g: int, aree: Array) -> int:
	var best: int = aree[0]
	var bv := -1e9
	for a in aree:
		var v := valore_zona(m, a)
		for h in m.np():
			if h != g and m.pedine(a, h) > 0:
				v -= 10.0
		v += m.rng.randf() * 0.5
		if v > bv:
			bv = v
			best = a
	return best

# =====================================================================================
# NAVI
# =====================================================================================

static func decidi_navi(m: Motore, g: int) -> Dictionary:
	var mie := m.navi_di(g)
	var nuove: Array = []
	var vuole := 0
	var naz: String = m.s["g"][g]["naz"]
	var turno := int(m.s["turno"])
	if naz == "creta":
		vuole = 1 if turno < 4 else 2
	elif turno >= 3:
		# servono navi se a terra non c'è più spazio libero
		var libere_terra := 0
		for a in m.aree_di(g):
			for b in m.adiacenti(a):
				if m.occupanti(b).is_empty() and m.citta(b) < 0:
					libere_terra += 1
		vuole = 1 if libere_terra < 3 else 0
		if turno > 10 and m.n_citta(g) >= 3:
			vuole = maxi(vuole, 1)
	if mie.size() < vuole:
		var navali := m.aree_navali(g)
		navali.sort_custom(func(a, b): return m.pedine(a, g) > m.pedine(b, g))
		for a in navali:
			if nuove.size() + mie.size() >= vuole:
				break
			if m.pedine(a, g) >= 3 or int(m.s["g"][g]["tesoro"]) >= 2:
				nuove.append(a)
	var d := {"k": "navi", "tieni": mie, "nuove": nuove}
	# controlla che sia pagabile, altrimenti niente navi nuove
	var prova := m.s.duplicate(true)
	var err := m._azione_navi(g, d)
	m.s = prova
	if err != "":
		d["nuove"] = []
		prova = m.s.duplicate(true)
		err = m._azione_navi(g, d)
		m.s = prova
		if err != "":
			d["tieni"] = []
	return d

# =====================================================================================
# MOVIMENTO
# =====================================================================================

static func _nemici_in(m: Motore, a: int, g: int) -> int:
	var t := 0
	for h in m.occupanti(a):
		if h != g:
			t += m.pedine(a, h)
	var c := m.citta(a)
	if c >= 0 and c != g:
		t += 50
	return t

static func muovi(m: Motore, g: int, forza: int) -> void:
	var sic := 0
	# 1. città: radunare 6 pedine sui siti (i «cantieri» non si toccano più in questo turno)
	var cantieri: Array = []
	while sic < 12:
		sic += 1
		if not _piano_citta(m, g, cantieri):
			break
	# 1b. città senza sito (12 pedine) dove le pedine abbondano
	_piano_citta_grande(m, g, cantieri)
	# 2. attacchi (esperti e maestri): città nemiche deboli
	if forza >= 2:
		_attacchi(m, g, forza, cantieri)
	# 2b. preparare le città del turno dopo: le pedine lontane si avvicinano ai siti liberi
	var obiettivi := _avvicina(m, g, cantieri)
	# 3. le pedine oltre il limite vanno nelle aree vicine vuote o con spazio
	_sfoga_eccedenze(m, g, forza, cantieri)
	# 4. espansione: una pedina nelle aree vuote vicine (non da chi prepara una città)
	_espandi(m, g, obiettivi + cantieri)
	# 5. via mare
	_viaggi_per_mare(m, g, cantieri)
	# 6. riserva: se non basterà per le tasse, le pedine in più entrano nelle città (tornano in riserva)
	_proteggi_riserva(m, g, cantieri)

static func _sorgenti(m: Motore, g: int, verso: int, escludi: Array) -> Array:
	var r: Array = []
	for a in m.aree_di(g):
		if a == verso or escludi.has(a):
			continue
		var f := m.libere(a, g)
		if f <= 0:
			continue
		var dest := m.destinazioni(g, a)
		if dest.has(verso) and dest[verso] != "mare":
			r.append(a)
	return r

## Pedine che resteranno sulla mappa dopo le eccedenze (quelle oltre il limite e quelle nelle città se ne vanno)
static func sostegno_dopo(m: Motore, g: int, escludi: int = -1) -> int:
	var t := 0
	for a in m.aree_di(g):
		if a == escludi or m.citta(a) >= 0:
			continue
		var lim := m.limite(a, g)
		if m.occupanti(a).size() > 1:
			lim = mini(lim, maxi(0, m.limite_base(a) - (m.totale(a) - m.pedine(a, g))))
		t += mini(m.pedine(a, g), lim)
	return t

## All'inizio conviene allargarsi e raddoppiare: le prime città arrivano quando ci sono abbastanza pedine
## per farne più d'una e sostenerle, o quando la tabella AST sta per chiederle.
static func _aspetta_prime_citta(m: Motore, g: int) -> bool:
	var soglia := 24
	if soglia <= 0 or m.n_citta(g) > 0:
		return false
	if m.pedine_tot(g) >= soglia:
		return false
	# la casella AST che chiede 2 città
	var pos := int(m.s["g"][g]["ast"])
	for k in range(pos + 1, mini(17, pos + 3)):
		if int(m.requisiti(g, k)["citta"]) >= 2:
			return false
	return true

static func _piano_citta(m: Motore, g: int, cantieri: Array) -> bool:
	if int(m.s["g"][g]["citta_r"]) <= 0:
		return false
	if _aspetta_prime_citta(m, g):
		return false
	var cand: Array = []
	for a in m.s["in_gioco"]:
		if not m.e_terra(a) or m.citta(a) >= 0 or m.sito(a) == "":
			continue
		if _nemici_in(m, a, g) > 0:
			continue
		if cantieri.has(a):
			continue
		var qui := m.pedine(a, g)
		if qui >= 6:
			cantieri.append(a)
			continue
		var serve := 6 - qui
		var disp := 0
		for b in _sorgenti(m, g, a, cantieri):
			disp += m.libere(b, g)
		if disp < serve:
			continue
		# sostegno: dopo la città (e dopo le eccedenze) servono 2 pedine per ogni città
		if sostegno_dopo(m, g, a) - serve < 2 * (m.n_citta(g) + 1) + 3:
			continue
		cand.append([a, serve, float(m.limite_base(a)) + (2.0 if m.sito(a) == "nero" else 0.0) - float(serve) * 0.3])
	if cand.is_empty():
		return false
	cand.sort_custom(func(x, y): return float(x[2]) > float(y[2]))
	var a: int = cand[0][0]
	var serve: int = cand[0][1]
	cantieri.append(a)
	var srcs := _sorgenti(m, g, a, cantieri)
	# prima chi ha pedine in eccesso, poi chi non ha un sito da difendere, poi chi ne ha di più
	srcs.sort_custom(func(x, y):
		var ex := m.pedine(x, g) - m.limite(x, g)
		var ey := m.pedine(y, g) - m.limite(y, g)
		if ex != ey:
			return ex > ey
		var sx := 1 if m.sito(x) != "" else 0
		var sy := 1 if m.sito(y) != "" else 0
		if sx != sy:
			return sx < sy
		return m.libere(x, g) > m.libere(y, g))
	# prima passata lasciando una pedina, poi anche svuotando
	for lasciare in [1, 0]:
		for b in srcs:
			if serve <= 0:
				break
			var lascia: int = 0 if m.pedine(b, g) > m.limite(b, g) else int(lasciare)
			var n := mini(serve, m.libere(b, g) - lascia)
			if n > 0 and m.azione(g, {"k": "mossa", "da": b, "a": a, "n": n}) == "":
				serve -= n
	return true

## Siti liberi che non si raggiungono in un turno: le pedine a due passi entrano nelle aree vicine al sito
## (senza superare il limite, così non si perdono), pronte per la città del turno dopo.
static func _avvicina(m: Motore, g: int, cantieri: Array) -> Array:
	var obiettivi: Array = []
	if int(m.s["g"][g]["citta_r"]) <= 0:
		return obiettivi
	var cand: Array = []
	var mie := m.aree_di(g)
	var visti := {}
	for a in mie:
		for b in [a] + m.adiacenti(a) + _a_due_passi(m, a):
			if visti.has(b):
				continue
			visti[b] = true
			if cantieri.has(b) or not m.in_gioco(b) or not m.e_terra(b) or m.citta(b) >= 0 or m.sito(b) == "" or _nemici_in(m, b, g) > 0:
				continue
			var vicino := m.pedine(b, g)
			for c in m.adiacenti(b):
				if _nemici_in(m, c, g) == 0:
					vicino += m.pedine(c, g)
			var lontano := 0
			for c in _a_due_passi(m, b):
				if _nemici_in(m, c, g) == 0 and m.citta(c) != g:
					lontano += maxi(0, m.pedine(c, g) - 1)
			if vicino + lontano < 7:
				continue
			cand.append([b, float(m.limite_base(b)) + float(vicino) * 0.5])
	cand.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
	for k in mini(2, cand.size()):
		var b: int = cand[k][0]
		obiettivi.append(b)
		var manca := 7 - m.pedine(b, g)
		for c in m.adiacenti(b):
			if _nemici_in(m, c, g) == 0:
				manca -= m.pedine(c, g)
		if manca <= 0:
			continue
		for c in m.adiacenti(b):
			if manca <= 0:
				break
			if not m.in_gioco(c) or not m.e_terra(c) or _nemici_in(m, c, g) > 0 or m.citta(c) >= 0:
				continue
			var spazio := m.limite(c, g) - m.pedine(c, g)
			if spazio <= 0:
				continue
			for d in m.adiacenti(c):
				if spazio <= 0 or manca <= 0:
					break
				if d == b or cantieri.has(d) or m.pedine(d, g) <= 0 or m.citta(d) == g:
					continue
				var lascia := 0 if m.pedine(d, g) > m.limite(d, g) else 1
				if m.sito(d) != "" and m.citta(d) < 0:
					lascia = maxi(lascia, mini(m.pedine(d, g), 2))
				var n := mini(mini(m.libere(d, g) - lascia, spazio), manca)
				if n > 0 and m.destinazioni(g, d).get(c, "") in ["terra", "strade"]:
					if m.azione(g, {"k": "mossa", "da": d, "a": c, "n": n}) == "":
						spazio -= n
						manca -= n
	return obiettivi

static func _a_due_passi(m: Motore, a: int) -> Array:
	var r: Array = []
	var vic := m.adiacenti(a)
	for b in vic:
		for c in m.adiacenti(b):
			if c != a and not vic.has(c) and not r.has(c):
				r.append(c)
	return r

## Città senza sito: servono 12 pedine (le eccedenze si perderebbero comunque).
static func _piano_citta_grande(m: Motore, g: int, cantieri: Array) -> void:
	if int(m.s["g"][g]["citta_r"]) <= 0:
		return
	var best := -1
	var bv := 0.0
	for a in m.aree_di(g):
		if cantieri.has(a) or not m.e_terra(a) or m.citta(a) >= 0 or m.sito(a) != "" or _nemici_in(m, a, g) > 0:
			continue
		var qui := m.pedine(a, g)
		var disp := 0
		for b in _sorgenti(m, g, a, cantieri):
			disp += maxi(0, m.libere(b, g) - (0 if m.pedine(b, g) > m.limite(b, g) else 1))
		if qui + disp < 12:
			continue
		if sostegno_dopo(m, g, a) - (12 - qui) < 2 * (m.n_citta(g) + 1) + 1:
			continue
		var v := float(qui + disp) + float(m.limite_base(a))
		if v > bv:
			bv = v
			best = a
	if best < 0:
		return
	var serve := 12 - m.pedine(best, g)
	cantieri.append(best)
	var srcs := _sorgenti(m, g, best, cantieri)
	srcs.sort_custom(func(x, y): return m.pedine(x, g) - m.limite(x, g) > m.pedine(y, g) - m.limite(y, g))
	for b in srcs:
		if serve <= 0:
			break
		var lascia := 0 if m.pedine(b, g) > m.limite(b, g) else 1
		var n := mini(serve, m.libere(b, g) - lascia)
		if n > 0 and m.azione(g, {"k": "mossa", "da": b, "a": best, "n": n}) == "":
			serve -= n

static func _attacchi(m: Motore, g: int, forza: int, cantieri: Array = []) -> void:
	for a in m.aree_di(g):
		if cantieri.has(a):
			continue
		var f := m.libere(a, g)
		if f < 7:
			continue
		for b in m.adiacenti(a):
			var c := m.citta(b)
			if c < 0 or c == g:
				continue
			var serve := 7
			var ing := m.ha(g, "ingegneria")
			var ding := c < m.np() and m.ha(c, "ingegneria")
			if ing and not ding:
				serve = 6
			elif ding and not ing:
				serve = 8
			var difesa := m.totale(b)
			var margine := 2 if forza >= 3 else 4
			if f < serve + difesa + margine:
				continue
			# conviene se restano abbastanza pedine per le proprie città
			if m.pedine_tot(g) - f < 2 * m.n_citta(g):
				continue
			if forza < 3 and c < m.np() and Calamita._forza(m, c) < Calamita._forza(m, g):
				continue  # l'esperto attacca solo chi è più avanti (o i pirati)
			m.azione(g, {"k": "mossa", "da": a, "a": b, "n": f})
			break

static func _sfoga_eccedenze(m: Motore, g: int, forza: int, cantieri: Array = []) -> void:
	for a in m.aree_di(g):
		if m.citta(a) == g or cantieri.has(a):
			continue
		var extra := mini(m.pedine(a, g) - m.limite(a, g), m.libere(a, g))
		if extra <= 0:
			continue
		var dest := m.destinazioni(g, a)
		var opzioni: Array = []
		for b in dest:
			if dest[b] == "mare":
				continue
			var nem := _nemici_in(m, b, g)
			var spazio := m.limite(b, g) - m.pedine(b, g)
			var v := 0.0
			if nem == 0 and m.citta(b) < 0:
				if spazio <= 0:
					continue
				v = float(spazio) * 2.0 + float(m.limite_base(b)) + (3.0 if m.sito(b) != "" else 0.0)
				if m.pedine(b, g) == 0:
					v += 3.0
			elif nem > 0 and nem < 50 and forza >= 2:
				v = 1.0  # le pedine perse comunque vanno a combattere
			else:
				continue
			opzioni.append([b, v, spazio])
		opzioni.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
		for o in opzioni:
			if extra <= 0:
				break
			var n := extra if float(o[1]) <= 1.0 else mini(extra, maxi(1, int(o[2])))
			if m.azione(g, {"k": "mossa", "da": a, "a": int(o[0]), "n": n}) == "":
				extra -= n

static func _espandi(m: Motore, g: int, obiettivi: Array = []) -> void:
	for a in m.aree_di(g):
		if m.citta(a) == g or obiettivi.has(a) or (m.sito(a) != "" and m.citta(a) < 0 and m.pedine(a, g) <= m.limite(a, g)):
			continue
		var vicino_obiettivo := false
		for o in obiettivi:
			if m.adiacenti(a).has(o):
				vicino_obiettivo = true
		if vicino_obiettivo and m.pedine(a, g) <= m.limite(a, g):
			continue
		while m.libere(a, g) >= 2 and m.pedine(a, g) >= 2:
			var best := -1
			var bv := 0.0
			for b in m.adiacenti(a):
				if not m.occupanti(b).is_empty() or m.citta(b) >= 0:
					continue
				var v := float(m.limite_base(b)) + (2.0 if m.sito(b) != "" else 0.0)
				if v > bv:
					bv = v
					best = b
			if best < 0:
				break
			if m.azione(g, {"k": "mossa", "da": a, "a": best, "n": 1}) != "":
				break

static func _proteggi_riserva(m: Motore, g: int, cantieri: Array = []) -> void:
	var nc := m.n_citta(g)
	if nc == 0:
		return
	var aree := m.aree_di(g)
	var crescita := 0
	for a in aree:
		if m.citta(a) < 0:
			crescita += 1 if m.pedine(a, g) == 1 else 2
	var serve := 2 * (nc + 1) + mini(crescita, 12)
	var manca := serve - int(m.s["g"][g]["riserva"])
	if manca <= 0:
		return
	var tenere := 2 * nc + 3
	for c in m.citta_di(g):
		if manca <= 0:
			break
		for b in m.adiacenti(c):
			if manca <= 0:
				break
			if cantieri.has(b):
				continue
			var liberi := m.libere(b, g)
			if liberi <= 0:
				continue
			var n := mini(liberi, manca)
			# le pedine oltre il limite si perderebbero comunque: quelle si possono sempre spostare
			var oltre := maxi(0, m.pedine(b, g) - m.limite(b, g))
			n = mini(n, oltre + maxi(0, sostegno_dopo(m, g) - tenere - 1))
			if n <= 0:
				continue
			if m.azione(g, {"k": "mossa", "da": b, "a": c, "n": n}) == "":
				manca -= n

static func _viaggi_per_mare(m: Motore, g: int, cantieri: Array = []) -> void:
	if m.navi_di(g).is_empty():
		return
	for a in m.aree_di(g):
		if cantieri.has(a):
			continue
		var f := m.libere(a, g)
		var extra := m.pedine(a, g) - m.limite(a, g)
		var da_portare := mini(f, maxi(extra, 2 if m.pedine(a, g) >= 3 else 0))
		if da_portare <= 0:
			continue
		var dest := m.destinazioni(g, a)
		var best := -1
		var bv := 0.0
		for b in dest:
			if dest[b] != "mare":
				continue
			if not m.occupanti(b).is_empty() or m.citta(b) >= 0:
				continue
			var v := float(m.limite_base(b)) + (3.0 if m.sito(b) != "" else 0.0)
			if v > bv:
				bv = v
				best = b
		if best >= 0:
			m.azione(g, {"k": "mossa", "da": a, "a": best, "n": mini(5, da_portare)})

# =====================================================================================
# CITTÀ
# =====================================================================================

static func costruisci(m: Motore, g: int) -> void:
	var sic := 0
	while sic < 10:
		sic += 1
		var cb := m.costruibili(g)
		if cb.is_empty():
			return
		var best := -1
		var bv := -1e9
		for a in cb:
			if sostegno_dopo(m, g, a) < 2 * (m.n_citta(g) + 1) + 2:
				continue
			var v := float(m.limite_base(a)) - float(cb[a]) * 0.5 + (1.0 if m.sito(a) == "nero" else 0.0)
			if v > bv:
				bv = v
				best = a
		if best < 0:
			return
		if m.azione(g, {"k": "costruisci", "area": best}) != "":
			return

# =====================================================================================
# COMMERCIO
# =====================================================================================

static func valore_carte(m: Motore, mano: Array) -> int:
	var cont := {}
	for c in mano:
		if Dati.e_calamita(c):
			continue
		var t := Dati.tipo_carta(c)
		cont[t] = int(cont.get(t, 0)) + 1
	var v := 0
	for t in cont:
		v += Util.valore_serie(t, int(cont[t]))
	return v

static func _calamita_scambiabili(m: Motore, g: int) -> Array:
	var r: Array = []
	for c in m.s["g"][g]["mano"]:
		if Dati.e_calamita(c) and m.scambiabile(c):
			r.append(c)
	return r

static func commercia(m: Motore, g: int, forza: int) -> void:
	var comm: Dictionary = m.s["comm"]
	if not comm.get("desideri", {}).has(str(g)):
		annuncia(m, g)
	# 1. risponde alle proposte ricevute
	for p in comm["proposte"]:
		if p["stato"] == "aperta" and int(p["a"]) == g:
			_rispondi(m, g, p, forza)
	# 2. fa una proposta (al massimo due per fase)
	var fatte := 0
	for p in comm["proposte"]:
		if int(p["da"]) == g:
			fatte += 1
	if fatte < 3 * maxi(1, comm["chi"].size() - 1) and int(comm.get("giro", 0)) < 60:
		if _proponi(m, g, forza):
			comm["giro"] = int(comm.get("giro", 0)) + 1
			return
	# 3. ha finito se non ha proposte in sospeso
	var sospese := false
	for p in comm["proposte"]:
		if p["stato"] == "aperta" and int(p["da"]) == g:
			sospese = true
	if not sospese:
		m.azione(g, {"k": "fine_commercio"})

## Le due carte che g vorrebbe ricevere: tipi di cui ha già qualche carta, i più preziosi
static func _desiderate(m: Motore, g: int) -> Array:
	var tipi := m.tipi_in_mano(g)
	var l: Array = []
	for t in tipi:
		if Dati.merci.has(t):
			l.append(t)
	l.sort_custom(func(a, b):
		var ga := Util.valore_serie(a, int(tipi[a]) + 1) - Util.valore_serie(a, int(tipi[a]))
		var gb := Util.valore_serie(b, int(tipi[b]) + 1) - Util.valore_serie(b, int(tipi[b]))
		return ga > gb)
	return l

static func _proponi(m: Motore, g: int, forza: int) -> bool:
	var mano: Array = m.s["g"][g]["mano"]
	if mano.size() < 3:
		return false
	var voglio := _desiderate(m, g)
	if voglio.is_empty():
		return false
	var desideri: Dictionary = m.s["comm"].get("desideri", {})
	var tipi := m.tipi_in_mano(g)
	var cal := _calamita_scambiabili(m, g)
	# tutte le coppie già chieste a ciascuno, per non ripetere la stessa proposta
	var gia := {}
	for p in m.s["comm"]["proposte"]:
		if int(p["da"]) == g:
			var k := "%d|%s|%s" % [int(p["a"]), p["chiedi"][0], p["chiedi"][1]]
			gia[k] = true
	var migliore := -1
	var mv := -1e9
	var dare_best: Array = []
	var chiedi_best: Array = []
	for h in m.s["comm"]["chi"]:
		if h == g or m.s["comm"]["finito"].has(h):
			continue
		var aperta := false
		for p in m.s["comm"]["proposte"]:
			if int(p["da"]) == g and int(p["a"]) == h and p["stato"] == "aperta":
				aperta = true
		if aperta:
			continue
		var cerca: Array = desideri.get(str(h), [])
		var offre: Array = m.s["comm"].get("offerte", {}).get(str(h), [])
		# cosa chiedere: prima quello che lui ha detto di poter dare e che a me serve,
		# poi i tipi che voglio e che lui non colleziona (difficilmente me li darebbe)
		var richiesti: Array = []
		var intesa := 0
		for t in voglio:
			if offre.has(t):
				richiesti.append(t)
				intesa += 1
		if intesa > 0:
			# la seconda carta: un'altra che offre, la più preziosa (anche se non la colleziono)
			var altre: Array = offre.filter(func(t): return not richiesti.has(t))
			altre.sort_custom(func(a, b): return int(Dati.merci[a]["valore"]) > int(Dati.merci[b]["valore"]))
			richiesti.append_array(altre)
		for t in voglio:
			if not cerca.has(t) and not richiesti.has(t):
				richiesti.append(t)
		if richiesti.is_empty():
			richiesti = voglio.duplicate()
		var coppie: Array = []
		for a in mini(3, richiesti.size()):
			for b in range(a, mini(3, richiesti.size())):
				if a != b:
					coppie.append([richiesti[a], richiesti[b]])
		var chiedi: Array = []
		for c in coppie:
			if not gia.has("%d|%s|%s" % [h, c[0], c[1]]):
				chiedi = c
				break
		if chiedi.is_empty():
			continue
		# cosa dare: quello che lui cerca e che a me serve poco
		var dare: Array = []
		var v := 0.0
		for t in cerca:
			if chiedi.has(t) or voglio.slice(0, 2).has(t):
				continue
			for c in mano:
				if Dati.tipo_carta(c) == t and not dare.has(c) and not Dati.e_calamita(c):
					dare.append(c)
					v += float(Dati.merci[t]["valore"]) * 2.0
					break
			if dare.size() >= 2:
				break
		v += m.rng.randf() * 2.0 - float(coppie.find(chiedi)) + float(intesa) * 6.0
		# il maestro, da metà partita, passa le calamità a chi è più avanti
		if forza >= 3 and not cal.is_empty() and int(m.s["turno"]) > 8:
			v += float(m.n_citta(h) - m.n_citta(g)) * 2.0 + float(int(m.s["g"][h]["ast"]) - int(m.s["g"][g]["ast"]))
		if v > mv:
			mv = v
			migliore = h
			dare_best = dare
			chiedi_best = chiedi
	if migliore < 0:
		return false
	var h := migliore
	var dare: Array = dare_best.duplicate()
	var chiedi: Array = chiedi_best
	# completa le dichiarate con le carte che valgono meno per me
	var poco: Array = []
	for c in mano:
		if not Dati.e_calamita(c) and not dare.has(c) and not chiedi.has(Dati.tipo_carta(c)) and not voglio.slice(0, 1).has(Dati.tipo_carta(c)):
			poco.append(c)
	poco.sort_custom(func(a, b):
		var ta := Dati.tipo_carta(a)
		var tb := Dati.tipo_carta(b)
		var pa := Util.valore_serie(ta, int(tipi[ta])) - Util.valore_serie(ta, int(tipi[ta]) - 1)
		var pb := Util.valore_serie(tb, int(tipi[tb])) - Util.valore_serie(tb, int(tipi[tb]) - 1)
		return pa < pb)
	while dare.size() < 2 and not poco.is_empty():
		dare.append(poco.pop_front())
	if dare.size() < 2:
		return false
	var terza := ""
	if forza >= 2 and not cal.is_empty():
		terza = cal[0]
	elif not poco.is_empty():
		terza = poco[0]
	elif not cal.is_empty():
		terza = cal[0]
	if terza == "":
		return false
	dare.append(terza)
	var err := m.azione(g, {"k": "proponi", "a": h, "dare": dare, "dich": [Dati.tipo_carta(dare[0]), Dati.tipo_carta(dare[1])],
		"chiedi_n": 3, "chiedi": chiedi})
	return err == ""

## All'inizio del commercio ogni IA dice che cosa cerca (come al tavolo: «cerco grano!»)
static func annuncia(m: Motore, g: int) -> void:
	if not m.s["comm"].has("desideri"):
		m.s["comm"]["desideri"] = {}
	m.s["comm"]["desideri"][str(g)] = _desiderate(m, g).slice(0, 3)

static func _rispondi(m: Motore, g: int, p: Dictionary, forza: int) -> void:
	var mano: Array = m.s["g"][g]["mano"]
	# deve avere le due carte richieste
	var resto: Array = mano.duplicate()
	var date: Array = []
	for t in p["chiedi"]:
		var trovata := ""
		for c in resto:
			if Dati.tipo_carta(c) == t and not Dati.e_calamita(c):
				trovata = c
				break
		if trovata == "":
			m.azione(g, {"k": "rispondi", "id": p["id"], "accetta": false})
			return
		resto.erase(trovata)
		date.append(trovata)
	# le altre carte: prima le calamità scambiabili (le scarica!), poi le meno utili
	var cal := []
	for c in resto:
		if Dati.e_calamita(c) and m.scambiabile(c):
			cal.append(c)
	var altre: Array = []
	for c in resto:
		if not Dati.e_calamita(c):
			altre.append(c)
	altre.sort_custom(func(a, b): return Dati.livello_carta(a) < Dati.livello_carta(b))
	var extra: Array = (cal if forza >= 2 else []) + altre
	while date.size() < int(p["chiedi_n"]) and not extra.is_empty():
		date.append(extra.pop_front())
	if date.size() < int(p["chiedi_n"]):
		m.azione(g, {"k": "rispondi", "id": p["id"], "accetta": false})
		return
	# valuta: valore delle carte dichiarate ricevute + stima delle sconosciute (rischio calamità)
	var dopo: Array = mano.duplicate()
	for c in date:
		dopo.erase(c)
	for t in p["dich"]:
		dopo.append(t + "0")
	var prima_v := valore_carte(m, mano)
	var dopo_v := valore_carte(m, dopo)
	var ignote: int = p["dare"].size() - 2
	var stima := ignote * 2 - (3 if forza == 2 else (5 if forza >= 3 else 0)) * ignote
	var scarico := 0
	for c in date:
		if Dati.e_calamita(c):
			scarico += 25
	var guadagno := dopo_v - prima_v + stima + scarico
	var soglia := 0 if forza >= 2 else -3
	if m.s["g"][int(p["da"])]["tipo"] != "ia":
		soglia -= 2  # con le persone è un po' più disponibile
	m.azione(g, {"k": "rispondi", "id": p["id"], "accetta": guadagno >= soglia, "carte": date})

## Per un umano che riceve una proposta: suggerimento di quali carte dare
static func carte_da_dare(m: Motore, g: int, p: Dictionary) -> Array:
	var resto: Array = m.s["g"][g]["mano"].duplicate()
	var date: Array = []
	for t in p["chiedi"]:
		for c in resto:
			if Dati.tipo_carta(c) == t and not Dati.e_calamita(c):
				resto.erase(c)
				date.append(c)
				break
	resto.sort_custom(func(a, b):
		var ca := Dati.e_calamita(a) and m.scambiabile(a)
		var cb := Dati.e_calamita(b) and m.scambiabile(b)
		if ca != cb:
			return ca
		return Dati.livello_carta(a) < Dati.livello_carta(b))
	for c in resto:
		if date.size() >= int(p["chiedi_n"]):
			break
		if not Dati.e_calamita(c) or m.scambiabile(c):
			date.append(c)
	return date

# =====================================================================================
# CARTE CIVILTÀ
# =====================================================================================

static func valore_civ(m: Motore, g: int, c: String) -> float:
	var naz: String = m.s["g"][g]["naz"]
	var p := float(PRIORITA.get(c, 4))
	if c == "agricoltura" and (naz == "creta" or naz == "africa"):
		p += 3.0
	if c == "agricoltura" and (naz == "egitto" or naz == "babilonia"):
		p -= 2.0
	if c == "tessitura" and naz == "creta":
		p += 5.0
	if c == "medicina" and int(m.s["turno"]) > 14:
		p += 3.0
	# con più città conviene proteggerle dalle calamità che colpiscono più spesso
	var nc := m.n_citta(g)
	if nc >= 3:
		match c:
			"ingegneria":
				p += 3.0
			"misticismo", "ceramica", "medicina", "deismo":
				p += 2.0
			"musica", "teatro", "diritto":
				p += 1.0
	var v := p * 10.0
	# crediti verso le carte che non ha ancora
	for t in Dati.civ[c]["crediti"]:
		if not m.ha(g, t):
			v += float(Dati.civ[c]["crediti"][t]) * 0.35
	# gruppi che mancano per la tabella AST
	var gr := m.gruppi_civ(g)
	var nuovi_gruppi := 0
	for x in Dati.civ[c]["gruppi"]:
		if not gr.has(x):
			nuovi_gruppi += 1
			v += 25.0 if gr.size() < 5 else 0.0
	if m.s["g"][g]["civ"].size() < 9:
		v += 8.0
	# la prossima soglia della tabella AST: gruppi, numero di carte o punti che mancano contano più di tutto
	var cancello := prossimo_cancello(m, g)
	if not cancello.is_empty():
		var urgenza := 1.0 if int(cancello["fra"]) <= 1 else (0.6 if int(cancello["fra"]) <= 3 else 0.3)
		if int(cancello.get("gruppi", 0)) > gr.size() and nuovi_gruppi > 0:
			v += 120.0 * urgenza * float(nuovi_gruppi)
		if int(cancello.get("carte", 0)) > m.s["g"][g]["civ"].size():
			v += 60.0 * urgenza
		if int(cancello.get("punti", 0)) > m.punti_civ(g):
			v += float(Dati.civ[c]["costo"]) * 0.4 * urgenza
	v += float(Dati.civ[c]["costo"]) * 0.12  # i punti contano per la vittoria
	return v

## La prossima casella AST che chiede qualcosa alle carte Civiltà: {fra: caselle di distanza, gruppi, carte, punti}
static func prossimo_cancello(m: Motore, g: int) -> Dictionary:
	var pos := int(m.s["g"][g]["ast"])
	var att := int(m.requisiti(g, pos)["e"])
	for k in range(pos + 1, 17):
		var r := m.requisiti(g, k)
		var d := {"fra": k - pos}
		if int(r["e"]) > att:
			if r.has("gruppi") and m.gruppi_civ(g).size() < int(r["gruppi"]):
				d["gruppi"] = int(r["gruppi"])
			if r.has("carte") and m.s["g"][g]["civ"].size() < int(r["carte"]):
				d["carte"] = int(r["carte"])
		if int(r["punti"]) > m.punti_civ(g):
			d["punti"] = int(r["punti"])
		if d.size() > 1:
			return d
	return {}

static func scegli_civilta(m: Motore, g: int, forza: int, tesoro_prima := false) -> Array:
	var cand: Array = []
	for c in Dati.civ:
		if m.acquistabile(g, c):
			var costo := m.costo_netto(g, c)
			var v := valore_civ(m, g, c)
			if forza == 1:
				v += m.rng.randf() * 30.0
			cand.append([c, v / maxf(40.0, float(costo)) * 100.0 + v * 0.2])
	cand.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var scelte: Array = []
	# se la tabella AST sta per chiedere un gruppo che manca, prima viene la carta di quel gruppo
	var cancello := prossimo_cancello(m, g)
	if forza >= 2 and int(cancello.get("gruppi", 0)) > m.gruppi_civ(g).size() and int(cancello["fra"]) <= 2:
		var gr := m.gruppi_civ(g)
		var chiave := ""
		var cmin := 99999
		for c in Dati.civ:
			if not m.acquistabile(g, c):
				continue
			var nuovo := false
			for x in Dati.civ[c]["gruppi"]:
				if not gr.has(x):
					nuovo = true
			if nuovo and m.costo_netto(g, c) < cmin:
				cmin = m.costo_netto(g, c)
				chiave = c
		if chiave != "":
			if m.pagamento(g, [chiave], tesoro_prima)["ok"]:
				scelte = [chiave]
	for x in cand:
		if scelte.has(x[0]):
			continue
		var prova: Array = scelte + [x[0]]
		var p := m.pagamento(g, prova, tesoro_prima)
		if p["ok"]:
			# evita di sprecare molto: se l'avanzo è grande e la carta vale poco, salta
			if int(p["avanzo"]) > 40 and scelte.size() > 0:
				continue
			scelte = prova
	return scelte
