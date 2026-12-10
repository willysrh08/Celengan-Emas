# Celengan Emas

**Celengan Emas** adalah platform pencatat portofolio logam mulia fisik lintas platform yang terdiri dari backend REST API (**Laravel 13**) dan aplikasi mobile (**Flutter**). Aplikasi ini dirancang untuk membantu pengguna memantau nilai aset emas 24K secara *real-time*, menyimpan sertifikat digital, mensimulasikan investasi, mencatat riwayat transaksi beli/jual, serta mengekspor laporan PDF.

---

## Fitur Utama

1. **Autentikasi Omnichannel & Keamanan Akun**
   - Registrasi dan login fleksibel menggunakan **Email** (via Resend SDK) atau **Nomor WhatsApp** (via Fonnte Gateway) dengan verifikasi OTP 6-digit.
   - Autentikasi berbasis **PIN 4-Digit** dengan token **Laravel Sanctum** (masa berlaku 7 hari) yang disimpan aman di `FlutterSecureStorage`.
   - **Lupa / Reset PIN** menggunakan *single-use reset token* melalui verifikasi OTP, **Ubah PIN Keamanan** dengan pencabutan token sesi perangkat lain, *rate limiting* (`throttle`), serta **Hapus Akun Permanen** dalam satu `DB::transaction()`.

2. **Portofolio 5 Brand Logam Mulia Resmi**
   - Fokus pada 5 merek logam mulia:
     1. **PT Aneka Tambang Tbk (ANTAM)**
     2. **Galeri 24**
     3. **UBS Gold**
     4. **King Halim & MiniGold**
     5. **Lotus Archi**
   - Kalkulasi otomatis komposisi portofolio per merek, total berat (gram), total nilai estimasi terkini, serta *unrealized gain/loss* (Rp & %).

3. **Harga Emas 24K Real-Time, Kalkulator & Notifikasi Harga**
   - Sinkronisasi harga emas dunia (XAU/IDR) via **MetalpriceAPI** dengan *Atomic Cache Lock* (`Cache::lock`) untuk mencegah *cache stampede* dan fallback otomatis ke database `gold_prices`.
   - **Kalkulator Emas** 2-arah (berdasarkan berat gram maupun budget Rupiah), perhitungan spread *buyback*, serta proyeksi nilai investasi 1, 3, dan 5 tahun ke depan yang terhubung langsung ke form pencatatan aset.
   - **Notifikasi Pergerakan Harga Emas** otomatis ketika harga berubah bagi pengguna yang mengaktifkan pengingat harga, lengkap dengan badge belum dibaca, tandai dibaca, serta hapus satuan/massal.

4. **Brankas Sertifikat Digital (Full CRUD + Upload Dokumen)**
   - Penyimpanan sertifikat emas mandiri maupun tertaut ke aset emas tertentu (`gold_asset_id`).
   - Mendukung unggah dokumen **PDF, JPG, JPEG, dan PNG** (maksimal 5 MB), pencarian berdasarkan judul/nomor seri, pratinjau gambar interaktif, buka PDF eksternal, serta pembersihan file fisik otomatis saat diubah/dihapus.
   - Terintegrasi secara opsional langsung pada form **Catat / Edit Aset Emas**.

5. **Riwayat Transaksi & Export Laporan PDF**
   - Pencatatan otomatis transaksi **Pembelian** dan **Penjualan** (termasuk perubahan delta berat/penghapusan aset).
   - Filter berdasarkan jenis transaksi dan fitur **Export Laporan PDF** profesional lengkap dengan header, ringkasan total, serta tabel transaksi untuk disimpan atau dibagikan.

6. **Manajemen Profil Pengguna**
   - Pengaturan **Target Tabungan Emas (gram)** dengan indikator progres dinamis pada kartu profil.
   - **Edit Profil** (Nama, No. HP/WhatsApp) dan unggah/hapus **Foto Profil (Avatar)**.
   - Toggle preferensi notifikasi harga emas, **Pusat Bantuan (FAQ)**, dan **Tentang Aplikasi**.

---

## Arsitektur Sistem & Tech Stack

```mermaid
flowchart LR
    Client["Flutter Client<br/>(celengan_emas_app)"] -->|"REST JSON & Multipart<br/>(Bearer Sanctum)"| API["Laravel 13 API<br/>(routes/api.php)"]
    API -->|"Eloquent ORM &<br/>DB::transaction"| DB[("MySQL / SQLite")]
    API -->|"Public Storage"| Storage["Local Disk<br/>(avatars/ & certificates/)"]
    API -->|"OTP Email"| Resend["Resend API"]
    API -->|"OTP WhatsApp"| Fonnte["Fonnte Gateway"]
    API -->|"Harga Emas XAU/IDR<br/>(Cache::lock 3 Jam)"| Metal["MetalpriceAPI"]
```

### Tech Stack
- **Backend (`app-tabungan-api`)**:
  - PHP `^8.3`, Laravel Framework `^13.17`, Laravel Sanctum `^4.0`
  - Resend PHP SDK `^1.19`
  - MySQL (produksi/lokal) & SQLite (pengujian)
  - PHPUnit `^12.5.12`, Laravel Pint `^1.27`
- **Frontend (`celengan_emas_app`)**:
  - Flutter & Dart SDK `^3.13.5`
  - `http` `^1.6.0`, `flutter_secure_storage` `^11.2.0`
  - `image_picker` `^1.1.2`, `file_picker` `^13.6.1`, `url_launcher` `^6.3.3`
  - `pdf` `^3.13.1`, `printing` `^5.15.1`

---

## Struktur Direktori Proyek

```text
app-tabungan-api/
├── app/
│   ├── Exceptions/              # Exception khusus pengiriman/throttle OTP
│   ├── Http/
│   │   ├── Controllers/         # AuthController, GoldAssetController, GoldCertificateController,
│   │   │                        # GoldPriceController, NotificationController, TransactionController
│   │   └── Requests/            # FormRequest validasi & normalisasi input
│   ├── Mail/                    # OtpCodeMail
│   ├── Models/                  # User, GoldAsset, GoldCertificate, GoldPrice,
│   │                            # GoldTransaction, OtpCode, UserNotification
│   ├── Policies/                # GoldAssetPolicy, GoldCertificatePolicy, UserNotificationPolicy
│   └── Services/                # GoldPriceService, OtpService, EmailOtpSender, WhatsAppOtpSender
├── config/                      # Konfigurasi Laravel, Sanctum (expiration 7 hari), & Services
├── database/
│   ├── factories/               # Model factories untuk pengujian
│   ├── migrations/              # 15 file migrasi skema database
│   └── seeders/                 # DatabaseSeeder & GoldPriceSeeder
├── routes/
│   └── api.php                  # Definisi seluruh endpoint REST API
├── tests/
│   └── Feature/                 # Suite PHPUnit (Auth, OTP, ForgotPin, DeleteAccount, Profile,
│                                # GoldAsset, GoldCertificate, GoldPrice, Transaction, Notifications)
└── celengan_emas_app/           # Aplikasi Mobile Flutter
    ├── assets/                  # Logo & font PlusJakartaSans
    ├── lib/
    │   ├── main.dart            # Entry point, PhoneFrame, HomeScreen (IndexedStack)
    │   ├── models/              # GoldAsset, GoldCertificate, GoldMarketPrice,
    │   │                        # GoldTransaction, UserNotification
    │   ├── pages/               # Halaman utama, halaman auth (pages/auth/), & modal sheets
    │   └── services/            # ApiService, Repositories, & TransactionPdfService
    ├── test/                    # Widget & integration API tests (widget_test.dart, portfolio_api_test.dart)
    └── pubspec.yaml
```

---

## Panduan Instalasi & Menjalankan Secara Lokal

### 1. Backend (`app-tabungan-api`)

```bash
# 1. Install dependensi PHP
composer install

# 2. Salin file konfigurasi environment
cp .env.example .env
php artisan key:generate
```

Lengkapi variabel environment pada `.env`:
```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=celengan_emas
DB_USERNAME=root
DB_PASSWORD=

MAIL_MAILER=resend
RESEND_API_KEY=your-resend-api-key

WHATSAPP_ENDPOINT=https://api.fonnte.com/send
WHATSAPP_TOKEN=your-fonnte-token

METALPRICE_API_ENDPOINT=https://api.metalpriceapi.com/v1/latest
METALPRICE_API_KEY=your-metalprice-api-key
```

Jalankan migrasi, buat *symbolic link* storage publik, dan jalankan server:
```bash
php artisan migrate
php artisan storage:link
php artisan serve
```

### 2. Frontend (`celengan_emas_app`)

```bash
cd celengan_emas_app
flutter pub get

# Menjalankan di iOS Simulator / macOS / Web (default: http://localhost:8000/api)
flutter run

# Menjalankan di Android Emulator (mengarah ke host machine via 10.0.2.2)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

---

## Pengujian & Kualitas Kode

### Backend (Laravel)
```bash
# Menjalankan seluruh feature & unit test
php artisan test --compact

# Memeriksa standar format kode PHP (Laravel Pint)
vendor/bin/pint --test
```
**Status Aktual**: **84 tests passed** (536 assertions) dan `pint` bersih tanpa error.

### Frontend (Flutter)
```bash
cd celengan_emas_app

# Analisis statis kode Dart/Flutter
flutter analyze

# Menjalankan seluruh widget & repository test
flutter test
```
**Status Aktual**: `flutter analyze` menghasilkan **No issues found!** dan `flutter test` lulus **6/6 tests**.

---

## Ringkasan Endpoint API Utama

| Method | Endpoint | Deskripsi | Autentikasi |
| :--- | :--- | :--- | :--- |
| `POST` | `/api/register` | Registrasi pengguna baru (wajib verifikasi OTP) | Public (`throttle:6,1`) |
| `POST` | `/api/login` | Login menggunakan Email atau Nomor WhatsApp + PIN | Public (`throttle:6,1`) |
| `POST` | `/api/send-otp` | Kirim kode OTP via Email atau WhatsApp | Public (`throttle:10,1`) |
| `POST` | `/api/verify-otp` | Verifikasi kode OTP 6-digit | Public (`throttle:10,1`) |
| `POST` | `/api/forgot-pin/send-otp` | Kirim OTP pemulihan PIN ke akun terdaftar | Public (`throttle:5,1`) |
| `POST` | `/api/forgot-pin/verify-otp` | Verifikasi OTP lupa PIN & terbitkan *reset token* | Public (`throttle:10,1`) |
| `POST` | `/api/forgot-pin/reset` | Reset PIN baru & cabut semua token aktif | Public (`throttle:5,1`) |
| `GET` | `/api/gold-prices` | Harga emas 24K terkini, buyback, kadar karat & historis | Public |
| `GET` | `/api/user` | Ambil data profil, target gram, avatar & preferensi notif | Sanctum |
| `POST` / `PUT` | `/api/user/profile` | Perbarui nama lengkap & nomor WhatsApp | Sanctum |
| `PUT` | `/api/user/target` | Perbarui target tabungan emas (gram) | Sanctum |
| `PUT` | `/api/user/change-pin` | Ubah PIN keamanan & cabut sesi perangkat lain | Sanctum (`throttle:5,1`) |
| `PUT` | `/api/user/notification-preference` | Aktifkan/nonaktifkan notifikasi pergerakan harga emas | Sanctum |
| `POST` | `/api/user/avatar` | Unggah/ganti foto profil pengguna | Sanctum |
| `DELETE` | `/api/user/avatar` | Hapus foto profil pengguna | Sanctum |
| `POST` / `DELETE` | `/api/user/delete` / `/api/user` | Hapus akun & seluruh data terkait secara permanen | Sanctum (`throttle:5,1`) |
| `POST` | `/api/logout` | Keluar & cabut token Sanctum sesi saat ini | Sanctum |
| `GET` | `/api/gold-assets` | Portofolio, komposisi 5 brand, & daftar aset (+ sertifikat) | Sanctum |
| `POST` | `/api/gold-assets` | Catat aset emas baru (+ lampiran sertifikat opsional) | Sanctum |
| `PUT` | `/api/gold-assets/{gold_asset}` | Perbarui aset emas & sertifikat tertaut | Sanctum |
| `DELETE` | `/api/gold-assets/{gold_asset}` | Hapus aset emas & catat transaksi penjualan | Sanctum |
| `GET` | `/api/transactions` | Ringkasan & riwayat transaksi pembelian/penjualan | Sanctum |
| `GET` | `/api/certificates` | Daftar & cari sertifikat emas pengguna | Sanctum |
| `POST` | `/api/certificates` | Simpan sertifikat baru + upload file PDF/Gambar | Sanctum |
| `POST` / `PUT` / `PATCH` | `/api/certificates/{certificate}` | Perbarui metadata &/atau file sertifikat | Sanctum |
| `DELETE` | `/api/certificates/{certificate}` | Hapus sertifikat & file fisiknya | Sanctum |
| `GET` | `/api/notifications` | Daftar notifikasi harga emas & `unread_count` | Sanctum |
| `PATCH` | `/api/notifications/read-all` | Tandai semua notifikasi sudah dibaca | Sanctum |
| `PATCH` | `/api/notifications/{notification}/read` | Tandai 1 notifikasi sudah dibaca | Sanctum |
| `DELETE` | `/api/notifications/{notification}` | Hapus 1 notifikasi | Sanctum |
| `DELETE` | `/api/notifications` | Hapus seluruh notifikasi pengguna | Sanctum |

---

## Lisensi

Proyek ini dikembangkan sebagai proyek portofolio perangkat lunak di bawah lisensi [MIT](https://opensource.org/licenses/MIT).
