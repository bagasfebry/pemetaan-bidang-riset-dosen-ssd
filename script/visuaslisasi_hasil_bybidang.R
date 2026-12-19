# ==============================================================================
# Analisis Karakteristik Bidang Publikasi Dosen Statistika & Sains Data IPB
# Menurut Publikasi di Google Scholar
# ==============================================================================

# 1. Baca & Siapkan Data
df_raw_bidang <- read.csv("publikasi_scholar_dosen_ssmi_unik.csv") %>%
  mutate(
    id_publikasi = row_number(),
    sitasi_clean = replace_na(sitasi, 0),
    tahun_clean  = if_else(tahun >= 1980 & tahun <= 2026, tahun, NA_real_)
  )

df_long_bidang <- df_raw_bidang %>%
  select(id_publikasi, nama_dosen, tahun_clean, sitasi_clean, jumlah_bidang, bidang_metode) %>%
  separate_rows(bidang_metode, sep = ";") %>%
  mutate(
    bidang_metode = str_trim(bidang_metode),
    bidang_metode = if_else(is.na(bidang_metode) | bidang_metode == "",
                            "Lainnya / Umum", bidang_metode)
  ) %>%
  distinct(id_publikasi, bidang_metode, .keep_all = TRUE)

# Subset khusus bidang metodologi spesifik (mengeluarkan "Lainnya / Umum")
df_metode_bidang <- df_long_bidang %>%
  filter(bidang_metode != "Lainnya / Umum")

# Ringkasan Metrik per Bidang
ringkasan_bidang <- df_metode_bidang %>%
  group_by(bidang_metode) %>%
  summarise(
    total_pub    = n(),
    jml_dosen    = n_distinct(nama_dosen),
    total_sitasi = sum(sitasi_clean),
    rata_sitasi  = mean(sitasi_clean),
    .groups      = "drop"
  ) %>%
  mutate(persen_pub = total_pub / nrow(df_raw_bidang) * 100)

# Ringkasan Metrik per Bidang per Dosen
ringkasan_bidang_dosen <- df_metode_bidang %>%
  separate_rows(nama_dosen, sep = ";") %>%
  mutate(
    nama_dosen = str_trim(nama_dosen)
  ) %>%
  group_by(bidang_metode) %>%
  summarise(
    total_pub    = n(),
    jml_dosen    = n_distinct(nama_dosen),
    total_sitasi = sum(sitasi_clean),
    rata_sitasi  = mean(sitasi_clean),
    .groups      = "drop"
  ) %>%
  mutate(persen_pub = total_pub / nrow(df_raw_bidang) * 100)

# ==============================================================================
# GRAFIK 1: Bidang Publikasi Paling Banyak Diteliti (Volume & Persentase)
# ==============================================================================
p_bidang_pub <- ringkasan_bidang %>%
  ggplot(aes(x = total_pub, y = reorder(bidang_metode, total_pub))) +
  geom_col(fill = "#2b8cbe", width = 0.75) +
  geom_text(aes(label = sprintf("%s (%.1f%%)", comma(total_pub), persen_pub)),
            hjust = -0.1, size = 2.7) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.22))) +
  labs(
    title = "Peringkat Bidang Metodologi Paling Banyak Diteliti",
    subtitle = "Persentase dihitung terhadap total seluruh publikasi (tidak termasuk 'Lainnya / Umum')",
    x = "Jumlah Publikasi",
    y = NULL
  ) +
  theme_minimal(base_size = 9)

print(p_bidang_pub)
ggsave("img\\bidang_1_paling_banyak_diteliti.png", p_bidang_pub, width = 11, height = 8.5, dpi = 300)

# ==============================================================================
# GRAFIK 2: Tren Perkembangan Top 12 Bidang Metodologi per Tahun (2010–2025)
# ==============================================================================
# Insight: Melihat pergeseran tren dari metode klasik ke metode modern

top12_metode <- df_metode_bidang %>%
  count(bidang_metode, sort = TRUE) %>%
  slice_head(n = 12) %>%
  pull(bidang_metode)

p_tren <- df_metode_bidang %>%
  filter(bidang_metode %in% top12_metode,
         tahun_clean >= 2010, tahun_clean <= 2025) %>%
  count(tahun_clean, bidang_metode) %>%
  mutate(bidang_metode = factor(bidang_metode, levels = top12_metode)) %>%
  ggplot(aes(x = tahun_clean, y = n)) +
  geom_area(fill = "#2b8cbe", alpha = 0.25) +
  geom_line(color = "#08519c", linewidth = 0.9) +
  geom_point(color = "#08519c", size = 1.4) +
  facet_wrap(~ bidang_metode, ncol = 4, scales = "free_y") +
  scale_x_continuous(breaks = seq(2010, 2025, 3)) +
  labs(
    title = "Perkembangan Tren Top 12 Bidang Metodologi Riset (2010–2025)",
    subtitle = "Jumlah publikasi per tahun (skala sumbu Y disesuaikan tiap bidang)",
    x = "Tahun Publikasi",
    y = "Jumlah Publikasi"
  ) +
  theme_minimal(base_size = 12) +
  theme(strip.text = element_text(face = "bold"))

print(p_tren)
ggsave("img\\bidang_2_tren_metodologi.png", p_tren, width = 12, height = 8, dpi = 300)

# ==============================================================================
# GRAFIK 3: Pergeseran Tren — Bidang Populer (2020–2025 vs. 2014–2019)
# Insight: Mengukur pertumbuhan publikasi tiap bidang dalam 2 periode 6 tahunan
# ==============================================================================
df_tumbuh <- df_metode_bidang %>%
  filter(tahun_clean >= 2014, tahun_clean <= 2025) %>%
  mutate(periode = if_else(tahun_clean <= 2019, "p_lama", "p_baru")) %>%
  count(bidang_metode, periode) %>%
  pivot_wider(names_from = periode, values_from = n, values_fill = 0) %>%
  filter((p_lama + p_baru) >= 20) %>%
  mutate(
    selisih = p_baru - p_lama,
    status  = if_else(selisih >= 0, "Meningkat", "Menurun")
  )

p_tumbuh <- df_tumbuh %>%
  ggplot(aes(x = selisih, y = reorder(bidang_metode, selisih), fill = status)) +
  geom_col(width = 0.75) +
  geom_vline(xintercept = 0, color = "grey30", linewidth = 0.6) +
  geom_text(
    aes(label = sprintf("%+d (%d -> %d)", selisih, p_lama, p_baru),
        hjust = if_else(selisih >= 0, -0.08, 1.08)),
    size = 2.6
  ) +
  scale_fill_manual(values = c("Meningkat" = "#2ca25f", "Menurun" = "#de2d26"),
                    name = "Arah Tren") +
  scale_x_continuous(expand = expansion(mult = c(0.25, 0.3))) +
  labs(
    title = "Pertumbuhan Publikasi per Bidang: 2020–2025 vs. 2014–2019",
    subtitle = "Label menunjukkan selisih jumlah publikasi serta perbandingan (periode lama -> periode baru)",
    x = "Perubahan Jumlah Publikasi",
    y = NULL
  ) +
  theme_minimal(base_size = 9) +
  theme(legend.position = "bottom")

print(p_tumbuh)
ggsave("img\\bidang_3_popularitas.png", p_tumbuh, width = 11.5, height = 8, dpi = 300)

# ==============================================================================
# GRAFIK 4: Cakupan Bidang — Berapa Banyak Dosen yang Menekuni Tiap Bidang?
# ==============================================================================
p_bidang_dosen <- ringkasan_bidang_dosen %>%
  ggplot(aes(x = jml_dosen, y = reorder(bidang_metode, jml_dosen), color = total_pub)) +
  geom_segment(aes(x = 0, xend = jml_dosen,
                   y = reorder(bidang_metode, jml_dosen),
                   yend = reorder(bidang_metode, jml_dosen)),
               linewidth = 0.8) +
  geom_point(size = 3.5) +
  geom_text(aes(label = paste0(jml_dosen, " dosen")),
            hjust = -0.2, size = 2.7, color = "black") +
  scale_color_gradient(low = "#bae4bc", high = "#0868ac", name = "Total\nPublikasi") +
  scale_x_continuous(limits = c(0, 35), breaks = seq(0, 30, 5)) +
  labs(
    title = "Jumlah Dosen yang Menekuni Setiap Bidang Metodologi",
    subtitle = "Menunjukkan seberapa merata suatu bidang ditekuni dari total 30 dosen",
    x = "Jumlah Dosen Unik",
    y = NULL
  ) +
  theme_minimal(base_size = 9)

print(p_bidang_dosen)
ggsave("img\\bidang_4_cakupan_dosen.png", p_bidang_dosen, width = 11, height = 8.5, dpi = 300)

# ==============================================================================
# GRAFIK 5: Proporsi Bidang Berdiri Sendiri (Tunggal) vs. Kombinasi Multi-Metode
# Insight: Membedakan metode inti vs. metode yang sering jadi pendukung/gabungan
# ==============================================================================
df_kombinasi <- df_metode_bidang %>%
  mutate(
    tipe_metode = if_else(jumlah_bidang == 1, "Metode Tunggal (1 Bidang)", "Kombinasi (>= 2 Bidang)")
  ) %>%
  count(bidang_metode, tipe_metode) %>%
  group_by(bidang_metode) %>%
  mutate(
    total = sum(n),
    persen = n / total
  ) %>%
  ungroup() %>%
  filter(total >= 20)

urutan_kombinasi <- df_kombinasi %>%
  filter(tipe_metode == "Kombinasi (>= 2 Bidang)") %>%
  arrange(persen) %>%
  pull(bidang_metode)

p_kombinasi <- df_kombinasi %>%
  mutate(bidang_metode = factor(bidang_metode, levels = urutan_kombinasi)) %>%
  ggplot(aes(x = persen, y = bidang_metode, fill = tipe_metode)) +
  geom_col(position = "stack", width = 0.75) +
  geom_vline(xintercept = 0.5, linetype = "dashed", color = "white", linewidth = 0.6) +
  scale_x_continuous(labels = percent_format(accuracy = 1)) +
  scale_fill_manual(
    values = c("Metode Tunggal (1 Bidang)" = "#6baed6",
               "Kombinasi (>= 2 Bidang)"   = "#08519c"),
    name = "Karakteristik Penggunaan"
  ) +
  labs(
    title = "Tingkat Kombinasi Multi-Metode per Bidang Publikasi",
    subtitle = "Khusus bidang dengan >= 20 publikasi (garis putih putus-putus = batas 50%)",
    x = "Proporsi Publikasi",
    y = NULL
  ) +
  theme_minimal(base_size = 9) +
  theme(legend.position = "bottom")

print(p_kombinasi)
ggsave("img\\bidang_5_tunggal_vs_kombinasi.png", p_kombinasi, width = 11, height = 8, dpi = 300)

# GRAFIK 5: Matriks Co-occurrence (Kombinasi Antar-Metode dalam 1 Publikasi)
# Insight: Mengetahui pasangan metode yang paling sering digabungkan

top12_metode <- df_metode_bidang %>%
  count(bidang_metode, sort = TRUE) %>%
  slice_head(n = 12) %>%
  pull(bidang_metode)

df_pairs <- df_metode_bidang %>%
  filter(bidang_metode %in% top12_metode) %>%
  select(id_publikasi, bidang_metode) %>%
  inner_join(., ., by = "id_publikasi", relationship = "many-to-many") %>%
  filter(bidang_metode.x < bidang_metode.y) %>%
  count(bidang_metode.x, bidang_metode.y, name = "n_bersama")

p_cooc <- df_pairs %>%
  mutate(
    bidang_metode.x = factor(bidang_metode.x, levels = top12_metode),
    bidang_metode.y = factor(bidang_metode.y, levels = rev(top12_metode))
  ) %>%
  ggplot(aes(x = bidang_metode.x, y = bidang_metode.y, fill = n_bersama)) +
  geom_tile(color = "white", linewidth = 0.4) +
  geom_text(aes(label = n_bersama), size = 3, color = "black") +
  scale_fill_gradient(low = "#edf8e9", high = "#006d2c", name = "Jumlah\nPublikasi") +
  labs(
    title = "Matriks Kombinasi (Co-occurrence) Top 12 Bidang Metodologi",
    subtitle = "Frekuensi dua bidang metodologi muncul bersamaan dalam satu publikasi",
    x = NULL,
    y = NULL
  ) +
  theme_minimal(base_size = 9) +
  theme(
    axis.text.x = element_text(angle = 45, hjust = 1),
    panel.grid = element_blank()
  )

print(p_cooc)
ggsave("img\\bidang_6_cooccurrence_metode.png", p_cooc, width = 10, height = 8.5, dpi = 300)

# ==============================================================================
# GRAFIK 6: Fungsi Dinamis — Daftar Dosen yang Menekuni Suatu Bidang Tertentu
# (Anda tinggal mengganti nama bidang sesuai kebutuhan)
# ==============================================================================
plot_dosen_per_bidang <- function(nama_bidang) {
  df_sub <- df_long_bidang %>%
    filter(bidang_metode == nama_bidang) %>%
    separate_rows(nama_dosen, sep = ";") %>%
    mutate(
      nama_dosen = str_trim(nama_dosen)
    ) %>%
    count(nama_dosen, name = "n_pub") %>%
    mutate(persen = n_pub / sum(n_pub) * 100)
  
  ggplot(df_sub, aes(x = n_pub, y = reorder(nama_dosen, n_pub))) +
    geom_col(fill = "#31a354", width = 0.75) +
    geom_text(aes(label = sprintf("%d pub (%.1f%%)", n_pub, persen)),
              hjust = -0.1, size = 2.8) +
    scale_x_continuous(expand = expansion(mult = c(0, 0.25))) +
    labs(
      title = paste("Dosen yang Menekuni Bidang:", nama_bidang),
      subtitle = paste("Total:", sum(df_sub$n_pub), "publikasi oleh", nrow(df_sub), "dosen"),
      x = "Jumlah Publikasi pada Bidang Ini",
      y = NULL
    ) +
    theme_minimal(base_size = 9)
}
metode<-data.frame(no=c(1:29),
                   metod=c("GLM & Regresi",
          "Mixed / Multilevel Models",
          "Data Panel & Ekonometrika",
          "Nonparametrik & Spline",
          "SEM, PLS & Path Analysis",
          "Small Area Estimation (SAE)",
          "Spatial, GIS & Geostatistika",
          "Time Series & Forecasting",
          "Statistical Downscaling & Iklim",
          "Machine Learning",
          "Data Mining",
          "Clustering",
          "Multivariat",
          "Big Data & Data Engineering",
          "Data Visualization & Dashboard",
          "Text Analytics / NLP",
          "Aktuaria, Asuransi & Keuangan",
          "Regularization (Lasso/Ridge)",
          "Uji Hipotesis & Seleksi Peubah",
          "Bayesian",
          "Survival Analysis",
          "Extreme Value, Copula & Distribusi",
          "Outlier, Imputasi & Robust",
          "Rancangan Percobaan (DOE/Mixture)",
          "Sampling & Survei",
          "Simulasi, Optimasi & Stokastik",
          "Statistical Quality Control (SQC)",
          "Chemometrics & Bioinformatika",
          "Validitas, Survei & Psikometrika"))
for(i in 1:nrow(metode)) {
  p_bidang <- plot_dosen_per_bidang(metode$metod[i])
  ggsave(paste0("img\\bidang_7_penekun_",metode$no[i],".png"), p_bidang, width = 10, height = 7, dpi = 300)  
}



