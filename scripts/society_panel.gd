class_name SocietyPanel
extends VBoxContainer
## TOPLUM SEKMESİ (0.0.406): herkese açık bilgi. Üstte partilerin ve seçmen
## gruplarının üçgendeki yeri, altta grupların memnuniyeti ve beklenen değişim.

var _version := -1

func refresh(force: bool = false) -> void:
	if not visible or (_version == CardManager.state_version and not force):
		return
	_version = CardManager.state_version
	for child in get_children():
		remove_child(child)
		child.queue_free()
	add_theme_constant_override("separation", int(UiTheme.d(8)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var me := CardManager.party_of(multiplayer.get_unique_id())
	add_child(InspectCard._section(L.t("İdeoloji")))
	var triangle := IdeologyTriangle.make(Vector2(0, UiTheme.d(290)))
	for group in VoterGroups.GROUP_IDS:
		triangle.add_group(String(group), CardManager.voter_ideology(String(group)), UiTheme.d(22))
	for pid in CardManager.party_ids():
		if not PartyManager.is_independent(int(pid)):
			triangle.add_party(PartyManager.data_of(int(pid)), CardManager.ideology_of(int(pid)), UiTheme.d(34), int(pid) == me)
	add_child(triangle)
	var turnout := CardManager.last_turnout
	add_child(InspectCard._section(L.t("Memnuniyet"), L.t("katılım %s") % L.pct(turnout, 0) if turnout > 0.0 else ""))
	var values := {}
	var deltas := {}
	for group in VoterGroups.GROUP_IDS:
		values[group] = CardManager.satisfaction_of(String(group))
		deltas[group] = CardManager.satisfaction_trend(String(group))
	add_child(InspectCard._tokens(values, values, {}, deltas, _protesting()))

## Son tur sonunda sokağa çıkan gruplar.
static func _protesting() -> Array:
	return CardManager.society.protests.map(func(p): return String(p["group"]))
