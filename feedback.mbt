///|
#derive(Eq, Debug)
pub(all) struct FeedbackRegion {
  actors : Array[Int32]
  channels : Array[Int32]
  delay_tokens : Int64
}

///|
pub extend FeedbackRegion with Eq::{equal, not_equal}

///|
pub extend FeedbackRegion with @debug.Debug::{to_repr}

///|
/// Report cyclic regions without equating zero delays with deadlock:
/// a legal initial phase can have zero consumption.
pub fn Graph::feedback_regions(self : Graph) -> Array[FeedbackRegion] {
  let components = self.strong_components()
  let index = FixedArray::make(self.actor_count(), 0)
  for i in 0..<components.length() {
    for actor in components[i] {
      index[actor] = i
    }
  }
  let channels = FixedArray::makei(components.length(), _ => [])
  let delays = FixedArray::make(components.length(), 0L)
  for id in 0..<self.channel_count() {
    let e = self.channels[id]
    let i = index[e.source]
    if index[e.target] == i {
      channels[i].push(id)
      delays[i] += e.initial.to_int64()
    }
  }
  let output = []
  for i in 0..<components.length() {
    if channels[i].length() == 0 {
      continue
    }
    output.push({
      actors: components[i],
      channels: channels[i],
      delay_tokens: delays[i],
    })
  }
  output
}
