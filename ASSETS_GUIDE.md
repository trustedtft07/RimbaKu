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

`AudioManager` (`res://scripts/autoload/AudioManager.gd`) otomatis mencari `.ogg` -> `.mp3` -> `.wav` di folder di bawah ini dan memetakannya ke bus `BGM`, `SFX`, dan `VO`:

- `assets/audio/bgm/`: `bgm_main.mp3`
- `assets/audio/sfx/`: `sfx_btn_click.mp3`, `sfx_transition_whoosh.mp3`
- `assets/audio/vo/`: `vo_elang_jawa.mp3`, `vo_orangutan_call.mp3`, `vo_macan_dahan_growl.mp3`, `vo_badak_jawa.mp3`, `vo_harimau_sumatra.mp3`, `vo_cenderawasih.mp3`, `sfx_rafflesia_flies.mp3`, `vo_tarsius.mp3`, `vo_rangkong_gading.mp3`

Daftar lengkap sumber dan atribusi setiap berkas audio Pixabay tersedia di [AUDIO_SOURCES.md](AUDIO_SOURCES.md).

## 3. Catatan Lisensi & Kredit

Setiap kali menambahkan aset eksternal non-CC0 (CC-BY, Xeno-canto, atau kreator itch.io), tambahkan entri atribusinya ke `res://data/credits.json` agar tampil di layar **Kredit**.
