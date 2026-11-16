///|
pub(all) enum Tightening {
  Fit(Plan, Int32, Bool)
  Unfit(Stalled)
}

///|
fn copy_limits(xs : FixedArray[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(xs.length(), i => xs[i])
}

///|
/// Tighten capacities in channel order. If complete is true, no single
/// capacity can be reduced with all other returned capacities fixed.
pub fn Graph::tighten(
  self : Graph,
  max_firings~ : Int32 = 100000,
  max_probes~ : Int32 = 300,
) -> Tightening raise {
  if max_probes < 0 || max_probes > 10000 {
    raise InvalidBudget(max_probes)
  }
  let q = self.balance(max_firings~)
  let limits = self.configured_caps()
  let mut plan = match self.schedule_with(q, copy_limits(limits)) {
    Scheduled(p) => p
    Blocked(b) => return Unfit(b)
  }
  // A witnessed peak is already a feasible upper limit for each channel.
  for i in 0..<limits.length() {
    limits[i] = plan.peaks[i]
  }
  let lower = self.capacity_lower_bounds()
  let mut probes = 0
  for i in 0..<limits.length() {
    let mut low = lower[i]
    let mut high = limits[i]
    while low < high {
      if probes == max_probes {
        return Fit(
          self.replay(q, plan.order[:], copy_limits(limits)),
          probes,
          false,
        )
      }
      let middle = low + (high - low) / 2
      let trial = copy_limits(limits)
      trial[i] = middle
      probes += 1
      match self.schedule_with(q, trial) {
        Scheduled(p) => {
          plan = p
          high = p.peaks[i]
          for j in 0..<limits.length() {
            limits[j] = p.peaks[j]
          }
        }
        Blocked(_) => low = middle + 1
      }
    }
  }
  Fit(self.replay(q, plan.order[:], copy_limits(limits)), probes, true)
}
