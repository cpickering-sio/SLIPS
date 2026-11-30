# =============================================================================
# lmm_optical.R  --  Linear mixed-effects models for the SLIPS optical-clarity
# metrics (Michelson contrast, Laplacian variance, intensity std) over time.
#
# Model per metric:   metric ~ Treatment * Day + (1 | Camera)
#   Treatment*Day  : treatment, time, and their interaction
#   Treatment:Day  : PRIMARY test -> do fouling/clarity RATES differ by treatment?
#   (1 | Camera)   : random intercept -> absorbs each camera's offset (incl. ROI),
#                    and the correlation among repeated measures of that camera.
#
# Run in VS Code: open an R terminal ("R: Create R Terminal"), then source this
# file, or select-and-run with Cmd+Enter.  Outputs land in this folder.
# =============================================================================

## ---- Step 3: libraries + data ----------------------------------------------
library(tidyverse); library(lme4); library(lmerTest)
library(emmeans);  library(DHARMa)

ROOT <- "/Volumes/samsung/Corinne/SLIPS082026/coral_cams/ROI_crops"
setwd(ROOT)
opt <- read_csv("biofouling_master.csv", show_col_types = FALSE)
cat(sprintf("Loaded %d rows x %d cols\n", nrow(opt), ncol(opt)))

## ---- Step 4: prep ----------------------------------------------------------
opt <- opt %>%
  mutate(
    Date      = as.Date(Date),
    Day       = as.numeric(Date - min(Date)),                 # 0,1,2... days
    Treatment = factor(Treatment, levels = c("Glass","SLIPS","Acrylic")), # Glass = reference
    Camera    = factor(Camera)
  )

## ---- metrics to model (no-reference; all days usable) ----------------------
metrics <- c("Michelson Contrast", "Laplacian Variance", "Intensity Std")

## ---- Steps 5-9 looped over metrics, with a results log ---------------------
sink("lmm_results.txt", split = TRUE)      # split=TRUE -> also print to console
cat("LMM results  (metric ~ Treatment * Day + (1|Camera))\n")
cat("Generated:", format(Sys.time()), "\n")
cat(strrep("=", 70), "\n")

for (met in metrics) {
  cat("\n\n########## ", met, " ##########\n")
  d <- opt
  d$y <- d[[met]]                           # response (handles spaced names)
  d <- d %>% filter(!is.na(y))

  # ---- fit ----
  m <- lmer(y ~ Treatment * Day + (1 | Camera), data = d)

  # ---- primary test: Treatment x Day interaction ----
  cat("\n-- ANOVA (look at the Treatment:Day row) --\n")
  print(anova(m))

  # ---- fixed-effect estimates ----
  cat("\n-- Fixed effects --\n")
  print(summary(m)$coefficients)

  # ---- post-hoc: compare fouling RATES (Day slopes) between treatments ----
  cat("\n-- Pairwise slope contrasts (emtrends, Tukey-adjusted) --\n")
  print(emtrends(m, pairwise ~ Treatment, var = "Day")$contrasts)

  safe <- gsub("[^A-Za-z0-9]+", "_", met)

  # ---- variance components (sigma_u = camera SD, sigma_resid) ----
  cat("\n-- Variance components --\n")
  print(as.data.frame(VarCorr(m))[, c("grp", "sdcor")])

  # ---- camera random intercepts u_i (BLUPs) + save to CSV for tables ----
  cat("\n-- Camera random intercepts (u_i) --\n")
  print(ranef(m)$Camera)
  write.csv(data.frame(Camera = rownames(ranef(m)$Camera), u_i = ranef(m)$Camera[, 1]),
            paste0("ranef_", safe, ".csv"), row.names = FALSE)

  # ---- assumption check: save DHARMa residual plot ----
  png(paste0("dharma_", safe, ".png"), width = 950, height = 450, res = 110)
  plot(simulateResiduals(m))
  dev.off()
  cat("\n(DHARMa residual plot saved: dharma_", safe, ".png)\n", sep = "")

  # =========================================================================
  # SENSITIVITY ANALYSIS: quadratic time term
  # The linear model above is the pre-specified PRIMARY analysis. Residual
  # diagnostics suggested a nonlinear time trend, so we refit with a quadratic
  # term (and its treatment interaction) and report the outcome either way.
  # =========================================================================
  cat("\n----- SENSITIVITY: quadratic time term -----\n")
  d$Dayc <- d$Day - mean(d$Day)      # center time (Day and Day^2 are collinear)

  # ML fits (REML=FALSE) so models are comparable by likelihood-ratio test
  m_lin_ml  <- lmer(y ~ Treatment * Dayc + (1 | Camera), data = d, REML = FALSE)
  m_quad_ml <- lmer(y ~ Treatment * (Dayc + I(Dayc^2)) + (1 | Camera), data = d, REML = FALSE)
  m_add_ml  <- lmer(y ~ Treatment + Dayc + I(Dayc^2) + (1 | Camera), data = d, REML = FALSE)

  cat("\n-- (a) Linear vs quadratic (LRT + AIC, ML) --\n")
  print(anova(m_lin_ml, m_quad_ml))
  cat("\n-- (b) PRIMARY under quadratic: treatment x time interaction, jointly (LRT, ML) --\n")
  print(anova(m_add_ml, m_quad_ml))

  # REML refit for reporting the estimates
  m_quad <- lmer(y ~ Treatment * (Dayc + I(Dayc^2)) + (1 | Camera), data = d)
  cat("\n-- Quadratic model: F-tests (Satterthwaite) --\n")
  print(anova(m_quad))
  cat("\n-- Quadratic model: fixed effects --\n")
  print(summary(m_quad)$coefficients)

  # re-check diagnostics: did the curvature clean up?
  png(paste0("dharma_quad_", safe, ".png"), width = 950, height = 450, res = 110)
  plot(simulateResiduals(m_quad)); dev.off()
  cat("\n(Quadratic DHARMa plot saved: dharma_quad_", safe, ".png)\n", sep = "")
}

cat("\n", strrep("=", 70), "\n")
cat("Reference level = Glass (control); Day = days since first sampling.\n")
cat("Treatment:Day interaction is the primary test for each metric.\n")
sink()

cat("\nDone. See lmm_results.txt and dharma_*.png in", ROOT, "\n")
