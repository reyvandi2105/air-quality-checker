# Air Quality Checker

Aplikasi mobile berbasis Flutter untuk memeriksa kualitas udara berdasarkan Air Quality Index (AQI) pada berbagai kota menggunakan **World Air Quality Index (WAQI) API**.

Aplikasi ini dikembangkan sebagai proyek tugas individu mata kuliah Pemrograman Mobile.

## Fitur Utama

- **Pengecekan Kualitas Udara:** Mengambil informasi AQI berdasarkan kota yang dicari pengguna.
- **Kategori Kualitas Udara:** Menampilkan enam kategori kualitas udara, yaitu Good, Moderate, Unhealthy for Sensitive Groups, Unhealthy, Very Unhealthy, dan Hazardous.
- **Dynamic AQI Atmosphere:** Background dan animasi atmosfer yang berubah mengikuti kategori AQI.
- **Informasi Monitoring Station:** Menampilkan nama stasiun pemantauan, waktu pengukuran, timezone, dan URL stasiun.
- **Penyimpanan Kota Terakhir:** Mengingat kota terakhir yang berhasil dicari menggunakan SharedPreferences.
- **Loading dan Error Handling:** Menampilkan status pemuatan data, pesan kesalahan, serta fitur Retry.
- **Responsive Interface:** Antarmuka dirancang agar nyaman digunakan pada perangkat mobile.
- **Reduced Motion:** Mendukung pengurangan animasi untuk kenyamanan dan aksesibilitas pengguna.

## Kategori Air Quality Index (AQI)

| Nilai AQI | Kategori |
|---|---|
| 0–50 | Good |
| 51–100 | Moderate |
| 101–150 | Unhealthy for Sensitive Groups |
| 151–200 | Unhealthy |
| 201–300 | Very Unhealthy |
| 301+ | Hazardous |

Background atmosferik pada aplikasi merupakan representasi visual dari kategori AQI, bukan data cuaca atau pengukuran visual polutan secara langsung.

## Teknologi yang Digunakan

- **Flutter** — Framework pengembangan aplikasi mobile.
- **Dart** — Bahasa pemrograman.
- **WAQI API** — Sumber data kualitas udara.
- **HTTP** — Komunikasi dengan REST API.
- **SharedPreferences** — Penyimpanan kota terakhir secara lokal.
- **Flutter CustomPainter dan AnimationController** — Pembuatan background atmosferik dan animasi.

## Persyaratan

Sebelum menjalankan aplikasi, pastikan perangkat sudah memiliki:

- Flutter SDK.
- Dart SDK (termasuk dalam Flutter SDK).
- Android Studio atau perangkat Android untuk menjalankan aplikasi.
- WAQI API token.

## Cara Menjalankan Aplikasi

### 1. Clone Repository

Clone repository GitHub, kemudian masuk ke direktori proyek.

```bash
git clone <REPOSITORY_URL>
cd <PROJECT_DIRECTORY>
```

### 2. Instal Dependencies

Jalankan perintah:

```bash
flutter pub get
```

### 3. Konfigurasi WAQI API Token

Buat file bernama `secrets.json` pada direktori utama proyek.

Isi file dengan format berikut:

```json
{
  "WAQI_TOKEN": "YOUR_WAQI_API_TOKEN"
}
```

Ganti `YOUR_WAQI_API_TOKEN` dengan token API WAQI milik sendiri.

File `secrets.json` tidak disertakan dalam repository untuk menjaga agar token API tidak dipublikasikan.

### 4. Jalankan Aplikasi

Jalankan perintah:

```bash
flutter run --dart-define-from-file=secrets.json
```

Pastikan perangkat Android atau emulator sudah terhubung.

## Pengujian

Untuk memeriksa kualitas kode:

```bash
flutter analyze
```

Untuk menjalankan seluruh pengujian:

```bash
flutter test
```

## Sumber Data dan Atribusi

Data kualitas udara diperoleh melalui **World Air Quality Index (WAQI)**.

Aplikasi ini tetap mencantumkan atribusi kepada World Air Quality Index Project dan penyedia data asli sesuai ketentuan penggunaan API.

Dokumentasi API: https://aqicn.org/api/

## Catatan Keamanan

- Jangan mengunggah file `secrets.json` ke repository publik.
- Jangan membagikan API token melalui source code, screenshot, atau dokumentasi publik.
- Penggunaan `--dart-define` tidak menjadikan token terenkripsi atau sepenuhnya aman dari ekstraksi pada aplikasi hasil build. Untuk penggunaan produksi, diperlukan pengelolaan kredensial melalui backend yang aman.