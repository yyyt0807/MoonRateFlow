///|
fn main raise {
  let draft = @flow.Draft::new()
  let source = draft.actor("alternating input frames", phases=2)
  let stamp = draft.actor("gain stage")
  let sink = draft.actor("capture complete block")
  ignore(draft.channel(source, stamp, [2, 1], [1], capacity=2))
  ignore(draft.sdf(stamp, sink, 1, 3, capacity=3))
  let g = draft.freeze()
  guard g.compile() is @flow.Scheduled(p) else {
    abort("audio block plan stalled")
  }
  let compiled = p.encode_bundle()
  let restored = @flow.decode_bundle(compiled[:]).plan()
  let output = []
  let handlers : Array[@flow.Handler[Int32]] = [
    (f, _) => if f.phase() == 0 { Ok([[4, 8]]) } else { Ok([[12]]) },
    (_, input) => Ok([[input[0][0] / 2]]),
    (_, input) => {
      output.push(input[0].copy())
      Ok([])
    },
  ]
  let machine : @flow.Machine[Int32] = @flow.Machine::new(restored, [[], []])
  assert_eq(machine.run_period(handlers[:]), 6)
  assert_eq(output, [[2, 4, 6]])
  assert_eq(restored.total_buffer_tokens(), 5L)
  println(
    "audio adapter: alternating 2/1 input frames, one [2,4,6] output block",
  )
}
