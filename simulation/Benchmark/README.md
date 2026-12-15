# Benchmark: where BIOCAD spends its time (FEM against SPICE)

Script: `tests/benchmark/benchmark_biocad.m` (one run: `tests/benchmark/biocadBenchRun.m`).
Results: `case1_20261215_1456/` (Case 1 block, 10 Hz to 10 GHz, 5 points per decade = 46 frequencies, 25 mV).
Machine: Sarah's laptop, MATLAB R2024a, 10 cores, 16 GiB RAM, Xyce 8 MPI processes under WSL, COMSOL 6.3.

## How the comparison is made fair
For every mesh (COMSOL sizes 8 = extra coarse to 2 = extra fine) and every element order (P1, P2):
- **Same conditions**: SPICE and FEM use the same COMSOL mesh, the same 46 frequencies and the **same element order**. COMSOL's shape order is set to the order of BIOCAD's circuit. By default BIOCAD picks P1 for this case while COMSOL uses P2, which is not a fair comparison.
- **Circuit generation is separated from the solve.**
  - Generation = materials and electrodes (`RechercheIndice3Dnew`) + connectivity (`Remplissage3Dnew`) + R/C assembly (`CalculRC3D`) + netlist writing (`EcriNetList3Dnew`).
  - Solve = frequency sweep of the full RC network in MATLAB (`reduceRCNetwork` → `solveRCFrequencies`, used to build the certified reduced circuit) + Xyce on that reduced circuit.
  - FEM: COMSOL `study.run` (solve) and the rest of `SolFEM3D` (reading fields).
- Each mesh is run three times:
  - **A**: SPICE + FEM + ANA, no profiler (the timings in the table).
  - **B**: SPICE only, under the MATLAB profiler (time of every routine and line).
  - **C**: SPICE only, with the **full** circuit sent to Xyce (no reduction), up to 20,000 unknowns.

## Results

| Mesh | Order | SPICE unknowns | FEM DOF | Generation | SPICE solve | FEM total | Xyce, full circuit |
|---|---|---|---|---|---|---|---|
| 5 normal | P1 | 1,205 | 1,037 | 0.2 s | 1.2 s | 1.7 s | 3.4 s |
| 4 fine | P1 | 4,475 | 3,762 | 0.3 s | 3.7 s | 3.3 s | 76 s |
| 3 finer | P1 | 15,318 | 13,464 | 0.5 s | 31 s | 13 s | **1,670 s** |
| 2 extra fine | P1 | 45,558 | 38,424 | 1.1 s | 274 s | 59 s | (not run) |
| 5 normal | P2 | 8,632 | 7,408 | 0.3 s | 10 s | 4.8 s | 391 s |
| 4 fine | P2 | 33,525 | 28,200 | 0.9 s | 121 s | 13 s | (not run) |
| 3 finer | P2 | 117,727 | 103,540 | 2.9 s | **1,719 s** | 60 s | (not run) |

All runs agree with the exact solution (SPICE 6.4e-7 %, FEM ≤ 9e-4 %). Full tables: `summary.md`, `runs.csv`, `runs_full_circuit.csv`. Plots: `fem_vs_spice_P1.png`, `fem_vs_spice_P2.png`, `spice_stages_P1.png`, `spice_stages_P2.png`.
The P2 run on mesh 2 (about 350,000 unknowns) was skipped: from the trend it would take several hours.

## What blows up when the mesh grows
Fitted as t = a·N^p (`scaling.csv`; p = 1 means linear):

| Stage | p (P1) | p (P2) | Verdict |
|---|---|---|---|
| Circuit generation (all four routines) | 0.2 | 0.2 | cheap: 3 s at most |
| MATLAB frequency sweep (`solveRCFrequencies`) | 1.25 | 1.58 | **blows up** |
| Xyce on the reduced circuit | 0 | 0 | about 1 s, whatever the mesh |
| Xyce on the full circuit | 1.46 | 1.92 | **blows up** |
| FEM (COMSOL) | 0.47 | 0.47 | grows slowest (iterative solver) |

The profiler (`hot_lines.csv`) points to a single line:
`src/solveRCFrequencies.m:85`: `Y(:,k)=(G+1i*2*pi*f(k)*C)\b;`
This one line is 91 % (P1) to 98 % (P2) of the SPICE time on the largest mesh. It does a **complete sparse LU factorization for each of the 46 frequencies**. Its cost grows as N^1.7 (fill-in of the 3D factorization).

Everything else is small: the WSL CPU check (`biocadMPILimit`, about 8 s, fixed), reading result files and drawing the potential maps (`biocadSimulationUI`, `Read3D` griddata, 1 to 8 s).

**Conclusion.** Building the circuit is not the problem. Solving it is. With the same mesh and the same order, the two are equal up to about 5,000 unknowns. Above that, COMSOL's FEM is 2.7 times faster than SPICE on the finer P1 mesh, 4.7 times on the extra-fine P1 mesh, and **29 times faster on the finer P2 mesh**. Sending the full circuit to Xyce is worse still (1,670 s against 13 s for FEM at 15,000 unknowns). This is why BIOCAD reduces the circuit first.

## Is the Parallel Computing Toolbox worth it?
Test (`parallel.txt`): the same 26,943-unknown network (P2, mesh 4), 46 frequencies, serial against 2 workers (`benchmarkSavedRCWorkers`):

| | Time |
|---|---|
| Serial | 104 s |
| 2 workers (pool start included) | 215 s (0.48×, i.e. slower) |

Results are identical (1e-13). On this laptop the answer is **no**:
- BIOCAD allows only 2 workers here (half of 16 GiB, 4 GiB per worker).
- Starting the pool and copying the matrices to the workers costs more than it saves.
- Each sparse LU already uses several cores through MATLAB's multithreaded libraries, so 2 workers compete for the same cores and memory bandwidth.

The toolbox could pay off on a machine with 64 GiB or more and a pool kept open between runs. On this laptop, the cure is to **factorize less often**, not to factorize in parallel:
1. Reuse the fill-reducing ordering and the symbolic analysis between frequencies. Only the numbers change, not the sparsity pattern.
2. Use a Krylov reduction (PRIMA / rational Arnoldi) with 3 to 5 factorizations at a few expansion frequencies, instead of 46 full solves. Each extra frequency then costs almost nothing.
3. Or solve with an iterative method (like COMSOL), preconditioned by one factorization.
These are changes to `solveRCFrequencies.m` / `reduceRCNetwork.m` (Florian's reduction code), so they are listed here as a proposal and not done.

## Run it again
In MATLAB, from the BIOCAD folder:
```matlab
addpath('tests/benchmark')
benchmark_biocad('Levels', [7 6 5], 'Orders', 1)   % about 3 minutes: quick demo
benchmark_biocad                                    % full run: several hours
benchmark_biocad('From', 'simulation/Benchmark/case1_20261215_1456/results.mat')  % redo only the analysis
```
Needs COMSOL LiveLink and Xyce (WSL), like the app. The runs themselves go to a temporary folder. Only the tables and plots go to `simulation/Benchmark/<case>_<date>/`.
