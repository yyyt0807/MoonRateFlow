///|
// Only the local fixture driver supplies stdin. Node provides the host
// clock and process RSS. All graph operations and aggregation are MoonBit.
extern "js" fn input() -> String =
  #| () => require("node:fs").readFileSync(0,"utf8")

///|
extern "js" fn millis() -> Double =
  #| () => performance.now()

///|
extern "js" fn rss_kib() -> Int32 =
  #| () => process.resourceUsage().maxRSS

///|
#derive(FromJson)
priv struct Workload {
  names : Array[String]
  edges : Array[Array[Int32]]
  costs : Array[Int32]
  samples : Array[Int32]
  repeats : Int32
}

///|
fn application(w : Workload) -> Unit raise {
  let d = @flow.Draft::new()
  for name in w.names {
    ignore(d.actor(name))
  }
  for e in w.edges {
    ignore(d.sdf(e[0], e[1], e[2], e[3], initial=e[4]))
  }
  guard d.freeze().compile() is @flow.Scheduled(p) else {
    abort("application stalled")
  }
  let plan = p.pin_peaks()
  let dag = plan.event_dag()
  let costs = plan.order().map(id => w.costs[id])
  let timed = dag.schedule_priority(costs[:], 2)
  let checked = dag.verify_timing(costs[:], 2, timed.events()[:])
  let replay = checked.execution_plan()
  let timeline = timed
    .events()
    .map(e => [e.worker, e.start.to_int(), e.finish.to_int()])
  println(@json.to_json(plan.repetition().cycles()).stringify())
  println(@json.to_json(plan.order()).stringify())
  println(@json.to_json(plan.peaks()).stringify())
  println(@json.to_json(timeline).stringify())
  println(@json.to_json(replay.order()).stringify())
  println(
    @json.to_json([timed.lower_bound().to_int(), timed.makespan().to_int()]).stringify(),
  )
}

///|
fn sum(xs : Array[Int32]) -> Int32 {
  let mut total = 0
  for x in xs {
    total += x
  }
  total
}

///|
fn energy(w : Workload) -> Unit raise {
  guard w.repeats >= 1 && w.repeats <= 256 && w.samples.length() == 19735 else {
    abort("fixture size")
  }
  let d = @flow.Draft::new()
  for name in ["10 min", "hour", "24 hours"] {
    ignore(d.actor(name))
  }
  ignore(d.sdf(0, 1, 1, 6, capacity=6))
  ignore(d.sdf(1, 2, 1, 24, capacity=24))
  guard d.freeze().compile() is @flow.Scheduled(p) else {
    abort("energy stalled")
  }
  assert_eq(p.repetition().cycles(), [144, 24, 1])
  assert_eq(p.peaks(), [6, 24])
  let steps = w.samples.length() +
    w.samples.length() / 6 +
    w.samples.length() / 144
  let mut reference : Array[Array[Int32]] = []
  let begin = millis()
  for pass in 0..<w.repeats {
    let mut cursor = 0
    let hours = []
    let days = []
    let handlers : Array[@flow.Handler[Int32]] = [
      (_, _) => {
        let value = w.samples[cursor]
        cursor += 1
        Ok([[value]])
      },
      (_, xs) => {
        let wh = sum(xs[0])
        hours.push(wh)
        Ok([[wh]])
      },
      (_, xs) => {
        days.push(sum(xs[0]))
        Ok([])
      },
    ]
    let m : @flow.Machine[Int32] = @flow.Machine::new(
      p,
      [[], []],
      max_tokens=30,
    )
    // Interrupt just after the first hour of the second 24-hour window.
    let cut = p.size() + 8
    assert_eq(m.run(handlers[:], cut), cut)
    let resumed = m.checkpoint().restore(max_tokens=30)
    assert_eq(resumed.run(handlers[:], steps - cut), steps - cut)
    assert_eq(cursor, w.samples.length())
    assert_eq(resumed.periods(), 137UL)
    assert_eq(resumed.position(), 8)
    let result = [hours, days, resumed.contents(0), resumed.contents(1)]
    if pass == 0 {
      reference = result
    } else {
      assert_eq(result, reference)
    }
  }
  let elapsed = millis() - begin
  println(@json.to_json(reference).stringify())
  println(@json.to_json([steps * w.repeats, rss_kib()]).stringify())
  println(elapsed)
}

///|
fn main raise {
  let w : Workload = @json.from_json(@json.parse(input()))
  if !w.names.is_empty() {
    application(w)
  }
  if !w.samples.is_empty() {
    energy(w)
  }
}
