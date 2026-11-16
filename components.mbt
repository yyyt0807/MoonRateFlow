///|
fn Graph::neighbor(self : Graph, edge : Int32, current : Int32) -> Int32 {
  let e = self.channels[edge]
  if current == e.source {
    e.target
  } else {
    e.source
  }
}

///|
/// Connected components of the graph with directions ignored. Components
/// and their members use ascending actor IDs.
pub fn Graph::components(self : Graph) -> Array[Array[Int32]] {
  let seen = FixedArray::make(self.actor_count(), false)
  let result = []
  for root in 0..<self.actor_count() {
    if seen[root] {
      continue
    }
    let work = [root]
    seen[root] = true
    let mut head = 0
    while head < work.length() {
      let current = work[head]
      head += 1
      for edges in [self.incoming[current], self.outgoing[current]] {
        for index in edges {
          let peer = self.neighbor(index, current)
          if !seen[peer] {
            seen[peer] = true
            work.push(peer)
          }
        }
      }
    }
    work.sort()
    result.push(work)
  }
  result
}
