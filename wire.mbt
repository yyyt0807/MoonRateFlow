///|
#derive(Eq, Debug)
pub suberror WireError {
  InvalidWire
}

///|
pub extend WireError with Eq::{equal, not_equal}

///|
pub extend WireError with @debug.Debug::{to_repr}

///|
priv struct Reader {
  bytes : BytesView
  mut at : Int32
}

///|
fn Reader::byte(self : Reader) -> Int32 raise WireError {
  if self.at == self.bytes.length() {
    raise InvalidWire
  }
  let x = self.bytes[self.at].to_int()
  self.at += 1
  x
}

///|
fn Reader::read_var(self : Reader) -> Int32 raise WireError {
  let mut value = 0
  for i in 0..<3 {
    let x = self.byte()
    value = value | ((x & 127) << (7 * i))
    if (x & 128) == 0 {
      if i > 0 && x == 0 {
        raise InvalidWire
      }
      return value
    }
  }
  raise InvalidWire
}

///|
fn var_write(out : Array[Byte], n : Int32) -> Unit {
  let mut x = n
  while x > 127 {
    out.push(((x & 127) | 128).to_byte())
    x = x >> 7
  }
  out.push(x.to_byte())
}

///|
/// A portable plan witness, deliberately decoded against a supplied graph.
pub fn Plan::encode(self : Plan) -> Bytes {
  let data : Array[Byte] = [0x4d, 0x52, 0x46, 1]
  var_write(data, self.graph.actor_count())
  var_write(data, self.graph.channel_count())
  var_write(data, self.size())
  for capacity in self.caps {
    var_write(data, capacity)
  }
  for run in self.runs() {
    var_write(data, run.actor)
    var_write(data, run.length)
  }
  Bytes::from_array(data[:])
}

///|
pub fn Graph::decode_plan(
  self : Graph,
  data : BytesView,
  max_firings~ : Int32 = 100000,
) -> Plan raise {
  let r = { bytes: data, at: 0, }
  if r.byte() != 0x4d || r.byte() != 0x52 || r.byte() != 0x46 || r.byte() != 1 {
    raise InvalidWire
  }
  let actors = r.read_var()
  let channels = r.read_var()
  let steps = r.read_var()
  if actors != self.actor_count() || channels != self.channel_count() {
    raise InvalidWire
  }
  let q = self.balance(max_firings~)
  if steps != q.total || data.length() > 13 + 3 * channels + 6 * steps {
    raise InvalidWire
  }
  let limits = Array::makei(channels, _ => r.read_var())
  let cap = self.read_caps(limits[:])
  let runs : Array[Run] = []
  let mut seen = 0
  while seen < steps {
    let actor = r.read_var()
    let length = r.read_var()
    if length < 1 || length > steps - seen || actor >= actors {
      raise InvalidWire
    }
    if runs.last() is Some(previous) && previous.actor == actor {
      raise InvalidWire
    }
    runs.push({ actor, length, })
    seen += length
  }
  if r.at != data.length() {
    raise InvalidWire
  }
  self.verify_runs_with(q, runs[:], cap)
}
