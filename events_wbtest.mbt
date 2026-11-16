///|
test "event graph records last required producer and last required release" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 2, 3, capacity=4))
  let p = d.freeze().verify([0, 0, 1, 0, 1])
  let event = p.event_dag()
  assert_eq(event.predecessors(0), Some([]))
  assert_eq(
    event.predecessors(2),
    Some([{ previous: 1, kind: TokenAvailable(0), }]),
  )
  assert_eq(
    event.predecessors(3),
    Some([
      { previous: 1, kind: ActorOrder, },
      { previous: 2, kind: SlotAvailable(0), },
    ]),
  )
  assert_eq(
    event.predecessors(4),
    Some([
      { previous: 2, kind: ActorOrder, },
      { previous: 3, kind: TokenAvailable(0), },
    ]),
  )
  assert_true(
    try {
      ignore(p.event_dag(max_incidence=3))
      false
    } catch {
      EventLimit(10L, 3) => true
      _ => false
    },
  )
}
