class_name TurnPhases
extends RefCounted
## SEÇİM DÖNGÜSÜ VE DÖNEMLER tek yerde: her dönem GameRules.ELECTION_INTERVAL
## (5) turdur. İlk LEGISLATIVE_TURNS tur YASAMA, kalanı KAMPANYA dönemidir;
## son turun sonunda seçim yapılır ve yeni dönem 1. turdan başlar.
##
## Dönem ayrıca saklanmaz, seçim takviminden (GameRules) hesaplanır: her cihazda
## ve her kayıtta aynı çıkar. Erken seçim kararı dönemi tur ortasında
## değiştirmez; seçim o turun sonunda yapılır, takvim oradan yeniden başlar.
##
## YENİ KISIT EKLEMEK: ACTIVITY_PERIODS'a bir satır, lock_reason'a bir metin
## yeter; kuralın uygulandığı yer CardManager'ın can_* denetimleridir (arayüz,
## botlar ve host aynı denetimi kullanır).

const LEGISLATIVE := "legislative"
const CAMPAIGN := "campaign"
const LEGISLATIVE_TURNS := 3

const TITLES := {LEGISLATIVE: "Yasama Dönemi", CAMPAIGN: "Kampanya Dönemi"}

const ORGANIZATION := "organization"
const MITING := "miting"

## Faaliyet -> yapılabildiği dönemler. Tabloda olmayan faaliyet hep serbesttir.
const ACTIVITY_PERIODS := {
	ORGANIZATION: [LEGISLATIVE],
	MITING: [CAMPAIGN],
}

static func turns_per_term() -> int:
	return GameRules.ELECTION_INTERVAL

## Turun dönem içindeki sırası (1..turns_per_term).
static func turn_in_term(round_number: int) -> int:
	var total := turns_per_term()
	var next := GameRules.next_election_round(round_number)
	if next == -1:
		return total  # son seçim yapıldı
	return clampi(total - (next - round_number), 1, total)

static func period(round_number: int) -> String:
	return LEGISLATIVE if turn_in_term(round_number) <= LEGISLATIVE_TURNS else CAMPAIGN

static func title(period_id: String) -> String:
	return L.t(String(TITLES[period_id]))

static func is_allowed(activity: String, round_number: int) -> bool:
	return not ACTIVITY_PERIODS.has(activity) or (ACTIVITY_PERIODS[activity] as Array).has(period(round_number))

## Dönemin turları, ör. "1–3".
static func turn_range(period_id: String) -> String:
	if period_id == LEGISLATIVE:
		return "1–%d" % LEGISLATIVE_TURNS
	return "%d–%d" % [LEGISLATIVE_TURNS + 1, turns_per_term()]

## Kilitli faaliyetin nedeni ("" = kilitli değil).
static func lock_reason(activity: String, round_number: int) -> String:
	if is_allowed(activity, round_number):
		return ""
	match activity:
		ORGANIZATION:
			return L.t("Teşkilat yalnız Yasama Dönemi'nde kurulur (%s. turlar).") % turn_range(LEGISLATIVE)
		MITING:
			return L.t("Miting yalnız Kampanya Dönemi'nde yapılır (%s. turlar).") % turn_range(CAMPAIGN)
	return L.t("Bu dönemde yapılamaz.")

## Düğmenin altına sığan kısa neden ("" = kilitli değil).
static func lock_label(activity: String, round_number: int) -> String:
	if is_allowed(activity, round_number):
		return ""
	var where := String((ACTIVITY_PERIODS[activity] as Array)[0])
	return L.t("Kilitli · %s (%s. tur)") % [title(where), turn_range(where)]
