## Shared palette, theme and small widget builders for the code-built UI.
## Colours come from the Unity build's UIStyleConfig / GridUI so the look carries over.
class_name UIKit
extends RefCounted

# ── Palette ───────────────────────────────────────────────────────────────────
const BG := Color("211821")
const PANEL := Color("2e2428")
const PANEL_LIGHT := Color("423538")
const PANEL_MID := Color("69585f")
const CARD := Color(0.40, 0.32, 0.36)
const CARD_BORDER := Color(0.65, 0.52, 0.58)
const TEXT := Color("edead5")
const TEXT_2 := Color("b8a9af")
const MUTED := Color("7a6870")
const FLAVOR := Color("c9b9bf")      ## italic-ish flavour text on cards (MUTED is too dim there)
const GOLD := Color("ffe140")
const LIVES := Color("ef6670")
const LAVENDER := Color("c8b2e6")
const ORANGE := Color("ef9f50")
const PASS := Color(0.722, 0.847, 0.729)
const FAIL := Color("ef959d")

const BTN_CONFIRM := Color("476f4d")
const BTN_DANGER := Color("94404a")
const BTN_NEUTRAL := Color("6b7047")
const BTN_SECONDARY := Color("69585f")
const BTN_BOSS := Color("8c5120")

# Tiles & board (GridUI colours)
const TILE_FACE := Color("fcddbc")
const TILE_TEXT := Color(0.22, 0.18, 0.20)
const TILE_CHIPS := Color(0.45, 0.28, 0.10)
const TILE_COMMITTED := Color(0.85, 0.60, 0.28)
const TILE_TURN := Color(0.58, 0.76, 0.88)
const TILE_INVALID := Color(0.937, 0.584, 0.616)
const CELL_EMPTY := Color(0.87, 0.87, 0.84)
const CELL_LOCKED := Color(0.10, 0.08, 0.10)
const CELL_CENTER := Color(0.97, 0.76, 0.78)
const CELL_TW := Color(0.937, 0.627, 0.314)
const CELL_DW := Color(0.97, 0.76, 0.78)
const CELL_TL := Color(0.60, 0.78, 0.62)
const CELL_DL := Color(0.851, 0.859, 0.737)
const HIGHLIGHT := Color(0.97, 0.88, 0.40)

# Ink
const INK := Color(0.09, 0.09, 0.17)          ## a blot that can still spread
const INK_SEALED := Color(0.17, 0.12, 0.20)   ## a sealed blot
const WAX := Color(0.72, 0.20, 0.25)          ## the seal on a sealed blot
const INK_GLYPH := Color("8e93c4")            ## ink icons on dark panels

# Score parts: chips are blue and Mult is red everywhere (numbers, pills, Lexicon tags).
const CHIPS := Color(0.58, 0.76, 0.88)
const MULT := Color("ef6670")

const TIER_COLORS := [Color("9fb7a3"), Color("8fb0d9"), Color("d5a6e6")]

# ── Fonts ─────────────────────────────────────────────────────────────────────
static var _display_font: Font
static var _bold_font: Font
static var _letter_textures: Dictionary = {}
static var _cell_textures: Dictionary = {}


## Serif display font (titles, tile letters). Falls back to the engine font if no serif is installed.
static func display_font() -> Font:
	if _display_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Playfair Display", "Georgia", "Cambria",
			"Times New Roman", "DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"])
		sf.font_weight = 700
		var fallbacks: Array[Font] = [ThemeDB.fallback_font]
		sf.fallbacks = fallbacks
		_display_font = sf
	return _display_font


## Bold variant of the engine font, used for buttons and numbers.
static func bold_font() -> Font:
	if _bold_font == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.7
		_bold_font = fv
	return _bold_font


# ── Textures ──────────────────────────────────────────────────────────────────
## Hand-tile artwork for a letter ("a".."z"); "" for the blank tile.
static func letter_texture(letter: String) -> Texture2D:
	var key := letter.to_upper() if letter != "" else "BLANK"
	if not _letter_textures.has(key):
		var path := "res://assets/tiles/letters/tile_%s.png" % key
		_letter_textures[key] = load(path) if ResourceLoader.exists(path) else null
	return _letter_textures[key]


## Board cell artwork: "empty", "tw", "dw", "tl", "dl".
static func cell_texture(kind: String) -> Texture2D:
	if not _cell_textures.has(kind):
		var path := "res://assets/tiles/cells/cell_%s.png" % kind
		_cell_textures[kind] = load(path) if ResourceLoader.exists(path) else null
	return _cell_textures[kind]


# ── Style boxes ───────────────────────────────────────────────────────────────
static func box(color: Color, radius: int = 10, border: int = 0, border_color: Color = Color.TRANSPARENT,
		pad: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	if pad > 0:
		sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


static func _button_boxes(theme: Theme, type_name: String, base: Color) -> void:
	var normal := box(base, 10, 0, Color.TRANSPARENT, 0)
	normal.content_margin_left = 22
	normal.content_margin_right = 22
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	normal.shadow_color = Color(0, 0, 0, 0.35)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 3)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base.lightened(0.14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base.darkened(0.18)
	pressed.shadow_size = 0
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = base.darkened(0.45)
	disabled.shadow_size = 0
	var focus := box(Color.TRANSPARENT, 10, 2, TEXT.darkened(0.2))
	focus.draw_center = false
	theme.set_stylebox("normal", type_name, normal)
	theme.set_stylebox("hover", type_name, hover)
	theme.set_stylebox("pressed", type_name, pressed)
	theme.set_stylebox("hover_pressed", type_name, pressed)
	theme.set_stylebox("disabled", type_name, disabled)
	theme.set_stylebox("focus", type_name, focus)
	theme.set_color("font_color", type_name, TEXT)
	theme.set_color("font_hover_color", type_name, Color.WHITE)
	theme.set_color("font_pressed_color", type_name, TEXT)
	theme.set_color("font_hover_pressed_color", type_name, TEXT)
	theme.set_color("font_focus_color", type_name, TEXT)
	theme.set_color("font_disabled_color", type_name, MUTED)
	theme.set_font("font", type_name, bold_font())
	theme.set_font_size("font_size", type_name, 20)


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = ThemeDB.fallback_font
	t.default_font_size = 20

	# Buttons
	_button_boxes(t, "Button", BTN_SECONDARY)
	for pair: Array in [["ConfirmButton", BTN_CONFIRM], ["DangerButton", BTN_DANGER],
			["NeutralButton", BTN_NEUTRAL], ["SecondaryButton", BTN_SECONDARY], ["BossButton", BTN_BOSS],
			["PanelButton", PANEL_LIGHT]]:
		t.set_type_variation(pair[0], "Button")
		_button_boxes(t, pair[0], pair[1])

	# Flat icon-style button (top-bar MENU etc.)
	t.set_type_variation("FlatButton", "Button")
	var flat := box(Color(1, 1, 1, 0.0), 8, 0, Color.TRANSPARENT, 8)
	var flat_hover := box(Color(1, 1, 1, 0.08), 8, 0, Color.TRANSPARENT, 8)
	t.set_stylebox("normal", "FlatButton", flat)
	t.set_stylebox("hover", "FlatButton", flat_hover)
	t.set_stylebox("pressed", "FlatButton", flat_hover)
	t.set_stylebox("hover_pressed", "FlatButton", flat_hover)
	t.set_stylebox("disabled", "FlatButton", flat)
	t.set_stylebox("focus", "FlatButton", StyleBoxEmpty.new())
	t.set_color("font_color", "FlatButton", TEXT_2)
	t.set_color("font_hover_color", "FlatButton", TEXT)
	t.set_font("font", "FlatButton", bold_font())
	t.set_font_size("font_size", "FlatButton", 18)

	# Labels
	t.set_color("font_color", "Label", TEXT)
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", display_font())
	t.set_font_size("font_size", "TitleLabel", 64)
	t.set_color("font_color", "TitleLabel", TEXT)
	t.set_type_variation("HeaderLabel", "Label")
	t.set_font("font", "HeaderLabel", display_font())
	t.set_font_size("font_size", "HeaderLabel", 34)
	t.set_type_variation("SubLabel", "Label")
	t.set_color("font_color", "SubLabel", TEXT_2)
	t.set_font_size("font_size", "SubLabel", 18)
	t.set_type_variation("MutedLabel", "Label")
	t.set_color("font_color", "MutedLabel", MUTED)
	t.set_font_size("font_size", "MutedLabel", 16)
	t.set_type_variation("StatLabel", "Label")
	t.set_font("font", "StatLabel", bold_font())
	t.set_font_size("font_size", "StatLabel", 22)

	# Panels
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14, 0, Color.TRANSPARENT, 16))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(CARD, 12, 2, CARD_BORDER, 14))
	t.set_type_variation("DarkCard", "PanelContainer")
	t.set_stylebox("panel", "DarkCard", box(PANEL_LIGHT, 12, 0, Color.TRANSPARENT, 14))
	t.set_type_variation("Sidebar", "PanelContainer")
	t.set_stylebox("panel", "Sidebar", box(PANEL, 14, 0, Color.TRANSPARENT, 14))
	var topbar := box(PANEL, 0, 0, Color.TRANSPARENT, 10)
	topbar.content_margin_left = 24
	topbar.content_margin_right = 24
	t.set_type_variation("TopBar", "PanelContainer")
	t.set_stylebox("panel", "TopBar", topbar)
	t.set_type_variation("Modal", "PanelContainer")
	t.set_stylebox("panel", "Modal", box(PANEL, 18, 3, PANEL_MID, 36))
	t.set_type_variation("Badge", "PanelContainer")
	var badge := box(BTN_BOSS, 8, 0, Color.TRANSPARENT, 0)
	badge.content_margin_left = 12
	badge.content_margin_right = 12
	badge.content_margin_top = 4
	badge.content_margin_bottom = 4
	t.set_stylebox("panel", "Badge", badge)

	# Tooltips
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_LIGHT, 10, 2, PANEL_MID, 12))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 17)

	# Progress bar
	t.set_stylebox("background", "ProgressBar", box(PANEL_LIGHT, 6))
	t.set_stylebox("fill", "ProgressBar", box(GOLD, 6))
	t.set_color("font_color", "ProgressBar", TEXT)

	# Sliders
	var slider := box(PANEL_LIGHT, 4)
	slider.content_margin_top = 4
	slider.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", box(BTN_CONFIRM, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(BTN_CONFIRM.lightened(0.15), 4))

	# Scroll bars
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.15), 6))
	t.set_stylebox("grabber", "VScrollBar", box(PANEL_MID, 6))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(PANEL_MID.lightened(0.15), 6))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(PANEL_MID.lightened(0.25), 6))

	# Rich text
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", bold_font())
	t.set_font_size("normal_font_size", "RichTextLabel", 18)
	t.set_font_size("bold_font_size", "RichTextLabel", 18)

	# Check boxes
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	return t


# ── Widget builders ───────────────────────────────────────────────────────────
static func label(text: String, variation: String = "", size: int = 0, color: Color = Color.TRANSPARENT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	if color.a > 0.0:
		l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func wrap_label(text: String, variation: String = "", size: int = 0,
		color: Color = Color.TRANSPARENT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, variation, size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, variation: String = "", min_width: int = 0, font_size: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	if min_width > 0:
		b.custom_minimum_size.x = min_width
	if font_size > 0:
		b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(GameAudio.play_click)
	return b


static func vbox(separation: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func panel(variation: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	if variation != "":
		p.theme_type_variation = variation
	return p


static func spacer(vertical: bool = true) -> Control:
	var c := Control.new()
	# Empty space shouldn't swallow the mouse: let hovers reach the parent's tooltip.
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func gap(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(height, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func center(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.add_child(child)
	return c


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier - 1, 0, TIER_COLORS.size() - 1)]


static func format_number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out


# ── Pills ─────────────────────────────────────────────────────────────────────
## [background, text] colours for a pill of `kind`: "chips", "mult" (added Mult), "xmult"
## (multiplied Mult), "seal", "smudge"/"ink", or a bonus square "dl", "tl", "dw", "tw".
static func pill_colors(kind: String) -> Array[Color]:
	match kind:
		"chips":
			return [CHIPS.darkened(0.62), CHIPS.lightened(0.3)]
		"mult":
			return [MULT.darkened(0.62), MULT.lightened(0.4)]
		"xmult":
			return [MULT.darkened(0.12), Color.WHITE]
		"seal":
			return [WAX, TEXT]
		"smudge", "ink":
			return [INK.lightened(0.28), TEXT]
		"dl":
			return [CELL_DL, TILE_TEXT]
		"tl":
			return [CELL_TL, TILE_TEXT]
		"dw":
			return [CELL_DW, TILE_TEXT]
		"tw":
			return [CELL_TW, TILE_TEXT]
	return [PANEL_MID, TEXT]


## A small rounded value tag, e.g. a blue "+5" (chips) or a red "×2" (Mult).
static func pill(text: String, kind: String, font_size: int = 15, tip: String = "") -> PanelContainer:
	var cols := pill_colors(kind)
	var p := PanelContainer.new()
	var sb := box(cols[0], 6)
	sb.content_margin_left = maxi(5, font_size / 2)
	sb.content_margin_right = sb.content_margin_left
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	var l := label(text, "StatLabel", font_size, cols[1])
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## Short pill text for one of Scorer.WordScore.parts: "D ×2" on a DL square, "DW ×2",
## "Sealed ×2", "Isogram +2×".
static func part_text(part: Dictionary) -> String:
	var kind := str(part["kind"])
	var label_text := str(part["label"])
	var value := str(part["value"])
	match kind:
		"dl", "tl":
			var letter := label_text.get_slice("'", 1)
			return "%s %s" % [letter, value]
		"dw", "tw":
			return "%s %s" % ["TW" if kind == "tw" else "DW", value]
		"seal":
			return "Sealed %s" % value if label_text == "Sealed blot" else "%s %s" % [label_text, value]
		"smudge":
			return "Smudged %s" % value
	return "%s %s" % [label_text, value]


## Mult as shown in compact places: "2", "1.5", "12".
static func fmt_mult(m: float) -> String:
	return str(int(roundf(m))) if is_equal_approx(m, roundf(m)) else "%.1f" % m


# ── Modals ────────────────────────────────────────────────────────────────────
## Opens `content` in a centred dialog over a dimmed backdrop. Returns the overlay;
## close it with close_modal().
static func open_modal(from: Node, content: Control, dim: float = 0.7) -> Control:
	var host := from.get_tree().get_first_node_in_group("modal_host") as Control
	var overlay := Control.new()
	full_rect(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.03, 0.05, dim)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(backdrop)
	overlay.add_child(backdrop)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_rect(cc)
	overlay.add_child(cc)
	var box_panel := panel("Modal")
	box_panel.add_child(content)
	cc.add_child(box_panel)
	host.add_child(overlay)
	overlay.modulate.a = 0.0
	overlay.create_tween().tween_property(overlay, "modulate:a", 1.0, 0.18)
	return overlay


static func close_modal(overlay: Control) -> void:
	if overlay == null or not is_instance_valid(overlay) or overlay.is_queued_for_deletion():
		return
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.queue_free()


static func is_modal_open(from: Node) -> bool:
	var host := from.get_tree().get_first_node_in_group("modal_host")
	if host == null:
		return false
	for c in host.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


## Music / SFX volume sliders and the fullscreen toggle (main-menu Settings and the pause menu).
static func audio_settings() -> VBoxContainer:
	var col := vbox(14)
	var rows := [
		["Music", GameAudio.music_volume, GameAudio.set_music_volume],
		["Sound effects", GameAudio.sfx_volume, GameAudio.set_sfx_volume],
	]
	for row: Array in rows:
		var h := hbox(16)
		var l := label(str(row[0]), "", 20)
		l.custom_minimum_size.x = 170
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.01
		s.value = float(row[1])
		s.custom_minimum_size = Vector2(300, 28)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(row[2])
		h.add_child(s)
		col.add_child(h)
	var fs := CheckBox.new()
	fs.text = "Fullscreen"
	fs.focus_mode = Control.FOCUS_NONE
	fs.button_pressed = bool(Meta.get_setting("fullscreen", false))
	fs.toggled.connect(func(on: bool) -> void:
		Meta.set_setting("fullscreen", on)
		Meta.apply_display_settings())
	col.add_child(fs)
	return col
