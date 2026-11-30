# =============================================================================
# optical_trajectory_figure.R -- FIGURE ONLY.
# Rebuilds optical_trajectory_sidebyside.png (modeled cubic-LMM trajectories vs
# observed daily data, 3 metrics) and overlays the cam4 / cam5 camera-dropout
# ("blackout") windows.
#
# This does NOT re-run or overwrite the analysis. It refits the exact same
# deterministic cubic LMM as cubic_lmm_optical.R purely to recover the fitted
# trajectories + 95% CIs for plotting; it writes ONLY the figure, and leaves
# cubic_lmm_results.txt and the diagnostic PNGs untouched.
#
# Model (identical to cubic_lmm_optical.R):
#   metric ~ Treatment * ns(Day, df = 4) + (1 | Camera)   [Gaussian, REML, ref = Glass]
# Blackout windows reused from figures/optical_timeseries_3x3.m, colored by the
# affected camera's treatment: cam4 = Acrylic, cam5 = Glass.
# =============================================================================

library(tidyverse); library(lme4); library(lmerTest); library(splines); library(patchwork)

## ---- data + output (use the Samsung master if mounted, else the local copy) --
ROOT <- "/Volumes/samsung/Corinne/SLIPS082026/coral_cams/ROI_crops"
if (dir.exists(ROOT)) {
  CSV <- file.path(ROOT, "biofouling_master.csv")
  OUT <- file.path(ROOT, "LMM_optics")
} else {
  CSV <- "/Users/corinnepickering/Desktop/SLIPS/data/biofouling_master.csv"
  OUT <- "/Users/corinnepickering/Desktop/SLIPS/optical_clarity/LMM_optics"
  message("Samsung drive not mounted -> reading/writing locally: ", OUT)
}
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

opt <- read_csv(CSV, show_col_types = FALSE) %>%
  mutate(
    Date      = as.Date(Date),
    Day       = as.numeric(Date - min(Date)),
    Treatment = factor(Treatment, levels = c("Glass","SLIPS","Acrylic")),  # ref = Glass
    Camera    = factor(Camera)
  )

pal     <- c("Glass" = "#E07B54", "SLIPS" = "#5B9BD5", "Acrylic" = "#70AD47")
DF      <- 4
metrics <- c("Michelson Contrast", "Laplacian Variance", "Intensity Std")

## ---- blackout windows, in "Day since first sampling" to match the x-axis -----
## cam4 (Acrylic) and cam5 (Glass) had camera dropouts -> those days are n = 3.
day0   <- min(opt$Date)
as_day <- function(ts) as.numeric(difftime(as.POSIXct(ts, tz = "UTC"),
                                            as.POSIXct(day0, tz = "UTC"), units = "days"))
blackout <- tibble(
  cam       = c(4, 5),
  Treatment = c("Acrylic", "Glass"),
  xmin      = c(as_day("2026-08-25 07:31:36"), as_day("2026-08-30 14:31:28")),
  xmax      = c(as_day("2026-09-02 07:00:13"), as_day("2026-09-09 12:30:14"))
)
# layers that draw the bands behind the data (fill + dashed border, by treatment)
bo_layers <- function() {
  do.call(c, lapply(seq_len(nrow(blackout)), function(i) {
    col <- pal[[blackout$Treatment[i]]]
    list(
      annotate("rect", xmin = blackout$xmin[i], xmax = blackout$xmax[i],
               ymin = -Inf, ymax = Inf, fill = col, alpha = 0.10),
      annotate("rect", xmin = blackout$xmin[i], xmax = blackout$xmax[i],
               ymin = -Inf, ymax = Inf, fill = NA, colour = col,
               linetype = "dashed", linewidth = 0.35)
    )
  }))
}

## ---- refit the cubic LMM per metric (deterministic) to recover fits + CIs ----
pred_all <- list(); raw_all <- list()
for (met in metrics) {
  d <- opt; d$y <- d[[met]]; d <- d %>% filter(is.finite(y))

  Bref <- ns(d$Day, df = DF)                                  # per-metric knots
  KN <- attr(Bref, "knots"); BK <- attr(Bref, "Boundary.knots")

  m <- lmer(y ~ Treatment * ns(Day, knots = KN, Boundary.knots = BK) + (1 | Camera), data = d)

  grid <- expand.grid(Day = seq(min(d$Day), max(d$Day), length.out = 200),
                      Treatment = levels(opt$Treatment))
  grid$Treatment <- factor(grid$Treatment, levels = levels(opt$Treatment))
  Xp <- model.matrix(~ Treatment * ns(Day, knots = KN, Boundary.knots = BK), data = grid)
  b  <- fixef(m); V <- as.matrix(vcov(m))
  Xp <- Xp[, names(b), drop = FALSE]
  grid$fit <- as.numeric(Xp %*% b)
  grid$se  <- sqrt(rowSums((Xp %*% V) * Xp))
  grid$lo  <- grid$fit - 1.96 * grid$se
  grid$hi  <- grid$fit + 1.96 * grid$se

  grid$metric <- met;  pred_all[[met]] <- grid
  raw_all[[met]] <- transmute(d, Day, Treatment, y, metric = met)
}

## ---- side-by-side: modeled cubic trajectories vs observed daily data ---------
pred_all <- bind_rows(pred_all); raw_all <- bind_rows(raw_all)

make_pair <- function(mname) {
  g <- filter(pred_all, metric == mname); r <- filter(raw_all, metric == mname)
  yl <- range(c(r$y, g$lo, g$hi), na.rm = TRUE)
  pm <- ggplot(g, aes(Day, fit, colour = Treatment, fill = Treatment)) +
    bo_layers() +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.18, colour = NA) +
    geom_line(linewidth = 0.9) +
    scale_colour_manual(values = pal) + scale_fill_manual(values = pal) +
    coord_cartesian(ylim = yl) +
    labs(title = paste0(mname, " — modeled"), x = "Day", y = mname,
         colour = NULL, fill = NULL) + theme_bw(base_size = 11)
  pr <- ggplot(r, aes(Day, y, colour = Treatment)) +
    bo_layers() +
    geom_point(alpha = 0.30, size = 1) +
    stat_summary(aes(group = Treatment), fun = mean, geom = "line",
                 linewidth = 0.5, alpha = 0.7) +
    scale_colour_manual(values = pal) + coord_cartesian(ylim = yl) +
    labs(title = paste0(mname, " — observed"), x = "Day", y = NULL,
         colour = NULL) + theme_bw(base_size = 11)
  pm | pr
}

combined <- (make_pair("Michelson Contrast") /
             make_pair("Laplacian Variance") /
             make_pair("Intensity Std")) +
  plot_layout(guides = "collect") +
  plot_annotation(caption = paste0(
    "Dashed bands: cam4 (Acrylic) and cam5 (Glass) camera-dropout windows ",
    "(n = 3 during these intervals).")) &
  theme(legend.position = "top")

ggsave(file.path(OUT, "optical_trajectory_sidebyside.png"), combined,
       width = 10, height = 11, dpi = 200)

cat("\nDone. Wrote ONLY optical_trajectory_sidebyside.png in", OUT, "\n")
