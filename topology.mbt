///|
priv struct WalkFrame {
  actor : Int32
  mut index : Int32
}

///|
fn Graph::finish_order(self : Graph) -> Array[Int32] {
  let mark = FixedArray::make(self.actor_count(), false)
  let order = []
  for root in 0..<self.actor_count() {
    if mark[root] {
      continue
    }
    let stack = [{ actor: root, index: 0, }]
    mark[root] = true
    while stack.last() is Some(here) {
      let links = self.outgoing[here.actor]
      if here.index == links.length() {
        order.push(here.actor)
        ignore(stack.pop())
      } else {
        let actor = self.channels[links[here.index]].target
        here.index += 1
        if !mark[actor] {
          mark[actor] = true
          stack.push({ actor, index: 0, })
        }
      }
    }
  }
  order
}

///|
/// Directed strongly connected components, ordered topologically.
pub fn Graph::strong_components(self : Graph) -> Array[Array[Int32]] {
  let finished = self.finish_order()
  let mark = FixedArray::make(self.actor_count(), false)
  let output = []
  for j in 0..<finished.length() {
    let root = finished[finished.length() - 1 - j]
    if mark[root] {
      continue
    }
    let component = []
    let stack = [root]
    mark[root] = true
    while stack.pop() is Some(actor) {
      component.push(actor)
      for id in self.incoming[actor] {
        let peer = self.channels[id].source
        if !mark[peer] {
          mark[peer] = true
          stack.push(peer)
        }
      }
    }
    component.sort()
    output.push(component)
  }
  output
}
