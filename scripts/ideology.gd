class_name Ideology
extends RefCounted
## İDEOLOJİ (0.0.406): üçgen üzerinde sürekli konum. Saf fonksiyonlar; durum
## tutmaz, sahneye ve ağa bağlı değildir.
##
## Konum bir Vector2'dir: köşeler üç yönelim (merkeze uzaklıkları 1), (0, 0)
## MERKEZ. Merkez ayrı bir ideoloji değil, bağlılığın bulunmamasıdır:
##   ağırlık_i = (1 + 2 · konum·köşe_i) / 3          (toplam 1)
##   eğilim_i  = ağırlık_i − en küçük ağırlık        (en çok iki köşe > 0)
##   bağlılık  = eğilimlerin toplamı                 (merkez 0, kenar 1)

const SOCIAL := "sosyal"
const CONSERVATIVE := "muhafazakar"
const LIBERAL := "liberal"
const IDS := [SOCIAL, CONSERVATIVE, LIBERAL]

const POLES := {
	SOCIAL: Vector2(-0.8660254, -0.5),
	CONSERVATIVE: Vector2(0.8660254, -0.5),
	LIBERAL: Vector2(0.0, 1.0),
}
const TITLES := {SOCIAL: "Sosyal Demokrat", CONSERVATIVE: "Muhafazakâr Demokrat", LIBERAL: "Liberal Demokrat"}
const COLORS := {SOCIAL: Color("d8485f"), CONSERVATIVE: Color("3f78c4"), LIBERAL: Color("e3a72f")}
## İki köşe arası (en büyük uzaklık).
const SIDE := 1.7320508

static func is_id(id: String) -> bool:
	return POLES.has(id)

static func title(id: String) -> String:
	return L.t(String(TITLES.get(id, "")))

static func color(id: String) -> Color:
	return COLORS.get(id, Color.GRAY)

static func is_valid(p: Vector2) -> bool:
	return p.is_finite() and p.is_equal_approx(clamp_point(p))

static func _weights(p: Vector2) -> Vector3:
	return Vector3((1.0 + 2.0 * p.dot(POLES[SOCIAL])) / 3.0, (1.0 + 2.0 * p.dot(POLES[CONSERVATIVE])) / 3.0,
		(1.0 + 2.0 * p.dot(POLES[LIBERAL])) / 3.0)

static func _from_weights(w: Vector3) -> Vector2:
	return POLES[SOCIAL] * w.x + POLES[CONSERVATIVE] * w.y + POLES[LIBERAL] * w.z

## Üçgenin dışına taşan konumu en yakın kenara çeker (geçersiz sayı merkezdir).
static func clamp_point(p: Vector2) -> Vector2:
	if not p.is_finite():
		return Vector2.ZERO
	var w := _weights(p)
	if w.x >= 0.0 and w.y >= 0.0 and w.z >= 0.0:
		return p
	w = Vector3(maxf(w.x, 0.0), maxf(w.y, 0.0), maxf(w.z, 0.0))
	return _from_weights(w / (w.x + w.y + w.z))

## Bir yönelime verilen bağlılıkta konum (bağlılık 0 = merkez, 1 = köşe).
static func at(id: String, amount: float) -> Vector2:
	return POLES.get(id, Vector2.ZERO) * clampf(amount, 0.0, 1.0)

## Merkezden uzaklık (0..1): ideolojik bağlılığın gücü.
static func commitment(p: Vector2) -> float:
	var w := _weights(p)
	return clampf(1.0 - 3.0 * minf(w.x, minf(w.y, w.z)), 0.0, 1.0)

## Yönelim -> eğilim (0..1). Toplamı bağlılığa eşittir.
static func leans(p: Vector2) -> Dictionary:
	var w := _weights(p)
	var low := minf(w.x, minf(w.y, w.z))
	return {SOCIAL: w.x - low, CONSERVATIVE: w.y - low, LIBERAL: w.z - low}

## En güçlü yönelim ("" = merkez).
static func dominant(p: Vector2, threshold: float = 0.05) -> String:
	var best := ""
	var best_value := threshold
	var all := leans(p)
	for id in IDS:
		if float(all[id]) > best_value:
			best_value = float(all[id])
			best = id
	return best

## İki konumun yakınlığı (0..1; 1 = aynı yer, 0 = karşı köşeler).
static func closeness(a: Vector2, b: Vector2) -> float:
	return clampf(1.0 - a.distance_to(b) / SIDE, 0.0, 1.0)

## Konumu verilen yönde step kadar iter (üçgenin içinde kalır).
static func shift(p: Vector2, direction: Vector2, step: float) -> Vector2:
	return p if direction.is_zero_approx() else clamp_point(p + direction.normalized() * step)

## Konumu hedefe doğru step kadar yaklaştırır (hedefi geçmez). Merkezden uzak
## konum direnir: adım = step / (1 + resist · bağlılık).
static func approach(p: Vector2, target: Vector2, step: float, resist: float) -> Vector2:
	return clamp_point(p.move_toward(target, maxf(0.0, step) / (1.0 + resist * commitment(p))))
