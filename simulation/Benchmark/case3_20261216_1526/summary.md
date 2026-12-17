# BIOCAD benchmark: Case 3: four-point measurement (probes)

MATLAB 24.1.0.2537033 (R2024a), 10 cores, 16 GiB RAM, Parallel Computing Toolbox: true. 46 frequencies (5 per decade, 10 Hz to 1e+10 Hz).

## Runs (same mesh, frequencies and element order for FEM and SPICE)

| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%) | Err FEM (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 8 | P1/P1 | 77 | 77 | 53 | 0.32 | 0.74 | 1.45 | 1.14 | 1.65 | 5.6e-07 | 3.9e-08 |
| 7 | P1/P1 | 150 | 150 | 109 | 0.17 | 0.76 | 1.32 | 0.96 | 1.35 | 5.6e-07 | 3.9e-08 |
| 6 | P1/P1 | 425 | 425 | 333 | 0.13 | 0.97 | 1.52 | 1.06 | 1.54 | 5.6e-07 | 3.9e-08 |
| 5 | P1/P1 | 1209 | 1209 | 1041 | 0.17 | 5.11 | 5.77 | 1.54 | 2.16 | 5.6e-07 | 3.9e-08 |
| 4 | P1/P1 | 4467 | 4467 | 3754 | 0.21 | 83.77 | 84.35 | 2.89 | 3.97 | 5.6e-07 | 3.9e-08 |

Generation = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.

## Xyce on the full circuit (no reduction)

| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |
|---|---|---|---|---|
| 8 | P1 | 77 | 0.02 | 0.75 |
| 7 | P1 | 150 | 0.03 | 0.75 |
| 6 | P1 | 425 | 0.03 | 1.09 |
| 5 | P1 | 1209 | 0.06 | 4.36 |
| 4 | P1 | 4467 | 0.10 | 83.54 |

## Scaling: t = a N^p

p = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.

| Order | Stage | p | Points | Largest N | Time at largest N (s) |
|---|---|---|---|---|---|
| P1 | t_materials | -0.17 | 5 | 4467 | 0.10 |
| P1 | t_connectivity | NaN | 0 | 4467 | 0.00 |
| P1 | t_assembly | NaN | 0 | 4467 | 0.02 |
| P1 | t_netlist_write | NaN | 1 | 4467 | 0.08 |
| P1 | t_matlab_sweep | NaN | 0 | 4467 | 0.00 |
| P1 | t_xyce | 1.16 | 5 | 4467 | 83.77 |
| P1 | t_generation | -0.06 | 5 | 4467 | 0.21 |
| P1 | t_spice_solve | 1.16 | 5 | 4467 | 83.77 |
| P1 | t_spice_total | 0.99 | 5 | 4467 | 84.35 |
| P1 | t_fem_solve | 0.23 | 5 | 3754 | 2.89 |
| P1 | t_fem_total | 0.22 | 5 | 3754 | 3.97 |
| P1 | t_postprocess | 0.05 | 5 | 4467 | 7.82 |
| P1 | t_xyce_full_circuit | 1.14 | 5 | 4467 | 83.54 |

## Slowest lines on the largest mesh (profiler, SPICE only)

| Order | Function | Line | Time (s) | Share (%) | p | Code |
|---|---|---|---|---|---|---|
| P1 | Compute | 332 | 82.77 | 90.6 | 1.15 | `status = system(commande_xyce);` |
| P1 | biocadStudyUI>executeStudy | 262 | 1.75 | 1.9 | 0.14 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P1 | biocadGeometryUI>renderModel | 221 | 0.63 | 0.7 | 0.03 | `mphmesh(model,tag,'parent',ax,'facealpha',0.65);` |
| P1 | buildComparisonTab>loadFolder | 182 | 0.61 | 0.7 | 0.03 | `drawnow` |
| P1 | biocadGeometryUI>renderModel | 218 | 0.54 | 0.6 | 0.06 | `mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);` |
| P1 | Read3D | 161 | 0.50 | 0.6 | 0.02 | `complex(tlm.sol.spi(:,4),tlm.sol.spi(:,5)),tlm.var.frequence);` |
| P1 | Read3D | 144 | 0.38 | 0.4 | 0.14 | `xyceData=readmatrix(xyceCsvName);` |
| P1 | biocadMPILimit | 7 | 0.34 | 0.4 | -0.01 | `[status, output] = system('wsl --exec nproc');` |
| P1 | Read3D | 567 | 0.31 | 0.3 | -0.01 | `cb=colorbar(ax); cb.Label.String='Potential (V)';` |
| P1 | biocadSimulationUI>loadPotentialMaps | 277 | 0.28 | 0.3 | NaN | `numel(x), requested(k));` |
| P1 | biocadPlotImpedance | 78 | 0.24 | 0.3 | 0.01 | `legend(axesList{k},'show','Location','best','Interpreter','none');` |
| P1 | CompareResults>readSpiceCsv | 252 | 0.21 | 0.2 | NaN | `ln = fgetl(fid);` |
| P1 | biocadSimulationUI>readCsvPotential | 419 | 0.21 | 0.2 | NaN | `line = fgetl(fid);` |

## Parallel Computing Toolbox

```
Not run.
```
