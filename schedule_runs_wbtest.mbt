///|
test "run encoding groups only consecutive firings and replays changing phase" {
  let d = Draft::new()
  ignore(d.actor("a", phases=3))
  ignore(d.actor("b"))
  ignore(d.channel(0, 1, [1, 0, 2], [3], capacity=3))
  let g = d.freeze()
  let p = g.verify([0, 0, 0, 1])
  let runs = p.runs()
  assert_eq(runs, [{ actor: 0, length: 3, }, { actor: 1, length: 1, }])
  assert_eq(g.verify_runs(runs[:]).peaks(), [3])
  assert_true(
    try {
      ignore(g.verify_runs([{ actor: 0, length: 2147483647, }]))
      false
    } catch {
      InvalidRun(0, _) => true
      _ => false
    },
  )
}
