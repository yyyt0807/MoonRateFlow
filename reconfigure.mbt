///|
/// Clone a graph with different startup occupancies. No rate or endpoint
/// is changed, and new delay tokens must be supplied by the caller.
pub fn Graph::with_initial(
  self : Graph,
  counts : ArrayView[Int32],
) -> Graph raise {
  let n = self.channel_count()
  if counts.length() != n {
    raise WrongCapacityCount(n, counts.length())
  }
  let data = Array(capacity=n)
  for i in 0..<n {
    let old = self.channels[i]
    let initial = counts[i]
    if initial < 0 || initial > old.capacity {
      raise InitialOverCapacity(initial, old.capacity)
    }
    data.push({ ..old, initial, })
  }
  { ..self, channels: data, }
}

///|
/// Install the smallest feasible initial occupancy for the supplied order.
pub fn Graph::plan_delays(
  self : Graph,
  order : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Plan raise {
  let delays = self.delay_envelopes(order, max_firings~)
  let counts = Array(capacity=delays.length())
  for env in delays {
    if env.min_initial > env.max_initial {
      let i = env.channel
      raise DelayCannotFit(i, env.min_capacity, self.channels[i].capacity)
    }
    counts.push(env.min_initial.to_int())
  }
  let updated = self.with_initial(counts[:])
  updated.verify(order, max_firings~)
}

///|
#derive(Debug, Eq)
pub suberror DelayError {
  DelayCannotFit(Int32, Int64, Int32)
}

///|
pub extend DelayError with @debug.Debug::{to_repr}

///|
pub extend DelayError with Eq::{equal, not_equal}

///|
pub fn Plan::graph(self : Plan) -> Graph {
  self.graph
}
