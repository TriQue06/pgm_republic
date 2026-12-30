class_name CabinetBalance
extends RefCounted
## KABİNE VE İCRAAT KATSAYILARI (0.0.410). Denge ayarı yalnız burada yapılır;
## üretim CabinetActions'ta, akış CardManager'dadır.

# --- Toplantı ---------------------------------------------------------------------
const OPTIONS := 3
## Bakanların seçim ve başbakanın karar süresi (sn). Süre dolunca seçilmeyen
## bakanlık pas geçer, karar verilmeyen öneri reddedilir.
const DRAFT_SECONDS := 60.0
const DECIDE_SECONDS := 45.0
## Sonuçlar bu kadar ekranda kalır (öneri yoksa toplantı hemen kapanır).
const REVEAL_SECONDS := 4.0

# --- Etkiler (basamak başına, HER TUR) ----------------------------------------------
## Grup memnuniyeti: ülkeye bir kez ve tam uygulanır.
const SATISFACTION_STEP := 0.6
## Grubun hükümet partilerine verdiği destek: koalisyonun TOPLAMI (bkz. OWNER_WEIGHT).
const SUPPORT_STEP := 0.5
## Enflasyon ve işsizlik (yüzde puan).
const INFLATION_STEP := 0.10
const UNEMPLOYMENT_STEP := 0.05
## Büyüklük: küçük / orta / büyük.
const SIZES := [
	{"title": "Küçük", "cost": 0.6, "effect": 0.6},
	{"title": "Orta", "cost": 1.0, "effect": 1.0},
	{"title": "Büyük", "cost": 1.6, "effect": 1.4},
]
const COST_ROUND := 5.0
## Bir icraatın gruplardaki basamak toplamı bu aralıkta kalmalıdır.
const NET_MIN := -2
const NET_MAX := 3

# --- Siyasi pay -------------------------------------------------------------------------
## Parti ağırlığı = bakanlık sayısı × (icraatı öneren: OWNER_WEIGHT, diğerleri: 1).
const OWNER_WEIGHT := 1.5

# --- Hükümet ideolojisi -------------------------------------------------------------------
## İcraatın yönü: türün yönelimi ile etkilediği grupların ortak yönünün karışımı.
const KIND_LEAN := 0.7
## Kabul edilen ORTA icraatın hükümeti kaydırma adımı.
const GOVERNMENT_STEP := 0.05
## Hükümetin her tur ortaklarını kendine çekme adımı.
const GOVERNMENT_PULL := 0.03

# --- İcraat türleri --------------------------------------------------------------------------
## cost: orta büyüklükte milyon ¤. main / second: hedef grupların basamağı,
## bonus: türün her zaman etkilediği gruplar, hurt: zarar gören grup ("" = ana
## hedefin karşıtı) ve basamağı. weight: üretimde seçilme ağırlığı.
const KINDS := {
	"support": {"lean": Ideology.SOCIAL, "cost": 50.0, "main": 2, "second": 1, "bonus": {}, "hurt": "", "loss": -1, "inflation": 1, "unemployment": 0, "weight": 1.0},
	"public": {"lean": Ideology.SOCIAL, "cost": 70.0, "main": 2, "second": 1, "bonus": {}, "hurt": "isveren", "loss": -1, "inflation": 1, "unemployment": -2, "weight": 1.0},
	"solidarity": {"lean": Ideology.SOCIAL, "cost": 25.0, "main": 1, "second": 1, "bonus": {}, "hurt": "", "loss": -1, "inflation": 0, "unemployment": 0, "weight": 1.0},
	"incentive": {"lean": Ideology.LIBERAL, "cost": 40.0, "main": 1, "second": 0, "bonus": {"isveren": 1}, "hurt": "isci", "loss": -1, "inflation": 0, "unemployment": -1, "weight": 1.0},
	"free": {"lean": Ideology.LIBERAL, "cost": 15.0, "main": 2, "second": 0, "bonus": {}, "hurt": "milliyetci", "loss": -2, "inflation": -1, "unemployment": 1, "weight": 1.0},
	"savings": {"lean": Ideology.LIBERAL, "cost": 5.0, "main": -2, "second": -1, "bonus": {"isveren": 2}, "hurt": "", "loss": 0, "inflation": -2, "unemployment": 1, "weight": 0.7},
	"localism": {"lean": Ideology.LIBERAL, "cost": 20.0, "main": 1, "second": 0, "bonus": {"ozerkci": 1}, "hurt": "milliyetci", "loss": -2, "inflation": 0, "unemployment": 0, "weight": 0.8},
	"inspection": {"lean": Ideology.CONSERVATIVE, "cost": 20.0, "main": 2, "second": 0, "bonus": {}, "hurt": "isveren", "loss": -2, "inflation": -1, "unemployment": 1, "weight": 1.0},
	"protect": {"lean": Ideology.CONSERVATIVE, "cost": 45.0, "main": 2, "second": 1, "bonus": {}, "hurt": "ilerici", "loss": -1, "inflation": 0, "unemployment": 0, "weight": 1.0},
	"mobilize": {"lean": Ideology.CONSERVATIVE, "cost": 50.0, "main": 1, "second": 0, "bonus": {"milliyetci": 1}, "hurt": "ozerkci", "loss": -1, "inflation": 0, "unemployment": -1, "weight": 1.0},
}

# --- Bot kararları ------------------------------------------------------------------------------
## Botun hazinede bıraktığı en az tutar: sabit ve bakiyenin oranı (büyük olan).
const BOT_RESERVE := 40.0
const BOT_RESERVE_SHARE := 0.35
const BOT_SUPPORT := 1.0
const BOT_SATISFACTION := 3.0
const BOT_IDEOLOGY := 0.6
const BOT_ECONOMY := 1.5
const BOT_COST := 0.6
## Bu puanın altındaki seçenek önerilmez / kabul edilmez.
const BOT_PROPOSE_MIN := 0.08
const BOT_ACCEPT_MIN := 0.0
