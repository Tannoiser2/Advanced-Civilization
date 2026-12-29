extends SceneTree
## Partite intere giocate solo dalla IA: controlla che le regole non si blocchino.
## Uso: godot --headless --path . -s tests/partita_ia.gd -- [configurazione] [turni massimi] [seme]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var conf: String = args[0] if args.size() > 0 else "4e"
	var turni := int(args[1]) if args.size() > 1 else 40
	var seme := int(args[2]) if args.size() > 2 else 7
	Dati.carica()
	var m := Motore.new()
	var cf: Dictionary = Dati.CONFIG[conf]
	var gs: Array = []
	for i in int(cf["n"]):
		gs.append({"naz": cf["naz"][i], "tipo": "ia", "forza": 2 + (i % 2)})
	m.nuova(conf, gs, seme)
	m.s["turni_max"] = turni
	var t0 := Time.get_ticks_msec()
	var passi := 0
	while not m.s["fine"] and passi < 200000:
		passi += 1
		m.avanza()
		var at := m.attesa()
		if at.is_empty():
			continue
		var chi: Array = at.get("tutti", [at.get("g", -1)]).duplicate()
		var fatto := false
		for g in chi:
			if m.in_attesa_di(int(g)) and IA.gioca(m, int(g)):
				fatto = true
		if not fatto:
			print("ERRORE: nessuno risponde")
			push_error("Nessuno risponde all'attesa: %s" % JSON.stringify(at))
			break
		m.nuovi_eventi.clear()
	print("Configurazione %s, turni %d, passi %d, %d ms" % [conf, m.s["turno"], passi, Time.get_ticks_msec() - t0])
	for g in m.np():
		var p := m.punteggio(g)
		print("  %-10s AST %2d  città %d  pedine %2d  civ %2d (%4d)  tesoro %3d  carte %2d  tot %d" % [m.nome(g), m.s["g"][g]["ast"], m.n_citta(g), m.pedine_tot(g), m.s["g"][g]["civ"].size(), m.punti_civ(g), m.s["g"][g]["tesoro"], m.s["g"][g]["mano"].size(), p["tot"]])
	var n_cal := 0
	for l in m.s["log"]:
		if l["k"] == "calamita":
			n_cal += 1
	print("  righe di registro %d, calamità %d, scambi %d" % [m.s["log"].size(), n_cal, m.s["log"].filter(func(x): return x["k"] == "scambio").size()])
	var cause := {}
	for l in m.s["log"]:
		for k in ["costruisce una città", "ribella", "non sostiene", "conquista", "non bastano", "Superstizione:", "Disordini civili:", "Iconoclastia ed eresia:", "Guerra civile!", "Tradimento:", "Terremoto", "Pirateria:", "barbari", "è perduta"]:
			if k in l["m"]:
				cause[k] = int(cause.get(k, 0)) + 1
	print("  ", cause)
	var f := FileAccess.open("user://ultima_partita_ia.json", FileAccess.WRITE)
	f.store_string(m.serializza())
	quit()
