///|
// Graph bytes are distinct from a plan witness. Names are opaque UTF-8;
// capacities, rates and IDs remain ordinary bounded integer fields.
pub fn Graph::encode(self : Graph) -> Bytes raise WireError {
  let out : Array[Byte] = [0x4d, 0x52, 0x47, 1]
  var_write(out, self.actor_count())
  var_write(out, self.channel_count())
  let mut fields = 0
  for actor in self.actors {
    if actor.name.length() > 4096 {
      raise InvalidWire
    }
    let name = @utf8.encode(actor.name[:])
    let decoded = @utf8.decode(name[:]) catch { _ => raise InvalidWire }
    if decoded != actor.name {
      raise InvalidWire
    }
    if name.length() > 4096 {
      raise InvalidWire
    }
    var_write(out, name.length())
    for byte in name {
      out.push(byte)
    }
    var_write(out, actor.phases)
  }
  for channel in self.channels {
    fields += channel.produced.length() + channel.consumed.length()
    if fields > 1000000 {
      raise InvalidWire
    }
    var_write(out, channel.source)
    var_write(out, channel.target)
    var_write(out, channel.initial)
    var_write(out, channel.capacity)
    for rate in channel.produced {
      var_write(out, rate)
    }
    for rate in channel.consumed {
      var_write(out, rate)
    }
  }
  Bytes::from_array(out[:])
}

///|
fn Reader::read_name(self : Reader) -> String raise WireError {
  let n = self.read_var()
  if n > 4096 || n > self.bytes.length() - self.at {
    raise InvalidWire
  }
  let next = self.at + n
  let name = @utf8.decode(self.bytes[self.at:next], ignore_bom=false) catch {
    _ => raise InvalidWire
  }
  self.at = next
  name
}

///|
pub fn decode_graph(data : BytesView) -> Graph raise {
  if data.length() > 7300000 {
    raise InvalidWire
  }
  let r = { bytes: data, at: 0, }
  if r.byte() != 0x4d || r.byte() != 0x52 || r.byte() != 0x47 || r.byte() != 1 {
    raise InvalidWire
  }
  let actors = r.read_var()
  let edges = r.read_var()
  if actors > 1024 || edges > 4096 {
    raise InvalidWire
  }
  let d = Draft::new()
  for _ in 0..<actors {
    let name = r.read_name()
    let phase = r.read_var()
    ignore(d.actor(name, phases=phase))
  }
  let mut fields = 0
  for _ in 0..<edges {
    let a = r.read_var()
    let b = r.read_var()
    let initial = r.read_var()
    let capacity = r.read_var()
    if a >= actors || b >= actors {
      raise InvalidWire
    }
    let p = d.actors[a].phases
    let c = d.actors[b].phases
    fields += p + c
    if fields > 1000000 || p + c > data.length() - r.at {
      raise InvalidWire
    }
    let out = Array::makei(p, _ => r.read_var())
    let input = Array::makei(c, _ => r.read_var())
    ignore(d.channel(a, b, out[:], input[:], initial~, capacity~))
  }
  if r.at != data.length() {
    raise InvalidWire
  }
  d.freeze()
}
