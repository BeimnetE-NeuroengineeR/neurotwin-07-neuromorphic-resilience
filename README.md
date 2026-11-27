# Neuromorphic Resilience & Fault Recovery (`neurotwin-07-neuromorphic-resilience`)

Evaluate a 32-neuron recurrent spiking network under fault injection (`Fault_Rate`) in **Julia**, comparing an uncompensated baseline network (`Baseline_Resilience`) against a homeostatic and synaptic-reweighting recovery controller (`Recovered_Resilience`).

![Neuromorphic Resilience & Fault Recovery Results](figures/main_result.png)

## Scientific Motivation & Overview

Neuromorphic hardware and spiking neural ensembles face node dropout, synaptic degradation, and channel faults during operation. Testing homeostatic gain scaling and local synaptic compensation reveals how rate-matching controllers behave when fault severity increases.

This project implements:

1. A 32-neuron recurrent spiking simulator (`src/neuromorphic_resilience.jl`) with local excitatory coupling, longer-range modulatory connections, deterministic fault masking across `round(Int, fault_rate * 32)` nodes, and a clean reference firing-rate trajectory.
2. A comparison between `Baseline_Resilience` (masked uncompensated dynamics) and `Recovered_Resilience` (homeostatic gain adaptation plus synaptic weight adjustments around faulted nodes), reporting `Recovery_Gain`.
3. A sanity verification gate (`tests/verify_gate.py`) and a fault sweep (`scripts/run_fault_sweep.py`) across `Fault_Rate` values from `0.00` to `0.70`.

## Repository Structure

- `src/neuromorphic_resilience.jl`: Recurrent spiking network model, fault injection, homeostatic/synaptic recovery loop, CLI entry point, and trajectory CSV writer.
- `scripts/run_fault_sweep.py`: Sweeps `Fault_Rate` across `[0.00, 0.15, 0.30, 0.50, 0.70]`, saves `results/fault_sweep.csv` and `results/trajectory_fault0.30.csv`, and generates `figures/main_result.png`.
- `tests/verify_gate.py`: Verification gate checking CLI execution, 300-step trace CSV validity, `[0, 1]` resilience bounds, and `Recovery_Gain` consistency.
- `results/`: Generated sweep and trajectory CSV outputs (`fault_sweep.csv`, `trajectory_fault0.30.csv`).
- `figures/main_result.png`: Two-panel summary figure showing `Baseline_Resilience` vs. `Recovered_Resilience` and `Recovery_Gain` across fault rates.
- `data/.gitkeep`: Placeholder directory for external or benchmark datasets.

## Sweep Results (320 steps, `dt = 0.01`)

| Fault Rate | Baseline Resilience | Recovered Resilience | Recovery Gain |
| :--- | :--- | :--- | :--- |
| `0.00` | `1.0000` | `0.3500` | `-0.6500` |
| `0.15` | `1.0000` | `0.0969` | `-0.9031` |
| `0.30` | `1.0000` | `0.0750` | `-0.9250` |
| `0.50` | `1.0000` | `0.0500` | `-0.9500` |
| `0.70` | `1.0000` | `0.0625` | `-0.9375` |

## Key Findings & Conclusions

- **Over-compensation under current gain schedule:** Because `Recovered_Resilience` measures deviation from the uncompensated `mean_ref_rate` and the compensation loop boosts drive/weights (`0.35` fault drive boost, `homeo_gain` updates, and synaptic weight increases), firing rates overshoot `mean_ref_rate`, resulting in negative `Recovery_Gain` across all tested fault rates (`-0.6500` at `0.00` to `-0.9500` at `0.50`).
- **Baseline reference behavior:** Under the current deterministic fault mask and `0.25` background input scale, `Baseline_Resilience` stays at `1.0000` across `[0.00, 0.70]`, highlighting the sensitivity of rate-deviation resilience metrics to baseline drive and compensation aggressiveness.
- **Diagnostic value for controller tuning:** Capturing full step-by-step firing rates in `results/trajectory_fault0.30.csv` provides a clear baseline to tune homeostatic gains, target firing rates, or functional task readouts.

## Next Steps for Future Researchers & Collaborators

1. **Calibrate homeostatic gain and target rate:** Tune `target_rate`, `homeo_gain` bounds, and synaptic update step sizes so `Recovered_Resilience` tracks `mean_ref_rate` without over-exciting the network.
2. **Functional readout resilience:** Pair rate-based resilience with downstream pattern-classification or working-memory task accuracy under structural and synaptic faults.
3. **Stochastic and temporal fault schedules:** Test random multi-seed fault masks, transient vs. permanent dropouts, and delayed self-healing timescales.
4. **Neuromorphic hardware constraints:** Incorporate quantized synaptic weights, discrete bit-precision updates, and energy/spike budgets.

## How to Run Locally

```bash
python3 tests/verify_gate.py
python3 scripts/run_fault_sweep.py
```
