class_name GameParts
extends RefCounted
## Oyun verisini gösteren ortak parçalar (birden çok görünüm kullanır).

const VOTE_COLORS := {1: UiTheme.OK, 0: UiTheme.NEUTRAL, -1: UiTheme.BAD}

## İşaretli değişim: "+2" yeşil, "−3" kırmızı; sıfırda boş.
static func delta(value: float, digits: int = 0) -> Label:
	var text := EffectChips.signed(value, digits)
	var color := UiTheme.TEXT_DIM if text == "0" else (UiTheme.OK if value > 0.0 else UiTheme.BAD)
	return UiKit.label("" if text == "0" else text, UiTheme.FS_TINY, color, true)

static func percent(value: float, digits: int = 0) -> String:
	return L.pct(value, digits) if value >= 0.0 else "–"

## Seçmen grupları, karşıtlar yan yana. values: grup -> değer (0..100).
## options: "percent" (varsayılan true), "deltas", "splits" (kemik, bağlı, yeni
## payları), "alerts" (protesto eden gruplar), "selected", "pick" (Callable), "scale".
static func groups(values: Dictionary, options: Dictionary = {}) -> GridContainer:
	var grid := UiKit.grid(2, 6)
	var top := float(options.get("scale", 0.0))
	if top <= 0.0:
		top = 1.0
		for value in values.values():
			top = maxf(top, float(value))
	var pick: Callable = options.get("pick", Callable())
	for pair in VoterGroups.PAIR_IDS:
		for group in VoterGroups.PAIRS[pair]:
			grid.add_child(_group_cell(String(group), float(values.get(group, 0.0)), top, options, pick))
	return grid

static func _group_cell(group: String, value: float, top: float, options: Dictionary, pick: Callable) -> Control:
	var color := UiSkin.readable(VoterGroups.color(group))
	var selected: bool = (options.get("selected", []) as Array).has(group)
	var box := UiKit.vbox(3)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := UiKit.hbox(5)
	box.add_child(head)
	var icon := VoterGroupIcon.make(group, 16.0, true)
	icon.ink_override = color
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(icon)
	head.add_child(UiKit.fill_label(VoterGroups.title(group), UiTheme.FS_SMALL, UiTheme.TEXT if selected else UiTheme.TEXT_MUTED, selected))
	if (options.get("alerts", []) as Array).has(group):
		head.add_child(UiKit.icon("mega", 13, UiTheme.BAD))
	if (options.get("targets", []) as Array).has(group):
		head.add_child(UiKit.icon("target", 13, UiTheme.ACCENT_TEXT))
	var deltas: Dictionary = options.get("deltas", {})
	if deltas.has(group):
		head.add_child(delta(float(deltas[group]), 1))
	head.add_child(UiKit.label(L.pct(value, 0) if options.get("percent", true) else str(roundi(value)), UiTheme.FS_SMALL, UiTheme.TEXT, true))
	var parts: Array = [[value / top, color]]
	var split: Array = (options.get("splits", {}) as Dictionary).get(group, [])
	if split.size() == 3:
		parts = [[value / top * float(split[0]), color], [value / top * float(split[1]), color.darkened(0.25)],
			[value / top * float(split[2]), color.darkened(0.5)]]
	box.add_child(UiKit.meter(parts, 4.0))
	if pick.is_valid():
		var button := UiKit.row_button(box, pick.bind(group), 40, selected)
		button.set_meta("group", group)
		return button
	var card := UiKit.card(box)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card

## Parti satırı: logo, ad (altında not), sağda değerler.
static func party_line(pid: int, sub: String, values: Array, own: bool = false) -> HBoxContainer:
	var row := UiKit.hbox()
	row.add_child(UiKit.badge(PartyManager.data_of(pid), 26, own))
	var names := UiKit.vbox(-2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var party_text := L.t("Bağımsız") if PartyManager.is_independent(pid) else UiKit.party_name(pid)
	names.add_child(UiKit.fill_label(party_text, UiTheme.FS_BODY, UiTheme.TEXT, true))
	if sub != "":
		names.add_child(UiKit.fill_label(sub, UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	row.add_child(names)
	for value in values:
		var number := UiKit.label(String(value), UiTheme.FS_BODY, UiTheme.TEXT, true)
		number.custom_minimum_size.x = 40
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(number)
	return row

## Sütun başlıkları (party_line ile hizalı).
static func party_header(columns: Array) -> HBoxContainer:
	var row := UiKit.hbox()
	row.add_child(UiKit.spacer())
	for column in columns:
		var text := UiKit.label(String(column), UiTheme.FS_TINY, UiTheme.TEXT_DIM)
		text.custom_minimum_size.x = 40
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(text)
	return row

## Meclis: koltuklar parti renginde; oylamada verilen oyun renginde.
static func parliament(height: float) -> ParliamentDiagram:
	var out := ParliamentDiagram.new()
	out.custom_minimum_size = Vector2(0, height)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.set_results(seat_entries())
	return out

static func seat_entries() -> Array:
	var ids: Array = CardManager.last_seats.keys()
	ids.sort_custom(func(a, b):
		return float(CardManager.last_vote_shares.get(a, 0.0)) > float(CardManager.last_vote_shares.get(b, 0.0)))
	var voting := GovernmentManager.is_voting()
	var entries: Array = []
	for peer_id in ids:
		var seats := int(CardManager.last_seats[peer_id])
		# İki kişilik partide genel başkan 2/3'ünü, yardımcı 1/3'ünü yönetir.
		var deputy := PartyManager.deputy_of(int(peer_id))
		var parts: Array = [[int(peer_id), seats]]
		if voting and deputy != -1:
			var leader_part := GovernmentManager.vote_weight(int(peer_id))
			parts = [[int(peer_id), leader_part], [deputy, seats - leader_part]]
		for part in parts:
			var color := UiKit.party_color(int(peer_id))
			if voting:
				color = VOTE_COLORS[int(GovernmentManager.votes[part[0]])] if GovernmentManager.votes.has(part[0]) else UiTheme.LINE_STRONG
			entries.append({"seats": int(part[1]), "color": color})
	if entries.is_empty():
		entries.append({"seats": CardManager.TOTAL_SEATS, "color": UiTheme.LINE_STRONG})
	return entries

## Partinin hükümetteki görevleri ya da "Muhalefet".
static func role_text(peer_id: int) -> String:
	var pid := CardManager.party_of(peer_id)
	if not GovernmentManager.has_government():
		return L.t("Hükümet yok")
	var posts := posts_text(pid, GovernmentManager.government)
	return posts if posts != "" else L.t("Muhalefet")

static func posts_text(pid: int, government: Dictionary) -> String:
	var posts: PackedStringArray = []
	var ministries := 0
	for post_id in government:
		if int(government[post_id]) != pid:
			continue
		if post_id == GovernmentPresets.POST_PM or GovernmentPresets.is_deputy(String(post_id)):
			posts.append(GovernmentPresets.post_title(String(post_id)))
		else:
			ministries += 1
	if ministries > 0:
		posts.append(L.t("%d bakanlık") % ministries)
	return " · ".join(posts)

## Seçmene etki yüzü: olumlu / olumsuz / etkisiz.
static func voter_face(effect: float, size: float = 16.0) -> TextureRect:
	if is_zero_approx(effect):
		return UiKit.icon("meh", size, UiTheme.TEXT_MUTED)
	return UiKit.icon("smile" if effect > 0.0 else "frown", size, UiTheme.OK if effect > 0.0 else UiTheme.BAD)

## Teşkilat seviyesi: dolu / boş kareler.
static func org_pips(level: int, color: Color = UiTheme.ACCENT_TEXT) -> HBoxContainer:
	var row := UiKit.hbox(3)
	for i in GameRules.ORG_EPIC_LEVEL:
		var pip := ColorRect.new()
		pip.color = color if i < level else UiTheme.SLOT
		pip.custom_minimum_size = Vector2(10, 10)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pip)
	return row

## Seçime kalan süre (üst bar ve hükümet görünümü).
static func election_text() -> String:
	var next := CardManager.next_election_round()
	if CardManager.nominations_reopened or not CardManager.finalists.is_empty():
		return L.t("Başkanlık sandığı bu turun sonunda")
	if next == -1:
		return L.t("Başka seçim yok")
	var left := next - CardManager.round_number
	if left <= 0 or CardManager.early_election_pending:
		return L.t("Seçim bu turun sonunda")
	return L.t("Seçime 1 tur") if left == 1 else L.t("Seçime %d tur") % left
