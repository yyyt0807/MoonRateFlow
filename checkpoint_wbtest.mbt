///|
test "mid-phase checkpoint preserves remaining actors, queue order and period" {
  let d = Draft::new()
  ignore(d.actor("source", phases=2))
  ignore(d.actor("sink"))
  ignore(d.channel(0, 1, [2, 1], [3], capacity=3))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  let m : Machine[Int32] = Machine::new(p, [[]])
  ignore(m.step((_, _) => Ok([[3, 6]])))
  let checkpoint = m.checkpoint()
  checkpoint.tokens()[0][0] = 99
  let r = checkpoint.restore()
  assert_eq(r.contents(0), [3, 6])
  guard r.next() is Some(f) else { fail("firing expected") }
  assert_eq(f.phase(), 1)
  ignore(r.step((_, _) => Ok([[9]])))
  ignore(
    r.step((_, inputs) => {
      if inputs[0] == [3, 6, 9] {
        Ok([])
      } else {
        Err("wrong order")
      }
    }),
  )
  assert_eq(r.periods(), 1UL)
  assert_eq(m.periods(), 0UL)
  assert_true(
    try {
      ignore(p.restore_at(1, 0UL, [[3]]))
      false
    } catch {
      InvalidCheckpoint => true
      _ => false
    },
  )
}
