# Section 6: validation of the comparison tool

## What is tested
This section checks the comparison engine itself (`utils/CompareResults.m` and `utils/compareSimulations.m`), not a new simulation. It feeds the engine results whose answer is already known. The same engine drives two tabs of the app:
- **Simulation > Comparison** compares SPICE, FEM and ANA within one run.
- **Compare simulations** compares two runs with the same method.

Inputs are the saved runs `Cas_1_validation/Cas_1_normal` and `Cas_4_validation/Cas_4_normal` (10 Hz to 10 GHz, 9 points per decade). The section also uses two synthetic Case 1 results on other frequency grids, written by the check script.

## Results: 31 of 31 checks pass
The full list is in `case6_checks.csv`, with one line per check: the expected value, the value the tool gives, and pass or fail.

**1. The same result loaded twice.** Case 4 normal was compared with itself for SPICE, FEM and ANA. The complex gap and the phase gap are exactly 0 at every frequency, and the two curves lie on top of each other (`same_twice_<method>.png`).

**2. Case 1 against Case 4.** Case 1 is the reference (SIM1). The hand value comes from the two formulas:

e(f) = 100·|Z4(f) − Z1(f)| / |Z1(f)|, with Z1 = L/[S(σ+jωε)] and Z4 = (L1+L3)/[S(σ1+jωε1)] + L2/[S(σ2+jωε2)]

| f | Hand gap | Tool (ANA) |
|---|---|---|
| 10 Hz | 14.5455 % | 14.5455 % |
| 10 MHz | 14.535 % | 14.535 % |
| 100 MHz | 13.633 % | 13.633 % |
| 1 GHz | 4.516 % | 4.516 % |
| 10 GHz | 2.693 % | 2.693 % |

At low frequency the gap is (763.64 − 666.67)/666.67 = 14.545 %. Above about 100 MHz it falls, because the capacitive part of each medium takes over. That drop is expected, not an error.

Largest difference between the tool and the hand value over 10 Hz to 10 GHz:

| Method | Complex gap | \|Z\| gap | Phase gap |
|---|---|---|---|
| ANA | 3e-13 points of % | 3e-13 points of % | 3e-14 deg |
| SPICE | 1e-6 points of % | 1e-6 points of % | 7e-8 deg |
| FEM | 4e-4 points of % | 4e-4 points of % | 1e-5 deg |

The SPICE and FEM differences are the small numerical errors of each method, already measured in Cases 1 and 4. They are not an error of the tool. The full curves are in `gap_case1_vs_case4_<method>.csv` (hand and tool values side by side) and `case1_vs_case4_<method>.png`.

**3. Units and conventions.**
- |Z| is in ohms, and in dB relative to 1 Ω on the Bode plot: 666.67 Ω = 56.478 dB.
- The phase is arg(Z) in degrees, negative for a capacitive load: −46.8° at 359 MHz for Case 1, the same as the formula.
- The Nyquist plot shows −Im(Z) against Re(Z), so the RC arc sits above the axis. Its top is 332.65 Ω, about R/2 (`case1_vs_case4_nyquist.png`).

**4. Different frequency grids.** Case 4 (10 Hz to 10 GHz, 9 points per decade) was compared with a Case 1 result on 100 Hz to 1 GHz at 7 points per decade (`Cas_1_ANA_grille_7ppd_100Hz_1GHz`). The tool:
- reports the 18 Case 4 frequencies outside the other run's range and leaves them out. Nothing is extrapolated, and the gap curve has holes there (`different_grid.png`);
- says that the other run was interpolated onto the reference frequencies;
- gives the gap with an interpolation error of at most 0.024 points of %.

With no common range at all (a run from 100 GHz to 1 THz), it refuses to compare and says so.

**5. Parameters and legends.** Every curve is named after its simulation folder, for example "SIM1: Cas_1_normal" and "SIM2: Cas_4_normal". The same run loaded twice shows "(loaded twice)". The summary lists the settings of each run and the ones that differ (here: Matrix 1.1 S/m, εr 75 only in Case 4).

## Bugs found and fixed
1. **Different grids: the gap outside the common range was drawn as 0 %.** Points that could not be compared were plotted at zero (or at the bottom of the axis), so they looked like a perfect match. They are now left empty.
2. **Different grids: interpolation added up to 0.53 points of % to the gap.** The engine used linear interpolation in log(f). It now uses shape-preserving cubic interpolation (pchip), which brings this down to 0.024. Points outside the range still give NaN, so there is no extrapolation. The note now gives the other run's range and recommends using the same grid for a validation.
3. **Legends did not name the simulations.** The curves were labelled only "SIM1" and "SIM2". They now carry the folder name, and the legends no longer turn "_1" into a subscript.
4. **Simulation parameters were not kept.** A result folder held no record of the model, mesh, materials or frequencies used. Every study now writes `run_params.json` next to its results (`utils/biocadRunParams.m`, called from `assignAndRun`). Both comparison tabs show these settings and list the differences. For the Case 1 and Case 4 runs made before this change, `run_params.json` was rebuilt from their README and is marked as such.
5. **No Nyquist view in the comparison tabs.** Both tabs now have a "Top plot" choice: Bode |Z| (dB re 1 Ω) or Nyquist (−Im(Z) against Re(Z)). Axis labels now state the units.
6. **The Comparison tab hid interpolation notes.** It showed only warnings. Notes, settings and the number of points compared now appear in its summary too.
7. **Compare simulations could only be loaded through folder dialogs.** `buildSimulationComparisonTab(app, 'load', folder1, folder2)` now loads two runs directly. The tests use it, and so will the Validation tab (section 8).

## How to reproduce
From the repository root, in MATLAB:
```matlab
addpath('src','utils','tests/validation')
T = case6_comparison_check;   % the 31 checks, case6_checks.csv and gap CSVs
case6_screenshots             % the Compare simulations screenshots
```
In the app: open **Compare simulations**. Choose `Cas_1_validation/Cas_1_normal` as Simulation 1 and `Cas_4_validation/Cas_4_normal` as Simulation 2, pick a method, and read the gap at low frequency (14.5 %).
