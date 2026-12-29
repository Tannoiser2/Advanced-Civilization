class_name Dati
extends RefCounted
## Dati fissi del gioco: mappa, carte, nazioni. Caricati una volta sola.

static var _pronti := false
static var mappa: Dictionary
static var aree: Array = []        # indice = id dell'area (0 vuoto)
static var acque: Array = []       # indice = id del nodo d'acqua (0 vuoto)
static var civ: Dictionary         # id -> carta Civiltà
static var merci: Dictionary
static var calamita: Dictionary
static var nazioni: Array = []
static var naz_idx: Dictionary = {}  # id nazione -> indice (ordine AST)
static var epoche: Array = []
static var ordine_civ: Array = []    # le 24 carte in ordine di gruppo e costo

const FASI := ["tasse", "espansione", "censimento", "navi", "movimento", "conflitti", "citta", "eccedenza",
	"carte", "commercio", "calamita", "civilta", "ast"]
const NOMI_FASI := {
	"partenza": "Partenza", "tasse": "Tasse", "espansione": "Espansione", "censimento": "Censimento",
	"navi": "Navi", "movimento": "Movimento", "conflitti": "Conflitti", "citta": "Città",
	"eccedenza": "Eccedenze", "carte": "Carte commercio", "commercio": "Commercio",
	"calamita": "Calamità", "civilta": "Carte Civiltà", "ast": "Avanzamento", "fine": "Fine"}
const ORDINE_CAL := ["eruzione", "tradimento", "carestia", "superstizione", "guerra_civile", "rivolta_schiavi",
	"alluvione", "orde_barbariche", "epidemia", "disordini_civili", "iconoclastia", "pirateria"]
const COLORI_GRUPPI := {"A": Color("#1a9fbf"), "C": Color("#e88a1a"), "S": Color("#4f9a3c"), "V": Color("#b0242c"), "R": Color("#6e2a8a")}

## Configurazioni del foglio di gioco: chiave -> dati
const CONFIG := {
	"2": {"n": 2, "nome": "2 giocatori", "mappa": "2", "pedine": 55, "naz": ["africa", "italia", "illiria", "tracia"], "isole": true, "ovest": false},
	"3": {"n": 3, "nome": "3 giocatori", "mappa": "3", "pedine": 47, "naz": ["africa", "italia", "illiria", "tracia", "creta"], "ovest": false},
	"4o": {"n": 4, "nome": "4 giocatori, Occidente", "mappa": "4o", "pedine": 55, "naz": ["africa", "italia", "illiria", "tracia", "creta"], "ovest": true},
	"4e": {"n": 4, "nome": "4 giocatori, Oriente", "mappa": "4e", "pedine": 55, "naz": ["asia", "assiria", "babilonia", "egitto"], "ovest": false},
	"5o": {"n": 5, "nome": "5 giocatori, Occidente", "mappa": "5o", "pedine": 47, "naz": ["africa", "italia", "illiria", "tracia", "creta", "asia"], "ovest": true},
	"5c": {"n": 5, "nome": "5 giocatori, Centro", "mappa": "5c", "pedine": 47, "naz": ["africa", "italia", "illiria", "tracia", "creta", "asia", "egitto"], "ovest": false},
	"5e": {"n": 5, "nome": "5 giocatori, Oriente", "mappa": "5e", "pedine": 47, "naz": ["tracia", "creta", "asia", "assiria", "babilonia", "egitto"], "ovest": false},
	"6o": {"n": 6, "nome": "6 giocatori, Occidente", "mappa": "6o", "pedine": 55, "naz": ["africa", "italia", "illiria", "tracia", "creta", "egitto", "asia", "assiria"], "ovest": true},
	"6c": {"n": 6, "nome": "6 giocatori, senza Occidente", "mappa": "6c", "pedine": 55, "naz": ["africa", "italia", "illiria", "tracia", "creta", "asia", "assiria", "babilonia", "egitto"], "ovest": false},
	"7": {"n": 7, "nome": "7 giocatori", "mappa": "7", "pedine": 55, "naz": ["africa", "italia", "illiria", "tracia", "creta", "asia", "assiria", "babilonia", "egitto"], "ovest": true},
	"8": {"n": 8, "nome": "8 giocatori", "mappa": "8", "pedine": 47, "naz": ["africa", "italia", "illiria", "tracia", "creta", "asia", "assiria", "babilonia", "egitto"], "ovest": true},
}

static func carica() -> void:
	if _pronti:
		return
	mappa = Util.interi(_json("res://assets/dati/mappa.json"))
	var c: Dictionary = _json("res://assets/dati/carte.json")
	civ = c["civilta"]
	merci = c["merci"]
	calamita = c["calamita"]
	nazioni = c["nazioni"]
	epoche = c["epoche"]
	for i in nazioni.size():
		naz_idx[nazioni[i]["id"]] = i
	aree.resize(mappa["aree"].size() + 1)
	for a in mappa["aree"]:
		a = Util.interi(a)
		aree[int(a["id"])] = a
	acque.resize(mappa["acque"].size() + 1)
	for n in mappa["acque"]:
		n = Util.interi(n)
		acque[int(n["id"])] = n
	for k in civ:
		civ[k] = Util.interi(civ[k])
	for k in merci:
		merci[k] = Util.interi(merci[k])
	for k in calamita:
		calamita[k] = Util.interi(calamita[k])
	var gr := ["C", "S", "A", "V", "R"]
	var l: Array = civ.keys()
	l.sort_custom(func(a, b):
		var ga: int = gr.find(civ[a]["gruppi"][0])
		var gb: int = gr.find(civ[b]["gruppi"][0])
		if ga != gb:
			return ga < gb
		return int(civ[a]["costo"]) < int(civ[b]["costo"]))
	ordine_civ = l
	_pronti = true

static func _json(p: String) -> Variant:
	var f := FileAccess.open(p, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())

static func area(id: int) -> Dictionary:
	return aree[id]

static func nome_naz(id: String) -> String:
	return nazioni[naz_idx[id]]["nome"]

static func colore_naz(id: String) -> Color:
	if id == "barbari":
		return Color("#2a1a16")
	return Color(nazioni[naz_idx[id]]["colore"])

## Carte commercio: id come "grano3" o "cal_carestia"
static func e_calamita(cid: String) -> bool:
	return cid.begins_with("cal_")

static func tipo_carta(cid: String) -> String:
	if cid.begins_with("cal_"):
		return cid.substr(4)
	var i := cid.length()
	while i > 0 and cid[i - 1] >= "0" and cid[i - 1] <= "9":
		i -= 1
	return cid.substr(0, i)

static func livello_carta(cid: String) -> int:
	var t := tipo_carta(cid)
	if e_calamita(cid):
		return int(calamita[t]["livello"])
	return int(merci[t]["valore"])

static func nome_carta(cid: String) -> String:
	var t := tipo_carta(cid)
	return calamita[t]["nome"] if e_calamita(cid) else merci[t]["nome"]

static func img_carta(cid: String) -> String:
	var t := tipo_carta(cid)
	if e_calamita(cid):
		return "res://assets/img/carte/calamita/%s.webp" % t
	return "res://assets/img/carte/merci/%s.webp" % t
