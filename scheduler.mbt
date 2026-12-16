///|
priv struct RuleGraph {
  remaining : Map[String, Int32]
  dependents : Map[String, Array[String]]
}

///|
fn RuleGraph::new(rules : Array[Rule]) -> RuleGraph {
  let remaining = Map([])
  let dependents : Map[String, Array[String]] = Map([])
  for r in rules {
    remaining[r.id] = r.dependencies.length()
    for dependency in r.dependencies {
      match dependents.get(dependency) {
        Some(users) => users.push(r.id)
        None => dependents[dependency] = [r.id]
      }
    }
  }
  { remaining, dependents, }
}

///|
fn RuleGraph::advance(
  self : RuleGraph,
  finished : String,
  ready : (String) -> Unit,
) -> Unit {
  if self.dependents.get(finished) is Some(users) {
    for dependent in users {
      let pending = self.remaining[dependent] - 1
      self.remaining[dependent] = pending
      if pending == 0 {
        ready(dependent)
      }
    }
  }
}

///|
fn compare_ready(a : Rule, b : Rule) -> Int32 {
  let order = a.priority.compare(b.priority)
  if order == 0 {
    a.id.compare(b.id)
  } else {
    order
  }
}

///|
/// Validate the complete graph before any checks run; selection includes prerequisites.
pub fn Registry::plan(
  self : Registry,
  selected~ : Array[String] = [],
) -> Array[Rule] raise DoctorError {
  let pending = self.list().filter(r => r.enabled)
  let registered = Map([])
  for rule in self.rules {
    registered[rule.id] = rule.enabled
  }
  for r in pending {
    for dep in r.dependencies {
      match registered.get(dep) {
        None => raise DoctorError("unknown prerequisite: \{dep}")
        Some(enabled) =>
          if !enabled {
            raise DoctorError("disabled prerequisite: \{dep}")
          }
      }
    }
  }
  // The core priority queue pops the greatest item. Reverse the comparison
  // without negating user priorities, which can span all of Int32.
  pending.sort_by(compare_ready)
  let indices = Map([])
  let graph = RuleGraph::new(pending)
  let ready : @priority_queue.PriorityQueue[Int32] = @priority_queue.from_array([],
  )
  for i, r in pending {
    indices[r.id] = i
    if r.dependencies.is_empty() {
      ready.push(-i)
    }
  }
  let ordered : Array[Rule] = []
  while ready.pop() is Some(index) {
    let r = pending[-index]
    ordered.push(r)
    graph.advance(r.id, id => ready.push(-indices[id]))
  }
  if ordered.length() != pending.length() {
    raise DoctorError("dependency cycle detected")
  }
  if selected.is_empty() {
    return ordered
  }
  let wanted : Map[String, Bool] = Map([])
  for id in selected {
    if !indices.contains(id) {
      raise DoctorError("unknown or disabled selection: \{id}")
    }
    wanted[id] = true
  }
  for i = ordered.length() - 1; i >= 0; i = i - 1 {
    let r = ordered[i]
    if wanted.contains(r.id) {
      for dep in r.dependencies {
        wanted[dep] = true
      }
    }
  }
  ordered.filter(r => wanted.contains(r.id))
}

///|
pub struct Cancellation {
  priv mut cancelled : Bool
  priv changed : @cond_var.Cond
}

///|
pub fn Cancellation::new() -> Cancellation {
  { cancelled: false, changed: @cond_var.Cond(), }
}

///|
pub fn Cancellation::cancel(self : Cancellation) -> Unit {
  self.cancelled = true
  self.changed.broadcast()
}

///|
/// Keep up to jobs checks in flight and return results in plan order.
/// Async callbacks must yield: CPU-bound infinite callbacks cannot be preempted.
pub async fn Registry::run(
  self : Registry,
  ctx : Context,
  selected~ : Array[String] = [],
  cancellation~ : Cancellation = Cancellation::new(),
  budget_ms~ : Int32 = 120000,
  jobs~ : Int32 = 1,
) -> Array[DiagnosticResult] {
  if budget_ms < 1 || budget_ms > 3600000 {
    raise DoctorError("invalid run budget")
  }
  if jobs < 1 || jobs > 32 {
    raise DoctorError("invalid concurrency limit")
  }
  let plan = self.plan(selected~)
  let graph = RuleGraph::new(plan)
  // Parallel completions can release a high-priority rule earlier than the
  // serial plan predicts. Keep the plan only for reporting and rank the
  // current ready queue independently.
  let by_priority = plan.copy()
  by_priority.sort_by(compare_ready)
  let indices = Map([])
  let ready : @priority_queue.PriorityQueue[Int32] = @priority_queue.from_array([],
  )
  for i, r in by_priority {
    indices[r.id] = i
    if r.dependencies.is_empty() {
      ready.push(-i)
    }
  }
  let start = @async.now()
  let outcomes : Map[String, DiagnosticResult] = Map([])
  let completed : @aqueue.Queue[DiagnosticResult] = @aqueue.Queue(
    kind=Blocking(jobs),
  )
  @async.with_task_group(group => {
    let mut running = 0
    while outcomes.length() < plan.length() {
      while running < jobs && ready.pop() is Some(index) {
        let r = by_priority[-index]
        let blocked = r.dependencies
          .iter()
          .any(id => {
            match outcomes[id].finding.status {
              Passed | Warning => false
              _ => true
            }
          })
        group.spawn_bg(() => {
          let result = execute_rule(
            r,
            ctx,
            cancellation,
            blocked,
            budget_ms.to_int64() - (@async.now() - start),
          )
          completed.put(result)
        })
        running += 1
      }
      let result = completed.get()
      running -= 1
      outcomes[result.rule_id] = result
      graph.advance(result.rule_id, id => ready.push(-indices[id]))
    }
  })
  plan.map(r => outcomes[r.id])
}

///|
async fn execute_rule(
  r : Rule,
  ctx : Context,
  cancellation : Cancellation,
  blocked : Bool,
  remaining : Int64,
) -> DiagnosticResult {
  let began = @async.now()
  let result = if cancellation.cancelled {
    finding(Skipped, "cancelled", "Run was cancelled")
  } else if remaining <= 0L {
    finding(Skipped, "budget_exhausted", "Run budget exhausted")
  } else if blocked {
    finding(Skipped, "dependency_blocked", "A prerequisite did not pass")
  } else {
    let budget_deadline = remaining <= r.timeout_ms.to_int64()
    let timeout = if budget_deadline {
      remaining.to_int()
    } else {
      r.timeout_ms
    }
    try {
      match
        @async.with_timeout_opt(timeout, () => {
          @async.any([
            () => {
              while !cancellation.cancelled {
                cancellation.changed.wait()
              }
              finding(Skipped, "cancelled", "Run was cancelled")
            },
            () => (r.execute)({ ..ctx, facts: ctx.facts.copy(), }),
          ])
        }) {
        Some(value) => value
        None if budget_deadline =>
          finding(Skipped, "budget_exhausted", "Run budget exhausted")
        None =>
          finding(
            Error,
            "timeout",
            "Rule exceeded its deadline",
            remediation="Check the target and retry with a bounded timeout",
          )
      }
    } catch {
      err => {
        if @async.is_being_cancelled() {
          raise err
        }
        finding(
          Error,
          "execution_error",
          "Rule execution raised an error",
          remediation="Check platform capabilities and target access",
        )
      }
    }
  }
  {
    rule_id: r.id,
    category: r.category,
    severity: r.severity,
    finding: result,
    duration_ms: @async.now() - began,
  }
}
