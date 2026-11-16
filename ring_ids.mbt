///|
priv struct Ready {
  data : FixedArray[Int32]
  queued : FixedArray[Bool]
  mut first : Int32
  mut used : Int32
}

///|
fn Ready::new(size : Int32) -> Ready {
  {
    data: FixedArray::make(size, 0),
    queued: FixedArray::make(size, false),
    first: 0,
    used: 0,
  }
}

///|
fn Ready::put(self : Ready, id : Int32) -> Unit {
  if self.queued[id] {
    return
  }
  self.queued[id] = true
  self.data[(self.first + self.used) % self.data.length()] = id
  self.used += 1
}

///|
fn Ready::take(self : Ready) -> Int32? {
  if self.used == 0 {
    return None
  }
  let id = self.data[self.first]
  self.first = (self.first + 1) % self.data.length()
  self.used -= 1
  self.queued[id] = false
  Some(id)
}
