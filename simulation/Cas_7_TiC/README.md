# Section 7: TiC chip, FEM against SPICE (cross-check)

## What is tested
The previous team's full chip model, `models/26_04_02_TiC_elec.mph`, is run with both methods on the same meshes, with 2 and with 4 electrodes. This chip has no exact solution, so this is a **cross-check, not a validation**: the two methods must agree better and better as the mesh is refined.

Model (unchanged, read from the file):
- PDMS chip 35 × 15 × 4 mm on a 1 mm glass slide, plastic cap, 0.6 mm high channel.
- Central well with the cylindrical matrix (switch `matrix` = 1). Culture medium and matrix: σ = 1.5 S/m, εr = 80. PDMS: 1e-12 S/m, εr 2.75. Glass and plastic: 1e-14 S/m, εr 4.2.
- Two Pt current electrodes (CC) 500 × 1500 µm, 4 mm apart. In the 4-electrode geometry, two Pt potential electrodes (PU) 250 × 250 µm between them.
- Double layer (`elec_dl` = 1) on the CC electrodes: 1.5 µm thick, 1e-12 S/m, εr 1700.
- Excitation: Vin = 25 mV on CC_in, CC_ground at 0 V. The PU terminals carry no current (floating).
- Electric study `std3` on mesh `mesh3`, 100 Hz to 10 GHz. Here 3 points per decade (25 frequencies).

| Configuration | Model parameter | Impedance |
|---|---|---|
| 2 electrodes | `electrodes` = 2 | Z = V(CC_in) / I |
| 4 electrodes | `electrodes` = 1 | Z4 = (V(PU1) − V(PU2)) / I, plus the 2-point Z of the same geometry |

How each method is run (`tests/validation/run_tic_crosscheck.m`):
- **FEM**: the model's own COMSOL study (Electric Currents, terminals on the electrode faces). It is run twice: with the model's quadratic elements (the reference) and with linear elements.
- **SPICE**: BIOCAD's RC conversion of the same tetrahedral mesh (`src/assembleTetAdmittance.m`, signed R and C on every edge), solved by Xyce. Each terminal face is one node, like a COMSOL terminal.
- The material values come from the COMSOL materials, so both methods use exactly the same inputs.
- Mesh: COMSOL predefined sizes on `mesh3`: coarse (6), normal (5), fine (4), finer (3).

## Results

| Config | Mesh | Nodes / tetrahedra | FEM DOF (quadratic) | FEM time | SPICE R + C | Xyce time | SPICE vs FEM quadratic | SPICE vs FEM linear | FEM vs finest FEM |
|---|---|---|---|---|---|---|---|---|---|
| 2 el. | Coarse | 5,778 / 32,124 | 44,289 | 48 s | 38,043 + 38,043 | 22 s | 5.35 % | 2e-7 % | 1.09 % |
| 2 el. | Normal | 10,010 / 56,581 | 77,504 | 91 s | 66,894 + 66,894 | 67 s | 4.35 % | 3e-7 % | 0.79 % |
| 2 el. | Fine | 15,867 / 90,282 | 123,333 | 120 s | 106,739 + 106,739 | 222 s | 3.83 % | 3e-7 % | 0.50 % |
| 2 el. | Finer | 35,982 / 206,657 | 281,353 | 258 s | 244,103 + 244,103 | 972 s | **2.94 %** | 3e-7 % | (reference) |
| 4 el. (Z4) | Coarse | 5,638 / 31,308 | 43,192 | 21 s | 37,090 + 37,090 | 23 s | 2.07 % | 6e-6 % | 0.76 % |
| 4 el. (Z4) | Normal | 10,126 / 57,281 | 78,436 | 31 s | 67,677 + 67,677 | 70 s | 4.16 % | 2e-5 % | 1.51 % |
| 4 el. (Z4) | Fine | 16,567 / 94,506 | 128,957 | 132 s | 111,575 + 111,575 | 214 s | 2.81 % | 1e-4 % | 0.85 % |
| 4 el. (Z4) | Finer | 36,875 / 211,985 | 288,468 | 94 s | 250,256 + 250,256 | 1,039 s | **1.14 %** | 9e-5 % | (reference) |

All values are the largest complex gap 100·|Z − Zref|/|Zref| over 100 Hz to 10 GHz. Full table: `tic_convergence.csv`. Per run: `TiC_<config>_<mesh>/tic_results.csv` (both methods, Re and Im, at every frequency).

Values of the finest FEM: 2 electrodes, Z(100 Hz) = 1,156 − j 410,103 Ω (the double layer dominates), |Z(1 MHz)| = 1,108 Ω. 4 electrodes, |Z4| ≈ 740 Ω (57.4 dB) up to 10 MHz.

### What the results show
1. **The SPICE conversion is exact.** On the same mesh, SPICE and FEM with linear elements agree to 3e-7 % (2 electrodes) and 1e-4 % (4 electrodes). Both solve the same linear system, so BIOCAD's R/C network has no error of its own on this chip: no wrong sign, no missing material, no wrong terminal.
2. **The remaining gap is the element order.** SPICE is a linear (first order) method. FEM with quadratic elements converges faster on the same mesh. The 2-electrode gap goes from 5.35 % to 2.94 % as the mesh is refined, about first order in the element size. The 4-electrode gap ends at 1.14 % on the finer mesh. It does not drop steadily, because the PU faces are small (250 µm) and their potential depends on the few nodes they hold.
3. **FEM itself is close to converged.** Between the fine and the finer meshes, quadratic FEM changes by at most 0.5 % (2 electrodes) and 0.85 % (4 electrodes).
4. **Bringing SPICE below 1 % with 2 electrodes** would need elements about 3 times smaller, around 1 million nodes. The finer run already takes 16 min in Xyce, so that was not tried. A local size of 50 µm on the electrode faces, on the coarse mesh (`TiC_2pt_coarse_electrodes_50um`, 10,981 nodes), gives 3.84 %, the same as the uniform fine mesh with 15,867 nodes.
5. Plots: `bode_nyquist_2pt.png` and `bode_nyquist_4pt.png` (FEM solid, SPICE dashed, every mesh), `error_vs_freq_<config>.png` (gap against frequency), `convergence.png` (gaps against mesh size).

## Bug found and fixed: Xyce in parallel on high-contrast chips
On this chip, Xyce run with MPI and its default solver gave a wrong current, up to 2 times too large. The error depended on the number of processes: 8 processes gave −1.23e-7 A at 100 Hz, 2 processes −1.08e-7 A, and the exact value is −6.15e-8 A. The cause is the iterative linear solver Xyce uses in parallel. It does not converge when conductivities differ by 14 orders of magnitude (1.5 S/m next to 1e-14 S/m). The fix is the direct solver: `.OPTIONS LINSOL TYPE=KLU` and `.OPTIONS LINSOL-AC TYPE=KLU`. With it, the result no longer depends on the process count and matches the direct MATLAB solve. BIOCAD's own netlist writer (`src/EcriNetList3Dnew.m`) already sets both options, so the app is not affected. The cross-check script now sets them too.

## How to reproduce
In MATLAB (R2024a, COMSOL LiveLink and Xyce under WSL, like the app), from the BIOCAD folder:
```matlab
addpath('tests/validation')
run_tic_crosscheck                    % 2 and 4 electrodes, 4 meshes: about 1 h 30
run_tic_crosscheck({'2pt'}, 6)        % one quick run (2 electrodes, coarse): about 2 min
case7_report                          % tables and plots from the saved runs
```
In the app, the **Validation** tab (section 8) has the two TiC cases. It shows the saved runs of this folder, or runs one mesh again.

The Xyce netlists (`*_xyce.sp`, up to 40 MB each) are not kept in the repository. The script writes them again.
