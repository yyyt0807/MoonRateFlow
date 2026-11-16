///|
pub struct Graph {
  priv actors : Array[ActorDef]
  priv channels : Array[ChannelDef]
  priv incoming : FixedArray[Array[Int32]]
  priv outgoing : FixedArray[Array[Int32]]
}

///|
pub fn Draft::freeze(self : Draft) -> Graph {
  let actors = self.actors.copy()
  let channels = self.channels.copy()
  let incoming = FixedArray::makei(actors.length(), _ => [])
  let outgoing = FixedArray::makei(actors.length(), _ => [])
  for i in 0..<channels.length() {
    let e = channels[i]
    incoming[e.target].push(i)
    outgoing[e.source].push(i)
  }
  { actors, channels, incoming, outgoing, }
}

///|
pub fn Graph::actor_count(self : Graph) -> Int32 {
  self.actors.length()
}

///|
pub fn Graph::channel_count(self : Graph) -> Int32 {
  self.channels.length()
}

///|
pub fn Graph::actor_name(self : Graph, id : Int32) -> String? {
  match self.actors.get(id) {
    Some(a) => Some(a.name)
    None => None
  }
}

///|
pub fn Graph::phase_count(self : Graph, id : Int32) -> Int32? {
  match self.actors.get(id) {
    Some(a) => Some(a.phases)
    None => None
  }
}

///|
#derive(Debug, Eq)
pub(all) struct ChannelInfo {
  source : Int32
  target : Int32
  initial : Int32
  capacity : Int32
}

///|
pub extend ChannelInfo with @debug.Debug::{to_repr}

///|
pub extend ChannelInfo with Eq::{equal, not_equal}

///|
pub fn Graph::channel_info(self : Graph, id : Int32) -> ChannelInfo? {
  match self.channels.get(id) {
    Some(e) =>
      Some({
        source: e.source,
        target: e.target,
        initial: e.initial,
        capacity: e.capacity,
      })
    None => None
  }
}

///|
pub fn Graph::rates(self : Graph, id : Int32) -> (Array[Int32], Array[Int32])? {
  match self.channels.get(id) {
    Some(e) => Some((e.produced.copy(), e.consumed.copy()))
    None => None
  }
}
