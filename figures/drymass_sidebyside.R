# =============================================================================
# drymass_sidebyside.R -- two-panel dry-mass accrual figure
#   Panel A: La Jolla (SIO Pier) -- INFERENTIAL (Welch Glass vs SLIPS + bracket)
#   Panel B: Maui                -- DESCRIPTIVE only (mean +/- SD, no stats)
# Independent y-axes (deployments differ in length); shared palette/treatment order.
# =============================================================================
library(tidyverse); library(patchwork)

pal  <- c("Glass_Control"="#E07B54", "Glass_SLIPS"="#5B9BD5", "Acrylic"="#70AD47")
lvl  <- c("Glass_Control","Glass_SLIPS","Acrylic")
xlab <- c("Glass_Control"="Glass", "Glass_SLIPS"="SLIPS", "Acrylic"="Acrylic")
mean_sd <- function(x) { m <- mean(x); s <- sd(x); data.frame(y = m, ymin = m - s, ymax = m + s) }  # base-R mean +/- 1 SD

## ---- Panel A data: primary (La Jolla), n = 4/treatment -----------------------
prim <- read_csv("/Users/corinnepickering/Desktop/Thode_lab/SLIPS/SLIPS_Off_Pier_202608/dry_mass/Dry_Mass - Sheet1.csv",
                 show_col_types = FALSE) |>
  transmute(trt = recode(Treatment, "Glass"="Glass_Control","SLIPS"="Glass_SLIPS","Acrylic"="Acrylic"),
            dW  = `After Mass (g)` - `Before Mass (g)`) |>
  filter(!is.na(dW)) |>
  mutate(trt = factor(trt, levels = lvl))

## ---- Panel B data: Maui (descriptive), n = 3/treatment ----------------------
maui_raw <- read_csv("/Users/corinnepickering/Desktop/Thode_lab/SLIPS/maui2026/Maui2026/Mass_before_after/Stats_DRY_MASS/SLIPs For camera anti-biofouling  - Maui_2026.csv",
                     show_col_types = FALSE)
names(maui_raw)[1:4] <- c("housing","Type","pre","post")   # robust to trailing spaces in headers
maui <- maui_raw |>
  mutate(Type = str_trim(Type)) |>
  filter(!is.na(Type), Type != "", !is.na(post)) |>
  transmute(trt = recode(Type, "Glass-SLIPS"="Glass_SLIPS","Glass-Control"="Glass_Control","Acrylic"="Acrylic"),
            dW  = as.numeric(post) - as.numeric(pre)) |>
  mutate(trt = factor(trt, levels = lvl))

## ---- Panel A stats: Welch Glass vs SLIPS + Cohen's d ------------------------
ctrl  <- prim$dW[prim$trt=="Glass_Control"]; slips <- prim$dW[prim$trt=="Glass_SLIPS"]
tt    <- t.test(ctrl, slips, var.equal = FALSE)
d_cs  <- (mean(ctrl)-mean(slips)) / sqrt((sd(ctrl)^2 + sd(slips)^2)/2)
siglab <- if (tt$p.value < 0.001) "Welch's t-test, p < 0.001" else sprintf("Welch's t-test, p = %.3f", tt$p.value)
cat(sprintf("Primary Welch: t=%.2f, df=%.1f, p=%.2g, Cohen's d=%.1f\n",
            tt$statistic, tt$parameter, tt$p.value, d_cs))

## ---- shared plotting pieces -------------------------------------------------
base_layers <- function(df) list(
  geom_jitter(aes(color = trt), size = 3.6, width = 0.08, alpha = 0.85),
  scale_color_manual(values = pal, guide = "none"),
  scale_x_discrete(labels = xlab),
  theme_bw(base_size = 12),
  theme(plot.subtitle = element_text(size = 9, color = "grey30"))
)

## ---- shared y-axis range for both panels (headroom for panel A's bracket) ----
ylim_shared <- c(min(c(prim$dW, maui$dW)) - 0.03, max(prim$dW) + 0.16)

## ---- Panel A: inferential (mean +/- SD + significance bracket) --------------
ybr <- max(prim$dW) + 0.10
pA <- ggplot(prim, aes(trt, dW)) + base_layers(prim) +
  stat_summary(fun.data = mean_sd, geom = "errorbar", width = 0.18, color = "black", linewidth = 0.6) +
  stat_summary(fun = mean, geom = "crossbar", width = 0.30, fatten = 2, color = "black", linewidth = 0.5) +
  annotate("segment", x = 1, xend = 2, y = ybr, yend = ybr, linewidth = 0.5) +
  annotate("segment", x = 1, xend = 1, y = ybr, yend = ybr - 0.025, linewidth = 0.5) +
  annotate("segment", x = 2, xend = 2, y = ybr, yend = ybr - 0.025, linewidth = 0.5) +
  annotate("text", x = 1.5, y = ybr + 0.03, label = siglab, size = 3.2) +
  coord_cartesian(ylim = ylim_shared) +
  labs(title = "Scripps Beach (California)",
       subtitle = "~29-day deployment (21 Aug - 19 Sep 2026)\nn = 4 per treatment",
       x = NULL, y = expression(Delta * "W  (g, dry-mass accrual)"))

## ---- Panel B: Maui descriptive (mean +/- SD, NO stats) ---------------------
pB <- ggplot(maui, aes(trt, dW)) + base_layers(maui) +
  stat_summary(fun.data = mean_sd, geom = "errorbar",
               width = 0.18, color = "black", linewidth = 0.6) +
  stat_summary(fun = mean, geom = "crossbar", width = 0.30, fatten = 2, color = "black", linewidth = 0.5) +
  coord_cartesian(ylim = ylim_shared) +
  labs(title = "Ulua Beach (Maui, Hawai'i)",
       subtitle = "~38-day deployment (29 Mar - 6 May 2026)\nn = 3 per treatment · descriptive only (not stats tested)",
       x = NULL, y = NULL)

## ---- combine (independent y-axes) ------------------------------------------
fig <- pA + pB + plot_annotation(tag_levels = "A")

HERE <- dirname(normalizePath(sub("^--file=", "",
        grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)[1])))
if (is.na(HERE) || HERE == "") HERE <- "/Users/corinnepickering/Desktop/SLIPS/figures"
ggsave(file.path(HERE, "drymass_sidebyside.png"), fig, width = 10, height = 4.6, dpi = 300)
ggsave(file.path(HERE, "drymass_sidebyside.pdf"), fig, width = 10, height = 4.6)
cat("Saved drymass_sidebyside .png/.pdf in", HERE, "\n")
