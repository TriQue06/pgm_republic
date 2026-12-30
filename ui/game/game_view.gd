class_name GameView
extends VBoxContainer
## SAĞ PANEL GÖRÜNÜMÜ: her konu (il, parti, meclis...) bundan türer. Panel
## durum değişince refresh() çağırır; görünüm kendini baştan çizer, yalnız
## oyuncunun seçimlerini (sekme, taslak) alanlarında saklar.

signal closed
signal rebuild_requested

var ctx: GameContext
## Panelin altında sabit duran eylem alanı.
var footer: VBoxContainer
var _built_actions := 0

func _init() -> void:
	add_theme_constant_override("separation", UiTheme.GAP_S)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func title() -> String:
	return ""

## Görünüm açılırken: arg isteğe bağlı hedef ({"id": ...}).
func open(_arg: Dictionary) -> void:
	pass

func has_back() -> bool:
	return false

func go_back() -> void:
	pass

func build() -> void:
	pass

func on_closed() -> void:
	pass

func refresh() -> void:
	UiKit.clear(self)
	UiKit.clear(footer)
	build()
	footer.visible = footer.get_child_count() > 0

func rebuild() -> void:
	rebuild_requested.emit()

## Eylem düğmesi; yapılamıyorsa sönük ve altında nedeni yazar.
func action(parent: Control, text: String, reason: String, on_press: Callable, kind: StringName = UiSkin.PRIMARY, icon_name: String = "") -> Button:
	var button := UiKit.button(text, on_press, kind, icon_name)
	button.disabled = reason != ""
	parent.add_child(button)
	if reason != "":
		var why := UiKit.note(reason, UiTheme.TEXT_DIM, UiTheme.FS_TINY)
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		parent.add_child(why)
	return button

func section(text: String, extra: String = "") -> void:
	add_child(UiKit.section(text, extra))
