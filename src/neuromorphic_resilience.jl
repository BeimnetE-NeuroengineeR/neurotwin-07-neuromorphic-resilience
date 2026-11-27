using Printf

struct StepTrace
    step::Int
    time_s::Float64
    base_rate::Float64
    rec_rate::Float64
    base_resilience::Float64
    rec_resilience::Float64
end

function build_recurrent_weights(n::Int)
    W = zeros(Float64, n, n)
    for i in 1:n
        for j in 1:n
            if i != j
                diff = abs(i - j)
                if diff <= 4
                    W[i, j] = 0.22 * exp(-0.25 * diff)
                elseif diff >= 12
                    W[i, j] = -0.06 * cos(0.3 * (i + j))
                end
            end
        end
    end
    return W
end

function simulate_resilience(
    fault_rate::Float64,
    num_steps::Int,
    dt::Float64;
    record::Bool=false
)
    steps = max(50, num_steps)
    n = 32
    tau_m = 0.025
    v_th = 1.00
    target_rate = 0.28

    W_base = build_recurrent_weights(n)
    W_rec = copy(W_base)

    # Deterministic fault mask across neurons/synapses proportional to fault_rate
    active_mask = trues(n)
    n_faulted = clamp(round(Int, fault_rate * n), 0, n - 1)
    for k in 1:n_faulted
        idx = mod1(k * 7, n)
        active_mask[idx] = false
        W_rec[idx, :] .*= 0.15
        W_rec[:, idx] .*= 0.15
    end

    # Reference clean firing rate trajectory
    ref_v = [0.25 * sin(0.4 * i) for i in 1:n]
    ref_rates = Float64[]
    sizehint!(ref_rates, steps)
    for t in 0:(steps - 1)
        time_s = t * dt
        ext_drive = 0.42 .+ 0.14 .* sin.(2.0 * pi * 3.0 * time_s .+ 0.2 .* (1:n))
        spikes = zeros(Float64, n)
        for i in 1:n
            rec_in = sum(W_base[i, j] * 0.25 for j in 1:n if i != j)
            dv = (-ref_v[i] + rec_in + ext_drive[i]) / tau_m
            ref_v[i] += dv * dt
            if ref_v[i] >= v_th
                spikes[i] = 1.0
                ref_v[i] = 0.0
            end
        end
        push!(ref_rates, sum(spikes) / n)
    end
    mean_ref_rate = sum(ref_rates) / steps

    v_base = [0.25 * sin(0.4 * i) for i in 1:n]
    v_rec = [0.25 * sin(0.4 * i) for i in 1:n]
    homeo_gain = ones(Float64, n)

    traces = StepTrace[]
    if record
        sizehint!(traces, steps)
    end

    sum_base_res = 0.0
    sum_rec_res = 0.0

    for t in 0:(steps - 1)
        time_s = t * dt
        ext_drive = 0.42 .+ 0.14 .* sin.(2.0 * pi * 3.0 * time_s .+ 0.2 .* (1:n))

        sp_base = zeros(Float64, n)
        sp_rec = zeros(Float64, n)

        for i in 1:n
            rec_b = active_mask[i] ? sum(W_base[i, j] * (active_mask[j] ? 0.25 : 0.0) for j in 1:n if i != j) : 0.0
            in_b = active_mask[i] ? (rec_b + ext_drive[i]) : 0.0
            dv_b = (-v_base[i] + in_b) / tau_m
            v_base[i] += dv_b * dt
            if active_mask[i] && v_base[i] >= v_th
                sp_base[i] = 1.0
                v_base[i] = 0.0
            end

            rec_r = sum(W_rec[i, j] * 0.28 for j in 1:n if i != j)
            in_r = homeo_gain[i] * (rec_r + ext_drive[i] + (active_mask[i] ? 0.0 : 0.35))
            dv_r = (-v_rec[i] + in_r) / tau_m
            v_rec[i] += dv_r * dt
            if v_rec[i] >= v_th
                sp_rec[i] = 1.0
                v_rec[i] = 0.0
            end
        end

        # Homeostatic & synaptic compensation update
        rate_r = sum(sp_rec) / n
        err = target_rate - rate_r
        for i in 1:n
            homeo_gain[i] = clamp(homeo_gain[i] + 0.035 * err * dt * 20.0, 0.60, 1.85)
            if !active_mask[i]
                for j in 1:n
                    if i != j && active_mask[j]
                        W_rec[j, i] = clamp(W_rec[j, i] + 0.015 * abs(err), -0.40, 0.55)
                    end
                end
            end
        end

        rate_b = sum(sp_base) / n
        denom = max(mean_ref_rate, 1e-4)
        res_b = clamp(1.0 - abs(rate_b - mean_ref_rate) / denom, 0.0, 1.0)
        res_r = clamp(1.0 - abs(rate_r - mean_ref_rate) / denom, 0.0, 1.0)

        sum_base_res += res_b
        sum_rec_res += res_r

        if record
            push!(traces, StepTrace(t, time_s, rate_b, rate_r, res_b, res_r))
        end
    end

    base_res = sum_base_res / steps
    rec_res = sum_rec_res / steps
    gain = rec_res - base_res

    return (
        base_resilience = base_res,
        recovered_resilience = rec_res,
        recovery_gain = gain,
        traces = traces
    )
end

function write_traces_csv(traces::Vector{StepTrace}, out_csv::String)
    mkpath(dirname(abspath(out_csv)))
    open(out_csv, "w") do io
        println(io, "Step,Time_s,Base_Rate,Recovered_Rate,Base_Resilience,Recovered_Resilience")
        for tr in traces
            @printf(
                io,
                "%d,%.5f,%.6f,%.6f,%.6f,%.6f\n",
                tr.step,
                tr.time_s,
                tr.base_rate,
                tr.rec_rate,
                tr.base_resilience,
                tr.rec_resilience
            )
        end
    end
end

function main()
    fault_rate = length(ARGS) >= 1 ? clamp(parse(Float64, ARGS[1]), 0.0, 0.90) : 0.25
    num_steps = length(ARGS) >= 2 ? parse(Int, ARGS[2]) : 320
    dt = length(ARGS) >= 3 ? parse(Float64, ARGS[3]) : 0.01
    out_csv = length(ARGS) >= 4 ? ARGS[4] : ""

    sim = simulate_resilience(fault_rate, num_steps, dt; record=!isempty(out_csv))

    @printf(
        "Fault_Rate=%.3f Baseline_Resilience=%.4f Recovered_Resilience=%.4f Recovery_Gain=%+.4f\n",
        fault_rate,
        sim.base_resilience,
        sim.recovered_resilience,
        sim.recovery_gain
    )

    if !isempty(out_csv)
        write_traces_csv(sim.traces, out_csv)
    end
end

main()
