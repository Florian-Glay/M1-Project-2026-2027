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
| Case 2: double layer | `case_2_model.mph` | Coarse, Normal, Extra fine | ANA | 1 % | `Cas_2_validation` (one mesh) |
| Case 4: layered CM1 / CM2 / CM1 | `milieu_heterogene_3_tranches_coarse.mph` | Coarse, Normal, Extra fine | ANA (763.64 Ω) | 1 % | `Cas_4_validation` |
| TiC chip, 2 electrodes | `26_04_02_TiC_elec.mph` | Coarse, Normal, Fine, Finer | FEM | none (cross-check) | `Cas_7_TiC` |
| TiC chip, 4 electrodes | `26_04_02_TiC_elec.mph` | Coarse, Normal, Fine, Finer | FEM | none (cross-check) | `Cas_7_TiC` |

Case 3 (four-point probes) is not in the list. Its saved runs in the repository are 2-point runs, and BIOCAD's 4-point probe path is not finished.

## Checks (`tests/validation/case8_validation_tab.m`, MATLAB R2024a)
The script drives the tab through the same actions the buttons call. It saves the screenshots of this folder and `validation_tab_log.txt`.

Saved runs, shown in the tab (every mesh of every case):
- Case 1 and Case 4: PASS on all three meshes. Largest error 0.0044 % (SPICE, Case 4 extra fine).
- Case 2: SPICE PASS (8e-7 %). FEM FAIL, 8.6 % at 10 GHz. This comes from the saved Case 2 run itself, not from the tab. See "Case 2 FEM" below.
- TiC: the gaps of section 7 (5.35 % down to 2.94 % with 2 electrodes, 1.14 % with 4 electrodes on the finer mesh).

New runs started from the tab (coarse mesh, results in a temporary folder):

| Case | Time | SPICE vs ANA | FEM vs ANA | Gap to the saved run | Result |
|---|---|---|---|---|---|
| Case 1 | 30 s | 6e-7 % | 4e-4 % | SPICE 0 %, FEM 5e-5 %, ANA 0 % | PASS |
| Case 4 | 16 s | 5e-7 % | 1e-4 % | SPICE 0 %, FEM 9e-5 %, ANA 2e-13 % | PASS |
| Case 2 | 379 s | 8e-7 % | 9.7 % at 10 GHz | SPICE 0 %, FEM 1.1 %, ANA 0 % | FAIL (FEM) |
| TiC 2 electrodes | 94 s | SPICE vs FEM: 5.35 % (same as section 7) | | SPICE 0 %, FEM 5e-10 % | cross-check |

Screenshots: `saved_<case>.png` (saved runs) and `run_<case>_coarse.png` (new runs).

The tab is built in code (`utils/buildValidationTab.m`, called from `biocadStudyUI` at start-up), like the other added tabs, so `biocad.mlapp` was not changed. It uses only plain `uigridlayout`, `uipanel` with a line border, drop-downs, check boxes and `uiaxes`, so it works on R2024a. The checks above ran on R2024a.

## Bug found and fixed: stale domains between two studies
Running Case 4 and then Case 1 in the same session gave a wrong analytical result for Case 1: 757.58 Ω instead of 666.67 Ω (FAIL at 12 %). BIOCAD keeps its data in a global `tlm` structure. `src/RechercheIndice3Dnew.m` added the domains of the new model to it, but never removed the old ones. The Case 4 "Matrix" domain stayed in place, and the analytical solver treated Case 1 as a layered medium. This happens in the normal app as well, whenever two models are run one after the other. The fix starts the domain indices afresh at every study. After it, the same sequence gives 666.67 Ω and PASS.

## Case 2 FEM
On Case 2, SPICE matches the analytical solution to 8e-7 %. The model's COMSOL FEM study departs from it above about 10 MHz: 0.6 % at 21.5 MHz, 2.7 % at 100 MHz, 8.6 % at 10 GHz on the saved run (9.7 % on the coarse mesh). SPICE uses the same mesh and the same materials, so the cause is likely in how the FEM study is set up for this model at high frequency; it was not investigated further. Case 2 belongs to the teammates; this is noted for them and was not changed here.

## How to use it
1. Open BIOCAD (`biocad` in MATLAB). The Validation tab is the last tab.
2. Pick a case and a mesh. Read the description box: it gives the hand value and the pass rule.
3. Click **Show the saved reference run** to see the saved results at once, or **Run this case** to compute them again. A run takes 20 s (Case 1 or 4, coarse) to about 6 min (Case 2), or 2 to 20 min for the TiC chip.
4. Read the summary under the plots: PASS or FAIL for each method, and the gap to the saved run.
5. Running a case loads its model in the app, in place of the model loaded from the File tab.
