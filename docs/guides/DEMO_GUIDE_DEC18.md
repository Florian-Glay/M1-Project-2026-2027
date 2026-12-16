# Demo guide: Friday 18 December, 15:00

The guide has three parts:
1. Case 3 with double layer in the Validation tab (clicks in the app).
2. Benchmark: FEM against SPICE, routine by routine (one MATLAB command, then the plots).
3. Convergence against mesh and element order (one MATLAB command, then the plots).

Everything runs with **biocad_2024** (MATLAB R2024a).

---

## Before you start (5 minutes, do it before the meeting)
1. Plug in the laptop and keep the lid open.
2. Open MATLAB R2024a.
3. In MATLAB's "Current Folder" bar, go to `Desktop\Project-Git\M1-Project-2026-2027`.
4. Check that Xyce works: the app needs WSL running, as for every SPICE run. Open the Ubuntu terminal once and close it.
5. Start the app: type `biocad_2024` in the Command Window and press Enter. Wait for the window.

---

## 1. Case 3 with double layer (Validation tab)
What changed: this case measured a two-point impedance by mistake after the merge. It now measures between the two probes again (four-point).

**Fast way, for the demo (instant):**
1. Click the **Validation** tab (top of the window).
2. Under **Predefined case**, pick **Case 3 with double layer: four-point measurement**.
3. Under **Mesh**, pick **Coarse**.
4. Click **Show the saved reference run**.

What you should see:
- The Bode plot: the FEM, SPICE and ANA curves on top of each other, flat at about **50.5 dB (333 Ω)** at low frequency.
- In the summary below the plots: `ANA at 10 Hz: Re(Z) = 333.33 ohm`, SPICE and FEM errors far below 1 %, and **Result: PASS**.

What to say: with the double layer, the two-point impedance would be 31,831 Ω at 100 Hz (the double layer dominates). Four-point measurement removes it: the probes carry no current, so we get back the 333.33 Ω of the medium alone, like Case 3 without the double layer.

**Live run (if they want to see it compute):**
- Same steps, then click **Run this case** instead of Show.
- With the double layer this takes about **10 minutes** on Coarse (Xyce needs its direct solver). Start it before the meeting, or show the live run on **Case 3: four-point measurement**, which is much faster.
- At the end, the summary shows the same PASS lines (tested on 15 Dec: SPICE 5.4e-7 %, FEM 5.1e-7 %).
- Then you can click **Compare with the saved run**: the new and saved curves overlap.

---

## 2. Benchmark: where the time goes, FEM against SPICE
**Show the results (instant):** open `simulation\Benchmark\README.md` (the text) and these plots in `simulation\Benchmark\case1_20261215_1456\`:
- `fem_vs_spice_P2.png`: the main picture. Generation (blue) stays cheap. SPICE solve (red) climbs much faster than FEM (yellow and purple). Xyce on the full circuit (green, dashed) explodes.
- `spice_stages_P1.png`: each BIOCAD routine against the circuit size.
- `summary.md`: all the tables, including the "slowest lines" table.

Key messages:
1. Same mesh, same frequencies, same element order for both methods.
2. Building the circuit takes at most 3 s. **Solving** is the problem.
3. One line takes 91 to 98 % of the SPICE time: `solveRCFrequencies.m` line 85. It does a full sparse factorization for each frequency, and its cost grows like N^1.7.
4. Xyce on the full circuit: 28 minutes for 15,000 unknowns, against 13 s for COMSOL.
5. Parallel Computing Toolbox: tested, **slower** on this laptop (0.48×). Only 2 workers fit in 16 GB, and the pool start-up costs more than it saves. Better: fewer factorizations (Krylov reduction), see the README.

**Live run (about 3 minutes):** type in the MATLAB Command Window:
```matlab
addpath('tests/benchmark')
benchmark_biocad('Levels', [7 6 5], 'Orders', 1)
```
The app window opens and closes by itself 9 times (3 meshes × 3 runs). At the end MATLAB prints `Benchmark written to ...\simulation\Benchmark\case1_<date>`. Open `summary.md` and the PNGs in that folder.

---

## 3. Convergence: mesh size and element order (P1, P2, P3)
**Show the results (instant):** open `simulation\Convergence\README.md` and `simulation\Convergence\20261215_1743\convergence_tic.png`.
- Left plot: error against the number of unknowns. Right plot: error against the computing time.
- Each colour is one method and order. The lower the curve, the better.

Key messages:
1. P1 = linear (4 nodes per tetrahedron), P2 = quadratic (10), P3 = cubic (20).
2. On the TiC chip, **the order matters more than the mesh**. Mesh 7 to mesh 4 takes P1 only from 8.2 % to 4.6 %, while P2 reaches 0.83 % and P3 0.54 %.
3. For the same time (about 40 s): P1 about 4 %, P2 0.8 %, P3 0.5 %.
4. SPICE P1 = FEM P1 (1e-8 %) and SPICE P2 = FEM P2 (0.02 to 0.07 %), so BIOCAD's circuit is exact for its order.
5. Cases 1 and 4 are exact at every order (uniform field), so they validate the code but cannot show convergence.
6. Hexahedra and prisms work in COMSOL on the block and need fewer elements. They need an extrudable geometry and a new SPICE assembly routine, so they were not used on TiC.

**Live run (about 3 minutes):**
```matlab
addpath('tests/benchmark')
convergence_biocad('Part', {'tic'}, 'Levels', [7 6], 'FemOrders', [1 2])
```
At the end MATLAB prints `Convergence study written to ...\simulation\Convergence\<date>`. Open `convergence_tic.png` there.

---

## If something goes wrong
- **"Xyce failed"**: WSL is not running. Open the Ubuntu terminal once, then run again.
- **The app does not open**: make sure you typed `biocad_2024`, not `biocad` (`biocad.mlapp` needs a newer MATLAB).
- **A run takes too long**: press Ctrl+C in the Command Window and show the saved results instead (parts 2 and 3 above).
