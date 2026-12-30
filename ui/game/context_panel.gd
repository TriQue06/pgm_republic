class_name ContextPanel
extends PanelContainer
## SAĞ PANEL: seçilen konunun görünümünü (GameView) barındırır. Başlık ve
## eylem alanı sabit, içerik kayar. Fare basılıyken yeniden kurulmaz:
## tıklama ya da kaydırıcı sürüklemesi yarıda kalmaz.

signal view_changed(id: StringName)

const WIDTH := 340.0
var ctx: GameContext
var current: StringName = &""
var view: GameView
var _title: Label
var _back: Button
var _scroll: SmoothScrollContainer
var _holder: VBoxContainer
var _footer: VBoxContainer
var _footer_box: PanelContainer
var _dirty := false

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_LEFT, UiTheme.PANEL))
	var box := UiKit.vbox(0)
	add_child(box)
	var head := UiKit.hbox(4)
	_back = UiKit.icon_button("chevL", L.t("Geri"), func(): view.go_back(), 28)
	head.add_child(_back)
	_title = UiKit.fill_label("", UiTheme.FS_HEAD, UiTheme.TEXT, true)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_title)
	var close_button := UiKit.icon_button("x", L.t("Kapat"), close, 28)
	close_button.set_meta("action_id", "close_panel")
	head.add_child(close_button)
	var head_pad := UiKit.margin(head, UiTheme.PAD, 6)
	head_pad.custom_minimum_size.y = 40
	box.add_child(head_pad)
	box.add_child(UiKit.rule())
	_holder = UiKit.vbox(0)
	_scroll = UiKit.scroll(UiKit.margin(_holder, UiTheme.PAD, 8))
	box.add_child(_scroll)
	_footer = UiKit.vbox(6)
	_footer_box = UiKit.panel(UiSkin.band(SIDE_TOP, UiTheme.PANEL), UiKit.margin(_footer, UiTheme.PAD, 10))
	box.add_child(_footer_box)
	hide()

func open_view(id: StringName, arg: Dictionary = {}) -> void:
	var toggle := bool(arg.get("toggle", false))
	if toggle and id == current:
		close()
		return
	var fresh := id != current
	if fresh:
		var old := view
		current = &""
		if old != null:
			old.on_closed()
			_holder.remove_child(old)
			old.queue_free()
		view = _create(id)
		view.ctx = ctx
		view.footer = _footer
		view.closed.connect(close)
		view.rebuild_requested.connect(request_refresh)
		_holder.add_child(view)
		current = id
	view.open(arg)
	_scroll.scroll_vertical = 0
	show()
	_refresh_now()
	if fresh:
		UiMotion.fade_in(_holder, 0.12)
	view_changed.emit(current)

func close() -> void:
	if current == &"":
		return
	var old := view
	current = &""
	view = null
	hide()
	UiKit.clear(_footer)
	old.on_closed()
	_holder.remove_child(old)
	old.queue_free()
	ctx.cancel_targeting()
	view_changed.emit(&"")

func request_refresh() -> void:
	_dirty = true

func _process(_delta: float) -> void:
	if _dirty and view != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_refresh_now()

func _refresh_now() -> void:
	_dirty = false
	var at := _scroll.scroll_vertical
	_title.text = view.title()
	_back.visible = view.has_back()
	view.refresh()
	_footer_box.visible = _footer.get_child_count() > 0
	if at > 0:
		_restore_scroll.call_deferred(at)

func _restore_scroll(at: int) -> void:
	_scroll.scroll_vertical = at

static func _create(id: StringName) -> GameView:
	match id:
		&"province": return ProvinceView.new()
		&"party": return PartyView.new()
		&"parties": return PartiesView.new()
		&"parliament": return ParliamentView.new()
		&"government": return GovernmentView.new()
		&"country": return CountryView.new()
		&"actions": return ActionsView.new()
		&"laws": return LawsView.new()
		&"society": return SocietyView.new()
		&"market": return MarketView.new()
		&"card": return CardView.new()
		&"aid": return AidView.new()
	return LogView.new()
