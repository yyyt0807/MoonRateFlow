///|
/// Pin a plan's capacity contract to its witnessed occupancy. This is useful
/// when later event reordering must stay within the runtime's current size.
pub fn Plan::pin_peaks(self : Plan) -> Plan {
  let caps = FixedArray::makei(self.peaks.length(), i => self.peaks[i])
  { ..self, caps, }
}
