class_name CollectorCard
extends Control
## KART: görsel, altında ad şeridi; ince çerçevenin rengi nadirliktir. Büyük
## boyda adın altında etki metni de yazar. Paketler düz bir paket yüzüyle
## çizilir. Eldeki, pazardaki ve açılan kart aynı bileşendir.

## Bundan dar kartta ad yazılmaz (adı ipucunda ve kart görünümünde).
const TITLE_FROM := 70.0

var card_type: String = ""
var description: String = ""
var _art: TextureRect
var _title: Label
var _desc: Label

## with_text: adın altına etki metninin ilk paragrafı yazılır.
static func make(p_card_type: String, size_px: Vector2, with_text: bool = false) -> CollectorCard:
	var card := CollectorCard.new()
	card.card_type = p_card_type
	card.description = CardPresets.card_description(p_card_type).split("\n")[0] if with_text else ""
	card.custom_minimum_size = size_px
	card.size = size_px
	return card

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true

func kind_color() -> Color:
	return CardPresets.PACKS[card_type]["color"] if CardPresets.PACKS.has(card_type) \
		else CardPresets.rarity_color(card_type, CardFace.color_of(card_type))

func _ready() -> void:
	resized.connect(_layout)
	if not CardPresets.PACKS.has(card_type):
		_art = TextureRect.new()
		_art.texture = CardPresets.get_card_texture(card_type)
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art.mouse_filter = MOUSE_FILTER_IGNORE
		_art.clip_contents = true
		add_child(_art)
	_title = UiKit.label(CardPresets.card_short_title(card_type).replace("\n", " "), UiTheme.FS_SMALL, UiTheme.TEXT, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	add_child(_title)
	_desc = UiKit.note(description, UiTheme.TEXT_MUTED, UiTheme.FS_TINY)
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_desc)
	_layout()

func _edge() -> float:
	return 2.0 if size.x < 100.0 else 3.0

## Görselin alt sınırı.
func _art_bottom() -> float:
	if size.x < TITLE_FROM:
		return size.y - _edge()
	return size.y * (0.6 if description != "" else 1.0) - _title_height()

func _title_height() -> float:
	return clampf(size.x * 0.2, 18.0, 34.0)

func _layout() -> void:
	if _title == null:
		return
	var edge := _edge()
	var bottom := _art_bottom()
	if _art != null:
		_art.position = Vector2(edge, edge)
		_art.size = Vector2(size.x - edge * 2.0, bottom - edge)
	_title.visible = size.x >= TITLE_FROM
	_title.position = Vector2(edge + 3.0, bottom)
	_title.size = Vector2(size.x - edge * 2.0 - 6.0, _title_height())
	_title.add_theme_font_size_override("font_size", _fit_title())
	_desc.visible = description != "" and _title.visible
	_desc.position = Vector2(edge + 6.0, bottom + _title_height())
	_desc.size = Vector2(size.x - (edge + 6.0) * 2.0, size.y - _desc.position.y - edge)
	queue_redraw()

func _fit_title() -> int:
	var px := clampi(int(_title_height() * 0.52), 9, 18)
	while px > 8 and UiTheme.font(true).get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _title.size.x:
		px -= 1
	return px

func _draw() -> void:
	var color := kind_color()
	draw_style_box(UiSkin.bordered(UiTheme.PANEL, color, int(_edge())), Rect2(Vector2.ZERO, size))
	if _art != null:
		return
	# Paket: renkli yüz, kapak çizgisi ve kart simgesi.
	var edge := _edge()
	var face := Rect2(edge, edge, size.x - edge * 2.0, _art_bottom() - edge)
	draw_rect(face, color.darkened(0.45))
	draw_rect(Rect2(face.position, Vector2(face.size.x, face.size.y * 0.16)), color.darkened(0.2))
	var side := minf(face.size.x, face.size.y) * 0.44
	UiIcons.draw(self, "cards", Rect2(face.get_center() + Vector2(0, face.size.y * 0.06) - Vector2(side, side) * 0.5, Vector2(side, side)), color.lightened(0.45), 1.8)
