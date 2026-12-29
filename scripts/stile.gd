class_name Stile
extends RefCounted
## Font, colori e pezzi d'interfaccia a tema: pergamena, inchiostro, legno.

const INCHIOSTRO := Color("#2b1b10")
const PERGAMENA := Color("#ecdcb0")
const ROSSO := Color("#8c1c13")
const ORO := Color("#c9a227")
const SCURO := Color("#2a1c12")
const VERDE := Color("#3f6b2a")
const BLU := Color("#1f5f7a")

static var _font := {}
static var _tex := {}

static func font(nome: String) -> Font:
	if _font.has(nome):
		return _font[nome]
	var f: FontFile = load("res://assets/font/%s.ttf" % nome)
	_font[nome] = f
	return f

static func titoli() -> Font:
	return font("Cinzel_800")

static func titoli_leggeri() -> Font:
	return font("Cinzel_600")

static func testo() -> Font:
	return font("EBGaramond_500")

static func grassetto() -> Font:
	return font("EBGaramond_700")

static func corsivo() -> Font:
	return font("EBGaramond_500i")

static func tex(p: String) -> Texture2D:
	if _tex.has(p):
		return _tex[p]
	var t: Texture2D = load(p)
	_tex[p] = t
	return t

static func pergamena(bordo := 3, raggio := 10, colore_bordo := Color("#5a3a20")) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex("res://assets/img/pergamena.webp")
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func riquadro(colore: Color, bordo: Color = Color("#5a3a20"), spessore := 2, raggio := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colore
	sb.border_color = bordo
	sb.set_border_width_all(spessore)
	sb.set_corner_radius_all(raggio)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	return sb

static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = testo()
	t.default_font_size = 24
	# bottoni: tavolette di legno con scritte incise
	var b := riquadro(Color("#5b3a1f"), Color("#2a1608"), 2, 6)
	b.content_margin_left = 16
	b.content_margin_right = 16
	b.content_margin_top = 6
	b.content_margin_bottom = 6
	var bh := b.duplicate()
	bh.bg_color = Color("#74502c")
	var bp := b.duplicate()
	bp.bg_color = Color("#3d2512")
	var bd := b.duplicate()
	bd.bg_color = Color("#4a3a2c")
	bd.border_color = Color("#3a2c20")
	t.set_stylebox("normal", "Button", b)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", titoli_leggeri())
	t.set_font_size("font_size", "Button", 22)
	t.set_color("font_color", "Button", Color("#f3e3bd"))
	t.set_color("font_hover_color", "Button", Color("#fff4d6"))
	t.set_color("font_pressed_color", "Button", Color("#e8c97a"))
	t.set_color("font_disabled_color", "Button", Color("#9c8a72"))
	t.set_color("font_color", "Label", INCHIOSTRO)
	t.set_color("default_color", "RichTextLabel", INCHIOSTRO)
	t.set_font("normal_font", "RichTextLabel", testo())
	t.set_font("bold_font", "RichTextLabel", grassetto())
	t.set_font("italics_font", "RichTextLabel", corsivo())
	t.set_font_size("normal_font_size", "RichTextLabel", 24)
	t.set_font_size("bold_font_size", "RichTextLabel", 24)
	t.set_font_size("italics_font_size", "RichTextLabel", 24)
	t.set_stylebox("panel", "Panel", pergamena())
	t.set_stylebox("panel", "PanelContainer", pergamena())
	var le := riquadro(Color("#f6ecd2"), Color("#7a5a3a"), 2, 6)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le)
	t.set_color("font_color", "LineEdit", INCHIOSTRO)
	t.set_font_size("font_size", "LineEdit", 26)
	var ob := riquadro(Color("#5b3a1f"), Color("#2a1608"), 2, 6)
	t.set_stylebox("normal", "OptionButton", ob)
	t.set_stylebox("hover", "OptionButton", ob)
	t.set_stylebox("pressed", "OptionButton", ob)
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_color("font_color", "OptionButton", Color("#f3e3bd"))
	t.set_font("font", "OptionButton", titoli_leggeri())
	t.set_font_size("font_size", "OptionButton", 20)
	var pm := riquadro(Color("#f3e6c6"), Color("#5a3a20"), 2, 4)
	t.set_stylebox("panel", "PopupMenu", pm)
	t.set_color("font_color", "PopupMenu", INCHIOSTRO)
	t.set_color("font_hover_color", "PopupMenu", ROSSO)
	t.set_font_size("font_size", "PopupMenu", 22)
	t.set_font("font", "PopupMenu", testo())
	var vs := StyleBoxFlat.new()
	vs.bg_color = Color(0, 0, 0, 0)
	t.set_stylebox("scroll", "VScrollBar", vs)
	var gr := StyleBoxFlat.new()
	gr.bg_color = Color("#7a5a3a")
	gr.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", gr)
	t.set_stylebox("grabber_highlight", "VScrollBar", gr)
	t.set_stylebox("grabber_pressed", "VScrollBar", gr)
	return t

static func etichetta(testo_: String, size := 24, f: Font = null, colore: Color = INCHIOSTRO) -> Label:
	var l := Label.new()
	l.text = testo_
	l.add_theme_font_override("font", f if f else testo())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colore)
	return l

static func titolo(testo_: String, size := 30, colore: Color = INCHIOSTRO) -> Label:
	return etichetta(testo_, size, titoli(), colore)

static func ricco(bb: String, size := 24) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

static func bottone(testo_: String, azione: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = testo_
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(azione)
	b.custom_minimum_size = Vector2(0, 46)
	return b

static func colore_testo_su(c: Color) -> Color:
	return INCHIOSTRO if c.get_luminance() > 0.55 else Color("#fbf3dc")
