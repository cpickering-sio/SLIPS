# =============================================================================
# cubic_lmm_optical.R -- simple, interpretable cubic linear mixed model, a
# middle ground between the straight-line LMM (lmm_optical.R) and the flexible
# GAMM (gamm_optical.R).
#
# WHY: the linear model's diagnostics showed curved trajectories. Rather than a
# penalized spline (GAMM), this uses an ordinary linear mixed model with a
# NATURAL CUBIC SPLINE in time (df = 4) -- a fixed-flexibility curve. It is a
# standard LMM (no smoothing parameter, no edf, no penalization), so every term
# is an ordinary fixed effect tested with familiar F-/t-tests.
#
# Model per metric:
#   metric ~ Treatment * ns(Day, df = 4) + (1 | Camera)
#     Treatment            : baseline differences among treatments
#     ns(Day, df = 4)      : a natural cubic spline -> a curved trend over time
#     Treatment : ns(Day)  : lets each treatment have its own curved trajectory
#                            -> the interaction is the test of divergence
#     (1 | Camera)         : random intercept per camera
# Gaussian family (identity link). Reference level = Glass (control).
#
# df = 4 gives a modest, fixed flexibility (~3 interior bends of freedom); it is
# well below the ~29 time points (so it cannot overfit) and matches the range of
# flexibility the penalized GAMM selected automatically (edf ~ 3-6). Knots are
# stored per metric so the fit and the prediction grid use an identical basis.
#
# Note: for Michelson contrast (bounded 0-1) a Gaussian model can give CIs
# slightly outside [0,1]; the beta-family GAMM (gamm_optical.R) is the refined
# version if that matters.
# =============================================================================

library(tidyverse); library(lme4); library(lmerTest); library(splines)

ROOT <- "/Volumes/samsung/Corinne/SLIPS082026/coral_cams/ROI_crops"
OUT  <- file.path(ROOT, "LMM_optics")
opt  <- read_csv(file.path(ROOT, "biofouling_master.csv"), show_col_types = FALSE)

opt <- opt %>%
  mutate(
    Date      = as.Date(Date),
    Day       = as.numeric(Date - min(Date)),
    Treatment = factor(Treatment, levels = c("Glass","SLIPS","Acrylic")),  # ref = Glass
    Camera    = factor(Camera)
  )

pal     <- c("Glass" = "#E07B54", "SLIPS" = "#5B9BD5", "Acrylic" = "#70AD47")
DF      <- 4                                 # natural cubic spline degrees of freedom
metrics <- c("Michelson Contrast", "Laplacian Variance", "Intensity Std")

pred_all <- list(); raw_all <- list()   # accumulate per-metric fits + raw data for the side-by-side figure

sink(file.path(OUT, "cubic_lmm_results.txt"), split = TRUE)
cat(sprintf("Cubic LMM:  metric ~ Treatment * ns(Day, df = %d) + (1|Camera)\n", DF))
cat("Natural cubic spline in time; Gaussian (REML). Reference level = Glass.\n")
cat("Generated:", format(Sys.time()), "\n"); cat(strrep("=", 70), "\n")

for (met in metrics) {
  cat("\n\n########## ", met, " ##########\n")
  d <- opt; d$y <- d[[met]]; d <- d %>% filter(is.finite(y))
  safe <- gsub("[^A-Za-z0-9]+", "_", met)

  # store spline knots from THIS metric's data so fit & prediction share a basis
  Bref <- ns(d$Day, df = DF)
  KN <- attr(Bref, "knots"); BK <- attr(Bref, "Boundary.knots")

  # ---- REML fit (estimates / Satterthwaite tests) ----
  m <- lmer(y ~ Treatment * ns(Day, knots = KN, Boundary.knots = BK) + (1 | Camera), data = d)
  cat("\n-- ANOVA (Satterthwaite). Treatment:ns(Day) rows test treatment differences in the trend --\n")
  print(anova(m))

  # ---- PRIMARY test: does the trajectory differ by treatment? (joint LRT, ML) ----
  m_full <- lmer(y ~ Treatment * ns(Day, knots = KN, Boundary.knots = BK) + (1 | Camera), data = d, REML = FALSE)
  m_add  <- lmer(y ~ Treatment + ns(Day, knots = KN, Boundary.knots = BK) + (1 | Camera), data = d, REML = FALSE)
  cat("\n-- PRIMARY: treatment x time interaction, all spline terms jointly (LRT) --\n")
  print(anova(m_add, m_full))

  # ---- fitted coefficients (the fill-in values for the equation) + basis knots ----
  cat(sprintf("\n-- Spline basis knots (days): interior = %s ; boundary = %s --\n",
              paste(round(KN, 2), collapse = ", "), paste(round(BK, 2), collapse = ", ")))
  cat("-- Fixed-effect coefficients (REML fit) --\n")
  print(round(fixef(m), 5))
  cat("-- Variance components (SD) --\n")
  print(as.data.frame(VarCorr(m))[, c("grp", "sdcor")])

  # ---- fitted trajectories + 95% CI (population level: fixed effects only) ----
  grid <- expand.grid(Day = seq(min(d$Day), max(d$Day), length.out = 200),
                      Treatment = levels(opt$Treatment))
  grid$Treatment <- factor(grid$Treatment, levels = levels(opt$Treatment))
  Xp <- model.matrix(~ Treatment * ns(Day, knots = KN, Boundary.knots = BK), data = grid)
  b  <- fixef(m); V <- as.matrix(vcov(m))
  Xp <- Xp[, names(b), drop = FALSE]                 # align columns to coefficients
  grid$fit <- as.numeric(Xp %*% b)
  grid$se  <- sqrt(rowSums((Xp %*% V) * Xp))
  grid$lo  <- grid$fit - 1.96 * grid$se
  grid$hi  <- grid$fit + 1.96 * grid$se

  grid$metric <- met;  pred_all[[met]] <- grid                       # keep for side-by-side figure
  raw_all[[met]] <- transmute(d, Day, Treatment, y, metric = met)

  # ---- fitted means at representative days + Glass-SLIPS contrast (results table) ----
  cat("\n-- Fitted means at representative days: value [95% CI], and Glass-SLIPS p --\n")
  for (dd in c(7, 14, 20, 27)) {
    gg  <- data.frame(Day = dd,
                      Treatment = factor(levels(opt$Treatment), levels = levels(opt$Treatment)))
    Xd  <- model.matrix(~ Treatment * ns(Day, knots = KN, Boundary.knots = BK), data = gg)
    Xd  <- Xd[, names(b), drop = FALSE]
    fd  <- as.numeric(Xd %*% b); sed <- sqrt(rowSums((Xd %*% V) * Xd))
    cc  <- Xd[1, ] - Xd[2, ]                                   # Glass - SLIPS
    pv  <- 2 * pnorm(-abs(sum(cc * b) / sqrt(as.numeric(t(cc) %*% V %*% cc))))
    cat(sprintf("Day %2d:  Glass %.3f [%.3f, %.3f]   SLIPS %.3f [%.3f, %.3f]   Acrylic %.3f [%.3f, %.3f]   Glass-SLIPS p=%.3g\n",
                dd, fd[1], fd[1]-1.96*sed[1], fd[1]+1.96*sed[1],
                fd[2], fd[2]-1.96*sed[2], fd[2]+1.96*sed[2],
                fd[3], fd[3]-1.96*sed[3], fd[3]+1.96*sed[3], pv))
  }

  p <- ggplot(grid, aes(Day, fit, colour = Treatment, fill = Treatment)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.18, colour = NA) +
    geom_line(linewidth = 0.9) +
    scale_colour_manual(values = pal) + scale_fill_manual(values = pal) +
    labs(title = paste0("Cubic LMM (natural spline, df=", DF, ") trajectory: ", met),
         x = "Day since first sampling", y = met, colour = NULL, fill = NULL) +
    theme_bw(base_size = 12) + theme(legend.position = "top")
  ggsave(file.path(OUT, paste0("cubiclmm_traj_", safe, ".png")), p,
         width = 7, height = 4.5, dpi = 200)

  # ---- quick residual diagnostics ----
  png(file.path(OUT, paste0("cubiclmm_diag_", safe, ".png")), 900, 400, res = 110)
  par(mfrow = c(1, 2))
  qqnorm(resid(m), main = paste("Q-Q residuals:", met)); qqline(resid(m))
  plot(fitted(m), resid(m), xlab = "Fitted", ylab = "Residual",
       main = "Residuals vs fitted"); abline(h = 0, lty = 2)
  dev.off()

  cat("\n(Saved: cubiclmm_traj_", safe, ".png and cubiclmm_diag_", safe, ".png)\n", sep = "")
}

cat("\n", strrep("=", 70), "\n")
cat(sprintf("Reference = Glass. Natural cubic spline df = %d; Gaussian LMM.\n", DF))
cat("PRIMARY test per metric: the treatment x time interaction LRT above.\n")
sink()

## ---- side-by-side: modeled cubic trajectories vs observed daily data ---------
# One row per metric: (left) cubic-spline LMM fit +/- 95% CI; (right) raw daily
# observations with the treatment mean. Shared y-scale within each metric row.
library(patchwork)
pred_all <- bind_rows(pred_all); raw_all <- bind_rows(raw_all)

make_pair <- function(mname) {
  g <- filter(pred_all, metric == mname); r <- filter(raw_all, metric == mname)
  yl <- range(c(r$y, g$lo, g$hi), na.rm = TRUE)
  pm <- ggplot(g, aes(Day, fit, colour = Treatment, fill = Treatment)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.18, colour = NA) +
    geom_line(linewidth = 0.9) +
    scale_colour_manual(values = pal) + scale_fill_manual(values = pal) +
    coord_cartesian(ylim = yl) +
    labs(title = paste0(mname, " — modeled"), x = "Day", y = mname,
         colour = NULL, fill = NULL) + theme_bw(base_size = 11)
  pr <- ggplot(r, aes(Day, y, colour = Treatment)) +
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
  plot_layout(guides = "collect") & theme(legend.position = "top")

ggsave(file.path(OUT, "optical_trajectory_sidebyside.png"), combined,
       width = 10, height = 11, dpi = 200)

cat("\nDone. See cubic_lmm_results.txt, cubiclmm_*.png, and",
    "optical_trajectory_sidebyside.png in", OUT, "\n")
