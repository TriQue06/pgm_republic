class_name LogView
extends GameView
## OLAYLAR: en yenisi üstte. İli olan satıra dokunmak haritayı oraya götürür.

signal focus_requested(entry: Dictionary)

const SHOWN := 60

func title() -> String:
	return L.t("Olaylar")

func build() -> void:
	var log: Array = CardManager.event_log.filter(func(entry): return String(entry.get("kind", "")) != "hint")
	if log.is_empty():
		add_child(UiKit.empty(L.t("Henüz bir olay yok.")))
		return
	var shown_round := -1
	for i in range(log.size() - 1, maxi(-1, log.size() - 1 - SHOWN), -1):
		var entry: Dictionary = log[i]
		var entry_round := int(entry.get("round", 0))
		if entry_round != shown_round:
			shown_round = entry_round
			section(GameRules.period_label(maxi(1, entry_round)))
		add_child(_row(entry))

func _row(entry: Dictionary) -> Control:
	var row := UiKit.hbox()
	var pid := int(entry.get("peer_id", -1))
	if PartyManager.data_of(pid).is_empty():
		row.add_child(UiKit.icon("info", 16, UiTheme.TEXT_DIM))
	else:
		row.add_child(UiKit.badge(PartyManager.data_of(pid), 18))
	row.add_child(UiKit.note(String(entry.get("text", "")), UiTheme.TEXT))
	if String(entry.get("province", "")) != "":
		row.add_child(UiKit.icon_button("target", L.t("Haritada göster"), func(): focus_requested.emit(entry), 24))
	return row
