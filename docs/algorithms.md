# Dataflow compiler contract

## Balance

An actor has a fixed positive number of phases. For an edge from A to B, let P be the number of tokens produced by one whole phase cycle of A and C the number consumed by one cycle of B. A repeating schedule must satisfy P×q[A] = C×q[B]. Both totals must be positive; individual phases may use zero. An isolated actor has q=1.

Propagate reduced positive rationals over weak components. When another route reaches an assigned actor, compare exactly. Normalize each component by the least common multiple of denominators. Setting the root to 1 means the resulting root cycle count is the least common multiple: any integral vector is an integer multiple of that primitive vector. Only then expand to phase firings, checking the caller's budget before a bounded-integer conversion.

## Fixed capacity, dead-end witnesses and readiness

Each channel has one producer and one consumer. A firing consumes all inputs, then writes all outputs; self-loops check the remaining capacity after their reads. An actor's own firings advance its phase in order. If A is enabled, a distinct actor B can only add tokens to an input of A or free space on an output of A. B cannot change A's own phase, consume from A's dedicated input or produce to A's dedicated output. If a feasible completion exists, move any enabled next firing of A in front of the other-actor prefix before the next A. Each swapped firing remains enabled. Therefore a maximal legal prefix with unfinished actors proves no completion at these exact capacities.

A ready ring contains at most one occurrence of each actor. On a blocked check, remember one obstructing channel; until that channel changes the actor cannot become ready. Other updates need no full readiness scan. Replay does not use the worklist, so the order and a stalled prefix can be validated independently. The wait report follows one selected obstruction per actor and is not a list of all possible repairs.

## Capacity and delays

A channel needs at least max(initial, max consumption per phase, max production per phase). A witnessed peak also bounds a known feasible capacity. Coordinate tightening uses monotonic binary searches; when completed, no one coordinate can be reduced keeping all others fixed. Different tightening orders can produce different local minima.

For exact total capacity, start at all analytic lower bounds and consider vectors in ascending total. If a vector stalls, replay that same legal prefix under any feasible dominating vector. The commutation argument guarantees the prefix can be followed. At the same marking, at least one unfinished actor must be enabled; its selected obstruction cannot be a missing token. One of the selected space requirements must therefore be met. Branch only on those minimal coordinate increases, discarding vectors outside the budget and deduplicating them. The first success is optimal; an empty frontier proves impossibility; hitting the state limit leaves the result unknown. Upper caps are always the graph's declared caps.

For a supplied phase-valid order, subtract each read and add each write to a signed prefix sum. Initial tokens must be at least the opposite of the lowest read-prefix sum and at most capacity minus the highest committed sum. Changing the initial marking is an application decision because it changes the sequence of token values.

## Dependencies and runtime

For each non-self edge, a consumer's last required token identifies one preceding producer batch. A producer whose cumulative writes exceed the initial free space depends on the consumer batch that released the last needed slot. Actor-local order supplies the remaining edges. Cumulative positions are monotone; each cursor advances through its batch history at most once. Any topological order preserves the same channel bounds and each actor's local order; the library still replays externally supplied orders. Event layers describe dependencies, not worker scheduling or simultaneous access to shared FIFO objects.

The runtime uses the plan's witnessed peaks as ring lengths. It copies input arrays, calls a handler, checks all output sizes and then commits consumes and produces. The engine does not roll back mutations to token objects, handler-owned state or any external side effects. Use a single owner. Before moving a checkpoint across processes, separately save the application state that its handlers depend on.

## Cost model

Let A and E be actor and channel counts, R the number of rate entries, F the number of expanded firings, Δ the maximum number of incident channel references, and I the sum of incident channels over all F firings (a loop counts twice).

- Balance visits O(A+E+R) graph entries, plus exact rational arithmetic whose cost depends on the bit lengths of intermediate values. Component sorting adds up to O(A log A). It rejects oversized F before allocating the plan.
- Compile checks up to A+F+I candidates; each check inspects at most Δ ports, giving worst-case O((A+F+I)Δ+E) time. Replay without ready scans costs O(A+E+F+I). Both store O(A+E+F) working entries, excluding the graph and balance integers.
- Coordinate tightening runs a bounded number of feasibility probes. Exact total search can be exponential; state count and the capacity-vector storage product are bounded. One popped state may branch for each unfinished actor. Frontier overhead per accepted branch is O(E+log Q) for Q frontier nodes.
- Event provenance, wave grouping and critical path are linear in expanded firings plus materialized incidences; before allocating, an incidence limit is enforced.
- Each firing touches only its ports and tokens. FIFO storage is the sum of witnessed peaks. Profiling does not scan unrelated channels at every step.
