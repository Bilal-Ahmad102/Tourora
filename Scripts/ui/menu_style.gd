extends RefCounted

## Look shared by the title screen, pause menu and settings: the same dark panels, gold accent
## and Outfit fonts as the time dial. A focused control gets a gold outline, so the controller
## always shows where it is.

const PANEL = Color(0.07, 0.09, 0.13, 0.82)
const ACCENT = Color(1.0, 0.78, 0.35)
const BOLD = preload("res://Assets/UI/fonts/outfit-600.woff2")
const LIGHT = preload("res://Assets/UI/fonts/outfit-300.woff2")


static func box(color: Color, radius: int = 12, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(2)
	return style


static func label(text: String, size: int, bold := false, alpha := 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", BOLD if bold else LIGHT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, alpha))
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(280, 52)
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 20)
	style_button(b)
	b.pressed.connect(on_press)
	return b


static func style_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", box(PANEL))
	b.add_theme_stylebox_override("hover", box(PANEL.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", box(ACCENT))
	b.add_theme_stylebox_override("hover_pressed", box(ACCENT.lightened(0.15)))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 12, ACCENT))
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(0.12, 0.1, 0.08))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.12, 0.1, 0.08))


static func style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.15)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := track.duplicate()
	fill.bg_color = ACCENT
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = ACCENT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	focus.expand_margin_left = 8
	focus.expand_margin_right = 8
	focus.expand_margin_top = 6
	focus.expand_margin_bottom = 6
	s.add_theme_stylebox_override("focus", focus)
