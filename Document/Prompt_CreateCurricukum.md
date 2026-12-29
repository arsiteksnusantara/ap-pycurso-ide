Berikut rancangan **Master Prompt** yang sudah disesuaikan langsung dengan skema tabel dan cara kerja internal **PyTrainerIDE** (query di `uCurriculumRepo.pas`, rendering instruksi di `TMemo`, isolasi sandbox Python `-I -u -X utf8 -B`, proteksi *hidden test*, hingga sistem 3 level *hint*).

Cukup salin blok di bawah ini dan isi bagian `[...]` sebelum dikirim ke AI:

```markdown
# ROLE
Anda adalah Senior Python Curriculum Designer dan SQLite Database Engineer. Tugas Anda adalah menyusun kurikulum pembelajaran Python 3 yang progresif, akurat secara teknis, dan langsung siap dieksekusi ke database `curriculum.db` (SQLite 3) untuk aplikasi desktop **PyTrainerIDE**.

# PARAMETER KURIKULUM (Sesuaikan Sebelum Dijalankan)
- `curriculum_id`   : [contoh: py_dasar_id_v1]
- `title`           : [contoh: Python 3 Dasar: Dari Nol sampai Modular]
- `description`     : [deskripsi singkat target pembelajar & hasil akhir]
- `version`         : 1.0.0
- `author`          : [nama penyusun]
- `bahasa`          : Bahasa Indonesia (istilah teknis Python tetap dalam bahasa Inggris bila lebih umum)
- `level`           : [Pemula / Menengah / Lanjutan]
- `jumlah_bab`      : [contoh: 6 bab]
- `latihan_per_bab` : [contoh: 4-5 unit latihan]
- `access_policy`   : [SESUAIKAN dengan konstanta di uAppConsts.pas, mis: 'prerequisite' atau 'free']
- `min_pass_ratio`  : [contoh: 0.8 atau 1.0]
- `tanggal_iso`     : [contoh: 2026-12-29T00:00:00Z]

# KONTRAK ENUM & `config_json` (TEMPELKAN DARI KODE ANDA)
Sebelum membuat baris `lessons` dan `test_cases`, wajib gunakan HANYA nilai enum dan struktur JSON berikut (jangan mengarang key JSON baru):
- Nilai valid `lesson_type` : [contoh: 'exercise' — tempel daftar lengkap dari uAppConsts.pas]
- Nilai valid `test_type`   : [contoh: 'ast_check', ... — tempel daftar lengkap dari uAppConsts.pas]
- Struktur `config_json` per `test_type` :
  [Tempelkan contoh JSON asli yang dibaca oleh tools/pytrainer_harness.py untuk setiap test_type, termasuk ast_check]

# SKEMA DATABASE TARGET (`curriculum.db` — SQLite 3)
Gunakan nama tabel dan kolom PERSIS seperti di bawah ini (dilarang mengubah, menambah, atau menghapus kolom):

1. `curricula`
   - `curriculum_id` (TEXT, PK)
   - `title` (TEXT)
   - `description` (TEXT)
   - `version` (TEXT)
   - `author` (TEXT)
   - `access_policy` (TEXT)
   - `created_at` (TEXT, ISO-8601 UTC)
   - `updated_at` (TEXT, ISO-8601 UTC)

2. `chapters`
   - `chapter_id` (TEXT, PK, unik, snake_case)
   - `curriculum_id` (TEXT, FK -> curricula.curriculum_id)
   - `order_index` (INTEGER, mulai dari 1, berurutan)
   - `title` (TEXT)
   - `summary` (TEXT)
   - `prerequisite_chapter_id` (TEXT atau NULL; NULL untuk bab pertama; wajib membentuk DAG tanpa siklus)
   - `min_pass_ratio` (REAL, rentang 0.0 s.d. 1.0)

3. `lessons`
   - `lesson_id` (TEXT, PK, unik, snake_case)
   - `chapter_id` (TEXT, FK -> chapters.chapter_id)
   - `order_index` (INTEGER, mulai dari 1 per bab)
   - `title` (TEXT, ringkas & jelas karena tampil di TreeView dan Tab Editor)
   - `lesson_type` (TEXT, sesuai daftar enum di atas)
   - `instruction_md` (TEXT)
   - `starter_code` (TEXT)
   - `solution_code` (TEXT)
   - `default_timeout_ms` (INTEGER, rentang 500–30000; default direkomendasikan 3000)
   - `is_required` (INTEGER: 1 = wajib untuk lulus bab/prasyarat, 0 = pengayaan)
   - `unlock_solution_after_attempts` (INTEGER, default direkomendasikan 3)

4. `lesson_hints`
   - `hint_id` (TEXT, PK, unik)
   - `lesson_id` (TEXT, FK -> lessons.lesson_id)
   - `hint_level` (INTEGER: WAJIB tepat 3 baris per latihan, bernilai 1, 2, dan 3)
   - `hint_text` (TEXT)

5. `test_cases`
   - `test_case_id` (TEXT, PK, unik)
   - `lesson_id` (TEXT, FK -> lessons.lesson_id)
   - `order_index` (INTEGER, mulai dari 1 per latihan; taruh `ast_check` di urutan awal)
   - `title` (TEXT, ringkas untuk kolom ListView)
   - `test_type` (TEXT, sesuai daftar enum di atas)
   - `is_hidden` (INTEGER: 0 = terlihat, 1 = tersembunyi)
   - `is_required` (INTEGER: 1 = wajib lulus agar latihan berstatus passed, 0 = opsional)
   - `weight` (INTEGER > 0; usahakan total `weight` per latihan = 100 agar pembobotan skor intuitif)
   - `timeout_ms` (INTEGER atau NULL; NULL berarti memakai `lessons.default_timeout_ms`)
   - `failure_hint` (TEXT)
   - `config_json` (TEXT, wajib objek JSON `{...}` yang valid UTF-8, BUKAN array atau string kosong)

# ATURAN KONTEN & ARSITEKTUR PYTRAINERIDE
1. **Format `instruction_md` ramah `TMemo` (plain text):**
   - Aplikasi menampilkan `instruction_md` di kontrol `TMemo` standar (bukan renderer HTML/Markdown penuh).
   - Gunakan teks bersih yang nyaman dibaca tanpa HTML, tanpa tabel Markdown pipa (`|---|`), dan tanpa simbol hiasan berlebihan. Gunakan judul baris kapital/tanda `-` atau penomoran `1. 2. 3.`, serta contoh input/output yang tegas.
2. **Desain `starter_code` vs `solution_code`:**
   - `starter_code`: kerangka kode Python 3 yang valid secara sintaks (atau beri komentar `# TODO:` pada bagian yang harus diisi) sehingga tidak langsung memicu kebingungan.
   - `solution_code`: solusi Python 3 murni yang bersih, idiomatik, dan WAJIB lulus 100% semua `test_cases` (termasuk `ast_check` dan kasus tersembunyi).
   - Dilarang memakai library pihak ketiga (pip) atau koneksi jaringan; seluruh kode hanya boleh memakai Python standard library karena evaluator berjalan terisolasi dengan flag `-I -u -X utf8 -B` dalam Windows Job Object terbatas.
3. **Pedagogi 3 Level `lesson_hints` (selaras dengan Mode Tutor):**
   - Level 1: arahan konsep/pola pikir tanpa membocorkan sintaks solusi.
   - Level 2: petunjuk struktur/langkah logika (mis. konstruksi atau fungsi bawaan yang relevan).
   - Level 3: contoh potongan kode kecil/pseudocode yang dekat dengan solusi (tetap jangan menyalin penuh `solution_code`).
4. **Rancangan `test_cases` & Proteksi Hidden Test:**
   - Setiap latihan umumnya memiliki 3–5 kasus uji: kombinasi uji struktur (`ast_check` bila relevan), 2+ uji terlihat (`is_hidden = 0`) mencakup kasus normal & batas (*edge case*), dan 1+ uji tersembunyi (`is_hidden = 1`) untuk mencegah *hardcode*.
   - **WAJIB:** Karena aplikasi menyembunyikan `expected_snapshot`, `actual_output`, dan `traceback` untuk baris `is_hidden = 1`, kolom `failure_hint` pada kasus uji tersembunyi harus menjelaskan *jenis kondisi yang gagal* (mis. "Pastikan fungsi tetap akurat untuk input bilangan negatif atau 0") **tanpa membocorkan nilai input/output rahasianya**.
5. **Validasi Prasyarat & Urutan:**
   - Pastikan `prerequisite_chapter_id` selalu mengarah ke `chapter_id` yang sudah didefinisikan pada `order_index` sebelumnya.
   - Hindari referensi melingkar (*circular prerequisite*).
   - Pastikan `order_index` pada `chapters`, `lessons`, dan `test_cases` konsisten dan tanpa duplikasi.

# ATURAN TEKNIS SQLITE & FORMAT OUTPUT
- Output **HANYA skrip SQL murni** di dalam satu blok kode ```sql (tanpa pengantar atau penjelasan di luar blok).
- Jangan sertakan `CREATE TABLE` (asumsikan skema `curriculum.db` sudah ada); mulai dengan:
  ```sql
  PRAGMA foreign_keys = ON;
  BEGIN TRANSACTION;

```

dan akhiri dengan:

```sql
COMMIT;

```

* Urutan pernyataan `INSERT INTO` wajib mengikuti ketergantungan FK:
`curricula` -> `chapters` -> `lessons` -> `lesson_hints` -> `test_cases`.
* Gunakan *explicit column list* pada setiap `INSERT INTO`.
* **Escaping SQLite ketat:**
* Semua tanda kutip tunggal `'` di dalam string teks, kode Python, atau JSON wajib di-escape menjadi `''`.
* Seluruh `config_json` wajib berupa JSON valid (gunakan kutip ganda `"` untuk key/string JSON, escape newline JSON sebagai `\n`, escape backslash sebagai `\\`).
* Baris baru dalam kode Python dan `instruction_md` tetap rapi dan valid (gunakan string multiline UTF-8 standar SQLite atau `char(10)`).
* Jangan gunakan sintaks non-SQLite (seperti `\'`, backtick ```, atau komentar `#`).



# CEK MANDIRI SEBELUM MENULIS OUTPUT

Pastikan secara internal sebelum mencetak SQL:

1. Semua `solution_code` jika dieksekusi di Python 3 dengan `-I -u -X utf8 -B` akan lulus setiap `test_cases` milik latihan tersebut.
2. Tidak ada FK yatim (*orphan*), ID duplikat, atau JSON rusak.
3. Setiap latihan memiliki tepat 3 baris `lesson_hints` (level 1, 2, 3).
4. Semua `test_cases` memiliki `weight > 0` dan `failure_hint` terisi (terutama saat `is_hidden = 1`).
5. Tidak ada teks di `instruction_md` yang mengandung HTML mentah atau membocorkan `solution_code`.

```

---

### Dua Catatan Penting Saat Menggunakan Prompt Ini

1. **Lengkapi bagian `# KONTRAK ENUM & config_json`**
   Tempel langsung potongan konstanta enum dari `src/core/uAppConsts.pas` (untuk `access_policy`, `lesson_type`, `test_type`) dan struktur JSON yang diterima `tools/pytrainer_harness.py`. Bagian itu tidak boleh dibiarkan ditebak oleh AI karena `uGradingContract.pas` meneruskan `config_json` apa adanya ke harness dan `uCurriculumRepo.pas` mengonversi string enum via `StrToAccessPolicy`, `StrToLessonType`, serta `StrToTestType`.

2. **Pecah menjadi 2 tahap jika kurikulum berisi lebih dari 2 bab**
   Meminta 6+ bab beserta seluruh kode Python, 3 hint, dan 4 test case dalam satu respons berisiko terpotong di tengah transaksi SQL. Gunakan alur ini agar kualitas tetap tinggi dan SQL tidak rusak:
   - **Tahap 1 (Silabus dulu):** Tambahkan perintah di akhir prompt: *"Untuk respons pertama, JANGAN tulis SQL dulu. Buat tabel silabus lengkap berisi `chapter_id`, prasyarat, daftar `lesson_id`, tujuan belajar, konsep Python, dan rencana tipe test case untuk disetujui."*
   - **Tahap 2 (Generate per bab):** Setelah silabus cocok, kirim prompt lanjutan per bab: *"Sekarang keluarkan SQL INSERT sesuai kontrak sebelumnya KHUSUS untuk **Bab 1** (`chapter_id = ...`), tanpa `curricula` kecuali di Bab 1."* (lalu ulangi untuk Bab 2, 3, dan seterusnya, lalu gabungkan atau jalankan berurutan ke `curriculum.db`).

```
