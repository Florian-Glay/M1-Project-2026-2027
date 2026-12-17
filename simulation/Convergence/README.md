# Convergence against mesh size and element order (P1, P2, P3)

Script: `tests/benchmark/convergence_biocad.m`. Results: `20261215_1743/` (`summary.md`, `convergence.csv`, `convergence_*.png`).

## What P1, P2 and P3 mean
On each tetrahedron the potential is approximated by a polynomial:
- **P1 (linear)**: 4 unknowns per tetrahedron, one per corner. The field is constant inside each element. This is BIOCAD's classic circuit: one node per mesh vertex, one R and one C per edge.
- **P2 (quadratic)**: 10 unknowns per tetrahedron (corners + edge midpoints). About 7 to 8 times more unknowns than P1 on the same mesh. This is COMSOL's default and BIOCAD's `assembleQuadraticTetAdmittance` (circuit with midpoint nodes).
- **P3 (cubic)**: 20 unknowns per tetrahedron. About 25 times more unknowns than P1. COMSOL only: BIOCAD has no P3 circuit.

On a smooth field the error falls like h^p (h = element size, p = order). Near the edge of an electrode the field is singular, which limits every order to a lower rate.

## 1. TiC chip, 2 electrodes (no exact solution)
Model `models/26_04_02_TiC_elec.mph`, 100 Hz to 10 GHz (3 points per decade), COMSOL mesh sizes 7 to 4. The reference is FEM P3 on mesh 4 (412,681 DOF). Its own error is estimated at about 0.2 %: that is the step from P3 mesh 5 to P3 mesh 4. Mesh 8 is too coarse for this chip: COMSOL and BIOCAD both reject its flat tetrahedra.

| Mesh | Nodes | FEM P1 | FEM P2 | FEM P3 | SPICE P1 | SPICE P2 |
|---|---|---|---|---|---|---|
| 7 | 3,337 | 8.21 % (5 s) | 1.74 % (12 s) | 0.54 % (44 s) | 8.21 % | 1.74 % |
| 6 | 5,778 | 6.41 % (6 s) | 1.42 % (18 s) | 0.38 % (74 s) | 6.41 % | 1.44 % |
| 5 | 10,010 | 5.31 % (8 s) | 1.15 % (27 s) | 0.21 % (127 s) | 5.31 % | 1.15 % |
| 4 | 15,867 | 4.56 % (11 s) | 0.83 % (41 s) | reference (216 s) | 4.56 % | 0.83 % |

(largest complex error over the frequencies, against the reference; FEM time in brackets)

What it shows (`convergence_tic.png`):
1. **The order matters much more than the mesh.** Going from mesh 7 to mesh 4 (5 times more nodes) takes P1 only from 8.2 % to 4.6 %. On the coarsest mesh, P2 is already at 1.7 % and P3 at 0.54 %.
2. **For the same computing time, the higher order wins.** At about 40 s, P1 cannot do better than about 4 %, P2 gives 0.83 % and P3 0.54 %.
3. **The observed rates are low**: about 1.1 for P1, 1.4 for P2 and 2.5 for P3 (in 1/h). The cause is the singular field at the edges of the electrodes. Refining the mesh only near the electrode edges is the cheap way to gain accuracy. The section 7 test already showed this: a local 50 µm size gave the same result as a mesh with 45 % more nodes.
4. **BIOCAD's circuits are the FEM in another form.** On the same mesh, SPICE P1 matches FEM P1 to 1e-8 %, and SPICE P2 matches FEM P2 to 0.02 to 0.07 %. Florian's P2 circuit is therefore validated on the TiC chip. The small P2 gap comes from COMSOL's iterative solver tolerance.
5. Cost: the P2 circuit has 7.8 times more unknowns than P1. Solving it takes 20 to 55 times longer (see the benchmark: the sparse factorization grows faster than N).


### TiC chip, 4 electrodes (Z4 between the PU faces)
Same method (`Config` '4pt'), meshes 6 to 4. Mesh 7 fails in COMSOL because the 250 µm PU faces are too small for it. The reference is FEM P3 on mesh 4.

| Mesh | Nodes | FEM P1 | FEM P2 | FEM P3 | SPICE P1 | SPICE P2 |
|---|---|---|---|---|---|---|
| 6 | 5,638 | 2.36 % | 0.66 % | 0.30 % | 2.36 % | 0.66 % |
| 5 | 10,126 | 5.26 % | 1.41 % | 0.10 % | 5.26 % | 1.41 % |
| 4 | 16,567 | 3.39 % | 0.73 % | reference | 3.39 % | 0.73 % |

- The order still dominates: on every mesh P2 is 3 to 4 times better than P1, and P3 is better again.
- The error does **not** fall steadily with the mesh: mesh 5 is worse than mesh 6. The potential of each small PU face is the mean over the few nodes it holds, so it jumps with the node placement. This was already seen in section 7. For four-point results, refine the mesh **on the PU faces** rather than everywhere.
- SPICE P1 = FEM P1 (8e-9 %) and SPICE P2 = FEM P2 (≤ 0.14 %) here too.

## 2. Cases 1 to 4 (exact solution)
Run through the full BIOCAD study against the exact solution (`convergence_case1.png` … `convergence_case3dl.png`):
- Cases 1, 3 and 4: meshes 8 (or 9) to 4, FEM P1/P2/P3 and SPICE P1/P2.
- Cases 2 and 3 with the double layer: meshes 9 to 6 (5 and 4 for Case 2 P1). The thin double layer already gives 1,000 to 52,000 nodes, so P2/P3 runs above 60,000 unknowns (Case 2) or 20,000 (Case 3 DL) were skipped.

| Case | Runs | Largest error SPICE | Largest error FEM |
|---|---|---|---|
| 1 homogeneous | 30 | 5.1e-7 % | 5.5e-4 % |
| 2 double layer | 18 | 7.6e-7 % | 1.6e-6 % |
| 3 four-point | 30 | 5.4e-7 % | 7.7e-4 % |
| 3 DL four-point | 10 | 5.4e-7 % | 7.3e-7 % |
| 4 layered | 30 | 5.5e-7 % | 8.3e-4 % |

Every run is exact. In these blocks the field is uniform (Cases 1, 2, 3) or piecewise uniform along the axis (Case 4, and the double layer in Cases 2 and 3 DL). P1 already represents such a field exactly, so refining or raising the order cannot improve anything. The 1e-4 % level of FEM P2/P3 is COMSOL's iterative solver tolerance, not a discretization error.
So these cases **validate** the code at every order and mesh (2 and 4 electrodes, with and without double layer), but they cannot measure a convergence rate. The TiC chip above does.

Cost on these cases: four-point SPICE runs send the full circuit to Xyce, so they get slow fast. Case 3 P2 on mesh 5 (8,694 unknowns) takes 248 s against 4 s for FEM (see the benchmark).

## 3. Other element shapes: hexahedra and prisms
The Case 1 block was meshed with swept hexahedra (quads swept along the axis) and with prisms (triangles swept), FEM P1/P2, meshes 8 to 4 (`convergence_case1_block.png`):
- Both work in COMSOL and give the exact answer, like the tetrahedra.
- For the same mesh size they need fewer elements: 1,815 hexahedra against 23,530 tetrahedra on mesh 4. With P2 that is 12,167 DOF against 28,200, at the same accuracy.

Limits found:
- Sweeping needs a geometry that is an extrusion. The TiC chip, with its cylindrical well and its electrodes on the bottom, is not a single sweep: it would have to be cut into sweepable blocks by hand.
- BIOCAD's SPICE conversion (`assembleTetAdmittance`, `assembleQuadraticTetAdmittance`) is written for tetrahedra only. Using hexahedra in SPICE would need a new assembly routine (trilinear shape functions, 8 nodes and 28 edge pairs per element).
- On the blocks there is nothing to gain in accuracy, since the field is exact anyway. The possible gain is fewer unknowns on layered geometries.

## Recommendation
- For SPICE on realistic geometries, use **P2** (BIOCAD already does by default, `elementOrder = 'auto'`). Spend extra nodes **near the electrode edges**, not everywhere.
- For a reference solution, use COMSOL **P3** on a moderate mesh.
- Keep P1 for the planar validation cases, where it is exact and cheapest.

## Run it again
```matlab
addpath('tests/benchmark')
convergence_biocad('Part', {'tic'}, 'Levels', [7 6], 'FemOrders', [1 2])   % quick demo, about 3 minutes
convergence_biocad                                 % TiC (2 el.) + Cases 1, 4 + hexahedra, about 1 hour
convergence_biocad('Part', {'tic'}, 'Config', '4pt')   % TiC with 4 electrodes, about 25 minutes
convergence_biocad('Part', {'analytical'}, 'Cases', {'case2'}, 'Levels', [9 8 7 6], 'MaxCaseDof', 6e4)   % Case 2 (also case3, case3dl)
```
