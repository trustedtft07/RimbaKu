# Panduan Aset RimbaKu

Seluruh aset visual pada proyek ini dibuat secara original oleh tim menggunakan **Figma**, sedangkan aset audio menggunakan sumber gratis/open-source eksternal (Pixabay).

## 1. Visual (`res://assets/visual/`) — Original (Figma)

Semua aset grafis, ilustrasi, dan ikon antarmuka didesain sendiri di Figma dan diekspor dalam format `.svg` maupun `.png`:

- **Karakter (`assets/visual/characters/`):** Sprite karakter (`rani_*`, `sari_happy`, `dimas_happy`, `bagas_happy`) beserta versi full-body.
- **Latar Belakang (`assets/visual/backgrounds/`):** `bg_room`, `bg_forest_day`, `bg_forest_layers`, `bg_planting`, dan `bg_pos_rimba`.
- **Flora & Fauna (`assets/visual/flora_fauna/`):** Ilustrasi satwa dan tumbuhan langka Indonesia (`harimau_sumatra`, `orangutan`, `cenderawasih`, `badak_jawa`, `rafflesia`, `elang_jawa`, `macan_dahan`, `rangkong_gading`, `tarsius`).
- **Spritesheet (`assets/visual/spritesheets/`):** Lembar animasi karakter dan fauna.
- **Suaka Tycoon (`assets/visual/tycoon/`):** Panorama suaka (`bg_world_panorama.png`), plot/pad, flora, fauna, fasilitas, dan ikon mode tycoon.
- **UI & Transisi (`assets/visual/ui/`):** Ikon aplikasi, ikon kontrol antarmuka (`icons/`), properti dialog, tahap pertumbuhan pohon, dan elemen transisi daun (`leaf_transition/`).

Jika ada pembaruan desain dari Figma, ekspor ulang berkas ke folder terkait dengan nama berkas yang sama agar referensi scene di Godot tetap terjaga.

## 2. Audio (`res://assets/audio/`) — Sumber Eksternal (Open-Source / Gratis)

Satu-satunya kategori aset yang diambil dari sumber luar adalah audio (musik latar, efek suara, dan suara satwa) dari **Pixabay**. `AudioManager` (`res://scripts/autoload/AudioManager.gd`) otomatis mencari berkas berformat `.ogg`, `.mp3`, atau `.wav` di folder berikut dan memetakannya ke bus `BGM`, `SFX`, dan `VO`:

- `assets/audio/bgm/`: `bgm_main.mp3`
- `assets/audio/sfx/`: `sfx_btn_click.mp3`, `sfx_transition_whoosh.mp3`
- `assets/audio/vo/`: `vo_elang_jawa.mp3`, `vo_orangutan_call.mp3`, `vo_macan_dahan_growl.mp3`, `vo_badak_jawa.mp3`, `vo_harimau_sumatra.mp3`, `vo_cenderawasih.mp3`, `sfx_rafflesia_flies.mp3`, `vo_tarsius.mp3`, `vo_rangkong_gading.mp3`

Daftar lengkap judul asli, kreator, lisensi, dan tautan sumber Pixabay tersedia di [AUDIO_SOURCES.md](AUDIO_SOURCES.md).

## 3. Catatan Lisensi & Kredit

- **Aset Visual:** Karya original tim RimbaKu (Figma).
- **Aset Audio:** Setiap penambahan atau penggantian berkas audio eksternal harus dicatat di [AUDIO_SOURCES.md](AUDIO_SOURCES.md) serta ditambahkan atribusinya ke `res://data/credits.json` agar tampil pada layar **Kredit** di dalam game.
