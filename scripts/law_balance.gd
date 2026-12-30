class_name LawBalance
extends RefCounted
## YASAMA KATSAYILARI (0.0.411). Denge ayarı yalnız burada yapılır; üretim
## LawActions'ta, akış ve etkiler CardManager'dadır.

# --- Toplantı ---------------------------------------------------------------------
## Teklif sahibinin seçim süresi (sn); dolarsa pas geçmiş sayılır. Oylama
## GameRules.VOTE_TIMEOUT kullanır; oy vermeyen çekimserdir.
const DRAFT_SECONDS := 45.0
## Oylama sonucu ekranda bu kadar kalır (tek insan oyuncu erken kapatabilir).
const RESULT_SECONDS := 4.0
## Bir ideolojinin seçeneğinin geri alma yasası olma olasılığı (uygun yasa varsa).
const REPEAL_CHANCE := 0.25
## İkinci hedef grubun çıkma olasılığı.
const SECOND_CHANCE := 0.5

# --- Büyüklük ----------------------------------------------------------------------
## Yasanın toplam etki bütçesi. İki hedefli yasa bu bütçeyi paylaştırır.
const SIZES := [
	{"title": "Dar", "effect": 0.75},
	{"title": "Orta", "effect": 1.0},
	{"title": "Geniş", "effect": 1.25},
]
const SPLIT := [0.6, 0.4]

# --- Tutum katsayıları (yasa reddedilse de işler) -------------------------------------
const PROPOSER := 1.5
const YES := 1.0
const NO := -1.0
const ABSTAIN := 0.0

# --- Etki büyüklükleri (orta yasa, katsayı 1) --------------------------------------------
## Partinin hedef grupta kazandığı / karşıtta kaybettiği destek.
const SUPPORT := 1.0
## Yasa geçerse destekleyenlerin ek desteği (teklif sahibi PROPOSER katı).
const PASSED_SUPPORT := 0.5
## Partinin ideolojik adımı.
const IDEOLOGY := 0.015
## Yasa geçerse ülkeye bir kez: memnuniyet ve hedef seçmenin ideolojik adımı.
const SATISFACTION := 5.0
const VOTER_IDEOLOGY := 0.02

# --- Parti canlılığı (0..100) ----------------------------------------------------------------
const VITALITY_START := 50.0
const VITALITY_MIN := 0.0
const VITALITY_MAX := 100.0
## Faaliyet -> değişim. Yeni faaliyet için satır ekleyin.
const VITALITY := {
	"propose": 2.0,
	"vote_yes": 0.0,
	"vote_no": 0.0,
	"abstain": -1.0,
	"skip": -3.0,
}
## Bu değerin altında pasif seçmen kaybı başlar; 0'da yeni seçmenin tur başına
## en çok bu oranı kararsızlaşır.
const VITALITY_SAFE := 40.0
const VITALITY_LEAK := 0.12
## Partide gösterilen son değişim sayısı.
const VITALITY_LOG := 6

# --- Bot kararları ------------------------------------------------------------------------------
## Ülke geneli bir puan destek 1 sayılır.
const BOT_SUPPORT := 1.0
## Tutmadığı grubun oyuna verdiği önem (tuttuğu grup 1).
const BOT_OTHER_GROUPS := 0.6
## Kendi eğilimine bir tam adım (orta yasa, kabul) ve tutarlılık kaybı.
const BOT_IDEOLOGY := 0.12
const BOT_CONSISTENCY := 3.0
## Bir puan canlılık; canlılık düştükçe önemi artar.
const BOT_VITALITY := 0.02
## Hükümet memnuniyeti ister; muhalefet hükümetin işine yarayanı küçük ölçüde istemez.
const BOT_SATISFACTION := 0.06
const BOT_OPPOSITION := -0.2
## Ortağının teklifine ve geçecek yasanın puanına verilen değer.
const BOT_PARTNER := 0.05
const BOT_SCORE := 0.02
const BOT_NOISE := 0.08
