# =============================================================================
# cover_beta_glmm.R -- monitoring percent-cover analysis (beta GLMM, logit link)
#   Model:  p ~ Treatment * Week + (1 | Camera)      [glmmTMB, beta_family]
#   PRIMARY test: Treatment x Week interaction (LRT) -> do cover trajectories
#                 differ among treatments over the deployment?
#
# Data: ../%Cover_monitoring-combined.csv  (read-only; not modified)
#   cols: Date, Week, Treatment, cam, Area, "% Area", MinThr, MaxThr, Size
#   Week 1 = baseline, uniformly 0% (clean at deployment) -> dropped in code.
#   Week 2 cam 8 = a single 0% -> handled by the (0,1) squeeze.
# =============================================================================
library(glmmTMB); library(emmeans); library(DHARMa); library(tidyverse)

REPO <- "/Users/corinnepickering/Desktop/SLIPS"
OUT  <- file.path(REPO, "biofouling_cover", "monitoring", "outputs")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)  # make output dir if absent
setwd(OUT)
csv <- file.path(REPO, "data", "cover_monitoring.csv")

## ---- 1. load (CSV left untouched) ------------------------------------------
cov <- read_csv(csv, show_col_types = FALSE) %>%
  rename(pctArea = `% Area`)

## ---- 2. prep ---------------------------------------------------------------
cov <- cov %>%
  mutate(
    Treatment = str_trim(Treatment),                               # "Acrylic " -> "Acrylic"
    Treatment = factor(Treatment, levels = c("Glass","SLIPS","Acrylic")), # Glass = reference
    Camera    = factor(cam),
    p         = pctArea / 100                                      # percent -> proportion
  )

# Drop the uniformly-0% baseline (Week 1): no treatment signal, degenerate for beta.
cov <- cov %>% filter(Week != 1) %>%
  mutate(Week = droplevels(factor(Week)))                          # reference = Week 2

# Squeeze remaining 0s/1s just inside (0,1)  [Smithson & Verkuilen 2006]
# (handles the single Week-2 cam-8 zero; harmless to interior values)
n <- nrow(cov)
cov$p <- (cov$p * (n - 1) + 0.5) / n
cat(sprintf("Rows after dropping Week 1: %d  (cameras=%d, weeks=%s)\n",
            n, nlevels(cov$Camera), paste(levels(cov$Week), collapse=",")))

## ---- 3. fit beta GLMM ------------------------------------------------------
m_full  <- glmmTMB(p ~ Treatment * Week + (1 | Camera),
                   family = beta_family(link = "logit"), data = cov)
m_noint <- glmmTMB(p ~ Treatment + Week + (1 | Camera),
                   family = beta_family(link = "logit"), data = cov)

## ---- 4. results + log ------------------------------------------------------
sink("cover_results.txt", split = TRUE)
cat("Beta GLMM: p ~ Treatment * Week + (1|Camera)  [logit link]\n")
cat("Generated:", format(Sys.time()), "\n"); cat(strrep("=",70), "\n")

cat("\n-- PRIMARY test: Treatment:Week interaction (likelihood-ratio test) --\n")
print(anova(m_noint, m_full))          # significant -> trajectories differ

cat("\n-- Full model summary --\n"); print(summary(m_full))

# ---- fitted coefficients (the fill-in values for the logit equation) ----------
# Week is a categorical factor (no knots); these log-odds coefficients are the
# intercept, treatment offsets, per-week offsets, and treatment x week interactions.
cat("\n-- Fixed-effect coefficients (logit scale) --\n")
print(round(fixef(m_full)$cond, 5))
cat(sprintf("Beta precision parameter (phi): %.3f\n", sigma(m_full)))
cat(sprintf("Camera random-intercept SD: %.4f\n",
            attr(VarCorr(m_full)$cond$Camera, "stddev")))

emm <- emmeans(m_full, ~ Treatment | Week, type = "response")      # back to proportion
cat("\n-- Estimated marginal cover by Treatment x Week --\n"); print(emm)
cat("\n-- Pairwise treatment contrasts within each week (Tukey) --\n"); print(pairs(emm))
sink()

## ---- 5. diagnostics --------------------------------------------------------
png("cover_dharma.png", width = 950, height = 450, res = 110)
plot(simulateResiduals(m_full)); dev.off()

## ---- 6. trajectory figure (EMM % cover by dive, with 95% CI) ----------------
# NOTE: uses base png() not ggsave() -- the agg/ragg device fails to write when
# the output path contains "%" (as in %cover_monitoring).
pal <- c("Glass" = "#E07B54", "SLIPS" = "#5B9BD5", "Acrylic" = "#70AD47")

emm_df <- as.data.frame(emm) %>%                       # Treatment, Week, response, asymp.LCL/UCL
  mutate(
    Week      = as.integer(as.character(Week)),
    Day       = c(7, 14, 20, 27)[match(Week, c(2, 3, 4, 5))],  # days underwater per dive
    response  = response  * 100,                        # proportion -> %
    asymp.LCL = asymp.LCL * 100,
    asymp.UCL = asymp.UCL * 100
  )

p_traj <- ggplot(emm_df, aes(Day, response, colour = Treatment, group = Treatment)) +
  geom_line(linewidth = 0.9) +
  geom_errorbar(aes(ymin = asymp.LCL, ymax = asymp.UCL), width = 0.6, linewidth = 0.7) +
  geom_point(size = 2.4) +
  scale_colour_manual(values = pal) +
  scale_x_continuous(breaks = c(7, 14, 20, 27)) +
  labs(x = "Days underwater (monitoring dive)", y = "Biofouling cover (%)",
       colour = NULL) +
  theme_bw(base_size = 12) + theme(legend.position = "top")

png("cover_trajectory.png", width = 1400, height = 900, res = 200)
print(p_traj); dev.off()

## ---- 6b. side-by-side: modeled trajectories vs observed data -----------------
# Two panels: (A) beta-GLMM marginal means +/- 95% CI, (B) raw per-camera points.
# Reuses emm_df from section 6; raw panel uses pctArea (true %, before the squeeze).
library(patchwork)   # install.packages("patchwork") if missing

raw_df <- cov %>%
  mutate(Day   = c(7, 14, 20, 27)[match(as.integer(as.character(Week)), c(2, 3, 4, 5))],
         cover = pctArea)

ylim <- c(0, 100)

p_model <- ggplot(emm_df, aes(Day, response, colour = Treatment, group = Treatment)) +
  geom_line(linewidth = 0.9) +
  geom_errorbar(aes(ymin = asymp.LCL, ymax = asymp.UCL), width = 0.6, linewidth = 0.7) +
  geom_point(size = 2.4) +
  scale_colour_manual(values = pal) +
  scale_x_continuous(breaks = c(7, 14, 20, 27)) + coord_cartesian(ylim = ylim) +
  labs(title = "Modeled (beta-GLMM EMM ± 95% CI)",
       x = "Days underwater", y = "Biofouling cover (%)", colour = NULL) +
  theme_bw(base_size = 12)

p_raw <- ggplot(raw_df, aes(Day, cover, colour = Treatment)) +
  geom_point(position = position_jitter(width = 0.7, height = 0), alpha = 0.6, size = 1.8) +
  stat_summary(aes(group = Treatment), fun = mean, geom = "line", linewidth = 0.6, alpha = 0.6) +
  scale_colour_manual(values = pal) +
  scale_x_continuous(breaks = c(7, 14, 20, 27)) + coord_cartesian(ylim = ylim) +
  labs(title = "Observed (per-camera, n = 4)",
       x = "Days underwater", y = NULL, colour = NULL) +
  theme_bw(base_size = 12)

combined <- (p_model + p_raw) +
  plot_layout(guides = "collect") + plot_annotation(tag_levels = "A") &
  theme(legend.position = "top")

png("cover_trajectory_sidebyside.png", width = 2000, height = 900, res = 200)
print(combined); dev.off()

cat("\nDone. See cover_results.txt, cover_dharma.png, cover_trajectory.png, and",
    "cover_trajectory_sidebyside.png in", getwd(), "\n")
