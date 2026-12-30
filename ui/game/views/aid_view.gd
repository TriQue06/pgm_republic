class_name AidView
extends GameView
## AFET YARDIMI: hangi iller, ne kadar eksik ve yardım kararı (AidForm).

var _disaster := -1
var _form: AidForm

func title() -> String:
	return L.t("Afet yardımı")

func open(arg: Dictionary) -> void:
	_disaster = int(arg.get("id", _disaster))
	_form = null

func build() -> void:
	var me := ctx.me()
	var entries := CardManager.open_disasters()
	if entries.is_empty():
		_form = null
		add_child(UiKit.empty(L.t("Şu an yardım bekleyen bir afet yok.")))
		return
	var entry: Dictionary = entries[0]
	for item in entries:
		if int(item["id"]) == _disaster:
			entry = item
	if _disaster != int(entry["id"]):
		_disaster = int(entry["id"])
		_form = null
	if entries.size() > 1:
		add_child(UiKit.segmented(entries.map(func(item): return [int(item["id"]), Disaster.title(String(item["kind"]))]), _disaster, func(id: int):
			_disaster = id
			_form = null
			rebuild()))
	var head := UiKit.hbox()
	var icon := VoterGroupIcon.make("", 28)
	icon.set_disaster(String(entry["kind"]))
	head.add_child(icon)
	head.add_child(UiKit.fill_label(Disaster.title(String(entry["kind"])), UiTheme.FS_HEAD, UiTheme.TEXT, true))
	add_child(head)
	var names := (entry["provinces"] as Array).map(func(id): return ElectionNightSim.province_name(String(id)))
	add_child(UiKit.note(", ".join(PackedStringArray(names))))
	add_child(UiKit.note(need_text(entry), UiTheme.TEXT))
	var bar := AidNeedBar.new()
	bar.set_entry(entry)
	add_child(bar)
	# Form korunur: durum değişince oyuncunun seçtiği tutar sıfırlanmasın.
	var values: Array = _form.values() if _form != null and is_instance_valid(_form) else []
	_form = AidForm.new()
	_form.show_cancel = false
	add_child(_form)
	_form.open(me, _disaster)
	if not values.is_empty():
		_form.set_values(values)
	_form.confirmed.connect(func(party_m: float, state_m: float):
		var reason := CardManager.aid_block_reason(ctx.me(), party_m, state_m, _disaster)
		if reason != "":
			ctx.toast(reason)
		elif ctx.first_send():
			CardManager.aid(party_m, state_m, _disaster)
			_form = null)

static func need_text(entry: Dictionary) -> String:
	var need := float(entry["need"])
	var left := CardManager.disaster_need_left(entry)
	if left <= 0.0:
		return L.t("hükümet gereken %s yardımın tamamını sağladı") % Economy.money_full(need)
	return L.t("hükümet %s / %s sağladı, %s eksik") % [Economy.money_full(need - left), Economy.money_full(need), Economy.money_full(left)]
