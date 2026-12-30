class_name ParliamentView
extends GameView
## MECLİS: koltuk dağılımı ve meclis hamleleri. Yasa taslakları aynı panelde
## hazırlanır. Sıra başkasındayken de bakılabilir; hamle yapılamaz.

const LIST := ""
const ICONS := {"censure": "x", "group": "people", "tax": "coin", "constitution": "news", "early": "ballot"}
const ARTICLES := {"presidential": "Hükümet sistemi", "threshold": "Seçim barajı", "seat_method": "Sayım",
	"province_seats": "İl vekili", "national_seats": "Ülke vekili"}

var page := LIST
var _group := ""
var _tax := -1
var _draft := {}

func title() -> String:
	return L.t("Meclis") if page == LIST else _title_of(page)

func open(arg: Dictionary) -> void:
	page = String(arg.get("page", LIST))
	_group = String(arg.get("group", ""))
	_tax = -1
	_draft = {}

func has_back() -> bool:
	return page != LIST

func go_back() -> void:
	page = LIST
	rebuild()

func build() -> void:
	match page:
		"group":
			_build_group()
		"tax":
			_build_tax()
		"constitution":
			_build_constitution()
		"censure", "early":
			_build_confirm()
		_:
			_build_list()

func _title_of(id: String) -> String:
	match id:
		"censure":
			return L.t("Gensoru")
		"group":
			return L.t("Grup yasası")
		"tax":
			return L.t("Vergi yasası")
		"constitution":
			return L.t("Anayasa değişikliği")
	return L.t("Erken seçim")

static func cost_of(id: String) -> float:
	match id:
		"censure":
			return GameRules.CENSURE_FUNDS_COST
		"group", "tax":
			return GameRules.LAW_FUNDS_COST
		"early":
			return GameRules.EARLY_ELECTION_FUNDS_COST
	return 0.0

## Gensoru başkanlık döneminde yoktur.
static func entries() -> Array:
	var out: Array = ["group", "tax", "constitution", "early"]
	if CardManager.president == -1 and CardManager.finalists.is_empty():
		out.push_front("censure")
	return out

# --- Liste --------------------------------------------------------------------------

func _build_list() -> void:
	add_child(GameParts.parliament(150))
	if GovernmentManager.has_government():
		var seats := GovernmentManager.government_seats()
		var total := maxi(1, GovernmentManager.total_seats())
		add_child(UiKit.kv(L.t("Hükümet"), "%d / %d" % [seats, total], UiTheme.TEXT if seats * 2 > total else UiTheme.WARN, "gov"))
		add_child(UiKit.meter([[float(seats) / total, UiTheme.ACCENT]], 5.0, 0.5))
	section(L.t("Hamleler"))
	for id in entries():
		var key := String(id)
		var reason := block_reason(key)
		var row := UiKit.hbox(UiTheme.GAP_M)
		row.add_child(UiKit.icon(ICONS[key], 18, UiTheme.TEXT if reason == "" else UiTheme.TEXT_DIM))
		var names := UiKit.vbox(0)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_child(UiKit.fill_label(_title_of(key), UiTheme.FS_BODY, UiTheme.TEXT if reason == "" else UiTheme.TEXT_MUTED, true))
		if reason != "":
			names.add_child(UiKit.fill_label(reason, UiTheme.FS_TINY, UiTheme.TEXT_DIM))
		row.add_child(names)
		if cost_of(key) > 0.0:
			var price := UiKit.label(GameRules.cost_text(cost_of(key)), UiTheme.FS_SMALL, UiTheme.TEXT_MUTED)
			price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(price)
		row.add_child(UiKit.icon("chevR", 14, UiTheme.TEXT_DIM))
		var button := UiKit.row_button(row, func():
			page = key
			rebuild(), 46)
		button.set_meta("action_id", "law_" + key)
		add_child(button)

## Hamle neden yapılamıyor ("" yapılabilir).
static func block_reason(id: String) -> String:
	var me := (Engine.get_main_loop() as SceneTree).root.multiplayer.get_unique_id()
	var allowed := false
	match id:
		"censure":
			allowed = CardManager.can_censure(me)
		"group":
			allowed = CardManager.can_propose_law(me, CardPresets.law_type(String(VoterGroups.GROUP_IDS[0])))
		"tax":
			allowed = CardManager.can_propose_tax_law(me)
		"constitution":
			allowed = CardManager.can_propose_constitution(me)
		"early":
			allowed = CardManager.can_early_election(me)
	if allowed:
		return ""
	if CardManager.game_finished:
		return L.t("Oyun bitti.")
	if not CardManager.is_my_turn():
		return L.t("Sıra sende değil.")
	if CardManager.last_seats.is_empty():
		return L.t("İlk seçimden sonra açılır.")
	if CardManager.is_party_member(me):
		return L.t("Partinin genel başkanı yürütür.")
	if not CardManager.has_seats(me):
		return L.t("Mecliste vekilin yok.")
	match id:
		"censure":
			if CardManager.parliament_closed_stages(me).has("censure"):
				return L.t("Bu tur gensoru verdin.")
			if CardManager.is_government_party(me):
				return L.t("Hükümet partisi gensoru veremez.")
			if not GovernmentManager.has_government():
				return L.t("Kurulmuş bir hükümet yok.")
		"group":
			if CardManager.has_proposed_law_this_round(me, "group"):
				return L.t("Partin bu dönem grup yasası sundu.")
		"tax":
			return CardManager.tax_law_block_reason(me)
		"constitution":
			if CardManager.has_proposed_law_this_round(me, "constitution"):
				return L.t("Partin bu dönem anayasa değişikliği sundu.")
		"early":
			if CardManager.early_election_pending:
				return L.t("Erken seçim kararı zaten alındı.")
			if CardManager.early_request_used(me):
				return L.t("Bu seçim döneminde önerge verdin.")
			if CardManager.election_this_round():
				return L.t("Seçim zaten bu turun sonunda.")
	if not GovernmentManager.can_submit_law():
		return L.t("Mecliste başka bir oylama sürüyor.")
	if CardManager.funds_of(me) < cost_of(id):
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(cost_of(id))
	return L.t("Şu an yapılamaz.")

# --- Onaylanan hamleler ----------------------------------------------------------------

func _build_confirm() -> void:
	var lines: Array = [L.t("Hükümeti düşürmek için meclisten oylama istiyorsun."),
		L.t("EVET diyen vekiller HAYIR diyenlerden fazlaysa hükümet düşer ve yeni hükümet kurulur."),
		L.t("Reddedilirse küçük bir itibar kaybı yaşarsın.")] if page == "censure" else [
		L.t("Meclise erken seçim önergesi veriyorsun."), L.t("Kabul edilirse bu dönemin sonunda sandık kurulur."),
		L.t("Önerge her seçim döneminde bir kez verilebilir.")]
	for line in lines:
		add_child(UiKit.note(String(line), UiTheme.TEXT))
	var id := page
	_submit_bar(L.t("çoğunluk"), block_reason(id), func():
		if id == "censure":
			AudioManager.play("censure_open")
			CardManager.censure()
		else:
			CardManager.early_election(), cost_of(id), L.t("GENSORU VER") if id == "censure" else L.t("ÖNERGEYİ VER"),
		UiSkin.DANGER if id == "censure" else UiSkin.PRIMARY)

## Alt alan: gereken oy, bedel ve sunma düğmesi.
func _submit_bar(needed: String, reason: String, send: Callable, cost: float, text: String = "", kind: StringName = UiSkin.PRIMARY) -> void:
	footer.add_child(UiKit.kv(L.t("Gereken"), needed, UiTheme.TEXT, "parl"))
	footer.add_child(UiKit.kv(L.t("Bedel"), GameRules.cost_text(cost) if cost > 0.0 else L.t("yok"), UiTheme.TEXT, "wallet"))
	action(footer, text if text != "" else L.t("MECLİSE SUN"), reason, func():
		if ctx.first_send():
			send.call()
			page = LIST
			rebuild(), kind).set_meta("action_id", "law_submit")

## Yasa geçerse partinin üçgendeki kayması ve etkiler.
func _effects(law_type: String) -> void:
	var changes := MoveRules.law_changes(ctx.me(), law_type)
	section(L.t("Beklenen etki"))
	if changes.has("to"):
		var triangle := IdeologyTriangle.make(Vector2(0, 110), false)
		triangle.add_party(PartyManager.data_of(ctx.me()), changes["from"], 22.0, true)
		triangle.arrow = [changes["from"], changes["to"]]
		add_child(triangle)
	add_child(EffectChips.row(changes))

func _build_group() -> void:
	var crisis := CardManager.crisis_group()
	section(L.t("Seçmen grubu"))
	var values := {}
	for group in VoterGroups.GROUP_IDS:
		values[group] = CardManager.satisfaction_of(String(group))
	add_child(GameParts.groups(values, {"percent": false, "scale": 100.0, "selected": [_group], "targets": TargetHelper.groups,
		"pick": func(group: String):
			_group = group
			rebuild()}))
	if crisis != "":
		add_child(UiKit.kv(L.t("Kriz"), VoterGroups.title(crisis), UiTheme.BAD, "bolt"))
	if _group != "":
		_effects(CardPresets.law_type(_group))
	add_child(UiKit.kv(L.t("Geçerse"), L.t("+%d puan") % CardManager.law_pass_score(CardManager.is_government_party(ctx.me())), UiTheme.OK, "target"))
	var reason := block_reason("group")
	if reason == "" and _group == "":
		reason = L.t("Önce bir grup seç.")
	var group := _group
	_submit_bar(L.t("çoğunluk"), reason, func(): CardManager.propose_law(CardPresets.law_type(group)), cost_of("group"))

func _build_tax() -> void:
	var current := CardManager.tax_level()
	section(L.t("Vergi kademesi"))
	for level in Economy.TAX_LEVELS:
		var id := int(level)
		var row := UiKit.hbox()
		row.add_child(UiKit.fill_label(Economy.tax_title(id), UiTheme.FS_BODY, UiTheme.TEXT, true))
		if id == current:
			row.add_child(UiKit.chip(L.t("Yürürlükte"), UiTheme.TEXT_MUTED))
		row.add_child(GameParts.voter_face(CardManager.tax_turn_effect(id)))
		row.add_child(UiKit.label("+" + GameRules.amount(CardManager.expected_revenue(id)), UiTheme.FS_BODY, UiTheme.TEXT, true))
		var button := UiKit.row_button(row, func():
			_tax = id
			rebuild(), 42, id == _tax)
		button.disabled = id == current
		button.set_meta("tax", id)
		add_child(button)
	var picked := _tax >= 0 and _tax != current
	if picked:
		_effects(CardPresets.tax_law_type(_tax))
	var reason := block_reason("tax")
	if reason == "":
		reason = CardManager.tax_law_block_reason(ctx.me(), _tax) if picked else L.t("Önce bir kademe seç.")
	var level_to_send := _tax
	_submit_bar(L.t("çoğunluk"), reason, func(): CardManager.propose_law(CardPresets.tax_law_type(level_to_send)), cost_of("tax"))

# --- Anayasa -------------------------------------------------------------------------

static func current_rules() -> Dictionary:
	return {"threshold": MultiplayerManager.election_threshold,
		"presidential": int(MultiplayerManager.world_settings.get("presidential", 0)),
		"seat_method": MultiplayerManager.seat_method,
		"province_seats": int(MultiplayerManager.world_settings["province_seats"]),
		"national_seats": int(MultiplayerManager.world_settings["national_seats"])}

static func article_text(key: String, value: Variant) -> String:
	match key:
		"presidential":
			return L.t("Başkanlık") if int(value) else L.t("Parlamenter")
		"threshold":
			return L.pct(float(value), 1)
		"seat_method":
			return ElectionModel.method_title(String(value))
	return str(int(value))

static func changed_articles(draft: Dictionary) -> Array:
	var rules := current_rules()
	return ARTICLES.keys().filter(func(key):
		if not draft.has(key):
			return false
		if key == "threshold":
			return not is_equal_approx(float(draft[key]), float(rules[key]))
		return str(draft[key]) != str(rules[key]))

func _build_constitution() -> void:
	if _draft.is_empty():
		_draft = current_rules()
	var changed := changed_articles(_draft)
	for key in ARTICLES:
		var id := String(key)
		var row := UiKit.hbox(4)
		row.add_child(UiKit.fill_label(L.t(ARTICLES[id]), UiTheme.FS_BODY, UiTheme.TEXT_MUTED))
		var less := UiKit.icon_button("chevL", "", _step.bind(id, -1), 28)
		less.set_meta("step", id + "-")
		row.add_child(less)
		var value := UiKit.label(article_text(id, _draft[id]), UiTheme.FS_BODY, UiTheme.WARN if changed.has(id) else UiTheme.TEXT, true)
		value.custom_minimum_size.x = 104
		value.clip_text = true
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(value)
		var more := UiKit.icon_button("chevR", "", _step.bind(id, 1), 28)
		more.set_meta("step", id + "+")
		row.add_child(more)
		add_child(UiKit.card(row))
	var reason := block_reason("constitution")
	if reason == "" and changed.is_empty():
		reason = L.t("Önce bir maddeyi değiştir.")
	var draft := _draft.duplicate()
	_submit_bar(L.t("%d (2/3)") % GovernmentManager.constitution_threshold_seats(), reason,
		func(): CardManager.propose_constitution(draft), 0.0)

func _step(key: String, direction: int) -> void:
	match key:
		"presidential":
			_draft[key] = clampi(int(_draft[key]) + direction, 0, 1)
		"threshold":
			_draft[key] = clampf(float(_draft[key]) + 0.5 * direction, 0.0, 10.0)
		"seat_method":
			var methods: Array = ElectionModel.SEAT_METHODS
			_draft[key] = methods[clampi(methods.find(_draft[key]) + direction, 0, methods.size() - 1)]
		_:
			var options: Array = MultiplayerManager.WORLD_OPTIONS[key]
			var value := int(options[clampi(options.find(int(_draft[key])) + direction, 0, options.size() - 1)])
			var other := "national_seats" if key == "province_seats" else "province_seats"
			if value + int(_draft[other]) <= 0:
				return  # meclis boş kalamaz
			_draft[key] = value
	rebuild()
