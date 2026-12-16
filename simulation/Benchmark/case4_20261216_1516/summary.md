# BIOCAD benchmark: Case 4: layered medium CM1 / CM2 / CM1

MATLAB 24.1.0.2537033 (R2024a), 10 cores, 16 GiB RAM, Parallel Computing Toolbox: true. 46 frequencies (5 per decade, 10 Hz to 1e+10 Hz).

## Runs (same mesh, frequencies and element order for FEM and SPICE)

| Level | Order | Mesh nodes | SPICE unknowns | FEM DOF | Generation (s) | SPICE solve (s) | SPICE total (s) | FEM solve (s) | FEM total (s) | Err SPICE (%) | Err FEM (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 8 | P1/P1 | 73 | 73 | 49 | 0.58 | 1.04 | 2.03 | 1.81 | 2.53 | 5.6e-07 | 3.9e-08 |
| 7 | P1/P1 | 178 | 178 | 137 | 0.25 | 0.74 | 1.40 | 1.18 | 1.47 | 5.6e-07 | 3.9e-08 |
| 6 | P1/P1 | 311 | 311 | 245 | 0.20 | 0.78 | 1.38 | 1.10 | 1.35 | 5.6e-07 | 3.9e-08 |
| 5 | P1/P1 | 837 | 837 | 709 | 0.24 | 1.13 | 1.75 | 1.27 | 1.58 | 5.6e-07 | 3.9e-08 |
| 4 | P1/P1 | 3291 | 3291 | 2715 | 0.25 | 2.64 | 3.28 | 2.32 | 2.84 | 5.6e-07 | 3.9e-08 |
| 3 | P1/P1 | 11031 | 11031 | 9642 | 0.41 | 16.26 | 19.81 | 8.38 | 9.66 | 5.6e-07 | 3.9e-08 |

Generation = materials + connectivity + assembly + netlist writing. SPICE solve = frequency sweep of the full network in MATLAB (reduceRCNetwork, used to build the reduced circuit) + Xyce.

## Xyce on the full circuit (no reduction)

| Level | Order | Unknowns | Netlist writing (s) | Xyce (s) |
|---|---|---|---|---|
| 8 | P1 | 73 | 0.02 | 0.75 |
| 7 | P1 | 178 | 0.02 | 0.75 |
| 6 | P1 | 311 | 0.02 | 0.95 |
| 5 | P1 | 837 | 0.04 | 1.85 |
| 4 | P1 | 3291 | 0.08 | 30.05 |

## Scaling: t = a N^p

p = 1 is linear in the problem size. p > 1.3 grows faster: these are the stages that blow up on fine meshes.

| Order | Stage | p | Points | Largest N | Time at largest N (s) |
|---|---|---|---|---|---|
| P1 | t_materials | -0.16 | 6 | 11031 | 0.16 |
| P1 | t_connectivity | NaN | 0 | 11031 | 0.00 |
| P1 | t_assembly | NaN | 2 | 11031 | 0.09 |
| P1 | t_netlist_write | 0.12 | 4 | 11031 | 0.16 |
| P1 | t_matlab_sweep | 0.96 | 6 | 11031 | 15.30 |
| P1 | t_xyce | 0.04 | 6 | 11031 | 0.96 |
| P1 | t_generation | -0.02 | 6 | 11031 | 0.41 |
| P1 | t_spice_solve | 0.55 | 6 | 11031 | 16.26 |
| P1 | t_spice_total | 0.44 | 6 | 11031 | 19.81 |
| P1 | t_fem_solve | 0.30 | 6 | 9642 | 8.38 |
| P1 | t_fem_total | 0.27 | 6 | 9642 | 9.66 |
| P1 | t_postprocess | -0.03 | 6 | 11031 | 8.56 |
| P1 | t_xyce_full_circuit | 0.96 | 5 | 3291 | 30.05 |

## Slowest lines on the largest mesh (profiler, SPICE only)

| Order | Function | Line | Time (s) | Share (%) | p | Code |
|---|---|---|---|---|---|---|
| P1 | solveRCFrequencies | 85 | 15.18 | 51.5 | 1.59 | `Y(:,k)=(G+1i*2*pi*f(k)*C)\b;` |
| P1 | biocadMPILimit | 7 | 4.98 | 16.9 | 0.21 | `[status, output] = system('wsl --exec nproc');` |
| P1 | biocadStudyUI>executeStudy | 262 | 1.78 | 6.0 | 0.09 | `fullfile(app.settings.workingDir, app.lastResultFolderName));` |
| P1 | Compute | 332 | 0.86 | 2.9 | 0.02 | `status = system(commande_xyce);` |
| P1 | biocadSimulationUI>loadPotentialMaps | 243 | 0.73 | 2.5 | 0.19 | `method, f(index));` |
| P1 | buildComparisonTab>loadFolder | 182 | 0.65 | 2.2 | 0.01 | `drawnow` |
| P1 | biocadGeometryUI>renderModel | 221 | 0.53 | 1.8 | 0.03 | `mphmesh(model,tag,'parent',ax,'facealpha',0.65);` |
| P1 | biocadGeometryUI>renderModel | 218 | 0.47 | 1.6 | -0.02 | `mphgeom(model,'geom1','parent',ax,'facemode','on','facealpha',0.35);` |
| P1 | Read3D | 161 | 0.46 | 1.6 | 0.00 | `complex(tlm.sol.spi(:,4),tlm.sol.spi(:,5)),tlm.var.frequence);` |
| P1 | Read3D | 567 | 0.38 | 1.3 | 0.02 | `cb=colorbar(ax); cb.Label.String='Potential (V)';` |
| P1 | Read3D | 541 | 0.37 | 1.2 | NaN | `Res1=griddata(tlm.var.X1,tlm.var.Y1,tlm.var.Z1,real(tlm.var.Volt1(:)),X1,Y1,Z1,'linear');` |
| P1 | biocadSimulationUI>drawPotentialMap | 468 | 0.24 | 0.8 | NaN | `V = griddata(x, y, z, values, X, Y, Z, 'linear');` |
| P1 | biocadPlotImpedance | 78 | 0.23 | 0.8 | 0.01 | `legend(axesList{k},'show','Location','best','Interpreter','none');` |
| P1 | biocadSimulationUI>drawPotentialMap | 461 | 0.23 | 0.8 | NaN | `values = accumarray(pointIndex, values, [], @mean);` |

## Parallel Computing Toolbox

```
Not run.
```
