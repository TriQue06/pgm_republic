extends CanvasLayer
## Autoload. Sahneler arası geçişte ekranı karartıp yeni sahneyi o karanlıkken
## açan, sonra tekrar aydınlatan basit fade efekti. Sahneden bağımsız
## (autoload) yaşadığı için her yerden çağrılabilir.

const FADE_DURATION := 0.4

@onready var fade_rect: ColorRect = %FadeRect

## 0.0.403: SEÇİM GECESİ GÜVENCESİ. Seçim (ya da başkanlık ikinci turu) yapılınca
## oyuncuyu normalde GameScreen seçim gecesine geçirir (olay gazeteleri ve seçim
## öncesi gündemden sonra). Oyuncu o an başka bir oyun ekranındaysa (ör. hükümet
## kurma) ya da bu geçiş herhangi bir nedenle olmazsa seçim gecesini burası açar:
## oyuncu seçim gecesini hiç görmeden oyuna devam etmesin.
const RESULTS_SCENE := "res://scenes/ElectionResults.tscn"
const GAME_SCENE := "res://scenes/GameScreen.tscn"
const IN_GAME_SCENES := ["res://scenes/GameScreen.tscn", "res://scenes/GovernmentFormation.tscn"]
## GameScreen'in kendi geçişi için tanınan süre (gazeteler + gündem bundan kısa sürer).
const RESULTS_FALLBACK_SECONDS := 45.0
var _results_wait := -1.0  # < 0: beklenen seçim gecesi yok

func _ready() -> void:
	layer = 200  # SettingsOverlay'in (100) bile üstünde kalsın
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CardManager.election_completed.connect(_on_results_due)
	CardManager.runoff_completed.connect(_on_results_due)

func _on_results_due() -> void:
	_results_wait = 0.0

func _process(delta: float) -> void:
	if _results_wait < 0.0:
		return
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	if path == RESULTS_SCENE or (path != "" and not path in IN_GAME_SCENES):
		_results_wait = -1.0  # gösteriliyor ya da oyundan çıkıldı
		return
	if path == "":
		return  # sahne değişiyor
	_results_wait += delta
	if path != GAME_SCENE or _results_wait >= RESULTS_FALLBACK_SECONDS:
		_results_wait = -1.0
		freeze_and_fade_to_scene(RESULTS_SCENE)

## Ekranın ŞU ANKİ görüntüsünü dondurup kararır: kararma sürerken alttaki
## sahne güncellense bile (ör. seçim sonucu gelince paneller yeni meclise
## geçer) oyuncu bunu görmez — seçim gecesi spoiler'ı böyle önlenir.
func freeze_and_fade_to_scene(path: String, duration: float = FADE_DURATION) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		await fade_to_scene(path, duration)  # görüntü alınamadı (ör. başsız test)
		return
	var frozen := TextureRect.new()
	frozen.texture = ImageTexture.create_from_image(image)
	frozen.set_anchors_preset(Control.PRESET_FULL_RECT)
	frozen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frozen.stretch_mode = TextureRect.STRETCH_SCALE
	frozen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(frozen)
	move_child(frozen, fade_rect.get_index())
	await fade_to_scene(path, duration)
	frozen.queue_free()

## Ekranı karartır, sahneyi değiştirir, tekrar aydınlatır.
func fade_to_scene(path: String, duration: float = FADE_DURATION) -> void:
	if path == RESULTS_SCENE:
		_results_wait = -1.0  # seçim gecesine geçiliyor: güvence beklemesi biter
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var out_tween := create_tween()
	out_tween.tween_property(fade_rect, "color:a", 1.0, duration)
	await out_tween.finished

	get_tree().change_scene_to_file(path)
	await get_tree().process_frame

	var in_tween := create_tween()
	in_tween.tween_property(fade_rect, "color:a", 0.0, duration)
	await in_tween.finished
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
