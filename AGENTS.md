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

## Seçmen ve ideoloji (0.0.406)

- Katsayılar yalnız `scripts/voter_balance.gd` içinde; formüller `voter_model.gd` ve `ideology.gd` (saf fonksiyonlar), durum `society.gd` (`CardManager.society`). Arayüz, bot ve host aynı fonksiyonları kullanır.
- Yeni yasa, gündem ya da ekonomi etkisi: yönünü `PoliticalMoves` içinde tanımlayın, `CardManager.apply_ideology_move` (konum) ve `add_social_effect` (memnuniyet) ile uygulayın; ön izlemesini `MoveRules`'a ekleyin.
- Oran, sadakat, tutarlılık ve katılım hesaplanır, ayrıca saklanmaz.
- İdeoloji ve memnuniyet herkese açık; `voter_base` yalnız host'ta, istemciye kendi partisininki özel yükle gider. Arayüz rakibin seçmenini `visible_group_votes` / `visible_loyalty` / `known_strength` ile (son anketten) okur.

## Testler

- Duman testleri: `godot --headless --path . --script res://tools/smoke_test_<ad>.gd`. Testler oyuncu verisi klasörüne yazabilir: `APPDATA` değişkenini geçici bir klasöre yönlendirin.
- Ağ testleri aynı anda başlatılan ayrı süreçlerdir (`-- --role=...`): `net_test` (host, client), `net_rejoin_test` (host, victim, spy), `net_secrets_test` (host, owner, spy). Röle: `relay-server` içinde `node --test`.
- Turları elle döndüren testlerde afet kriz ekranı ve kabine toplantısı oyunu durdurur: `cm.tick` çağırın ya da `cm.disaster_scenes = false` / `cm.cabinet_meetings = false` yapın. Pasif oy hareketini ayırmak için `cm.society_rounds = false`.
- Autoload kullanan sınıflara (VoterModel, MoveRules, PoliticalMoves) test betiğinden doğrudan başvurmayın, `load()` ile alın; yoksa derlenmez.
- Bilinen sorunlar (29 Aralık 2026): `party_politics` kaldırılmış sabitler yüzünden derlenmiyor; `voter_groups`, `language` ve `hover_scroll` kalıyor; `approval` ("karşılanmayan ilde...") kalıyor, `cabinet` ("ret: gönderen kaybeder") kararsız. `offline_flow` geçer ama 4 dakikadan uzun sürer.

## Yayın (yalnız kullanıcı açıkça isterse)

- İki export üretin: Windows `PGMRepublic` -> `PGMRepublic-<version>.exe`, Linux `Linux` -> `PGMRepublic-<version>.x86_64` (export-release), `build/release-<version>` içine. Android/APK üretilmez. İkisi de başarıyla tamamlanmadan yayınlamayın.
- `python website/publish.py --build-dir build/release-<version>` iki build'i tek `PGMRepublic.zip` içine koyar, GitHub'da `v<version>` Release'i olarak yükler, **önceki Release'leri siler** ve sürüm bilgisini builds/version.json ile website/public/version.json içine yazar. gh oturumu açık olmalı. Fedora'da Linux build'i masaüstüne de `PGMRepublic.x86_64` olarak koyar.
- Zip depoya commit'lenmez (100 MB sınırı; indirme adresi `releases/latest/download/PGMRepublic.zip`). builds/version.json'ı main dalına commit/push edin; site sürüm bilgisini bu daldan okur.
- `firebase deploy --only hosting` website/ içinde çalışır (Fedora'da `--project proje-siyaset-oyunu` ekleyin); proje kimliği proje-siyaset-oyunu değiştirilemez.
- Başarısız yayınları açıkça raporlayın; tamamlanmadan yayınlandı demeyin.
