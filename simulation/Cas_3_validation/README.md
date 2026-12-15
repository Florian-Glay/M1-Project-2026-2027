# Case 3: four-point measurement (and the Case 2 fix)

## Case 3
Two probe points sit in the medium, at x = 0.25 mm and x = 0.75 mm. They carry no current. BIOCAD computes

Z4 = (V_probe1 - V_probe2) / I

The exact solution is Z4 = d / [S (sigma + j w eps)] with d = 0.5 mm, so 333.33 ohm at low frequency. This is half of Case 1, because the probes are half as far apart as the electrodes. The contact with the electrodes does not count: with the Case 2 double layer, Z4 stays the same.

- `Cas_3_<mesh>`: `models/case_3_1_model.mph`, no double layer.
- `Cas_3_DL_<mesh>`: `models/case_3_2_model.mph`, with a 100 nF double layer on each electrode.

## Results
Largest complex error against the exact solution, over the whole frequency range (limit: 1 %):

| Run | Nodes | SPICE | FEM | Result |
|---|---|---|---|---|
| `Cas_2_coarse` | 18,662 | 8.22e-07 % | 0.000217 % | PASS |
| `Cas_2_normal` | 33,203 | 8.22e-07 % | 0.000218 % | PASS |
| `Cas_3_coarse` | 425 | 5.43e-07 % | 0.000808 % | PASS |
| `Cas_3_normal` | 1,209 | 5.43e-07 % | 0.000215 % | PASS |
| `Cas_3_extra_fin` | 45,686 | 0.00236 % | 0.00071 % | PASS |
| `Cas_3_DL_coarse` | 18,622 | 5.43e-07 % | 0.000216 % | PASS |
| `Cas_3_DL_normal` | 33,218 | 5.43e-07 % | 0.000218 % | PASS |

## What changed in BIOCAD
- `src/RechercheIndice3Dnew.m` looks for the probe points `pt3` and `pt4` of the COMSOL geometry. When both exist, the study is a four-point one. Before, these models ran as two-point ones and gave 666.67 ohm.
- `src/SolFEM3D.m` reads the potential at the two probes and divides their difference by the terminal current.
- `src/SolANA3D.m` uses the distance between the probes and leaves the double layers out of Z4.

## Case 2: why FEM was wrong above 10 MHz
COMSOL's default solver for this study is iterative. With the thin, high-permittivity double layer, its tolerance was too loose: the terminal current was up to 10 % wrong at 10 GHz. `src/SolFEM3D.m` now selects COMSOL's direct solver for such models (media that differ by a factor of 100 or more, see `src/highContrastMedia.m`). Other models keep the default solver, which is accurate there and much faster on fine meshes. The teammates' model and their saved run (`simulation/Cas_2_validation`) are unchanged; the new runs are in `simulation/Cas_2_direct_solver`.

## Which meshes, and which SPICE solver
The netlists ask Xyce for its direct solver (KLU), which the double layer needs. On Case 3 DL (normal mesh), Xyce's default iterative solver gives 90 dB at 10 Hz instead of 50.46 dB. KLU needs a lot of memory on large 3D meshes:

| Netlist | Unknowns | KLU | Default solver |
|---|---|---|---|
| Case 3, extra fine | 37,113 | minutes per frequency (82 frequencies) | 82 to 141 s in total, correct (0.002 %) |
| Case 3 DL, normal | 17,584 | correct | wrong at low frequency and at 10 GHz |
| Case 3 DL, extra fine | 84,473 | out of memory (WSL has 8 GB) | not usable |

So `src/EcriNetList3Dnew.m` now keeps KLU, except for a mesh of more than 20,000 nodes whose media differ by less than a factor of 100.

The double-layer cases (Case 2 and Case 3 DL) are offered on **Coarse** and **Normal** only. The Fine mesh (28,000 unknowns) was stopped after 40 minutes in SPICE, and Extra fine does not fit in memory. A full run takes about 15 min on Coarse and 25 min on Normal.

## Run it again
In the app: **Validation** tab, pick Case 2 or Case 3, pick a mesh, **Run this case**. Or with a script, which also replaces the saved runs:
```matlab
run_case2_case3({'case3'}, {'Coarse'})   % one quick run
run_case2_case3                          % all seven runs, about 2 hours
```
