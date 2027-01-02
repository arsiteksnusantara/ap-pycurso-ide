# Panduan Pengguna PyTrainerIDE

**Edisi Windows 64-bit (`x86_64-win64`) — Versi 1.0.0**

## Daftar Isi

* [Pengantar](#pengantar)

* [Bab 1 — Persiapan, Instalasi, & Mengenal Antarmuka Utama](#bab-1--persiapan-instalasi--mengenal-antarmuka-utama)

* [Bab 2 — Menjelajahi Kurikulum & Mengelola Proyek Berkas](#bab-2--menjelajahi-kurikulum--mengelola-proyek-berkas)

* [Bab 3 — Menulis Kode & Menjalankan Skrip Interaktif](#bab-3--menulis-kode--menjalankan-skrip-interaktif)

* [Bab 4 — Evaluasi Otomatis (Auto-Grading), Petunjuk, & Riwayat](#bab-4--evaluasi-otomatis-auto-grading-petunjuk--riwayat)

* [Bab 5 — Menggunakan Asisten & Tutor AI Secara Efektif](#bab-5--menggunakan-asisten--tutor-ai-secara-efektif)

* [Bab 6 — Merancang Materi dengan Editor Kurikulum (Manual & Generator AI)](#bab-6--merancang-materi-dengan-editor-kurikulum-manual--generator-ai)

* [Bab 7 — Pengaturan Aplikasi & Optimasi Lingkungan](#bab-7--pengaturan-aplikasi--optimasi-lingkungan)

* [Lampiran A — Daftar Lengkap Pintasan Keyboard](#lampiran-a--daftar-lengkap-pintasan-keyboard)

* [Lampiran B — Referensi Format JSON & Arsitektur Kasus Uji](#lampiran-b--referensi-format-json--arsitektur-kasus-uji)

* [Lampiran C — Pemecahan Masalah (Troubleshooting) & FAQ](#lampiran-c--pemecahan-masalah-troubleshooting--faq)

## Pengantar

Selamat datang di **PyTrainerIDE**, lingkungan belajar dan pengembangan (IDE) pemrograman **Python 3** interaktif berbasis desktop native Windows 64-bit. Walaupun alur belajarnya dirancang menyenangkan dan bertahap layaknya sistem misi berjenjang, PyTrainerIDE bukan sekadar permainan simulasi, melainkan ruang kerja pemrograman utuh yang menggabungkan editor kode profesional, konsol interaktif, mesin penilai otomatis (*auto-grading*) terisolasi, tutor AI multi-provider, serta editor kurikulum mandiri dalam satu aplikasi ringan.

Panduan ini disusun secara bertahap untuk membantu Anda memahami setiap sudut aplikasi—mulai dari persiapan awal, menjalankan skrip pertama, menyelesaikan latihan terukur, memanfaatkan bimbingan AI secara sehat, hingga merancang paket kurikulum Anda sendiri.

### Mengenal Kemampuan Utama PyTrainerIDE

Seluruh komponen inti PyTrainerIDE dirancang bekerja secara lokal dan responsif di sistem Windows 64-bit dengan dukungan basis data **SQLite3** dan antarmuka dwibahasa (**Bahasa Indonesia** dan **English**). Ringkasan fitur utamanya meliputi:

* **Navigasi Kurikulum & Penjelajah Berkas:** Kelola materi belajar berjenjang lengkap dengan indikator status visual (lulus, gagal, proses, baru, atau terkunci) dan bilah progres, atau buka folder proyek Python bebas Anda langsung di tab `File`.

* **Editor Kode Python (`SynEdit`) & Panel Instruksi:** Dilengkapi pewarnaan sintaks, nomor baris, penyorot pasangan kurung, pelipatan blok kode (*code folding*), bilah Cari & Ganti, simpan otomatis draf latihan, serta panel instruksi dengan sistem petunjuk 3 level dan akses solusi bertahap.

* **Eksekusi Konsol Interaktif (`stdin`/`stdout`/`stderr`):** Menjalankan skrip Python secara real-time dengan mode UTF-8 (`-X utf8`) dan tanpa buffer (`-u`), mendukung pengiriman input pengguna maupun sinyal `EOF`, serta fitur lompat cepat ke baris error dengan klik ganda pada *traceback*.

* **Mesin Auto-Grading Terisolasi 2 Tahap:** Menguji kode latihan dalam dua tahap—pemeriksaan sintaks dan struktur AST (*Pre-Flight*) lalu eksekusi terpisah per kasus uji. Setiap proses uji dikurung oleh **Windows Job Object** (batas memori dan jumlah proses aktif), *watchdog timeout*, verifikasi token 128-bit, serta penyaringan ketat agar detail kasus uji tersembunyi (*hidden test*) tetap aman.

* **Asisten & Tutor AI Multi-Provider:** Terhubung langsung via `WinHTTP` bawaan Windows (tanpa dependensi OpenSSL) ke **Ollama**, **LM Studio**, **Google Gemini**, maupun **OpenAI**. Dilengkapi respons *streaming*, enkripsi kunci API menggunakan **Windows DPAPI**, 5 aksi cepat, serta **Mode Tutor** yang membimbing secara bertahap tanpa langsung membocorkan kunci jawaban atau isi *hidden test*.

* **Editor Kurikulum (Manual & Generator AI):** Jendela khusus untuk menyusun, menduplikasi, memvalidasi draf, mengimpor/mengekspor JSON, dan menyimpan paket kurikulum langsung ke basis data—seperti kurikulum bawaan *Dasar Pemrograman Python 3* yang terdiri dari 3 bab, 7 latihan, dan 24 kasus uji.

* **Umpan Balik Audio (BASS 64-bit) & Konfigurasi Terpadu:** Efek suara opsional untuk interaksi tombol, proses eksekusi, serta status lulus/gagal yang seluruhnya dapat diatur bersama preferensi editor, batas evaluasi, dan profil AI dalam dialog Pengaturan.

### Untuk Siapa Panduan Ini Ditujukan?

* **Pelajar & Pemula Python:** Anda yang ingin berlatih dari nol secara terarah dengan umpan balik instan dari penilai otomatis dan petunjuk bertahap dari Tutor AI.

* **Instruktur, Guru, & Pembuat Materi:** Anda yang ingin merancang modul latihan, menyusun kasus uji publik maupun tersembunyi, lalu membagikannya dalam format JSON atau menyimpannya ke `curriculum.db`.

* **Pengguna Mandiri & Pengembang:** Anda yang membutuhkan editor Python portabel dan ringan di Windows 64-bit untuk mencoba skrip cepat maupun bereksperimen dengan model AI lokal atau *cloud*.

### Konvensi Penulisan dalam Panduan Ini

Agar mudah diikuti pada setiap bab mendatang, panduan ini menggunakan beberapa penanda berikut:

* **Jalur Menu:** Ditulis menggunakan tanda panah, misalnya **Berkas → Buka Berkas...** atau **Alat → Pengaturan...**.

* **Nama Tombol & Tab:** Ditulis dengan huruf tebal atau kotak kode, seperti tombol **`✓ Verifikasi`** atau tab `Hasil Uji`.

* **Kombinasi Tombol Keyboard:** Ditulis dengan tanda tambah, misalnya `Ctrl + S` atau `Shift + F5`.

* **Mode Penyimpanan:** Secara standar data progres disimpan di `%APPDATA%\PyTrainerIDE`; apabila berkas `portable.mode` diletakkan di sebelah `PyTrainerIDE.exe`, seluruh data pengguna akan disimpan secara lokal di folder `data\` (*mode portabel*).

## Bab 1 — Persiapan, Instalasi, & Mengenal Antarmuka Utama

Bab ini memandu Anda menyiapkan lingkungan kerja **PyCurso v1.0.0** (edisi rilis dari proyek *PyTrainerIDE* yang tampak pada bilah judul jendela utama), memastikan interpreter **Python 64-bit** terdeteksi dengan benar, dan mengenali fungsi setiap panel sebelum Anda mulai menulis kode.

### 1.1 Persyaratan Sistem (Windows 64-bit)

Karena aplikasi dikompilasi secara native untuk arsitektur **`x86_64-win64`**, perangkat lunak hanya dapat berjalan pada sistem operasi Windows 64-bit. Tabel berikut merangkum kebutuhan minimum dan yang disarankan (angka RAM dan ruang disk merupakan perkiraan umum agar editor, evaluasi terisolasi, dan layanan terkait berjalan nyaman):

| Komponen | Kebutuhan Minimum | Rekomendasi | 
| ----- | ----- | ----- | 
| **Sistem Operasi** | Windows 10 (64-bit) | Windows 10 atau Windows 11 (64-bit) terbaru | 
| **Arsitektur CPU** | x86_64 (64-bit) | Prosesor multi-core 64-bit | 
| **Memori (RAM)** | \~2 GB (tanpa LLM lokal) | 4 GB–8 GB (16 GB+ bila menjalankan model AI lokal seperti Ollama atau LM Studio) | 
| **Ruang Penyimpanan** | \~100 MB untuk aplikasi & data latihan | 500 MB+ (ruang ekstra diperlukan untuk instalasi Python dan model AI lokal) | 
| **Runtime Python** | Python 3.x (64-bit) | Python 3.10 ke atas (64-bit) dari `python.org` atau distribusi standar | 
| **Koneksi Internet** | Tidak wajib (bekerja penuh secara luring) | Diperlukan hanya bila memakai provider AI *cloud* (Google Gemini / OpenAI) | 
| **Perangkat Audio** | Opsional | Kartu suara/speaker aktif untuk efek suara BASS 64-bit | 
| **Resolusi Layar** | `960 × 560` piksel (batas minimum jendela) | `1280 × 720` atau lebih besar (tata letak 4 panel paling lega pada `1366 × 768` ke atas) | 

> **Catatan:** Pustaka HTTPS bawaan Windows (`winhttp.dll`) sudah tersedia secara standar di sistem operasi, sehingga Anda biasanya tidak perlu memasang OpenSSL terpisah untuk fitur Asisten AI.

### 1.2 Struktur Folder Aplikasi & Mode Portabel

Aplikasi tidak memerlukan proses instalasi *registry* yang rumit—Anda cukup mengekstrak paket aplikasi ke folder pilihan Anda (misalnya `C:\Apps\PyTrainerIDE\` atau `D:\BelajarPython\`). Hindari menempatkannya di folder yang terkunci izin tulis seperti `C:\Program Files\` apabila Anda berencana menggunakan **mode portabel**.

Berikut susunan folder dan berkas runtime standar yang digunakan aplikasi (diukur relatif terhadap lokasi berkas `.exe`):

```
<Folder Aplikasi>\
├── PyTrainerIDE.exe (atau PyCurso.exe)   # Biner utama 64-bit
├── sqlite3.dll                           # Pustaka basis data SQLite3 (64-bit)
├── bass.dll                              # Opsional — mesin efek suara BASS (64-bit)
├── portable.mode                         # Opsional — penanda aktifkan mode portabel
├── data\
│   ├── curriculum.db                     # Basis data kurikulum & kasus uji
│   └── progress.db                       # Muncul otomatis di sini jika mode portabel aktif
├── tools\
│   └── pytrainer_harness.py              # Skrip test harness untuk Auto-Grading 2 tahap
└── assets\
    └── audio\                            # Berkas efek suara (click, run, pass, fail, notify)

```

*(Aplikasi juga mengenali struktur pengembangan apabila subfolder `data\`, `tools\`, dan `assets\` berada satu tingkat di atas folder `bin\` tempat berkas `.exe` disimpan.)*

#### Mode Penyimpanan Standar vs Mode Portabel

Aplikasi menjaga **satu instance aktif** pada satu waktu (*single-instance*) agar berkas basis data SQLite3 dan konfigurasi tidak saling mengunci. Apabila Anda membuka aplikasi kedua kalinya, jendela yang sudah berjalan akan dibawa kembali ke depan.

Lokasi penyimpanan data pengguna (`progress.db` berisi riwayat percobaan, draf kode, dan progres) ditentukan secara otomatis:

* **Mode Standar (Default):** Jika berkas `portable.mode` tidak ada di sebelah berkas `.exe`, data pengguna disimpan di `%APPDATA%\PyTrainerIDE\progress.db`. Mode ini cocok untuk penggunaan jangka panjang di satu komputer agar progres tetap aman saat Anda memperbarui berkas aplikasi.

* **Mode Portabel:** Buat satu berkas kosong bernama **`portable.mode`** tepat di samping berkas `.exe`. Saat aplikasi dijalankan, data pengguna akan diarahkan ke subfolder **`data\progress.db`** di dalam folder aplikasi itu sendiri. Mode ini ideal untuk dijalankan dari *flash drive* USB atau dibagikan di komputer laboratorium.

> **Catatan tentang `bass.dll`:** Jika berkas `bass.dll` tidak tersedia atau perangkat audio sedang tidak aktif, aplikasi tetap berjalan normal tanpa memunculkan kotak error sistem—hanya efek suara antarmuka yang dinonaktifkan.

### 1.3 Deteksi & Konfigurasi Interpreter Python 64-bit

Pada bagian tengah bawah bilah status, aplikasi langsung menampilkan kondisi interpreter Python Anda. Apabila belum ditemukan atau belum dikonfigurasi, indikator akan berbunyi **`Python: Not found`** — dalam kondisi ini, tombol eksekusi dan verifikasi belum dapat menjalankan skrip Python hingga path `python.exe` ditetapkan.

#### Cara 1 — Deteksi Otomatis

1. Buka menu **Tools → Deteksi Interpreter Python...** pada bilah menu atas.

2. Aplikasi akan memindai instalasi Python 3 di sistem (dengan prioritas 64-bit) dan menampilkan dialog hasil berupa versi Python, arsitektur (`64-bit` atau `32-bit`), serta lokasi `python.exe`.

3. Jika ditemukan, path langsung disimpan ke konfigurasi dan indikator bilah status berubah dari `Python: Not found` menjadi versi Python yang aktif (misalnya `Python 3.12.x (64-bit)`).

#### Cara 2 — Pemilihan Manual melalui Pengaturan

Gunakan langkah ini bila Anda memakai *virtual environment* (`venv`), Conda, atau instalasi portabel khusus yang tidak terdeteksi otomatis:

1. Klik tombol **`Settings`** di sisi kanan toolbar atas (atau melalui menu **Tools → Pengaturan...**).

2. Pilih tab **`Python & Evaluasi`**.

3. Pada kotak **Interpreter Python (64-bit)**:

   * Klik **`Deteksi`** untuk mengisi daftar dropdown **Instalasi Terdeteksi** lalu pilih salah satu versi yang sesuai.

   * Atau klik **`Cari...`** untuk menelusuri langsung lokasi berkas `python.exe`.

4. Periksa baris **Status** tepat di bawah dropdown:

   * Teks hijau (`Valid`, `64-bit`) menandakan interpreter siap digunakan secara optimal.

   * Teks kuning (`32-bit`) menandakan interpreter valid, tetapi bukan 64-bit.

   * Teks merah menandakan path tidak ditemukan atau bukan interpreter Python 3 yang sah.

5. Pastikan opsi **`Paksa mode UTF-8 (-X utf8)`** dan **`Output konsol real-time tanpa buffer (-u)`** tetap dicentang agar karakter Unicode (termasuk Bahasa Indonesia dan simbol) tampil rapi dan keluaran `print()` muncul seketika.

6. Klik **`Terapkan`** lalu **`OK`**.

### 1.4 Mengenal Tata Letak Antarmuka Utama

Tampilan utama dirancang bergaya IDE klasik yang terang dan lapang dengan **bilah menu**, **toolbar aksi cepat**, **4 panel utama yang dapat diubah ukurannya**, dan **bilah status** di bagian bawah.

#### A. Bilah Menu & Toolbar Atas

Bilah menu di baris paling atas berisi 7 kelompok perintah utama: **`Berkas`**, **`Sunting`**, **`Jalankan`**, **`Tampilan`**, **`AI`**, **`Tools`**, dan **`Bantuan`**. Di bawahnya terdapat **toolbar** dengan tombol akses cepat yang terbagi ke dua sisi:

* **Sisi Kiri — Berkas & Navigasi Latihan:**

  * `New`, `Open`, `Save` untuk membuat berkas Python baru, membuka berkas `.py`, dan menyimpan perubahan/draf.

  * `▶ Run` (`F5`) untuk menjalankan skrip secara interaktif di konsol, `✓ Verify` (`F6`) untuk menjalankan evaluasi otomatis (*auto-grading*), `↻ Trace` untuk pelacakan eksekusi, dan `■ Stop` (`Shift + F5`) untuk menghentikan proses aktif.

  * `◀ Previous` dan `Next ▶` untuk berpindah cepat ke latihan sebelumnya atau berikutnya di dalam kurikulum.

* **Sisi Kanan — Alat Utama:**

  * **`Kurikulum`** (ikon pensil) untuk membuka jendela *Editor Kurikulum (Manual & Generator AI)*.

  * **`AI Panel`** (`F8`) untuk menyembunyikan atau menampilkan panel Asisten AI di sebelah kanan.

  * **`Settings`** untuk membuka dialog Pengaturan aplikasi.

#### B. Empat Panel Utama

| Posisi Panel | Nama / Tab Utama | Komponen Penting & Fungsi | 
| ----- | ----- | ----- | 
| **Kiri** | **Panel Navigasi** (`Tahapan Pelatihan`, `Files`) | Menampilkan dropdown pemilih kurikulum (`Dasar Pemrograman Python 3`), tombol edit/buat kurikulum dan tombol segarkan (`↻`), kotak pencarian materi (`Search lessons or exercises...`), pohon bab/latihan dengan penanda progres seperti `Bab 1: Pengenalan & Output Dasar (0/2)` dan gembok prasyarat (`⊘`), serta bilah **`Progress: 0/6 (0%)`** di dasar panel. Latihan bertanda *Bonus* berada di daftar pohon tetapi tidak menambah penyebut wajib `0/6`. Tab `Files` digunakan untuk membuka folder proyek bebas dan mengelola berkas `.py`. | 
| **Tengah Atas** | **Ruang Kerja Editor & Instruksi** | Terbagi menjadi dua bagian: kotak **Instruksi Latihan** (judul materi seperti `Sapaan Interaktif (input)`, lencana status seperti `IN PROGRESS`, tombol `Hint (0/3)`, `Reset Code`, `Solution (Locked)`, serta tombol lipat `▲`) dan tab **Editor Kode** (`SynEdit`) dengan pewarnaan sintaks Python, nomor baris, penanda batas kolom, dan dukungan multi-tab. | 
| **Tengah Bawah** | **Panel Output & Evaluasi** (`Console Output`, `Hasil Evaluasi`, `History`, `Trace`) | Tempat membaca hasil eksekusi dan penilaian. Tab `Console Output` menampilkan tombol `Siap`/`Salin`/`Clear`, area teks keluaran, dan bilah masukan **`Input (stdin):`** (`Kirim Input` dan `EOF`) yang otomatis aktif saat skrip berjalan. Tab `Hasil Evaluasi` menampilkan skor dan detail uji otomatis, `History` menyimpan riwayat percobaan sebelumnya, dan `Trace` menampilkan hasil pelacakan langkah eksekusi. | 
| **Kanan** | **Panel Asisten AI** | Berisi dropdown profil aktif (misalnya `Ollama (Lokal)`), tombol `...` (buka pengaturan AI), tombol `Clear`, kotak centang **`Mode Tutor (Hint)`**, indikator status (`Ready`), serta 5 tombol aksi cepat: `Explain`, `Fix Error`, `Hint Failed Test`, `Problem Variation`, dan `Refactor Code`. Di bawahnya terdapat area riwayat percakapan, kotak tulis pertanyaan (`Ctrl+Enter: Send`), serta tombol `Salin`, `Stop`, dan `Send`. | 

#### C. Bilah Status (Status Bar)

Bagian paling bawah jendela menampilkan 5 kolom informasi ringkas secara real-time:

1. **Kolom 1 (`Ready`):** Pesan status aplikasi atau tahap proses yang sedang berlangsung (misalnya siap, tersimpan, menjalankan skrip, atau memverifikasi).

2. **Kolom 2 (`Python: Not found`):** Informasi versi dan arsitektur interpreter Python aktif, atau peringatan bila belum ditemukan.

3. **Kolom 3 (`Ln 1, Col 1`):** Posisi baris (*Line*) dan kolom (*Column*) kursor teks pada tab editor yang sedang terbuka.

4. **Kolom 4 (`AI: Ollama (Lokal) [Tutor]`):** Nama profil AI aktif beserta modenya (`[Tutor]` untuk bimbingan bertahap atau `[Assist]` untuk bantuan langsung).

5. **Kolom 5 (`UTF-8`):** Pengodean karakter standar yang dipakai editor dan proses Python.

#### D. Mengatur Ukuran & Visibilitas Panel

* **Ubah proporsi panel:** Arahkan kursor ke garis pemisah (*splitter*) tipis di antara panel kiri–tengah, tengah–kanan, editor–output, maupun di atas kotak input AI, lalu seret sesuai kenyamanan layar Anda.

* **Sembunyikan/tampilkan panel:** Gunakan menu **Tampilan** untuk menyalakan atau mematikan **Panel Navigasi** (`F7`), **Panel Output & Hasil Uji**, **Panel Asisten AI** (`F8`), serta **Panel Instruksi Latihan**.

## Bab 2 — Menjelajahi Kurikulum & Mengelola Proyek Berkas

Panel kiri pada antarmuka utama berfungsi sebagai pusat navigasi yang membagi alur kerja Anda ke dalam dua mode: belajar terarah melalui tab **`Tahapan Pelatihan`** (pada beberapa konfigurasi bahasa tertulis **`Kurikulum`**) dan bekerja dengan berkas proyek bebas melalui tab **`Files`** (atau **`File`**). Jika panel ini sedang tersembunyi, tampilkan kembali lewat menu **Tampilan → Panel Navigasi** atau tekan **`F7`**.

### 2.1 Memilih & Memuat Ulang Kurikulum

Bagian atas tab **`Tahapan Pelatihan`** menyediakan deretan kontrol ringkas untuk berpindah paket belajar:

1. **Dropdown Pemilih Kurikulum:** Klik daftar pilihan yang secara bawaan menampilkan **`Dasar Pemrograman Python 3`** untuk melihat seluruh kurikulum yang tersimpan di `curriculum.db`. Memilih kurikulum lain akan langsung memperbarui pohon bab, daftar latihan, dan bilah progres di bawahnya.

2. **Tombol Edit Kurikulum (ikon pensil):** Terletak tepat di samping dropdown untuk membuka jendela *Editor Kurikulum (Manual & Generator AI)* jika Anda ingin menambah bab, mengubah soal, atau membuat kurikulum baru.

3. **Tombol Segarkan (`↻`):** Memuat ulang daftar kurikulum dari basis data. Gunakan tombol ini setelah Anda mengimpor berkas JSON kurikulum atau menyunting materi melalui jendela eksternal tanpa perlu menutup aplikasi.

Kurikulum yang terakhir Anda pilih akan diingat saat aplikasi ditutup dan otomatis dimuat kembali pada sesi berikutnya.

### 2.2 Membaca Struktur Pohon, Indikator Status, & Prasyarat Bab

Daftar materi disusun dalam struktur pohon dua tingkat: **Bab** sebagai simpul induk dan **Latihan** sebagai simpul anak. Setiap judul bab diikuti penghitung progres wajib dengan format `(lulus/wajib)`, misalnya **`Bab 1: Pengenalan & Output Dasar (0/2)`**.

#### Arti Ikon & Warna Status

Setiap simpul latihan menggunakan ikon awalan dan warna teks tertentu agar status belajar langsung terbaca sekilas (simbol bulat terisi bisa tampil sebagai `●` atau titik `•` sesuai dukungan font Windows Anda):

| Ikon | Warna Teks | Status | Makna | 
| ----- | ----- | ----- | ----- | 
| **`✓`** | Hijau | Lulus (*Passed*) | Kode Anda telah lolos seluruh kriteria wajib pada sesi **`✓ Verify`** (`F6`). | 
| **`✗`** | Merah | Gagal (*Failed*) | Percobaan verifikasi terakhir belum lulus atau menemui error/*timeout*. | 
| **`●` / `•`** | Biru | Sedang Dikerjakan (*In Progress*) | Latihan sudah dibuka atau memiliki draf kode tersimpan, tetapi belum dinilai lulus/gagal. | 
| **`○`** | Teks utama (hitam/abu gelap) | Belum Dimulai (*Not Started*) | Latihan sudah terbuka untuk diakses, namun belum pernah dibuka sebelumnya. | 
| **`⊘`** | Abu-abu redup | Terkunci (*Locked*) | Bab atau latihan masih dikunci karena prasyarat bab sebelumnya belum selesai. | 

Latihan yang sedang terbuka di tab editor aktif juga ditampilkan dengan teks **tebal** (*bold*) di dalam pohon navigasi agar posisinya mudah dikenali.

#### Membuka Latihan & Mengenal Prasyarat Bab

* **Klik ganda** (atau sorot lalu tekan **`Enter`**) pada baris **bab** untuk membuka atau melipat daftar latihan di dalamnya.

* **Klik ganda** (atau tekan **`Enter`**) pada baris **latihan** yang sudah terbuka untuk memuat instruksi dan draf kode terakhir Anda ke editor tengah.

* Jika Anda mencoba membuka latihan bertanda **`⊘`**, aplikasi memutar nada peringatan dan menampilkan pesan bahwa Anda perlu menyelesaikan latihan wajib pada bab prasyarat terlebih dahulu.

Pada kurikulum bawaan **`Dasar Pemrograman Python 3`**, kebijakan akses awalnya diatur ke **`Berjenjang (Prasyarat Bab)`**. Karena itu, saat baru mulai, **Bab 1** terbuka sedangkan **Bab 2** dan **Bab 3** masih terkunci (`⊘`) hingga seluruh latihan wajib di bab sebelumnya lulus.

> **Ingin melompat bebas ke bab mana saja?** Pengajar atau pelajar yang ingin mengulang topik tertentu dapat mengubah aturan ini melalui **Tools → Pengaturan...** → tab **`Umum`** → **`Kebijakan Akses Materi`**. Ganti dari *Ikuti Bawaan Kurikulum* menjadi **`Bebas (Semua Bab Terbuka)`**, klik **`OK`**, lalu tekan **`↻`** bila perlu untuk membuka seluruh gembok prasyarat.

#### Menghitung Progres & Navigasi Cepat

Di dasar panel kiri terdapat bilah progres, misalnya **`Progress: 0/6 (0%)`**. Perlu diperhatikan bahwa **latihan bonus/opsional tidak ikut menambah angka pembagi wajib**. Sebagai contoh, kurikulum bawaan memiliki 7 latihan (`2` di Bab 1, `2` di Bab 2, dan `3` di Bab 3), tetapi karena **`Bonus: Filter Angka Genap (List)`** bersifat opsional, target wajib yang dihitung pada bilah progres adalah **`6`** latihan.

Untuk berpindah antarlatihan secara berurutan tanpa harus kembali ke pohon kiri, gunakan tombol **`◀ Previous`** dan **`Next ▶`** di toolbar atas.

### 2.3 Mencari Materi & Latihan Secara Instan

Saat jumlah bab atau latihan bertambah banyak, gunakan kotak pencarian tepat di bawah dropdown kurikulum (`Search lessons or exercises...` atau `Cari materi atau latihan...`):

* **Penyaringan *real-time*:** Hasil langsung tersaring setiap kali Anda mengetik, tanpa membedakan huruf besar dan kecil (*case-insensitive*).

* **Cocok pada judul bab:** Jika kata kunci ditemukan di judul bab (misalnya `Variabel`), bab tersebut beserta seluruh latihan di dalamnya tetap ditampilkan.

* **Cocok pada judul latihan:** Jika kata kunci hanya ada di judul latihan (misalnya `Celsius` atau `Bonus`), hanya bab induk dan latihan yang cocok saja yang ditampilkan, lalu cabangnya otomatis mengembang agar mudah diklik.

* **Mengembalikan tampilan penuh:** Hapus seluruh teks di kotak pencarian untuk menampilkan kembali seluruh struktur kurikulum.

### 2.4 Mengelola Folder Proyek & Berkas `.py` Bebas pada Tab `File`

Di luar latihan kurikulum, Anda dapat menggunakan tab **`Files`** (atau **`File`**) untuk bekerja dengan skrip Python mandiri, tugas sekolah, atau eksperimen proyek kecil.

#### Membuka Folder Proyek

1. Klik tab **`Files`** pada panel kiri (atau langsung tekan **`Ctrl + Shift + O`** / menu **Berkas → Buka Folder Proyek...**).

2. Klik **`Buka Folder...`**, pilih direktori proyek Python Anda, lalu tekan konfirmasi folder.

3. Path lengkap folder akan ditampilkan di kotak alamat *read-only* di atas pohon berkas (arahkan kursor ke kotak tersebut untuk melihat path lengkap dalam *tooltip*), dan folder proyek ini akan diingat kembali saat aplikasi dibuka di sesi berikutnya.

Di dalam pohon berkas:

* Nama **folder** selalu dikelompokkan di atas berkas dan ditulis di dalam tanda kurung siku, misalnya **`[latihan_saya]`**, diurutkan secara alfabetis tanpa membedakan huruf besar/kecil.

* Subfolder dimuat secara ***lazy loading*** (isinya baru dibaca saat tanda `[+]` Anda buka), sehingga aplikasi tetap ringan meski folder induk berisi banyak direktori.

* Folder **`__pycache__`** dan **`.git`** disembuyikan secara otomatis agar daftar berkas tetap bersih.

#### Membuat Berkas Python Baru

1. Pastikan folder proyek sudah terbuka, lalu klik sorot pada folder tujuan (atau salah satu berkas di dalamnya; jika tidak memilih apa pun, berkas dibuat di folder akar proyek).

2. Klik **`+ File Baru`**. *(Jika belum ada folder proyek yang dibuka, aplikasi akan meminta Anda memilih folder terlebih dahulu.)*

3. Ketik nama berkas yang diinginkan (nama bawaan **`latihan_baru.py`**). Bila Anda tidak menuliskan ekstensi, aplikasi otomatis menambahkan **`.py`**.

4. Tekan **OK**. Berkas baru langsung dibuat, pohon disegarkan, dan berkas tersebut otomatis terbuka di tab editor. Aplikasi akan menolak pembuatan apabila sudah ada berkas bernama sama di folder tujuan agar file lama tidak tertimpa.

#### Aksi Berkas & Menu Klik Kanan

Anda dapat mengelola isi folder langsung dari pohon berkas menggunakan klik ganda, pintasan keyboard, atau **klik kanan** (menu konteks):

| Perintah Menu | Pintasan / Aksi | Fungsi & Catatan Perilaku | 
| ----- | ----- | ----- | 
| **`Buka di Editor`** | Klik ganda / **`Enter`** | Membuka berkas pada tab editor (atau memfokuskan tab jika sudah terbuka). Klik ganda pada folder akan membuka/menutup cabangnya. | 
| **`File Python Baru...`** | Tombol **`+ File Baru`** | Membuat berkas `.py` baru di folder yang sedang disorot atau folder induk berkas yang dipilih. | 
| **`Ubah Nama...`** | **`F2`** | Mengganti nama berkas atau subfolder (nonaktif pada folder akar proyek). Jika berkas sedang terbuka di editor, nama dan path tab ikut diperbarui secara otomatis. | 
| **`Hapus`** | **`Delete`** | Menghapus berkas atau subfolder secara permanen beserta isinya setelah dialog konfirmasi (nonaktif pada folder akar proyek). Bila berkas sedang terbuka di editor, path berkas dilepas dan tab ditandai **`*`** (*modified*) agar kode yang sedang Anda lihat di layar tidak langsung lenyap. | 
| **`Buka di Explorer`** | — | Membuka **Windows Explorer** dan langsung menyorot lokasi berkas atau folder terpilih. | 

*(Klik tombol **`↻`** di sebelah kanan tombol `+ File Baru` kapan saja untuk menyegarkan pohon jika Anda menambahkan atau memodifikasi berkas langsung dari luar aplikasi.)*

#### Perbedaan Tab Berkas Bebas & Tab Latihan Kurikulum

Saat Anda membuka berkas `.py` dari tab **`Files`** (atau lewat tombol **`New`** / **`Open`**), editor berjalan dalam mode **berkas bebas**:

* Anda dapat menyunting, menyimpan ke disk (**`Ctrl + S`** / **`Ctrl + Shift + S`**), dan menjalankannya secara interaktif di konsol (**`F5`** / **`▶ Run`**).

* Panel **Instruksi Latihan** otomatis disembunyikan agar ruang mengetik kode lebih lega.

* Tombol **`✓ Verify`** (**`F6`**) dinonaktifkan karena evaluasi otomatis membutuhkan definisi kasus uji dari sebuah unit latihan kurikulum.

## Bab 3 — Menulis Kode & Menjalankan Skrip Interaktif

Setelah membuka unit latihan dari tab **`Tahapan Pelatihan`** atau berkas `.py` bebas dari tab **`Files`**, seluruh aktivitas menulis, mencari, dan menguji skrip berlangsung di panel tengah: **Panel Instruksi Latihan**, **Editor `SynEdit` multi-tab**, dan **Panel Output** (`Console Output`). Bab ini mengulas cara memanfaatkan ketiga komponen tersebut secara efisien—termasuk saat menangani program berbasis `input()` maupun melacak *traceback* error.

*(Catatan label antarmuka: sebagian nama tombol dan tab pada bab ini menampilkan versi Bahasa Inggris dan Bahasa Indonesia secara berdampingan, misalnya `Clear` / `Bersihkan`, mengikuti pengaturan bahasa aplikasi dan tampilan aktif.)*

### 3.1 Memahami Panel Instruksi Latihan

Panel instruksi muncul di bagian atas editor khusus ketika Anda membuka tab **unit latihan kurikulum**, dan otomatis tersembunyi saat Anda membuka berkas `.py` bebas atau tab solusi. Jika panel ini tidak terlihat saat membuka latihan, periksa menu **Tampilan → Panel Instruksi Latihan**. Anda juga dapat menyeret garis pemisah (*splitter*) tepat di bawah panel untuk menyesuaikan tinggi area soal.

Pada contoh latihan **`Sapaan Interaktif (input)`**, baris kepala panel menampilkan judul latihan, lencana status (`IN PROGRESS` / `PROSES`, `BARU`, `GAGAL (skor/100)`, atau `LULUS (skor/100)`), serta empat tombol kendali:

| Tombol | Fungsi & Perilaku | 
| ----- | ----- | 
| **`Hint (0/3)` / `Petunjuk (0/3)`** | Membuka petunjuk bertahap dari level 1 hingga level 3. Setiap kali diklik, petunjuk baru ditambahkan di bagian bawah teks instruksi di bawah penanda `--- Petunjuk Terbuka ---`, panel otomatis dibentangkan jika sedang dilipat, lalu tampilan digulir ke bawah. | 
| **`Reset Code` / `Reset Kode`** | Mengembalikan isi editor ke kode awal latihan (*starter code*) setelah dialog konfirmasi, sekaligus memperbarui draf tersimpan di basis data. Gunakan tombol ini bila kode Anda sudah terlalu berantakan dan ingin memulai ulang dengan bersih. | 
| **`Solution (Locked)` / `Lihat Solusi`** | Membuka kode solusi referensi dalam tab terpisah yang bersifat *read-only*. Sebelum terbuka, tombol ini menampilkan pesan sisa percobaan verifikasi yang dibutuhkan (solusi umumnya terbuka setelah latihan lulus atau jumlah percobaan memenuhi batas yang ditetapkan pada materi). | 
| **`▲` / `▼`** | Melipat atau membentangkan area teks instruksi (tinggi saat terlipat sekitar `32` piksel) agar ruang mengetik kode menjadi lebih luas tanpa kehilangan akses ke tombol petunjuk dan reset. | 

> **Tips membaca instruksi soal:** Perhatikan aturan format keluaran yang diminta. Pada **`Sapaan Interaktif (input)`**, misalnya, soal mengingatkan agar Anda tidak menulis teks prompt di dalam `input()` supaya keluaran konsol tetap bersih dan persis cocok saat diuji otomatis.

### 3.2 Menulis Kode di Editor `SynEdit` Multi-Tab

Area editor di tengah menggunakan komponen **`SynEdit`** dengan dukungan banyak tab sekaligus. Aplikasi membedakan tiga jenis tab:

| Jenis Tab | Penanda Judul | Keterangan | 
| ----- | ----- | ----- | 
| **Latihan Kurikulum** | Judul latihan (mis. `Sapaan Interaktif (input)`) | Terhubung ke panel instruksi dan evaluasi otomatis. Perubahan kode disimpan sebagai draf di `progress.db`. | 
| **Berkas Bebas** | Nama berkas (`.py`) atau `untitled_1.py` | Untuk proyek dan skrip mandiri. Menyimpan langsung ke berkas disk dengan pengodean **UTF-8 tanpa BOM**. | 
| **Solusi Referensi** | Diawali `[Solusi] <judul>` | Bersifat *read-only* sehingga kode contoh dapat dipelajari atau disalin tanpa risiko terubah secara tidak sengaja. | 

#### Pewarnaan Sintaks & Bantu Tulis Otomatis

Editor menggunakan tema terang konservatif (*Light Theme*) yang menyoroti elemen Python secara jelas: **komentar** berwarna hijau miring, **kata kunci** (`def`, `if`, `for`, `return`, dsb.) biru tebal, **fungsi bawaan** biru tua, **atribut sistem/dunder** ungu, **string** merah marun, **docstring** hijau gelap miring, serta **angka** hijau toska.

Secara bawaan, editor juga menyediakan:

* **Gutter kiri:** nomor baris dan penanda pelipatan blok kode (*code folding*) yang keduanya dapat dinyalakan atau dimatikan lewat **Tools → Pengaturan...** → tab **`Editor`**.

* **Garis batas kolom 88:** garis vertikal tipis sebagai panduan panjang baris kode yang rapi.

* **Bantuan indentasi:** *auto-indent* saat menekan **`Enter`**, *smart tabs*, konversi tombol `Tab` menjadi **4 spasi** (dapat diubah di Pengaturan antara 2–8 spasi), serta penyorot pasangan tanda kurung `() [] {}`.

* **Penyorotan baris aktif & posisi kursor:** baris tempat kursor berada diberi latar lembut, sementara posisi `Ln` (baris) dan `Col` (kolom) diperbarui langsung pada bilah status bawah.

#### Manajemen Tab & Penyimpanan Otomatis

* **Indikator perubahan:** Tanda bintang **`*`** di depan judul tab (misalnya `*latihan_baru.py`) menandakan ada perubahan yang belum disimpan.

* **Menutup tab:** Klik tombol **`×`** pada tab, klik tengah (*middle-click*) judul tab, tekan **`Ctrl + W`**, atau **klik kanan** judul tab untuk membuka menu **`Simpan`**, **`Tutup Tab`**, **`Tutup Tab Lainnya`**, dan **`Tutup Semua Tab`**.

* **Simpan otomatis draf latihan:** Aplikasi menjalankan pewaktu simpan otomatis setiap **30 detik** untuk draf latihan yang sedang aktif, serta otomatis menyimpan draf ketika tab latihan ditutup tanpa mengganggu dengan dialog konfirmasi. Untuk **berkas bebas** yang sudah diubah, dialog konfirmasi *Ya/Tidak/Batal* tetap ditampilkan saat tab ditutup.

* **Ekspor salinan latihan (`Save As`):** Menekan **`Ctrl + Shift + S`** pada tab latihan memungkinkan Anda mengekspor salinan kode latihan tersebut menjadi berkas `.py` biasa di folder pilihan Anda.

#### Pintasan Pengeditan Dasar

| Pintasan | Perintah | Fungsi | 
| ----- | ----- | ----- | 
| **`Ctrl + N`** / **`Ctrl + O`** | Baru / Buka Berkas | Membuat tab `untitled_*.py` baru atau membuka berkas `.py` dari disk. | 
| **`Ctrl + S`** / **`Ctrl + Shift + S`** | Simpan / Simpan Sebagai | Menyimpan draf latihan/berkas aktif atau menyimpan sebagai berkas baru. | 
| **`Ctrl + W`** | Tutup Tab Aktif | Menutup tab yang sedang dipilih. | 
| **`Ctrl + Z`** / **`Ctrl + Y`** | Urungkan / Ulangi | Membatalkan (*undo*) atau mengulang (*redo*) perubahan teks. | 
| **`Ctrl + X`**, **`C`**, **`V`**, **`A`** | Potong, Salin, Tempel, Pilih Semua | Operasi papan klip standar pada editor aktif. | 
| **`Ctrl + F`** / **`Ctrl + H`** | Cari / Ganti | Membuka bilah pencarian & penggantian teks di atas tab editor. | 

### 3.3 Menggunakan Fitur Cari & Ganti

Tekan **`Ctrl + F`** (atau menu **Sunting → Cari...**) untuk membuka bilah pencarian tepat di atas deretan tab editor. Jika Anda sedang memblok satu baris teks sebelum menekan **`Ctrl + F`**, teks tersebut otomatis diisikan ke kotak **`Cari:`**. Untuk langsung menuju kolom penggantian, tekan **`Ctrl + H`** (menu **Sunting → Ganti...**).

* **Navigasi hasil (`↑` / `↓`):** Tekan **`Enter`** (atau tombol **`↓`**) di kotak **`Cari:`** untuk menuju kecocokan berikutnya, dan **`Shift + Enter`** (atau tombol **`↑`**) untuk kecocokan sebelumnya. Saat mencapai akhir atau awal dokumen, pencarian otomatis berputar (*wrap-around*); jika kata tetap tidak ditemukan, aplikasi memutar suara gagal singkat.

* **Huruf Besar/Kecil:** Centang kotak **`Huruf Besar/Kecil`** jika Anda ingin membedakan kapitalsasi (misalnya membedakan variabel `Total` dan `total`).

* **Mengganti teks (`Ganti` / `Semua`):** Isi kotak **`Ganti dengan...`**, lalu tekan **`Enter`** atau klik **`Ganti`** untuk mengganti satu kemunculan saja, atau klik **`Semua`** untuk mengganti seluruh kemunculan di dokumen aktif sekaligus. Pada tab solusi *read-only*, aksi penggantian tidak mengubah isi teks.

* **Menutup bilah:** Klik tombol **`×`** di ujung kanan bilah atau tekan **`Esc`** (baik dari kotak Cari, kotak Ganti, maupun langsung dari area editor) untuk menutup bilah dan mengembalikan fokus mengetik ke kode.

### 3.4 Menjalankan Skrip Interaktif di Tab `Console Output`

Untuk mencoba kode tanpa menjalankan penilaian otomatis, klik tombol **`▶ Run`** (atau **`▶ Jalankan`**) di toolbar atas, tekan **`F5`**, atau pilih menu **Jalankan → Jalankan Kode (Konsol)**.

Saat Anda menekan **`F5`**:

1. Aplikasi memastikan interpreter Python 3 valid tersedia. Jika belum terdeteksi, aplikasi menawarkan membuka tab **`Python & Evaluasi`** di Pengaturan.

2. Jika opsi *Simpan otomatis sebelum menjalankan kode* aktif di tab **`Umum`** Pengaturan, draf latihan atau berkas `.py` yang sudah punya lokasi di disk akan disimpan terlebih dahulu.

3. **Untuk berkas `.py` yang sudah tersimpan**, Python langsung menjalankan berkas tersebut dari folder induknya. **Untuk tab latihan atau tab `untitled_*.py`**, kode ditulis sementara ke berkas `pytrainer_run_<token>.py` (UTF-8 tanpa BOM) dan dijalankan dengan direktori kerja folder proyek aktif (jika terbuka) atau folder temporer; berkas sementara otomatis dihapus saat proses berakhir.

4. Proses dijalankan dengan mode UTF-8 (`-X utf8`) serta output tanpa buffer (`-u`) bila diaktifkan di Pengaturan, dan dibatasi oleh **Windows Job Object** (batas memori dan jumlah proses aktif).

5. Tab **`Console Output`** otomatis dibuka di panel bawah, diawali baris ringkas seperti `>>> python.exe "nama_skrip.py"`.

*(Di sebelah tombol `▶ Run` juga tersedia tombol **`↻ Trace`** dan tab **`Trace`** untuk keperluan pelacakan eksekusi pada antarmuka utama.)*

#### Menggunakan Kontrol Konsol & Batas Buffer

Pada baris atas tab **`Console Output`** terdapat tiga elemen utama:

* **Indikator status (`Siap`):** Menampilkan status terkini proses (`Menjalankan skrip Python...`, `Selesai (xx ms)` berwarna hijau, `Exit code N (xx ms)` berwarna merah, atau `Dibatalkan`).

* **`Salin`:** Menyalin seluruh isi teks konsol ke papan klip (*clipboard*).

* **`Clear` / `Bersihkan`:** Mengosongkan tampilan konsol serta menghapus catatan error terakhir yang disimpan untuk konteks AI.

Untuk mencegah jendela membeku akibat *infinite loop* yang terus mencetak teks, keluaran konsol dibatasi kapasitas buffernya (nilai standar dapat disesuaikan antara `32`–`8192 KB` melalui **Tools → Pengaturan...** → tab **`Python & Evaluasi`** → **`Batas Buffer Konsol (KB)`**). Jika batas terlampaui, konsol menambahkan pesan `[Output konsol dipotong karena melebihi batas buffer.]`.

#### Menangani Masukan `input()` dan Sinyal `EOF`

Bilah **`Input (stdin):`**, tombol **`Kirim Input`**, dan tombol **`EOF`** di bagian bawah tab **`Console Output`** akan **aktif otomatis selama skrip sedang berjalan**, lalu kembali nonaktif dan bersih setelah skrip selesai atau dihentikan.

Sebagai contoh praktis, perbaiki baris ke-3 pada latihan **`Sapaan Interaktif (input)`** dari `print nama` menjadi kode Python 3 yang valid:

```
nama = input()
# Tampilkan sapaan di bawah ini
print(f"Halo, {nama}!")

```

Langkah mengujinya secara interaktif:

1. Tekan **`F5`** (`▶ Run`). Status konsol berubah menjadi berjalan dan kotak **`Input (stdin):`** aktif.

2. Klik kotak **`Input (stdin):`**, ketik **`Budi`**, lalu tekan **`Enter`** (atau klik **`Kirim Input`**).

3. Teks `Budi` akan ditampilkan kembali di konsol, lalu Python memproses dan mencetak **`Halo, Budi!`**, diikuti baris penutup `--- Selesai (exit code 0, ... ms) ---`.

**Kapan menggunakan tombol `EOF` (`Ctrl + Z`)?**

Sebagian program Python tidak hanya memanggil `input()` satu kali, melainkan membaca banyak baris hingga akhir aliran data (*End-of-File*), misalnya:

```
import sys

data = sys.stdin.read()
print("Jumlah karakter:", len(data))

```

Untuk kasus seperti ini: ketik baris-baris masukan Anda satu per satu (tekan **`Enter`** tiap baris), lalu klik tombol **`EOF`** atau tekan **`Ctrl + Z`** saat kursor berada di kotak **`Input (stdin):`**. Konsol menampilkan penanda `[EOF]` dan aliran masukan ditutup sehingga skrip Python dapat menyelesaikan eksekusinya.

#### Menghentikan Skrip yang Berjalan Lama

Jika skrip tampak berhenti menunggu masukan yang tidak disengaja atau terjebak dalam perulangan tanpa akhir (*infinite loop*), hentikan segera dengan mengklik tombol **`■ Stop`** pada toolbar, menekan **`Shift + F5`**, atau menekan **`Esc`** saat fokus berada di jendela utama.

### 3.5 Membaca Traceback Error & Lompat Cepat ke Baris Kode

Saat kode mengandung kesalahan sintaks atau *runtime*, Python mencetak pesan *traceback* di tab **`Console Output`** dan status proses berubah menjadi merah (`Exit code ...`).

Sebagai contoh nyata, apabila kode awal pada latihan **`Sapaan Interaktif (input)`** langsung dijalankan tanpa memperbaiki baris ke-3 **`print nama`**, Python 3 menampilkan error sintaks serupa berikut:

```
  File "C:\Users\...\Temp\pytrainer_run_a1b2c3d4e5f6.py", line 3
    print nama
    ^^^^^^^^^^
SyntaxError: Missing parentheses in call to 'print'. Did you mean print(...)?

```

Cara tercepat membacanya adalah **mulai dari baris paling bawah**:

1. **Baris terakhir** menunjukkan **jenis dan penjelasan error** (`SyntaxError`: tanda kurung kurang pada pemanggilan `print`).

2. **Baris berpola `File "...", line N`** menunjukkan **berkas dan nomor baris** tempat Python mendeteksi masalah (`line 3`).

#### Lompat Cepat dengan Klik Ganda (*Double-Click*)

Anda tidak perlu mencari nomor baris secara manual. Cukup **klik ganda baris `File "...", line <angka>`** langsung di dalam tab **`Console Output`**:

* Jika path tersebut mengarah ke skrip temporer sesi **`F5`** (`pytrainer_run_*.py`), kursor editor langsung melompat ke baris error pada tab latihan/draf aktif Anda (dengan sedikit ruang konteks baris di atasnya).

* Jika path mengarah ke berkas `.py` nyata di disk (misalnya modul lain yang Anda impor), aplikasi membuka berkas tersebut di editor lalu mengarahkan kursor tepat ke nomor baris yang disebutkan.

#### Panduan Cepat 4 Error Paling Umum bagi Pemula

| Jenis Error | Penyebab Umum | Hal Pertama yang Perlu Diperiksa | 
| ----- | ----- | ----- | 
| **`SyntaxError`** | Penulisan aturan Python keliru (tanda kurung, tanda kutip, atau titik dua `:` hilang; mis. `print nama`). | Periksa baris yang ditunjuk dan satu baris tepat di atasnya. | 
| **`IndentationError`** | Spasi/tab di awal baris tidak sejajar dalam blok `if`, `for`, atau `def`. | Pastikan lebar indentasi konsisten (default 4 spasi). | 
| **`NameError`** | Memanggil nama variabel atau fungsi yang salah ketik atau belum pernah dibuat. | Cek ejaan huruf besar/kecil dan urutan definisi variabel. | 
| **`ValueError` / `EOFError`** | Format data input tidak sesuai (mis. `int("abc")`) atau `input()` dipanggil saat aliran `stdin` sudah ditutup. | Periksa masukan yang Anda kirim melalui bilah **`Input (stdin):`**. | 

*(Catatan: teks error `stderr` terakhir—hingga batas awal sekitar `8 KB`—juga diingat otomatis oleh panel output, sehingga nanti dapat dikirim dengan satu klik menggunakan tombol **`Fix Error`** pada panel Asisten AI.)*

## Bab 4 — Evaluasi Otomatis (Auto-Grading), Petunjuk, & Riwayat

Setelah kode Python berjalan sesuai dugaan pada tab **`Console Output`**, tahap berikutnya adalah membuktikan bahwa solusi Anda memenuhi seluruh persyaratan soal—termasuk kasus tepi (*edge case*)—melalui sistem **Evaluasi Otomatis (*Auto-Grading*)**. Bab ini membahas alur verifikasi dua tahap yang terisolasi, cara membaca hasil uji dan skor, perlindungan kasus uji tersembunyi (*hidden test*), pemanfaatan petunjuk bertahap dan solusi referensi, serta peninjauan riwayat percobaan.

*(Catatan label antarmuka: bergantung pada bahasa aktif, tab **`Hasil Uji`** dapat tampil sebagai **`Hasil Evaluasi`**, tab **`Riwayat`** sebagai **`History`**, **`Petunjuk (0/3)`** sebagai **`Hint (0/3)`**, dan **`Lihat Solusi`** sebagai **`Solution (Locked)`** atau **`Lihat Solusi`**.)*

### 4.1 Menjalankan Verifikasi (`✓ Verify` / `F6`) & Alur 2 Tahap

Untuk menilai kode pada latihan yang sedang terbuka, klik tombol **`✓ Verify`** (atau **`✓ Verifikasi`**) pada toolbar atas, tekan **`F6`**, atau pilih **Jalankan → Verifikasi Latihan (Auto-Grading)**.

Sebelum proses dimulai, aplikasi memeriksa tiga prasyarat:

1. **Tab aktif berupa unit latihan kurikulum:** Berkas `.py` bebas atau tab `[Solusi]` *read-only* tidak memiliki definisi kasus uji, sehingga tombol verifikasi dinonaktifkan (atau memunculkan pemberitahuan jika dipanggil lewat menu).

2. **Interpreter Python 3 valid:** Bila belum terdeteksi, aplikasi menawarkan membuka tab **`Python & Evaluasi`** pada dialog Pengaturan.

3. **Skrip *test harness* tersedia:** Aplikasi memastikan berkas **`tools\pytrainer_harness.py`** ada di folder runtime atau satu tingkat di atas folder `bin\`. Jika opsi *Simpan otomatis sebelum menjalankan kode* aktif, draf latihan Anda otomatis disimpan ke `progress.db` sebelum penilaian dimulai.

#### Bagaimana Evaluasi 2 Tahap Bekerja?

Saat tombol **`✓ Verify`** ditekan, aplikasi otomatis membuka tab **`Hasil Uji`** / **`Hasil Evaluasi`**, mengatur ulang bilah progres, lalu menjalankan evaluasi di *thread* latar belakang agar antarmuka tetap responsif:

* **Tahap 1 — Pre-Flight (Sintaks & Struktur AST):** Aplikasi memeriksa validitas sintaks Python dan menganalisis struktur kode (*Abstract Syntax Tree*) lebih dulu. Kesalahan penulisan seperti `print nama` pada latihan awal akan langsung terhenti pada tahap ini dengan status **`SYNTAX ERR`**, sehingga tidak membuang waktu menjalankan kasus uji dinamis.

* **Tahap 2 — Eksekusi Terisolasi per Kasus Uji:** Kode Anda dijalankan melalui `pytrainer_harness.py` dalam proses terpisah yang dikurung oleh **Windows Job Object** dan diawasi token verifikasi 128-bit serta *watchdog timeout*. Parameter pengaman bawaannya dapat disesuaikan di **Tools → Pengaturan... → Python & Evaluasi**:

  * **Timeout Uji Default:** `3000 ms` per kasus uji (rentang pengaturan `500–30000 ms`; dapat ditimpa oleh nilai khusus tiap latihan).

  * **Batas Memori Job:** `512 MB` (rentang `64–8192 MB`).

  * **Maksimum Proses Aktif dalam Job:** `4` proses (rentang `1–32`).

Setiap kali satu kasus uji selesai, baris hasilnya langsung muncul atau diperbarui di tabel **`Hasil Uji`** secara bertahap. Bila proses tampak macet atau Anda ingin segera memperbaiki kode, tekan **`■ Stop`** (`Shift + F5` atau `Esc`) untuk membatalkan evaluasi; status akhir akan tercatat sebagai **`DIBATALKAN`**.

### 4.2 Membaca Tab `Hasil Uji` (`Hasil Evaluasi`), Status, & Skor

Tab **`Hasil Uji`** / **`Hasil Evaluasi`** terbagi menjadi tiga area: bilah ringkasan di atas, tabel kasus uji di tengah, dan panel **`Detail Kasus Uji:`** di bawah (dipisahkan garis *splitter* vertikal yang dapat digeser).

#### Bilah Ringkasan & Skor

* **Ringkasan status (kiri):** Menampilkan progres tahap *Pre-Flight* saat berjalan, lalu beralih ke ringkasan hasil akhir seperti `[LULUS] ... (xx ms)` beserta durasi total.

* **Bilah progres (tengah):** Selama verifikasi bergerak mengikuti jumlah kasus uji yang telah selesai; setelah selesai menampilkan skala **`0–100`** sesuai skor akhir.

* **Skor (kanan):** Menampilkan **`Skor: X/100`** berwarna hijau saat lulus, merah saat gagal/error/*timeout*, atau abu-abu saat dibatalkan.

* **Tombol `Minta Hint AI`:** Aktif secara otomatis hanya ketika status akhir percobaan adalah **`GAGAL`**, **`SYNTAX ERR`**, **`RUNTIME ERR`**, atau **`TIMEOUT`**. Mengkliknya membuka panel Asisten AI dan memicu aksi **`Hint Uji Gagal`** menggunakan konteks error yang sudah disanitasi.

#### Kolom Tabel Kasus Uji

| Kolom | Isi & Fungsi | 
| ----- | ----- | 
| **`#`** | Nomor urut kasus uji dalam latihan. | 
| **`Kasus Uji`** | Judul pengujian. Kasus uji tersembunyi diberi penanda akhiran **`[Hidden]`**. | 
| **`Tipe`** | Jenis pemeriksaan kasus uji sesuai rancangan soal (misalnya pemeriksaan struktur AST atau pengujian input/output dan perilaku program). | 
| **`Status`** | Status hasil untuk satu kasus uji tersebut (lihat tabel warna di bawah). | 
| **`Waktu`** | Lama eksekusi kasus uji dalam satuan milidetik (`ms`). | 
| **`Catatan`** | Ringkasan satu baris (`OK` jika lulus, atau cuplikan pesan selisih/petunjuk jika gagal). | 

#### Arti Status & Kode Warna

| Level | Status | Warna Teks | Arti | 
| ----- | ----- | ----- | ----- | 
| **Per Kasus Uji** | **`LULUS`** | Hijau | Keluaran atau pemeriksaan kode memenuhi syarat kasus uji tersebut. | 
| **Per Kasus Uji** | **`GAGAL`** | Merah | Kode berjalan hingga selesai, tetapi hasil aktual belum cocok dengan ekspektasi. | 
| **Per Kasus Uji** | **`ERROR`** | Merah | Terjadi kesalahan sintaks atau *runtime* saat kasus uji dijalankan. | 
| **Per Kasus Uji** | **`TIMEOUT`** | Oranye / Peringatan | Waktu eksekusi melampaui batas milidetik yang ditetapkan (sering dipicu perulangan tanpa akhir atau `input()` berlebihan). | 
| **Per Kasus Uji** | **`DILEWATI`** | Abu-abu | Kasus uji tidak dijalankan (misalnya evaluasi berhenti pada tahap sebelumnya atau dibatalkan). | 
| **Hasil Akhir Percobaan** | **`LULUS`** | Hijau | Seluruh kriteria wajib terpenuhi; status latihan di panel kiri berubah menjadi **`✓`** dan bab lanjutan yang bergantung padanya ikut terbuka. | 
| **Hasil Akhir Percobaan** | **`GAGAL`** | Merah | Setidaknya satu kasus uji tidak memenuhi syarat keluaran/perilaku. | 
| **Hasil Akhir Percobaan** | **`SYNTAX ERR`** | Merah | Kode gagal lolos pemeriksaan sintaks pada tahap *Pre-Flight*. | 
| **Hasil Akhir Percobaan** | **`RUNTIME ERR`** | Merah | Kode mengalami exception saat dieksekusi (mis. `ValueError`, `ZeroDivisionError`, `NameError`). | 
| **Hasil Akhir Percobaan** | **`TIMEOUT`** | Merah | Evaluasi melampaui batas waktu uji. | 
| **Hasil Akhir Percobaan** | **`DIBATALKAN`** | Abu-abu | Proses evaluasi dihentikan pengguna sebelum selesai. | 

#### Membaca Panel `Detail Kasus Uji:`

Begitu verifikasi selesai, tabel otomatis menyorot **kasus uji pertama yang gagal** (atau baris pertama jika semuanya lulus) dan menampilkan rinciannya pada panel bawah:

* Baris judul mencantumkan `Judul | Tipe | Status | Waktu ms`.

* Untuk **kasus uji publik**, panel memuat bagian **`Ringkasan:`**, **`Ekspektasi:`**, **`Aktual:`**, pemberitahuan pemotongan bila keluaran melebihi batas buffer, serta blok **`--- Traceback ---`** jika terjadi error.

* Klik baris lain di tabel kapan saja untuk membandingkan detail antar kasus uji.

Saat percobaan dinyatakan **`LULUS`**, efek suara lulus diputar (bila audio aktif), lencana pada panel instruksi berubah menjadi **`LULUS (skor/100)`**, penghitung bab di panel kiri diperbarui (misalnya `1/2`), dan bilah progres kurikulum naik secara otomatis.

### 4.3 Kasus Uji Publik vs Kasus Uji Tersembunyi (`[Hidden]`)

Sebuah kurikulum dapat memadukan kasus uji **publik** (terbuka untuk diperiksa detailnya) dan kasus uji **tersembunyi** (*hidden test*)—seperti paket bawaan **`Dasar Pemrograman Python 3`** yang membagi **24 kasus uji** ke dalam 7 latihan. Kasus uji tersembunyi bertujuan mencegah solusi yang hanya menebak atau menuliskan jawaban statis (*hard-code*) untuk satu contoh masukan saja.

Pada baris kasus uji bertanda **`[Hidden]`**:

* Aplikasi secara ketat **tidak menampilkan** masukan uji, nilai **`Ekspektasi:`**, keluaran **`Aktual:`**, maupun *traceback* mentah pada panel **`Detail Kasus Uji:`**.

* Sebagai gantinya, panel menampilkan pesan: **`[Kasus Uji Tersembunyi] Detail input, output ekspektasi, dan traceback tidak ditampilkan.`**

* Apabila pembuat soal menyertakan pesan panduan umum pada kasus uji tersebut, teksnya ditampilkan setelah label **`Petunjuk:`**.

> **Strategi lolos `[Hidden]`:** Periksa kembali seluruh kemungkinan variasi masukan yang diizinkan soal—seperti spasi tambahan, angka `0`, bilangan negatif, atau kasus batas (*boundary case*)—lalu uji sendiri secara manual melalui tab **`Console Output`** (`F5`).

### 4.4 Sistem Petunjuk 3 Level & Solusi Referensi

Saat menemui jalan buntu pada suatu latihan, Anda memiliki tiga alat bantu langsung di header panel instruksi latihan serta integrasi ke Tutor AI.

#### Membuka Petunjuk Bertahap (`Hint (0/3)` → `3/3`)

1. Klik tombol **`Hint (0/3)`** / **`Petunjuk (0/3)`** di baris atas panel instruksi.

2. Aplikasi membuka petunjuk **level 1**, menyimpannya ke `progress.db` agar tidak hilang saat aplikasi ditutup, membentangkan panel instruksi bila sedang dilipat, lalu menampilkan teksnya di bagian bawah instruksi di bawah penanda **`--- Petunjuk Terbuka ---`** dengan format `[1] ...`.

3. Label tombol berubah menjadi **`Hint (1/3)`**. Ulangi hingga maksimal level **`3`** bila Anda masih memerlukan arahan lebih rinci.

4. Jika Anda mengklik tombol lagi setelah seluruh level terbuka (atau ketika soal tidak menyediakan petunjuk pada level berikutnya), aplikasi akan menampilkan kotak informasi bahwa seluruh petunjuk yang tersedia sudah ditampilkan.

#### Membuka Solusi Referensi (`Solution (Locked)` / `Lihat Solusi`)

Tombol solusi di sebelah kanan **`Reset Code`** menjaga agar jawaban referensi tidak terbuka terlalu cepat sebelum Anda mencoba sendiri. Solusi referensi terbuka apabila salah satu syarat berikut terpenuhi:

* Latihan sudah berstatus **`LULUS`**,

* Pengaturan latihan mengizinkan solusi terbuka tanpa syarat percobaan minimum (`<= 0`), atau

* Jumlah percobaan verifikasi (**`✓ Verify`**) Anda sudah mencapai batas minimum yang ditetapkan oleh pembuat materi.

Jika masih terkunci, mengklik tombol tersebut akan memutar nada peringatan dan menampilkan pesan sisa percobaan verifikasi yang dibutuhkan (misalnya setelah *N* percobaan lagi atau setelah latihan lulus). Setelah terbuka, klik **`Lihat Solusi`** untuk membuka kode referensi pada **tab terpisah berjudul `[Solusi] <judul>`** yang bersifat ***read-only***. Anda dapat membandingkannya berdampingan atau menyalin bagian tertentu tanpa menimpa draf Anda sendiri.

*(Bila Anda ingin benar-benar mengulang dari awal, gunakan tombol **`Reset Code`** / **`Reset Kode`** di samping tombol petunjuk untuk mengembalikan isi editor ke kode awal latihan setelah konfirmasi.)*

#### Bantuan Cepat dari `Minta Hint AI`

Jika percobaan verifikasi berakhir gagal atau error dan Anda sudah mengonfigurasi provider AI, klik **`Minta Hint AI`** pada bilah header **`Hasil Uji`**. Panel Asisten AI akan terbuka otomatis (bila sedang disembunyikan) dan mengirim konteks kode, error, serta ringkasan uji gagal yang telah disanitasi (detail *hidden test* tidak ikut dikirim).

### 4.5 Meninjau Tab `Riwayat` (`History`)

Setiap kali Anda menekan **`✓ Verify`** (`F6`), hasil penilaian dicatat ke basis data lokal `progress.db` dan ditampilkan pada tab **`Riwayat`** (atau **`History`**) di panel bawah. Ketika Anda berpindah tab ke suatu latihan lain, aplikasi otomatis memuat ulang daftar riwayat latihan tersebut serta menampilkan hasil percobaan terakhirnya di tab **`Hasil Uji`** (selama tidak ada proses eksekusi yang sedang berjalan).

| Kolom | Keterangan | 
| ----- | ----- | 
| **`Waktu (UTC)`** | Tanggal dan jam pelaksanaan verifikasi dalam zona waktu UTC. | 
| **`Status`** | Status akhir percobaan (`LULUS`, `GAGAL`, `SYNTAX ERR`, `RUNTIME ERR`, `TIMEOUT`, atau `DIBATALKAN`). | 
| **`Lulus`** | Rasio kasus uji yang berhasil lulus terhadap total kasus uji (misalnya `3/4`). | 
| **`Skor`** | Nilai numerik percobaan (`0–100`). | 
| **`Durasi`** | Total waktu eksekusi evaluasi dalam milidetik (`ms`). | 
| **`Ringkasan`** | Cuplikan pesan ringkas hasil evaluasi percobaan tersebut. | 

#### Membuka Rincian Percobaan Lama

1. Buka tab **`Riwayat`** / **`History`**. (Klik **`Segarkan`** jika ingin memuat ulang daftar dari basis data.)

2. Klik salah satu baris percobaan hingga tombol **`Lihat Detail Uji`** menjadi aktif.

3. Klik **`Lihat Detail Uji`**—atau cukup **klik ganda** baris tersebut—untuk memuat kembali seluruh rincian kasus uji percobaan lampau itu ke dalam tab **`Hasil Uji`**.

> **Catatan penting:** Tindakan **`Lihat Detail Uji`** hanya memuat *rincian hasil pengujian* ke tab **`Hasil Uji`** dan **tidak menimpa** kode yang sedang Anda sunting di editor. Selain itu, jumlah catatan lama yang dipertahankan per latihan dibatasi oleh pengaturan **`Riwayat Percobaan Disimpan`** (nilai bawaan **`20`** percobaan terakhir; dapat disesuaikan antara `5–200` di **Tools → Pengaturan... → Python & Evaluasi**).

## Bab 5 — Menggunakan Asisten & Tutor AI Secara Efektif

Panel kanan pada antarmuka utama menghadirkan **Asisten & Tutor AI** langsung di samping editor kode Anda, sehingga Anda tidak perlu berpindah jendela atau menyalin kode bolak-balik ke peramban. Seluruh komunikasi berjalan di *thread* latar belakang melalui `WinHTTP` bawaan Windows agar editor tetap responsif, dengan dukungan provider lokal (**Ollama**, **LM Studio**) maupun *cloud* (**Google Gemini**, **OpenAI**).

*(Catatan label antarmuka: seperti pada bab sebelumnya, beberapa teks tombol dapat tampil dalam Bahasa Inggris atau Bahasa Indonesia bergantung pada pengaturan bahasa aktif—misalnya **`Clear`** / **`Bersih`**, **`Send`** / **`Kirim`**, dan **`Explain`** / **`Jelaskan`**.)*

### 5.1 Mengenal Panel Asisten AI & Pergantian Profil

Jika panel kanan sedang tersembunyi, tampilkan kembali dengan mengklik tombol **`AI Panel`** di sisi kanan toolbar atas, menekan **`F8`**, atau memilih menu **Tampilan → Panel Asisten AI**. Anda juga dapat menyeret garis pemisah (*splitter*) vertikal di kiri panel untuk memperlebar area baca, serta *splitter* horizontal di atas kotak tulis pesan untuk memperbesar ruang mengetik pertanyaan.

Komponen utama yang terdapat pada Panel Asisten AI meliputi:

| Area | Elemen / Label | Fungsi Utama | 
| ----- | ----- | ----- | 
| **Header** | Dropdown profil (mis. `Ollama (Lokal)`) | Memilih profil AI yang aktif saat ini. Perubahan langsung berlaku untuk permintaan berikutnya dan diperbarui di bilah status bawah. | 
| **Header** | Tombol **`...`** | Membuka dialog **Pengaturan** langsung pada tab **`Asisten AI`** untuk menambah profil, mengisi Base URL/model, memasukkan API Key, atau menguji koneksi. | 
| **Header** | Tombol **`Clear`** / **`Bersih`** | Menghentikan permintaan aktif (jika ada), mengosongkan layar percakapan, menghapus memori riwayat percakapan saat ini, dan mereset level **`Hint Uji Gagal`** kembali ke level 1. | 
| **Header** | Kotak centang **`Mode Tutor (Hint)`** | Menyalakan atau mematikan gaya bimbingan bertahap (lihat Bagian 5.2). | 
| **Header** | Indikator status (`Ready` / `Siap`) | Menampilkan keadaan koneksi saat ini (`Siap`, `Menghubungi AI...`, `Menerima jawaban...`, `Menghentikan...`, `Dibatalkan`, atau `Error`). | 
| **Aksi Cepat** | 5 tombol aksi (`Explain`, `Fix Error`, `Hint Failed Test`, `Problem Variation`, `Refactor Code`) | Mengirim perintah terstruktur satu klik berdasarkan kode, error, atau hasil uji terkini (lihat Bagian 5.3). | 
| **Area Chat** | Kotak percakapan *read-only* | Menampilkan riwayat tanya jawab secara *streaming* dengan label peran (`[Anda]`, `[Tutor AI - Nama Profil]`, atau `[Asisten AI - Nama Profil]`) serta menu klik kanan. | 
| **Area Input** | Kotak prompt + `Ctrl+Enter: Send` | Tempat mengetik pertanyaan bebas; mendukung multi-baris (`Enter` untuk baris baru, `Ctrl + Enter` untuk mengirim). | 
| **Footer Input** | **`Salin`**, **`Stop`**, **`Send`** / **`Kirim`** | Menyalin jawaban AI terakhir, menghentikan proses *streaming* yang sedang berjalan, atau mengirim pertanyaan baru. | 

Selain dari panel kanan, Anda dapat melihat profil dan mode AI yang sedang aktif kapan saja melalui **kolom ke-4 bilah status** di bagian bawah layar (misalnya **`AI: Ollama (Lokal) [Tutor]`**), serta memicu seluruh aksi cepat lewat menu **`AI`** pada bilah menu atas. Jika panel kanan sedang tertutup saat Anda memilih perintah dari menu **`AI`**, panel akan otomatis ditampilkan kembali.

> **Belum pernah menghubungkan provider AI?** Untuk memulai secara gratis dan luring (*offline*), Anda dapat menggunakan **Ollama** (`http://localhost:11434`) atau **LM Studio** (`http://localhost:1234/v1`) tanpa memerlukan API Key. Panduan lengkap konfigurasi profil, parameter *temperature*, batas token, *timeout*, dan pengujian koneksi dijelaskan secara rinci di **Bab 7**.

### 5.2 Mode Tutor (`[Tutor]`) vs Asisten Umum (`[Assist]`)

Kotak centang **`Mode Tutor (Hint)`** pada bagian header panel mengatur cara aplikasi menyusun instruksi sistem (*system prompt*) ke model AI. Status mode yang dipilih langsung tercermin pada bilah status bawah: **`[Tutor]`** saat dicentang, dan **`[Assist]`** saat tidak dicentang.

| Aspek | Mode Tutor (`[Tutor]`) — Dicentang | Asisten Umum (`[Assist]`) — Tidak Dicentang | 
| ----- | ----- | ----- | 
| **Label di Area Chat** | `[Tutor AI - Nama Profil]` | `[Asisten AI - Nama Profil]` | 
| **Gaya Respons yang Diminta** | Bimbingan bertahap, pertanyaan pemantik, dan petunjuk logika agar Anda menemukan solusi sendiri tanpa langsung diberi jawaban penuh. | Penjelasan langsung dan lebih lugas, termasuk contoh solusi atau perbaikan kode bila diminta. | 
| **Paling Cocok Untuk** | Mengerjakan unit latihan kurikulum baru agar pemahaman konsep benar-benar terbentuk. | Menjelajahi berkas `.py` bebas, membandingkan alternatif implementasi, atau memahami sintaks pustaka baru. | 

Perlu diingat bahwa kepatuhan terhadap gaya bimbingan ini juga dipengaruhi oleh kemampuan model LLM yang Anda pilih—model *cloud* atau model lokal berukuran besar umumnya lebih konsisten menahan diri dari membocorkan jawaban dibanding model lokal berukuran sangat kecil.

### 5.3 Menggunakan 5 Tombol Aksi Cepat

Kelima tombol aksi cepat di bawah header panel (yang juga tersedia di menu **`AI`**) otomatis mengemas konteks relevan sebelum mengirimkannya ke model:

| Tombol (EN / ID) | Kapan Digunakan | Perilaku & Catatan Khusus | 
| ----- | ----- | ----- | 
| **`Explain`** / **`Jelaskan`** | Saat Anda bingung membaca alur suatu baris atau blok kode. | Sorot (*select*) blok tertentu di editor terlebih dahulu bila hanya ingin fokus pada bagian itu; jika tidak ada seleksi, kode editor aktif yang dipakai. | 
| **`Fix Error`** / **`Perbaiki Error`** | Segera setelah eksekusi **`F5`** (`▶ Run`) menghasilkan *traceback* atau error sintaks/runtime di konsol. | Mengirim kode beserta error `stderr` konsol terakhir (bila opsi penyertaan error aktif di Pengaturan) untuk mencari penyebab dan langkah perbaikan. | 
| **`Hint Failed Test`** / **`Hint Uji Gagal`** | Setelah menekan **`F6`** (`✓ Verify`) namun masih ada kasus uji yang gagal, error, atau *timeout*. | Melampirkan ringkasan kasus uji gagal yang telah disanitasi. Setiap klik otomatis menaikkan tingkat arahan dari **`Level 1/3`** → **`Level 2/3`** → **`Level 3/3`** (lalu bertahan di level 3). Berpindah ke latihan lain atau menekan **`Clear`** akan mereset hitungan kembali ke level 1. | 
| **`Problem Variation`** / **`Variasi Soal`** | Setelah lulus sebuah latihan dan Anda ingin menguji pemahaman dengan tantangan serupa. | Meminta variasi soal lanjutan berdasarkan topik latihan yang sedang terbuka. | 
| **`Refactor Code`** / **`Refactor Kode`** | Ketika skrip sudah berjalan benar, tetapi terasa panjang, berulang, atau kurang rapi. | Meminta saran perapian struktur, penamaan variabel, atau efisiensi gaya penulisan Python (*Pythonic*). | 

#### Contoh Alur Cepat pada Latihan `Sapaan Interaktif (input)`

1. Pastikan profil AI aktif (misalnya `Ollama (Lokal)` atau profil *cloud* yang sudah diuji) dan **`Mode Tutor (Hint)`** dicentang.

2. Klik **`Fix Error`** pada panel Asisten AI setelah menjalankan kode yang memuat `print nama`.

3. Karena konteks error konsol terakhir disertakan, AI dapat langsung mengenali `print nama` sebagai sintaks Python 2 dan mengarahkan Anda memeriksa tanda kurung fungsi `print(...)` pada Python 3.

4. Setelah memperbaiki kode dan menjalankan **`✓ Verify`** (`F6`), jika masih ada kasus uji yang belum lolos, tekan **`Minta Hint AI`** di tab **`Hasil Uji`**—atau **`Hint Failed Test`** di panel kanan—untuk mendapat petunjuk **`(Level 1/3)`**.

### 5.4 Pertanyaan Bebas, *Streaming*, & Menyisipkan Kode ke Editor

#### Mengirim Prompt & Memantau *Streaming*

1. Klik kotak tulis pesan di bawah area percakapan, lalu ketik pertanyaan Anda.

2. Tekan **`Ctrl + Enter`** atau klik **`Send`** / **`Kirim`**. *(Menekan `Enter` biasa akan membuat baris baru agar Anda mudah menulis pertanyaan panjang.)*

3. Selama permintaan diproses:

   * Aplikasi mengunci sementara dropdown profil, tombol **`...`**, tombol aksi cepat, dan tombol **`Send`** agar tidak terjadi permintaan tumpang tindih.

   * Status berubah menjadi **`Menghubungi AI...`**, lalu **`Menerima jawaban...`** seiring potongan teks muncul bertahap (*streaming*) bila opsi **`Stream`** aktif pada profil tersebut.

   * Ketika respons selesai tanpa dibatalkan, pesan ditambahkan ke riwayat percakapan untuk konteks pertanyaan lanjutan, status berubah menjadi **`Siap`** (hijau), tombol **`Salin`** aktif, dan efek suara notifikasi diputar (bila audio aktif).

4. Jika muncul kendala jaringan atau konfigurasi, area chat menampilkan baris **`[Error HTTP <kode>] <pesan>`** (atau **`[Error] <pesan>`**) dan status berubah menjadi **`Error`** (merah).

#### Menghentikan Respons (`Stop` / `Esc`)

* Klik tombol **`Stop`** di footer input, atau tekan **`Esc`** saat kursor berada di dalam kotak prompt.

* Status beralih sementara ke **`Menghentikan...`**, lalu layar chat menutup balasan dengan penanda **`[Dihentikan oleh pengguna.]`** dan status kembali menjadi **`Dibatalkan`**. Balasan yang dihentikan tidak dimasukkan ke riwayat percakapan.

#### Menyalin & Menyisipkan Blok Kode ke Editor

**Klik kanan di dalam area riwayat percakapan** guna membuka menu konteks:

| Perintah Menu | Keterangan | 
| ----- | ----- | 
| **`Salin Teks Dipilih`** | Menyalin bagian teks yang sedang Anda blok di area percakapan. | 
| **`Salin Jawaban AI Terakhir`** | Sama seperti tombol **`Salin`**—menyalin seluruh balasan terakhir ke papan klip. | 
| **`Sisipkan Blok Kode ke Editor`** | Mengambil **blok kode terakhir** yang diapit tiga tanda *backtick* (```` ``` ````) dari jawaban AI terakhir lalu menyisipkannya tepat di posisi kursor (*caret*) pada tab editor aktif. | 
| **`Bersihkan Percakapan`** | Mengosongkan riwayat chat dan mereset hitungan level hint. | 

> **Perilaku menu sisip kode:** Opsi **`Sisipkan Blok Kode ke Editor`** hanya aktif bila balasan AI terakhir memuat setidaknya satu blok kode ```` ``` ```` yang lengkap. Jika Anda sedang membuka tab solusi referensi (`[Solusi] ...`) yang bersifat *read-only*, penyisipan akan ditolak dengan nada peringatan agar kode referensi tetap utuh.

### 5.5 Konteks Otomatis, Privasi Data, & Keamanan *Hidden Test*

Saat Anda mengirim prompt atau menekan tombol aksi cepat, aplikasi menyusun paket konteks berdasarkan **4 kotak centang** pada **Tools → Pengaturan... → Asisten AI → Konteks & Perilaku Tutor AI**:

* **`Aktifkan Mode Tutor (bimbingan bertahap, tanpa bocoran)`**

* **`Sertakan potongan kode yang diseleksi di editor`**

* **`Sertakan otomatis traceback error konsol terakhir`**

* **`Sertakan ringkasan kasus uji gagal (tersanitasi)`**

#### Perlindungan Kasus Uji Tersembunyi & Kunci API

* **Sanitasi *Hidden Test*:** Data konteks untuk kasus uji bertanda **`[Hidden]`** disaring sebelum dikirim ke model AI—nilai masukan, ekspektasi, keluaran aktual, dan *traceback* mentah kasus uji tersembunyi tidak ikut dikirim.

* **Penyimpanan Kunci API (`Windows DPAPI`):** API Key yang disimpan melalui dialog Pengaturan dienkripsi menggunakan **Windows DPAPI** yang terikat pada akun pengguna Windows Anda.

* **Lokal vs *Cloud*:** Saat memakai **Ollama** atau **LM Studio**, kode dan pertanyaan tetap berada di komputer lokal Anda (`localhost`). Saat memakai **Google Gemini** atau **OpenAI**, potongan kode dan konteks yang diaktifkan dikirim melalui HTTPS ke server provider tersebut—hindari menuliskan kata sandi pribadi atau rahasia di dalam skrip latihan yang hendak dikirim ke AI *cloud*.

### 5.6 Tips Praktis agar Belajar Tetap Efektif

* **Jalankan `F5` atau `F6` lebih dulu** agar konteks error dan hasil uji yang dikirim ke AI masih relevan.

* **Sorot bagian spesifik** sebelum menekan **`Explain`** pada berkas panjang agar penjelasan fokus dan hemat token.

* **Gunakan `Clear` saat berpindah topik jauh** agar riwayat percakapan lama tidak memengaruhi konteks pertanyaan baru.

* **Selalu uji kembali saran AI** dengan **`▶ Run`** (`F5`) dan **`✓ Verify`** (`F6`).

* **Pertahankan `Mode Tutor` di awal** dan manfaatkan **`Hint (0/3)`** bawaan latihan terlebih dahulu.

## Bab 6 — Merancang Materi dengan Editor Kurikulum (Manual & Generator AI)

Selain belajar menggunakan materi bawaan, Anda dapat menyusun paket latihan Python sendiri melalui jendela **`Editor Kurikulum (Manual & Generator AI)`**. Buka dari jendela utama melalui tombol **`Kurikulum`** (berikon pensil) di sisi kanan toolbar atas, atau tombol ikon pensil tepat di sebelah dropdown kurikulum pada tab **`Tahapan Pelatihan`**.

### 6.1 Mengenal Antarmuka Editor Kurikulum

| Area Jendela | Elemen / Kontrol Utama | Fungsi | 
| ----- | ----- | ----- | 
| **Bilah Alat Atas** | Dropdown `Kurikulum:`, tombol **`+ Baru`**, **`Duplikat`**, **`Hapus`**, **`Impor JSON...`**, **`Ekspor JSON...`**, dan **`★ Generator AI...`** | Memilih kurikulum aktif, membuat kurikulum kosong baru, menggandakan kurikulum sebagai templat, menghapus kurikulum, memindahkan paket lewat JSON, atau langsung membuka tab generator AI. | 
| **Panel Kiri (`Struktur Bab & Latihan`)** | Tombol **`+ Bab`**, **`+ Latihan`**, **`↑`**, **`↓`**, **`Hapus`**, serta pohon struktur kurikulum | Menambah bab atau latihan baru, mengatur urutan naik/turun, menghapus simpul bab atau latihan yang sedang dipilih (nonaktif pada simpul akar kurikulum), dan melihat hierarki bernomor dari akar hingga tiap latihan. | 
| **Panel Kanan (4 Tab Editor)** | **`Metadata Kurikulum`**, **`Detail Bab`**, **`Detail Latihan`**, dan **`Generator AI`** | Menyunting informasi identitas kurikulum, isi setiap bab, detail soal beserta kasus uji, hingga menghasilkan draf materi dengan bantuan AI. | 
| **Bilah Bawah & Status** | Teks status (mis. `Kurikulum dimuat.`), tombol **`Validasi Draf`**, **`Simpan ke Database`**, dan **`Tutup`** | Memantau kondisi penyimpanan/validasi draf, memeriksa konsistensi struktur sebelum disimpan, menuliskan perubahan ke `curriculum.db`, atau menutup jendela editor. | 

### 6.2 Mengelola Metadata & Struktur Pohon Kurikulum

Tab **`Metadata Kurikulum`** memuat informasi utama paket belajar:

* **`ID Kurikulum:`** — pengenal unik kurikulum (contoh bawaan: **`py_basics_id`**). Gunakan huruf kecil, angka, dan garis bawah tanpa spasi.

* **`Versi:`** — penomoran versi paket materi (contoh: **`1.0.0`**).

* **`Judul Kurikulum:`** — nama utama yang tampil pada dropdown pemilih kurikulum (contoh: **`Dasar Pemrograman Python 3`**).

* **`Penyusun:`** — nama pembuat, instansi, atau tim penulis materi (contoh: **`PyTrainerIDE`**).

* **`Kebijakan Akses:`** — aturan urutan belajar bawaan kurikulum: **`Berjenjang (Prasyarat Bab)`** atau **`Bebas (Semua Bab Terbuka)`**.

* **`Deskripsi:`** — penjelasan ringkas mengenai cakupan materi dan tujuan belajar kurikulum.

* **Baris `Ringkasan:`** — penghitung otomatis jumlah keseluruhan isi paket (contoh: **`Ringkasan: 3 bab, 7 latihan, 24 kasus uji.`**).

#### Menata Pohon `Struktur Bab & Latihan`

1. Klik **`+ Bab`** untuk menambahkan bab baru di bawah kurikulum.

2. Sorot salah satu bab, lalu klik **`+ Latihan`** untuk menyisipkan unit latihan baru di dalam bab tersebut.

3. Gunakan tombol **`↑`** dan **`↓`** untuk menaikkan atau menurunkan urutan bab maupun latihan.

4. Klik **`Hapus`** pada bilah panel kiri bila perlu membuang bab atau latihan terpilih (nonaktif selama simpul akar kurikulum yang tersorot).

### 6.3 Menyusun `Detail Bab` & `Detail Latihan` Secara Manual

* **Pada Tab `Detail Bab`:** Mengatur judul, deskripsi bab, urutan tampil, serta keterkaitan prasyarat bab apabila **`Kebijakan Akses`** disetel berjenjang.

* **Pada Tab `Detail Latihan`:** Mengatur identitas & status latihan (**wajib** atau **bonus/opsional**), instruksi soal (Markdown), kode awal (*starter code*), kode solusi referensi beserta batas minimal percobaan pembuka solusi, petunjuk bertahap (**hingga 3 level**), batas waktu (*timeout*) per latihan, serta daftar kasus uji **publik** dan **tersembunyi (`[Hidden]`)**.

#### Contoh Rancangan Mini-Latihan

* **Instruksi:** *"Baca satu bilangan bulat dari `input()`. Cetak `POSITIF`, `NEGATIF`, atau `NOL` sesuai nilainya. Jangan menuliskan teks prompt di dalam `input()`."*

* **Kode awal (*starter code*):**

  ```
  angka = int(input())
  # Tulis percabangan if / elif / else di bawah ini
  
  ```

* **Petunjuk 3 level:**

  1. Gunakan pernyataan kondisional `if`, `elif`, dan `else` untuk membandingkan `angka` terhadap `0`.

  2. Periksa tiga kondisi terpisah: `angka > 0`, `angka < 0`, dan sisanya berarti sama dengan nol.

  3. Pastikan huruf kapital keluaran persis `POSITIF`, `NEGATIF`, atau `NOL` tanpa spasi tambahan.

* **Kombinasi kasus uji:**

  * *Publik 1:* masukan `7` → keluaran `POSITIF`

  * *Publik 2:* masukan `-3` → keluaran `NEGATIF`

  * *Tersembunyi (`[Hidden]`):* masukan `0` → keluaran `NOL`

  * *Tersembunyi (`[Hidden]`):* masukan `-100` → keluaran `NEGATIF`

### 6.4 Menghasilkan Draf dengan Tab `Generator AI`

Klik **`★ Generator AI...`** di pojok kanan atas atau buka tab **`Generator AI`**:

1. Pastikan minimal satu profil AI aktif sudah dikonfigurasi dan lulus uji koneksi pada **Tools → Pengaturan... → Asisten AI**.

2. Tetapkan spesifikasi materi (topik utama, tingkat kemampuan, bahasa pengantar, perkiraan jumlah bab/latihan, dan opsi bonus/*hidden test*).

3. Jalankan generasi draf (proses berjalan secara asinkron).

4. Tinjau ulang seluruh hasil di tab **`Detail Bab`** dan **`Detail Latihan`**—terutama larangan teks prompt di dalam `input()`, ketepatan ekspektasi keluaran, dan kewajaran nilai *timeout*.

### 6.5 Validasi Draf, Simpan ke Database, & Impor/Ekspor JSON

1. Klik **`Validasi Draf`** di kanan bawah untuk memeriksa konsistensi ID, bab, latihan, instruksi, dan kasus uji.

2. Klik **`Simpan ke Database`** untuk menyimpan kurikulum ke **`curriculum.db`**.

3. Klik **`Tutup`**, tekan tombol segarkan **`↻`** pada tab **`Tahapan Pelatihan`**, lalu uji seluruh latihan dengan solusi referensi menggunakan **`F5`** dan **`F6`**.

4. Gunakan **`Ekspor JSON...`** untuk mencadangkan/membagikan paket kurikulum sebagai berkas `.json`, dan **`Impor JSON...`** untuk memuat paket eksternal ke editor (lalu validasi dan simpan ke database).

### 6.6 Praktik Terbaik Merancang Kurikulum

* Naikkan kesulitan materi secara bertahap.

* Tulis kontrak input/output secara tegas (tipe data, kapitalisasi, tanpa teks prompt di dalam `input()`).

* Kombinasikan kasus uji publik dengan kasus uji **`[Hidden]`** untuk *edge case*.

* Susun petunjuk Level 1–3 secara bertahap tanpa langsung membocorkan jawaban.

* Selalu ekspor salinan cadangan `.json` sebelum melakukan revisi besar.

## Bab 7 — Pengaturan Aplikasi & Optimasi Lingkungan

Dialog **`Pengaturan`** memusatkan seluruh konfigurasi aplikasi ke dalam **5 tab**. Buka melalui tombol **`Settings`** / **`Pengaturan`** di toolbar, menu **Tools → Pengaturan...** (**`Ctrl + ,`**), atau tombol **`...`** pada header panel Asisten AI.

### 7.1 Cara Kerja Dialog Pengaturan & Tombol Aksi Bawah

| Tombol | Pintasan | Perilaku | 
| ----- | ----- | ----- | 
| **`Reset Default`** | — | Mengembalikan preferensi aplikasi ke nilai standar setelah konfirmasi. **Profil AI, kunci API, path `python.exe`, folder proyek terakhir, serta latihan terakhir tetap dipertahankan.** | 
| **`Terapkan`** | — | Menyimpan dan langsung menerapkan perubahan ke jendela utama **tanpa menutup dialog**. | 
| **`OK`** | — | Menyimpan dan menerapkan seluruh perubahan, lalu menutup dialog. | 
| **`Batal`** | **`Esc`** | Menutup dialog tanpa menyimpan perubahan yang belum diterapkan (termasuk mengembalikan setelan audio bila sempat dipratinjau). | 

### 7.2 Tab `Umum` — Preferensi Aplikasi & Informasi Lingkungan

| Kelompok / Pengaturan | Pilihan / Fungsi | Keterangan | 
| ----- | ----- | ----- | 
| **`Bahasa Antarmuka:`** | `Bahasa Indonesia (id)` atau `English (en)` | Langsung memuat ulang kamus bahasa pada dialog Pengaturan dan seluruh panel utama begitu diterapkan. | 
| **`Kebijakan Akses Materi:`** | `Ikuti Bawaan Kurikulum`, `Bebas (Semua Bab Terbuka)`, atau `Berjenjang (Prasyarat Bab)` | Menimpa aturan prasyarat bawaan paket kurikulum tanpa mengubah isi `curriculum.db`. | 
| **`Simpan otomatis berkas/draf sebelum menjalankan kode`** | Kotak centang | Otomatis menyimpan draf/berkas aktif sebelum **`F5`** atau **`F6`**. | 
| **`Pulihkan sesi latihan dan folder terakhir saat aplikasi dibuka`** | Kotak centang | Mengingat dan membuka kembali latihan serta folder proyek terakhir. | 
| **`Informasi Lingkungan`** | Teks informatif (*read-only*) | Menampilkan nama & versi aplikasi, tag platform, serta komponen inti aktif (`SQLite3 + WinHTTP + Win64 Job Object + BASS`). | 

### 7.3 Tab `Editor` — Tipografi, Indentasi, & Tampilan

* **`Font Editor:`** — Pilihan font *monospace*: **`Consolas`**, **`Cascadia Mono`**, **`Courier New`**, **`JetBrains Mono`**, **`Fira Code`**, **`Lucida Console`**, **`DejaVu Sans Mono`**, dan **`Fixedsys`**.

* **`Ukuran Font:`** — Mengatur tinggi huruf kode sesuai skala DPI layar.

* **`Lebar Tab (Spasi):`** — Jumlah spasi per tingkat indentasi (standar **`4` spasi**).

* **Opsi Perilaku & Tampilan:** **`Gunakan spasi sebagai pengganti karakter Tab`**, **`Indentasi otomatis (Auto-Indent)`**, **`Tampilkan nomor baris di gutter kiri`**, **`Bungkus baris panjang (Word Wrap)`** *(preferensi tersimpan pada konfigurasi)*, **`Sorot pasangan kurung yang cocok`**, dan **`Aktifkan pelipatan blok kode (Code Folding)`**.

### 7.4 Tab `Python & Evaluasi` — Interpreter & Windows Job Object

* **`Interpreter Python (64-bit)`:** Gunakan **`Cari...`** untuk memilih `python.exe` secara manual atau **`Deteksi`** untuk mengisi dropdown **`Instalasi Terdeteksi:`**. Status tampil hijau (`Valid`, `64-bit`), kuning (`Valid`, `32-bit`), atau merah (tidak valid/tidak ditemukan).

* **Opsi Runtime:** **`Deteksi interpreter otomatis saat aplikasi dijalankan`**, **`Prioritaskan instalasi Python 64-bit`**, **`Paksa mode UTF-8 (-X utf8)`**, dan **`Output konsol real-time tanpa buffer (-u)`**.

* **Batas Sumber Daya & Isolasi Auto-Grading:**

  * **`Timeout Uji Default (ms):`** standar `3000 ms` (`500–30000 ms`).

  * **`Batas Memori Job (MB):`** standar `512 MB` (`64–8192 MB`).

  * **`Maks Proses Aktif dalam Job:`** standar `4` proses (`1–32`).

  * **`Batas Buffer Konsol (KB):`** rentang dijepit **`32–8192 KB`**.

  * **`Riwayat Percobaan Disimpan:`** standar `20` percobaan (`5–200`).

### 7.5 Tab `Asisten AI` — Multi-Provider, Uji Koneksi, & Enkripsi DPAPI

Daftar kiri menampilkan seluruh profil AI (profil aktif bertanda **`* `**). Gunakan **`Tambah`**, **`Hapus`** (nonaktif jika hanya tersisa 1 profil), **`Jadikan Profil Aktif`**, **`Uji Koneksi`**, dan **`Lihat`** (tampilkan/sembunyikan `API Key`).

| Provider | Lokasi | Wajib API Key / Skema Auth | `Base URL` Default | Endpoint Chat / Stream & Health Check | 
| ----- | ----- | ----- | ----- | ----- | 
| **`Ollama`** | Lokal | Tidak (`None`) | `http://localhost:11434` | Chat & Stream: `/api/chat` · Health: `/api/version` | 
| **`LM Studio`** | Lokal | Tidak (`Authorization` Bearer opsional) | `http://localhost:1234/v1` | Chat & Stream: `/chat/completions` · Health: `/models` | 
| **`Google Gemini`** | *Cloud* | Ya (header `x-goog-api-key`) | `https://generativelanguage.googleapis.com/v1beta` | Chat: `/models/{model}:generateContent` · Stream: `/models/{model}:streamGenerateContent?alt=sse` · Health: `/models` | 
| **`OpenAI`** | *Cloud* | Ya (header `Authorization` Bearer) | `https://api.openai.com/v1` | Chat & Stream: `/chat/completions` · Health: `/models` | 

> **Catatan:** Mengubah dropdown **`Provider:`** akan mengisi ulang **`Base URL`** ke alamat bawaan provider baru. Kunci API dienkripsi otomatis dengan **Windows DPAPI** yang terikat pada akun pengguna Windows Anda.

### 7.6 Tab `Audio` — Efek Suara Antarmuka (`BASS 64-bit`)

* **`Aktifkan efek suara`** untuk menyalakan/membisukan seluruh SFX (`Click`, `Run`, `Pass`, `Fail`, `Notify`).

* **`Volume Efek:`** mengatur kekerasan suara dalam persentase **`%`**.

* **`Uji Efek Suara:`** dan **`Putar Suara`** untuk pratinjau langsung. Bila `bass.dll` atau perangkat audio tidak tersedia, aplikasi tetap berjalan normal tanpa *crash*.

### 7.7 Rekomendasi Optimasi Lingkungan

| Skenario Penggunaan | Pengaturan yang Disarankan | 
| ----- | ----- | 
| **Laptop / PC spesifikasi ringan** | Gunakan Python 64-bit standar, kecilkan `Batas Buffer Konsol` (`64–256 KB`), jaga `Batas Memori Job` konservatif, dan gunakan AI *cloud* atau matikan SFX. | 
| **Model AI lokal (`Ollama` / `LM Studio`)** | Naikkan `Timeout Baca:`, setel `Temperature:` rendah (`0.2–0.3`), dan gunakan `Maks Token:` sedang. | 
| **Kelas / Lab Komputer & Mode Portabel** | Buat berkas kosong **`portable.mode`** di sebelah `.exe`, setel kebijakan akses ke **`Bebas (Semua Bab Terbuka)`** bila perlu, dan matikan SFX. | 
| **Fokus Keterbacaan & Produktivitas** | Pilih font monospace nyaman, aktifkan `Gunakan spasi`, `Auto-Indent`, nomor baris, sorot kurung, dan simpan otomatis sebelum run. | 

## Lampiran A — Daftar Lengkap Pintasan Keyboard

### A.1 Berkas, Tab, & Aplikasi

| Pintasan | Perintah | Jalur Menu | 
| ----- | ----- | ----- | 
| **`Ctrl + N`** | Baru | **Berkas → Baru** | 
| **`Ctrl + O`** | Buka Berkas... | **Berkas → Buka Berkas...** | 
| **`Ctrl + Shift + O`** | Buka Folder Proyek... | **Berkas → Buka Folder Proyek...** | 
| **`Ctrl + S`** | Simpan | **Berkas → Simpan** | 
| **`Ctrl + Shift + S`** | Simpan Sebagai... | **Berkas → Simpan Sebagai...** | 
| **`Ctrl + W`** | Tutup Tab Aktif | **Berkas → Tutup Tab Aktif** | 
| **`Ctrl + ,`** | Pengaturan... | **Tools → Pengaturan...** | 
| **`Alt + F4`** | Keluar | **Berkas → Keluar** | 

### A.2 Pengeditan & Pencarian Teks di Editor

| Pintasan | Perintah | Jalur Menu | 
| ----- | ----- | ----- | 
| **`Ctrl + Z`** / **`Ctrl + Y`** | Urungkan / Ulangi | **Sunting → Urungkan / Ulangi** | 
| **`Ctrl + X`** / **`C`** / **`V`** | Potong / Salin / Tempel | **Sunting → Potong / Salin / Tempel** | 
| **`Ctrl + A`** | Pilih Semua | **Sunting → Pilih Semua** | 
| **`Ctrl + F`** / **`Ctrl + H`** | Cari... / Ganti... | **Sunting → Cari... / Ganti...** | 

### A.3 Eksekusi, Evaluasi Otomatis, & Tampilan Panel

| Pintasan | Perintah | Jalur Menu / Toolbar | 
| ----- | ----- | ----- | 
| **`F5`** | Jalankan Kode (Konsol) | **Jalankan → Jalankan Kode (Konsol)** / **`▶ Run`** | 
| **`F6`** | Verifikasi Latihan | **Jalankan → Verifikasi Latihan (Auto-Grading)** / **`✓ Verify`** | 
| **`Shift + F5`** | Hentikan Proses | **Jalankan → Hentikan Proses** / **`■ Stop`** | 
| **`Esc`** *(global)* | Hentikan Proses Aktif | Prioritas menghentikan proses Python/evaluasi berjalan | 
| **`F7`** | Panel Navigasi | **Tampilan → Panel Navigasi** | 
| **`F8`** | Panel Asisten AI | **Tampilan → Panel Asisten AI** / **`AI Panel`** | 

### A.4 Pintasan Kontekstual per Panel

| Panel / Kontrol Fokus | Pintasan | Aksi yang Dijalankan | 
| ----- | ----- | ----- | 
| **Pohon Kurikulum** | **`Enter`** | Membuka/melipat bab atau membuka latihan yang tidak terkunci. | 
| **Pohon Berkas** (`Files`) | **`Enter`** / **`F2`** / **`Delete`** | Buka/lipat item, ubah nama, atau hapus berkas/subfolder (nonaktif pada folder akar). | 
| **Bilah Cari** | **`Enter`** / **`Shift + Enter`** / **`Esc`** | Cari berikutnya, cari sebelumnya, atau tutup bilah Cari. | 
| **Konsol** (`Input (stdin):`) | **`Enter`** / **`Ctrl + Z`** | Kirim baris `stdin` atau kirim sinyal **`EOF`**. | 
| **Asisten AI** (kotak prompt) | **`Enter`** / **`Ctrl + Enter`** / **`Esc`** | Baris baru, kirim prompt, atau hentikan *streaming*. | 

### A.5 Aksi Cepat Tetikus (*Mouse*)

* **Klik ganda baris `File "...", line N` di `Console Output`:** Lompat cepat ke nomor baris error di editor.

* **Klik ganda baris percobaan di `History` / `Riwayat`:** Muat rincian uji lama ke tab **`Hasil Evaluasi`** / **`Hasil Uji`** tanpa menimpa kode di editor.

* **Klik tengah (*middle-click*) judul tab editor:** Menutup tab secara cepat.

## Lampiran B — Referensi Format JSON & Arsitektur Kasus Uji

### B.1 Prinsip Berkas JSON & Templat Resmi

Berkas kurikulum JSON menggunakan pengodean **UTF-8 tanpa BOM**. Untuk memastikan nama kunci (*key casing*) persis cocok dengan *serializer* build aktif Anda, jalankan **`Ekspor JSON...`** dari kurikulum bawaan **`Dasar Pemrograman Python 3`** (`py_basics_id`) dan gunakan berkas tersebut sebagai templat acuan resmi.

### B.2 Contoh Ilustratif Struktur JSON Kurikulum

```
{
  "curriculum_id": "py_basics_id",
  "version": "1.0.0",
  "title": "Dasar Pemrograman Python 3",
  "author": "PyTrainerIDE",
  "access_policy": "sequential",
  "description": "Jalur belajar interaktif Python dari dasar output, variabel, percabangan, perulangan, hingga fungsi dan list.",
  "chapters": [
    {
      "chapter_id": "ch_01_intro",
      "title": "Bab 1: Pengenalan & Output Dasar",
      "order_index": 1,
      "lessons": [
        {
          "lesson_id": "ls_01_02_greeting",
          "title": "Sapaan Interaktif (input)",
          "is_required": true,
          "order_index": 2,
          "default_timeout_ms": 3000,
          "unlock_solution_after_attempts": 3,
          "instruction_md": "Baca satu baris nama dari masukan standar menggunakan `input()`, lalu tampilkan sapaan berformat:\n\n`Halo, <nama>!`\n\nJangan menulis teks prompt di dalam `input()` agar output tetap bersih saat diuji.",
          "starter_code": "nama = input()\n# Tampilkan sapaan di bawah ini\nprint nama\n",
          "solution_code": "nama = input()\nprint(f\"Halo, {nama}!\")\n",
          "hints": [
            {
              "hint_level": 1,
              "hint_text": "Di Python 3, `print` adalah fungsi sehingga wajib memakai tanda kurung `print(...)`."
            }
          ],
          "test_cases": [
            {
              "test_case_id": "tc_01_ast_print",
              "title": "Gunakan input() dan print()",
              "test_type": "ast_check",
              "is_hidden": false,
              "spec": { "require_calls": ["input", "print"] },
              "hint_on_fail": "Pastikan program memanggil fungsi input() dan print()."
            },
            {
              "test_case_id": "tc_02_io_budi",
              "title": "Sapaan nama tunggal",
              "test_type": "stdio",
              "is_hidden": false,
              "stdin": "Budi\n",
              "expected_stdout": "Halo, Budi!\n",
              "hint_on_fail": "Periksa ejaan, spasi setelah koma, dan tanda seru di akhir."
            }
          ]
        }
      ]
    }
  ]
}

```

### B.3 Arsitektur Evaluasi Otomatis (*Auto-Grading*) 2 Tahap

```
[Tab Latihan Aktif di Editor]
        │  (Auto-save draf ke progress.db jika aktif)
        ▼
[TGradingRunnerThread]
        │
        ├─► Tahap 1: Pre-Flight (Pemeriksaan Sintaks & Struktur AST)
        │      └─ Jika gagal sintaks ──► berhenti cepat (Status: SYNTAX ERR)
        │
        ├─► Tahap 2: Eksekusi Terisolasi per Kasus Uji
        │      ├─ Skrip harness: tools\pytrainer_harness.py
        │      ├─ Interpreter: Python 3 (-X utf8, -u sesuai Pengaturan)
        │      ├─ Pengurungan: Windows Job Object (batas RAM & maks proses aktif)
        │      ├─ Pengawasan: Watchdog timeout + verifikasi token run 128-bit
        │      └─ Pemotongan output jika melampaui batas buffer
        │
        ├─► Sanitasi Hasil (IsHidden = true ──► tahan input/expected/actual/traceback)
        ├─► Simpan Percobaan ke progress.db
        ▼
[Tab Hasil Uji / Hasil Evaluasi + Tab Riwayat + Pembaruan Pohon Kurikulum]

```

### B.4 Referensi Status Internal

* **Status per kasus uji (`TTestResultStatus`):** `trsPassed` (`LULUS`), `trsFailed` (`GAGAL`), `trsError` (`ERROR`), `trsTimeout` (`TIMEOUT`), `trsSkipped` (`DILEWATI`).

* **Status akhir percobaan (`TAttemptStatus`):** `asPassed` (`LULUS`), `asFailed` (`GAGAL`), `asSyntaxError` (`SYNTAX ERR`), `asRuntimeError` (`RUNTIME ERR`), `asTimeout` (`TIMEOUT`), `asCancelled` (`DIBATALKAN`).

* **Skala skor:** `0–100`. Latihan bertanda bonus tidak ikut menambah penyebut wajib pada bilah progres.

## Lampiran C — Pemecahan Masalah (Troubleshooting) & FAQ

### C.1 Kendala Interpreter Python & Eksekusi Konsol

| Gejala / Pesan | Langkah Penanganan | 
| ----- | ----- | 
| **`Python: Not found`** | Jalankan **Tools → Deteksi Interpreter Python...** atau pilih `python.exe` manual di **Pengaturan → Python & Evaluasi → Cari...**. | 
| **Status `32-bit` (kuning)** | Centang **`Prioritaskan instalasi Python 64-bit`** lalu klik **`Deteksi`**, atau pasang Python 3 64-bit. | 
| **Skrip tampak diam setelah `F5`** | Berikan input di bilah **`Input (stdin):`** (`Enter` atau **`EOF`** / `Ctrl + Z`), atau klik **`■ Stop`** (`Shift + F5` / `Esc`) jika terjebak *loop*. | 
| **Karakter rusak / `UnicodeEncodeError`** | Aktifkan **`Paksa mode UTF-8 (-X utf8)`** di **Pengaturan → Python & Evaluasi**. | 
| **`[Output konsol dipotong...]`** | Perbaiki *infinite loop* atau naikkan **`Batas Buffer Konsol (KB)`** (`32–8192 KB`). | 

### C.2 Kendala Evaluasi Otomatis (*Auto-Grading*), AI, & Sistem

| Gejala / Pesan | Langkah Penanganan | 
| ----- | ----- | 
| **`✓ Verify` (`F6`) nonaktif** | Pastikan Anda membuka unit latihan dari tab **`Tahapan Pelatihan`**, bukan berkas bebas atau tab `[Solusi]`. | 
| **`Skrip test harness tidak ditemukan`** | Pastikan berkas **`tools\pytrainer_harness.py`** tersedia di samping berkas `.exe` (atau satu tingkat di atas `bin\`). | 
| **`TIMEOUT` / `RUNTIME ERR` memori** | Periksa kondisi berhenti *loop*/rekursi, atau sesuaikan **`Timeout Uji Default (ms)`** dan **`Batas Memori Job (MB)`** secara wajar. | 
| **Gagal koneksi Ollama / LM Studio** | Pastikan server lokal aktif (`localhost:11434` / `1234/v1`) dan nama model sesuai yang terpasang. | 
| **HTTP `401`/`403`/`404`/`429` pada AI *cloud*** | Cek API Key (tombol **`Lihat`**), `Base URL`, nama model, dan kuota akun provider Anda. | 
| **API Key hilang setelah pindah PC** | Kunci API terenkripsi **Windows DPAPI** per akun Windows—masukkan ulang di **Pengaturan → Asisten AI**. | 
| **Efek suara tidak terdengar** | Periksa centang **`Aktifkan efek suara`**, volume `> 0%`, serta ketersediaan `bass.dll` (64-bit) dan folder `assets\audio\`. | 

### C.3 Pertanyaan yang Sering Diajukan (FAQ)

1. **Mengapa bilah judul menulis `PyCurso v1.0.0`, sedangkan nama proyeknya `PyTrainerIDE`?**

   Keduanya adalah aplikasi yang sama—**`PyCurso`** merupakan label judul rilis pada jendela utama, sedangkan **`PyTrainerIDE`** adalah nama proyek internal dan penyusun kurikulum bawaannya.

2. **Apakah wajib terhubung ke internet?**

   Tidak. Seluruh fitur inti dan AI lokal (**Ollama** / **LM Studio**) berjalan luring; internet hanya diperlukan untuk AI *cloud* (**Google Gemini** / **OpenAI**).

3. **Di mana progres belajar disimpan?**

   Secara standar di **`%APPDATA%\PyTrainerIDE\progress.db`**, atau di **`data\progress.db`** apabila terdapat berkas kosong **`portable.mode`** di samping berkas `.exe`.

4. **Mengapa `Progress: 0/6 (0%)` padahal kurikulum bawaan berisi 7 latihan?**

   Latihan **`3.3 Bonus: Filter Angka Genap (List)`** bersifat opsional sehingga hanya `6` latihan wajib yang dihitung pada penyebut progres.

5. **Apakah `Reset Default` di Pengaturan menghapus profil AI atau progres?**

   Tidak. Profil AI, kunci API (DPAPI), path `python.exe`, folder/latihan terakhir, serta `progress.db` dan `curriculum.db` tetap dipertahankan.