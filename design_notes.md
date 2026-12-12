# Design and Verification Notes

## State

- `rr_ptr`: 2-bit round-robin pointer.
- `deficit[0:N-1]`: per-requester deficit counters.
- Next-state registers hold the combinationally calculated pointer, deficits, grant, and busy status.

## Packet-size mapping

The packed `packet_size` bus is unpacked into `pkt_sz[g]` using a variable part-select:

```verilog
packet_size[(g*PKT_WIDTH) +: PKT_WIDTH]
```

Thus requester 0 is in the least-significant `PKT_WIDTH` bits, requester 1 is in the next field, and so on.

## Next-state sequence

The combinational block initializes outputs and next-state values, replenishes all deficits when `rr_ptr == 0`, evaluates the current requester, and advances the pointer. The sequential block updates state on the rising clock edge and asynchronously clears state when `resetn` is asserted low.

## Reference-model checks

The testbench maintains its own pointer and deficit array. After each rising edge (with a one-time-unit delay for nonblocking assignments), it compares expected and actual grant, busy, pointer, and deficit values. It additionally checks that grants are one-hot-or-zero, are not issued to inactive requesters, and agree with `busy`.

## Important implementation detail

In this implementation, the pointer advances once per clock cycle, and quantum is added to all queues whenever the pointer is at requester 0. This is the specific round progression implemented by the appendix RTL; it should not be confused with a different DRR microarchitecture that may hold a requester until its queue is empty or its head packet cannot be served.
