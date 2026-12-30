class_name FlowDirector
extends Node
## OYUN AKIŞI: tam ekran anlar (seçim, hükümet kurma, afet, kabine, yasama, protokol,
## paket, oyun sonu) ne zaman açılır. Ekranların kendisi burada değildir.

const RESULTS := "res://scenes/ElectionResults.tscn"
const FORMATION := "res://scenes/GovernmentFormation.tscn"

var ctx: GameContext
var news: NewsDirector
var bar: ActionBar
## Seçim sonuçlarına geçiliyor: hükümet kurma ekranı araya girmesin.
var leaving := false
var _host: Control
var _disaster: DisasterScreen
var _cabinet: CabinetMeeting
var _legislature: LegislatureMeeting
var _endgame: Control
var _protocol: ProtocolScreen
var _waiting: Control
var _waiting_text: Label
var _waiting_badge: CenterContainer
var _waiting_holder := -1

func setup(host: Control, context: GameContext, news_director: NewsDirector, action_bar: ActionBar) -> void:
	_host = host
	ctx = context
	news = news_director
	bar = action_bar

func _ready() -> void:
	_build_waiting()
	CardManager.election_completed.connect(_on_election.bind(true))
	CardManager.runoff_completed.connect(_on_election.bind(false))
	CardManager.game_over.connect(_on_game_over)
	CardManager.pack_opened.connect(_on_pack)
	CardManager.cabinet_changed.connect(_on_cabinet)
	CardManager.legislature_changed.connect(_on_legislature)
	CardManager.disaster_changed.connect(_on_disaster)
	GovernmentManager.phase_changed.connect(_on_phase)
	_on_cabinet.call_deferred()
	_on_legislature.call_deferred()
	_on_disaster.call_deferred()
	_on_phase.call_deferred()
	if CardManager.game_finished:
		_on_game_over.call_deferred()

func _on_election(briefing: bool) -> void:
	if leaving:
		return
	leaving = true
	SettingsOverlay.close_for_event()
	close_protocol()
	if news.is_playing():
		await news.fx.drained
	var items := ElectionBriefing.collect() if briefing else {}
	if is_inside_tree() and not items.is_empty():
		var papers := ElectionBriefing.new()
		_host.add_child(papers)
		papers.present(items)
		await papers.finished
	if is_inside_tree():
		SceneTransition.freeze_and_fade_to_scene(RESULTS)

func _on_game_over() -> void:
	if not is_instance_valid(_endgame):
		_endgame = EndgameSequence.new()
		_host.add_child(_endgame)
		AudioManager.play_music("credits")

func _on_pack(event: Dictionary) -> void:
	var opener := PackOpener.new()
	opener.pack_id = String(event.get("card", CardPresets.PACK_BASIC))
	opener.draws = event.get("draws", [])
	opener.from_rect = Rect2(bar.hand_target() - ActionBar.CARD * 0.5, ActionBar.CARD)
	opener.hand_target = bar.hand_target
	bar.held_cards = opener.draws.filter(func(d): return String(d.get("result", "")) == "hand").size()
	opener.card_landed.connect(func(_type: String):
		bar.held_cards = maxi(0, bar.held_cards - 1)
		bar.refresh())
	opener.finished.connect(func():
		bar.held_cards = 0
		bar.refresh())
	_host.add_child(opener)

static func _open(view: Variant) -> bool:
	return is_instance_valid(view) and not (view as Node).is_queued_for_deletion()

func _on_disaster() -> void:
	if not is_inside_tree():
		return
	if _open(_disaster) and not _disaster._closing:
		_disaster.sync()
	elif CardManager.disaster_stage() != "":
		_disaster = DisasterScreen.new()
		_disaster.hold = news.is_playing
		_host.add_child(_disaster)

func _on_cabinet() -> void:
	if not is_inside_tree():
		return
	if _open(_cabinet) and not _cabinet._closing:
		_cabinet.sync()
	elif CardManager.cabinet_stage() != "":
		_cabinet = CabinetMeeting.new()
		_host.add_child(_cabinet)

func _on_legislature() -> void:
	if not is_inside_tree():
		return
	if _open(_legislature) and not _legislature._closing:
		_legislature.sync()
	elif CardManager.legislature_stage() != "":
		_legislature = LegislatureMeeting.new()
		_host.add_child(_legislature)

# --- Başkanlık protokolü ------------------------------------------------------------------

func toggle_protocol() -> void:
	if _protocol != null and _protocol.visible:
		close_protocol()
		return
	if _protocol == null:
		_protocol = ProtocolScreen.new()
		_protocol.closed.connect(close_protocol)
		_host.add_child(_protocol)
	_protocol.show()
	refresh()
	UiMotion.fade_in(_protocol, 0.15)

func close_protocol() -> void:
	if _protocol != null:
		_protocol.hide()

func refresh() -> void:
	if _protocol != null and _protocol.visible:
		if not RoleProfile.is_open(&"presidency"):
			close_protocol()
			return
		_protocol.refresh()
		_protocol.set_vote_alert(GovernmentManager.is_voting() and not GovernmentManager.has_voted(ctx.me())
			and GovernmentManager.eligible_voter_ids().has(ctx.me()))
	refresh_waiting()

# --- Hükümet kuruluyor --------------------------------------------------------------------

func _on_phase() -> void:
	refresh_waiting()
	if not leaving and is_inside_tree() and GovernmentManager.phase == GovernmentManager.Phase.FORMING \
			and GovernmentManager.is_my_mandate() and not CardManager.game_finished:
		SceneTransition.fade_to_scene(FORMATION)

func _build_waiting() -> void:
	_waiting = UiKit.dim(0.94)
	_waiting.hide()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting.add_child(center)
	var box := UiKit.vbox(UiTheme.GAP_L)
	center.add_child(box)
	_waiting_badge = CenterContainer.new()
	box.add_child(_waiting_badge)
	_waiting_text = UiKit.label("", UiTheme.FS_HEAD, UiTheme.TEXT, true)
	_waiting_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_waiting_text)
	_host.add_child.call_deferred(_waiting)

## Görev başkasındayken: kim kuruyor, kaç saniyesi kaldı.
func refresh_waiting() -> void:
	_waiting.visible = GovernmentManager.phase == GovernmentManager.Phase.FORMING and not GovernmentManager.is_my_mandate() and not leaving \
		and GovernmentManager.phase_seconds_left() <= GameRules.FORMATION_TIMEOUT + 0.5
	if not _waiting.visible:
		return
	var holder := GovernmentManager.mandate_peer_id()
	if holder != _waiting_holder:
		_waiting_holder = holder
		UiKit.clear(_waiting_badge)
		_waiting_badge.add_child(UiKit.badge(PartyManager.data_of(holder), 84))
	_waiting_text.text = L.t("HÜKÜMET KURULUYOR\n\n%s (%s)\ngörev dağılımını hazırlıyor…\n\n%d. teklif hakkı  ·  Süre: %s") % [
		UiKit.party_name(holder), PoliticianPresets.display_name(holder), GovernmentManager.current_attempt_number(),
		GameRules.format_seconds(GovernmentManager.phase_seconds_left())]
