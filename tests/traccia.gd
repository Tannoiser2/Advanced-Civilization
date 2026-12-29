extends SceneTree
func _init() -> void:
	Dati.carica()
	var m := Motore.new()
	var cf: Dictionary = Dati.CONFIG["3"]
	var gs: Array = []
	for i in 3:
		gs.append({"naz": cf["naz"][i], "tipo": "ia", "forza": 2})
	m.nuova("3", gs, 5)
	m.s["turni_max"] = 30
	var t0 := Time.get_ticks_msec()
	var passi := 0
	while not m.s["fine"] and passi < 3000:
		passi += 1
		if int(m.s["turno"]) >= 1:
			print("  avanza da ", m.s["fase"])
		m.avanza()
		var at := m.attesa()
		if at.is_empty():
			continue
		var t1 := Time.get_ticks_msec()
		if int(m.s["turno"]) >= 1:
			print("t%d %s %s" % [m.s["turno"], at.get("tipo"), str(at.get("g", at.get("tutti")))])
		for g in at.get("tutti", [at.get("g", -1)]).duplicate():
			if m.in_attesa_di(int(g)):
				IA.gioca(m, int(g))
		var dt := Time.get_ticks_msec() - t1
		if dt > 500:
			print("lento: t%d %s %s %d ms" % [m.s["turno"], at.get("tipo"), str(at.get("g", at.get("tutti"))), dt])
	print("passi ", passi, " turno ", m.s["turno"], " fase ", m.s["fase"], " attesa ", m.attesa(), " ", Time.get_ticks_msec() - t0, " ms")
	quit()
