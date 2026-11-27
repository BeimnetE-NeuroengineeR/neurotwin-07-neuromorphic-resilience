import os
import re
import subprocess
import pandas as pd
import matplotlib.pyplot as plt


def parse_line(line: str) -> dict:
    match = re.search(
        r"Fault_Rate=([0-9.]+)\s+Baseline_Resilience=([0-9.]+)\s+Recovered_Resilience=([0-9.]+)\s+Recovery_Gain=([+-]?[0-9.]+)",
        line,
    )
    if not match:
        raise ValueError(f"Could not parse resilience summary line: {line}")
    return {
        "Fault_Rate": float(match.group(1)),
        "Baseline_Resilience": float(match.group(2)),
        "Recovered_Resilience": float(match.group(3)),
        "Recovery_Gain": float(match.group(4)),
    }


def main():
    print("Running Project 7: Julia Neuromorphic Resilience Fault Sweep...")
    repo_root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    jl_src = os.path.join(repo_root, "src/neuromorphic_resilience.jl")
    results_dir = os.path.join(repo_root, "results")
    figures_dir = os.path.join(repo_root, "figures")
    os.makedirs(results_dir, exist_ok=True)
    os.makedirs(figures_dir, exist_ok=True)

    fault_rates = [0.00, 0.15, 0.30, 0.50, 0.70]
    rows = []

    for fr in fault_rates:
        proc = subprocess.run(
            ["julia", jl_src, f"{fr:.2f}", "320", "0.01"],
            capture_output=True,
            text=True,
            check=True,
        )
        rows.append(parse_line(proc.stdout.strip()))

    df = pd.DataFrame(rows)
    sweep_csv = os.path.join(results_dir, "fault_sweep.csv")
    df.to_csv(sweep_csv, index=False)

    traj_csv = os.path.join(results_dir, "trajectory_fault0.30.csv")
    subprocess.run(
        ["julia", jl_src, "0.30", "320", "0.01", traj_csv],
        capture_output=True,
        text=True,
        check=True,
    )

    fig, axes = plt.subplots(1, 2, figsize=(12, 4.8), dpi=300)

    ax0 = axes[0]
    ax0.plot(df["Fault_Rate"], df["Baseline_Resilience"], marker="o", lw=1.8, label="Baseline Network")
    ax0.plot(df["Fault_Rate"], df["Recovered_Resilience"], marker="s", lw=1.8, linestyle="--", label="Recovered Network")
    ax0.set_title("Network Resilience Across Fault Rates")
    ax0.set_xlabel("Fault Rate")
    ax0.set_ylabel("Resilience Index")
    ax0.set_ylim(-0.05, 1.05)
    ax0.legend(loc="best")
    ax0.grid(True, linestyle=":", alpha=0.5)

    ax1 = axes[1]
    ax1.bar(df["Fault_Rate"].astype(str), df["Recovery_Gain"], width=0.5)
    ax1.axhline(0.0, lw=1.0, color="black")
    ax1.set_title("Recovery Gain Across Fault Rates")
    ax1.set_xlabel("Fault Rate")
    ax1.set_ylabel("Recovery Gain (Recovered - Baseline)")
    ax1.grid(True, axis="y", linestyle=":", alpha=0.5)

    plt.tight_layout()
    out_png = os.path.join(figures_dir, "main_result.png")
    plt.savefig(out_png)

    print("\nNeuromorphic Resilience Sweep Results:")
    print(df.to_string(index=False))
    print("\nSaved sweep to results/fault_sweep.csv and plot to figures/main_result.png!")


if __name__ == "__main__":
    main()
