class_name VoterGroupIcon
extends Control
## Seçmen grubunun simgesi: grubun renginde karo + üstünde grubun Material
## simgesi (GroupIconSvg; dosyaya bağlı değil). Simge adı ve renk VoterGroups'tan.

var group: String = ""
## Rozet yerine sadece sembol (renkli) çizilsin mi?
var bare: bool = false
## Pul ve sembol rengi değiştirilebilir.
var tile_override := Color(0, 0, 0, 0)
var ink_override := Color(0, 0, 0, 0)
## Grup yerine başka bir simge (GroupIconSvg anahtarı; afet simgeleri).
var icon_override := ""

static func make(group_id: String, size_px: float = 22.0, bare_icon: bool = false) -> VoterGroupIcon:
	var icon := VoterGroupIcon.new()
	icon.group = group_id
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.bare = bare_icon
	icon.custom_minimum_size = Vector2(size_px, size_px)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func set_group(group_id: String) -> void:
	group = group_id
	icon_override = ""
	tile_override = Color(0, 0, 0, 0)
	ink_override = Color(0, 0, 0, 0)
	queue_redraw()

## Seçmen grubu pulu gibi afet pulu: afetin renginde kare + afet simgesi.
func set_disaster(kind: String) -> void:
	icon_override = "d_" + kind
	tile_override = Disaster.icon_color(kind)
	ink_override = UiSkin.text_on(tile_override)
	queue_redraw()

func _draw() -> void:
	var side := minf(size.x, size.y)
	if side <= 0.0 or (group == "" and icon_override == ""):
		return
	var icon_name := icon_override if icon_override != "" else VoterGroups.icon(group)
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	var r := side * 0.5
	var ink := Color.WHITE
	if bare:
		ink = ink_override if ink_override.a > 0.0 else VoterGroups.color(group)
		draw_symbol(self, icon_name, c, r * 0.9, ink)
		return
	if ink_override.a > 0.0:
		ink = ink_override
	var tile := tile_override if tile_override.a > 0.0 else VoterGroups.color(group)
	draw_style_box(UiSkin.flat(tile, maxi(2, int(side * 0.1))), Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0))
	draw_symbol(self, icon_name, c, r * 0.7, ink)

## Sembolü başka bir CanvasItem'a da çizebilmek için (harita lejantı vb.).
## 0.0.243: semboller Material simgeleri (GroupIconSvg); c merkezli, yarı
## genişliği s olan kareye ink renginde çizilir.
static func draw_symbol(canvas: CanvasItem, icon_name: String, c: Vector2, s: float, ink: Color) -> void:
	# Ekrandaki gerçek piksel boyu (pencere ölçeği dahil): simge o boyda rasterleşir.
	var xform := canvas.get_viewport().get_final_transform() * canvas.get_global_transform_with_canvas()
	var px := int(ceil(s * 2.0 * maxf(0.01, xform.get_scale().x)))
	var tex := GroupIconSvg.texture_px(icon_name, px)
	if tex == null:
		return
	canvas.draw_texture_rect(tex, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), false, ink)
