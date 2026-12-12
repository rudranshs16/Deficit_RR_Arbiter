# Deficit Round Robin (DRR) Traffic Arbiter

A parameterized Verilog RTL implementation of a Deficit Round Robin traffic arbiter for four requesters, accompanied by a self-checking testbench and reference model.

## Features

- Parameterized requester count, quantum, packet width, and deficit-counter width.
- Per-requester deficit counters with carry-over credits.
- Round-robin requester pointer (`R0 → R1 → R2 → R3 → R0`).
- Packet-size-aware grant decision and deficit subtraction.
- One-hot grant output and `busy` status.
- Active-low asynchronous reset.
- Debug outputs for deficits, round-robin pointer, and unpacked packet sizes.
- Testbench reference model compares grant, busy, pointer, and all four deficit counters.

## Default configuration

| Parameter | Default | Meaning |
|---|---:|---|
| `N` | 4 | Number of requesters |
| `QUANTUM` | 64 | Credits added at the beginning of each round |
| `PKT_WIDTH` | 8 | Packet-size field width per requester |
| `DEF_WIDTH` | 12 | Deficit-counter width |

## Interface

| Signal | Direction | Description |
|---|---|---|
| `clk` | Input | System clock |
| `resetn` | Input | Active-low asynchronous reset |
| `req[N-1:0]` | Input | Request vector |
| `packet_size[N*PKT_WIDTH-1:0]` | Input | Packed packet sizes; requester 0 occupies the least-significant field |
| `grant[N-1:0]` | Output | One-hot grant, or zero when no grant is issued |
| `busy` | Output | High when a grant is issued |
| `deficit0..deficit3` | Output | Debug visibility of deficit counters |
| `rr_debug` | Output | Debug visibility of round-robin pointer |
| `pkt0_debug..pkt3_debug` | Output | Debug visibility of unpacked packet sizes |

Packet-size packing is `{R3, R2, R1, R0}`. For example, the testbench initializes packet sizes as `{8'd50, 8'd20, 8'd100, 8'd30}`.

## Arbitration behavior in this RTL

1. When the round-robin pointer is at requester 0, the design adds `QUANTUM` to every deficit counter, regardless of the request vector.
2. The current requester is evaluated. If its request is active and its packet size is nonzero and no greater than its updated deficit, it receives a grant and the packet size is subtracted.
3. If the request is inactive, the packet size is zero, or the deficit is insufficient, no grant is issued for that cycle.
4. The round-robin pointer advances to the next requester and wraps after requester 3.
5. Deficits are retained when a requester is inactive or skipped; they are not cleared merely because `req[i]` is low.

This documents the behavior implemented in the supplied RTL, including its chosen rule that quantum is replenished for all requesters at the start of each round even when they are idle.

## Repository layout

```text
rtl/drr_arbiter.v       # Synthesizable arbiter RTL
tb/tb_drr_arbiter.v    # Self-checking testbench and reference model
docs/design_notes.md   # Design and verification notes
```

## Run the simulation

### ModelSim (GUI Transcript)

From the repository root, run:

```tcl
vlib work
vlog rtl/drr_arbiter.vtb/tb_drr_arbiter.v
vsim work.tb_drr_arbiter
run -all
```

The testbench writes a `drr.vcd` waveform dump. The testbench prints a final summary indicating whether the reference model matched the DUT throughout the run.

### Icarus Verilog (optional)

```bash
iverilog -g2012 -o drr_sim rtl/drr_arbiter.vtb/tb_drr_arbiter.v
vvp drr_sim
```

## Verification scenarios included

The testbench includes reset checks, all-requester traffic, a large packet that needs accumulated quantum, no-requester/idle accumulation, requests arriving after idle, individual requester traffic, alternating request patterns, packet sizes equal to quantum and quantum plus one, small packets, zero-size packets, request appearance/disappearance, and asynchronous reset during operation. It checks the DUT against a cycle-by-cycle reference model and also checks one-hot grants and grant/request consistency.

> The source code in this repository was transcribed from the project's appendix. Run the simulation in your own simulator to confirm the result in your environment; no new simulation result is claimed by this repository preparation.
