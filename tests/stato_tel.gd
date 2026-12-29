extends SceneTree
## Prepara uno stato di partita come lo vede un telefono, fermo su una scelta del giocatore 0.
## Uso: godot --headless --path . -s tests/stato_tel.gd -- <fase: partenza|movimento|commercio|civilta|citta|navi> <file>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var fase: String = args[0] if args.size() > 0 else "movimento"
	var esce: String = args[1] if args.size() > 1 else "/tmp/stato_tel.json"
	Dati.carica()
	var m := Motore.new()
	var cf: Dictionary = Dati.CONFIG["4e"]
	var gs: Array = []
	for i in int(cf["n"]):
		gs.append({"naz": cf["naz"][i], "tipo": "remoto" if i == 0 else "ia", "nome": "Stefano" if i == 0 else "", "uid": "TELEFONO" if i == 0 else "", "forza": 2})
	m.nuova("4e", gs, 5)
	var passi := 0
	var min_turno := 4 if fase in ["civilta", "commercio", "citta"] else 2
	while not m.s["fine"] and passi < 100000:
		passi += 1
		m.avanza()
		var at := m.attesa()
		if at.is_empty():
			continue
		if m.in_attesa_di(0) and at.get("tipo", "") == fase and int(m.s["turno"]) >= (0 if fase == "partenza" else min_turno):
			break
		var chi: Array = at.get("tutti", [at.get("g", -1)]).duplicate()
		for g in chi:
			if m.in_attesa_di(int(g)):
				m.s["g"][int(g)]["tipo"] = "ia"
				IA.gioca(m, int(g))
				if int(g) == 0:
					m.s["g"][0]["tipo"] = "remoto"
		m.nuovi_eventi.clear()
	var v := {}
	for k in m.s:
		if k in ["storia", "azioni"]:
			continue
		v[k] = m.s[k]
	v["tel"] = {"0": m.aiuti_telefono(0)}
	var f := FileAccess.open(esce, FileAccess.WRITE)
	f.store_string(JSON.stringify(v))
	print("fermo a turno ", m.s["turno"], " ", m.attesa())
	quit()
