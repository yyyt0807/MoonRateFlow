///|
fn main raise {
  let d = @flow.Draft::new()
  let a = d.actor("decoder stage", phases=2)
  let b = d.actor("inference stage", phases=2)
  ignore(d.channel(a, b, [1, 0], [0, 1], initial=1, capacity=3))
  ignore(d.channel(b, a, [1, 0], [0, 1], initial=1, capacity=3))
  let graph = d.freeze()
  assert_true(graph.fit_budget(2L) is @flow.BudgetImpossible(_))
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
  assert_eq(m.run_period(handlers[:]), 4)
  assert_true(checked.contains("previous-result"))
  assert_true(checked.contains("previous-request"))
  assert_eq(m.contents(0), ["request"])
  assert_eq(m.contents(1), ["result"])
  println("edge batches: 2 slots impossible, 3 slots proven sufficient")
}
