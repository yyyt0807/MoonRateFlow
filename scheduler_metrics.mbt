///|
pub struct CompileProfile {
  priv outcome : Schedule
  priv readiness_checks : Int64
}

///|
pub fn CompileProfile::outcome(self : CompileProfile) -> Schedule {
  self.outcome
}

///|
pub fn CompileProfile::readiness_checks(self : CompileProfile) -> Int64 {
  self.readiness_checks
}

///|
pub fn Graph::compile_profile(
  self : Graph,
  max_firings~ : Int32 = 100000,
) -> CompileProfile raise {
  let (outcome, readiness_checks) = self.schedule_counted(
    self.balance(max_firings~),
    self.configured_caps(),
  )
  { outcome, readiness_checks, }
}
