///|
priv struct BoundaryHistory {
  ends : Array[(Int64, Int32)]
  mut cursor : Int32
}

///|
fn BoundaryHistory::new() -> BoundaryHistory {
  { ends: [], cursor: 0, }
}

///|
fn BoundaryHistory::record(
  self : BoundaryHistory,
  total : Int64,
  event : Int32,
) -> Unit {
  self.ends.push((total, event))
}

///|
// Queries on one channel are monotone because both its reads and writes
// retain actor-local order. Each annotation is visited at most once.
fn BoundaryHistory::arrival(self : BoundaryHistory, required : Int64) -> Int32 {
  while self.ends[self.cursor].0 < required {
    self.cursor += 1
  }
  self.ends[self.cursor].1
}
