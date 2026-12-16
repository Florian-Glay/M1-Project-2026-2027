# BIOCAD benchmark: Case 1: homogeneous medium, 2 electrodes

MATLAB 24.1.0.2537033 (R2024a), 10 cores, 16 GiB RAM, Parallel Computing Toolbox: true. 46 frequencies (5 per decade, 10 Hz to 1e+10 Hz).

## Runs (same mesh, frequencies and element order for FEM and SPICE)

| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%) | Err FEM (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 8 | P1/P1 | 73 | 73 | 49 | 0.40 | 0.99 | 1.79 | 2.15 | 3.89 | 6.4e-07 | 3.9e-08 |
| 7 | P1/P1 | 154 | 154 | 113 | 0.19 | 0.84 | 1.38 | 1.26 | 1.51 | 6.4e-07 | 3.9e-08 |
| 6 | P1/P1 | 415 | 415 | 323 | 0.19 | 0.79 | 1.35 | 1.26 | 1.53 | 6.4e-07 | 3.9e-08 |
| 5 | P1/P1 | 1205 | 1205 | 1037 | 0.19 | 1.22 | 1.80 | 1.32 | 1.65 | 6.4e-07 | 3.9e-08 |
| 4 | P1/P1 | 4475 | 4475 | 3762 | 0.26 | 3.69 | 4.33 | 2.49 | 3.26 | 6.4e-07 | 3.9e-08 |
| 3 | P1/P1 | 15318 | 15318 | 13464 | 0.45 | 30.84 | 34.47 | 10.98 | 12.97 | 6.4e-07 | 3.9e-08 |
| 2 | P1/P1 | 45558 | 45558 | 38424 | 1.09 | 273.82 | 279.51 | 52.05 | 59.12 | 6.4e-07 | 3.9e-08 |
| 8 | P2/P2 | 73 | 413 | 259 | 0.48 | 1.12 | 2.07 | 2.04 | 2.84 | 6.4e-07 | 0.0003 |
| 7 | P2/P2 | 154 | 949 | 676 | 0.65 | 1.68 | 3.23 | 3.80 | 4.53 | 6.4e-07 | 0.00029 |
| 6 | P2/P2 | 415 | 2773 | 2127 | 0.56 | 4.32 | 5.61 | 6.31 | 6.95 | 6.4e-07 | 0.00032 |
| 5 | P2/P2 | 1205 | 8632 | 7408 | 0.34 | 10.26 | 10.98 | 4.39 | 4.82 | 6.4e-07 | 0.00055 |
| 4 | P2/P2 | 4475 | 33525 | 28200 | 0.87 | 121.38 | 127.15 | 12.60 | 13.46 | 6.4e-07 | 0.00046 |
| 3 | P2/P2 | 15318 | 117727 | 103540 | 2.87 | 1718.79 | 1727.90 | 56.31 | 59.61 | 6.4e-07 | 0.00086 |

Generation = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.

## Xyce on the full circuit (no reduction)

| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |
|---|---|---|---|---|
| 8 | P1 | 73 | 0.01 | 0.76 |
| 7 | P1 | 154 | 0.02 | 0.76 |
| 6 | P1 | 415 | 0.03 | 0.97 |
| 5 | P1 | 1205 | 0.05 | 3.38 |
| 4 | P1 | 4475 | 0.10 | 76.24 |
| 3 | P1 | 15318 | 0.33 | 1670.15 |
| 8 | P2 | 413 | 0.05 | 1.29 |
| 7 | P2 | 949 | 0.09 | 2.29 |
| 6 | P2 | 2773 | 0.11 | 18.92 |
| 5 | P2 | 8632 | 0.32 | 391.15 |

## Scaling: t = a N^p

p = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.

| Order | Stage | p | Points | Largest N | Time at largest N (s) |
|---|---|---|---|---|---|
| P1 | t_materials | -0.06 | 7 | 45558 | 0.19 |
| P1 | t_connectivity | NaN | 0 | 45558 | 0.00 |
| P1 | t_assembly | 0.19 | 3 | 45558 | 0.32 |
| P1 | t_netlist_write | 0.84 | 3 | 45558 | 0.59 |
| P1 | t_matlab_sweep | 1.25 | 7 | 45558 | 272.63 |
| P1 | t_xyce | 0.05 | 7 | 45558 | 1.18 |
| P1 | t_generation | 0.18 | 7 | 45558 | 1.09 |
| P1 | t_spice_solve | 0.85 | 7 | 45558 | 273.82 |
| P1 | t_spice_total | 0.76 | 7 | 45558 | 279.51 |
| P1 | t_fem_solve | 0.47 | 7 | 38424 | 52.05 |
| P1 | t_fem_total | 0.43 | 7 | 38424 | 59.12 |
| P1 | t_postprocess | 0.12 | 7 | 45558 | 20.51 |
| P1 | t_xyce_full_circuit | 1.46 | 6 | 15318 | 1670.15 |
| P2 | t_materials | -0.12 | 6 | 117727 | 0.28 |
| P2 | t_connectivity | NaN | 0 | 117727 | 0.00 |
| P2 | t_assembly | 0.38 | 5 | 117727 | 0.94 |
| P2 | t_netlist_write | 0.55 | 5 | 117727 | 1.64 |
| P2 | t_matlab_sweep | 1.58 | 6 | 117727 | 1717.94 |
| P2 | t_xyce | -0.02 | 6 | 117727 | 0.85 |
| P2 | t_generation | 0.24 | 6 | 117727 | 2.87 |
| P2 | t_spice_solve | 1.28 | 6 | 117727 | 1718.79 |
| P2 | t_spice_total | 1.15 | 6 | 117727 | 1727.90 |
| P2 | t_fem_solve | 0.47 | 6 | 103540 | 56.31 |
| P2 | t_fem_total | 0.43 | 6 | 103540 | 59.61 |
| P2 | t_postprocess | 0.04 | 6 | 117727 | 27.79 |
| P2 | t_xyce_full_circuit | 1.92 | 4 | 8632 | 391.15 |

## Slowest lines on the largest mesh (profiler, SPICE only)

| Order | Function | Line | Time (s) | Share (%) | p | Code |
|---|---|---|---|---|---|---|
| P2 | solveRCFrequencies | 85 | 2193.93 | 98.0 | 1.73 | `Y(:,k)=(G+1i*2*pi*f(k)*C)\b;` |
| P1 | solveRCFrequencies | 85 | 260.28 | 90.9 | 1.78 | `Y(:,k)=(G+1i*2*pi*f(k)*C)\b;` |
| P2 | biocadStudyUI>executeStudy | 262 | 17.46 | 0.8 | 0.23 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P2 | biocadMPILimit | 7 | 8.74 | 0.4 | 0.20 | `[status, output] = system('wsl --exec nproc');` |
| P1 | biocadMPILimit | 7 | 8.26 | 2.9 | 0.32 | `[status, output] = system('wsl --exec nproc');` |
| P2 | biocadSimulationUI>readNumericRows | 444 | 7.92 | 0.4 | NaN | `rows(end+1, 1:minimumColumns) = values(1:minimumColumns); %#ok<AGROW>` |
| P1 | biocadStudyUI>executeStudy | 262 | 5.62 | 2.0 | 0.23 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P2 | biocadSimulationUI>loadPotentialMaps | 243 | 4.83 | 0.2 | 0.27 | `method, f(index));` |
| P2 | Read3D | 541 | 2.65 | 0.1 | 0.85 | `Res1=griddata(tlm.var.X1,tlm.var.Y1,tlm.var.Z1,real(tlm.var.Volt1(:)),X1,Y1,Z1,'linear');` |
| P1 | biocadSimulationUI>loadPotentialMaps | 243 | 2.48 | 0.9 | 0.33 | `method, f(index));` |
| P2 | biocadSimulationUI>drawPotentialMap | 468 | 2.38 | 0.1 | 0.63 | `V = griddata(x, y, z, values, X, Y, Z, 'linear');` |
| P2 | biocadSimulationUI>drawPotentialMap | 461 | 2.17 | 0.1 | 0.72 | `values = accumarray(pointIndex, values, [], @mean);` |
| P2 | buildComparisonTab>loadFolder | 182 | 1.96 | 0.1 | -0.04 | `drawnow` |
| P2 | biocadGeometryUI>renderModel | 218 | 1.41 | 0.1 | -0.01 | `mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);` |
| P1 | Read3D | 541 | 1.19 | 0.4 | NaN | `Res1=griddata(tlm.var.X1,tlm.var.Y1,tlm.var.Z1,real(tlm.var.Volt1(:)),X1,Y1,Z1,'linear');` |
| P1 | biocadSimulationUI>drawPotentialMap | 461 | 1.13 | 0.4 | 1.09 | `values = accumarray(pointIndex, values, [], @mean);` |
| P2 | biocadSimulationUI>readNumericRows | 442 | 1.08 | 0.0 | 1.13 | `values = sscanf(strrep(strtrim(line), ',', ' '), '%f').';` |
| P2 | Read3D | 161 | 1.08 | 0.0 | -0.09 | `complex(tlm.sol.spi(:,4),tlm.sol.spi(:,5)),tlm.var.frequence);` |
| P1 | Compute | 332 | 1.08 | 0.4 | 0.05 | `status = system(commande_xyce);` |
| P2 | biocadSimulationUI>readNumericRows | 440 | 1.06 | 0.0 | NaN | `line = fgetl(fid);` |
| P1 | biocadSimulationUI>drawPotentialMap | 468 | 1.05 | 0.4 | 0.98 | `V = griddata(x, y, z, values, X, Y, Z, 'linear');` |
| P1 | biocadSimulationUI>readNumericRows | 444 | 1.00 | 0.3 | NaN | `rows(end+1, 1:minimumColumns) = values(1:minimumColumns); %#ok<AGROW>` |
| P2 | Compute | 332 | 0.96 | 0.0 | 0.00 | `status = system(commande_xyce);` |
| P2 | biocadGeometryUI>renderModel | 221 | 0.87 | 0.0 | -0.14 | `mphmesh(model,tag,'parent',ax,'facealpha',0.65);` |
| P1 | buildComparisonTab>loadFolder | 182 | 0.84 | 0.3 | 0.04 | `drawnow` |

## Parallel Computing Toolbox

```
Machine: 10 cores, 16 GiB RAM; BIOCAD allows 2 MATLAB worker(s) (half the RAM, 4 GiB each).
BENCHMARK: 26943 unknowns, 46 frequencies, 2 workers requested
Starting parallel pool (parpool) using the 'Processes' profile ...
15-Dec-2026 18:29:56: Job Queued. Waiting for parallel pool job with ID 1 to start ...
Connected to parallel pool with 2 workers.
MATLAB frequency solves: 2 requested / 2 used; budget 8.0 GiB, 4.0 GiB per worker. Parallel frequency solves; 50% total RAM / 4 GiB per worker
Parallel pool using the 'Processes' profile is shutting down.
PARALLEL finished: 2 workers, 214.652 s including startup and reduction
MATLAB frequency solves: 1 requested / 1 used; budget 8.0 GiB, 4.0 GiB per worker. Serial execution
RESULT: serial 103.809s, parallel 214.652s; speedup 0.484x; impedance error 1.18e-13; field error 3.47e-14
```
