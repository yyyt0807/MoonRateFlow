///|
test "fork memory rejection occurs before copying payloads" {
  let d = Draft::new()
  ignore(d.actor("rotate"))
  ignore(d.sdf(0, 0, 1, 1, initial=1, capacity=1))
  guard d.freeze().compile() is Scheduled(plan) else { fail("plan") }
  let machine = Machine::new(plan, [[9]])
  let mut called = 0
  assert_true(
    try {
      ignore(
        machine.fork(max_tokens=0, copy_token=x => {
          called += 1
          x
        }),
      )
      false
    } catch {
      BufferBudgetExceeded(1L, 0) => true
      _ => false
    },
  )
  assert_eq(called, 0)
  assert_eq(machine.contents(0), [9])
}

///|
test "atomic malformed output does not commit and mutable token cloning prevents leaked edits" {
  let d = Draft::new()
  ignore(d.actor("rotate"))
  ignore(d.sdf(0, 0, 1, 1, initial=1, capacity=1))
  guard d.freeze().compile() is Scheduled(plan) else { fail("plan") }
  let machine = Machine::new(plan, [[[9]]])
  let handlers : Array[Handler[Array[Int32]]] = [
    (_, inputs) => {
      inputs[0][0][0] = 10
      Ok([[]]) // Declares one output, supplies none.
    },
  ]
  assert_true(
    try {
      ignore(machine.run_atomic(handlers[:], 1, copy_token=row => row.copy()))
      false
    } catch {
      WrongOutputTokens(0, 1, 0) => true
      _ => false
    },
  )
  assert_eq(machine.contents(0), [[9]])
  assert_eq(machine.periods(), 0UL)
  let good : Array[Handler[Array[Int32]]] = [(_, inputs) => Ok(inputs)]
  assert_eq(machine.run_atomic(good[:], 1, copy_token=row => row.copy()), 1)
}

///|
test "fork preserves a partial period and does not replay committed callbacks" {
  let machine = atomic_fixture()
  let handlers : Array[Handler[Int32]] = [(_, _) => Ok([[7]]), (_, _) => Ok([])]
  assert_eq(machine.run(handlers[:], 3), 3)
  assert_eq(machine.periods(), 1UL)
  assert_eq(machine.position(), 1)
  let branch = machine.fork(copy_token=x => x, max_tokens=1)
  assert_eq(branch.periods(), 1UL)
  assert_eq(branch.position(), 1)
  assert_eq(branch.next().unwrap().actor(), 1)
  assert_eq(branch.contents(0), [7])
  assert_eq(branch.run_period(handlers[:]), 1)
  assert_eq(branch.periods(), 2UL)
  assert_eq(machine.periods(), 1UL)
  assert_eq(machine.contents(0), [7])
}
