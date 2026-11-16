///|
test "failed callbacks leave FIFO positions and payload order unchanged" {
  let d = Draft::new()
  ignore(d.actor("rotation"))
  ignore(d.sdf(0, 0, 2, 2, initial=2, capacity=2))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  let m = Machine::new(p, [[1, 2]])
  let rejected = try {
    ignore(m.step((_, _) => Err("not ready")))
    false
  } catch {
    ActorRejected(0, "not ready") => true
    _ => false
  }
  assert_true(rejected)
  let invalid = try {
    ignore(m.step((_, _) => Ok([[99]])))
    false
  } catch {
    WrongOutputTokens(0, 2, 1) => true
    _ => false
  }
  assert_true(invalid)
  assert_eq(m.periods(), 0UL)
  assert_eq(m.contents(0), [1, 2])
  assert_true(m.step((_, tokens) => Ok([[tokens[0][1], tokens[0][0]]])))
  assert_eq(m.contents(0), [2, 1])
  assert_eq(m.periods(), 1UL)
}

///|
test "actors cannot reenter the same runtime from their handler" {
  let d = Draft::new()
  ignore(d.actor("free"))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  let m : Machine[Int32] = Machine::new(p, [])
  let ok = m.step((_, _) => {
    let denied = try {
      ignore(m.step((_, _) => Ok([])))
      false
    } catch {
      ReentrantStep => true
      _ => false
    }
    if denied {
      Ok([])
    } else {
      Err("callback reentered runtime")
    }
  })
  assert_true(ok)
  assert_eq(m.periods(), 1UL)
}
