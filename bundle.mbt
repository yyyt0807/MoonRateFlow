///|
pub struct Bundle {
  priv graph : Graph
  priv plan : Plan
}

///|
pub fn Bundle::graph(self : Bundle) -> Graph {
  self.graph
}

///|
pub fn Bundle::plan(self : Bundle) -> Plan {
  self.plan
}

///|
fn Reader::read32(self : Reader) -> Int64 raise WireError {
  let mut n = 0L
  for _ in 0..<4 {
    n = (n << 8) | self.byte().to_int64()
  }
  n
}

///|
fn write32(out : Array[Byte], n : Int32) -> Unit {
  for i in [24, 16, 8, 0] {
    out.push((n >> i).to_byte())
  }
}

///|
pub fn Plan::encode_bundle(self : Plan) -> Bytes raise WireError {
  let model = self.graph.encode()
  let plan = self.encode()
  let out : Array[Byte] = [0x4d, 0x52, 0x42, 1]
  write32(out, model.length())
  for b in model {
    out.push(b)
  }
  for b in plan {
    out.push(b)
  }
  Bytes::from_array(out[:])
}

///|
pub fn decode_bundle(
  data : BytesView,
  max_firings~ : Int32 = 100000,
) -> Bundle raise {
  let r = { bytes: data, at: 0, }
  if r.byte() != 0x4d || r.byte() != 0x52 || r.byte() != 0x42 || r.byte() != 1 {
    raise InvalidWire
  }
  let size = r.read32()
  if size > 7300000L || size > (data.length() - r.at).to_int64() {
    raise InvalidWire
  }
  let end = r.at + size.to_int()
  let graph = decode_graph(data[r.at:end])
  let plan = graph.decode_plan(data[end:], max_firings~)
  { graph, plan, }
}
