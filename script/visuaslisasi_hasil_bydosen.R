library(ggplot2)
library(scales)

# ==============================================================================
# Analisis Karakteristik Dosen Statistika & Sains Data IPB
# Menurut Publikasi di Google Scholar
# ==============================================================================

setwd("D:\\00. S2 SSD IPB\\Bahan Ajar\\SEM 1\\Pemrograman Statistika\\UAS")
# Baca & Bersihkan Data
df_raw <- read.csv("publikasi_scholar_dosen_ssmi.csv") %>%
  mutate(
    id_publikasi = row_number(),
    sitasi_clean = replace_na(sitasi, 0),
    tahun_clean  = if_else(tahun >= 2005 & tahun <= 2026, tahun, NA_real_)
  )

# Fungsi bantu hitung estimasi h-index dosen dari vektor sitasi
hitung_h_index <- function(x) {
  x_sorted <- sort(x, decreasing = TRUE)
  sum(x_sorted >= seq_along(x_sorted))
}

# Pecah bidang_metode berdasarkan ";"
df_long <- df_raw %>%
  select(id_publikasi, nama_dosen, tahun_clean, sitasi_clean, jumlah_bidang, bidang_metode) %>%
  separate_rows(bidang_metode, sep = ";") %>%
  mutate(
    bidang_metode = str_trim(bidang_metode),
    bidang_metode = if_else(is.na(bidang_metode) | bidang_metode == "",
                            "Lainnya / Umum", bidang_metode)
  ) %>%
  distinct(id_publikasi, bidang_metode, .keep_all = TRUE)

# Subset khusus bidang metodologi spesifik (mengeluarkan "Lainnya / Umum")
df_metode <- df_long %>%
  filter(bidang_metode != "Lainnya / Umum")

# Ringkasan Metrik per Dosen
ringkasan_dosen <- df_raw %>%
  group_by(nama_dosen) %>%
  summarise(
    total_pub     = n(),
    total_sitasi  = sum(sitasi_clean),
    rata_sitasi   = mean(sitasi_clean),
    h_index       = hitung_h_index(sitasi_clean),
    tahun_pertama = min(tahun_clean, na.rm = TRUE),
    tahun_terbaru = max(tahun_clean, na.rm = TRUE),
    .groups       = "drop"
  )

# ==============================================================================
# GRAFIK 1: Dosen dengan Publikasi Terbanyak (Horizontal Bar Chart)
# ==============================================================================
p_pub <- ringkasan_dosen %>%
  ggplot(aes(x = total_pub, y = reorder(nama_dosen, total_pub))) +
  geom_col(fill = "#2b8cbe", width = 0.75) +
  geom_text(aes(label = comma(total_pub)), hjust = -0.15, size = 2.8) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.12))) +
  labs(
    title = "Peringkat Dosen Berdasarkan Jumlah Publikasi",
    subtitle = "Total publikasi yang tercatat pada profil Google Scholar",
    x = "Jumlah Publikasi",
    y = NULL
  ) +
  theme_minimal(base_size = 9)

print(p_pub)
ggsave("img\\dosen_1_total_publikasi.png", p_pub, width = 10, height = 8, dpi = 300)

# ==============================================================================
# GRAFIK 2: Dosen dengan Sitasi Terbanyak & Estimasi h-index (Lollipop Chart)
# ==============================================================================
p_sitasi <- ringkasan_dosen %>%
  ggplot(aes(x = total_sitasi, y = reorder(nama_dosen, total_sitasi), color = h_index)) +
  geom_segment(aes(x = 0, xend = total_sitasi,
                   y = reorder(nama_dosen, total_sitasi),
                   yend = reorder(nama_dosen, total_sitasi)),
               linewidth = 0.8) +
  geom_point(size = 3.5) +
  geom_text(aes(label = paste0(comma(total_sitasi), " (h=", h_index, ")")),
            hjust = -0.1, size = 2.6, color = "black") +
  scale_color_gradient(low = "#fdae6b", high = "#a63603", name = "Estimasi\nh-index") +
  scale_x_continuous(labels = comma, expand = expansion(mult = c(0, 0.22))) +
  labs(
    title = "Peringkat Dosen Berdasarkan Total Sitasi & Estimasi h-index",
    subtitle = "Nilai h-index dihitung langsung dari distribusi sitasi publikasi pada dataset",
    x = "Total Sitasi",
    y = NULL
  ) +
  theme_minimal(base_size = 9)

print(p_sitasi)
ggsave("img\\dosen_2_total_sitasi_hindex.png", p_sitasi, width = 11, height = 8, dpi = 300)

# ==============================================================================
# GRAFIK 3: Produktivitas (Publikasi) vs. Dampak (Sitasi) per Dosen
# ==============================================================================
p_prod_dampak <- ringkasan_dosen %>%
  ggplot(aes(x = total_pub, y = total_sitasi, size = rata_sitasi)) +
  geom_vline(xintercept = median(ringkasan_dosen$total_pub),
             linetype = "dashed", color = "grey55") +
  geom_hline(yintercept = median(ringkasan_dosen$total_sitasi),
             linetype = "dashed", color = "grey55") +
  geom_point(color = "#08519c", alpha = 0.75) +
  geom_text(aes(label = nama_dosen), size = 2.4, vjust = -1, check_overlap = TRUE) +
  scale_size_continuous(range = c(2.5, 10), name = "Rata-rata\nSitasi/Pub") +
  scale_y_continuous(labels = comma, expand = expansion(mult = c(0.08, 0.15))) +
  scale_x_continuous(expand = expansion(mult = c(0.08, 0.15))) +
  labs(
    title = "Peta Produktivitas vs. Dampak Sitasi Dosen",
    subtitle = "Garis putus-putus = nilai median; ukuran titik = rata-rata sitasi per publikasi",
    x = "Total Publikasi",
    y = "Total Sitasi"
  ) +
  theme_minimal(base_size = 9)

print(p_prod_dampak)
ggsave("img\\dosen_3_produktivitas_vs_sitasi.png", p_prod_dampak, width = 11, height = 7.5, dpi = 300)

# ==============================================================================
# GRAFIK 4: Top 3 Bidang Metodologi yang Ditekuni Masing-Masing Dosen (Persentase)
# (Membentuk "Kartu Kepakaran" untuk seluruh 30 dosen)
# ==============================================================================
top3_per_dosen <- df_long %>%
  filter(bidang_metode != "Lainnya / Umum") %>%
  count(nama_dosen, bidang_metode, name = "n_pub") %>%
  group_by(nama_dosen) %>%
  mutate(
    total_metode = sum(n_pub),
    pct_pub      = (n_pub / total_metode) * 100
  ) %>%
  # Urutkan dari terbesar ke terkecil (tie-breaker alfabetis agar deterministik)
  arrange(desc(pct_pub), desc(n_pub), bidang_metode, .by_group = TRUE) %>%
  slice_head(n = 3) %>%
  mutate(
    peringkat = paste0("Top ", row_number()),
    # Buat kunci unik per baris: urutan 1 (terbesar) -> 3 (terkecil)
    kunci_y   = paste0(nama_dosen, "___", row_number())
  ) %>%
  ungroup()

# Buat vektor label y (tanpa prefix nama dosen & nomor)
label_y <- setNames(top3_per_dosen$bidang_metode, top3_per_dosen$kunci_y)

# Pada sumbu Y horizontal bar chart, level paling AKHIR tampil di PALING ATAS.
# Karena top3_per_dosen sudah terurut Top 1 -> Top 3, kita pakai rev(kunci_y).
top3_per_dosen <- top3_per_dosen %>%
  mutate(kunci_y = factor(kunci_y, levels = rev(kunci_y)))

p_kartu_dosen <- top3_per_dosen %>%
  ggplot(aes(x = pct_pub, y = kunci_y, fill = peringkat)) +
  geom_col(show.legend = FALSE) +
  geom_text(
    aes(label = sprintf("%.1f%% (%d)", pct_pub, n_pub)),
    hjust = -0.08,
    size = 2.1
  ) +
  facet_wrap(~ nama_dosen, scales = "free", ncol = 5) +
  scale_y_discrete(labels = label_y) +
  scale_fill_manual(values = c("Top 1" = "#08519c", "Top 2" = "#3182bd", "Top 3" = "#9ecae1")) +
  scale_x_continuous(
    labels = function(x) paste0(x, "%"),
    expand = expansion(mult = c(0, 0.38))
  ) +
  labs(
    title = "Top 3 Bidang Metodologi Utama pada Masing-Masing Dosen (%)",
    subtitle = "Diurutkan dari persentase terbesar ke terkecil per dosen (tidak termasuk 'Lainnya / Umum'); label: %(n)",
    x = "Persentase Publikasi Bidang per Dosen",
    y = NULL
  ) +
  theme_minimal(base_size = 7.5) +
  theme(strip.text = element_text(face = "bold", size = 6.8))

print(p_kartu_dosen)
ggsave("img\\dosen_4_top3_bidang_per_dosen.png", p_kartu_dosen, width = 17, height = 12.5, dpi = 300)
