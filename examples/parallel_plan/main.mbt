///|
fn main raise {
  let d = @flow.Draft::new()
  let x = d.actor("parse")
  let y = d.actor("project")
  let z = d.actor("merge")
  let out = d.actor("index")
  ignore(d.sdf(x, z, 1, 1, capacity=1))
  ignore(d.sdf(y, z, 1, 1, capacity=1))
  ignore(d.sdf(z, out, 1, 1, capacity=1))
  let p = d.freeze().verify([x, y, z, out])
  let events = p.event_dag()
  assert_eq(events.waves(), [[0, 1], [2], [3]])
  let critical = events.critical([2, 6, 4, 8])
  assert_eq(critical.cost, 18L)
  assert_eq(critical.events, [1, 2, 3])
  let alternate = events.reorder([1, 0, 2, 3])
  assert_eq(alternate.peaks(), [1, 1, 1])
  guard events.fit_deadline([2, 6, 4, 8], 18L, 4) is @flow.Meets(timed, true) else {
    abort("two workers suffice, one cannot")
  }
  assert_eq(timed.worker_count(), 2)
  assert_eq(timed.slack(18L), [4L, 0L, 0L, 0L])
  let live : @flow.Machine[Int32] = @flow.Machine::new(p, [[], [], []])
  let result = []
  let handlers : Array[@flow.Handler[Int32]] = [
    (_, _) => Ok([[8]]),
    (_, _) => Ok([[3]]),
    (_, xs) => Ok([[xs[0][0] - xs[1][0]]]),
    (_, xs) => {
      result.push(xs[0][0])
      Ok([])
    },
  ]
  assert_eq(live.run(handlers[:], 1), 1)
  let pending = live.checkpoint().steps_to_resume(alternate, max_tokens=3)
  assert_eq(pending, 1)
  assert_eq(live.run(handlers[:], pending), 1)
  let migrated = live.checkpoint().resume_on(alternate, max_tokens=3)
  assert_eq(migrated.run_period(handlers[:]), 2)
  assert_eq(result, [5])
  assert_eq(migrated.periods(), 1UL)
  let batch = @flow.Draft::new()
  for i in 0..<5 {
    ignore(batch.actor(i.to_string()))
  }
  let dag = batch.freeze().verify([0, 1, 2, 3, 4]).event_dag()
  guard dag.search_deadline([3, 3, 2, 2, 2], 6L, 2) is @flow.Feasible(split, _) else {
    abort("expected a feasible 3+3 and 2+2+2 split")
  }
  assert_eq(split.makespan(), 6L)
  println(
    "Safe switch after one more firing, output 5. Five independent tasks finish in 6.",
  )
  println("parallel plan: two first-wave actors, weighted critical cost 18")
}
