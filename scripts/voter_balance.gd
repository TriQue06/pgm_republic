class_name VoterBalance
extends RefCounted
## SEÇMEN SİSTEMİNİN BÜTÜN KATSAYILARI (0.0.406). Denge ayarı yalnız burada
## yapılır; formüller VoterModel ve PoliticalMoves içindedir.
## Uzaklık birimi: üçgenin merkezinden köşesine 1.

# --- Parti konumu -------------------------------------------------------------
## Kurulurken seçilen eğilimin başlangıç bağlılığı.
const PARTY_START := 0.35
## İki partinin "çok uzak" sayıldığı uzaklık (koalisyon ve vekil çalma yakınlığı).
const PARTY_DISTANCE := 1.1
## TUTARLILIK: son WINDOW turdaki yer değiştirmenin FREE kadarı bedelsizdir;
## üstü, SPAN kadar daha uzakta en düşük değere iner.
const CONSISTENCY_WINDOW := 2
const CONSISTENCY_FREE := 0.16
const CONSISTENCY_SPAN := 0.35
const CONSISTENCY_MIN := 0.35

# --- Hamlelerin ideolojik etkisi (adım) ---------------------------------------
## party: partinin kendi kayması, voters: ulaşılan seçmenin partiye yaklaşması.
const MOVES := {
	"miting": {"party": 0.03, "voters": 0.10},
	"miting_other": {"party": 0.0, "voters": 0.025},
	"organization": {"party": 0.0, "voters": 0.04},
	"law": {"party": 0.06, "voters": 0.035},
	"law_rejected": {"party": 0.045, "voters": 0.012},
	"law_vote": {"party": 0.012, "voters": 0.0},
	"tax": {"party": 0.05, "voters": 0.01},
	"tax_vote": {"party": 0.012, "voters": 0.0},
	"cabinet": {"party": 0.012, "voters": 0.01},
	"smear": {"party": 0.0, "voters": 0.03},
}
## Bağlılığı 1 olan parti kendi yönünde merkezdekinden bu kadar + 1 kat yavaş kayar.
const PARTY_RESIST := 5.0
## Bağlılığı 1 olan seçmen, merkezdekinden bu kadar + 1 kat zor yer değiştirir.
const VOTER_RESIST := 3.0

# --- Çekicilik (0..1, 0,5 nötr) -------------------------------------------------
const WEIGHT_IDEOLOGY := 0.6
const WEIGHT_INTEREST := 0.4
## Kuruluşta seçilen çekirdek grupların çıkar puanına eki.
const CORE_INTEREST := 0.15
## Hükümet partisine grubun memnuniyetinden gelen en büyük ek (±).
const GOVERNMENT_SATISFACTION := 0.15
## Aktif hamle kazancı, tam uyumda 1 + bu, tam zıtlıkta 1 − bu ile çarpılır.
const ACTIVE_AFFINITY := 0.6
## Kararsızların sandıkta partilere bölünmesinde çekicilik farkının ağırlığı.
const UNDECIDED_SPLIT := 1.6

# --- Pasif oy hareketi (tur başına) -----------------------------------------------
## Çekici partiye bağlanan kararsız / itici partiden kopan yeni seçmen oranı.
const PASSIVE_GAIN := 0.15
const PASSIVE_LOSS := 0.6
## Memnuniyetsiz grubun partilere yeni bağlanmış seçmeni kararsızlaşır (memnuniyet
## 0 iken tur başına oran; 50 ve üstünde kayıp yok).
const PASSIVE_DISCONTENT := 0.10
## Bu farkın altındaki çekicilik farkı hareket yaratmaz.
const PASSIVE_DEADZONE := 0.02
## Uzun süreli destek: yakın partide 1->2 ve 2->3 yükselme oranı.
const LOYALTY_GROWTH := [0.05, 0.02]
## Tutarsız partide seviye düşme oranı (tutarlılık açığı × bu).
const LOYALTY_BREAK := 0.18
## Seviyelerin sadakat değeri (gösterge ve katılım).
const LOYALTY_LEVELS := [0.2, 0.6, 1.0]

# --- Katılım -----------------------------------------------------------------------
const TURNOUT_ATTACHED := 0.62
const TURNOUT_LOYALTY := 0.24
const TURNOUT_UNDECIDED := 0.42
## Kampanya: partinin mitingleri (doygunluk eğrisi) ve ildeki teşkilat.
const TURNOUT_CAMPAIGN := 0.06
const TURNOUT_CAMPAIGN_HALF := 2.0
const TURNOUT_ORG := 0.015
## Ülke koşulları: memnuniyet (±) ve ilde süren afet.
const TURNOUT_SATISFACTION := 0.08
const TURNOUT_DISASTER := -0.06
const TURNOUT_MIN := 0.15
const TURNOUT_MAX := 0.96

# --- Memnuniyet (0..100) ---------------------------------------------------------------
## Uçlara yaklaştıkça etkiler küçülür: artış (100 − değer) / 50, kayıp değer / 50
## ile çarpılır (50'de tam etki).
const SATISFACTION_START := 50.0
## Karşılanan talebi olmayan grubun tur başına kaybı; gündemdeki grup daha çok.
const UNMET_DEMAND := -2.2
const UNMET_CRISIS := -5.0
## Hamlelerin etkisi: [tur başına puan, tur sayısı].
const SOCIAL := {
	"law": [4.0, 3],
	"law_opposite": [-3.5, 3],
	"tax_high": [1.5, 3],
	"tax_low": [1.5, 3],
	"tax_against": [-2.0, 3],
	"cabinet_good": [2.0, 1],
	"cabinet_bad": [-1.5, 1],
}
## Bir ORTA yatırımın, ülkedeki bütün üyeleri o ilde yaşayan bir gruba etkisi.
const INVEST_SATISFACTION := 14.0
const INVEST_TURNS := 2

## Memnuniyeti 0 olan grubun yasası bu oranda daha çok seçmen kazandırır.
const DEMAND_BONUS := 0.5

# --- Protesto --------------------------------------------------------------------------
const PROTEST_THRESHOLD := 35.0
## Memnuniyet 0 iken bir turda protesto olasılığı.
const PROTEST_CHANCE := 0.85
## Görev onayına olay puanı (eşikte / memnuniyet 0 iken).
const PROTEST_APPROVAL_MIN := -3.0
const PROTEST_APPROVAL_MAX := -9.0
## Protesto grubun en yoğun olduğu bu kadar ilden birinde çıkar.
const PROTEST_PROVINCES := 4
