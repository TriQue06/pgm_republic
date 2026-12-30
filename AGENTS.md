# PGM: Republic · Çalışma kuralları

## Durum: KAPALI BETA ve REMAKE (29 Aralık 2026)

- Oyun kapalı betada ve büyük bir remake'ten geçecek. Remake'in kapsamını kullanıcı belirler; kullanıcı istemeden mevcut sistemleri toptan yeniden yazmayın.
- **Siteye her değişiklikte yayın YAPILMAZ.** Kullanıcı o iş için açıkça istemedikçe `website/publish.py`, GitHub Release ve `firebase deploy` çalıştırmayın, dağıtım build'i üretmeyin, builds/version.json ile website/public/version.json dosyalarına dokunmayın.
- Tamamlanan değişikliklerin yalnız kaynaklarını main dalına commit/push edin; bunun için tekrar onay istemeyin.

## Proje

- Oyunun adı **PGM: Republic**; eski "Siyaset Oyunu" adı kullanılmaz. Dosya adlarında `PGMRepublic`. GitHub deposu `TriQue06/pgm_republic` (29 Aralık 2026'da yeniden adlandırıldı; eski adresin yönlendirmesi bozulmasın diye `siyaset_oyunu_test_experimental` adıyla yeni depo açmayın).
- Godot projesi deponun kökündedir. `website`, `relay-server`, `mods`, `konseptler`, `builds`, `build` içindeki `.gdignore` dosyaları bunları oyun paketinin dışında tutar, silmeyin.
- Godot 4.8 kullanılır. Windows'ta araç `C:\Godot_v4.8-stable_win64.exe\` klasöründedir (export şablonları `%APPDATA%\Godot\export_templates\4.8.stable`); Fedora'da `~/.local/bin/godot` (şablonlar `~/.local/share/godot/export_templates/4.8.stable`).
- Kullanıcının settings.cfg dosyasına dokunmayın. tools/smoke_test_party_politics.gd başka oturumda değiştirilebilir; kullanıcı istemedikçe düzenlemeyin. Eşzamanlı oturumların ilgisiz değişikliklerini commit'e dahil etmeyin.

## Sürüm

- Ağ uyumu yalnız sürüm numarasına bakar (`MultiplayerManager.network_signature`). RPC imzası, ağ durumu ya da host kuralı değişirse sürümü artırın; yoksa eski ve yeni kopyalar aynı odaya girip bozulur.
- Artırırken birlikte: `project.godot` config/version, export_presets.cfg Windows file/product_version ve Android version/name/code.

## Ağ ve gizli bilgi

- Oyun durumu host'ta yaşar. İstemciden gelen her RPC değerini host doğrular; negatif, NaN ve sınır dışı değerleri de düşünün. Varsayılanı -1 olan "verilmedi" parametreleri ağdan gelirse reddedilmelidir.
- Herkese yayınlanan durum `CardManager._public_state` ve `_public_event`'ten geçer. El, anket, paketten çıkanlar ve satın alınan kart yalnız sahibine (`_receive_private`), anonim kartın yapanı yalnız oyun sonunda gider. Yeni gizli alan eklerseniz orada ayıklayın ve `tools/net_secrets_test.gd`'ye kontrol ekleyin.
- Yeniden katılma kimliği (`_player_uids`) yalnız host'ta durur; `players` sözlüğü herkese yayınlandığı için oraya yazılmaz.

## Ülke durumu (0.0.409)

- Ülke parametrelerinin tek sahibi `CardManager.country` (`scripts/country_state.gd`): göstergeler (enflasyon, işsizlik), bütçe (`cm.economy` buraya yönlenir), grup memnuniyetleri, süren etkiler, sicil (`laws`, `promises`, `actions`). Değerleri başka yerde saklamayın.
- Yeni gösterge: `INDICATORS`'a satır ekleyin; kayıt, ağ, sınır ve etki kendiliğinden çalışır. Yasa / karar etkisi: `CardManager.apply_country_effect({"param", "amount", "rounds", "group"})`; `rounds` 0 ise hemen, değilse her tur sonunda işler.
- Hükümet onayı saklanmaz: `approval_value()` grup memnuniyetlerinin nüfus ağırlıklı ortalamasıdır. `cm.approval` yalnız geçmişi ve bekleyen oy olaylarını tutar.
- Göstergeler arası etki formülü yoktur. Sicilde icraatlar (kabine) ve yasalar (yasama) yazılır; vaat listesi boştur.
- Vergi dört kademedir (`Economy.TAX_VERY_LOW` … `TAX_HIGH`); sayı yerine sabitleri kullanın. 0.0.409 öncesi kayıtları `CountryState.from_legacy` taşır.

## Kabine (0.0.410)

- Her turun başında, ilk oyuncudan önce toplanır (hükümet yoksa atlanır). Akış `CardManager` "KABİNE TOPLANTISI" bölümünde, üretim `scripts/cabinet_actions.gd` (saf fonksiyonlar), bütün katsayılar `scripts/cabinet_balance.gd`, ekran `ui/game/cabinet_meeting.gd`, icraat listesi `ui/game/views/actions_view.gd`.
- İcraat = bakanlık konusu × tür × hedef grup × büyüklük. Yeni konu: `AREAS`'a satır; yeni tür: `CabinetBalance.KINDS` + `KIND_TEXT`. `smoke_test_cabinet` bütün birleşimleri dener. Her icraat ve yasa tam bir grubu sevindirir, tam bir grubu kızdırır (0.0.413; yasada hedefin karşıtı, icraatta türün `rival`'ı). Anlamsal kimlik `bakanlık:konu:tür`; dönemde bir kez kabul edilir.
- Etkin icraatın ulusal etkisi `country.advance`'te, partilere siyasi etkisi `CardManager._action_round`'da kayıttan okunur; başka yere kopyalamayın. Seçimde `country.end_term()` etkiyi bitirir, kayıt kalır.
- Hükümetin ideolojisi `society.government`: kuruluşta ortakların görev ağırlıklı ortası, kabulde icraatın yönüne kayar, her tur ortakları çeker.
- Sicil ağda ayrı anahtarla (`country_records`) gider.

## Yasama (0.0.411)

- Yasama turunda sıra: afet, kabine, yasama toplantısı, hamleler. Kampanyada ve meclis yokken toplantı yoktur. Akış `CardManager` "YASAMA" bölümünde (`legislature`: draft / vote / result), üretim `scripts/law_actions.gd` (saf fonksiyonlar), bütün katsayılar `scripts/law_balance.gd`, ekran `ui/game/legislature_meeting.gd`, ortak parçalar `law_parts.gd`, liste `ui/game/views/laws_view.gd`.
- Yasa = ideoloji (tür belirler) × konu × hedef grup × büyüklük. Yeni konu `TOPICS`, yeni tür `KINDS`; her ideoloji sekiz grubu kapsamalıdır (`smoke_test_legislature` dener). Kimlik `tür:konu`, geri alma `repeal:tür:konu`.
- Oylama `GovernmentManager.submit_bill` (`proposal_law` "bill:" ile başlar, `is_bill()`); vergi, anayasa, erken seçim ve gensoru ayrı hamle olarak kalır. Sonuç yalnız `apply_bill_result`'ta ve bir kez uygulanır: tutum etkisi her zaman, ek destek, memnuniyet, seçmen ideolojisi ve yürürlük yalnız yasa geçerse.
- Yasa etkisi kabul anında işler, sonraki turlarda tekrar etmez; seçim ve hükümet değişikliği yasayı kaldırmaz. Yürürlük sicildeki `status`'tan okunur (`country.active_laws()`).
- Oyuncunun gördüğü ve botun hesapladığı etki aynı yerden gelir: `MoveRules.bill_preview`. Partilerin gerçek seçmen değişimi yayınlanmaz.
- Canlılık `society.vitality` (0-100, herkese açık): faaliyet miktarları `LawBalance.VITALITY`; yeni faaliyet için oraya satır ekleyip `society.add_vitality` çağırın. Düşük canlılık `VoterModel.vitality_leak` ile yalnız yeni seçmeni pasif harekette kaybettirir.

## Seçmen ve ideoloji (0.0.406)

- Katsayılar yalnız `scripts/voter_balance.gd` içinde; formüller `voter_model.gd` ve `ideology.gd` (saf fonksiyonlar), konum ve protesto durumu `society.gd` (`CardManager.society`), memnuniyet `CountryState`. Arayüz, bot ve host aynı fonksiyonları kullanır.
- Yeni yasa ya da ekonomi etkisi: yönünü `PoliticalMoves` içinde tanımlayın, `CardManager.apply_ideology_move` (konum) ve `add_social_effect` (memnuniyet) ile uygulayın; ön izlemesini `MoveRules`'a ekleyin.
- Seçmen grubu krizleri ("gündem") 0.0.412'de kaldırıldı; geri eklemeyin. Yerini memnuniyeti düşük grupların protestoları alacak (`society.roll_protests`). Tur başındaki tek rastgele olay afettir (`_roll_disaster`).
- Oran, sadakat, tutarlılık ve katılım hesaplanır, ayrıca saklanmaz.
- İdeoloji ve memnuniyet herkese açık; `voter_base` yalnız host'ta, istemciye kendi partisininki özel yükle gider. Arayüz rakibin seçmenini `visible_group_votes` / `visible_loyalty` / `known_strength` ile (son anketten) okur.

## Arayüz (0.0.407)

- Tek koyu tema: renk, boşluk ve yazı boyu yalnız `ui/core/ui_theme.gd`'de; Godot Theme'i ve stil kutuları `ui_skin.gd`, hazır bileşenler (düğme, satır, ölçer, bölüm, rozet) `ui_kit.gd`. Ekrana elle renk ya da stil yazmayın. Parti rengi yalnız siyasi veride (harita, koltuk, oy, logo) kullanılır.
- Oyun ekranı `ui/game/` (yerleşim 0.0.412): `GameScreen` yalnız parçaları dizer. Üstte `TopBar`; solda `PlayersPanel` (partiler, sıra), `MapStage`, altında `ActionBar` (el, kart pazarı, Meclis; oylamada oy düğmeleri); sağda tam boy `StatusColumn`: sabit üç bölüm (Ülkenin durumu, Meclis, Hükümet), ayrıntı (`ContextPanel`) ve en altta `PlayerCard` (oyuncu durumu, TURU BİTİR). Parçalar birbirini çağırmaz, `GameContext` üzerinden konuşur. Tam ekran anlar `FlowDirector`, manşetler `NewsDirector`.
- Karta ve pakete tek dokunuş onu kullanır (`GameContext.use_card`); il isteyen kart haritadan il bekler, kullanılamayan kart `CardView`'da nedenini yazar. Teşkilat, miting ve yatırım yalnız ilin sayfasındadır (`ProvinceView`).
- Yeni ayrıntı sayfası: `ui/game/views/` içinde `GameView`'dan türetin, `ContextPanel._create`'e ekleyin. Hangi rolün hangi bölümü, sekmeyi ve alt bar düğmesini göreceği yalnız `role_profile.gd`'de; iktidar / muhalefet ayrımı burada yapılır.
- Oyun kuralı arayüze yazılmaz: engel nedeni ve sonuç `CardManager`, `GovernmentManager`, `MoveRules`'tan okunur.
- Konum anchor ve container ile verilir; 1280x720, 16:10, 21:9 ve 4:3 desteklenir (`smoke_test_ui` ölçer). Testlerin bulması için yeni düğmeye `action_id`, `move`, `nav`, `section` gibi meta verin.
- Görüntü almak: `PREVIEW_SIZE=1280x720 VIEWS=none,province godot --path . --script res://tools/ui_shots.gd`. Eski arayüz `ui-legacy-0.0.406` etiketinde.
- Çeviri: yeni metinden sonra `python tools/l10n/check_missing.py`, eksikleri `localization/en_source.json`'a ekleyin, sonra `build_po.py`.

## Testler

- Duman testleri: `godot --headless --path . --script res://tools/smoke_test_<ad>.gd`. Testler oyuncu verisi klasörüne yazabilir: `APPDATA` değişkenini geçici bir klasöre yönlendirin.
- Ağ testleri aynı anda başlatılan ayrı süreçlerdir (`-- --role=...`): `net_test` (host, client), `net_rejoin_test` (host, victim, spy), `net_secrets_test` (host, owner, spy). Röle: `relay-server` içinde `node --test`.
- Turları elle döndüren testlerde afet kriz ekranı, kabine ve yasama toplantısı oyunu durdurur: `cm.tick` çağırın ya da `cm.disaster_scenes = false` / `cm.cabinet_meetings = false` / `cm.legislature_meetings = false` yapın. Pasif oy hareketini ayırmak için `cm.society_rounds = false`.
- Autoload kullanan sınıflara (VoterModel, MoveRules, PoliticalMoves) test betiğinden doğrudan başvurmayın, `load()` ile alın; yoksa derlenmez.
- Bot hamlesi ölçen testte `skill_variance = false` yapın ve botun paketlerini boşaltın (`cm.inventories[id] = []`); ilk oyuncuya rastgele bedava paket gelir, bot önce onu açar.
- Arayüz: `smoke_test_ui` (her görünüm ve hamle gerçek tıklamayla, beş çözünürlük) ve `smoke_test_ui_game` (menüden oyun sonuna kadar yalnız tıklayarak; yaklaşık 2 dakika).
- Bilinen sorunlar (30 Aralık 2026): `party_politics` kaldırılmış sabitler yüzünden derlenmiyor. `offline_flow` geçer ama 4 dakikadan uzun sürer.

## Yayın (yalnız kullanıcı açıkça isterse)

- İki export üretin: Windows `PGMRepublic` -> `PGMRepublic-<version>.exe`, Linux `Linux` -> `PGMRepublic-<version>.x86_64` (export-release), `build/release-<version>` içine. Android/APK üretilmez. İkisi de başarıyla tamamlanmadan yayınlamayın.
- `python website/publish.py --build-dir build/release-<version>` iki build'i tek `PGMRepublic.zip` içine koyar, GitHub'da `v<version>` Release'i olarak yükler, **önceki Release'leri siler** ve sürüm bilgisini builds/version.json ile website/public/version.json içine yazar. gh oturumu açık olmalı. Fedora'da Linux build'i masaüstüne de `PGMRepublic.x86_64` olarak koyar.
- Zip depoya commit'lenmez (100 MB sınırı; indirme adresi `releases/latest/download/PGMRepublic.zip`). builds/version.json'ı main dalına commit/push edin; site sürüm bilgisini bu daldan okur.
- `firebase deploy --only hosting` website/ içinde çalışır (Fedora'da `--project proje-siyaset-oyunu` ekleyin); proje kimliği proje-siyaset-oyunu değiştirilemez.
- Başarısız yayınları açıkça raporlayın; tamamlanmadan yayınlandı demeyin.
