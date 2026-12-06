"""Run from repo root; compare identical circuits with default 8 ranks / KLU 1."""
import csv
import json
import pathlib
import re
import subprocess

root = pathlib.Path(__file__).resolve().parents[2]
out = root / 'simulation' / 'validation' / 'xyce_klu_2026-12-06'
results = []
for repeat in range(2):
    for mode in ('default', 'klu'):
        launch = ['mpirun', '--use-hwthread-cpus', '-n', '8'] if mode == 'default' else []
        cmd = ['wsl', '--cd', str(root), *launch,
               '/usr/local/xyce_mpi/bin/Xyce', f'simulation/validation/xyce_klu_2026-12-06/{mode}.cir']
        run = subprocess.run(cmd, capture_output=True, text=True, check=True)
        (out / f'{mode}_{repeat+1}.log').write_text(run.stdout + run.stderr)
        if re.search(r'unknown (option|parameter)|unrecognized|not supported', run.stdout+run.stderr, re.I):
            raise RuntimeError('Inspect solver log: unsupported option')
        seconds = float(re.search(r'Total Elapsed Run Time:\s+([\d.]+)', run.stdout)[1])
        results.append(dict(mode=mode, repeat=repeat+1, xyce_seconds=seconds))

def read(name):
    with (out / f'{name}.cir.FD.csv').open() as f:
        return [list(map(float, r)) for r in list(csv.reader(f))[1:] if len(r)>4]

a, b = read('default'), read('klu')
assert len(a)==len(b)==73
assert all(x[0]==y[0] for x,y in zip(a,b))
db=max(abs(x[2]-y[2]) for x,y in zip(a,b))
phase=max(abs(x[3]-y[3]) for x,y in zip(a,b))
assert db<1e-5 and phase<1e-5, (db,phase)
summary=dict(runs=results, max_difference_db=db, max_difference_phase_deg=phase)
(out/'benchmark.json').write_text(json.dumps(summary,indent=2))
print(json.dumps(summary,indent=2))
