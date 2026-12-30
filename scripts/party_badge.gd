class_name PartyBadge
extends RefCounted
## PARTİ LOGOSU: parti renginde kare zemin + parti simgesi. Kendi partin ince
## açık çerçeveyle ayrılır.

const ICON_SHARE := 0.62

## Ortalanmış ve fareye geçirgen logo.
static func medal(party: Dictionary, side: float) -> Control:
	var out := build(party, Vector2(side, side), 128 if side > 60.0 else 64)
	out.size = Vector2(side, side)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out

static func build(party: Dictionary, size: Vector2, icon_pixel_size: int, is_self: bool = false) -> Control:
	var out := Control.new()
	out.custom_minimum_size = size
	out.mouse_filter = Control.MOUSE_FILTER_STOP
	var tile := Panel.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := UiSkin.flat(Color(party.get("bg_color", UiTheme.SLOT), 1.0), maxi(2, int(size.y * 0.1)))
	if is_self:
		style.set_border_width_all(maxi(1, int(roundf(size.y * 0.06))))
		style.border_color = UiTheme.TEXT
	tile.add_theme_stylebox_override("panel", style)
	out.add_child(tile)
	if party.has("icon_index"):
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = PartyPresets.get_icon_texture(party["icon_index"], icon_pixel_size, size.y * ICON_SHARE)
		icon.modulate = party.get("icon_color", Color.WHITE)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var pad := (1.0 - ICON_SHARE) * 0.5
		icon.anchor_left = pad
		icon.anchor_top = pad
		icon.anchor_right = 1.0 - pad
		icon.anchor_bottom = 1.0 - pad
		out.add_child(icon)
	return out
