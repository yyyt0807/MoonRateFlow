///|
test "wave reorders across varied delay and backpressure remain legal" {
  let mut counted = 0
  for i in 1..<201 {
    let g = small_cycle(i.reinterpret_as_uint() * 881441U)
    guard g.compile() is Scheduled(p) else { continue }
    let dag = p.event_dag()
    let shuffled = []
    for wave in dag.waves() {
      for j in 0..<wave.length() {
        shuffled.push(wave[wave.length() - 1 - j])
      }
    }
    let alternate = dag.reorder(shuffled[:])
    assert_eq(alternate.repetition().cycles(), p.repetition().cycles())
    assert_eq(alternate.capacities(), p.capacities())
    counted += 1
  }
  assert_true(counted > 20)
}
