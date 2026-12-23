///|
fn main raise {
  let draft = @flow.Draft::new()
  ignore(draft.actor("sample"))
  ignore(draft.actor("consume"))
  ignore(draft.sdf(0, 1, 1, 1, capacity=1))
  guard draft.freeze().compile() is @flow.Scheduled(plan) else {
    abort("plan required")
  }
  let machine : @flow.Machine[Int32] = @flow.Machine::new(plan, [[]])
  let rejected : Array[@flow.Handler[Int32]] = [
    (_, _) => Ok([[42]]),
    (_, _) => Err("validation failed"),
  ]
  let failed = try {
    ignore(machine.run_atomic(rejected[:], 2, copy_token=x => x))
    false
  } catch {
    _ => true
  }
  assert_true(failed)
  assert_eq(machine.position(), 0)
  assert_eq(machine.contents(0), [])
  let accepted : Array[@flow.Handler[Int32]] = [
    (_, _) => Ok([[42]]),
    (_, _) => Ok([]),
  ]
  assert_eq(machine.run_atomic(accepted[:], 2, copy_token=x => x), 2)
  assert_eq(machine.periods(), 1UL)
  println(
    "A failed batch leaves queues and cursor unchanged; a successful retry commits one complete period.",
  )
}
