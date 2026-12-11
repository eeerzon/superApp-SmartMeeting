# superApp Smart Meeting

Aplikasi Flutter untuk tablet (landscape) yang mengendalikan perangkat di satu ruang meeting — IFP, pintu, dan perangkat lain yang terdaftar di **Smart Meeting**. Aplikasi hanya berbicara dengan API Smart Meeting; Smart Meeting yang meneruskan perintah ke mini PC ruangan.

```
Aplikasi (Flutter) ⇄ Smart Meeting API ⇄ Mini PC → Perangkat
```

## Fitur

- **Pairing ruangan** dengan kode setup `XXXX-XXXX` (sama dengan kode layar display). Kode ditukar dengan token, token disimpan di Keychain / Keystore.
- **Dashboard**: info ruangan, status & jadwal meeting di top bar, card per perangkat dari API (card IFP dengan saklar daya dan sumber input), semua card sama tinggi.
- **Halaman Perangkat**: tab per kategori, detail tiap perangkat (daya, suara, sumber input, mode gambar, kontras, kecerahan, informasi).
- **Status perangkat** langsung dari mini PC, dengan polling berkala di dashboard.
- **Keluar** dari ruangan (hapus token) dan **otomatis keluar** bila token dicabut admin (HTTP 401).

## Menjalankan

```bash
flutter pub get
flutter run
```

Alamat server Smart Meeting (base URL) **diisi di aplikasi** pada langkah pertama setup, misalnya `192.168.1.10:8090` atau `https://smartmeeting.onesia.id`. Alamat dicek dulu (`POST /api/v1/monitor/pair` tanpa kode harus membalas 422), lalu disimpan di secure storage. Bisa diganti lewat tombol "Ubah alamat server" di halaman kode setup.

Alamat IP mini PC ruangan diisi di aplikasi setelah kode setup, lalu disimpan di secure storage. Tablet harus satu jaringan dengan mini PC.

Butuh kode setup ruangan dari admin Smart Meeting (menu Ruangan → "Hubungkan Display").

### Icon aplikasi

Diatur lewat `flutter_launcher_icons` di `pubspec.yaml` (`assets/images/onesia_icon.png`):

```bash
dart run flutter_launcher_icons
```

## Endpoint API yang dipakai

Base: `{APP_URL}/api/v1`. Semua endpoint selain pairing memakai `Authorization: Bearer <token>`.

| Kegunaan | Method | Endpoint | Dipakai di |
|---|---|---|---|
| Tukar kode setup → token | `POST` | `/monitor/pair` | `login_room.dart` |
| Data ruangan + daftar perangkat & perintah | `GET` | `/remote/room` | Dashboard, Perangkat |
| Status perangkat (langsung dari mini PC) | `GET` | `/remote/devices/state` | Dashboard (polling 20 dtk), Perangkat (saat tab diklik) |
| Status & jadwal ruangan | `GET` | `/monitor/room-status` | Top bar (polling 60 dtk) |

Perintah perangkat dikirim langsung ke mini PC ruangan (`http://{IP mini PC}:8000/api/v1`) dengan header `X-API-Key`. Isi header diatur `RoomService.commandAuth`:

- `CommandAuth.apiKeyLama` (**dipakai sekarang**): API key server perintah di `lib/helper/secret_keys.dart`. File ini tidak masuk git; buat dari `secret_keys.example.dart`.
- `CommandAuth.snPerangkat`: SN perangkat yang diberi perintah (`RoomService.snApiKey`). Pakai ini kalau backend sudah final memakai SN.

| Kegunaan | Method | Endpoint | Keterangan |
|---|---|---|---|
| Cek alamat mini PC | `GET` | `/health` | Saat setup, tanpa API key |
| Kirim perintah | `POST` | `/devices/{kode}` | Body `ip` (IFP) atau `sn` (pintu). `confirm: true` untuk `power_off`/`hibernate`/`restart`. `value` untuk `volume_set` (1–100), `contrast_set` & `brightness_set` (0–100). Balasan `{ command_id, status: "pending" }` |
| Cek hasil perintah | `GET` | `/commands/{command_id}` | Dicek tiap 1 dtk sampai `acked`, `failed`, atau `expired`, maksimal 30 dtk |
| Detail perangkat + `readings` | `GET` | `/devices?ip=` / `?sn=` | Dibaca setelah perintah berhasil, supaya volume/bisu/kontras/kecerahan langsung ikut berubah (`RoomService.fetchMiniPcDevice`) |
| Minta baca ulang status | `POST` | `/devices/refresh_status` | Async (`RoomService.refreshMiniPcStatus`); belum dipakai di UI |
| Riwayat perintah | `GET` | `/devices/commands?sn=` | `RoomService.fetchCommandHistory`; belum dipakai di UI |

Galat server perintah berformat `{ "error": { "code", "message" } }`: 401 → API key ditolak, 404 → perangkat tidak ditemukan, 409 `command_not_supported` / `ambiguous_device`.

Format respons: `{ "success": true, "data": {...} }` atau `{ "success": false, "message": "...", "code": "..." }`. `message` ditampilkan langsung ke pengguna.

Tombol kontrol dibuat dari daftar `perintah` tiap perangkat yang dikirim API — aplikasi tidak menulis daftar perintah sendiri, jadi perintah baru muncul tanpa rilis ulang.

## Struktur folder

```
lib/
├── main.dart                     # lock landscape, navigatorKey, handler 401
├── helper/
│   ├── global_var.dart           # navigatorKey
│   ├── global_widget.dart        # widget umum lintas halaman (EqualHeightGrid)
│   ├── device_utils.dart         # helper data perangkat (icon, status, perintah)
│   ├── command_dialogs.dart      # dialog konfirmasi & isian parameter perintah
│   └── loading_page.dart         # dialog loading
├── pages/
│   ├── splash_logo_screen.dart   # arahkan ke langkah setup yang belum diisi / Dashboard
│   ├── server_setup.dart         # input alamat server (base URL)
│   ├── login_room.dart           # input kode setup & IP mini PC
│   ├── dashboard.dart            # state & logika dashboard (data, perintah, scene)
│   ├── dashboard/                # widget pecahan dashboard
│   │   ├── sidebar_widget.dart       # SidebarSection, SidebarToggle
│   │   ├── top_bar_widget.dart       # TopBarSection, PillBadge
│   │   ├── quick_scene_widget.dart   # daftar scene, QuickSceneSection
│   │   └── device_card_widget.dart   # IfpCard, DeviceCard, KendaliBanner
│   ├── devices_page.dart         # state & logika halaman Perangkat
│   └── devices_page/             # widget pecahan halaman Perangkat
│       ├── tabs_widget.dart          # CategoryTabsSection, UnitTabsSection
│       ├── control_widget.dart       # ControlSection, ParameterSlider
│       └── component_widget.dart     # tile, pill, badge, tombol, alert
├── services/
│   ├── api_services.dart         # wrapper HTTP (header, timeout, 401)
│   ├── room_service.dart         # endpoint API + perintah ke mini PC
│   ├── lang_service.dart         # teks multi bahasa (controlBahasa)
│   ├── storage_services.dart     # token, IP mini PC & bahasa di secure storage
│   └── device_command_service.dart  # daftar perintah lama (belum dipakai), disimpan untuk referensi
└── l10n/                         # file lokalisasi (generate)
```

## Alur navigasi

```
SplashLogoPage ── server + token + IP mini PC ada ──► DashboardPage
      └── langkah pertama yang belum diisi:
          ServerSetupPage ── server ok ──► LoginRoom (kode setup) ── pairing berhasil ──► isi IP mini PC ── /health ok ──► DashboardPage
                 ▲                              │
                 └──── "Ubah alamat server" ────┘

DashboardPage (satu shell, isi diganti lewat state)
  ├─ Dashboard
  ├─ Perangkat  ◄── sidebar / klik card / "Kelola perangkat"
  │                 tombol ← atau back Android → kembali ke Dashboard
  └─ Keluar → hapus alamat server, token & IP mini PC → ServerSetupPage

API 401 di mana pun → hapus token → LoginRoom
```

## Status pengembangan

Sudah tersambung ke API (remote v0.6): pairing, data ruangan, status perangkat, jadwal ruangan. Perintah dari card dashboard, Quick Scene, dan halaman Perangkat dikirim lewat server perintah.

Quick Scene belum punya endpoint di API, jadi **dirakit di aplikasi**: tiap scene adalah urutan kode perintah (mis. `power_on` → `input_hdmi1` → `unmute`) yang dikirim satu per satu ke perangkat yang punya perintah itu. Daftarnya di `quickScenes` (`lib/pages/dashboard/quick_scene_widget.dart`).

## Prototype desain

`prototype/index.html` adalah acuan visual yang bisa dibuka langsung di browser (tablet landscape 1280×800). Prototype ini tidak terhubung ke kode Flutter; perubahan desain perlu diterapkan manual di kedua tempat.
