///|
fn main raise {
  let draft = @flow.Draft::new()
  for name in ["accelerometer", "temperature", "fusion"] {
    ignore(draft.actor(name))
  }
  ignore(draft.sdf(0, 2, 1, 1, capacity=1))
  ignore(draft.sdf(1, 2, 1, 1, capacity=1))
  let graph = draft.freeze()
  let plan = graph.verify([0, 1, 2]).pin_peaks()
  let dag = plan.event_dag()
  let costs = [3, 2, 4]
  let serial = dag.schedule_timed(costs[:], 1)
  let timed = dag.schedule_timed(costs[:], 2)
  assert_eq(serial.makespan(), 9L)
  assert_eq(timed.makespan(), 7L)
  assert_eq(timed.lower_bound(), 7L)
  assert_true(timed.proven_optimal()) // Only within this fixed dependency DAG.
  assert_true(timed.meets_deadline(7L))
  assert_false(timed.meets_deadline(6L))
  ignore(dag.verify_timing(costs[:], 2, timed.events()[:]))
  let sequential = timed.execution_plan()
  let machine : @flow.Machine[Int32] = @flow.Machine::new(sequential, [[], []])
  let handlers : Array[@flow.Handler[Int32]] = [
    (_, _) => Ok([[20]]),
    (_, _) => Ok([[5]]),
    (_, inputs) => {
      if inputs[0][0] + inputs[1][0] == 25 {
        Ok([])
      } else {
        Err("fusion mismatch")
      }
    },
  ]
  assert_eq(
    machine.run_atomic(handlers[:], 3, copy_token=x => x, max_tokens=2),
    3,
  )
  assert_eq(machine.periods(), 1UL)
  println(
    "Two workers: model makespan 7; one worker: 9. Both preserve FIFO and actor-order dependencies.",
  )
  println(
    "The verified timing is a host scheduling artifact; the portable Machine remains single-owner.",
  )
}
