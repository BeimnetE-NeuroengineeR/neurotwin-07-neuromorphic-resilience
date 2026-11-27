import csv
import math
import os
import re
import subprocess


def test_neuromorphic_resilience_gate():
    print("Running Project 7 Sanity Check: Julia Neuromorphic Resilience...")
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    jl_src = os.path.join(repo_root, "src/neuromorphic_resilience.jl")
    out_csv = os.path.join(repo_root, "results/gate_resilience.csv")
    os.makedirs(os.path.dirname(out_csv), exist_ok=True)

    assert os.path.isfile(jl_src), f"Missing Julia source at {jl_src}"

    proc = subprocess.run(
        ["julia", jl_src, "0.25", "300", "0.01", out_csv],
        capture_output=True,
        text=True,
        check=True,
    )
    line = proc.stdout.strip()
    print(line)

    match = re.search(
        r"Fault_Rate=([0-9.]+)\s+Baseline_Resilience=([0-9.]+)\s+Recovered_Resilience=([0-9.]+)\s+Recovery_Gain=([+-]?[0-9.]+)",
        line,
    )
    assert match is not None, f"Could not parse resilience line: {line}"

    base_res = float(match.group(2))
    rec_res = float(match.group(3))
    gain = float(match.group(4))

    assert 0.0 <= base_res <= 1.0, f"Baseline_Resilience out of bounds: {base_res}"
    assert 0.0 <= rec_res <= 1.0, f"Recovered_Resilience out of bounds: {rec_res}"
    assert math.isfinite(gain) and abs(gain - (rec_res - base_res)) < 1e-3, "Recovery_Gain mismatch"

    assert os.path.isfile(out_csv), "Resilience trace CSV was not created"
    with open(out_csv, newline="") as f:
        rows = list(csv.DictReader(f))

    assert len(rows) == 300, f"Expected 300 trace rows, got {len(rows)}"
    for r in rows:
        br = float(r["Base_Rate"])
        rr = float(r["Recovered_Rate"])
        bres = float(r["Base_Resilience"])
        rres = float(r["Recovered_Resilience"])
        assert math.isfinite(br) and math.isfinite(rr)
        assert 0.0 <= bres <= 1.0 and 0.0 <= rres <= 1.0

    os.remove(out_csv)
    print("Neuromorphic resilience gate passed! All 300 trace steps valid.")


if __name__ == "__main__":
    test_neuromorphic_resilience_gate()
