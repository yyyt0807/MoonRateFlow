///|
pub struct Partition {
  priv graph : Graph
  priv actors : Array[Int32]
  priv channels : Array[Int32]
}

///|
pub fn Partition::graph(self : Partition) -> Graph {
  self.graph
}

///|
pub fn Partition::original_actors(self : Partition) -> Array[Int32] {
  self.actors.copy()
}

///|
pub fn Partition::original_channels(self : Partition) -> Array[Int32] {
  self.channels.copy()
}

///|
/// Split only along disconnected boundaries. There are no hidden external
/// FIFOs in the returned graphs, and actor and channel mappings are explicit.
pub fn Graph::partition(self : Graph) -> Array[Partition] {
  let groups = self.components()
  let group_id = FixedArray::make(self.actor_count(), -1)
  let local_id = FixedArray::make(self.actor_count(), -1)
  for i in 0..<groups.length() {
    for j in 0..<groups[i].length() {
      let actor = groups[i][j]
      group_id[actor] = i
      local_id[actor] = j
    }
  }
  let channel_groups = FixedArray::makei(groups.length(), _ => [])
  for i in 0..<self.channel_count() {
    channel_groups[group_id[self.channels[i].source]].push(i)
  }
  Array::makei(groups.length(), i => {
    let actors = groups[i]
    let channels = channel_groups[i]
    let draft : Draft = {
      actors: actors.map(id => self.actors[id]),
      channels: channels.map(id => {
        let edge = self.channels[id]
        {
          ..edge,
          source: local_id[edge.source],
          target: local_id[edge.target],
        }
      }),
    }
    { graph: draft.freeze(), actors, channels, }
  })
}

///|
pub fn Plan::partition(self : Plan) -> Array[(Partition, Plan)] raise {
  let parts = self.graph.partition()
  let owner = FixedArray::make(self.graph.actor_count(), -1)
  let local_id = FixedArray::make(self.graph.actor_count(), -1)
  for i in 0..<parts.length() {
    for j in 0..<parts[i].actors.length() {
      let actor = parts[i].actors[j]
      owner[actor] = i
      local_id[actor] = j
    }
  }
  let orders = FixedArray::makei(parts.length(), _ => [])
  for fired in self.order {
    orders[owner[fired]].push(local_id[fired])
  }
  Array::makei(parts.length(), i => {
    let part = parts[i]
    let limits = part.channels.map(id => self.caps[id])
    let plan = part.graph.verify_with_limits(
      orders[i][:],
      limits[:],
      max_firings=1000000,
    )
    (part, plan)
  })
}
