class_name UiTheme
extends RefCounted
## ARAYÜZÜN TASARIM DEĞERLERİ (0.0.407): renk, ölçü ve yazı. Hiçbir ekran kendi
## rengini ya da köşe yarıçapını uydurmaz; hepsi buradan okur.
##
## Dil: antrasit / koyu lacivert yüzeyler, ince ayırıcılar, düşük köşe
## yuvarlaklığı. Tek vurgu rengi (ACCENT) etkileşimi gösterir; OK / WARN / BAD
## yalnız anlam taşır. Parti renkleri yalnız siyasi veride kullanılır.
## Yüzeyleri StyleBox'a çeviren UiSkin, hazır bileşenler UiKit.

# --- Yüzeyler (koyudan açığa) ---
const BG := Color("0D1219")
const PANEL := Color("151C27")
const ROW := Color("1C2533")
const ROW_HOVER := Color("253043")
const SLOT := Color("273244")
const LINE := Color("2A3547")
const LINE_STRONG := Color("44526A")

# --- Yazı ---
const TEXT := Color("E3E8EF")
const TEXT_MUTED := Color("95A1B4")
const TEXT_DIM := Color("67748B")
const ON_COLOR := Color("FFFFFF")

# --- Vurgu ve anlam ---
const ACCENT := Color("4F79AD")
const ACCENT_TEXT := Color("8FB4E3")
const OK := Color("4C9F78")
const WARN := Color("C99B45")
const BAD := Color("C4585A")
const NEUTRAL := Color("78869C")

# --- Harita ---
const SEA := Color("0F1620")
const LAND := Color("3A475C")
const MAP_LINE := Color("0F1620")
const MAP_BLANK := Color("2C3748")

# --- Ölçüler (tasarım birimi: 1280x720) ---
const RADIUS := 3
const BORDER := 1
const GAP_XS := 4
const GAP_S := 8
const GAP_M := 12
const GAP_L := 18
const PAD := 12
## Dokunma / tıklama hedefinin alt sınırı.
const CONTROL_H := 34

# --- Punto ---
const FS_HUGE := 34
const FS_TITLE := 20
const FS_HEAD := 16
const FS_BODY := 13
const FS_SMALL := 12
const FS_TINY := 11

# --- Yazı tipi: motorun gömülü Open Sans'ı, iki ağırlık ---
static var _regular: FontVariation
static var _bold: FontVariation

static func font(bold: bool = false) -> Font:
	if _regular == null:
		_regular = _weight(-0.25)
		_bold = _weight(0.45)
	return _bold if bold else _regular

static func _weight(embolden: float) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.variation_embolden = embolden
	return variation

## Yüksek çözünürlük taslaklarının (1920 px) ölçüsünü tasarım birimine çevirir.
static func d(px: float) -> float:
	return px / 1.5

static func fs(px: float) -> int:
	return maxi(FS_TINY - 1, int(round(px / 1.5)))
