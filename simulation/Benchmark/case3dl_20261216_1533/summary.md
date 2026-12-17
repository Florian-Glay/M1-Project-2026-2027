# BIOCAD benchmark: Case 3 with double layer: four-point measurement

MATLAB 24.1.0.2537033 (R2024a), 10 cores, 16 GiB RAM, Parallel Computing Toolbox: true. 46 frequencies (5 per decade, 10 Hz to 1e+10 Hz).

## Runs (same mesh, frequencies and element order for FEM and SPICE)

| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%) | Err FEM (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 9 | P1/P1 | 995 | 995 | 866 | 0.24 | 1.53 | 2.17 | 1.08 | 1.68 | 5.6e-07 | 7.3e-08 |
| 8 | P1/P1 | 3531 | 3531 | 2962 | 0.27 | 7.46 | 8.16 | 1.48 | 2.29 | 5.6e-07 | 4e-08 |
| 7 | P1/P1 | 9423 | 9423 | 7441 | 0.36 | 44.30 | 45.08 | 3.49 | 5.19 | 5.6e-07 | 2.9e-07 |
| 6 | P1/P1 | 18622 | 18622 | 13851 | 0.74 | 160.83 | 161.94 | 6.19 | 9.27 | 5.6e-07 | 7.2e-07 |

Generation = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.

## Xyce on the full circuit (no reduction)

| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |
|---|---|---|---|---|
| 9 | P1 | 995 | 0.04 | 1.52 |
| 8 | P1 | 3531 | 0.08 | 8.31 |

## Scaling: t = a N^p

p = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.

| Order | Stage | p | Points | Largest N | Time at largest N (s) |
|---|---|---|---|---|---|
| P1 | t_materials | 0.08 | 4 | 18622 | 0.32 |
| P1 | t_connectivity | NaN | 0 | 18622 | 0.00 |
| P1 | t_assembly | NaN | 2 | 18622 | 0.16 |
| P1 | t_netlist_write | 0.85 | 3 | 18622 | 0.26 |
| P1 | t_matlab_sweep | NaN | 0 | 18622 | 0.00 |
| P1 | t_xyce | 1.59 | 4 | 18622 | 160.83 |
| P1 | t_generation | 0.35 | 4 | 18622 | 0.74 |
| P1 | t_spice_solve | 1.59 | 4 | 18622 | 160.83 |
| P1 | t_spice_total | 1.47 | 4 | 18622 | 161.94 |
| P1 | t_fem_solve | 0.64 | 4 | 13851 | 6.19 |
| P1 | t_fem_total | 0.62 | 4 | 13851 | 9.27 |
| P1 | t_postprocess | 0.20 | 4 | 18622 | 14.79 |
| P1 | t_xyce_full_circuit | NaN | 2 | 3531 | 8.31 |

## Slowest lines on the largest mesh (profiler, SPICE only)

| Order | Function | Line | Time (s) | Share (%) | p | Code |
|---|---|---|---|---|---|---|
| P1 | Compute | 332 | 164.83 | 91.7 | 1.60 | `status = system(commande_xyce);` |
| P1 | biocadStudyUI>executeStudy | 262 | 4.17 | 2.3 | 0.39 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P1 | biocadMPILimit | 7 | 2.55 | 1.4 | 0.81 | `[status, output] = system('wsl --exec nproc');` |
| P1 | biocadSimulationUI>loadPotentialMaps | 277 | 1.19 | 0.7 | 0.97 | `numel(x), requested(k));` |
| P1 | CompareResults>readSpiceCsv | 252 | 0.93 | 0.5 | 0.99 | `ln = fgetl(fid);` |
| P1 | biocadSimulationUI>readCsvPotential | 419 | 0.90 | 0.5 | 1.04 | `line = fgetl(fid);` |
| P1 | buildComparisonTab>loadFolder | 182 | 0.67 | 0.4 | 0.02 | `drawnow` |
| P1 | Read3D | 144 | 0.65 | 0.4 | 0.29 | `xyceData=readmatrix(xyceCsvName);` |
| P1 | biocadGeometryUI>renderModel | 221 | 0.55 | 0.3 | 0.00 | `mphmesh(model,tag,'parent',ax,'facealpha',0.65);` |
| P1 | Read3D | 161 | 0.49 | 0.3 | 0.01 | `complex(tlm.sol.spi(:,4),tlm.sol.spi(:,5)),tlm.var.frequence);` |
| P1 | Read3D | 541 | 0.49 | 0.3 | NaN | `Res1=griddata(tlm.var.X1,tlm.var.Y1,tlm.var.Z1,real(tlm.var.Volt1(:)),X1,Y1,Z1,'linear');` |
| P1 | biocadGeometryUI>renderModel | 218 | 0.45 | 0.3 | -0.01 | `mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);` |
| P1 | biocadSimulationUI>drawPotentialMap | 461 | 0.39 | 0.2 | 0.99 | `values = accumarray(pointIndex, values, [], @mean);` |
| P1 | biocadSimulationUI>drawPotentialMap | 468 | 0.38 | 0.2 | 0.90 | `V = griddata(x, y, z, values, X, Y, Z, 'linear');` |
| P1 | biocadProbeUI>extractSpiceProbe | 303 | 0.33 | 0.2 | 1.06 | `ln = fgetl(fin);` |
| P1 | biocadSimulationUI>readCsvPotential | 421 | 0.26 | 0.1 | NaN | `row = sscanf(strrep(line, ',', ' '), '%f').';` |
| P1 | biocadPlotImpedance | 78 | 0.25 | 0.1 | 0.01 | `legend(axesList{k},'show','Location','best','Interpreter','none');` |

## Parallel Computing Toolbox

```
Not run.
```
