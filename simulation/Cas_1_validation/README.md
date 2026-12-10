# Validation Case 1: homogeneous medium, two electrodes

## Setup
- Geometry: block of length L = 1 mm and cross-section S = 1 mm², with an electrode at each end.
- Material: culture medium, σ = 1.5 S/m, εr = 80.
- Excitation: 25 mV. Frequency range: 10 Hz to 10 GHz, 9 points per decade.
- Models: `models/milieu_homogene_2_electrodes_{coarse,normal,extra_fin}.mph`.
- Mesh density slider in BIOCAD: 6 (coarse), 5 (normal), 2 (extra-fine).

## Analytical reference
Z(f) = L / [S (σ + j·2πf·ε0·εr)]. This is one resistor in parallel with one capacitor:

- R = L/(σS) = 666.67 Ω
- C = ε0·εr·S/L = 0.708 pF
- cutoff frequency fc = 1/(2πRC) ≈ 337 MHz

Each `Cas_1_<mesh>/Cas_1_<mesh>_reference.csv` file holds, for every frequency:
- the exact Re(Z) and Im(Z);
- the Re/Im values from SPICE, FEM and ANA;
- the complex error e(f) = 100·|Znum − Zref| / |Zref| of each method.

## Results (max complex error over 10 Hz to 10 GHz, against the exact formula)

| Mesh | Nodes / tetrahedra | FEM DOF | FEM time | SPICE R+C | Xyce time | SPICE error | FEM error |
|---|---|---|---|---|---|---|---|
| Coarse | 759 / 3,434 | 4,383 | 34 s | 3,432 + 3,432 | 2 s | 6e-7 % | 4e-4 % |
| Normal | 2,267 / 11,248 | 13,850 | 40 s | 11,324 + 11,324 | 19 s | 6e-7 % | 8e-4 % |
| Extra-fine | 47,720 / 272,694 | 314,949 | 586 s | 270,412 + 270,412 | 72 s | 0.0026 % | 8e-4 % |

Every method is below the 1 % limit on every mesh. The full cost figures are in each folder's `run_stats.json`.

Before the electrode fix (commit "Treat SPICE electrodes as ideal equipotentials"), the SPICE error was 0.36 % (coarse), 0.66 % (normal) and 1.94 % (extra-fine). It grew as the mesh got finer because the source was attached to a single node of each electrode.

## Figures
- `comparison_<mesh>.png`: the BIOCAD Comparison tab with the overlaid Bode |Z|, Bode phase, Nyquist and error-versus-frequency plots, with ANA as the reference.
- `reim_<mesh>.png`: Re(Z) and −Im(Z) against frequency for SPICE, FEM and ANA, overlaid on the exact curve.

## How to reproduce
1. Open COMSOL Multiphysics 6.3 with MATLAB.
2. From the repository root, run `biocad`.
3. Import a model in the File tab, then set the mesh slider in the Geometry & Mesh tab.
4. In the Study tab, enter 10 Hz to 1e10 Hz with 9 points per decade, select both Finite Elements and Analytical, and click Run.
5. In the Comparison tab, set Reference to ANA, Error measure to Complex and Threshold to 1 %.
6. To regenerate the reference CSV files and the Re/Im plots:
   `addpath('src','utils','tests/validation'); case1_report`
