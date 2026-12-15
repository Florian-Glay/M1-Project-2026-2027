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

## 2. Cases 1 and 4 (exact solution)
Run through the full BIOCAD study, meshes 8 to 4, FEM P1/P2/P3 and SPICE P1/P2 (`convergence_case1.png`, `convergence_case4.png`).
Every run is exact: SPICE 5e-7 %, FEM P1 4e-8 %, FEM P2/P3 at most 9e-4 %. In these blocks the field is uniform (Case 1) or piecewise uniform along the axis (Case 4). P1 already represents it exactly, so refining or raising the order cannot improve anything. The 1e-4 % level of FEM P2/P3 is COMSOL's solver tolerance, not a discretization error.
So these cases **validate** the code but cannot measure a convergence rate. The TiC chip above does.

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
convergence_biocad                                 % everything (TiC + Cases 1, 4 + hexahedra), about 1 hour
```
