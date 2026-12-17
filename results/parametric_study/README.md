# Parametric-sweep campaign (v3 report)

Produced by `scripts/run_parametric_study.m` on 16–17 December 2026
(MATLAB R2026b, COMSOL 6.3, Xyce under WSL). These results are the inputs of
`docs/reports/BIOCAD_Parametric_Sweep_Report_v3.docx`.

| Folder | Study | Model | Parameter(s) | Runs | Mesh |
|---|---|---|---|---|---|
| `validation_parametric_sweep/` | V | case 4, case 2 | σ CM2, εr CM2, Cdl (3 × 3) | 9 | level 9 |
| `G_case4_grid_sigma_epsr/` | G | case 4 | σ CM2 × εr CM2 (3 × 3 grid) | 9 | level 9 |
| `P_case3_2_Cdl_probes/` | P | case 3.2 | Cdl, electrodes and probes | 5 | level 9 |
| `T_TiC_CM2_sigma/` | T_sigma | TiC | σ CM2 = 1.5 S/m × {0.25 … 4} | 5 | level 8 |
| `T_TiC_CM2_epsr/` | T_epsr | TiC | εr CM2 = 80 × {0.25 … 4} | 5 | level 8 |
| `T_TiC_Cdl/` | T_Cdl | TiC | Cdl = 0.0100 F/m² × {0.25 … 4} | 5 | level 8 |
| `M_case2_mesh_level*/` | M_case2 | case 2 | one run per mesh level (cost) | 1 each | 9 → 5 |
| `M_TiC_mesh_level*/` | M_TiC | TiC | one run per mesh level (cost) | 1 each | 7, 6 |

Each sweep folder holds `run_xxx/` (normal BIOCAD results), `sweep.mat`,
`sweep_runs.csv`, `sweep_spectra.csv` and `overlay_*.png`.

Campaign files: `campaign_log.csv` (status and duration of each study),
`campaign.mat` (reference values, folders), `campaign_info.json`
(software and computer), `matlab_console.txt` (full console output),
`screenshots/` (BIOCAD window).

`validation_parametric_sweep/summary.csv` lists the 27 validation checks
(all passed, tolerance 1 %); `timing.csv` the time of each validation run.
