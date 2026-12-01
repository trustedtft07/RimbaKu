# Panduan Pengisian Aset Gratis (Drop-In Assets)

Project ini sudah berjalan langsung menggunakan aset vektor `.svg` bawaan dan audio sintetis cadangan agar tim bisa langsung menguji alur game di Godot 4.6.

Saat tim sudah mengunduh aset gratis eksternal (misalnya dari **itch.io**, **Kenney**, **Wikimedia Commons**, **OpenGameArt**, **Freesound**, atau **Xeno-canto**), cukup taruh berkasnya di folder di bawah ini. Sistem (`AssetResolver` dan `AudioManager`) otomatis memprioritaskan file `.png`/`.webp`/`.ogg`/`.mp3` di atas placeholder bawaan.

## 1. Visual (`res://assets/visual/`)

Setiap path mendukung ekstensi `.png`, `.webp`, `.jpg`, atau `.svg` dengan urutan prioritas `.png` -> `.webp` -> `.jpg` -> `.svg`.

- **Karakter (`assets/visual/characters/`):**
  - `rani_neutral.png`, `rani_confused.png`, `rani_shocked.png`, `rani_happy.png`
  - `sari_happy.png`, `dimas_happy.png`, `bagas_happy.png`
  - *Sumber disarankan:* Itch.io (*NoranekoGames*, *Lia's Free Visual Novel Sprites*, *Sutemo*, atau *puppetbomb*).
- **Latar Belakang (`assets/visual/backgrounds/`):**
  - `bg_room.png`, `bg_forest_day.png`, `bg_forest_layers.png`, `bg_planting.png` (resolusi ideal `1280x720` atau `1920x1080`).
  - *Sumber disarankan:* *Uncle Mugen's Free Modern Backgrounds*, *DoubleFree Forest Adventure Backgrounds*, atau *Konett Visual Novel Backgrounds*.
- **Flora & Fauna (`assets/visual/flora_fauna/`):**
  - `harimau_sumatra.png`, `orangutan.png`, `cenderawasih.png`, `badak_jawa.png`, `rafflesia.png`, `elang_jawa.png`, `macan_dahan.png`, `tapir_asia.png`
  - *Sumber disarankan:* Wikimedia Commons (CC0 / CC-BY) atau vektor CC0 yang diekspor ke PNG.

## 2. Audio (`res://assets/audio/`)

AudioManager otomatis mencari `.ogg` -> `.mp3` -> `.wav` sesuai nama file pada dokumen spesifikasi audio:

- `assets/audio/bgm/`: `bgm_splash_theme.ogg`, `bgm_intro_story.ogg`, `bgm_menu_theme.ogg`, `bgm_kenali_calm.ogg`, `bgm_koleksi.ogg`, `bgm_quiz.ogg`, `bgm_quiz_result.ogg`, `bgm_aksi.ogg`, `bgm_ending_theme.ogg`
- `assets/audio/ambience/`: `amb_layer1_wind.ogg`, `amb_layer2_birds.ogg`, `amb_layer3_insects.ogg`, `amb_layer4_dripping.ogg`, `amb_ending_birds.ogg`
- `assets/audio/sfx/`: `sfx_btn_click.ogg`, `sfx_back.ogg`, `sfx_toggle_mute.ogg`, `sfx_transition_whoosh.ogg`, `sfx_comic_page_turn.ogg`, `sfx_phone_notif.ogg`, `sfx_comic_shock.ogg`, `sfx_app_open_sparkle.ogg`, `sfx_zoom_whoosh.ogg`, `sfx_start_press.ogg`, `sfx_card_click.ogg`, `sfx_card_flip.ogg`, `sfx_tab_switch.ogg`, `sfx_answer_select.ogg`, `sfx_answer_correct_ting.ogg`, `sfx_answer_wrong_soft.ogg`, `sfx_timer_tick.ogg`, `sfx_timeout.ogg`, `sfx_badge_unlock.ogg`, `sfx_check_draw.ogg`, `sfx_water_drip.ogg`, `sfx_sprout_grow.ogg`, `sfx_tree_grow_magic.ogg`, `sfx_karbon_suck.ogg`, `sfx_water_fill.ogg`, `sfx_landslide.ogg`, `sfx_shovel_dig.ogg`, `sfx_ending_message.ogg`
- `assets/audio/vo/`: `vo_elang_jawa.ogg`, `vo_orangutan_call.ogg`, `vo_macan_dahan_growl.ogg`, `vo_tapir_call.ogg`, `vo_harimau_sumatra.ogg`, `vo_orangutan_longcall.ogg`, `vo_cenderawasih.ogg`, `vo_badak_jawa.ogg`, `sfx_rafflesia_flies.ogg`

## 3. Catatan Lisensi & Kredit

Setiap kali menambahkan aset eksternal non-CC0 (CC-BY, Xeno-canto, atau kreator itch.io), tambahkan entri atribusinya ke `res://data/credits.json` agar tampil di layar **Kredit**.
