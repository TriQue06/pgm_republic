extends RefCounted
## ARAYÜZ SÜRÜCÜSÜ: testler düğmeleri gerçek fare olayıyla tıklar; örtülmüş,
## ekran dışında ya da etkin olmayan düğme basılmış sayılmaz.

var tree: SceneTree

func _init(p_tree: SceneTree) -> void:
	tree = p_tree

func frames(n: int = 2) -> void:
	for i in n:
		await tree.process_frame

func buttons(from: Node = tree.root) -> Array:
	return from.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion())

## meta anahtarı ve (verilirse) değeriyle düğme.
func by_meta(key: String, value: Variant = null, enabled := true) -> BaseButton:
	for b in buttons():
		if b.has_meta(key) and (value == null or str(b.get_meta(key)) == str(value)) and (not enabled or not b.disabled):
			return b
	return null

func all_meta(key: String) -> Array:
	return buttons().filter(func(b): return b.has_meta(key) and not b.disabled)

func by_text(text: String) -> BaseButton:
	for b in buttons():
		if b is Button and String(b.text).begins_with(text) and not b.disabled:
			return b
	return null

## Tıkladıysa true (düğme olayı gerçekten aldıysa).
func click(button: BaseButton) -> bool:
	if button == null or button.disabled:
		return false
	var parent := button.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(button)
		parent = parent.get_parent()
	await frames(2)
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return false
	var hit := [false]
	var on_press := func(): hit[0] = true
	button.pressed.connect(on_press, CONNECT_ONE_SHOT)
	click_at(button.get_global_rect().get_center())
	if is_instance_valid(button) and button.pressed.is_connected(on_press):
		button.pressed.disconnect(on_press)
	await frames(2)
	return hit[0]

func click_at(canvas_pos: Vector2) -> void:
	var at: Vector2 = tree.root.get_final_transform() * canvas_pos
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	tree.root.push_input(move)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		tree.root.push_input(event)
