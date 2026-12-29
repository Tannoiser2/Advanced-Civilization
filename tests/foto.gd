extends SceneTree
## Fotografie dell'interfaccia: xvfb-run godot --path . -s tests/foto.gd -- LARGxALT cartella [conf] [seme]
var main
var cart := ""
var pref := ""

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var p := a[0].split("x")
	cart = a[1]
	pref = a[0]
	DirAccess.make_dir_recursive_absolute(cart)
	root.size = Vector2i(int(p[0]), int(p[1]))
	_giro.call_deferred(a)

func scatta(n: String) -> void:
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [cart, pref, n], 0.88)

## fa giocare la IA (anche per il posto umano) finché il posto umano deve fare "tipo" al turno dato
func avanza(turno: int, tipo: String) -> void:
	var m: Motore = main.m
	var lim := 4000
	while lim > 0 and not m.s["fine"]:
		lim -= 1
		m.avanza()
		var at := m.attesa()
		if at.is_empty():
			continue
		var chi: Array = at.get("tutti", [at.get("g", -1)]).duplicate()
		if chi.has(0) and m.in_attesa_di(0) and int(m.s["turno"]) >= turno and at["tipo"] == tipo:
			break
		for g in chi:
			if m.in_attesa_di(int(g)):
				IA.gioca(m, int(g))
	m.nuovi_eventi.clear()
	main._dopo_cambio()

func _giro(a: Array) -> void:
	var conf: String = a[2] if a.size() > 2 else "4e"
	var seme := int(a[3]) if a.size() > 3 else 11
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var p: PackedStringArray = a[0].split("x")
	DisplayServer.window_set_size(Vector2i(int(p[0]), int(p[1])))
	await process_frame
	await scatta("01_avvio")
	main._menu()
	await scatta("02_menu")
	main.scelte["conf"] = conf
	main.posti = []
	main._posti("locale")
	await scatta("03_posti")
	main.scelte["ritmo"] = "veloce"
	main._avvia_partita(seme)
	await scatta("04_partenza")
	avanza(3, "movimento")
	main.tav.sel_area = main.m.aree_di(0)[0]
	main.tav.aggiorna()
	await scatta("05_movimento")
	avanza(5, "citta")
	await scatta("06_citta")
	avanza(6, "commercio")
	main.tav._mostra_mano = true
	main.tav.aggiorna()
	await scatta("07_mano")
	main.tav._finestra_commercio(0)
	await scatta("08_commercio")
	main.tav._chiudi_finestra()
	avanza(7, "civilta")
	await scatta("09_civilta")
	main.tav._finestra_ast()
	await scatta("10_ast")
	main.tav._finestra_giocatore(1)
	await scatta("11_giocatore")
	main.tav._chiudi_finestra()
	Regole.apri(main.tav)
	await scatta("12_regole")
	quit()
