///|
fn atomic_fixture() -> Machine[Int32] raise {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  guard d.freeze().compile() is Scheduled(plan) else { fail("plan required") }
  Machine::new(plan, [[]])
}

///|
test "atomic batch failure preserves queues position and periods" {
  let machine = atomic_fixture()
  let handlers : Array[Handler[Int32]] = [
    (_, _) => Ok([[7]]),
    (_, _) => Err("sink refused"),
  ]
  assert_true(
    try {
      ignore(machine.run_atomic(handlers[:], 2, copy_token=x => x))
      false
    } catch {
      ActorRejected(1, _) => true
      _ => false
    },
  )
  assert_eq(machine.position(), 0)
  assert_eq(machine.periods(), 0UL)
  assert_eq(machine.contents(0), [])
  let success : Array[Handler[Int32]] = [(_, _) => Ok([[7]]), (_, _) => Ok([])]
  assert_eq(machine.run_atomic(success[:], 2, copy_token=x => x), 2)
  assert_eq(machine.periods(), 1UL)
}

///|
test "fork clones mutable payloads and preserves a partial period" {
  let d = Draft::new()
  ignore(d.actor("rotate"))
  ignore(d.sdf(0, 0, 1, 1, initial=1, capacity=1))
  guard d.freeze().compile() is Scheduled(plan) else { fail("plan") }
  let machine = Machine::new(plan, [[[1]]])
  let branch = machine.fork(copy_token=row => row.copy())
  branch.contents(0)[0][0] = 9
  assert_eq(machine.contents(0), [[1]])
  assert_eq(branch.contents(0), [[9]])
}

///|
test "atomic handlers cannot reenter the source and zero budget does not copy" {
  let machine = atomic_fixture()
  let mut copies = 0
  let handlers : Array[Handler[Int32]] = [
    (_, _) => {
      let rejected = try {
        ignore(machine.step((_, _) => Ok([[99]])))
        false
      } catch {
        ReentrantStep => true
        _ => false
      }
      if rejected {
        Ok([[7]])
      } else {
        Err("reentry was accepted")
      }
    },
    (_, _) => Ok([]),
  ]
  assert_eq(
    machine.run_atomic(handlers[:], 0, copy_token=x => {
      copies += 1
      x
    }),
    0,
  )
  assert_eq(copies, 0)
  assert_eq(machine.run_atomic(handlers[:], 2, copy_token=x => x), 2)
  assert_eq(machine.periods(), 1UL)
}
