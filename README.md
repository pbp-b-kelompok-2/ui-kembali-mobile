# ♻️ UIKembali Mobile

UIKembali Mobile adalah aplikasi mobile berbasis **Flutter** yang menjadi pendamping aplikasi web UIKembali. Aplikasi ini ditujukan bagi mahasiswa Universitas Indonesia untuk menemukan, memberikan, atau menjual barang bekas yang masih layak pakai. Pengguna dapat mencari barang, mengajukan adopsi gratis atau pembelian, serta menggunakan fitur pendukung interaksi komunitas.

Aplikasi mobile dirancang untuk terintegrasi dengan web service Django dari proyek web UIKembali, sehingga data yang digunakan pada aplikasi mobile terhubung dengan data pada aplikasi web.

> **Status:** seluruh 5 modul aplikasi Flutter (Profile & Autentikasi, Posting & Katalog Barang, Chat, Forum, serta Review & Report) telah diimplementasikan dan terintegrasi dengan web service Django REST Framework menggunakan UI SSO PKCE, token DRF, `AuthState`, serta route guard.

## Menjalankan Aplikasi

Prasyarat: Flutter 3.50 atau lebih baru.

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run                                   # memakai web service PWS
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # server Django lokal (emulator Android)
flutter test
```

Setiap push dan Pull Request menuju `dev` maupun `main` menjalankan pemeriksaan `flutter analyze --no-fatal-infos`, `flutter test`, dan build APK release melalui GitHub Actions. APK hasil build tersedia sebagai artifact `app-release-apk` pada halaman workflow serta pada [GitHub Releases](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile/releases/tag/v1.0.0).

Struktur kode utama:

```text
lib/
├── main.dart, theme.dart, config.dart   # entry point, token desain (font Inter), alamat API
├── screens/                             # home_page, katalog/, forum/, transactions/, chat/, profile/, review_report/, home_shell (bottom nav)
├── models/                              # Item, Transaction, Chat, CatalogFilter, ForumPost, ForumComment, Review, Report
├── services/                            # AuthState/AuthApi, KatalogApi, ChatApi, ForumApi, ReviewReportApi
└── widgets/                             # item_card (kartu barang), rating_stars (bintang rating dan pemilih rating)
```

## Repository Proyek

| Komponen | Repository / Alamat |
|---|---|
| Aplikasi mobile (Flutter) | [ui-kembali-mobile](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile) |
| Aplikasi web dan backend Django | [ui-kembali](https://github.com/pbp-b-kelompok-2/ui-kembali) |
| Web service (PWS) | [UIKembali Web](https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/) |

Repository aplikasi web dan repository aplikasi mobile dipisahkan sesuai ketentuan tugas Final Term PBP.

## Anggota Kelompok

| Nama | NPM |
|---|---:|
| Axel Sebastian Saragih | 2506590063 |
| Dimas Bayu Nugroho | 2506534636 |
| Elvis Sestomi | 2506544990 |
| Muhammad Rifky Padjri | 2506585800 |
| Owen Viriya Chandra | 2506539196 |

## Deskripsi Aplikasi

UIKembali membantu mahasiswa UI memanfaatkan kembali barang yang masih layak pakai. Barang dapat ditawarkan secara gratis untuk diadopsi atau dijual kepada pengguna lain. Dengan aplikasi mobile, pengguna diharapkan dapat mengakses katalog dan fitur komunitas UIKembali melalui perangkat Android.

Fitur yang menjadi cakupan pengembangan aplikasi mobile mengikuti pembagian modul kelompok berikut.

## Modul dan Pembagian Tugas

| Modul | Penanggung Jawab | Cakupan Pengembangan Mobile |
|---|---|---|
| **Profile dan Autentikasi** | Elvis Sestomi | Integrasi autentikasi UI SSO melalui mekanisme yang disediakan backend, menampilkan informasi profil, serta mengelola data profil pengguna. |
| **Posting dan Katalog Barang** | Owen Viriya Chandra | Menampilkan katalog dan detail barang, pencarian dan filter, membuat serta mengelola posting barang, dan mengajukan atau mengelola permintaan adopsi/pembelian. |
| **Chat** | Axel Sebastian Saragih | Menampilkan daftar percakapan dan detail percakapan, mengirim pesan, serta menampilkan riwayat komunikasi antara pemilik barang dan calon pengadopsi/pembeli. |
| **Forum** | Dimas Bayu Nugroho | Menampilkan daftar dan detail diskusi, membuat serta mengelola posting dengan lampiran gambar atau file, komentar dan balasan, serta interaksi seperti menyukai dan menyimpan posting. |
| **Review dan Report** | Muhammad Rifky Padjri | Menampilkan ulasan dan rating, mengirim ulasan setelah transaksi selesai, serta membuat dan melihat laporan terkait barang atau pengguna. |

Pembagian modul mobile ini mengacu pada pembagian tanggung jawab dan fitur pada proyek web UIKembali. Penyesuaian dapat dilakukan mengikuti kebutuhan integrasi dan perkembangan implementasi Flutter.

### Modul 1 — Profile & Autentikasi

**Penanggung jawab:** Elvis Sestomi

**Layar dan service:** `LoginScreen`, `ProfilePage`, `FillProfilePage`, `AuthState`, `AuthApi`, dan `ProfileApi` (`lib/screens/profile/`, `lib/screens/login_screen.dart`, `lib/services/`).

#### Fitur

- Masuk melalui UI Single Sign-On (SSO) Universitas Indonesia menggunakan alur PKCE. Aplikasi memeriksa `state` pada callback `uikembali://` sebelum menukar kode menjadi token DRF.
- Token sesi disimpan di memori `AuthState` dan dikirim ke endpoint terlindungi sebagai `Authorization: Token <key>`. Token tidak dipertahankan setelah aplikasi dimulai ulang; saat keluar, aplikasi meminta backend mencabut token.
- `ensureLoggedIn(context)` meminta pengguna masuk sebelum aksi terlindungi dan mengarahkan pengguna ke pengisian profil jika profil belum lengkap.
- Halaman profil mengambil serta menampilkan data pengguna, foto profil, ringkasan rating dan transaksi, dan menyediakan pengubahan data profil.
- Pengisian profil mendukung nama panggilan, nomor telepon, titik temu favorit, bio, dan unggah foto profil.
- `ProfileApi` menggunakan endpoint `/api/v1/auth/profile/`, `/api/v1/auth/profile/edit/`, dan `/api/v1/auth/profile/fill/`.

#### Pengujian
```bash
flutter test test/user_profile_auth_test.dart
flutter test test/profile_page_test.dart
```

`test/user_profile_auth_test.dart` mencakup parsing dan serialisasi profil, request profil terautentikasi, pengubahan dan pengisian profil, unggah foto, serta pengelolaan sesi. `test/profile_page_test.dart` mencakup tampilan profil dan statistik.

#### AI Disclosure

- **Tool:** Codex GPT-6-Luna.
- **Penggunaan:** membantu menyusun alur autentikasi SSO berbasis PKCE, service profil, layar profil dan pengisian profil, serta pengujian berbasis `MockClient`.
- **Perbaikan manual:** implementasi disesuaikan dengan endpoint backend UIKembali dan pola Flutter pada repository ini, kemudian ditinjau oleh pengembang. Penggunaan tools dan layout yang digunakan disesuaikan dengan Tutorial 7 - 10 (Form/Validator, FutureBuilder, RefreshIndicator)

### Modul 2 — Posting & Katalog Barang

**Penanggung jawab:** Owen Viriya Chandra

**Layar:** `CatalogPage`, `ItemDetailPage`, `CreateItemPage`, `MyItemsPage`, `TransactionHistoryPage` (`lib/screens/katalog/`, `lib/screens/transactions/`)

**Model dan service:** `Item`, `CatalogFilter`, `Transaction` (`lib/models/`), `KatalogApi` (`lib/services/katalog_api.dart`)

**Web service:** Django REST Framework `/api/v1/` pada repository web (lihat [Endpoint modul Katalog](#endpoint-django-rest-framework-modul-katalog))

#### Fitur

- Katalog barang dengan pencarian langsung (debounce), filter kategori, kondisi, jenis penawaran, lokasi, dan rentang harga, pengurutan, tarik untuk memuat ulang, dan infinite scroll yang memuat halaman berikutnya dari server.
- Detail barang dengan foto, harga atau label gratis, kondisi, lokasi temu, dan kontak pemilik. Dari halaman ini pengguna dapat mengajukan adopsi atau pembelian dan membuka chat dengan pemilik.
- Form pasang barang (`Form` + `validator`) dengan pilihan foto dari galeri, kategori, kondisi, jenis penawaran, dan harga yang wajib diisi hanya untuk barang dijual. Form yang sama dipakai untuk mengubah barang dengan data yang sudah terisi.
- Halaman "Barang saya" untuk melihat, mengubah, dan menghapus barang milik sendiri dengan dialog konfirmasi.
- Riwayat transaksi dengan filter adopsi atau jual. Tombol aksi muncul sesuai peran dan status permintaan:

| Peran | Status permintaan | Tombol | Endpoint | Hasil |
|---|---|---|---|---|
| Pemilik | Menunggu balasan | **Terima** / **Tolak** | `terima/`, `tolak/` | Diterima (permintaan lain ditolak otomatis) atau Ditolak |
| Pemilik | Menunggu temu | **Tandai selesai** | `selesai/` | Permintaan dan barang menjadi Selesai |
| Pengaju | Menunggu balasan atau Menunggu temu | **Batalkan permintaan** | `batal/` | Dibatalkan, barang kembali tersedia |
| Semua | Selesai, Ditolak, Dibatalkan | — | — | Hanya "Lihat detail transaksi" |

Setiap aksi yang mengubah data menampilkan dialog konfirmasi, mengirim request, memuat ulang daftar, lalu menampilkan `SnackBar` berisi hasilnya.

#### Keamanan

- Aksi yang memerlukan akun (ajukan, pasang barang, barang saya, riwayat transaksi) memanggil `ensureLoggedIn(context)` terlebih dahulu. `KatalogApi` mengirim token dari `AuthState` sebagai header `Authorization: Token <key>`.
- Pemeriksaan hak akses dilakukan di server. Tombol di aplikasi hanya disembunyikan untuk kenyamanan, sedangkan backend tetap menolak aksi oleh pengguna yang bukan pemilik atau pengaju.
- `KatalogApi` mengubah kode status menjadi `ApiException` yang mudah dibaca: 401 atau 403 tanpa token meminta pengguna masuk, 403 dengan token menampilkan pesan dari server, dan 404 pada aksi permintaan menjelaskan bahwa permintaan sudah diproses.
- Pengunjung yang belum masuk tidak menerima kontak pemilik, dan koordinat lokasi dibulatkan oleh server.

#### Pengujian

Test memakai `MockClient` dari `package:http/testing.dart`, sehingga tidak memerlukan server. Cakupannya meliputi request `KatalogApi` (PATCH, multipart foto, DELETE, terima/tolak/batal/selesai, penanganan 401/403/404) serta widget test untuk form edit, hapus barang, dan tombol aksi pada riwayat transaksi.

```bash
flutter test test/katalog_manage_test.dart   # modul katalog
flutter test                                 # seluruh aplikasi
flutter analyze
```

Endpoint `/api/v1/` diuji di repository web dengan `python manage.py test katalog --exclude-tag=functional`.

#### AI Disclosure

- **Tool:** Claude Code (Anthropic).
- **Penggunaan:** membantu menyusun service `KatalogApi`, layar katalog dan riwayat transaksi, widget test berbasis `MockClient`, serta endpoint DRF pasangannya di repository web.
- **Perbaikan manual:** gaya kode disesuaikan dengan Tutorial 7–10 PBP (`StatefulWidget` + `setState`, `FutureBuilder`, `Form`/`validator`, Provider, service API terpisah), lalu hasilnya ditinjau dan diuji dengan `flutter test`.
- **Keterbatasan:** aturan status transaksi mengikuti aplikasi web, sehingga perubahan aturan perlu dilakukan di backend terlebih dahulu.

### Modul 3 — Chat

**Penanggung jawab:** Axel Sebastian Saragih

**Layar:** `ChatInboxPage` dan `ChatConversationPage` (`lib/screens/chat/`)

**Model dan service:** `ChatConversation`, `ChatMessage` (`lib/models/chat.dart`), `ChatApi` (`lib/services/chat_api.dart`)

**Web service:** Django REST Framework `/api/v1/chat/` pada repository web (lihat [Endpoint modul Chat](#endpoint-django-rest-framework-modul-chat))

#### Fitur

- Inbox menampilkan percakapan, nama barang dan peserta, pesan terakhir, serta jumlah pesan yang belum dibaca.
- Pengguna dapat membuka percakapan dari inbox, detail barang, atau riwayat transaksi. Percakapan untuk barang dibuat atau digunakan ulang oleh backend.
- Riwayat pesan menampilkan tanggal, waktu, posisi bubble, serta status baca. Pesan aktif diperbarui setiap 3 detik; pengguna dapat menarik daftar untuk memuat ulang dan mengirim pesan teks hingga 2.000 karakter.
- Jika peran pengguna belum dapat dipastikan dari detail barang (misalnya detail masih dimuat atau barang sudah dihapus), bubble ditampilkan di tengah tanpa asumsi siapa pengirimnya. Setelah peran diketahui, posisi bubble mengikuti pemilik dan lawan bicara.

#### Keamanan

- Inbox, riwayat, dan pengiriman pesan memerlukan login. `ChatApi` mengirim token `AuthState` sebagai `Authorization: Token <key>`; backend membatasi percakapan dan pesan kepada pesertanya.
- Respons 401/403 ditangani sebagai kebutuhan login. Validasi isi pesan dan batas panjang tetap diperiksa backend.

#### Pengujian

Test Chat di `test/widget_test.dart` mencakup request `ChatApi`, parsing percakapan/pesan, inbox, pengiriman pesan, serta posisi bubble saat detail barang sedang dimuat atau tidak tersedia.

```bash
flutter test test/widget_test.dart
```

#### AI Disclosure

- **Tool:** Copilot GPT-6 Luna
- **Penggunaan:** membantu implementasi model dan `ChatApi`, inbox dan layar percakapan, widget test untuk alur chat, serta pengujian/testing
- **Perbaikan manual:** kode ditinjau agar mengikuti pola Flutter dan autentikasi yang digunakan aplikasi, memastikan terhubung dengan DRF pada versi web

### Modul 4 — Forum

**Penanggung jawab:** Dimas Bayu Nugroho

**Layar:** `ForumPage`, `ForumDetailPage`, `ForumCreatePage` (`lib/screens/forum/forum_page.dart`)

**Model dan service:** `ForumPost`, `ForumComment`, `ForumAttachment` (`lib/models/forum_post.dart`), `ForumApi` (`lib/services/forum_api.dart`)

**Web service:** Django REST Framework `/api/forum/` pada repository web (lihat [Endpoint modul Forum](#endpoint-django-rest-framework-modul-forum)).

#### Fitur

- Daftar dan detail diskusi dengan pencarian, filter kategori, pengurutan, dan paginasi.
- Membuat dan mengedit postingan; menghapus postingan milik sendiri.
- Like dan simpan postingan, dengan status serta jumlah like yang dimuat dari API.
- Melihat daftar postingan yang tersimpan setelah login.
- Membuat komentar dan balasan bertingkat, serta mengedit atau menghapus komentar milik sendiri.
- Membuka gambar dan lampiran dari detail diskusi.
- Aksi tulis memeriksa login melalui alur autentikasi mobile. Request mengirim token DRF dari `AuthState` lewat `Authorization: Token <key>`; aturan kepemilikan tetap diperiksa backend.

#### Pengujian

`test/forum_test.dart` memakai `MockClient` untuk memeriksa parsing postingan, header token pada request tulis (buat, like, simpan, edit, dan hapus postingan/komentar), serta tampilan daftar postingan.

```bash
flutter test test/forum_test.dart   # modul Forum
```

#### AI Disclosure

- **Tool:** OpenAI Codex.
- **Penggunaan:** membantu implementasi integrasi token DRF, aksi Forum, pengelolaan postingan, komentar, serta upload gambar dan file, dan test API dan widget berdasarkan endpoint Forum pada repository web.
- **Perbaikan manual:** alur login dan izin kepemilikan diselaraskan dengan `AuthState`, `ensureLoggedIn`, dan validasi backend; perubahan ditinjau dan diverifikasi melalui test modul Forum.

### Modul 5 — Review & Report

**Penanggung jawab:** Muhammad Rifky Padjri

**Layar:** `ReviewReportPage`, `ReviewFormPage`, `ReviewDetailPage`, `UserReviewsPage`, `ReportFormPage`, `ReportDetailPage` (`lib/screens/review_report/`)

**Model dan service:** `Review`, `ReviewPage`, `RatingSummary`, `Report`, `ReportPage`, `ReportTarget` (`lib/models/review.dart`, `lib/models/report.dart`), `ReviewReportApi` (`lib/services/review_report_api.dart`)

**Web service:** Django REST Framework `/api/v1/review-report/` pada repository web (lihat [Endpoint modul Review & Report](#endpoint-django-rest-framework-modul-review--report))

#### Fitur

- Halaman **Ulasan & laporan** (dari Profil atau ikon bintang di Riwayat transaksi) dengan tiga tab, mengikuti navigasi sekunder versi web:
  - **Transaksi**: riwayat transaksi dari `transactions/`. Tombol **Beri ulasan** hanya muncul bila server mengirim `can_review` (pengaju, status Selesai, belum diulas); transaksi yang sudah diulas menampilkan **Lihat ulasan**.
  - **Ulasan saya**: ulasan yang ditulis sendiri, dengan filter rating 1–5 dan jenis transaksi (adopsi/pembelian).
  - **Laporan saya**: laporan privat milik sendiri dengan filter status.
- Form ulasan (`Form` + `validator`) dengan pemilih bintang 1–5 dan komentar 10–1.000 karakter. Form yang sama dipakai untuk mengedit ulasan.
- Detail ulasan: penulis dapat mengedit atau menghapus ulasan (dengan dialog konfirmasi). Dari sini pengguna dapat membuka semua ulasan penjual atau melaporkan penjual.
- Halaman ulasan pengguna (publik) berisi rata-rata rating, jumlah ulasan, daftar ulasan, filter, dan infinite scroll. Kondisi kosong menampilkan **Belum ada ulasan**.
- Form laporan untuk **barang** atau **pengguna** (tepat satu target) dengan kategori sesuai web (Penipuan, Barang terlarang, Deskripsi menyesatkan, Pelecehan, Spam, Lainnya) dan deskripsi 20–2.000 karakter.
- Detail laporan dengan progres penanganan **PENDING → IN_REVIEW → RESOLVED / REJECTED**, tanggal pemeriksaan, dan hasil penanganan untuk pelapor. Edit dan hapus hanya tersedia selama laporan masih menunggu pemeriksaan (`can_edit`).
- Integrasi dengan modul lain:

| Tempat | Aksi |
|---|---|
| Profil | Tombol **Ulasan & laporan** (meminta login terlebih dahulu). |
| Riwayat transaksi | Tombol **Beri ulasan** untuk pengaju pada transaksi Selesai, dan ikon bintang menuju halaman Ulasan & laporan. |
| Detail barang | **Laporkan barang** untuk pengguna yang bukan pemilik. **Laporkan pemilik** dan **Lihat ulasan pemilik** muncul bila API barang mengirim `owner_id`. |

#### Keamanan

- Aturan bisnis tetap diperiksa di server (`review_report/services.py`): hanya pengaju transaksi Selesai yang dapat mengulas, satu ulasan per transaksi, tidak boleh melaporkan diri atau barang sendiri, satu laporan aktif per target, dan maksimal lima laporan per jam. Aplikasi hanya menyembunyikan tombol untuk kenyamanan.
- `ReviewReportApi` mengirim token dari `AuthState` sebagai `Authorization: Token <key>` dan mengubah respons menjadi `ApiException`: 401/403 tanpa token meminta login, 403 dengan token serta 400/409 menampilkan pesan dari server (misalnya "Transaksi ini sudah diulas"), dan 404 menampilkan pesan yang sesuai.
- Laporan bersifat privat. `internal_notes` tidak pernah dikirim ke aplikasi, dan halaman laporan hanya menampilkan `public_result`.

#### Pengujian

`test/review_report_test.dart` memakai `MockClient`, sehingga tidak memerlukan server. Cakupannya meliputi parsing model, request `ReviewReportApi` (query filter, body JSON, satu target laporan, PATCH/DELETE 204, penanganan 400/403/409), validasi form ulasan dan laporan, tab Ulasan & laporan, ringkasan rating penjual, hapus laporan PENDING, laporan yang sudah ditangani bersifat baca saja, serta tombol integrasi di Riwayat transaksi dan Detail barang.

```bash
flutter test test/review_report_test.dart   # modul review & report
```

#### AI Disclosure

- **Tool:** Claude Code (Anthropic).
- **Penggunaan:** membantu menyusun model, service `ReviewReportApi`, layar Ulasan & laporan, serta widget test berbasis `MockClient` berdasarkan endpoint DRF modul `review_report` di repository web.
- **Perbaikan manual:** gaya kode disesuaikan dengan modul lain di repository ini (`StatefulWidget` + `setState`, `FutureBuilder`, `Form`/`validator`, Provider, service API terpisah), lalu ditinjau dan diuji dengan `flutter analyze` dan `flutter test`.

## Peran Pengguna

UIKembali memiliki satu jenis akun utama, yaitu pengguna yang masuk menggunakan akun Universitas Indonesia. Pengguna yang sama dapat menjalankan peran berbeda sesuai aktivitasnya.

### 1. Pengunjung

Pengunjung dapat melihat informasi dan katalog barang yang memang disediakan untuk akses publik. Untuk menggunakan fungsi yang membutuhkan identitas pengguna, pengunjung perlu masuk terlebih dahulu.

### 2. Pemilik atau Penjual

Pengguna sebagai pemilik/penjual dapat:

- Membuat posting barang yang ingin diberikan atau dijual.
- Mengubah dan menghapus posting miliknya.
- Menentukan jenis penawaran, yaitu adopsi gratis atau penjualan dengan harga tertentu.
- Melihat, menerima, atau menolak permintaan transaksi, lalu menandainya selesai setelah barang diserahkan.
- Berkomunikasi dengan calon pengadopsi atau pembeli melalui chat.
- Melihat ulasan yang diterima setelah transaksi.

### 3. Pengadopsi atau Pembeli

Pengguna sebagai pengadopsi/pembeli dapat:

- Melihat, mencari, dan memfilter katalog barang.
- Melihat detail barang dan informasi lokasi.
- Mengajukan adopsi gratis atau pembelian, serta membatalkan pengajuan yang masih berjalan.
- Berkomunikasi dengan pemilik barang melalui chat.
- Memberikan ulasan dan rating setelah transaksi selesai.
- Melaporkan barang atau pengguna yang bermasalah.

Satu akun dapat menjadi pemilik/penjual pada suatu transaksi dan menjadi pengadopsi/pembeli pada transaksi lainnya.

## Alur Integrasi dengan Web Service Django

Aplikasi mobile Flutter menggunakan web service dari aplikasi web UIKembali yang dikembangkan dengan Django. Dengan integrasi ini, aplikasi mobile dan web menggunakan sumber data backend yang sama.

**Alamat web service:** [https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/](https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/)

### Alur pertukaran data

1. Pengguna membuka aplikasi UIKembali Mobile.
2. Aplikasi mengirim HTTP request secara asynchronous ke web service Django sesuai fitur yang digunakan.
3. Django menerima request, menjalankan validasi dan pemeriksaan hak akses yang diperlukan, kemudian mengambil atau memperbarui data.
4. Backend mengirimkan response dalam format JSON untuk endpoint yang menyediakan response JSON.
5. Aplikasi Flutter mengolah response JSON menjadi objek/model Dart.
6. Data yang telah diolah ditampilkan pada widget Flutter. Ketika pengguna melakukan aksi yang mengubah data, aplikasi mengirim request ke endpoint backend yang sesuai dan memperbarui tampilan berdasarkan response dari server.

### Endpoint Django REST Framework (modul Katalog)

Endpoint berikut dibangun dengan Django REST Framework pada repository web UIKembali (prefix `/api/v1/`). Respons daftar memakai amplop `{count, page, num_pages, results}`.

> **Pengembangan lokal:** selain web service PWS, aplikasi juga dapat dijalankan melawan server Django lokal dengan `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000`.

| Method | Endpoint | Kegunaan | Akses |
|---|---|---|---|
| `GET` | `/api/v1/items/` | Daftar barang. Filter: `q`, `category`, `type` (`ADOPSI`/`JUAL`), `condition`, `location`, `sort`, `min_price`, `max_price`, `page`. | Semua pengunjung |
| `POST` | `/api/v1/items/` | Memasang barang (JSON atau `multipart` bila ada foto). | Pengguna login |
| `GET` | `/api/v1/items/mine/` | Barang milik pengguna. | Pengguna login |
| `GET` | `/api/v1/items/<uuid>/` | Detail barang. | Semua pengunjung |
| `PUT`/`PATCH`/`DELETE` | `/api/v1/items/<uuid>/` | Ubah / hapus (soft delete) barang. | Pemilik barang |
| `POST` | `/api/v1/items/<uuid>/ajukan/` | Mengajukan adopsi/pembelian. | Pengguna login, bukan pemilik |
| `GET` | `/api/v1/transactions/` | Riwayat transaksi (sebagai peminta atau pemilik). Filter: `type`, `page`. | Pengguna login |
| `POST` | `/api/v1/transactions/<uuid>/terima/` | Menerima permintaan masuk; permintaan pending lain untuk barang yang sama ditolak otomatis. | Pemilik barang |
| `POST` | `/api/v1/transactions/<uuid>/tolak/` | Menolak satu permintaan masuk. | Pemilik barang |
| `POST` | `/api/v1/transactions/<uuid>/selesai/` | Menandai permintaan yang sudah diterima sebagai selesai; barang ikut menjadi Selesai. | Pemilik barang |
| `POST` | `/api/v1/transactions/<uuid>/batal/` | Membatalkan permintaan yang masih menunggu atau sudah diterima; barang kembali tersedia. | Pengaju |

Pengunjung yang belum login tidak menerima field `contact`, dan koordinat dibulatkan sekitar 100 m. Aksi katalog yang memerlukan akun dilindungi dengan `ensureLoggedIn`; `KatalogApi` mengambil token dari `AuthState` melalui Provider dan mengirimkannya sebagai `Authorization: Token <key>`. Endpoint aksi permintaan berasal dari backend PR [#57](https://github.com/pbp-b-kelompok-2/ui-kembali/pull/57) (terima/tolak) dan [#58](https://github.com/pbp-b-kelompok-2/ui-kembali/pull/58) (selesai/batal), yang bertumpu pada konfigurasi token di backend PR #56.

### Endpoint Django REST Framework (modul Forum)

API Forum menggunakan prefix `/api/forum/`. Operasi baca bersifat publik, sedangkan operasi tulis memerlukan autentikasi. Aplikasi mobile mengirim token DRF dari `AuthState` melalui header `Authorization: Token <key>`; API juga menerima sesi Django.

| Method | Endpoint | Kegunaan | Akses |
|---|---|---|---|
| `GET` | `/api/forum/posts/` | Daftar diskusi; menerima parameter pencarian `search`. | Publik |
| `GET` | `/api/forum/posts/saved/` | Daftar diskusi yang disimpan oleh pengguna. | Login |
| `GET` | `/api/forum/posts/<id>/` | Detail diskusi. | Publik |
| `POST` | `/api/forum/posts/` | Membuat diskusi. | Login |
| `PATCH`, `DELETE` | `/api/forum/posts/<id>/` | Mengubah atau menghapus diskusi sendiri. | Login, pemilik |
| `POST` | `/api/forum/posts/<id>/like/` | Toggle like diskusi. | Login |
| `POST` | `/api/forum/posts/<id>/save/` | Toggle simpan diskusi. | Login |
| `GET` | `/api/forum/comments/?post=<id>` | Daftar komentar/balasan untuk diskusi. | Publik |
| `POST` | `/api/forum/comments/` | Membuat komentar/balasan (`post`, `content`, opsional `parent`). | Login |
| `PATCH`, `DELETE` | `/api/forum/comments/<id>/` | Mengubah atau menghapus komentar sendiri. | Login, penulis |

`ForumApi` menggunakan token dari `AuthState` untuk aksi yang memerlukan login.

### Endpoint Django REST Framework (modul Chat)

Endpoint berikut berasal dari modul Chat pada repository web. Seluruh rute memerlukan sesi login; daftar percakapan dan pesan hanya dapat diakses oleh pesertanya.

| Method | Endpoint | Kegunaan |
|---|---|---|
| `GET` | `/api/v1/chat/conversations/` | Daftar percakapan pengguna, termasuk barang, peserta, pesan terakhir, dan jumlah pesan belum dibaca. |
| `POST` | `/api/v1/chat/conversations/` | Membuat atau menggunakan ulang percakapan untuk barang. Body JSON: `{"item":"<uuid>"}`. |
| `GET` | `/api/v1/chat/conversations/<uuid>/messages/` | Memuat riwayat pesan dan menandai pesan masuk sebagai telah dibaca. |
| `POST` | `/api/v1/chat/conversations/<uuid>/messages/` | Mengirim pesan. Body JSON: `{"body":"..."}`; pesan wajib berisi teks dan maksimal 2.000 karakter. |

Mobile menampilkan inbox dari tombol **Pesan** pada Riwayat transaksi, membuka chat dari detail barang atau transaksi, dan memperbarui pesan aktif setiap 3 detik. Tampilan percakapan mengikuti referensi Figma UIKembali dan gambar chat mobile: ringkasan barang, bubble pesan, status baca, serta area untuk menulis dan mengirim pesan. Status transaksi dan konfirmasi serah terima tidak disediakan oleh endpoint chat, sehingga tetap mengikuti modul transaksi dan tidak ditiru sebagai aksi chat.

Integrasi chat memakai token dari `AuthState` melalui `ChatApi` (`Authorization: Token <key>`), yang telah didukung oleh `TokenAuthentication` pada backend Django.

### Endpoint Django REST Framework (modul Review & Report)

Endpoint berikut berasal dari `review_report/api_urls.py` pada repository web (prefix `/api/v1/review-report/`). Daftar memakai amplop `{count, page, num_pages, results}` dengan 10 data per halaman. Aturan bisnis memakai `review_report/services.py` yang sama dengan halaman web, dan autentikasi menerima `SessionAuthentication` maupun `TokenAuthentication` (`Authorization: Token <key>`).

| Method | Endpoint | Kegunaan | Akses |
|---|---|---|---|
| `GET` | `meta/` | Pilihan kategori/status laporan, jenis transaksi, rating. | Publik |
| `GET` | `transactions/` | Riwayat transaksi beserta `review_id` dan `can_review`. | Login |
| `POST` | `transactions/<uuid>/review/` | Membuat ulasan (`rating`, `comment`). | Pengaju transaksi Selesai |
| `GET` | `reviews/mine/` | Ulasan saya. Filter `rating`, `transaction_type`. | Login |
| `GET` | `reviews/<uuid>/` | Detail ulasan. | Publik |
| `PATCH`/`DELETE` | `reviews/<uuid>/` | Mengubah / menghapus ulasan. | Penulis |
| `GET` | `users/<id>/reviews/` | Ulasan yang diterima pengguna, plus `owner` dan `summary` (`average`, `count`). | Publik |
| `GET`/`POST` | `reports/` | Laporan saya (filter `status`, `category`) / membuat laporan dengan tepat satu `target_item` atau `target_user`. | Login |
| `GET` | `reports/<uuid>/` | Detail laporan privat. | Pelapor atau moderator |
| `PATCH`/`DELETE` | `reports/<uuid>/` | Mengubah / menghapus laporan. | Pelapor, status PENDING |

Contoh penggunaan dengan alamat PWS:

```text
GET https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/api/v1/items/?category=BUKU&type=ADOPSI
GET https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/api/v1/items/<uuid>/
```

### Integrasi autentikasi

Aplikasi web UIKembali menggunakan UI Single Sign-On (SSO) melalui CAS. Pada mobile, `LoginScreen` memanggil `AuthState.signIn()`. `AuthApi` membuat verifier PKCE dan nilai `state`, membuka alur SSO, memeriksa nilai `state` pada callback `uikembali://`, lalu menukar kode login melalui `POST /api/v1/auth/token/`. Token disimpan di memori `AuthState` dan dibagikan ke widget melalui Provider; token tidak dipertahankan setelah aplikasi dimulai ulang.

Aksi yang memerlukan login memakai `ensureLoggedIn(context)` untuk membuka layar masuk. Setelah berhasil, pemanggil dapat melanjutkan aksinya. Saat keluar, `AuthState` meminta backend mencabut token lalu menghapus token lokal. Endpoint token dan endpoint fitur yang dilindungi harus sudah tersedia dan menerima autentikasi token DRF pada backend.

### Pengolahan response JSON di Flutter

Secara umum, setiap fitur mobile akan menjalankan alur berikut:

1. Memanggil endpoint Django melalui HTTP request asynchronous.
2. Memeriksa status response dari server.
3. Melakukan parsing JSON ke model/data class Dart.
4. Menangani kondisi loading, data kosong, dan error.
5. Menampilkan data pada widget yang sesuai.
6. Mengirim perubahan data ke backend melalui endpoint yang sesuai, lalu menyinkronkan tampilan dengan response terbaru.

## Desain UI/UX

Desain UIKembali dibuat menggunakan Figma:

- [Figma UIKembali](https://www.figma.com/design/rTVD1SeON4Oi2QX6KCMLmN/UIKembali?node-id=0-1)

Tautan tersebut merupakan referensi desain proyek UIKembali. Frame atau halaman yang khusus menggambarkan tampilan mobile dapat ditambahkan atau diperbarui pada file Figma tersebut sesuai perkembangan aplikasi Flutter.

## APK, Deployment, dan Video Promosi

| Artefak | Tautan / Status |
|---|---|
| APK Android (GitHub Releases) | [UIKembali-v1.0.0.apk](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile/releases/download/v1.0.0/UIKembali-v1.0.0.apk) |
| GitHub Releases | [Release v1.0.0](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile/releases/tag/v1.0.0) |
| Bitrise (Public Install Page) | [Unduh APK via Bitrise](https://app.bitrise.io/app/d38eee17-a276-4b3b-9295-3c0571348558/installable-artifacts/d8f853efa3d4452c/public-install-page/17628a07a3452a60b623d1079327a409) |
| CI/CD (GitHub Actions) | [Flutter CI](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile/actions/workflows/flutter-ci.yml) |
| Video Promosi | [Video Promosi UIKembali Mobile](https://drive.google.com/file/d/1AyDx6oSqv4JZN7_bToF4-yn3LkKhSyQ_/view?usp=sharing) |

Unduh `UIKembali-v1.0.0.apk` dari tautan di atas (atau halaman [GitHub Releases](https://github.com/pbp-b-kelompok-2/ui-kembali-mobile/releases/tag/v1.0.0)) untuk memasang aplikasi langsung pada perangkat Android.

## Referensi

- [Panduan Final Term PBP](https://pbp.cs.ui.ac.id/assignments/group/finalterm.html)
- [Repository Web UIKembali](https://github.com/pbp-b-kelompok-2/ui-kembali)
- [UIKembali Web Service (PWS)](https://elvis-sestomi-ui-kembali.pws.cs.ui.ac.id/)
- [Dokumentasi Flutter](https://docs.flutter.dev/)
- [Dokumentasi Django](https://docs.djangoproject.com/)
- [Dokumentasi UI SSO untuk Django](https://github.com/RistekCSUI/django-sso-ui)

