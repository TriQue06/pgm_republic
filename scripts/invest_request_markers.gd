class_name InvestRequestMarkers
extends Node2D
## YATIRIM İSTEĞİ OLAN İLLER (yalnız hükümet partileri görür): ilin ortasında
## tutar etiketi ve altında kalan süre çubuğu. Karşılanınca kısa bir onay
## görünüp kaybolur.

const DONE_SECONDS := 2.0

var _t := 0.0
var _had_requests := false
var _done_at: Dictionary = {}  # il -> karşılandığının görüldüğü an

func _ready() -> void:
	z_index = 2

func _process(delta: float) -> void:
	_t += delta
	var has := _visible_to_me() and not CardManager.invest_requests.is_empty()
	if has or _had_requests:
		queue_redraw()
	_had_requests = has

func _visible_to_me() -> bool:
	return CardManager.sees_invest_requests(multiplayer.get_unique_id())

func _draw() -> void:
	if not _visible_to_me():
		return
	var turns := CardManager.request_turns()
	var unit := 1.0 / maxf(0.0001, get_global_transform_with_canvas().get_scale().x)
	for province_id in CardManager.invest_requests:
		var id := String(province_id)
		var at := GameMap.center_of(id)
		if bool((CardManager.invest_requests[province_id] as Dictionary).get("done", false)):
			if not _done_at.has(id):
				_done_at[id] = _t
			var age := _t - float(_done_at[id])
			if age < DONE_SECONDS:
				_tag(at, "", UiTheme.OK, 0.0, unit, 1.0 - clampf((age - 1.4) / 0.6, 0.0, 1.0))
			continue
		_done_at.erase(id)
		_tag(at, GameRules.amount(CardManager.invest_request_remaining(id)), UiTheme.BAD if turns.x <= 1 else UiTheme.WARN,
			float(turns.x) / maxf(1.0, turns.y), unit, 1.0)

## Etiket ekran pikselinde çizilir: yakınlaşmada boyu değişmez.
func _tag(at: Vector2, text: String, color: Color, left: float, unit: float, alpha: float) -> void:
	draw_set_transform(at, 0.0, Vector2(unit, unit))
	var font := UiTheme.font(true)
	var w := 22.0 + (font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.FS_TINY).x + 5.0 if text != "" else 0.0)
	var rect := Rect2(Vector2(-w * 0.5, -10.0).round(), Vector2(w, 20.0))
	draw_style_box(UiSkin.bordered(Color(UiTheme.PANEL, alpha), Color(color, alpha)), rect)
	UiIcons.draw(self, "invest" if text != "" else "check", Rect2(rect.position + Vector2(4, 3), Vector2(14, 14)), Color(color.lightened(0.2), alpha))
	if text != "":
		draw_string(font, rect.position + Vector2(21, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.FS_TINY, Color(UiTheme.TEXT, alpha))
		draw_rect(Rect2(rect.position + Vector2(1, 18), Vector2((w - 2.0) * left, 2)), Color(color, alpha))
	draw_set_transform(Vector2.ZERO)
