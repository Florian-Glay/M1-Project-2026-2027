# BIOCAD — bio-impedance of 3D microsystems (M1 project 2026–2027) · v3

BIOCAD is a MATLAB App Designer application that computes the electrical
impedance Z(f) of a microsystem drawn in COMSOL, with three independent
methods:

| Method | How | Tool |
|---|---|---|
| **SPICE** | R–C network built from the COMSOL mesh, solved by Xyce (WSL/MPI) after a certified reduction | always run |
| **FEM** | Finite elements, COMSOL LiveLink | optional (always run for TiC) |
| **ANA** | Exact layered formula (planar stacks) or semi-analytical modal RC (general geometries) | optional |

Version 3 adds the **parametric sweep**: one or more material parameters are
varied automatically, geometry and mesh unchanged, and the spectra are
overlaid and exported. See `docs/reports/BIOCAD_Parametric_Sweep_Report_v3.docx`.

---

## Quick start

1. Start **MATLAB with COMSOL LiveLink** (COMSOL server running, Java enabled).
2. `cd` to this folder and run `biocad` (or open `biocad.mlapp` and press Run).
3. **File → Import mph** → choose a model in `models/`.
4. Check the **Materials**, **Electrodes** and **Study** tabs, then **Run**.
5. For a series of simulations, use the **Parametric sweep** tab.

### The window

Main tabs, left to right: **Biocad · File · Geometry & Mesh · Electrodes ·
Materials · Study · Simulation · Validation · Parametric sweep**.

All results are in the **Simulation** tab, as views:

| View | Shows | Folder |
|---|---|---|
| SPICE, FEM, ANA | One method: \|Z\| (Ω, log scale), phase, Nyquist, potential maps | *Simulation folder* header (Last simulation / Browse…) |
| Comparison | SPICE, FEM and ANA of one run, gap to a reference method | same header |
| Compare simulations | One method in two runs | its own two Browse… buttons |
| Probe impedance | Between the electrodes (2-point) and between two COMSOL points (4-point) | its own Last run / Browse… |

The header is hidden for the last two views, which choose their own folders
and then use the full height. The window can be maximised: the Simulation
views and the Parametric sweep tab grow with it.

Requirements: MATLAB R2026b, COMSOL 6.3 with LiveLink for MATLAB, Xyce
under WSL with MPI (`docs/guides/*Installation_Guide*.pdf`). Parallel
Computing Toolbox is optional.

---

## Project structure

```
M1-Project-2026-2027_v3/
├── biocad.mlapp            Application (entry point). Adds Assets/, utils/, src/ to the path.
├── README.md               This file
├── .gitignore
│
├── src/                    Numerical engine: mesh → netlist, Xyce, FEM, ANA, post-processing
├── utils/                  Interface modules (one file per tab) and the parametric-sweep engine
├── Assets/                 Icons and images of the application
│
├── models/                 COMSOL models (.mph), flat: the code refers to them by name
│   └── README.md           What each model contains and what it is used for
│
├── scripts/                Reproducible campaigns
│   └── run_parametric_study.m   All simulations of the v3 report
├── tests/                  Unit and interface tests
│   ├── test_parametric_sweep.m  Sweep validation against closed-form impedances
│   └── validation/         Audit and benchmark scripts (used by the Validation tab)
│
├── results/                Results kept as references (inputs of the reports)
│   └── parametric_study/   Output of scripts/run_parametric_study.m
├── simulation/             Default working store of the application (scratch, not versioned)
│
├── docs/
│   ├── README.md           Documentation index
│   ├── guides/             Installation (EN/FR), parametric sweep, Git workflow
│   ├── reports/            Technical reports, incl. the v3 Word report
│   ├── reference/          Readable copy of the code inside biocad.mlapp
│   ├── notes/              Working notes (hand calculations)
│   └── history/            Update history, previous README
│
├── data/celldemo_Statistics/   Imaris statistics example (cell import)
└── examples/studies/           Saved example study
```

**Rule of thumb.** Only `biocad.mlapp`, `src/`, `utils/`, `Assets/` and the
model you use are needed to run BIOCAD. `simulation/` is scratch space;
anything worth keeping goes to `results/` with a short README.

Do **not** move `src/`, `utils/`, `Assets/`, `models/`, `simulation/` or
`tests/validation/`: their locations are used by the application.

---

## Typical workflows

**Single study** — Import a model, set materials, electrodes, frequencies and
methods, press Run. Results: `simulation/<name>/` (SPICE `*.cir.FD.csv`,
FEM `*.fem`, ANA `*.ana`, `run_params.json`). The Simulation tab shows
|Z| in Ω (log scale), phase and Nyquist plots.

**Parametric sweep** — Parametric sweep tab: pick up to three parameters
(only those whose material exists in the model are offered; the grey hint
shows the model's current value), type values (`0.5, 1, 2`, `0.5:0.5:2`,
`lin(a,b,n)`, `log(a,b,n)`), choose grid or one-at-a-time, mesh level and
name, press **Run sweep**. Guide: `docs/guides/PARAMETRIC_SWEEP.md`.

From a script:
```matlab
app = biocad;
biocadLoadModel(app, fullfile('models', 'case_4_model.mph'));
S = biocadParametricSweep('run', app, struct('name', 'my_sweep', ...
    'parameters', struct('key', 'CM2_sigma', 'values', [0.5 1 2]), 'meshDensity', 9));
```

**Reproduce the v3 campaign** (≈ 2 h 10 min on an 8-core laptop):
```matlab
addpath('scripts'); campaign = run_parametric_study();     % or (app, {'V','G'})
```

**Validate the sweep tool** (≈ 5 min): `addpath('tests'); test_parametric_sweep();`

**Unit tests without COMSOL**:
```matlab
addpath('src', 'utils', 'tests');
testReducedNetwork; testQuadraticAssembly; testAnalyticalIO; testNumerics;
testAssemblyEquivalence; testStudyUI; testImpedancePlots;
```

---

## Naming conventions in COMSOL (important)

BIOCAD recognises materials and objects **by their label**:

| COMSOL label (case, spaces, `_`, `-` ignored) | Role in BIOCAD |
|---|---|
| `Culture medium` (or `MilOrga`) | CM1 — culture medium |
| `Matrix`, `Extracellular matrix`, `Matrice extracellulaire` | CM2 — central matrix |
| `Double layer` | Electrical double layer (thin volume, εr = Cdl·e/ε0) |
| anything containing `Electrode` | Electrodes |
| points `pt3`, `pt4` (geometry) | Probes of the 4-point measurement |

A material with another name keeps the values defined in COMSOL and cannot be
swept.

---

## Versions

| Folder | Content |
|---|---|
| `M1-Project-2026-2027` | Team repository (Git) |
| `M1-Project-2026-2027_parametric_sweep` | v2: parametric sweep developed and validated |
| `M1-Project-2026-2027_v3` | **This folder**: organised project, campaign and report |

Detailed history: `docs/history/historique_updates_biocad.txt`.
The technical notes of the previous README (Xyce reduction, ANA methods,
MATLAB workers) are kept in `docs/history/README_v2_FR.md`.
