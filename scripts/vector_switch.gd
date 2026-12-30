class_name VectorSwitch
extends CheckButton
## ANAHTAR: kapalıyken oyuk ray, açıkken vurgu renginde. Godot'nun simgesi
## görünmez (boş doku yalnız yer tutar).

const W := 40.0
const H := 20.0

static var _blank: ImageTexture

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(W, H)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(int(W), int(H), false, Image.FORMAT_RGBA8))
	for icon in ["checked", "unchecked", "checked_disabled", "unchecked_disabled",
			"checked_mirrored", "unchecked_mirrored", "checked_disabled_mirrored", "unchecked_disabled_mirrored"]:
		add_theme_icon_override(icon, _blank)
	toggled.connect(func(_on): queue_redraw())

func _draw() -> void:
	var at := Vector2(size.x - W, (size.y - H) * 0.5).round()
	var track := UiSkin.bordered(UiTheme.ACCENT if button_pressed else UiTheme.SLOT, UiTheme.LINE_STRONG)
	if disabled:
		track.bg_color = track.bg_color.lerp(UiTheme.PANEL, 0.5)
	draw_style_box(track, Rect2(at, Vector2(W, H)))
	draw_style_box(UiSkin.flat(UiTheme.TEXT if not disabled else UiTheme.TEXT_DIM, 2),
		Rect2(at + Vector2(W - 17.0 if button_pressed else 3.0, 3.0), Vector2(14.0, H - 6.0)))
