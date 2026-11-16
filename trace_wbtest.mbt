///|
test "trace reports ordered and coalesced self-loop input/output edges" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 0, 2, 2, initial=2, capacity=2))
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  let read : Array[Array[ChannelChange]] = []
  assert_eq(
    p.walk(2, (f, changes) => {
      read.push(changes)
      f.step() < 1
    }),
    2,
  )
  assert_eq(read, [
    [
      { channel: 0, before: 2, consumed: 2, produced: 2, after: 2, },
      { channel: 1, before: 0, consumed: 0, produced: 1, after: 1, },
    ],
    [{ channel: 1, before: 1, consumed: 1, produced: 0, after: 0, }],
  ])
}
