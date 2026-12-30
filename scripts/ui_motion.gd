extends Node
## ARAYÜZ HAREKETİ: kısa belirme ve akan sayılar; ölçek oynatan ya da
## zıplayan hareket yoktur. Sınama betiklerinde (özel SceneTree) kapalıdır:
## yazılar anında son değerini alır, testler beklemeden okur.

var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = get_tree().get_script() == null or OS.get_environment("PGM_MOTION") != ""
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is BaseButton and node.mouse_default_cursor_shape == Control.CURSOR_ARROW:
		node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## Panel / pencere açılışı.
func pop_in(control: Control, _from_scale: float = 1.0, time: float = 0.16) -> void:
	fade_in(control, minf(time, 0.18))

## Yumuşak belirme (sekme içeriği, yan panel).
func fade_in(control: Control, time: float = 0.14, _dy: float = 0.0) -> void:
	if control == null or not is_instance_valid(control):
		return
	var alpha := float(control.get_meta("motion_alpha", control.modulate.a))
	_kill(control, "motion_fade")
	if not enabled:
		control.modulate.a = alpha
		return
	control.set_meta("motion_alpha", alpha)
	control.modulate.a = 0.0
	var tween := control.create_tween()
	tween.tween_property(control, "modulate:a", alpha, time)
	tween.tween_callback(control.remove_meta.bind("motion_alpha"))
	control.set_meta("motion_fade", tween)

## Etiketteki sayı yeni değerine akarak gelir. format: değer -> yazı.
func count_label(label: Label, value: float, format: Callable, time: float = 0.45) -> void:
	if label == null or not is_instance_valid(label):
		return
	var known := label.has_meta("count_value")
	var old := float(label.get_meta("count_value", value))
	if known and is_equal_approx(old, value) and _running(label, "count_tween"):
		return
	label.set_meta("count_value", value)
	var from := float(label.get_meta("count_shown", old))
	_kill(label, "count_tween")
	if not enabled or not known or is_equal_approx(old, value) or not label.is_visible_in_tree():
		label.set_meta("count_shown", value)
		label.text = String(format.call(value))
		return
	var tween := label.create_tween()
	tween.tween_method(func(v: float):
		label.set_meta("count_shown", v)
		label.text = String(format.call(v)), from, value, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	label.set_meta("count_tween", tween)

func _running(obj: Object, key: String) -> bool:
	return obj.has_meta(key) and (obj.get_meta(key) as Tween).is_running()

func _kill(obj: Object, key: String) -> void:
	if obj.has_meta(key):
		(obj.get_meta(key) as Tween).kill()
		obj.remove_meta(key)
