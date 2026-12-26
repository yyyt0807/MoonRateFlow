"""Verify the actual local ZIP, then exercise only its public API offline."""
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import tempfile
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
moon = shutil.which("moon") or str(Path.home() / ".moon/bin/moon.exe")
env = os.environ.copy()
if not __debug__:
    raise RuntimeError("Enable Python assertions")
if os.name == "nt":
    for tool in ("moonc", "moonfmt", "mooninfo"):
        exe = root / "_build/windows-path-shims" / (tool + ".exe")
        if exe.exists():
            env[tool.upper() + "_OVERRIDE"] = str(exe)


def run(*args, cwd=root):
    subprocess.run([moon, *args], env=env, cwd=cwd, check=True, timeout=180)


run("package", "--frozen")
manifest = (root / "moon.mod").read_text(encoding="utf-8")
module = re.search(r'^name = "([\w-]+/[\w-]+)"', manifest, re.M)[1]
version = re.search(r'^version = "([0-9.]+)"', manifest, re.M)[1]
archive = root / "_build/publish" / f"{module.replace('/', '-')}-{version}.zip"
with tempfile.TemporaryDirectory(dir=root / "_build", prefix="verify-") as folder:
    work = Path(folder)
    package = work / "package"
    with ZipFile(archive) as z:
        names = z.namelist()
        assert len(names) == len(set(n.casefold() for n in names))
        assert {"moon.mod", "LICENSE", "README.md", "timing.mbt", "deployment.mbt",
                "placement.mbt", "deadline_search.mbt", "atomic_run.mbt", "examples/edge_batches/main.mbt"} <= set(names)
        for name in names:
            assert not name.startswith("/") and "\\" not in name and ":" not in name
            assert not set(PurePosixPath(name).parts) & {
                "..", ".git", ".local", ".mooncakes", ".github", "tools", "_build"}
            assert not any(w in name for w in ("申报书", "报告", ".exe", ".zip", ".xml", ".csv"))
            assert z.read(name) == (root / name).read_bytes(), name
        z.extractall(package)
    run("check", "--target", "all", "--deny-warn", cwd=package)
    run("run", "examples/edge_batches", "--deny-warn", cwd=package)
    consumer = work / "consumer"
    consumer.mkdir()
    (work / "moon.work").write_text('members = ["./package", "./consumer"]\n', encoding="utf-8")
    (consumer / "moon.mod").write_text(
        'name = "local/flow_consumer"\nversion = "0.0.1"\n'
        f'import {{ "{module}@{version}" }}\n', encoding="utf-8")
    (consumer / "moon.pkg").write_text(
        f'import {{ "{module}" @flow }}\npkgtype(kind: "executable")\n', encoding="utf-8")
    (consumer / "main.mbt").write_text('''fn main raise {
  let d = @flow.Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0,1,2,3,capacity=4))
  let g = d.freeze()
  assert_true(g.fit_budget(3L) is @flow.BudgetImpossible(_))
  guard g.fit_budget(4L) is @flow.Optimal(p,_) else { abort("expected fit") }
  assert_eq(p.order(),[0,0,1,0,1])
  assert_eq(p.buffer_layout([4],[4]).bytes,16L)
  let dag = p.event_dag()
  guard dag.fit_deadline([1,1,1,1,1],5L,2) is @flow.Meets(t,true) else { abort("deadline") }
  assert_eq(t.slack(5L),[0L,0L,0L,0L,0L])
  let m : @flow.Machine[Int] = @flow.Machine::new(p,[[]])
  ignore(m.step((_,_) => Ok([[1,2]])))
  let wire = m.checkpoint().encode(x => Ok(Bytes::make(1,x.to_byte())))
  let restored = @flow.decode_checkpoint(wire[:], b => Ok(b[0].to_int()))
  assert_eq(restored.checkpoint().steps_to_resume(t.execution_plan()),0)
  assert_true(dag.search_deadline([1,1,1,1,1],5L,2) is @flow.Feasible(_,_))
  let switched = restored.checkpoint().resume_on(t.execution_plan())
  let reject : Array[@flow.Handler[Int]] = [(_,_) => Ok([[3,4]]), (_,_) => Err("reject")]
  assert_true(try { ignore(switched.run_atomic(reject[:],2,copy_token=x => x));false }
              catch { @flow.ActorRejected(1,_) => true; _ => false })
  assert_eq(switched.contents(0),[1,2])
  assert_eq(switched.position(),1)
  let good : Array[@flow.Handler[Int]] = [
    (f,_) => if f.step() == 1 { Ok([[3,4]]) } else { Ok([[5,6]]) },
    (f,xs) => if xs[0] == (if f.step() == 2 { [1,2,3] } else { [4,5,6] }) {
      Ok([])
    } else { Err("FIFO order") },
  ]
  assert_eq(switched.run_atomic(good[:],4,copy_token=x => x),4)
  assert_eq(switched.periods(),1UL)
  assert_eq(switched.contents(0),[])
}
''', encoding="utf-8")
    for backend in ("wasm-gc", "wasm", "js", "native"):
        run("run", ".", "--target", backend, "--deny-warn", cwd=consumer)
        print("Consumer passed", backend, flush=True)
print(f"Checked {len(names)} ZIP members against workspace: {archive.name}")
