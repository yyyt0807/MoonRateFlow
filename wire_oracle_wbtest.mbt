///|
test "faulted graph, plan and bundle bytes either reject or replay independently" {
  let g = opposing_phases()
  guard g.compile() is Scheduled(p) else { fail("plan expected") }
  let bundle = p.encode_bundle()
  for index in 0..<bundle.length() {
    let changed = bundle.to_array()
    changed[index] = (changed[index].to_int() ^ 128).to_byte()
    let bytes = Bytes::from_array(changed[:])
    match
      (Some(decode_bundle(bytes[:], max_firings=1000)) catch { _ => None }) {
      Some(decoded) => {
        let plan = decoded.plan()
        let checked = decoded
          .graph()
          .verify_with_limits(plan.order()[:], plan.capacities()[:])
        assert_eq(checked.peaks(), plan.peaks())
      }
      None => ()
    }
  }
}
