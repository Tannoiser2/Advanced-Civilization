class_name MappaVista
extends Control
## La mappa con pedine, città e navi. Si sposta trascinando (mouse o un dito), si ingrandisce con la
## rotella o pizzicando con due dita. Un tocco breve su un'area la seleziona.

signal area_toccata(area: int)
signal nave_toccata(indice: int)

var m: Motore
var contenuto: Control
var carta: TextureRect
var sopra: Control
var mat: ShaderMaterial
var tavolozza: Image
var tav_tex: ImageTexture
var indice: PackedByteArray
var iw := 0
var ih := 0
var zoom := 0.3
var pan := Vector2.ZERO
var evid := {}          # area -> Color
var scelta := -1         # area selezionata
var nave_scelta := -1
var animazioni: Array = []
var lampi: Array = []
var _tocchi := {}
var _premuto := false
var _press_pos := Vector2.ZERO
var _mosso := false
var _dist0 := 0.0
var _zoom0 := 0.0
var _centro0 := Vector2.ZERO
var _pan0 := Vector2.ZERO
var tempo := 0.0
var _ultimo_tocco := 0
var replay_stato: Dictionary = {}   # se non vuoto si disegna questo al posto dello stato vero

const SHADER := """
shader_type canvas_item;
uniform sampler2D indice : filter_nearest;
uniform sampler2D tavolozza : filter_nearest;
uniform float tempo = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float id = floor(texture(indice, UV).r * 255.0 + 0.5);
	vec4 h = texture(tavolozza, vec2((id + 0.5) / 256.0, 0.5));
	float a = h.a;
	if (a > 0.05 && a < 0.6) { a = a * (0.75 + 0.25 * sin(tempo * 4.0)); }
	COLOR = vec4(mix(c.rgb, h.rgb, a), c.a);
}
"""

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	contenuto = Control.new()
	contenuto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(contenuto)
	carta = TextureRect.new()
	carta.texture = Stile.tex("res://assets/img/mappa.webp")
	carta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carta.size = Vector2(Dati.mappa["larghezza"], Dati.mappa["altezza"])
	contenuto.add_child(carta)
	var f := FileAccess.open("res://assets/dati/aree.bin", FileAccess.READ)
	var dati := f.get_buffer(f.get_length())
	iw = dati[0] + dati[1] * 256
	ih = dati[2] + dati[3] * 256
	indice = dati.slice(4)
	var img_i := Image.create_from_data(iw, ih, false, Image.FORMAT_L8, indice)
	var tex_i := ImageTexture.create_from_image(img_i)
	tavolozza = Image.create(256, 1, false, Image.FORMAT_RGBA8)
	tav_tex = ImageTexture.create_from_image(tavolozza)
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	mat.set_shader_parameter("indice", tex_i)
	mat.set_shader_parameter("tavolozza", tav_tex)
	carta.material = mat
	sopra = Control.new()
	sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.draw.connect(_disegna_sopra)
	add_child(sopra)
	resized.connect(_adatta)

func imposta(motore: Motore) -> void:
	m = motore
	aggiorna_tavolozza()
	inquadra()

# ------------------------------------------------------------------ inquadratura
func inquadra() -> void:
	if m == null or size.x < 10:
		return
	var r := Rect2()
	var primo := true
	for a in m.s["in_gioco"]:
		var bb: Array = Dati.aree[a]["bbox"]
		var rr := Rect2(bb[0], bb[1], bb[2] - bb[0], bb[3] - bb[1])
		r = rr if primo else r.merge(rr)
		primo = false
	if primo:
		r = Rect2(0, 0, Dati.mappa["larghezza"], Dati.mappa["altezza"])
	zoom = minf(size.x / r.size.x, size.y / r.size.y) * 0.98
	pan = size / 2.0 - r.get_center() * zoom
	_applica()

func _adatta() -> void:
	if m != null:
		inquadra()

func _zoom_min() -> float:
	return minf(size.x / float(Dati.mappa["larghezza"]), size.y / float(Dati.mappa["altezza"])) * 0.9

func _applica() -> void:
	zoom = clampf(zoom, _zoom_min(), 2.0)
	var dim := Vector2(Dati.mappa["larghezza"], Dati.mappa["altezza"]) * zoom
	# la mappa non scappa dallo schermo
	pan.x = clampf(pan.x, minf(size.x - dim.x, (size.x - dim.x) / 2.0) - 200, maxf(0.0, (size.x - dim.x) / 2.0) + 200)
	pan.y = clampf(pan.y, minf(size.y - dim.y, (size.y - dim.y) / 2.0) - 200, maxf(0.0, (size.y - dim.y) / 2.0) + 200)
	contenuto.position = pan
	contenuto.scale = Vector2(zoom, zoom)
	sopra.queue_redraw()

func a_schermo(p: Vector2) -> Vector2:
	return pan + p * zoom

func a_mappa(p: Vector2) -> Vector2:
	return (p - pan) / zoom

func centra_su(a: int) -> void:
	var p := Vector2(Dati.aree[a]["x"], Dati.aree[a]["y"])
	var s := a_schermo(p)
	if Rect2(Vector2(80, 80), size - Vector2(160, 160)).has_point(s):
		return
	pan = size / 2.0 - p * zoom
	_applica()

# ------------------------------------------------------------------ aree
func area_in(p_schermo: Vector2) -> int:
	var p := a_mappa(p_schermo)
	var x := int(p.x / 4.0)
	var y := int(p.y / 4.0)
	if x < 0 or y < 0 or x >= iw or y >= ih:
		return -1
	var a := int(indice[y * iw + x])
	if a <= 0 or m == null or not m.in_gioco(a):
		return -1
	return a

func nave_in(p_schermo: Vector2) -> int:
	if m == null:
		return -1
	var k := _k()
	for i in m.s["navi"].size():
		var c := a_schermo(_pos_nave(i))
		if c.distance_to(p_schermo) < 30 * k:
			return i
	return -1

func aggiorna_tavolozza() -> void:
	if m == null:
		return
	for i in 256:
		tavolozza.set_pixel(i, 0, Color(0, 0, 0, 0))
	for i in range(1, Dati.aree.size()):
		if not m.in_gioco(i):
			tavolozza.set_pixel(i, 0, Color(0.05, 0.03, 0.02, 0.72))
	for a in evid:
		var c: Color = evid[a]
		tavolozza.set_pixel(int(a), 0, c)
	if scelta > 0:
		tavolozza.set_pixel(scelta, 0, Color(1.0, 0.85, 0.2, 0.62))
	tav_tex.update(tavolozza)

func evidenzia(d: Dictionary, sel := -1) -> void:
	evid = d
	scelta = sel
	aggiorna_tavolozza()
	sopra.queue_redraw()

# ------------------------------------------------------------------ input
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zooma(1.12, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zooma(1.0 / 1.12, mb.position)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			if Time.get_ticks_msec() - _ultimo_tocco < 600:
				return  # già gestito come tocco
			if mb.pressed:
				_premuto = true
				_mosso = false
				_press_pos = mb.position
				_pan0 = pan
			elif _premuto:
				_premuto = false
				if not _mosso and mb.button_index == MOUSE_BUTTON_LEFT:
					_tocco(mb.position)
		accept_event()
	elif e is InputEventMouseMotion and _premuto and Time.get_ticks_msec() - _ultimo_tocco > 600:
		var mm := e as InputEventMouseMotion
		if mm.position.distance_to(_press_pos) > 8:
			_mosso = true
		if _mosso:
			pan = _pan0 + (mm.position - _press_pos)
			_applica()
		accept_event()
	elif e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		_ultimo_tocco = Time.get_ticks_msec()
		if t.pressed:
			_tocchi[t.index] = t.position
			if _tocchi.size() == 1:
				_press_pos = t.position
				_pan0 = pan
				_mosso = false
			_ricomincia_gesto()
		else:
			var era_solo := _tocchi.size() == 1
			_tocchi.erase(t.index)
			if era_solo and not _mosso:
				_tocco(t.position)
			_ricomincia_gesto()
		accept_event()
	elif e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		_ultimo_tocco = Time.get_ticks_msec()
		_tocchi[d.index] = d.position
		if _tocchi.size() == 1:
			if d.position.distance_to(_press_pos) > 10:
				_mosso = true
			if _mosso:
				pan = _pan0 + (d.position - _press_pos)
				_applica()
		elif _tocchi.size() >= 2:
			_mosso = true
			var p: Array = _tocchi.values()
			var dist: float = (p[0] as Vector2).distance_to(p[1])
			var centro: Vector2 = ((p[0] as Vector2) + (p[1] as Vector2)) / 2.0
			if _dist0 > 1.0:
				var nuovo := clampf(_zoom0 * dist / _dist0, _zoom_min(), 2.0)
				# il punto sotto le dita resta sotto le dita (niente salti)
				var punto := (_centro0 - _pan0) / _zoom0
				zoom = nuovo
				pan = centro - punto * zoom
				_applica()
		accept_event()
	elif e is InputEventMagnifyGesture:
		var g := e as InputEventMagnifyGesture
		_zooma(g.factor, g.position)
	elif e is InputEventPanGesture:
		var pg := e as InputEventPanGesture
		pan -= pg.delta * 18.0
		_applica()

func _ricomincia_gesto() -> void:
	var p: Array = _tocchi.values()
	if p.size() >= 2:
		_dist0 = (p[0] as Vector2).distance_to(p[1])
		_centro0 = ((p[0] as Vector2) + (p[1] as Vector2)) / 2.0
		_zoom0 = zoom
		_pan0 = pan
	elif p.size() == 1:
		_press_pos = p[0]
		_pan0 = pan
		_dist0 = 0.0

func _zooma(f: float, attorno: Vector2) -> void:
	var punto := a_mappa(attorno)
	zoom = clampf(zoom * f, _zoom_min(), 2.0)
	pan = attorno - punto * zoom
	_applica()

func _tocco(p: Vector2) -> void:
	var n := nave_in(p)
	if n >= 0:
		nave_toccata.emit(n)
	var a := area_in(p)
	if a > 0:
		area_toccata.emit(a)

# ------------------------------------------------------------------ disegno delle pedine
func _process(dt: float) -> void:
	tempo += dt
	mat.set_shader_parameter("tempo", tempo)
	if not animazioni.is_empty() or not lampi.is_empty():
		for an in animazioni:
			an["t"] += dt / an["durata"]
		animazioni = animazioni.filter(func(x): return x["t"] < 1.0)
		for l in lampi:
			l["t"] += dt
		lampi = lampi.filter(func(x): return x["t"] < x["durata"])
		sopra.queue_redraw()
	elif not evid.is_empty():
		sopra.queue_redraw()

func _k() -> float:
	return clampf(zoom * 2.4, 0.5, 1.3)

func _pos_nave(i: int) -> Vector2:
	var n: Dictionary = (replay_stato if not replay_stato.is_empty() else m.s)["navi"][i]
	var nodo: Dictionary = Dati.acque[int(n["n"])]
	var base := Vector2(nodo["x"], nodo["y"])
	# più navi nello stesso nodo: una accanto all'altra
	var prima := 0
	var lista: Array = (replay_stato if not replay_stato.is_empty() else m.s)["navi"]
	for j in i:
		if int(lista[j]["n"]) == int(n["n"]):
			prima += 1
	return base + Vector2(prima * 52, 0) / zoom * _k()

func pedina_tex(naz: String) -> Texture2D:
	return Stile.tex("res://assets/img/pedine/%s_pedina.webp" % naz)

func citta_tex(naz: String) -> Texture2D:
	return Stile.tex("res://assets/img/pedine/%s_citta.webp" % naz)

func _disegna_sopra() -> void:
	if m == null:
		return
	var st: Dictionary = replay_stato if not replay_stato.is_empty() else m.s
	var k := _k()
	var f := Stile.grassetto()
	var ts := 36.0 * k
	var np := m.np()
	var nascoste := {}
	for an in animazioni:
		nascoste[str(an["da"]) + ":" + str(an["g"])] = int(nascoste.get(str(an["da"]) + ":" + str(an["g"]), 0))
	for a in m.s["in_gioco"]:
		var x: Dictionary = st["aree"][a]
		var c := int(x["c"])
		var p: Array = x["p"]
		var occ: Array = []
		for g in p.size():
			if int(p[g]) > 0:
				occ.append(g)
		if c < 0 and occ.is_empty():
			continue
		var ar: Dictionary = Dati.aree[a]
		var centro := a_schermo(Vector2(ar["x"], ar["y"]))
		if not Rect2(Vector2(-80, -80), size + Vector2(160, 160)).has_point(centro):
			continue
		if c >= 0:
			var cp := centro
			if ar.has("sx"):
				cp = a_schermo(Vector2(ar["sx"], ar["sy"]))
			var cs := 50.0 * k
			var naz := "barbari" if c >= np else m.naz(c)
			sopra.draw_circle(cp + Vector2(2, 3), cs * 0.52, Color(0, 0, 0, 0.45))
			sopra.draw_texture_rect(citta_tex(naz), Rect2(cp - Vector2(cs, cs) / 2.0, Vector2(cs, cs)), false)
			if bool(x.get("cn", false)) and replay_stato.is_empty():
				sopra.draw_arc(cp, cs * 0.56, 0, TAU, 32, Color(1, 0.9, 0.4, 0.9), 3.0 * k)
			if not occ.is_empty():
				centro = cp + Vector2(0, cs * 0.75)
		var n := occ.size()
		for i in n:
			var g: int = occ[i]
			var q := int(p[g])
			var pos := centro + Vector2((float(i) - (n - 1) / 2.0) * (ts + 4.0 * k), 0)
			var naz := "barbari" if g >= np else m.naz(g)
			var r := Rect2(pos - Vector2(ts, ts) / 2.0, Vector2(ts, ts))
			sopra.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.45))
			sopra.draw_texture_rect(pedina_tex(naz), r, false)
			sopra.draw_rect(r, Color(0.1, 0.06, 0.03, 0.9), false, 1.5)
			if q > 1 or true:
				var bc := pos + Vector2(ts * 0.42, -ts * 0.42)
				var rr := 11.0 * k + 2.0
				sopra.draw_circle(bc, rr, Color("#fbf3dc"))
				sopra.draw_arc(bc, rr, 0, TAU, 20, Color(0.15, 0.08, 0.04), 1.5)
				var fs := int(16.0 * k + 4.0)
				var txt := str(q)
				var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
				sopra.draw_string(f, bc + Vector2(-w / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.15, 0.08, 0.04))
	# navi
	for i in st["navi"].size():
		var nv: Dictionary = st["navi"][i]
		var pos := a_schermo(_pos_nave(i))
		var w := 60.0 * k
		var h := 40.0 * k
		var tex := Stile.tex("res://assets/img/pedine/%s_nave.webp" % m.naz(int(nv["g"])))
		sopra.draw_texture_rect(tex, Rect2(pos - Vector2(w, h) / 2.0, Vector2(w, h)), false)
		if i == nave_scelta:
			sopra.draw_rect(Rect2(pos - Vector2(w, h) / 2.0 - Vector2(3, 3), Vector2(w, h) + Vector2(6, 6)), Color(1, 0.85, 0.2), false, 3.0)
	# segni sulle aree evidenziate (anello pulsante al centro, per chi non vede bene i colori)
	for a in evid:
		var col: Color = evid[a]
		var ar2: Dictionary = Dati.aree[a]
		var cpos := a_schermo(Vector2(ar2["x"], ar2["y"]))
		var rr2 := (16.0 + 3.0 * sin(tempo * 4.0)) * k
		sopra.draw_arc(cpos, rr2, 0, TAU, 28, Color(col.r, col.g, col.b, 0.95), 3.0 * k)
	# pedine in viaggio
	for an in animazioni:
		var t: float = ease(an["t"], -2.0)
		var pa := a_schermo(an["p0"])
		var pb := a_schermo(an["p1"])
		var pos := pa.lerp(pb, t) + Vector2(0, -sin(t * PI) * 30.0 * k)
		var r := Rect2(pos - Vector2(ts, ts) / 2.0, Vector2(ts, ts))
		var tx: Texture2D = an.get("tex", pedina_tex(an["naz"]))
		sopra.draw_texture_rect(tx, r, false)
		if int(an.get("n", 0)) > 1:
			sopra.draw_string(f, pos + Vector2(ts * 0.3, -ts * 0.3), str(an["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k + 6), Color.WHITE)
	# lampi (battaglie, calamità, città)
	for l in lampi:
		var cpos := a_schermo(l["p"])
		var t: float = float(l["t"]) / float(l["durata"])
		var col: Color = l["col"]
		col.a = (1.0 - t) * 0.8
		sopra.draw_circle(cpos, (30.0 + 70.0 * t) * k, Color(col.r, col.g, col.b, col.a * 0.35))
		sopra.draw_arc(cpos, (30.0 + 70.0 * t) * k, 0, TAU, 40, col, 4.0 * k)

## Animazioni chiamate dall'interfaccia sugli eventi del motore
func anima_marcia(da: int, a: int, naz: String, n: int, nave := false) -> void:
	var p0 := Vector2(Dati.aree[da]["x"], Dati.aree[da]["y"])
	var p1 := Vector2(Dati.aree[a]["x"], Dati.aree[a]["y"])
	var an := {"p0": p0, "p1": p1, "t": 0.0, "durata": 0.7 if not nave else 1.1, "naz": naz, "n": n, "da": da, "g": naz}
	if nave:
		an["tex"] = Stile.tex("res://assets/img/pedine/%s_nave.webp" % naz)
	animazioni.append(an)

func lampo(a: int, col: Color, durata := 1.2) -> void:
	lampi.append({"p": Vector2(Dati.aree[a]["x"], Dati.aree[a]["y"]), "t": 0.0, "durata": durata, "col": col})
