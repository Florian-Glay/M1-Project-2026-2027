# How to run the validation sections 6, 7 and 8

You need MATLAB R2024a, COMSOL 6.3 with LiveLink, and Xyce under WSL, the same as for the app.
In MATLAB, first go to the BIOCAD folder (the one with `biocad.mlapp`):
```matlab
cd('C:\Users\User\OneDrive\Desktop\Project-Git\M1-Project-2026-2027')
addpath('src', 'utils', 'tests/validation')
```

## Section 6: the comparison tool
**With a script (1 minute, no COMSOL needed):**
```matlab
case6_comparison_check
```
You should see `31 of 31 checks pass.` at the end. The details are in `simulation/Cas_6_validation/case6_checks.csv`.

**In the app:**
1. Run `biocad`, then open the **Compare simulations** tab.
2. For Simulation 1, click Browse and pick `simulation/Cas_1_validation/Cas_1_normal`. For Simulation 2, pick `simulation/Cas_4_validation/Cas_4_normal`.
3. Choose the method (SPICE, FEM or ANA). You should see a gap of about 14.5 % at low frequency, falling above 100 MHz.
4. Pick the same folder twice: the gap is 0 everywhere.
5. Change **Top plot** to Nyquist to see −Im(Z) against Re(Z).

## Section 7: the TiC chip, FEM against SPICE
**Quick check (about 2 minutes):**
```matlab
run_tic_crosscheck({'2pt'}, 6)
```
At the end it prints `Z2 SPICE vs FEM: max complex error 5.35 % (vs FEM P1: ...e-07 %)`. The second number (about 0.0000003 %) shows that SPICE is exact; the first one shrinks on finer meshes.

**Full study (about 1 h 30), then the tables and plots:**
```matlab
run_tic_crosscheck
case7_report
```
The results go to `simulation/Cas_7_TiC` (they replace the saved ones). Read `simulation/Cas_7_TiC/README.md` for the expected numbers: 2.94 % (2 electrodes) and 1.14 % (4 electrodes) on the finer mesh.

## Section 8: the Validation tab
**In the app:**
1. Run `biocad` and open the last tab, **Validation**. You do not need to load a model in the File tab.
2. Pick a case, for example "Case 4: layered medium CM1 / CM2 / CM1", and a mesh, for example Coarse.
3. Click **Show the saved reference run** to see the saved results at once. Or click **Run this case** to compute them again (about 20 s for Case 1 or 4 on the coarse mesh, 6 to 15 min for Case 2, 2 to 20 min for the TiC chip).
4. Look at the summary under the plots. For Case 4 you should see `ANA at 10 Hz: Re(Z) = 763.64 ohm`, SPICE and FEM PASS, and gaps to the saved run near 0 %.
5. **Open in the Simulation tab** shows the run in the usual tabs. **Compare with the saved run** opens it next to the saved one in "Compare simulations".

Note: running a case loads its model in the app, in place of the model from the File tab.

**With a script (checks every case and saves the screenshots):**
```matlab
case8_validation_tab                                   % saved runs only, 1 minute
case8_validation_tab({'case1','Coarse'; 'case4','Coarse'})   % also runs two cases, 1 minute
```
The summary lines go to `simulation/Cas_8_validation/validation_tab_log.txt`. Cases 1 to 4 must say PASS.

## Cases 2 and 3 (double layer, four-point probes)
**In the app:** open the **Validation** tab, pick the case and the **Coarse** mesh, then click **Run this case**.

| Case | What you should see |
|---|---|
| Case 2: double layer | `ANA at 100 Hz: Re(Z) = 666.67 ohm, Im(Z) = -31830.99 ohm`, SPICE and FEM PASS |
| Case 3: four-point measurement | `ANA at 10 Hz: Re(Z) = 333.33 ohm`, SPICE and FEM PASS |
| Case 3 with double layer | the same 333.33 ohm, SPICE and FEM PASS |

Case 3 is quick. The two double-layer cases take up to 15 min on Coarse and about 25 min on Normal.

**With a script (it replaces the saved runs):**
```matlab
run_case2_case3({'case3'}, {'Coarse'})
```
What was wrong before and what changed: `simulation/Cas_3_validation/README.md`.
