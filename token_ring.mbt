///|
priv struct Ring[T] {
  data : FixedArray[T?]
  mut head : Int32
  mut used : Int32
}

///|
fn[T] Ring::new(capacity : Int32) -> Ring[T] {
  { data: FixedArray::make(capacity, None), head: 0, used: 0, }
}

///|
fn[T] Ring::push(self : Ring[T], value : T) -> Unit {
  let i = (self.head + self.used) % self.data.length()
  self.data[i] = Some(value)
  self.used += 1
}

///|
fn[T] Ring::at(self : Ring[T], i : Int32) -> T {
  self.data[(self.head + i) % self.data.length()].unwrap()
}

///|
fn[T] Ring::drop(self : Ring[T], n : Int32) -> Unit {
  for _ in 0..<n {
    self.data[self.head] = None
    self.head = (self.head + 1) % self.data.length()
  }
  self.used -= n
}

///|
fn[T] Ring::read(self : Ring[T], n : Int32) -> Array[T] {
  Array::makei(n, i => self.at(i))
}
