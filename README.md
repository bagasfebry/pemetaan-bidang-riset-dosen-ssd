# Ekstraksi dan Pemetaan Bidang Metodologi Riset Dosen Statistika dan Sains Data IPB University

Repositori ini berisi implementasi *mini project* mata kuliah **Pemrograman Statistika (STA2561)** — Program Studi Magister Statistika dan Sains Data, Sekolah Pascasarjana, **IPB University** (2026). Proyek ini mengotomatisasi pengumpulan metadata publikasi Google Scholar milik **30 dosen** Departemen Statistika dan Sains Data IPB University, melakukan deduplikasi dua tahap, memetakan bidang metodologi riset secara *multi-label* berbasis *rule-based text mining* (regex berbantuan AI), serta menyajikan analisis bibliometrik dan visualisasi menggunakan **R** (`ggplot2`).

- **Repository URL:** [https://github.com/bagasfebry/pemetaan-bidang-riset-dosen-ssd](https://github.com/bagasfebry/pemetaan-bidang-riset-dosen-ssd)
- **Tim Penyusun:**
  - Bagas Febry Gunawan (`X1005261001`)
  - Cindy Mayesra Azahra (`M0501261062`)
  - Salvador Sarmento (`M0501261801`)

---

## Ringkasan Proyek & Latar Belakang

Informasi kepakaran metodologis dosen umumnya tersebar di profil Google Scholar, prosiding, artikel, dan repositori buku sehingga menyulitkan:
1. **Pemetaan kepakaran terintegrasi** (pencarian pembimbing, mitra kolaborasi, atau daftar pakar metode tertentu).
2. **Pemantauan tren & regenerasi kepakaran** (menyeimbangkan volume publikasi, dampak sitasi, dan risiko ketergantungan pada segelintir dosen).
3. **Klasifikasi skala besar** yang tidak efisien jika dilakukan secara manual.

### Dua Basis Dataset
- **Dataset per Dosen (mentah/terakumulasi):** `4.763` baris dari `30` dosen (`25.480` total sitasi terakumulasi) — digunakan untuk metrik kinerja individu (publikasi, sitasi, estimasi *h-index*).
- **Dataset Publikasi Unik (terdeduplikasi):** `3.071` publikasi unik (`18.332` sitasi unik) setelah memangkas `1.692` duplikasi (`35,52%`) akibat kolaborasi internal maupun variasi lintas bahasa — digunakan untuk pemetaan bidang dan analisis tren agar bebas *double counting*.

---

## Arsitektur & Alur Kerja (5 Tahap)

![Alur Kerja Pemetaan Metodologi Riset Dosen](img/alur_kerja_pemetaan.png)

1. **Crawling Direktori (`rvest`, `xml2`):** Mengambil daftar dosen dari `https://stat.ipb.ac.id/faculty-member/`, menormalisasi URL Google Scholar, serta melengkapi 10 URL manual melalui `dplyr::rows_patch()` ke `url_dosen.csv`.
2. **Scraping Dinamis Google Scholar (`chromote`):** Menjalankan sesi *headless Chromium*, mengklik `#gsc_bpf_more` secara berulang hingga *disabled* (`delay_click = 3`, jeda `Sys.sleep(5)` antar-dosen), sanitasi UTF-8 (`iconv()`), dan menyediakan jalur impor cadangan (`semua_publikasi_dosen_stat_ipb.csv`).
3. **Deduplikasi Dua Tahap (`hapus_duplikasi()`):**
   - Tahap 1: `judul_key` (normalisasi huruf kecil & spasi).
   - Tahap 2: `meta_key` (`penulis_key | penerbit_key | tahun_key`) untuk duplikasi lintas bahasa.
   - Memprioritaskan sitasi tertinggi & teks penulis terlengkap, menggabungkan metadata dengan `;`, serta menambah `jumlah_dosen_scholar`.
4. **Ekstraksi Multi-Label (`petakan_metode_statistik()`):** Mencocokkan judul lintas bahasa (Indonesia–Inggris) dengan pola regex peka batas kata (`\b...\b`) berbantuan AI menjadi label majemuk (`bidang_metode`), `jumlah_bidang`, dan matriks indikator biner.
5. **Visualisasi & Interpretasi (`ggplot2`):** Pembersihan lanjutan (`replace_na(sitasi, 0)`, filter tahun valid) dan pembuatan grafik di R.

---

## Struktur Repositori (Rujukan)

```text
pemetaan-bidang-riset-dosen-ssd/
├── img/                                  # Aset visualisasi & diagram laporan
├── scraping_publikasi_dosen_ssmi.R       # Crawling, scraping, deduplikasi & pemetaan regex
├── visualisasi_hasil_bydosen.R           # Agregasi & grafik metrik per dosen
├── visualisasi_hasil_bybidang.R          # Agregasi tren, co-occurrence & kontributor bidang
├── url_dosen.csv                         # Daftar URL profil Google Scholar dosen
├── semua_publikasi_dosen_stat_ipb.csv    # Cadangan hasil scraping
├── publikasi_scholar_dosen_ssmi.csv      # Dataset per dosen (4.763 baris)
└── README.md
```

> Catatan: Sesuaikan nama berkas skrip/CSV jika terdapat perbedaan penamaan lokal di repositori Anda.

---

## Temuan Utama

- **Kolaborasi Internal Tinggi:** `1.310` publikasi unik (`42,66%`) melibatkan $\ge 2$ dosen (hingga 5 dosen). Publikasi kolaborasi cenderung lebih sering menerapkan pendekatan multi-metode.
- **Produktivitas vs. Dampak:** Rata-rata publikasi per dosen `158,77` (median `144,0`, rentang `29–393`), sitasi `849,33` (median `567,0`, rentang `53–3.370`), dan estimasi *h-index* `11,77` (median `12,5`, rentang `4–22`). Pembagian kuadran terhadap median memisahkan `15` dosen di Kuadran I (tinggi/tinggi) dan `15` dosen di Kuadran III (rendah/rendah), dengan korelasi kuat (Pearson $r = 0,796$; Spearman $\rho = 0,885$).
- **Dominasi & Pergeseran Tren (2020–2025 vs. 2014–2019):** Volume publikasi unik naik `55,50%` (`746` $\rightarrow$ `1.160`). *GLM & Regresi* (`552`; `18,0%`) dan *Machine Learning* (`430`; `14,0%`) memimpin volume, sementara *Text Analytics / NLP* mencatat lonjakan persentase tertinggi (`+350,0%`, `8` $\rightarrow$ `36`).
- **Konsentrasi & Regenerasi:** *Machine Learning* dan *Clustering* ditekuni `30/30` dosen (`100%`), sedangkan *Statistical Quality Control (SQC)* (`2` dosen) dan *Data Visualization & Dashboard* (`3` dosen) paling terkonsentrasi. *Small Area Estimation (SAE)* juga menunjukkan tren penurunan (`-11`; `-24,4%`).
- **Sinergi Metode:** `1.034` publikasi unik (`33,67%`) bersifat multi-metode. Pasangan terkuat pada matriks *co-occurrence* adalah *GLM & Regresi* $\times$ *Spatial, GIS & Geostatistika* (`94` publikasi) dan *GLM & Regresi* $\times$ *Machine Learning* (`65` publikasi).

---

## Galeri Aset Visualisasi (`img/`)

Daftar aset gambar yang dirujuk dari laporan (pastikan nama file di folder `img/` sesuai sebelum *push*):

| File di `img/` | Keterangan | Basis Data |
| :--- | :--- | :--- |
| `img/alur_kerja_pemetaan.png` | Alur kerja 5 tahap pemetaan metodologi riset dosen | Pipeline |
| `img/peringkat_publikasi_dosen.png` | Peringkat dosen berdasarkan jumlah publikasi | Per dosen (`4.763`) |
| `img/peringkat_sitasi_hindex.png` | Peringkat dosen berdasarkan total sitasi & estimasi *h-index* | Per dosen (`4.763`) |
| `img/peta_produktivitas_sitasi.png` | Kuadran produktivitas vs. dampak sitasi dosen | Per dosen (`4.763`) |
| `img/top3_bidang_per_dosen.png` | Top 3 bidang metodologi utama pada masing-masing dosen | Per dosen (`4.763`) |
| `img/peringkat_bidang_metodologi.png` | Peringkat bidang metodologi paling banyak diteliti | Unik (`3.071`) |
| `img/tren_top12_bidang_2010_2025.png` | Evolusi tren Top 12 bidang metodologi riset (2010–2025) | Unik (`3.071`) |
| `img/pertumbuhan_bidang_periode.png` | Pertumbuhan publikasi per bidang (2020–2025 vs. 2014–2019) | Unik (`3.071`) |
| `img/cakupan_dosen_per_bidang.png` | Jumlah dosen unik yang menekuni setiap bidang | Unik (`3.071`) |
| `img/kombinasi_multimetode_bidang.png` | Proporsi metode tunggal vs. kombinasi multi-metode | Unik (`3.071`) |
| `img/matriks_cooccurrence_top12.png` | Matriks kombinasi (*co-occurrence*) Top 12 bidang | Unik (`3.071`) |
| `img/kontributor_bidang_*.png` | 29 grafik kontributor dosen per bidang metodologi | Unik (`3.071`) |

---

## Cara Menjalankan

1. **Clone repositori:**
   ```bash
   git clone https://github.com/bagasfebry/pemetaan-bidang-riset-dosen-ssd.git
   cd pemetaan-bidang-riset-dosen-ssd
   ```
2. **Siapkan paket R:** `tidyverse`, `rvest`, `xml2`, `chromote`, `ggplot2`, `scales`.
3. **Jalankan pipeline secara berurutan:**
   - `scraping_publikasi_dosen_ssmi.R` (atau gunakan file cadangan CSV bila terkena *rate-limit*/CAPTCHA Google Scholar).
   - `visualisasi_hasil_bydosen.R`
   - `visualisasi_hasil_bybidang.R`

---

## Keterbatasan & Rekomendasi Lanjutan

- **Validasi lintas sumber:** Integrasi DOI (`OpenAlex`, `Crossref`, `Scopus`, `SINTA`) untuk mengurangi duplikasi lintas bahasa, *missing metadata*, dan anomali tahun (misalnya tahun `1707` atau `> tahun berjalan + 1`).
- **Klasifikasi semantik:** Memperluas ekstraksi dari judul ke abstrak/*keywords* serta menyelaraskan jumlah kategori skrip (`26` vs `29` kategori) dan pola regex yang tumpang tindih.
