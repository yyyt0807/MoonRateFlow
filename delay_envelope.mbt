///|
#derive(Eq, Debug)
pub(all) struct DelayEnvelope {
  channel : Int32
  min_initial : Int64
  max_initial : Int64
  min_capacity : Int64
  limiting_read : Int32?
  limiting_write : Int32?
}

///|
pub extend DelayEnvelope with Eq::{equal, not_equal}

///|
pub extend DelayEnvelope with @debug.Debug::{to_repr}

///|
/// For a phase-valid order, calculate the exact range of feasible initial
/// occupancy independently on each channel. An empty range has min > max.
pub fn Graph::delay_envelopes(
  self : Graph,
  order : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Array[DelayEnvelope] raise {
  let q = self.balance(max_firings~)
  if order.length() != q.total {
    raise WrongPeriodLength(q.total, order.length())
  }
  let n = self.channel_count()
  let phase = FixedArray::make(self.actor_count(), 0)
  let fired = FixedArray::make(self.actor_count(), 0)
  let delta = FixedArray::make(n, 0L)
  let min_initial = FixedArray::make(n, 0L)
  let max_delta = FixedArray::make(n, 0L)
  let limiting_read = FixedArray::make(n, None)
  let limiting_write = FixedArray::make(n, None)
  for step in 0..<order.length() {
    let actor = order[step]
    if actor < 0 ||
      actor >= self.actor_count() ||
      fired[actor] >= q.firings[actor] {
      raise ActorOutOfPeriod(step, actor)
    }
    let p = phase[actor]
    for ch in self.incoming[actor] {
      delta[ch] -= self.channels[ch].consumed[p].to_int64()
      if delta[ch] < -min_initial[ch] {
        min_initial[ch] = -delta[ch]
        limiting_read[ch] = Some(step)
      }
    }
    for ch in self.outgoing[actor] {
      delta[ch] += self.channels[ch].produced[p].to_int64()
      if delta[ch] > max_delta[ch] {
        max_delta[ch] = delta[ch]
        limiting_write[ch] = Some(step)
      }
    }
    fired[actor] += 1
    phase[actor] = (p + 1) % self.actors[actor].phases
  }
  Array::makei(n, i => {
    channel: i,
    min_initial: min_initial[i],
    max_initial: self.channels[i].capacity.to_int64() - max_delta[i],
    min_capacity: min_initial[i] + max_delta[i],
    limiting_read: limiting_read[i],
    limiting_write: limiting_write[i],
  })
}
