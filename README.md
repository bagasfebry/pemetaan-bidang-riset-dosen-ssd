# Ekstraksi dan Pemetaan Bidang Metodologi Riset Dosen Statistika dan Sains Data IPB University Berbasis Web Scraping Google Scholar

Repository ini berisi implementasi Mini Project mata kuliah **Pemrograman Statistika (STA2561)** — Program Studi Magister Statistika dan Sains Data, **IPB University** (2026). Proyek ini mengotomatisasi pengumpulan profil dan metadata publikasi Google Scholar dosen, melakukan deduplikasi dua tahap, memetakan judul publikasi ke bidang metodologi riset secara multi-label (berbantuan AI & regex), serta menyajikan visualisasi berbasis `ggplot2`.

* **Repository:** https://github.com/bagasfebry/pemetaan-bidang-riset-dosen-ssd
* **Sumber Direktori:** `https://stat.ipb.ac.id/faculty-member/` (30 dosen)

## 👥 Tim Penyusun

* **Bagas Febry Gunawan** — X1005261001
* **Cindy Mayesra Azahra** — M0501261062
* **Salvador Sarmento** — M0501261801

## 📁 Struktur Repository

```text
pemetaan-bidang-riset-dosen-ssd/
├── data/
│   ├── url_dosen.csv                           # Daftar URL profil dosen hasil crawling direktori
│   ├── publikasi_scholar_dosen_ssmi.csv        # Dataset publikasi full hasil scraping (4.763 baris)
│   └── publikasi_scholar_dosen_ssmi_unik.csv   # Dataset publikasi unik terdeduplikasi (3.071 baris)
├── img/
│   ├── Alur Kerja.png                          # Diagram alur kerja pemetaan metodologi riset
│   └── Output analisis * .png                  # Output analisis
├── script/
│   ├── scraping_publikasi_dosen_ssmi.R         # Crawling, scraping Google Scholar, deduplikasi & pemetaan
│   ├── visualisasi_hasil_bydosen.R             # Visualisasi & metrik karakteristik per dosen
│   └── visualisasi_hasil_bybidang.R            # Visualisasi tren, co-occurrence & kontributor bidang
├── Laporan_Pemetaan Bidang Riset Dosen SSD.pdf # Laporan Mini Project
└── README.md
```

## 🎯 Ringkasan Masalah & Tujuan

Metadata kepakaran metodologis dosen masih tersebar di profil Google Scholar, prosiding, dan repositori buku. Proyek ini bertujuan untuk:

1. Mengumpulkan metadata publikasi 30 dosen secara otomatis (web crawling + headless browser scraping) dengan fallback URL manual.
2. Membersihkan anomali, menangani missing values, dan melakukan deduplikasi dua tahap (`judul_key` & `meta_key`) untuk menghasilkan dataset per dosen (4.763 baris) dan publikasi unik (3.071 baris).
3. Melakukan ekstraksi multi-label berbasis regex (`stringr::str_detect()`) dengan kamus kata kunci berbantuan AI.
4. Menyajikan analisis bibliometrik (termasuk estimasi h-index) dan visualisasi kepakaran dosen serta tren bidang.

## ⚙️ Alur Kerja & Komponen Utama

![Alur Kerja Pemetaan Metodologi Riset Dosen](img/Alur%20Kerja.png)

1. **Crawling Direktori & Normalisasi URL** (`rvest`, `xml2`, `dplyr::rows_patch()`).
2. **Scraping Dinamis Google Scholar** (`chromote` headless, klik `#gsc_bpf_more`, jeda rate-limit, fallback CSV cadangan).
3. **Deduplikasi Dua Tahap** (`hapus_duplikasi()`): menyatukan 1.692 entri duplikat/kolaborasi (35,52%) menjadi 3.071 publikasi unik.
4. **Ekstraksi Multi-Label** (`petakan_metode_statistik()`): menghasilkan label `bidang_metode`, `jumlah_bidang`, dan matriks biner `metode_*`.
5. **Visualisasi & Agregasi** (`ggplot2`, `tidyr::separate_rows()`, `hitung_h_index()`, `plot_dosen_per_bidang()`).

## 📊 Hasil Analisis

### 👨‍🏫 A. Karakteristik Menurut Dosen (Dataset Per Dosen: 4.763 baris, 30 dosen)

* **Statistik utama:** Publikasi rata-rata **158,77** (median 144,0; rentang 29–393), sitasi rata-rata **849,33** (median 567,0; rentang 53–3.370), dan estimasi h-index rata-rata **11,77** (median 12,5; rentang 4–22).
* **Konsentrasi & korelasi:** 5 dosen paling produktif menyumbang **35,7%** entri publikasi dan 5 dosen bersitasi tertinggi menyumbang **45,4%** sitasi. Hubungan publikasi–sitasi kuat (Pearson $r = 0{,}796$; Spearman $\rho = 0{,}885$).
  <details>
  <summary>📊 <b>Lihat grafik: Peringkat Publikasi, Sitasi & Estimasi h-Index</b></summary>

  | Peringkat Publikasi | Total Sitasi & Estimasi h-Index |
  | :---: | :---: |
  | ![Peringkat Dosen Berdasarkan Jumlah Publikasi](img/dosen_1_total_publikasi.png) | ![Peringkat Dosen Berdasarkan Total Sitasi & Estimasi h-Index](img/dosen_2_total_sitasi_hindex.png) |

  </details>

* **Kuadran produktivitas vs dampak (median 144 pub & 567 sitasi):** **15 dosen** di Kuadran I (Tinggi–Tinggi) dan **15 dosen** di Kuadran III (Rendah–Rendah); 0 dosen di kuadran silang.

  <details>
  <summary>📊 <b>Lihat grafik: Peta Produktivitas vs. Dampak Sitasi Dosen</b></summary>

  | Produktivitas vs Sitasi |
  | :---: |
  | ![Peta Produktivitas vs. Dampak Sitasi Dosen](img/dosen_3_produktivitas_vs_sitasi.png) |

  </details>


* **Preferensi Top 1 per dosen:** Dominasi **Machine Learning** (11 dosen), **GLM & Regresi** (11 dosen), dan **Time Series & Forecasting** (4 dosen). Dosen muda cenderung lebih spesialis, sedangkan dosen senior lebih generalis.

  | Top 3 Bidang Utama Dosen Statistika dan Sains Data IPB |
  | :---: |
  | ![Top 3 Bidang Metodologi Utama per Dosen](img/dosen_4_top3_bidang_per_dosen.png) |


### 🔬 B. Karakteristik Menurut Bidang / Metodologi (Dataset Unik: 3.071 publikasi)

* **Cakupan klasifikasi:** **2.150 publikasi (70,01%)** terpetakan ke bidang spesifik; **921 publikasi (29,99%)** masuk *Lainnya / Umum*; **1.034 publikasi (33,67%)** bersifat multi-metode.
* **Bidang teratas:** GLM & Regresi (552; 18,0%), Machine Learning (430; 14,0%), Spatial, GIS & Geostatistika (266; 8,7%), Time Series & Forecasting (265; 8,6%), dan Clustering (224; 7,3%).
* **Dampak sitasi per publikasi tinggi (volume kecil):** Chemometrics & Bioinformatika (44,31), Rancangan Percobaan / DOE & Mixture (23,15), Big Data & Data Engineering (17,21), dan Data Mining (13,86).

  |Bidang Populer |
  | :---: |
  | ![Peringkat Bidang Metodologi Paling Banyak Diteliti](img/bidang_1_paling_banyak_diteliti.png) |

* **Tren & pertumbuhan (2020–2025 vs. 2014–2019):** Volume unik naik **55,50%** (746 → 1.160). Lonjakan terbesar pada **Machine Learning** (+182; +313,8%), **Clustering** (+87; +228,9%), **GLM & Regresi** (+66; +44,0%), dan **Text Analytics / NLP** (+350,0% persentase). Penurunan terjadi pada SAE (-24,4%), DOE/Mixture (-34,6%), Statistical Downscaling & Iklim (-10,2%), dan Nonparametrik & Spline (-19,0%).

  <details>
  <summary>📊 <b>Lihat grafik: Evolusi Tren (2010–2025) & Pertumbuhan Dua Periode</b></summary>

  | Tren Metodologi | Popularitas |
  | :---: | :---: |
  | ![Evolusi Tren Top 12 Bidang Metodologi Riset (2010–2025)](img/bidang_2_tren_metodologi.png) | ![Pertumbuhan Publikasi per Bidang (2020–2025 vs. 2014–2019)](img/bidang_3_popularitas.png) |

  </details>

* **Pemerataan dosen (dari 30 dosen):** Paling merata pada Machine Learning & Clustering (30/30), paling terkonsentrasi pada SQC (2/30) dan Data Visualization & Dashboard (3/30).

  <details>
  <summary>📊 <b>Lihat grafik: Minat Riset Dosen</b></summary>

  | Minat Riset Dosen |
  | :---: |
  | ![Jumlah Dosen yang Menekuni Setiap Bidang Metodologi](img/bidang_4_cakupan_dosen.png) |

  </details>

* **Kombinasi & co-occurrence:** Paling integratif: Nonparametrik & Spline (90,9% kombinasi) & Bayesian (88,3%). Pasangan terkuat: GLM & Regresi × Spatial, GIS & Geostatistika (94), GLM & Regresi × Machine Learning (65), dan Machine Learning × Time Series & Forecasting (48).

  <details>
  <summary>📊 <b>Lihat grafik: Kombinasi Multi-Metode & Matriks Co-occurrence</b></summary>

  | Persentase | Matriks Kombinas |
  | :---: | :---: |
  | ![Tingkat Kombinasi Multi-Metode per Bidang Publikasi](img/bidang_5_tunggal_vs_kombinasi.png) | ![Matriks Kombinasi (Co-occurrence) Top 12 Bidang Metodologi](img/bidang_6_cooccurrence_metode.png) |

  </details>

* **Kontributor Riset Setiap Bidang (29 Bidang Metodologi):**
  Grafik-grafik pada bagian ini dihasilkan secara otomatis melalui perulangan `plot_dosen_per_bidang()` untuk menelusuri distribusi keterlibatan dosen pada tiap bidang metodologi.

  - **Klaster merata & luas:** *Machine Learning* (771 keterlibatan; 30 dosen) dipimpin oleh Dr. Bagus Sartono (108; 14,0%), Prof. Dr. Ir. Khairil Anwar Notodiputro (58; 7,5%), dan Dr. Agus Mohamad Soleh (54; 7,0%).
  - **Pilar klasik dominan:** *GLM & Regresi* (918 keterlibatan; 29 dosen) dipimpin oleh Prof. Dr. Ir. Anik Djuraidah (89; 9,7%), Prof. Dr. Ir. Muhammad Nur Aidi (77; 8,4%), dan Prof. Dr. Anang Kurnia (74; 8,1%).
  - **Konsentrasi tinggi / risiko regenerasi:** *Small Area Estimation (SAE)* (261 keterlibatan; 18 dosen) sangat bertumpu pada Prof. Dr. Anang Kurnia (71; 27,2%), Prof. Dr. Ir. Khairil Anwar Notodiputro (67; 25,7%), dan Dr. Kusman Sadik (40; 15,3%).

    <summary>📂 <b>Lihat seluruh 29 grafik minat dosen per bidang/metodologi (klik untuk membuka)</b></summary>

    | No | Bidang/Metodologi | Tautan Gambar |
    | :---: | :--- | :--- |
    | 1 | GLM dan Regresi | [Klik di sini](img/bidang_7_penekun_1.png) |
    | 2 | Mixed/Multilevel Models | [Klik di sini](img/bidang_7_penekun_2.png) |
    | 3 | Data Panel dan Ekonometrika | [Klik di sini](img/bidang_7_penekun_3.png) |
    | 4 | Nonparametrik dan Spline | [Klik di sini](img/bidang_7_penekun_4.png) |
    | 5 | SEM, PLS dan Path Analysis | [Klik di sini](img/bidang_7_penekun_5.png) |
    | 6 | Small Area Estimation (SAE) | [Klik di sini](img/bidang_7_penekun_6.png) |
    | 7 | Spatial, GIS dan Geostatistika | [Klik di sini](img/bidang_7_penekun_7.png) |
    | 8 | Time Series dan Forecasting | [Klik di sini](img/bidang_7_penekun_8.png) |
    | 9 | Statistical Downscaling dan Iklim | [Klik di sini](img/bidang_7_penekun_9.png) |
    | 10 | Machine Learning | [Klik di sini](img/bidang_7_penekun_10.png) |
    | 11 | Data Mining | [Klik di sini](img/bidang_7_penekun_11.png) |
    | 12 | Clustering | [Klik di sini](img/bidang_7_penekun_12.png) |
    | 13 | Multivariat | [Klik di sini](img/bidang_7_penekun_13.png) |
    | 14 | Big Data dan Data Engineering | [Klik di sini](img/bidang_7_penekun_14.png) |
    | 15 | Data Visualization dan Dashboard | [Klik di sini](img/bidang_7_penekun_15.png) |
    | 16 | Text Analytics/NLP | [Klik di sini](img/bidang_7_penekun_16.png) |
    | 17 | Aktuaria, Asuransi dan Keuangan | [Klik di sini](img/bidang_7_penekun_17.png) |
    | 18 | Regularization (Lasso/Ridge) | [Klik di sini](img/bidang_7_penekun_18.png) |
    | 19 | Uji Hipotesis dan Seleksi Peubah | [Klik di sini](img/bidang_7_penekun_19.png) |
    | 20 | Bayesian | [Klik di sini](img/bidang_7_penekun_20.png) |
    | 21 | Survival Analysis | [Klik di sini](img/bidang_7_penekun_21.png) |
    | 22 | Extreme Value, Copula dan Distribusi | [Klik di sini](img/bidang_7_penekun_22.png) |
    | 23 | Outlier, Imputasi dan Robust | [Klik di sini](img/bidang_7_penekun_23.png) |
    | 24 | Rancangan Percobaan (DOE/Mixture) | [Klik di sini](img/bidang_7_penekun_24.png) |
    | 25 | Sampling dan Survei | [Klik di sini](img/bidang_7_penekun_25.png) |
    | 26 | Simulasi, Optimasi, dan Stokastik | [Klik di sini](img/bidang_7_penekun_26.png) |
    | 27 | Statitical Quality Control (SQC) | [Klik di sini](img/bidang_7_penekun_27.png) |
    | 28 | Chemometrics dan Bioinformatika | [Klik di sini](img/bidang_7_penekun_28.png) |
    | 29 | Validitas, Survei dan Psikometrika | [Klik di sini](img/bidang_7_penekun_29.png) |

## ⚠️ Keterbatasan & Rekomendasi

* **Validasi sumber:** Tambahkan cross-check berbasis DOI (OpenAlex, Crossref, Scopus, SINTA) untuk mengurangi duplikasi lintas bahasa & CAPTCHA Google Scholar.
* **Kualitas teks & skema:** Perluas ekstraksi ke abstrak/keywords, perbaiki normalisasi UTF-8 sejak impor, dan harmonisasikan jumlah kategori skrip (26/27 vs 29 kategori).
