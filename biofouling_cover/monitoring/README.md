# Monitoring % cover (diver TG-6 survey images)

Biofilm **% cover** on each camera's port, measured from the diver monitoring
survey photos (Olympus TG-6, see [`../../hardware/tg6/`](../../hardware/tg6/)).
One port ROI per **camera × dive × light condition** (N = no dive light,
Y = dive light).

## Pipeline

```
raw .ORF
   │  preprocessing/slips_gray_linear.sh        (linear 16-bit grayscale TIFFs)
   ▼
MONITORING_grayscale_linear/*.tiff
   │  make_roi_crops.py                         (crop each 179x179 port ROI)
   ▼
monitoring_ROI_%cover/crops/*.png
   │  cover_macro_monitoring_FIJI.ijm           (Fiji: threshold -> measure area)
   ▼
% cover per crop
   │  cover_beta_glmm_monitoring.R              (beta GLMM, Treatment x Week)
   ▼
result
```

## Files

| File | Role |
|---|---|
| `make_roi_crops.py` | Crops each port ROI out of the grayscale-linear images. ROI origins (`ROI_x, ROI_y, ROI_w, ROI_h`) and source frames are read from the version-controlled registry [`../../data/monitoring_ROI_placement.csv`](../../data/monitoring_ROI_placement.csv); applies a circular mask and 1–99% contrast stretch; writes labelled PNG crops to the drive and the key to [`../../data/monitoring_crops_key.csv`](../../data/monitoring_crops_key.csv). |
| `roi_mosaic.py` | Contact-sheet QA mosaic (columns = camera 1–12, rows = dive) built from the same registry; **defaults to the lighted (Y) set** (`python3 roi_mosaic.py N` for no-light). Camera headers colored by treatment. |
| `cover_macro_monitoring_FIJI.ijm` | Fiji/ImageJ macro: 16-bit threshold (0–252) and `Measure` to get fouled area fraction on each (hand-segmented) crop. |
| `cover_beta_glmm_monitoring.R` | Beta GLMM (logit link, `glmmTMB`): `p ~ Treatment * Week + (1 | Camera)`. Primary test = Treatment × Week interaction. Reads [`../../data/cover_monitoring.csv`](../../data/cover_monitoring.csv); writes results/figures to `outputs/`. |
| `cover_trajectory_combined.R` | One-panel cover-trajectory figure (manuscript **Fig. 9**): beta-GLMM EMMs ± 95% CI with per-camera raw points. Reads the same CSV; writes `outputs/cover_trajectory_combined.png`. |

## Data (in [`../../data/`](../../data/))
- `monitoring_ROI_placement.csv` — per-image port ROI origins (the placement table `make_roi_crops.py` reads).
- `monitoring_crops_key.csv` — maps each crop PNG to camera / dive / date / treatment / light.
- `cover_monitoring.csv` — measured % cover feeding the GLMM.

## Notes
- The ROIs are a fixed **179 × 179 px** circle tracking the same physical port;
  the N and Y images place that port at different frame positions, so each has
  its own logged origin.
- The registry and key CSVs are read via a repo-relative path, so only the drive
  **image** paths (`LIN`, `CROPS`) inside `make_roi_crops.py` / `roi_mosaic.py`
  need editing for a new machine.
