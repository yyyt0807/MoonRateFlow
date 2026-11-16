///|
#derive(Eq, Debug)
pub(all) struct ChannelProfile {
  peak : Int32
  peak_after_step : Int32?
  empty_after : Int32
  full_after : Int32
  transferred : Int64
}

///|
pub extend ChannelProfile with Eq::{equal, not_equal}

///|
pub extend ChannelProfile with @debug.Debug::{to_repr}

///|
/// Summarize occupancy at period boundaries between firings. An initial
/// peak is represented by None; repeated peaks retain the first occurrence.
pub fn Plan::profile(self : Plan) -> Array[ChannelProfile] {
  let graph = self.graph
  let n = graph.channel_count()
  let replay = self.execution_at(0)
  let previous_step = FixedArray::make(n, 0)
  let peak = FixedArray::makei(n, i => graph.channels[i].initial)
  let when = FixedArray::make(n, None)
  let empty = FixedArray::make(n, 0)
  let full = FixedArray::make(n, 0)
  let transferred = FixedArray::make(n, 0L)
  for step in 0..<self.size() {
    let actor = self.order[step]
    let changes = replay.changes(actor)
    for c in changes {
      let i = c.channel
      let count = step - previous_step[i]
      if c.before == 0 {
        empty[i] += count
      }
      if c.before == self.peaks[i] {
        full[i] += count
      }
      if c.after > peak[i] {
        peak[i] = c.after
        when[i] = Some(step)
      }
      if c.after == 0 {
        empty[i] += 1
      }
      if c.after == self.peaks[i] {
        full[i] += 1
      }
      previous_step[i] = step + 1
      transferred[i] += c.produced.to_int64()
    }
    replay.fire(actor)
  }
  Array::makei(n, i => {
    let remaining = self.size() - previous_step[i]
    {
      peak: peak[i],
      peak_after_step: when[i],
      empty_after: empty[i] + (if replay.used[i] == 0 { remaining } else { 0 }),
      full_after: full[i] +
      (if replay.used[i] == self.peaks[i] { remaining } else { 0 }),
      transferred: transferred[i],
    }
  })
}
