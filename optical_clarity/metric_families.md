# Variables, data types, and model distributions

Reference note for the SLIPS analysis. It documents **(1)** the data type of each
variable and **(2)** the response distribution ("family") and link function used
for each metric, with justification. The model *structure* (e.g. smooth of time
per treatment + camera random intercept) lives in the analysis scripts; this note
explains **why each variable and metric is modeled the way it is.**

Two rules drive everything here:
1. **The response's data type picks the distribution (family).**
2. **The predictor's data type picks how it enters the model.**

---

## 1. Data types

### Quick primer
- **Continuous** — any value in a range (a measurement). May be *unbounded*, *bounded* (e.g. a proportion in [0,1]), or *positive and right-skewed* (≥0 with a long tail).
- **Categorical (nominal)** — labels/groups with **no inherent order** (e.g. treatment, camera).
- **Ordinal** — ordered categories (not used here).
- **Binary** — exactly two categories / yes–no (not a response here).
- **Count** — non-negative integers (not used here).

### Predictors / design variables
| Variable | Type | Notes |
|---|---|---|
| **Treatment** | Categorical (nominal), 3 levels | Glass / SLIPS / Acrylic; no order. Enters as a factor with **Glass as the reference**. |
| **Camera** | Categorical (nominal), 12 levels | Used as a **random effect** (grouping factor), not a fixed predictor. |
| **Time** | **Continuous** (Day, 0–28) for optical clarity; **Categorical** (Week factor) for monitoring % cover | Same clock, modeled two ways — see note below. |

### Response / outcome variables
| Variable | Type | Family used | Why |
|---|---|---|---|
| **Michelson contrast** | Continuous, **bounded [0,1]** (index/proportion) | Beta (logit) | stuck between 0 and 1 |
| **Laplacian variance** | Continuous, **positive & right-skewed** (0→∞) | Gamma (log) | can't be negative; skewed |
| **Intensity SD** | Continuous, positive but far from 0 | Gaussian (identity) | symmetric, no bound issue |
| **Dry-mass gain (ΔW)** | Continuous, essentially unbounded (g) | Gaussian (Welch t-test) | ordinary measurement |
| **% cover** (monitoring & underwater) | Continuous, **bounded proportion [0,1]** | Beta GLMM (logit) | a fraction of area covered |

### The Time nuance (continuous vs categorical)
Time is modeled **two ways**, each matched to the sampling density:
- **Optical clarity → continuous** (Day 0–28): ~29 dense time points, so time is a continuous trend — a slope (LMM) or a smooth curve (GAMM).
- **% cover monitoring → categorical** (Week as a factor): only ~4–5 discrete weeks, too few for a trend, so each week is its own category.

### % cover is a proportion, not binary
% cover is a **continuous proportion (0–1)**, not binary. Binary would be scoring
each point as fouled/clean (yes/no); aggregating those into a *fraction of area*
makes it a continuous bounded proportion → **Beta**, not a logistic (binary) model.

---

## 2. Response distributions (families & links) by metric

The GAMM structure is identical across the three optical metrics; only the family
and link differ, chosen so fitted values and confidence intervals stay within each
metric's feasible range.

### Michelson contrast → Beta regression (logit link)
- **Scale/bounds:** normalized contrast index, (Imax−Imin)/(Imax+Imin), bounded **[0,1]** (observed ~0.4–0.95).
- **Problem with Gaussian:** unbounded & symmetric → can predict values and CIs **above 1 or below 0** (we observed CIs > 1).
- **Family/link:** **Beta** distribution (defined on (0,1); the standard model for continuous proportions) with a **logit link** (maps (0,1) ↔ ±∞; predictions back-transform into (0,1), so intervals never leave the range).
- **Justification:** correct distribution for a bounded index; keeps predictions/CIs in-range; **internally consistent** with the Beta GLMM used for % cover; resolved the Gaussian residual misfit. Values exactly at 0/1 (which Beta can't take) are nudged infinitesimally inward; none occurred in practice.

### Laplacian variance → Gamma (log link)
- **Scale/bounds:** variance of the image Laplacian (sharpness/edge energy) — **strictly positive, no upper bound, strongly right-skewed** (observed ~2–1200).
- **Problem with Gaussian:** allows negatives and assumes constant, symmetric variance; a variance **cannot be negative**, yet Gaussian CIs dipped **below 0** at late time points, and the data are right-skewed with spread that grows with the mean.
- **Family/link:** **Gamma** distribution (positive, continuous, right-skewed; variance scales with the mean) with a **log link** (keeps fitted values/CIs strictly positive; effects are multiplicative/proportional).
- **Justification:** respects the positivity bound (no negative variances); handles skew and the mean–variance relationship; log link gives interpretable proportional effects and positive intervals. (A log-transform-then-Gaussian addresses the same issues; Gamma-log is the more direct, principled choice.)

### Intensity SD → Gaussian (identity link)
- **Scale/bounds:** standard deviation of pixel intensities — positive in principle but observed **far from 0** (~13–79).
- **Why no transform:** although SD can't be negative, the data sit well clear of the 0 boundary and are reasonably symmetric, so Gaussian predictions/CIs stay in range (no boundary crossing).
- **Family/link:** **Gaussian**, identity link (unchanged).
- **Justification:** parsimony — a transform is only warranted when the simpler model fails, and here it doesn't (CIs stay positive, diagnostics acceptable, directly comparable to the linear model).

---

## Guiding principle
Each family was chosen **a priori from the metric's measurement scale and natural
bounds — not to change the result.** The link functions guarantee fitted values
and confidence intervals stay feasible (0–1 for Michelson, >0 for Laplacian
variance, unrestricted-but-away-from-0 for intensity SD). The scientific
conclusion is **identical under every family**: the treatment-by-time divergence
(SLIPS departing from the controls) stays highly significant (all difference-smooth
p < 10⁻⁴). The family choice affects only *how uncertainty is represented*, not
*whether the effect exists*.

| Metric | Natural range | Family | Link | Reason |
|---|---|---|---|---|
| Michelson contrast | [0, 1] | Beta | logit | bounded index → CIs stay in (0,1) |
| Laplacian variance | (0, ∞), right-skewed | Gamma | log | positive & skewed → CIs stay >0, variance ∝ mean |
| Intensity SD | [0, ∞), far from 0 | Gaussian | identity | symmetric, clear of the bound → no transform needed |
