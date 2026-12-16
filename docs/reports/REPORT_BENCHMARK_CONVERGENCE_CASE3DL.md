# Report: Case 3 with double layer, benchmark and convergence study
Sarah, 16 December 2026. Branch `Sarah-Branch`.

This report covers three items from Mr Senez's list:
- Section 1: validation, 2 and 4 electrodes with a double layer.
- Section 2: FEM against SPICE computation times.
- Section 3: convergence against the mesh and the element order.

The full details are in `simulation/Benchmark/README.md`, `simulation/Convergence/README.md` and `docs/guides/DEMO_GUIDE_DEC18.md`.

## 1. Case 3 with double layer: four-point again
After the merge into main, "Case 3 with double layer" in the Validation tab measured a two-point impedance. Only Case 3 without the double layer switched the probes on. It is fixed in `utils/buildValidationTab.m`.

| Case 3 DL, Coarse mesh | Value |
|---|---|
| ANA at 10 Hz | Re(Z) = 333.33 Ω (four-point; two-point would be 31,831 Ω at 100 Hz) |
| SPICE vs ANA | 5.4e-7 % (PASS) |
| FEM vs ANA | 5.1e-7 % (PASS) |
| Run time | about 10 min (Xyce direct solver) |

## 2. Benchmark: FEM against SPICE, routine by routine
Case 1 block, 10 Hz to 10 GHz, 46 frequencies, COMSOL meshes 8 (extra coarse) to 2 (extra fine), element orders P1 and P2.
The conditions are identical for both methods: same mesh, same frequencies, **same element order**.
- Circuit generation = materials + connectivity + R/C assembly + netlist writing.
- Solve = frequency sweep of the RC network in MATLAB + Xyce.

| Mesh | Order | SPICE unknowns | Generation | SPICE solve | FEM total | Xyce, full circuit |
|---|---|---|---|---|---|---|
| 5 normal | P1 | 1,205 | 0.2 s | 1.2 s | 1.7 s | 3.4 s |
| 4 fine | P1 | 4,475 | 0.3 s | 3.7 s | 3.3 s | 76 s |
| 3 finer | P1 | 15,318 | 0.5 s | 31 s | 13 s | 1,670 s |
| 2 extra fine | P1 | 45,558 | 1.1 s | 274 s | 59 s | not run |
| 4 fine | P2 | 33,525 | 0.9 s | 121 s | 13 s | not run |
| 3 finer | P2 | 117,727 | 2.9 s | 1,719 s | 60 s | not run |

All runs agree with the exact solution (SPICE 6.4e-7 %, FEM ≤ 9e-4 %).

Main findings:
- **Building the circuit is cheap**: 3 s at most, and it grows almost linearly.
- **Solving is what blows up.** A single line, `src/solveRCFrequencies.m:85`, takes 91 to 98 % of the SPICE time on the largest meshes. It does one full sparse factorization per frequency, and its cost grows like N^1.7.
- Sending the full circuit to Xyce is even slower: 28 min for 15,000 unknowns.
- On large meshes COMSOL's FEM is faster: 4.7 times on P1 extra fine, 29 times on P2 finer.
- **Parallel Computing Toolbox**: tested on the same 26,943-unknown network. Serial takes 104 s; 2 workers take 215 s, so it is slower. With 16 GB, BIOCAD allows only 2 workers, and starting the pool costs more than it saves.
- Better way forward: fewer factorizations, for example a Krylov reduction with a few expansion points. This is not done yet; it is a proposal for `solveRCFrequencies.m` / `reduceRCNetwork.m`.

## 3. Convergence: mesh size and element order
P1, P2 and P3 mean 4, 10 and 20 unknowns per tetrahedron (linear, quadratic and cubic potential).

**TiC chip, 2 electrodes** (no exact solution). The reference is FEM P3 on mesh 4. The table gives the largest complex error:

| Mesh | Nodes | FEM P1 | FEM P2 | FEM P3 | SPICE P1 | SPICE P2 |
|---|---|---|---|---|---|---|
| 7 | 3,337 | 8.21 % | 1.74 % | 0.54 % | 8.21 % | 1.74 % |
| 6 | 5,778 | 6.41 % | 1.42 % | 0.38 % | 6.41 % | 1.44 % |
| 5 | 10,010 | 5.31 % | 1.15 % | 0.21 % | 5.31 % | 1.15 % |
| 4 | 15,867 | 4.56 % | 0.83 % | reference | 4.56 % | 0.83 % |

Main findings:
- **The element order matters much more than the mesh.** For about 40 s of computing, P1 gives about 4 %, P2 0.83 % and P3 0.54 %.
- The observed rates are low (P1 1.1, P2 1.4, P3 2.5), because the field is singular at the electrode edges. It is better to refine the mesh locally there.
- **BIOCAD's circuits are exact for their order**: SPICE P1 = FEM P1 to 1e-8 %, and SPICE P2 = FEM P2 to 0.07 % or better. This also validates the P2 circuit on TiC.
- **Cases 1 and 4** are exact at every order and mesh, because the field is uniform. They validate the code but cannot show a convergence rate.
- **Hexahedra and prisms** (swept mesh) work in COMSOL on the Case 1 block and need fewer elements. They need an extrudable geometry and a new SPICE assembly routine, so they were not applied to TiC.

**Recommendation:**
- SPICE: use P2 (BIOCAD's default) and refine near the electrodes.
- Reference solutions: use COMSOL P3.
- Planar test cases: keep P1, which is exact there.

## 4. Full runs and saved results
The full runs take time on our laptops: **about 2 to 3 hours for the benchmark** and **about 1 hour for the convergence study**. They do not need to be run again. Their results are saved in the repository:
- `simulation/Benchmark/case1_20261215_1456/`: `summary.md`, CSV tables, plots (`fem_vs_spice_P1/P2.png`, `spice_stages_P1/P2.png`), `parallel.txt`
- `simulation/Convergence/20261215_1743/`: `summary.md`, `convergence.csv`, plots (`convergence_tic.png`, `convergence_case1.png`, `convergence_case4.png`, `convergence_case1_block.png`)

## 5. Quick tests (about 3 minutes each)
In MATLAB, with the current folder set to `M1-Project-2026-2027`:
```matlab
addpath('tests/benchmark')
benchmark_biocad('Levels', [7 6 5], 'Orders', 1)                          % benchmark, 3 meshes, P1
convergence_biocad('Part', {'tic'}, 'Levels', [7 6], 'FemOrders', [1 2])  % convergence, TiC, 2 meshes
```
At the end, MATLAB prints the folder where it saved the results. Open `summary.md` and the PNG plots there.

Other commands:
```matlab
benchmark_biocad                 % full benchmark (2 to 3 hours)
convergence_biocad               % full convergence study (about 1 hour)
benchmark_biocad('From', 'simulation/Benchmark/case1_20261215_1456/results.mat')  % redo the analysis of saved runs
```
Requirements:
- COMSOL LiveLink and Xyce (WSL), as for the app.
- On MATLAB R2024a, the scripts open `biocad_2024`; on newer versions, `biocad`.

## Files
| File | Purpose |
|---|---|
| `utils/buildValidationTab.m` | Case 3 DL four-point fix |
| `tests/benchmark/biocadBenchRun.m` | one BIOCAD study without clicks: sizes, stage times, errors |
| `tests/benchmark/benchmark_biocad.m` | benchmark, scaling fits, profiler, parallel check, plots |
| `tests/benchmark/convergence_biocad.m` | convergence study (TiC, Cases 1 and 4, hexahedra and prisms) |
| `utils/assignAndRun.m`, `src/writeReducedNetlist.m` | two small optional hooks used by the scripts (force the element order, keep the RC network); the app behaves as before |
