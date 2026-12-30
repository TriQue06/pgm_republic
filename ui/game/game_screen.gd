extends Control
## OYUN EKRANI: parçaları yerleştirir, durum sinyallerini tek bir yenilemede
## toplar. Kural bilmez; her parça kendi verisini CardManager ve
## GovernmentManager'dan okur (bkz. AGENTS.md "Arayüz").

const TIME_REFRESH := 0.25

var ctx := GameContext.new()
var top_bar := TopBar.new()
var players := PlayersPanel.new()
var stage := MapStage.new()
var column := StatusColumn.new()
var panel := column.panel
var action_bar := ActionBar.new()
var news := NewsDirector.new()
var flow := FlowDirector.new()
var _dirty := true
var _time_wait := 0.0
var _last_turn_peer := -1

static var _autosaved_round := -1

func _ready() -> void:
	AudioManager.play_game_music()
	# Kurucu iki seçmen grubu hedefli başlar; ekran yeniden açılınca korunur.
	var mine := PartyManager.data_of(ctx.me())
	TargetHelper.start_game(str([mine.get("name", ""), mine.get("core", []), CardManager._province_ids.hash()]), mine.get("core", []))
	_build()
	_connect_state()
	_on_turn_changed(CardManager.current_turn_peer_id())
	_refresh()

func _build() -> void:
	for part in [top_bar, players, stage, column, action_bar]:
		part.setup(ctx)
	var rows := UiKit.vbox(0)
	rows.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(rows)
	rows.add_child(top_bar)
	var middle := UiKit.hbox(0)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	rows.add_child(middle)
	var left := UiKit.vbox(0)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(left)
	middle.add_child(column)
	var field := UiKit.hbox(0)
	field.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(field)
	field.add_child(players)
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	field.add_child(stage)
	left.add_child(action_bar)
	ctx.view_requested.connect(_on_view_requested)
	ctx.overlay_requested.connect(func(_id): flow.toggle_protocol())
	panel.view_changed.connect(_on_view_changed)
	add_child(news)
	flow.setup(self, ctx, news, action_bar)
	add_child(flow)

func _connect_state() -> void:
	for source in [CardManager.inventories_updated, CardManager.turn_order_updated, CardManager.round_advanced,
			CardManager.seats_changed, CardManager.opinion_changed, CardManager.disaster_changed, CardManager.cabinet_changed, CardManager.legislature_changed, CardManager.game_over,
			GovernmentManager.phase_changed, GovernmentManager.government_changed, GovernmentManager.proposal_changed,
			GovernmentManager.scores_changed, PartyManager.parties_updated, MultiplayerManager.settings_updated]:
		source.connect(queue_refresh)
	CardManager.turn_changed.connect(_on_turn_changed)
	CardManager.economy_event.connect(func(_data): queue_refresh())
	CardManager.event_logged.connect(func(_entry): if panel.current == &"log": panel.request_refresh())
	CardManager.card_played.connect(_on_card_played)

func queue_refresh() -> void:
	_dirty = true

func _process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return  # odadan çıkıldı, ekran kararıyor
	# Yenileme düğmeleri baştan kurar: basılı düğme elden kaçmasın.
	if _dirty and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_refresh()
	_time_wait -= delta
	if _time_wait <= 0.0:
		_time_wait = TIME_REFRESH
		top_bar.refresh_time()
		action_bar.refresh_time()
		flow.refresh_waiting()

func _refresh() -> void:
	_dirty = false
	if not ctx.targeting.is_empty() and not ctx.can_move():
		ctx.cancel_targeting()
	top_bar.refresh()
	players.refresh()
	stage.refresh()
	column.refresh()
	action_bar.refresh()
	flow.refresh()
	panel.request_refresh()

func _on_view_requested(id: StringName, arg: Dictionary) -> void:
	if id == &"presidency":
		flow.toggle_protocol()
		return
	flow.close_protocol()
	panel.open_view(id, arg)

func _on_view_changed(_id: StringName) -> void:
	if panel.view is LogView and not (panel.view as LogView).focus_requested.is_connected(stage.focus_event):
		(panel.view as LogView).focus_requested.connect(stage.focus_event)

func _on_turn_changed(_peer_id: int) -> void:
	queue_refresh()
	_maybe_autosave()
	var current := CardManager.current_turn_peer_id()
	if current == _last_turn_peer:
		return
	_last_turn_peer = current
	if current != ctx.me() or CardManager.game_finished:
		return
	var org_part := CardManager.org_income(current)
	ctx.toast(L.t("Sıra sende: kasana +%s girdi%s (kasada %s).") % [GameRules.cost_text(CardManager.turn_income(current)),
		(L.t(", teşkilatlardan %s dahil") % GameRules.cost_text(org_part)) if org_part > 0 else "", GameRules.cost_text(CardManager.funds_of(current))])
	AudioManager.play("turn_start")

func _on_card_played(peer_id: int, card_type: String) -> void:
	if peer_id == ctx.me() and CardManager.is_anonymous_card(card_type):
		ctx.toast(L.t("Gizli hamle uygulandı. Haber tur sonunda yayınlanacak."))

## Çevrim dışı oyunda her turun başında bir kez.
func _maybe_autosave() -> void:
	if get_tree().get_script() != null or not MultiplayerManager.offline_mode or CardManager.round_number == _autosaved_round \
			or CardManager.is_turn_blocked() or SaveGame.block_reason() != "":
		return
	_autosaved_round = CardManager.round_number
	(func(): SaveGame.save(SaveGame.AUTOSAVE_SLOT)).call_deferred()

## Esc / sağ tık önce hedeflemeyi, sonra paneli kapatır; menü en son açılır.
func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("ui_cancel") \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)
	if not back:
		return
	if not ctx.targeting.is_empty():
		ctx.cancel_targeting()
	elif panel.current != &"":
		panel.close()
	else:
		return
	get_viewport().set_input_as_handled()
