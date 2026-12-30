class_name PlayersPanel
extends PanelContainer
## SOL PANEL: partiler sıra düzeninde; sırası gelen, vekil sayısı ve hükümet
## ortakları. Satıra dokununca parti, başlığa dokununca puan tablosu açılır.

const WIDTH := 172.0

var ctx: GameContext
var _box: VBoxContainer

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_RIGHT, UiTheme.PANEL))
	_box = UiKit.vbox(3)
	var scroll := UiKit.scroll(UiKit.margin(_box, 6, 6))
	add_child(scroll)

func refresh() -> void:
	UiKit.clear(_box)
	_box.add_child(_header())
	var order: Array = CardManager.turn_order if not CardManager.turn_order.is_empty() else MultiplayerManager.players.keys()
	var shown: Array = []
	for peer_id in order:
		var pid := CardManager.party_of(int(peer_id))
		if not shown.has(pid):
			shown.append(pid)
			_box.add_child(_row(pid))

func _header() -> Button:
	var row := UiKit.hbox(6)
	row.add_child(UiKit.icon("flag", 15, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(L.t("Partiler"), UiTheme.FS_SMALL, UiTheme.TEXT, true))
	row.add_child(UiKit.icon("chevR", 13, UiTheme.TEXT_DIM))
	var button := UiKit.row_button(row, func(): ctx.open(&"parties", {"toggle": true}), 32)
	button.tooltip_text = L.t("Vekil, oy ve puan tablosu")
	button.set_meta("nav", &"parties")
	return button

func _row(pid: int) -> Button:
	var current := CardManager.current_turn_peer_id()
	var active := current != -1 and CardManager.party_of(current) == pid and not CardManager.game_finished
	var party_title := L.t("Bağımsız") if PartyManager.is_independent(pid) else UiKit.party_name(pid)
	var leader := PoliticianPresets.display_name(pid)
	var row := UiKit.hbox(7)
	row.add_child(UiKit.badge(PartyManager.data_of(pid), 28, pid == ctx.party()))
	var names := UiKit.vbox(-2)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.fill_label(party_title, UiTheme.FS_BODY, UiTheme.TEXT, true))
	names.add_child(UiKit.fill_label(leader, UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	row.add_child(names)
	if MultiplayerManager.is_away(pid):
		row.add_child(UiKit.icon("clock", 13, UiTheme.TEXT_DIM))
	if CardManager.is_government_party(pid):
		row.add_child(UiKit.icon("gov", 13, UiTheme.TEXT_MUTED))
	var seats := UiKit.label(str(int(CardManager.last_seats[pid])) if CardManager.last_seats.has(pid) else "–", UiTheme.FS_BODY, UiTheme.TEXT, true)
	seats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(seats)
	var button := UiKit.row_button(row, func(): ctx.open(&"party", {"id": pid}), 46, active)
	button.tooltip_text = "%s · %s\n%s" % [party_title, leader, GameParts.role_text(pid)]
	button.set_meta("party", pid)
	button.set_meta("turn", active)
	return button
