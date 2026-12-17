# Section 8: the Validation tab

## What it does
BIOCAD has a new **Validation** tab, after "Compare simulations". The user picks a predefined test case and clicks **Run this case**. BIOCAD then:
1. loads the case's COMSOL model itself, with no file to open by hand;
2. applies the case settings: mesh size, frequency range, points per decade, 25 mV excitation and the methods;
3. runs SPICE, FEM and ANA through the normal study (or, for the TiC chip, the section 7 cross-check);
4. shows Bode (or Nyquist), phase and error plots against the reference method, with the 1 % limit;
5. writes a summary: the low-frequency value, the largest complex error of each method with PASS or FAIL, and the gap to the saved reference run of the same case.

**Show the saved reference run** displays the saved results of the case at once, without running anything. **Open in the Simulation tab** opens the run in the usual SPICE / FEM / ANA / Comparison tabs. **Compare with the saved run** loads the new run and the saved one into "Compare simulations".

## Cases
The list is in `utils/biocadValidationCases.m`. Adding a case there adds it to the tab.

| Case | Model | Meshes | Reference | Limit | Saved runs |
|---|---|---|---|---|---|
| Case 1: homogeneous medium, 2 electrodes | `milieu_homogene_2_electrodes_coarse.mph` | Coarse, Normal, Extra fine | ANA (666.67 Ω) | 1 % | `Cas_1_validation` |
| Case 2: double layer | `case_2_model.mph` | Coarse, Normal | ANA | 1 % | `Cas_2_direct_solver` |
| Case 3: four-point probes | `case_3_1_model.mph` | Coarse, Normal, Extra fine | ANA (333.33 Ω) | 1 % | `Cas_3_validation` |
| Case 3 with double layer | `case_3_2_model.mph` | Coarse, Normal | ANA (333.33 Ω) | 1 % | `Cas_3_validation` |
| Case 4: layered CM1 / CM2 / CM1 | `milieu_heterogene_3_tranches_coarse.mph` | Coarse, Normal, Extra fine | ANA (763.64 Ω) | 1 % | `Cas_4_validation` |
| TiC chip, 2 electrodes | `26_04_02_TiC_elec.mph` | Coarse, Normal, Fine, Finer | FEM | none (cross-check) | `Cas_7_TiC` |
| TiC chip, 4 electrodes | `26_04_02_TiC_elec.mph` | Coarse, Normal, Fine, Finer | FEM | none (cross-check) | `Cas_7_TiC` |

## Checks (`tests/validation/case8_validation_tab.m`, MATLAB R2024a)
The script drives the tab through the same actions the buttons call. It saves the screenshots of this folder and `validation_tab_log.txt`.

Saved runs, shown in the tab (every mesh of every case):
- Cases 1 to 4: PASS on every mesh. Largest error 0.0044 % (SPICE, Case 4 extra fine).
- TiC: the gaps of section 7 (5.35 % down to 2.94 % with 2 electrodes, 1.14 % with 4 electrodes on the finer mesh).

New runs started from the tab (coarse mesh, results in a temporary folder):

| Case | Time | SPICE vs ANA | FEM vs ANA | Result |
|---|---|---|---|---|
| Case 1 | 83 s | 6e-7 % | 4e-4 % | PASS |
| Case 2 | 943 s | 8e-7 % | 2e-4 % | PASS |
| Case 3 | 37 s | 5e-7 % | 8e-4 % | PASS |
| Case 3 with double layer | 854 s | 5e-7 % | 2e-4 % | PASS |
| Case 4 | 39 s | 5e-7 % | 1e-4 % | PASS |
| TiC 2 electrodes | 216 s | SPICE vs FEM: 5.35 % (same as section 7) | | cross-check |
| TiC 4 electrodes | 204 s | SPICE vs FEM: 2.07 % (same as section 7) | | cross-check |

Every new run matches its saved run (gap below 1e-4 %). The times were measured while the laptop was in use; they can be two to three times shorter. The buttons **Open in the Simulation tab** and **Compare with the saved run** were checked as well.

Screenshots: `saved_<case>.png` (saved runs) and `run_<case>_coarse.png` (new runs of Cases 1, 3, 4 and the TiC chip). For the double-layer cases, see `saved_case2.png` and `saved_case3dl.png`. Take the screenshots with the BIOCAD window on the screen: in a hidden window, the plots of a new run are captured on top of each other.

The tab is built in code (`utils/buildValidationTab.m`, called from `biocadStudyUI` at start-up), like the other added tabs, so `biocad.mlapp` was not changed. It uses only plain `uigridlayout`, `uipanel` with a line border, drop-downs, check boxes and `uiaxes`, so it works on R2024a. The checks above ran on R2024a.

## Bug found and fixed: stale domains between two studies
Running Case 4 and then Case 1 in the same session gave a wrong analytical result for Case 1: 757.58 Ω instead of 666.67 Ω (FAIL at 12 %). BIOCAD keeps its data in a global `tlm` structure. `src/RechercheIndice3Dnew.m` added the domains of the new model to it, but never removed the old ones. The Case 4 "Matrix" domain stayed in place, and the analytical solver treated Case 1 as a layered medium. This happens in the normal app as well, whenever two models are run one after the other. The fix starts the domain indices afresh at every study. After it, the same sequence gives 666.67 Ω and PASS.

## Case 2 and Case 3
Both first failed and were then fixed in BIOCAD: the Case 2 FEM current above 10 MHz (COMSOL's default solver was not accurate enough) and the missing four-point measurement of Case 3. The causes and the changes are in `simulation/Cas_3_validation/README.md`.

## How to use it
1. Open BIOCAD (`biocad` in MATLAB). The Validation tab is the last tab.
2. Pick a case and a mesh. Read the description box: it gives the hand value and the pass rule.
3. Click **Show the saved reference run** to see the saved results at once, or **Run this case** to compute them again. A run takes 20 s (Case 1 or 4, coarse) to about 15 min (double-layer cases), or 2 to 20 min for the TiC chip.
4. Read the summary under the plots: PASS or FAIL for each method, and the gap to the saved run.
5. Running a case loads its model in the app, in place of the model loaded from the File tab.
