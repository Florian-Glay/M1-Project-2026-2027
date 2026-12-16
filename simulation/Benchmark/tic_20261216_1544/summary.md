# TiC chip benchmark: FEM against SPICE

25 frequencies (100 Hz to 10 GHz). SPICE = P1 RC circuit solved by Xyce (KLU, 8 MPI processes).

| Config | Level | Nodes | FEM P1 DOF | FEM P2 DOF | Meshing (s) | FEM P1 (s) | FEM P2 (s) | SPICE generation (s) | Xyce (s) | SPICE vs FEM P1 (%) |
|---|---|---|---|---|---|---|---|---|---|---|
| 2pt | 7 | 3337 | 3337 | 25267 | 2.1 | 5.8 | 13.3 | 0.5 | 7.0 | 2.3e-07 |
| 2pt | 6 | 5773 | 5773 | 44249 | 1.9 | 6.4 | 18.8 | 0.8 | 22.2 | 2.3e-07 |
| 2pt | 5 | 10800 | 10800 | 83809 | 2.0 | 8.6 | 35.0 | 1.4 | 100.2 | 3.8e-07 |
| 2pt | 4 | 15859 | 15859 | 123258 | 2.3 | 10.8 | 41.6 | 2.0 | 199.0 | 3e-07 |
| 4pt | 6 | 5638 | 5638 | 43192 | 0.0 | 6.3 | 16.7 | 0.8 | 23.5 | 5.8e-06 |
| 4pt | 5 | 10126 | 10126 | 78436 | 0.0 | 8.0 | 28.9 | 1.3 | 72.2 | 2.1e-05 |
| 4pt | 4 | 16567 | 16567 | 128957 | 0.1 | 10.8 | 46.4 | 2.1 | 229.3 | 0.00013 |

## Scaling t = a N^p (N = mesh nodes)

| Config | Stage | p | Points | Largest time (s) |
|---|---|---|---|---|
| 2pt | t_mesh | 0.03 | 4 | 2.3 |
| 2pt | t_fem_p1 | 0.40 | 4 | 10.8 |
| 2pt | t_fem_p2 | 0.77 | 4 | 41.6 |
| 2pt | t_spice_generation | 0.87 | 4 | 2.0 |
| 2pt | t_xyce | 2.19 | 4 | 199.0 |
| 4pt | t_mesh | NaN | 1 | 0.1 |
| 4pt | t_fem_p1 | 0.49 | 3 | 10.8 |
| 4pt | t_fem_p2 | 0.94 | 3 | 46.4 |
| 4pt | t_spice_generation | 0.89 | 3 | 2.1 |
| 4pt | t_xyce | 2.11 | 3 | 229.3 |

## Slowest lines (profiler)

| Config | Level | Function | Line | Time (s) | Share (%) | Code |
|---|---|---|---|---|---|---|
| 4pt | 4 | run_tic_crosscheck | 115 | 238.1 | 73.0 | `faces, freqs, 0.025, fourPoint);` |
| 4pt | 4 | run_tic_crosscheck>runSpice | 310 | 229.3 | 70.3 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 2pt | 4 | run_tic_crosscheck | 115 | 205.7 | 72.7 | `faces, freqs, 0.025, fourPoint);` |
| 2pt | 4 | run_tic_crosscheck>runSpice | 310 | 199.0 | 70.3 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 2pt | 5 | run_tic_crosscheck | 115 | 104.5 | 62.4 | `faces, freqs, 0.025, fourPoint);` |
| 2pt | 5 | run_tic_crosscheck>runSpice | 310 | 100.2 | 59.9 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 4pt | 5 | run_tic_crosscheck | 115 | 76.4 | 59.3 | `faces, freqs, 0.025, fourPoint);` |
| 4pt | 5 | run_tic_crosscheck>runSpice | 310 | 72.2 | 56.1 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 4pt | 4 | run_tic_crosscheck>runFem | 225 | 57.1 | 17.5 | `study.run();` |
| 2pt | 4 | run_tic_crosscheck>runFem | 225 | 52.4 | 18.5 | `study.run();` |
| 2pt | 5 | run_tic_crosscheck>runFem | 225 | 43.6 | 26.0 | `study.run();` |
| 4pt | 5 | run_tic_crosscheck>runFem | 225 | 36.9 | 28.6 | `study.run();` |
| 4pt | 6 | run_tic_crosscheck | 115 | 27.2 | 46.1 | `faces, freqs, 0.025, fourPoint);` |
| 2pt | 6 | run_tic_crosscheck | 115 | 25.7 | 42.3 | `faces, freqs, 0.025, fourPoint);` |
| 2pt | 6 | run_tic_crosscheck>runFem | 225 | 25.3 | 41.6 | `study.run();` |
| 4pt | 6 | run_tic_crosscheck>runSpice | 310 | 23.5 | 39.9 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 4pt | 6 | run_tic_crosscheck>runFem | 225 | 23.1 | 39.2 | `study.run();` |
| 2pt | 6 | run_tic_crosscheck>runSpice | 310 | 22.2 | 36.6 | `status = system(sprintf('wsl mpirun --use-hwthread-cpus -n 8 /usr/local/xyce_mpi/bin/Xyce "%s"', strtrim(lin)));` |
| 2pt | 7 | run_tic_crosscheck>runFem | 225 | 19.1 | 50.3 | `study.run();` |
| 2pt | 7 | run_tic_crosscheck | 115 | 10.4 | 27.2 | `faces, freqs, 0.025, fourPoint);` |
