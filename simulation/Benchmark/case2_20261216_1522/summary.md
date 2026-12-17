# BIOCAD benchmark: Case 2: double layer on the electrodes

MATLAB 24.1.0.2537033 (R2024a), 10 cores, 16 GiB RAM, Parallel Computing Toolbox: true. 41 frequencies (5 per decade, 100 Hz to 1e+10 Hz).

## Runs (same mesh, frequencies and element order for FEM and SPICE)

| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%) | Err FEM (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 9 | P1/P1 | 1001 | 1001 | 872 | 0.36 | 1.04 | 1.83 | 0.91 | 1.37 | 5.8e-07 | 6.9e-08 |
| 8 | P1/P1 | 3544 | 3544 | 2975 | 0.24 | 1.54 | 2.16 | 1.36 | 1.88 | 5.8e-07 | 4e-08 |
| 7 | P1/P1 | 9413 | 9413 | 7431 | 0.35 | 3.19 | 3.90 | 2.68 | 3.79 | 5.8e-07 | 2.7e-07 |
| 6 | P1/P1 | 18662 | 18662 | 13891 | 0.68 | 6.10 | 7.15 | 4.82 | 6.88 | 6.4e-07 | 7e-07 |
| 5 | P1/P1 | 33203 | 33203 | 23624 | 0.88 | 13.39 | 16.78 | 8.49 | 12.30 | 5.8e-07 | 1.4e-06 |

Generation = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.

## Xyce on the full circuit (no reduction)

| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |
|---|---|---|---|---|
| 9 | P1 | 1001 | 0.04 | 1.51 |
| 8 | P1 | 3544 | 0.07 | 5.91 |

## Scaling: t = a N^p

p = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.

| Order | Stage | p | Points | Largest N | Time at largest N (s) |
|---|---|---|---|---|---|
| P1 | t_materials | 0.05 | 5 | 33203 | 0.26 |
| P1 | t_connectivity | NaN | 0 | 33203 | 0.00 |
| P1 | t_assembly | 0.44 | 4 | 33203 | 0.26 |
| P1 | t_netlist_write | 0.56 | 5 | 33203 | 0.35 |
| P1 | t_matlab_sweep | 1.08 | 5 | 33203 | 12.53 |
| P1 | t_xyce | 0.02 | 5 | 33203 | 0.86 |
| P1 | t_generation | 0.29 | 5 | 33203 | 0.88 |
| P1 | t_spice_solve | 0.72 | 5 | 33203 | 13.39 |
| P1 | t_spice_total | 0.61 | 5 | 33203 | 16.78 |
| P1 | t_fem_solve | 0.68 | 5 | 23624 | 8.49 |
| P1 | t_fem_total | 0.67 | 5 | 23624 | 12.30 |
| P1 | t_postprocess | 0.19 | 5 | 33203 | 16.27 |
| P1 | t_xyce_full_circuit | NaN | 2 | 3544 | 5.91 |

## Slowest lines on the largest mesh (profiler, SPICE only)

| Order | Function | Line | Time (s) | Share (%) | p | Code |
|---|---|---|---|---|---|---|
| P1 | solveRCFrequencies | 85 | 12.73 | 46.1 | 1.24 | `Y(:,k)=(G+1i*2*pi*f(k)*C)\b;` |
| P1 | biocadStudyUI>executeStudy | 262 | 3.38 | 12.2 | 0.29 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P1 | biocadMPILimit | 7 | 2.54 | 9.2 | 0.62 | `[status, output] = system('wsl --exec nproc');` |
| P1 | biocadSimulationUI>loadPotentialMaps | 243 | 1.62 | 5.9 | 0.46 | `method, f(index));` |
| P1 | Compute | 332 | 0.98 | 3.5 | 0.13 | `status = system(commande_xyce);` |
| P1 | Read3D | 541 | 0.79 | 2.8 | 0.77 | `Res1=griddata(tlm.var.X1,tlm.var.Y1,tlm.var.Z1,real(tlm.var.Volt1(:)),X1,Y1,Z1,'linear');` |
| P1 | biocadSimulationUI>drawPotentialMap | 468 | 0.70 | 2.5 | 0.95 | `V = griddata(x, y, z, values, X, Y, Z, 'linear');` |
| P1 | biocadSimulationUI>drawPotentialMap | 461 | 0.66 | 2.4 | 1.01 | `values = accumarray(pointIndex, values, [], @mean);` |
| P1 | buildComparisonTab>loadFolder | 182 | 0.64 | 2.3 | -0.00 | `drawnow` |
| P1 | biocadGeometryUI>renderModel | 221 | 0.54 | 2.0 | 0.02 | `mphmesh(model,tag,'parent',ax,'facealpha',0.65);` |
| P1 | Read3D | 161 | 0.50 | 1.8 | 0.00 | `complex(tlm.sol.spi(:,4),tlm.sol.spi(:,5)),tlm.var.frequence);` |
| P1 | biocadGeometryUI>renderModel | 218 | 0.48 | 1.8 | 0.02 | `mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);` |
| P1 | biocadSimulationUI>readNumericRows | 444 | 0.41 | 1.5 | NaN | `rows(end+1, 1:minimumColumns) = values(1:minimumColumns); %#ok<AGROW>` |
| P1 | Read3D | 567 | 0.32 | 1.2 | 0.00 | `cb=colorbar(ax); cb.Label.String='Potential (V)';` |
| P1 | biocadSimulationUI>readNumericRows | 442 | 0.26 | 0.9 | 1.00 | `values = sscanf(strrep(strtrim(line), ',', ' '), '%f').';` |
| P1 | biocadPlotImpedance | 78 | 0.23 | 0.8 | 0.00 | `legend(axesList{k},'show','Location','best','Interpreter','none');` |
| P1 | biocadSimulationUI>readNumericRows | 440 | 0.21 | 0.7 | 1.04 | `line = fgetl(fid);` |
| P1 | CalculRC3D | 30 | 0.21 | 0.7 | 0.69 | `double(fem_mesh_e)+1, double(fem_mesh_t), tlm.dom.sig, tlm.dom.eps);` |

## Parallel Computing Toolbox

```
Not run.
```
