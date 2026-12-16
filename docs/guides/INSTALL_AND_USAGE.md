# BIOCAD: installation and usage

This guide explains how to install everything BIOCAD needs, start the app, run the Validation tab, run the benchmark and convergence scripts, and (optionally) install a second Xyce build with the SuperLU_DIST solver. The full Xyce build, step by step, is in `docs/guides/EN_Xyce_MPI_BIOCAD_Installation_Guide.pdf` (French version: `FR_Guide_installation_Xyce_MPI_BIOCAD.pdf`). This page gives the short version.

## 1. What you need

| Software | Version | Needed for |
|---|---|---|
| Windows | 10 or 11, with WSL 2 | everything |
| MATLAB | R2024a or newer | the app (App Designer) |
| COMSOL Multiphysics | 6.3, with **LiveLink for MATLAB** | loading the models, meshing, FEM |
| Ubuntu under WSL 2 | 24.04 or newer | running Xyce |
| Open MPI (in Ubuntu) | 4.1 or newer | running Xyce on several processes |
| Xyce | 7.10, built with MPI | the SPICE (TLM) solver |

MATLAB toolboxes:
- No extra toolbox is required.
- **Parallel Computing Toolbox** is optional. It is only used by the "MATLAB workers" selector in the Study tab. Without it, BIOCAD computes the frequencies one after another and says so.

Reference machine (tested in December 2026): Windows 11, MATLAB R2024a, COMSOL 6.3, Ubuntu 24.04.2 under WSL 2, Open MPI 4.1.6, Xyce 7.10.0 in `/usr/local/xyce_mpi`, 16 logical processors and 8 GB of RAM visible in WSL.

## 2. Install COMSOL with LiveLink

1. Install COMSOL 6.3. In the installer, tick **LiveLink for MATLAB** and give it the MATLAB folder (for example `C:\Program Files\MATLAB\R2024a`).
2. After the install, the Start menu has a shortcut **COMSOL Multiphysics 6.3 with MATLAB**. Always start BIOCAD from the MATLAB that this shortcut opens. It starts a COMSOL server and connects MATLAB to it.
3. Check in that MATLAB:
   ```matlab
   which mphload          % must print a path under COMSOL63\Multiphysics\mli
   ```

## 3. Install Xyce 7.10 with MPI under WSL

BIOCAD calls Xyce with this exact path, inside WSL:

```
/usr/local/xyce_mpi/bin/Xyce
```

So Xyce must be installed there (or see section 4 to use another path).

### 3.1 WSL and Ubuntu

In PowerShell (as administrator):
```powershell
wsl --install -d Ubuntu
wsl --list --verbose
```
The VERSION column must say 2. BIOCAD runs plain `wsl ...` commands, so they go to your **default** distribution (the one marked `*`). If you have several distributions, make the one with Xyce the default:
```powershell
wsl --set-default Ubuntu
```

### 3.2 Packages (in Ubuntu)

```bash
sudo apt update
sudo apt install -y build-essential gcc g++ gfortran git cmake make \
    bison flex libfl-dev libfftw3-dev libsuitesparse-dev \
    libblas-dev liblapack-dev libtool autoconf automake python3 \
    libopenmpi-dev openmpi-bin openmpi-common
mpirun -np 2 hostname        # must print the machine name twice
```

### 3.3 Build Trilinos 16.1.0, then Xyce 7.10

1. Download the Xyce 7.10 source archive from the Xyce website (https://xyce.sandia.gov/downloads/) and unpack it to `/usr/local/Xyce-7.10`.
2. Get Trilinos 16.1.0:
   ```bash
   mkdir -p ~/xyce-build && cd ~/xyce-build
   git clone --depth 1 --branch trilinos-release-16-1-0 https://github.com/trilinos/Trilinos.git
   ```
3. Configure, build and install Trilinos with the MPI settings that ship with Xyce (`/usr/local/Xyce-7.10/cmake/trilinos/trilinos-MPI-base.cmake`), into `/usr/local/trilinos_mpi`.
4. Configure, build and install Xyce with `-DCMAKE_INSTALL_PREFIX=/usr/local/xyce_mpi` and `-DTrilinos_ROOT=/usr/local/trilinos_mpi`.

The exact `cmake` commands for steps 3 and 4 are on pages 5 and 6 of the PDF guide. Each build takes a long time (about an hour or more). If the build is "Killed", WSL ran out of memory: use `-j 2` instead of `-j 4`.

### 3.4 Check Xyce

In Ubuntu:
```bash
/usr/local/xyce_mpi/bin/Xyce -v          # Xyce Release 7.10.0-opensource
ldd /usr/local/xyce_mpi/bin/Xyce | grep "not found"   # must print nothing
```
Then from PowerShell, the same way BIOCAD calls it:
```powershell
wsl /usr/local/xyce_mpi/bin/Xyce -v
```
```powershell
wsl mpirun -np 2 hostname
```
The PDF guide (page 7) also has a small RC test circuit if you want to check a real simulation.

### 3.5 WSL memory (optional)

By default WSL gets half of the PC's RAM. The finest meshes of the double-layer cases need more than 8 GB. To give WSL more, create `C:\Users\<you>\.wslconfig`:
```ini
[wsl2]
memory=12GB
```
then run `wsl --shutdown` in PowerShell and restart.

## 4. How BIOCAD finds Xyce and COMSOL

There is no settings file. BIOCAD uses:

| What | Where it is set | Value |
|---|---|---|
| Xyce executable | `src/Compute.m` (variable `xyceLinuxPath`) and `utils/biocadCheckEnvironment.m` (variable `xycePath`) | `/usr/local/xyce_mpi/bin/Xyce` |
| How Xyce is started | `src/Compute.m` | `wsl mpirun --use-hwthread-cpus -n <N> /usr/local/xyce_mpi/bin/Xyce <file>.cir` |
| Number of MPI processes | Study tab, "Parallel processes (SPICE)" | capped at 90 % of the processors WSL reports (`wsl nproc`) |
| COMSOL | the LiveLink connection of the MATLAB session | open MATLAB with "COMSOL Multiphysics 6.3 with MATLAB" |

If Xyce is installed somewhere else, change the path in **both** files above.

When the app starts, the **Biocad** tab (the first one) shows an **Environment status** panel:
- **COMSOL LiveLink: Connected** means MATLAB can talk to COMSOL.
- **Xyce MPI: Available** means `wsl /usr/local/xyce_mpi/bin/Xyce -v` and `wsl mpirun -np 2 hostname` both worked.

If one is red, click **Details** to see the error, fix it, then click **Refresh**.

## 5. Get the code and start BIOCAD

1. Clone the repository and choose your branch (team rules: `Fonctionnement de du Repository Git.txt`):
   ```powershell
   git clone https://github.com/Florian-Glay/M1-Project-2026-2027.git
   ```
2. Open MATLAB with the **COMSOL Multiphysics 6.3 with MATLAB** shortcut.
3. In MATLAB's Current Folder bar, go to the `M1-Project-2026-2027` folder.
4. Type in the Command Window:
   - on **MATLAB R2024a**: `biocad_2024`
   - on a **newer MATLAB**: `biocad`

   `biocad.mlapp` uses a slider setting that R2024a does not know, so R2024a needs `biocad_2024.mlapp`. Both apps do the same thing.
5. The app adds `Assets/`, `utils/` and `src/` to the MATLAB path by itself.

A normal study: **File** tab (load a COMSOL model from `models/`), then the **Simulation** tab (materials, mesh, frequencies, SPICE / FEM / ANA), then **Compare simulations**. Results go to a new `simulation/Simul<date>_<time>/` folder.

## 6. The Validation tab

The Validation tab runs the instructor's test cases and checks them against the analytical (ANA) solution. You do not need to load a model in the File tab first.

1. Open the **Validation** tab.
2. Under **Predefined case**, pick a case:

   | Case | What you should see in the summary |
   |---|---|
   | Case 1: homogeneous medium, 2 electrodes | SPICE and FEM PASS |
   | Case 2: double layer | `ANA at 100 Hz: Re(Z) = 666.67 ohm, Im(Z) = -31830.99 ohm`, PASS |
   | Case 3: four-point measurement | `ANA at 10 Hz: Re(Z) = 333.33 ohm`, PASS |
   | Case 3 with double layer | the same 333.33 ohm, PASS |
   | Case 4: layered medium CM1 / CM2 / CM1 | `ANA at 10 Hz: Re(Z) = 763.64 ohm`, PASS |
   | TiC chip, 2 or 4 electrodes | FEM against SPICE (no analytical solution) |

3. Under **Mesh**, pick **Coarse** to start.
4. Click **Show the saved reference run** to see the saved results at once, or **Run this case** to compute them again.
5. Read the summary under the plots. PASS means the complex error is below 1 % at every frequency.
6. **Open in the Simulation tab** shows the run in the usual tabs. **Compare with the saved run** puts it next to the saved one.

Run times on the reference laptop (Coarse mesh): Cases 1, 3 and 4 about 20 s; the double-layer cases up to 15 min; the TiC chip 2 to 20 min. Running a case replaces the model loaded in the File tab.

The same checks from a script (1 minute, results in `simulation/Cas_8_validation/validation_tab_log.txt`):
```matlab
addpath('src', 'utils', 'tests/validation')
case8_validation_tab
```
More details: `docs/guides/HOW_TO_RUN_SECTIONS_6_7_8.md`.

## 7. Benchmark and convergence scripts

These scripts open the app by themselves (`biocad_2024` on R2024a, `biocad` on newer versions) and need COMSOL LiveLink and Xyce, like the app. Run them in the MATLAB opened with "COMSOL Multiphysics 6.3 with MATLAB", with the current folder set to `M1-Project-2026-2027`.

Quick tests (about 3 minutes each):
```matlab
addpath('tests/benchmark')
benchmark_biocad('Levels', [7 6 5], 'Orders', 1)                          % benchmark, 3 meshes, P1
convergence_biocad('Part', {'tic'}, 'Levels', [7 6], 'FemOrders', [1 2])  % convergence, TiC, 2 meshes
```
At the end, MATLAB prints the folder where the results are saved. Open `summary.md` and the PNG plots there.

Other commands:
```matlab
benchmark_biocad                                                   % full benchmark (2 to 3 hours)
convergence_biocad                                                 % full convergence study (about 1 hour)
benchmark_biocad('Case', 'case3', 'Levels', [8 7 6], 'Orders', 1)  % another case: case2, case3, case3dl, case4
benchmark_tic('Configs', {'2pt'}, 'Levels', [7 6])                 % TiC chip benchmark, a few minutes
convergence_biocad('Part', {'tic'}, 'Config', '4pt')               % TiC convergence with 4 electrodes
benchmark_biocad('From', 'simulation/Benchmark/case1_20261215_1456/results.mat')  % redo the analysis of saved runs
```
Results go to `simulation/Benchmark/` and `simulation/Convergence/`. The findings are explained in `docs/reports/REPORT_BENCHMARK_CONVERGENCE_CASE3DL.md`.

## 8. The solvers BIOCAD uses

Each study can compute the impedance with three methods, on the same mesh and the same frequency list.

| Method | Solver | Settings |
|---|---|---|
| **SPICE (TLM)** | BIOCAD turns the mesh into an RC circuit (`.cir` netlist) and Xyce solves it in WSL, with `mpirun` and the number of processes chosen in the Study tab. The circuit is first reduced (passive projection) and checked against the full one at every frequency (0.05 % tolerance). | Xyce's direct sparse solver **KLU** (`.OPTIONS LINSOL TYPE=KLU` and `LINSOL-AC TYPE=KLU`) for circuits up to 20,000 nodes and for high-contrast media such as the double layer (`src/highContrastMedia.m`). Larger circuits of similar media keep Xyce's default solver. Written by `src/EcriNetList3Dnew.m` and `src/writeReducedNetlist.m`. |
| **FEM** | COMSOL (Electric Currents, frequency domain) through LiveLink. | Quadratic elements for general geometries, linear for verified flat layers. Direct solver for high-contrast media. |
| **ANA** | MATLAB, no external solver. | Exact formula for flat layers in series (Cases 1 to 4). For the TiC chip and other general shapes, a semi-analytical modal RC response: it shares the SPICE mesh, so FEM stays the independent reference. |

Results: SPICE in `<name>.cir.FD.csv`, FEM in `*.fem`, ANA in `*.ana`, in the study's `simulation/` folder. The Comparison tabs and the Validation tab compare them (error below 1 % = PASS).

Why KLU: with MPI, Xyce switches to an iterative solver above about 10,000 unknowns, and that solver gives wrong results on high-contrast models. Section 9 describes a faster direct solver, SuperLU_DIST, that can replace KLU for the solver benchmark.

## 9. Optional: a second Xyce build with SuperLU_DIST (solver benchmark)

*Section written by Nadim (15 Dec 2026).*

<!-- TODO: add the team package scripts to the repository, a results table from benchmark_table.csv, and a test on Ubuntu 24.04 (SuperLU_DIST 8.2.1). -->

### 9.1 Overview

This adds a second Xyce 7.10 build, with the SuperLU_DIST parallel direct solver, next to the Xyce that BIOCAD already uses. It is exact (same impedance as KLU) and about 3× faster than KLU on large circuits.

- **What is installed:** Trilinos 16.1 in `/usr/local/trilinos_mpi_sludist` and Xyce 7.10 in `/usr/local/xyce_mpi_sludist`, inside WSL.
- **What stays untouched:** the current Xyce (`/usr/local/xyce_mpi`) and its Trilinos. BIOCAD keeps working exactly as before. The **Run** button in the app still uses the standard Xyce. Only the solver benchmark uses the new build.
- **Time:** about 45 minutes, most of it compiling Trilinos (about 25 min with 6 cores).

### 9.2 Prerequisites

- WSL 2 and the Ubuntu distribution used for BIOCAD (tested on Ubuntu 26.04 with GCC 15.2).
  Note: on Ubuntu 24.04, apt installs SuperLU_DIST 8.2.1, not 9. This setup and its patch were only tested with version 9, so on 24.04 check step 6 carefully (the library line will say `.so.8`).
- The standard BIOCAD Xyce already installed and working (section 3): `wsl /usr/local/xyce_mpi/bin/Xyce -v` prints `Xyce Release 7.10.0`.
- Open MPI in WSL (already there if `mpirun` works for BIOCAD).
- At least 16 GB of RAM on the laptop, and about 10 GB of free disk space in WSL.
- Internet access inside WSL (apt and GitHub).
- The team package `BIOCAD_SuperLU_DIST_team_package.zip` (scripts listed in 9.5).

### 9.3 Installation steps

Run steps 1 and 7 in Windows PowerShell, the others in the Ubuntu terminal.

1. **Give WSL more memory.** Create `C:\Users\<you>\.wslconfig` (about 75 % of the laptop's RAM), then restart WSL:
   ```ini
   [wsl2]
   memory=12GB
   swap=8GB
   ```
   ```powershell
   wsl --shutdown
   ```
2. **Install the libraries** (SuperLU_DIST 9, OpenBLAS, METIS, SuiteSparse):
   ```bash
   sudo apt-get update
   sudo apt-get install -y libsuperlu-dist-dev libopenblas-dev libmetis-dev libsuitesparse-dev
   ```
3. **Keep the current Xyce on its original BLAS.** Installing OpenBLAS changes the system default; set it back so the existing BIOCAD Xyce is not affected:
   ```bash
   sudo update-alternatives --set libblas.so.3-x86_64-linux-gnu /usr/lib/x86_64-linux-gnu/blas/libblas.so.3
   sudo update-alternatives --set liblapack.so.3-x86_64-linux-gnu /usr/lib/x86_64-linux-gnu/lapack/liblapack.so.3
   ```
4. **Build Trilinos and Xyce with SuperLU_DIST.** Copy `build_xyce_sludist.sh` and `patch_rowperm.sh` into one folder, for example `~/sludist`, and run the build as root (about 40 min). The script installs its own extra packages (git, FFTW, PT-Scotch), downloads Trilinos 16.1 and Xyce 7.10 from GitHub, and writes its progress to `status.txt`. On a laptop with fewer than 8 cores, lower `JOBS=6` at the top of the script.
   ```bash
   cd ~/sludist
   sudo bash build_xyce_sludist.sh
   tail -f status.txt
   ```
   It ends with `DONE`. If it stops with `FAILED at stage: ...`, the last 60 lines of that stage's log are in `failure_tail.txt`.
5. **Apply the BIOCAD patch** (about 1 min). Ubuntu's SuperLU_DIST lacks one row-ordering routine (MC64, removed for licence reasons) and crashes in two places with Trilinos' interface. The patch changes the default ordering, rebuilds and relinks:
   ```bash
   sudo bash patch_rowperm.sh
   ```
   It ends with `PATCH DONE`.
6. **Check the new build.** The first command must print `Xyce Release 7.10.0`, the second a line with `libsuperlu_dist.so.9`:
   ```bash
   /usr/local/xyce_mpi_sludist/bin/Xyce -v
   ldd /usr/local/xyce_mpi_sludist/bin/Xyce | grep superlu
   ```
7. **Test on a BIOCAD netlist** (from PowerShell, in a result folder). The netlist must use `.OPTIONS LINSOL TYPE=SUPERLUDIST` and `.OPTIONS LINSOL-AC TYPE=SUPERLUDIST`, and an `Iin` current source instead of `Vin` (the benchmark scripts do both automatically):
   ```powershell
   wsl env OPENBLAS_NUM_THREADS=1 XYCE_SLUD_ROWPERM=NOROWPERM mpirun --mca osc ^ucx --use-hwthread-cpus -n 4 /usr/local/xyce_mpi_sludist/bin/Xyce "$(wsl wslpath -a 'C:\path\to\netlist.cir')"
   ```

### 9.4 Using it: the solver benchmark

The benchmark runs with the BIOCAD version on Adel's branch. With BIOCAD open, type in MATLAB:
```matlab
a = findall(0,'Type','figure','Name','BIOCAD'); a = a(1).RunningAppInstance;
run_solver_benchmark
```
It loads each case in the open BIOCAD window, runs it, then solves each netlist again with KLU, SuperLU_DIST and GMRES. Results go to `simulation\Bench_<case>_mesh<n>`, and the table to `simulation\Benchmark_solvers\benchmark_table.csv` (`python3 utils/aggregate_bench.py simulation` in WSL rebuilds it). Leave MATLAB and BIOCAD alone while it runs: a click on a Browse button pauses it.

Settings that matter:

| Setting | Value | Why |
|---|---|---|
| Executable | `/usr/local/xyce_mpi_sludist/bin/Xyce` | the second build |
| Netlist options | `.OPTIONS LINSOL TYPE=SUPERLUDIST` and `.OPTIONS LINSOL-AC TYPE=SUPERLUDIST` | DC and AC solves |
| Processes | `mpirun -n 4` | fastest in our tests; 8 was slower |
| `XYCE_SLUD_ROWPERM` | `NOROWPERM` | the default ordering needs an MPI feature that crashes in WSL |
| `--mca osc ^ucx` | on | avoids an MPI abort at the end of the run |
| `OPENBLAS_NUM_THREADS` | `1` | one thread per MPI process |
| Source | `Iin` (1 kA) in parallel with 1 mΩ, instead of `Vin` | SuperLU_DIST cannot factorize an ideal voltage source |

### 9.5 Files in the team package

Everything is in `BIOCAD_SuperLU_DIST_team_package.zip`, in the root of Adel's branch folder. The models are already in the team's GitHub repository.

| File in the zip | What it is | Where it goes |
|---|---|---|
| `install/build_xyce_sludist.sh` | builds Trilinos 16.1 + Xyce 7.10 with SuperLU_DIST | any WSL folder (step 4) |
| `install/patch_rowperm.sh` | BIOCAD patch for Ubuntu's SuperLU_DIST 9 | same folder (step 5) |
| `install/wslconfig_example.txt` | WSL memory settings | `C:\Users\<you>\.wslconfig` (step 1) |
| `biocad/src/Compute.m` | Adel's `Compute.m` + an optional solver override used only by the benchmark | `src/` of Adel's branch |
| `biocad/run_solver_benchmark.m` | starts the benchmark | root of Adel's branch |
| `biocad/utils/biocadBenchSolvers.m` | the three solver settings | `utils/` |
| `biocad/utils/biocadRunSolverBench.m` | runs one netlist with every solver | `utils/` |
| `biocad/utils/biocadBenchmarkBatch.m` | drives BIOCAD case by case | `utils/` |
| `biocad/utils/benchshim/uigetfile.m` | loads a model without the file dialog | `utils/benchshim/` |
| `biocad/utils/aggregate_bench.py` | builds the results table | `utils/` |
| `results/benchmark_table.csv` | our results, to compare with yours | for reference |
| `README.txt` | this list | |
| `biocad/run_klu_mesh3.m` | extra pass: KLU on mesh 3 of Cases 1 to 4 (20-min cap per run) | root of Adel's branch |
| `biocad/run_tic5_rerun.m` | rerun of TiC mesh 5 with longer limits (KLU 4 h, GMRES 1 h) | root of Adel's branch |
| `biocad/Watch_TiC_mesh5_progress.bat` + `watch_tic5_progress.sh` | live progress window for that rerun (double-click the .bat) | root of Adel's branch |

With the same models, mesh densities and these files, a teammate's run gives the same impedance and errors; times depend on the laptop's CPU and memory.

### 9.6 Troubleshooting (SuperLU_DIST build)

| Symptom | Cause | Fix |
|---|---|---|
| `At column N pivotL() encounters zero diagonal` | ideal voltage source `Vin` in the netlist | replace it by `Iin` (1/1 mΩ A) + `Rs` 1 mΩ; the benchmark scripts do it |
| `MPI_ERR_WIN: invalid window` or `OSC UCX component ... failed` | the default row ordering (HWPM) needs MPI one-sided windows | set `XYCE_SLUD_ROWPERM=NOROWPERM` and add `--mca osc ^ucx` |
| Crash at the end of the run, after the results | legacy SuperLU_DIST cleanup in Trilinos | `patch_rowperm.sh` not applied: run step 5 |
| Wrong or crashing results from the 2nd frequency on | symbolic-factorization reuse fails with SuperLU_DIST 9 | same: `patch_rowperm.sh` disables it |
| The existing BIOCAD Xyce is suddenly slower or different | OpenBLAS became the system BLAS | redo step 3 |
| Build stops at "find SuperLU_DIST" or "find ParMETIS" | step 2 skipped | run step 2, then step 4 again |
| Benchmark stuck on one case | a "Select a simulation result folder" window is open in MATLAB | click Cancel (repeat if several are open) and leave BIOCAD alone |
| `No isotropic electrical volume material for mesh domains [1 3]` | electrodes without material in `case_3_1_model` / `case_4_model` | handled by the benchmark (adds a metal material in memory); in BIOCAD directly, add one in COMSOL |
| A run hangs well past its time limit and its output file stops growing | the timeout stopped `mpirun` but an Xyce process from the previous run is still alive and holds memory and the output pipe | `wsl pkill -f "bin/Xyce"` (the benchmark scripts now do this before each run and after each time-out) |

## 10. Common problems (standard install)

| Problem | What to do |
|---|---|
| "COMSOL LiveLink: Disconnected" | Close MATLAB and open it again with "COMSOL Multiphysics 6.3 with MATLAB". |
| "Xyce MPI: Unavailable", `No such file or directory` | Xyce is not at `/usr/local/xyce_mpi/bin/Xyce` in the **default** WSL distribution. Check with `wsl /usr/local/xyce_mpi/bin/Xyce -v` and `wsl --list --verbose`. |
| `Cannot detect WSL processors` | WSL is not running or not installed. Open the Ubuntu terminal once, then click Refresh. |
| `Xyce failed (exit code ...)` | Read the Xyce messages in the MATLAB Command Window. On very fine meshes it is often a lack of memory in WSL (see 3.5). |
| The app does not open on R2024a | Use `biocad_2024`, not `biocad`. |
| Plots saved by a script come out black | Already handled in the scripts; in your own code, create figures with `'Renderer','painters'`. |
