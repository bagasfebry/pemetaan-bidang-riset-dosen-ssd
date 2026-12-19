install.packages(c("chromote", "rvest", "dplyr", "tidyr", "stringr", "xml2"))

library(chromote)
library(rvest)
library(dplyr)
library(tidyr)
library(stringr)
library(xml2)


# 1. FUNGSI BANTU & SCRAPING GOOGLE SCHOLAR

# Fungsi bantu akses url dan ekstrak teks aman dari error UTF-8
safe_text <- function(nodes, css) {
  txt <- nodes |> html_element(css) |> html_text(trim = TRUE)
  iconv(txt, from = "", to = "UTF-8", sub = "")
}

# Fungsi baca halaman dengan aman
fetch_page <- function(url) {
  tryCatch(
    read_html(url),
    error = function(e) {
      message("  -> Gagal membaca: ", url, " (", conditionMessage(e), ")")
      NULL
    }
  )
}

# Fungsi utama untuk scraping 1 profil Google Scholar
scrape_scholar_dosen <- function(url, b, nama_dosen = NA_character_, delay_click = 3) {
  # Abaikan jika URL kosong atau NA
  if (is.na(url) || !nzchar(trimws(url))) {
    message("Melewati: URL kosong.")
    return(tibble())
  }
  
  tryCatch({
    message("Membuka: ", url)
    b$Page$navigate(url)
    b$Page$loadEventFired()
    Sys.sleep(2) # Tunggu render awal selesai
    
    # Loop klik "Show More" sampai tombol disabled
    repeat {
      is_disabled <- b$Runtime$evaluate("
        (() => {
          const btn = document.querySelector('#gsc_bpf_more');
          if (!btn) return true;
          return btn.disabled || btn.hasAttribute('disabled');
        })()
      ")$result$value
      
      if (isTRUE(is_disabled)) {
        message("  -> Semua publikasi telah dimuat.")
        break
      }
      
      message("  -> Mengklik Show More...")
      b$Runtime$evaluate("document.querySelector('#gsc_bpf_more').click();")
      Sys.sleep(delay_click)
    }
    
    # Ambil HTML dan parsing
    html <- b$Runtime$evaluate("document.documentElement.outerHTML")$result$value
    page <- read_html(html, encoding = "UTF-8")
    card <- page |> html_elements(".gsc_a_tr")
    
    if (length(card) == 0) {
      message("  -> Tidak ada publikasi ditemukan (atau terkena CAPTCHA).")
      return(tibble())
    }
    
    # Jika nama_dosen tidak diisi di argumen, ambil otomatis dari profil Scholar
    if (is.na(nama_dosen)) {
      nama_dosen <- page |> html_element("#gsc_prf_in") |> html_text(trim = TRUE) |>
        iconv(from = "", to = "UTF-8", sub = "")
    }
    
    # Ekstrak penulis dan penerbit dengan aman
    penulis <- vapply(card, function(x) {
      g <- x |> html_elements(".gs_gray") |> html_text(trim = TRUE)
      if (length(g) >= 1) iconv(g[1], to = "UTF-8", sub = "") else NA_character_
    }, character(1))
    
    penerbit <- vapply(card, function(x) {
      g <- x |> html_elements(".gs_gray") |> html_text(trim = TRUE)
      if (length(g) >= 2) iconv(g[2], to = "UTF-8", sub = "") else NA_character_
    }, character(1))
    
    hrefs <- card |> html_element("a.gsc_a_at") |> html_attr("href")
    
    tibble(
      nama_dosen  = nama_dosen,
      url_scholar = url,
      judul       = safe_text(card, "a.gsc_a_at"),
      penulis     = penulis,
      penerbit    = penerbit,
      sitasi      = safe_text(card, "a.gsc_a_ac"),
      tahun       = safe_text(card, ".gsc_a_y span"),
      link        = ifelse(is.na(hrefs), NA_character_, paste0("https://scholar.google.com", hrefs))
    )
  }, error = function(e) {
    message("  -> ERROR pada ", url, ": ", conditionMessage(e))
    tibble()
  })
}

# 2. FUNGSI PREPROCESSING & FEATURE ENGINEERING
# Fungsi 1: Menghilangkan Duplikasi (Judul Persis & Metadata Lintas Bahasa)
hapus_duplikasi <- function(df) {
  gabung_unik <- function(x) {
    vals <- unique(str_trim(x[!is.na(x) & nzchar(str_trim(x))]))
    if (length(vals) == 0) NA_character_ else paste(vals, collapse = "; ")
  }
  
  ambil_pertama_valid <- function(x) {
    vals <- x[!is.na(x) & nzchar(str_trim(as.character(x)))]
    if (length(vals) == 0) x[1] else vals[1]
  }
  
  df_prep <- df |>
    mutate(
      judul_key    = str_to_lower(str_squish(judul)),
      penulis_key  = str_to_lower(str_squish(penulis)),
      penerbit_key = str_to_lower(str_squish(penerbit)),
      tahun_key    = str_trim(as.character(tahun)),
      sitasi_num   = suppressWarnings(as.numeric(sitasi)),
      panjang_pen  = nchar(replace_na(penulis, "")),
      meta_lengkap = !is.na(penulis_key) & nzchar(penulis_key) &
        !is.na(penerbit_key) & nzchar(penerbit_key) &
        !is.na(tahun_key) & nzchar(tahun_key),
      meta_key     = ifelse(
        meta_lengkap,
        paste(penulis_key, penerbit_key, tahun_key, sep = " | "),
        paste0("unik_", row_number())
      )
    ) |>
    # Prioritaskan sitasi tertinggi, lalu teks penulis yang paling lengkap
    arrange(desc(sitasi_num), desc(panjang_pen))
  
  # Tahap 1: Gabungkan profil dosen pada judul yang sama persis
  tahap_1 <- df_prep |>
    group_by(judul_key) |>
    summarise(
      nama_dosen  = gabung_unik(nama_dosen),
      url_scholar = gabung_unik(url_scholar),
      judul       = ambil_pertama_valid(judul),
      penulis     = ambil_pertama_valid(penulis),
      penerbit    = ambil_pertama_valid(penerbit),
      sitasi      = ambil_pertama_valid(sitasi),
      tahun       = ambil_pertama_valid(tahun),
      link        = gabung_unik(link),
      sitasi_num  = first(sitasi_num),
      panjang_pen = first(panjang_pen),
      meta_key    = first(meta_key),
      .groups     = "drop"
    ) |>
    arrange(desc(sitasi_num), desc(panjang_pen))
  
  # Tahap 2: Gabungkan profil dosen pada duplikasi lintas bahasa (metadata identik)
  tahap_2 <- tahap_1 |>
    group_by(meta_key) |>
    summarise(
      nama_dosen  = gabung_unik(nama_dosen),
      url_scholar = gabung_unik(url_scholar),
      judul       = ambil_pertama_valid(judul),
      penulis     = ambil_pertama_valid(penulis),
      penerbit    = ambil_pertama_valid(penerbit),
      sitasi      = ambil_pertama_valid(sitasi),
      tahun       = ambil_pertama_valid(tahun),
      link        = gabung_unik(link),
      .groups     = "drop"
    ) |>
  mutate(
    jumlah_dosen_scholar = ifelse(
      is.na(nama_dosen) | !nzchar(nama_dosen),
      0L,
      str_count(nama_dosen, ";") + 1L
    )
  )
  
  tahap_2
}

# Fungsi 2: Memetakan Bidang / Metode Statistik (27 Kategori)
# Pemetaan metode statistik menggunakan bantuan AI dalam text mining metode statistik dari judul publikasi secara unik
petakan_metode_statistik <- function(df, buat_kolom_biner = TRUE) {
  kamus_metode <- c(
    # 1. Pemodelan Regresi, Ekonometrika & Jalur
    "GLM & Regresi"                        = "\\bglm\\b|\\bgam\\b|generalized linear|regresi|regression|logistik|logistic|poisson|probit|tobit|quantile|kuantil",
    "Mixed / Multilevel Models"            = "mixed model|linear mixed|\\blmm\\b|\\bglmm\\b|multilevel|hierarchical linear|\\bhlm\\b|model campuran|longitudinal|data longitudinal",
    "Data Panel & Ekonometrika"            = "data panel|panel data|ekonometrika|econometric|fixed effect|random effect|granger|kointegrasi|cointegration|intervention|intervensi|causality|kausalitas",
    "Nonparametrik & Spline"               = "nonparametrik|nonparametric|non-parametric|spline|kernel|loess|wavelet|fourier|\\bmars\\b",
    "SEM, PLS & Path Analysis"             = "structural equation|persamaan struktural|\\bpls-sem\\b|\\bsem-pls\\b|\\bpls\\b|partial least square|path analysis|analisis jalur|mediasi|mediation|moderasi|moderation|confirmatory composite",
    
    # 2. Spasial, Waktu, Iklim & SAE
    "Small Area Estimation (SAE)"          = "\\bsae\\b|small area|pendugaan area kecil|area kecil|fay-herriot",
    "Spatial, GIS & Geostatistika"         = "\\bgwr\\b|\\bgwm\\b|geographically weighted|spasial|spatial|geostatistic|krig+ing|moran|autokorelasi spasial|webgis|\\bgis\\b|sistem informasi geografis|peta tematik|inverse distance|invers distance|remote sensing|penginderaan jauh",
    "Time Series & Forecasting"            = "time series|deret waktu|\\barima\\b|\\bsarima\\b|gstarima|\\barch\\b|\\bgarch\\b|\\bvar\\b|\\bvecm\\b|vector error correction|transfer function|dynamic factor|autoregressive|moving average|forecast|peramalan|smoothing|pemulusan eksponensial|holt-winters|kalman",
    "Statistical Downscaling & Iklim"      = "downscaling|rainfall|curah hujan|iklim|climate|el nino|la nina|kekeringan|drought",
    
    # 3. Machine Learning, Data Mining, Clustering & Multivariat (Terpisah)
    "Machine Learning"                     = "machine learning|deep learning|pembelajaran mesin|random forest|\\bsvm\\b|support vector|neural network|jaringan saraf|\\bann\\b|\\bcnn\\b|\\blstm\\b|\\bgru\\b|transformer|xgboost|lightgbm|catboost|gradient boosting|adaboost|decision tree|pohon keputusan|\\bchaid\\b|\\bcart\\b|c4\\.5|c5\\.0|\\bid3\\b|naive bayes|\\bknn\\b|k-nearest|super learner|ensemble|klasifikasi|classification|\\bsmote\\b|oversampling|undersampling|\\bshap\\b|explainable|\\bxai\\b|dimensionality reduction",
    "Data Mining & Clustering"             = "cluster|klaster|gerombol|\\bk-means\\b|\\bk-medoids\\b|k-prototype|k-prototypes|\\bgower\\b|dbscan|hierarchical clustering|agglomerative|fuzzy c-means|\\bfcm\\b|self-organizing map|\\bsom\\b|data mining|penggalian data|knowledge discovery|\\bkdd\\b|association rule|aturan asosiasi|apriori|fp-growth|market basket|keranjang belanja|frequent itemset|sequential pattern|recommender|sistem rekomendasi|collaborative filtering",
    "Multivariat"                          = "multivariat|multivariate|peubah ganda|\\bpca\\b|\\bgpca\\b|principal component|komponen utama|biplot|analisis faktor|factor analysis|\\bmanova\\b|\\bmancova\\b|diskriminan|discriminant|korelasi kanonik|canonical correlation|multidimensional scaling|\\bmds\\b|korespondensi|correspondence analysis|procrustes|konjoin|conjoint|independent component|\\bica\\b|dimensionality reduction|reduksi dimensi|similarity|kemiripan|confirmatory composite",
    
    # 4. Pilar Spesifik Big Data & Data Science
    "Data Engineering, Data Visualization & Dashboard" = "big data|web scraping|crawling|hadoop|spark|mapreduce|nosql|data warehouse|data lake|\\betl\\b|streaming data|real-time data|cloud computing|cloud storage|berbasis cloud|\\biot\\b|internet of things|kompresi data|data compression|data science framework|sains data|citra digital|image processing|pengolahan citra|computer vision|sociogram|jaringan sosial|dashboard|shinydashboard|visualisasi|visualization|lasagna plot|spaghetti plot|infografis|infographic|business intelligence",
    "Text Analytics / NLP"                 = "text mining|text analytics|\\bnlp\\b|natural language|sentiment|sentimen|topic model|\\blda\\b|bertopic|twitter|media sosial|ulasan|review",
    
    
    # 5. Seleksi Peubah, Inferensi, Simulasi & Eksperimen
    "Regularization (Lasso/Ridge)"         = "\\blasso\\b|\\bridge\\b|elastic net|regulariz|penalized|\\bscad\\b",
    "Uji Hipotesis & Seleksi Peubah"       = "variable selection|feature selection|seleksi peubah|seleksi variabel|stepwise|forward selection|backward elimination|best subset|model selection|pemilihan model|model averaging|heredity|normality|uji kenormalan|normalitas|mann-whitney|wilcoxon|kruskal-wallis|chi-square|khi-kuadrat",
    "Bayesian"                             = "bayes|bayesian|\\bmcmc\\b|gibbs|prior|posterior",
    "Survival Analysis"                    = "survival|ketahanan hidup|uji hidup|daya tahan|cox proportional|kaplan|hazard",
    "Extreme Value, Copula & Distribusi"   = "copula|distribusi|distribution|weibull|gamma|lognormal|pareto|extreme value|\\bgev\\b|\\bgpd\\b|nilai ekstrem|ekstrem|extreme data",
    "Outlier, Imputasi & Robust"           = "outlier|pencilan|anomaly|anomali|imputasi|imputation|missing value|missing data|robust|kekar|winsoriz|boxplot",
    "Rancangan Percobaan (DOE/Mixture)"    = "rancangan percobaan|perancangan dan percobaan|experimental design|\\banova\\b|sidik ragam|split plot|faktorial|factorial|response surface|permukaan respon|mixture (experiment|design)|rancangan campuran|optimal design|[ivda]-optimal|optimal blocking|box-behnken|central composite|orthogonal|taguchi|blok lengkap|\\bral\\b|\\brak\\b|rancangan acak|\\bammi\\b|respon ganda|multi-response",
    "Sampling & Survei"                    = "\\bsampling\\b|penarikan contoh|survei|survey|bootstrap|jackknife|resampling|propensity score|validitas|reliabilitas|\\birt\\b|item response|rasch|skala likert|indeks kepuasan|customer satisfaction index|importance performance analysis|servqual|theory of planned behavior|technology acceptance model",
    "Simulasi, Optimasi & Stokastik"       = "simulasi|simulation|monte carlo|markov|antrian|queuing|optimasi|optimization|algoritma genetika|genetic algorithm|cuckoo search",
    "Statistical Quality Control (SQC)"    = "control chart|peta kendali|bagan kendali|six sigma|quality control|pengendalian kualitas|kapabilitas proses|process capability",
    
    # 6. Terapan Khusus
    "Aktuaria, Asuransi & Keuangan"        = "aktuaria|actuarial|asuransi|insurance|premi|premium|klaim|claim|mortalitas|mortality|dana pensiun|pension|value at risk|expected shortfall|volatilitas|volatility|return saham|stock return|stock market|portofolio|portfolio|option pricing|black-scholes|ta'awun",
    "Chemometrics & Bioinformatika"        = "chemometric|kemometrik|\\bnir\\b|near-infrared|spectroscop|spektroskopi|spectral|\\bqtl\\b|\\bgwas\\b|genom|mikroarray|microarray|bioinformatik|metabolomic|metabolit|omics|system(s)? biology|chromatogram|genetic parameter"
  )
  
  # Matriks deteksi (baris = judul, kolom = bidang)
  matriks_deteksi <- sapply(kamus_metode, function(pola) {
    as.integer(str_detect(replace_na(df$judul, ""), regex(pola, ignore_case = TRUE)))
  })
  
  if (is.null(dim(matriks_deteksi))) {
    matriks_deteksi <- matrix(matriks_deteksi, nrow = nrow(df))
    colnames(matriks_deteksi) <- names(kamus_metode)
  }
  
  # Gabungkan semua bidang yang cocok per publikasi (multi-label)
  bidang_gabungan <- apply(matriks_deteksi, 1, function(baris) {
    cocok <- names(kamus_metode)[baris == 1]
    if (length(cocok) == 0) "Lainnya / Umum" else paste(cocok, collapse = "; ")
  })
  
  hasil <- df |>
    mutate(
      bidang_metode = bidang_gabungan,
      jumlah_bidang = rowSums(matriks_deteksi)
    )
  
  if (buat_kolom_biner) {
    df_biner <- as_tibble(matriks_deteksi) |>
      rename_with(~ paste0("metode_", str_to_lower(str_replace_all(.x, "[^a-zA-Z0-9]+", "_"))))
    hasil <- bind_cols(hasil, df_biner)
  }
  
  hasil
}

# 3. EKSEKUSI CRAWLING
seed_url <- "https://stat.ipb.ac.id/faculty-member/"
delay <- 1

# 1: Ambil semua URL profil dosen (/team/...)
message("Mengambil daftar profil dosen dari: ", seed_url)
main_page <- fetch_page(seed_url)

if (is.null(main_page)) stop("Gagal mengakses halaman utama faculty-member.")

all_hrefs <- main_page |> html_elements("a") |> html_attr("href")
all_hrefs <- all_hrefs[!is.na(all_hrefs) & nzchar(trimws(all_hrefs))]

all_links <- url_absolute(all_hrefs, seed_url)
all_links <- sub("[#?].*$", "", all_links)

# Filter khusus halaman profil dosen (pola /team/<slug>/)
profile_urls <- unique(all_links[grepl("^https?://stat\\.ipb\\.ac\\.id/team/[^/]+/?$", all_links)])
message("Ditemukan ", length(profile_urls), " halaman profil dosen.\n")

# 2: Kunjungi tiap profil & ekstrak URL Google Scholar
results <- list()

for (i in seq_along(profile_urls)) {
  url <- profile_urls[i]
  message("[", i, "/", length(profile_urls), "] Memeriksa: ", url)
  
  page <- fetch_page(url)
  if (is.null(page)) next
  
  # Ambil nama dosen dari tag <title> atau <h1>
  nama <- page |> html_element("h1") |> html_text2()
  if (length(nama) == 0 || is.na(nama) || !nzchar(trimws(nama))) {
    nama <- page |> html_element("title") |> html_text2()
    nama <- sub("\\s*-\\s*stat\\.ipb\\.ac\\.id.*$", "", nama, ignore.case = TRUE)
  }
  
  # Ambil semua elemen tautan di halaman profil
  a_nodes <- page |> html_elements("a")
  hrefs <- a_nodes |> html_attr("href")
  texts <- a_nodes |> html_text2()
  
  # Cari berdasarkan domain scholar.google atau teks "Google Scholar"
  idx <- which(
    grepl("scholar\\.google", hrefs, ignore.case = TRUE) |
      grepl("google\\s*scholar", texts, ignore.case = TRUE)
  )
  
  scholar_url <- NA_character_
  if (length(idx) > 0) {
    kandidat <- hrefs[idx]
    kandidat <- kandidat[!is.na(kandidat) & grepl("^https?://", kandidat, ignore.case = TRUE)]
    if (length(kandidat) > 0) scholar_url <- kandidat[1]
  }
  
  results[[length(results) + 1L]] <- tibble(
    no = i,
    nama_dosen = trimws(nama),
    url_profil = url,
    url_google_scholar = scholar_url
  )
  
  Sys.sleep(delay)
}

# 3: Gabungkan hasil
hasil_scholar <- bind_rows(results)

# 4: Cek dosen dengan link Google Scholar NA
hasil_scholar %>%
  filter(is.na(url_google_scholar))

# 5: Tambah link Google Scholar secara manual dari dosen yang tidak memiliki link Google Scholar pada "https://stat.ipb.ac.id/faculty-member/"
url_tambahan <- c("https://scholar.google.com/citations?user=ewONhWgAAAAJ&hl=en", 
                  "https://scholar.google.com/citations?hl=en&user=imqWM7AAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=RW2WBasAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=aGeo7BoAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=_awjnOEAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=M_byrE0AAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=z_Ozj8QAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=RMgC8YUAAAAJ",
                  "https://scholar.google.com/citations?hl=en&user=vNqK4AUAAAAJ", 
                  "https://scholar.google.com/citations?hl=en&user=QEReLYcAAAAJ")

# 1. Buat tibble identifier dari baris yang masih NA, lalu pasangkan dengan url_tambahan
tambahan_url <- hasil_scholar %>%
  filter(is.na(url_google_scholar)) %>%
  select(no) %>%
  mutate(url_google_scholar = url_tambahan)

# 2. Isi NA pada hasil_scholar berdasarkan kolom 'no'
hasil_scholar <- hasil_scholar %>%
  rows_patch(tambahan_url, by = "no", unmatched = "ignore")

daftar_dosen <- hasil_scholar %>%
  mutate(
    url_scholar = trimws(url_google_scholar),
    url_google_scholar = if_else(
      grepl("[?&]user=", url_scholar),
      paste0(
        "https://scholar.google.com/citations?user=",
        sub(".*[?&]user=([^&]+).*", "\\1", url_scholar),
        "&hl=id"
      ),
      url_scholar
    )
  ) %>%
  select(-url_scholar)

print(daftar_dosen)
write.csv(
  daftar_dosen,
  "D:\\00. S2 SSD IPB\\Bahan Ajar\\SEM 1\\Pemrograman Statistika\\UAS\\url_dosen.csv",
  row.names = FALSE
)

# 4. EKSEKUSI SCRAPING & PEMROSESAN DATA

# Buka 1 sesi browser untuk seluruh iterasi
b <- ChromoteSession$new()
list_hasil <- vector("list", nrow(daftar_dosen))

for (i in seq_len(nrow(daftar_dosen))) {
  message("\n[", i, "/", nrow(daftar_dosen), "] ", daftar_dosen$nama_dosen[i])
  
  list_hasil[[i]] <- scrape_scholar_dosen(
    url        = daftar_dosen$url_google_scholar[i],
    b          = b,
    nama_dosen = daftar_dosen$nama_dosen[i]
  )
  
  # Jeda antar dosen agar tidak diblokir / terkena CAPTCHA Google Scholar
  Sys.sleep(5)
}

# Tutup browser
b$close()

# Gabungkan semua hasil, petakan bidang/metode
semua_publikasi <- bind_rows(list_hasil) |>
  petakan_metode_statistik(buat_kolom_biner = TRUE)

semua_publikasi <- semua_publikasi %>%
  mutate(
    sitasi = as.integer(sitasi),
    tahun  = as.integer(tahun)
  )

write.csv(
  semua_publikasi,
  "D:\\00. S2 SSD IPB\\Bahan Ajar\\SEM 1\\Pemrograman Statistika\\UAS\\publikasi_scholar_dosen_ssmi.csv",
  row.names = FALSE
)

unik_publikasi <- bind_rows(list_hasil) |>
  hapus_duplikasi() |>
  petakan_metode_statistik(buat_kolom_biner = TRUE)

unik_publikasi <- unik_publikasi %>%
  mutate(
    sitasi = as.integer(sitasi),
    tahun  = as.integer(tahun)
  )

write.csv(
  unik_publikasi,
  "D:\\00. S2 SSD IPB\\Bahan Ajar\\SEM 1\\Pemrograman Statistika\\UAS\\publikasi_scholar_dosen_ssmi_unik.csv",
  row.names = FALSE
)


#karena keblock, jadi import
semua_publikasi<-read.csv("C:\\Users\\Vivobook\\Downloads\\semua_publikasi_dosen_stat_ipb.csv")
tes <- semua_publikasi |>
  petakan_metode_statistik(buat_kolom_biner = TRUE)
semua_publikasi <- semua_publikasi %>%
  mutate(
    sitasi = as.integer(sitasi),
    tahun  = as.integer(tahun)
  )
write.csv(
  tes,
  "D:\\00. S2 SSD IPB\\Bahan Ajar\\SEM 1\\Pemrograman Statistika\\UAS\\publikasi_scholar_dosen_ssmi.csv",
  row.names = FALSE
)
