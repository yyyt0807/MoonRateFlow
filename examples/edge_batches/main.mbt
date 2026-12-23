///|
fn main raise {
  let d = @flow.Draft::new()
  let a = d.actor("decoder stage", phases=2)
  let b = d.actor("inference stage", phases=2)
  ignore(d.channel(a, b, [1, 0], [0, 1], initial=1, capacity=3))
  ignore(d.channel(b, a, [1, 0], [0, 1], initial=1, capacity=3))
  let graph = d.freeze()
  assert_true(graph.fit_budget(2L) is @flow.BudgetImpossible(_))
  assert_true(graph.fit_budget(3L, max_states=1) is @flow.SearchLimited(1, _))
  guard graph.fit_budget(3L) is @flow.Optimal(plan, _) else {
    abort("budget should fit")
  }
  assert_eq(plan.total_buffer_tokens(), 3L)
  let m : @flow.Machine[String] = @flow.Machine::new(
    plan,
    [["previous-request"], ["previous-result"]],
    max_tokens=3,
  )
  let checked = []
  let handlers : Array[@flow.Handler[String]] = [
    (meta, inputs) => {
      if meta.phase() == 0 {
        Ok([["request"]])
      } else {
        checked.push(inputs[0][0])
        Ok([[]])
      }
    },
    (meta, inputs) => {
      if meta.phase() == 0 {
        Ok([["result"]])
      } else {
        checked.push(inputs[0][0])
        Ok([[]])
      }
    },
  ]
  assert_eq(m.run(handlers[:], 1), 1)
  let bytes = m.checkpoint().encode(s => Ok(@utf8.encode(s[:])))
  let resumed = @flow.decode_checkpoint(
    bytes[:],
    b => {
      let text = @utf8.decode(b, ignore_bom=false) catch {
        _ => return Err("invalid UTF-8")
      }
      Ok(text)
    },
    max_tokens=3,
  )
  assert_eq(resumed.position(), 1)
  assert_eq(resumed.run_period(handlers[:]), 3)
  assert_eq(resumed.periods(), 1UL)
  assert_eq(checked.length(), 2)
  assert_true(checked.contains("previous-result"))
  assert_true(checked.contains("previous-request"))
  assert_eq(resumed.contents(0), ["request"])
  assert_eq(resumed.contents(1), ["result"])
  assert_eq(m.position(), 1)
  println("edge batches: 2 slots impossible, 3 slots proven sufficient")
}
