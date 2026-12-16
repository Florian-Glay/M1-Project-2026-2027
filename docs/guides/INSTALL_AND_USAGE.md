# BIOCAD: installation and usage

This guide explains how to install everything BIOCAD needs, start the app, run the Validation tab, and run the benchmark and convergence scripts. The full Xyce build, step by step, is in `docs/guides/EN_Xyce_MPI_BIOCAD_Installation_Guide.pdf` (French version: `FR_Guide_installation_Xyce_MPI_BIOCAD.pdf`). This page gives the short version.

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

## 8. Solvers

<!-- ====================================================================== -->
<!-- PLACEHOLDER: this section is written by Nadim and will be merged here. -->
<!-- ====================================================================== -->

> **To be completed (Nadim).** This section will describe the solvers used by BIOCAD (SPICE / Xyce, FEM / COMSOL, ANA) and their settings.

## 9. Common problems

| Problem | What to do |
|---|---|
| "COMSOL LiveLink: Disconnected" | Close MATLAB and open it again with "COMSOL Multiphysics 6.3 with MATLAB". |
| "Xyce MPI: Unavailable", `No such file or directory` | Xyce is not at `/usr/local/xyce_mpi/bin/Xyce` in the **default** WSL distribution. Check with `wsl /usr/local/xyce_mpi/bin/Xyce -v` and `wsl --list --verbose`. |
| `Cannot detect WSL processors` | WSL is not running or not installed. Open the Ubuntu terminal once, then click Refresh. |
| `Xyce failed (exit code ...)` | Read the Xyce messages in the MATLAB Command Window. On very fine meshes it is often a lack of memory in WSL (see 3.5). |
| The app does not open on R2024a | Use `biocad_2024`, not `biocad`. |
| Plots saved by a script come out black | Already handled in the scripts; in your own code, create figures with `'Renderer','painters'`. |
