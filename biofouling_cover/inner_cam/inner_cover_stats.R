# =============================================================================
# Inner-port biofouling % cover (manual segmentation) — SLIPS Off-Pier 2026
# Mirrors the dry-mass analysis (biofouling_mass_sim.R): parametric, variance-robust.
# Primary: Welch's two-sample t-test (Glass control vs SLIPS) + Cohen's d.
# Omnibus: Welch's one-way ANOVA + Games-Howell post-hoc (unequal variance).
# Response: %Area (manual %cover). n = 4 per treatment. Alpha = 0.05.
# Camera -> treatment: Acrylic 1,4,7,10 | Glass 2,5,8,11 | SLIPS 3,6,9,12
# =============================================================================
library(tidyverse)
library(ggplot2)

setwd("/Users/corinnepickering/Desktop/SLIPS/biofouling_cover/inner_cam")
dir.create("outputs", showWarnings = FALSE)

# Games-Howell post-hoc (base R; unequal variance), identical to biofouling_mass_sim.R
games_howell <- function(y, g) {
  g <- droplevels(factor(g)); lv <- levels(g); k <- length(lv)
  m <- tapply(y, g, mean); v <- tapply(y, g, var); n <- tapply(y, g, length)
  out <- data.frame()
  for (i in 1:(k - 1)) for (j in (i + 1):k) {
    a <- lv[i]; b <- lv[j]
    se <- sqrt(v[a]/n[a] + v[b]/n[b])
    t  <- (m[a] - m[b]) / se
    df <- (v[a]/n[a] + v[b]/n[b])^2 /
          ((v[a]/n[a])^2/(n[a] - 1) + (v[b]/n[b])^2/(n[b] - 1))
    p  <- 1 - ptukey(abs(t) * sqrt(2), k, df)   # studentized range (family-wise)
    out <- rbind(out, data.frame(comparison = paste(a, "vs", b),
      diff = unname(m[a] - m[b]), t = unname(t), df = unname(df),
      p.adj = unname(p)))
  }
  out
}

raw <- readr::read_csv("Results_manual.csv", show_col_types = FALSE)
names(raw)[1] <- "camera"

dat <- raw |>
  transmute(camera = as.integer(camera), cover_pct = `%Area`) |>
  filter(!is.na(camera)) |>
  mutate(
    treatment = factor(dplyr::case_when(
      camera %in% c(2,5,8,11)  ~ "Glass_Control",
      camera %in% c(3,6,9,12)  ~ "Glass_SLIPS",
      camera %in% c(1,4,7,10)  ~ "Acrylic"),
      levels = c("Glass_Control","Glass_SLIPS","Acrylic")),
    sample_id = paste0(dplyr::recode(as.character(treatment),
                        "Glass_Control"="Control","Glass_SLIPS"="SLIPS","Acrylic"="Acrylic"),
                       "_Cam", camera)
  ) |>
  arrange(treatment, camera)

print(dat)

# ---- summary ---------------------------------------------------------------
summary_stats <- dat |>
  group_by(treatment) |>
  summarise(n = n(), mean = mean(cover_pct), sd = sd(cover_pct),
            se = sd(cover_pct)/sqrt(n()), .groups = "drop")
print(summary_stats)

# Normality is NOT pre-tested: Shapiro-Wilk is powerless at n=4. The analysis is
# parametric but variance-robust (Welch / Games-Howell do not assume equal variance;
# Ruxton 2006), which matters here: Glass has zero variance (all 100%) and SLIPS is tight.

# ---- PRIMARY: Glass control vs SLIPS --------------------------------------
ctrl  <- dat |> filter(treatment=="Glass_Control") |> pull(cover_pct)
slips <- dat |> filter(treatment=="Glass_SLIPS")   |> pull(cover_pct)
acryl <- dat |> filter(treatment=="Acrylic")       |> pull(cover_pct)

cat("\n--- Welch's t-test: Glass control vs SLIPS ---\n")
t_res <- t.test(ctrl, slips, var.equal = FALSE); print(t_res)

cohens_d <- (mean(ctrl) - mean(slips)) / sqrt((sd(ctrl)^2 + sd(slips)^2)/2)
cat(sprintf("\nCohen's d (Control vs SLIPS): %.3f\n", cohens_d))

# ---- 3-group omnibus (unequal-variance route; matches dry-mass + methods) --
cat("\n--- Welch's one-way ANOVA: cover ~ treatment (unequal variance) ---\n")
ow <- oneway.test(cover_pct ~ treatment, data = dat, var.equal = FALSE)
if (is.na(ow$p.value) || is.nan(as.numeric(ow$statistic))) {
  cat("UNDEFINED: Glass has zero variance (all 100%, complete occlusion), so Welch's\n",
      "variance-weighted omnibus F is not computable. The Games-Howell pairwise\n",
      "contrasts below are well-defined and are used in their place.\n")
} else print(ow)
cat("\n--- Games-Howell post-hoc (all pairwise, unequal variance) ---\n")
print(games_howell(dat$cover_pct, dat$treatment), row.names = FALSE)

# ---- PLOT: dot plot of %cover by treatment (mirrors dry-mass fig) ----------
p_cs <- t.test(ctrl, slips, var.equal = FALSE)$p.value
sig_label <- if (p_cs < 0.001) "Welch's t-test, p < 0.001" else
             sprintf("Welch's t-test, p = %.3f", p_cs)
y_brkt <- 108; y_tick <- 2.5

# +/-1 SD error bars (base R; avoids the Hmisc dependency of mean_sdl)
mean_sd <- function(x) {m <- mean(x); s <- sd(x); data.frame(y = m, ymin = m - s, ymax = m + s)}

p <- ggplot(dat, aes(treatment, cover_pct, color = treatment)) +
  geom_jitter(size = 4, width = 0.08, height = 0, alpha = 0.85) +  # x-jitter only; keep exact %
  stat_summary(fun.data = mean_sd, geom = "errorbar", width = 0.18,
               color = "black", linewidth = 0.6) +  # error bars = +/-1 SD
  stat_summary(fun = mean, geom = "crossbar", width = 0.3, fatten = 2,
               color = "black", linewidth = 0.5) +
  annotate("segment", x=1, xend=2, y=y_brkt, yend=y_brkt, linewidth=0.5) +
  annotate("segment", x=1, xend=1, y=y_brkt, yend=y_brkt-y_tick, linewidth=0.5) +
  annotate("segment", x=2, xend=2, y=y_brkt, yend=y_brkt-y_tick, linewidth=0.5) +
  annotate("text", x=1.5, y=y_brkt+4, label=sig_label, size=3.6) +
  scale_x_discrete(labels = c("Glass_Control"="Uncoated glass",
                              "Glass_SLIPS"="SLIPS", "Acrylic"="Acrylic")) +
  scale_color_manual(values = c("Glass_Control"="#E07B54",
                                "Glass_SLIPS"="#5B9BD5","Acrylic"="#70AD47")) +
  coord_cartesian(ylim = c(0, 120)) +
  labs(title = "Inner-port biofouling cover by treatment (Day 27)",
       subtitle = "Manual segmentation; SIO offshore, 2026; n = 4 per treatment",
       x = "Treatment", y = "Biofouling cover (%)") +
  theme_bw(base_size = 13) + theme(legend.position = "none")

ggsave("outputs/inner_cover_dotplot.png", p, width = 7, height = 5, dpi = 300)
cat("\nsaved outputs/inner_cover_dotplot.png\n")
