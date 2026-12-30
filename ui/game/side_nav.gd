class_name SideNav
extends PanelContainer
## SOL GEZİNME: RoleProfile'daki başlıklar, simge olarak. Açık başlığa
## yeniden basmak sağ paneli kapatır.

const WIDTH := 52.0

var ctx: GameContext
var active: StringName = &""
var _box: VBoxContainer

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_RIGHT, UiTheme.PANEL))
	_box = UiKit.vbox(4)
	add_child(UiKit.margin(_box, 6, 8))

func set_active(id: StringName) -> void:
	# Alt görünümler kendi başlığının altında yanar.
	active = {&"party": &"parties", &"actions": &"government", &"laws": &"parliament"}.get(id, id)
	refresh()

func refresh() -> void:
	UiKit.clear(_box)
	var me := ctx.me()
	for id in RoleProfile.nav_items(me):
		var info: Array = RoleProfile.NAV[id]
		var button := UiKit.icon_button(info[0], L.t(info[1]), func(): ctx.open(id, {"toggle": true}), 40)
		UiKit.set_icon(button, info[0], 20)
		button.set_meta("nav", id)
		var on: bool = id == active
		for state in UiSkin.BUTTON_STATES:
			var box := UiSkin.flat(UiTheme.SLOT if on else (UiTheme.ROW_HOVER if state == "hover" else Color.TRANSPARENT))
			if on:
				box.border_width_left = 3
				box.border_color = UiTheme.ACCENT_TEXT
			button.add_theme_stylebox_override(state, box)
		for key in UiSkin.ICON_KEYS:
			button.add_theme_color_override(key, UiTheme.TEXT if on else UiTheme.TEXT_MUTED)
		var count := _badge_of(id, me)
		if count > 0:
			var dot := UiKit.label(str(count), UiTheme.FS_TINY - 1, UiTheme.ON_COLOR, true)
			dot.add_theme_stylebox_override("normal", _dot_style())
			dot.position = Vector2(24, 2)
			button.add_child(dot)
		_box.add_child(button)

static func _dot_style() -> StyleBoxFlat:
	var out := UiSkin.flat(UiTheme.BAD)
	out.content_margin_left = 4
	out.content_margin_right = 4
	return out

## Bekleyen iş sayısı: protokol teklifleri, protestolar.
func _badge_of(id: StringName, me: int) -> int:
	match id:
		&"presidency":
			var pid := CardManager.party_of(me)
			return CardManager.protocol_offers_to(pid).size() if CardManager.protocol_owner_of(pid) == -1 else 0
		&"society":
			return CardManager.society.protests.size()
	return 0
