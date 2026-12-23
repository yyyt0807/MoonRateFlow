///|
fn main raise {
  let draft = @flow.Draft::new()
  let fast = draft.actor("vibration batch")
  let slow = draft.actor("temperature")
  let fuse = draft.actor("fusion")
  ignore(draft.sdf(fast, fuse, 2, 4, capacity=4))
  ignore(draft.sdf(slow, fuse, 1, 1, capacity=1))
  let graph = draft.freeze()
  guard graph.compile() is @flow.Scheduled(plan) else {
    abort("sensor graph stalled")
  }
  assert_eq(plan.repetition().cycles(), [2, 1, 1])
  assert_eq(plan.peaks(), [4, 1])
  let layout = plan.buffer_layout([4, 4], [4, 4], max_bytes=20L)
  assert_eq(layout.offsets, [0L, 16L])
  assert_eq(layout.bytes, 20L)
  let machine : @flow.Machine[Int32] = @flow.Machine::new(
    plan,
    [[], []],
    max_tokens=5,
  )
  let mut next = 0
  let fused = []
  let handlers : Array[@flow.Handler[Int32]] = [
    (_, _) => {
      next += 2
      Ok([[next - 1, next]])
    },
    (_, _) => Ok([[30]]),
    (_, input) => {
      let current = input[0]
      let average = (current[0] + current[1] + current[2] + current[3]).to_double() /
        4.0
      fused.push((average, input[1][0]))
      Ok([])
    },
  ]
  assert_eq(machine.run_period(handlers[:]), 4)
  assert_eq(machine.run_period(handlers[:]), 4)
  assert_eq(fused, [(2.5, 30), (6.5, 30)])
  println("sensor fusion: means 2.5 and 6.5, with temperature 30")
}
