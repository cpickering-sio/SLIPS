# =============================================================================
# cover_trajectory_combined.R -- ONE-panel monitoring %cover trajectory (Fig. 9).
# Beta-GLMM estimated marginal means (EMM) +/- 95% CI, with the four per-camera
# raw observations offset slightly to the RIGHT of each treatment's mean.
# Re-uses the data + model of cover_beta_glmm_monitoring.R (identical prep); this
# script only draws the figure and does not write over that script's outputs.
# =============================================================================
library(glmmTMB); library(emmeans); library(tidyverse)

REPO <- "/Users/corinnepickering/Desktop/SLIPS"
csv  <- file.path(REPO, "data", "cover_monitoring.csv")
OUT  <- file.path(REPO, "biofouling_cover", "monitoring", "outputs")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

## ---- data + model (identical prep to cover_beta_glmm_monitoring.R) ----------
cov <- read_csv(csv, show_col_types = FALSE) %>% rename(pctArea = `% Area`) %>%
  mutate(Treatment = str_trim(Treatment),
         Treatment = factor(Treatment, levels = c("Glass","SLIPS","Acrylic")),
         Camera    = factor(cam),
         p         = pctArea / 100) %>%
  filter(Week != 1) %>% mutate(Week = droplevels(factor(Week)))
n <- nrow(cov); cov$p <- (cov$p * (n - 1) + 0.5) / n          # Smithson-Verkuilen squeeze

m_full <- glmmTMB(p ~ Treatment * Week + (1 | Camera),
                  family = beta_family(link = "logit"), data = cov)

## ---- EMM (response scale, %) -----------------------------------------------
emm <- as.data.frame(emmeans(m_full, ~ Treatment | Week, type = "response"))
lcol <- grep("LCL|lower", names(emm), ignore.case = TRUE, value = TRUE)[1]
ucol <- grep("UCL|upper", names(emm), ignore.case = TRUE, value = TRUE)[1]
emm <- emm %>% mutate(wk = as.numeric(as.character(Week)),
                      emm = response*100, lcl = .data[[lcol]]*100, ucl = .data[[ucol]]*100)

## ---- raw per-camera observations (original %, pre-squeeze) ------------------
raw <- cov %>% mutate(wk = as.numeric(as.character(Week)))

## ---- manual dodge: treatments side-by-side; raw nudged beside the mean -----
dodge  <- c(Glass = -0.22, SLIPS = 0, Acrylic = 0.22)   # treatment x-offset at each dive
RAWOFF <- 0.09                                          # raw sits just right of the mean
set.seed(1)
emm$x <- emm$wk + dodge[as.character(emm$Treatment)]
raw$x <- raw$wk + dodge[as.character(raw$Treatment)] + RAWOFF + runif(nrow(raw), -0.025, 0.025)

pal <- c(Glass = "#E07B54", SLIPS = "#5B9BD5", Acrylic = "#70AD47")

## ---- plot ------------------------------------------------------------------
p <- ggplot() +
  # raw camera points (small, translucent, open), offset beside the mean
  geom_point(data = raw, aes(x, pctArea, color = Treatment),
             shape = 1, size = 1.7, alpha = 0.45, stroke = 0.6) +
  # EMM trajectory line + CI whisker + mean marker
  geom_line(data = emm, aes(x, emm, color = Treatment, group = Treatment), linewidth = 0.9) +
  geom_errorbar(data = emm, aes(x, ymin = lcl, ymax = ucl, color = Treatment),
                width = 0.10, linewidth = 0.7) +
  geom_point(data = emm, aes(x, emm, color = Treatment), size = 3) +
  scale_color_manual(values = pal, breaks = c("SLIPS","Glass","Acrylic"),
                     labels = c("SLIPS","Uncoated glass","Acrylic")) +
  scale_x_continuous(breaks = 2:5,
                     labels = c("2\n(~7 d)","3\n(~14 d)","4\n(~20 d)","5\n(~27 d)")) +
  labs(
       # title = "Biofouling cover over the deployment by treatment",  # uncomment for slides/posters
       x = "Monitoring dive (~day of deployment)", y = "Biofouling cover (%)",
       color = "Treatment") +
  coord_cartesian(ylim = c(0, NA)) +
  theme_bw(base_size = 13) +
  theme(legend.position = "top", panel.grid.minor = element_blank())

## ---- save ------------------------------------------------------------------
setwd(OUT)
png("cover_trajectory_combined.png", width = 1800, height = 1200, res = 300)
print(p); dev.off()
cat("saved", file.path(OUT, "cover_trajectory_combined.png"), "\n")
