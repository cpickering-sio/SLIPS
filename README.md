# SLIPS — anti-biofouling camera-port field trial

Analysis, processing, and figure code for the **SLIPS** (Slippery Liquid-Infused
Porous Surface) anti-biofouling experiment reported in *"Evaluation of a
Transparent, Non-toxic Camera Lens Coating to Prevent Biofouling."* Three view-port
treatments — **SLIPS-coated glass, uncoated glass, and factory-standard acrylic**
(× 4 replicate housings each = 12 cameras) — were deployed off Scripps Beach
(La Jolla, CA) for a ~29-day trial (21 Aug – 19 Sep 2026), with a preliminary
Maui trial (29 Mar – 6 May 2026). This repository holds the pipeline from raw
images to the published figures and statistics.

> **Code only.** Raw imagery, video, and large binaries are intentionally
> excluded (see `.gitignore`). Small derived tables needed to reproduce the
> analyses are included under [`data/`](data/).

Biofouling was quantified three ways: **dry-mass accrual** on the ports,
**% cover** (external diver monitoring + internal end-point), and **optical
clarity** (three no-reference image metrics: Michelson contrast, Laplacian
variance, intensity SD).

## Manuscript figures & tables → source

| Manuscript item | Produced by |
|---|---|
| Fig. 4 — experimental array | `figures/make_experimental_layout.py` (design figure: `figures/make_design_figure.py`) |
| Fig. 6 — before/after checkerboard, all ports | `figures/before_after_replicates.py` |
| Fig. 7 — external monitoring % cover progression | `biofouling_cover/monitoring/` pipeline |
| Fig. 8 — dry-mass accrual (Scripps + Maui) | `figures/drymass_sidebyside.R` |
| Tables 5, 7 — monitoring % cover (beta GLMM) | `biofouling_cover/monitoring/cover_beta_glmm_monitoring.R` |
| Fig. 9 — monitoring % cover trajectory | `biofouling_cover/monitoring/cover_trajectory_combined.R` |
| Fig. 11 — inner-port % cover (Day-27) | `biofouling_cover/inner_cam/inner_cover_stats.R` |
| Fig. 12 — optical clarity vs. wave forcing | `figures/optical_timeseries_3x3.m` |
| Fig. 13 / Table 8 — cubic-spline LMM trajectories | `optical_clarity/cubic_lmm_optical.R`, `optical_clarity/optical_trajectory_figure.R` |
| Table 6 — dry-mass by camera | `dry_mass/biofouling_mass_sim.R` |

## Repository layout

| Folder | Contents |
|---|---|
| [`preprocessing/`](preprocessing/) | Raw Olympus `.ORF` → half-resolution 16-bit **linear** grayscale TIFF (LibRaw + ImageMagick) + conversion tutorial. `slips_gray_linear.sh` is the pipeline used for **both** the optical-clarity metrics **and** the monitoring % cover images. |
| [`optical_clarity/`](optical_clarity/) | Optical-clarity statistics (Michelson contrast, Laplacian variance, intensity SD). `lmm_optical.R` — the straight-line linear mixed model `metric ~ Treatment * Day + (1 \| Camera)`; its residual diagnostics motivated the refinement. `cubic_lmm_optical.R` — the **natural-cubic-spline LMM reported in the manuscript** (Table 8), with results log and per-camera random intercepts (`ranef_*.csv`). `optical_trajectory_figure.R` — the modeled-vs-observed trajectory figure (Fig. 13), with cam4/cam5 dropout bands. See `metric_families.md` for each metric's distribution/link rationale. |
| [`biofouling_cover/`](biofouling_cover/) | Biofilm **% cover** — two analyses. `monitoring/` (weekly diver TG-6 survey): `make_roi_crops.py` crops each port ROI from the grayscale-linear images, ports are **manually segmented**, then a **beta GLMM** (`cover_beta_glmm_monitoring.R`) models cover over time. `inner_cam/` (autonomous-camera end-point, Day-27): **manual segmentation** (`Results_manual.csv`) analyzed with a single-endpoint **Welch's *t*-test + Games–Howell** (`inner_cover_stats.R`). |
| [`dry_mass/`](dry_mass/) | Dry-mass biofouling statistics (`biofouling_mass_sim.R`): Welch's *t*-test, Cohen's *d*, Games–Howell. |
| [`figures/`](figures/) | Figure-generation scripts (experimental layout, before/after replicates, dry-mass side-by-side) and the MATLAB optical-clarity time-series + wave-forcing plot (`optical_timeseries_3x3.m`). |
| [`rois/`](rois/) | `camera_crops/` — rotated per-camera crop ROIs used for optics/inner-cam; `percent_cover_fiji/` — the ROIs used for the monitoring % cover. |
| [`data/`](data/) | Small derived CSVs used as analysis inputs (metrics master, monitoring % cover, inner-port cover, wave aggregate, dry mass). |
| [`hardware/`](hardware/) | Camera documentation: `tg6/` (diver monitoring camera) and `wayne_cameras/` (the autonomous "Coral Cam" time-lapse units). |
| [`maui/`](maui/) | Preliminary Maui trial — dry-mass stats (`stats/biofouling_mass_sim.R`, Fig. 8B) and data; reported descriptively (see its README). |
| [`archive/`](archive/) | Exploratory / superseded code **not used in the paper** (GAMM, SAM inner-cam, earlier time-series and mosaic drafts). See [`archive/README.md`](archive/README.md). |

## Image processing — Biofouling Analyzer

Optical-clarity image processing (per-camera ROI cropping and metric measurement
on the grayscale frames) was performed with the **Biofouling Analyzer** tool:

- **https://oceaneboulais.github.io/biofouling-analyzer/**

Per-camera crop regions are in [`rois/camera_crops/`](rois/camera_crops/); the
monitoring % cover ROIs are in [`rois/percent_cover_fiji/`](rois/percent_cover_fiji/).
The resulting per-image metrics master feeds the models in `optical_clarity/`.

## Requirements

- **LibRaw** (`dcraw_emu`) and **ImageMagick** (`magick`): `brew install libraw imagemagick`
- **Python 3** with `numpy`, `pillow` (plus `matplotlib` for the figure scripts)
- **R** with `tidyverse`, `ggplot2`, `lme4`, `lmerTest`, `splines`, `patchwork`, `glmmTMB`, `emmeans`
- **MATLAB** for `figures/optical_timeseries_3x3.m`
- **Fiji / ImageJ** and **Notability** for the manual % cover segmentation

## Pipeline overview

1. **Preprocess** — `preprocessing/slips_gray_linear.sh` converts raw `.ORF` to
   linear 16-bit grayscale TIFFs (identical radiometric treatment across dates),
   used for both optics and the monitoring % cover.
2. **Optical metrics** — measured within the per-camera crop ROIs
   (`rois/camera_crops/`) via the Biofouling Analyzer → metrics master in `data/`.
3. **Optical models** — `optical_clarity/lmm_optical.R` (linear LMM) then
   `cubic_lmm_optical.R` (reported cubic-spline LMM); `optical_trajectory_figure.R`
   and `figures/optical_timeseries_3x3.m` draw the figures.
4. **% cover** — monitoring: `make_roi_crops.py` → manual segmentation → beta GLMM
   (`cover_beta_glmm_monitoring.R`); inner-port end-point:
   `inner_cam/inner_cover_stats.R`.
5. **Dry mass** — `dry_mass/biofouling_mass_sim.R` and `figures/drymass_sidebyside.R`.

## License

MIT — see [`LICENSE`](LICENSE).

## Citation

See [`CITATION.cff`](CITATION.cff). Please cite the archived release (Zenodo DOI,
added on first release) when using this code.

  ## Development note
  Portions of the analysis, processing, and figure-generation code in this
  repository were drafted with the assistance of Claude Code (Anthropic), with all
  code reviewed, tested, and validated by the author.
