extends SceneTree
## Misura la forza media delle IA su più partite: città, AST, carte Civiltà, punti.
## Uso: godot --headless --path . -s tests/bilancio.gd -- <configurazioni separate da virgola> <turni> <semi>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var confs: Array = (args[0] if args.size() > 0 else "4e,5o,6o,8").split(",")
	var turni := int(args[1]) if args.size() > 1 else 25
	var semi := int(args[2]) if args.size() > 2 else 3
	Dati.carica()
	var cause := {}
	var tot := {"citta": 0.0, "ast": 0.0, "civ": 0.0, "punti": 0.0, "n": 0.0, "rivolte": 0.0, "max_citta": 0.0}
	for conf in confs:
		var c_conf := 0.0
		var n_conf := 0.0
		for seme in range(1, semi + 1):
			var m := Motore.new()
			var cf: Dictionary = Dati.CONFIG[conf]
			var gs: Array = []
			for i in int(cf["n"]):
				gs.append({"naz": cf["naz"][i], "tipo": "ia", "forza": 2})
			m.nuova(conf, gs, seme * 101)
			m.s["turni_max"] = turni
			var passi := 0
			var picco := 0
			while not m.s["fine"] and passi < 300000:
				passi += 1
				m.avanza()
				var at := m.attesa()
				if at.is_empty():
					continue
				for g in at.get("tutti", [at.get("g", -1)]).duplicate():
					if m.in_attesa_di(int(g)):
						IA.gioca(m, int(g))
				m.nuovi_eventi.clear()
				for g in m.np():
					picco = maxi(picco, m.n_citta(g))
			for g in m.np():
				tot["citta"] += m.n_citta(g)
				tot["ast"] += int(m.s["g"][g]["ast"])
				tot["civ"] += m.s["g"][g]["civ"].size()
				tot["punti"] += m.punteggio(g)["tot"]
				tot["n"] += 1
				c_conf += m.n_citta(g)
				n_conf += 1
			tot["max_citta"] += picco
			for l in m.s["log"]:
				if "in rivolta" in l["m"]:
					tot["rivolte"] += 1
				if l["k"] == "scambio":
					tot["scambi"] = float(tot.get("scambi", 0.0)) + 1.0
				if "costruisce una città" in l["m"]:
					tot["costruite"] = float(tot.get("costruite", 0.0)) + 1.0
				for k in ["Tradimento", "Terremoto", "Superstizione", "Disordini", "Iconoclastia", "Guerra civile", "Pirateria", "Eruzione", "Carestia", "Epidemia", "Alluvione", "schiavi", "non sostiene", "si ribella", "conquista", "distrutta", "ridotta"]:
					if k in l["m"] and ("città" in l["m"] or "Città" in l["m"]):
						cause[k] = int(cause.get(k, 0)) + 1
		print("%s: città medie %.2f" % [conf, c_conf / n_conf])
	print("SOMME %d %f %f %f %f %f %f" % [int(tot["n"]), tot["citta"], tot["ast"], tot["civ"], tot["punti"], tot["rivolte"], float(tot.get("costruite", 0.0))])
	var n: float = tot["n"]
	print("MEDIE  città %.2f  AST %.2f  carte civ %.2f  punti %.0f  rivolte/partita %.1f  picco città %.1f" % [tot["citta"] / n, tot["ast"] / n, tot["civ"] / n, tot["punti"] / n, tot["rivolte"] / float(confs.size() * semi), tot["max_citta"] / float(confs.size() * semi)])
	print("città costruite per partita %.1f, scambi per partita %.1f" % [float(tot.get("costruite", 0.0)) / float(confs.size() * semi), float(tot.get("scambi", 0.0)) / float(confs.size() * semi)])
	print(cause)
	quit()
