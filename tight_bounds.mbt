///|
pub(all) enum BudgetSearch {
  Optimal(Plan, Int32)
  BudgetImpossible(Int32)
  SearchLimited(Int32, Plan?)
}

///|
priv struct CapNode {
  caps : FixedArray[Int32]
  total : Int64
  serial : Int32
}

///|
fn CapNode::before(self : CapNode, other : CapNode) -> Bool {
  self.total < other.total ||
  (self.total == other.total && self.serial < other.serial)
}

///|
priv struct CapQueue {
  heap : Array[CapNode]
}

///|
fn CapQueue::insert(self : CapQueue, node : CapNode) -> Unit {
  let mut index = self.heap.length()
  self.heap.push(node)
  while index > 0 {
    let p = (index - 1) / 2
    if !node.before(self.heap[p]) {
      break
    }
    self.heap[index] = self.heap[p]
    index = p
  }
  self.heap[index] = node
}

///|
fn CapQueue::remove(self : CapQueue) -> CapNode? {
  let n = self.heap.length()
  if n == 0 {
    return None
  }
  let first = self.heap[0]
  let last = self.heap.pop().unwrap()
  if n == 1 {
    return Some(first)
  }
  let mut i = 0
  while 2 * i + 1 < n - 1 {
    let a = 2 * i + 1
    let b = a + 1
    let child = if b < n - 1 && self.heap[b].before(self.heap[a]) {
      b
    } else {
      a
    }
    if !self.heap[child].before(last) {
      break
    }
    self.heap[i] = self.heap[child]
    i = child
  }
  self.heap[i] = last
  Some(first)
}

///|
fn capacity_key(caps : FixedArray[Int32]) -> Bytes {
  // 21 bits suffice for each checked channel capacity.
  Bytes::makei(caps.length() * 3, i => (caps[i / 3] >> (i % 3 * 8)).to_byte())
}

///|
fn capacity_sum(caps : FixedArray[Int32]) -> Int64 {
  let mut total = 0L
  for n in caps {
    total += n.to_int64()
  }
  total
}
