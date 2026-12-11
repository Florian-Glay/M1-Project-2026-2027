# Validation Case 4: layered medium (CM1 / CM2 / CM1)

## Setup
- Geometry: the Case 1 block, L = 1 mm long with section S = 1 mm², and an electrode at each end. The medium is cut into three slabs that each cover the whole section:
  - CM1, x = 0 to 0.3 mm
  - CM2, x = 0.3 to 0.7 mm
  - CM1, x = 0.7 to 1 mm
- Materials: CM1 has σ1 = 1.5 S/m and εr1 = 80. CM2 has σ2 = 1.1 S/m and εr2 = 75. There is no double layer.
- Excitation: 25 mV, voltage-driven. Z is computed from the total complex current. Frequency range: 10 Hz to 10 GHz, 9 points per decade.
- Models: `models/milieu_heterogene_3_tranches_{coarse,normal,extra_fin}.mph`, built from the Case 1 models by `tests/validation/build_case4_models.m`. Electrodes, terminals and study are unchanged. COMSOL selections:
  - "MilOrg" holds the two CM1 slabs, with material "Culture medium".
  - "Matrix" holds the CM2 slab, with material "Matrix".
  - BIOCAD reads both materials into the Culture medium and Matrix panels.
- Mesh density slider in BIOCAD: 6 (coarse), 5 (normal), 2 (extra-fine).

## Analytical reference
Z(f) = (L1 + L3) / [S (σ1 + jωε1)] + L2 / [S (σ2 + jωε2)], with εi = ε0·εri.

This is two parallel RC blocks in series:
- CM1, 0.6 mm: R1 = 400 Ω and C1 = 1.18 pF.
- CM2, 0.4 mm: R2 = 363.64 Ω and C2 = 1.66 pF.
- Low-frequency resistance: R1 + R2 = **763.64 Ω**.

BIOCAD's analytical solver (ANA) now handles this case. When the model has a "Matrix" selection, `src/mediumSlabs.m` reads the total length of each medium from the mesh (its volume divided by S), and `seriesSlabImpedance` adds the slabs in series. Before this change, ANA ignored the matrix.

## Results (max complex error over 10 Hz to 10 GHz, against the exact formula)

| Mesh | Nodes / tetrahedra | FEM DOF | FEM time | SPICE R+C | Xyce time | SPICE error | FEM error | ANA error |
|---|---|---|---|---|---|---|---|---|
| Coarse | 710 / 3,145 | 3,988 | 9 s | 3,086 + 3,086 | 2 s | 5e-7 % | 2e-4 % | 2e-13 % |
| Normal | 2,244 / 11,042 | 13,603 | 16 s | 11,100 + 11,100 | 19 s | 5e-7 % | 5e-4 % | 2e-13 % |
| Extra-fine | 46,803 / 266,650 | 307,249 | 379 s | 263,619 + 263,619 | 111 s | 0.0044 % | 9e-4 % | 2e-13 % |

Every method is below the 1 % limit on every mesh. Re(Z) at 10 Hz is 763.64 Ω for SPICE, FEM and ANA. The full cost figures are in each folder's `run_stats.json`.

**CM2 = CM1 check:** every mesh was run again with CM2 given CM1's properties (1.5 S/m, εr = 80), in the `Cas_4_<mesh>_CM2_egal_CM1` folders. All three methods then give 666.67 Ω and match the Case 1 formula:

| Mesh | FEM DOF | FEM time | Xyce time | SPICE error | FEM error | ANA error |
|---|---|---|---|---|---|---|
| Coarse | 3,988 | 12 s | 2 s | 6e-7 % | 2e-4 % | 2e-13 % |
| Normal | 13,603 | 15 s | 26 s | 6e-7 % | 4e-4 % | 2e-13 % |
| Extra-fine | 307,249 | 729 s | 70 s | 0.0047 % | 8e-4 % | 2e-13 % |

Computing times depend on what else the computer is doing. For example, the extra-fine FEM run took 379 s in one run and 729 s in the other.

## Files
- `Cas_4_<mesh>/`: raw BIOCAD outputs (`.cir`, `.cir.FD.csv`, `.fem`, `.ana`, maps), `run_stats.json`, and `Cas_4_<mesh>_reference.csv`. The CSV holds the exact Re/Im, the SPICE/FEM/ANA Re/Im and each method's complex error e(f) = 100·|Znum − Zref| / |Zref|.
- `comparison_<mesh>.png`: the BIOCAD Comparison tab with SPICE, FEM and ANA overlaid on Bode |Z| and phase, plus the complex error against frequency and the OK / not OK table. Settings: ANA as the reference, complex error and a 1 % threshold.
- `bode_nyquist_<mesh>.png`: Bode modulus and phase, Nyquist, and error against frequency, with all methods overlaid on the exact curve.
- `reim_<mesh>.png`: Re(Z) and −Im(Z) against frequency.
- `summary.txt`: the max errors, one line per run.
- `<mesh>` is `coarse`, `normal` or `extra_fin`. The `_CM2_egal_CM1` version is the CM2 = CM1 check.

## How to reproduce
- **In the app:** import `models/milieu_heterogene_3_tranches_<mesh>.mph`, then check the Materials tab: Culture medium 1.5 S/m and 80, Matrix 1.1 S/m and 75. Set the mesh slider, use the Case 1 study settings (10 Hz to 1e10 Hz, 9 points per decade, Finite Elements + Analytical) and click Run. Then open the Comparison tab and click "Last simulation" (or "Browse..." for a saved folder such as `Cas_4_validation/Cas_4_normal`).
- **Without clicking (MATLAB + COMSOL LiveLink + Xyce):**
  ```matlab
  addpath('tests/validation')
  build_case4_models(pwd)            % only if the .mph files must be rebuilt
  run_case4                          % coarse, normal, extra-fine
  run_case4([], [1.5 80])            % CM2 = CM1 check, all meshes
  addpath('src','utils'); case4_report   % CSVs, Re/Im, Bode and Nyquist plots
  case4_screenshots                      % Comparison tab screenshots
  ```
