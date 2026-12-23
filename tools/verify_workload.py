"""Run pinned independent fixtures. No downloads, no publishing or package install."""
import argparse
import csv
import hashlib
import io
import json
import subprocess
import zipfile
from collections import Counter, deque
from datetime import datetime, timedelta
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "_build"
if not __debug__:
    raise RuntimeError("Python assertions must be enabled")


def fixture(name, sha256):
    path = BUILD / name
    if not path.is_file():
        raise SystemExit(f"Missing {path}. See docs/workloads.md for download instructions.")
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != sha256:
        raise ValueError(f"{name} changed. Review provenance before updating fixture.")
    return raw


def application():
    xml = fixture("mp3.xml", "d62b34549169d84a13bc4310c653e2c0aca1cfd2e5e4fa3c3ac73f8e87638bc0")
    app = ET.fromstring(xml).find("applicationGraph")
    graph = app.find("sdf")
    actors = graph.findall("actor")
    names = [a.get("name") for a in actors]
    ports = {(a.get("name"), p.get("name"), p.get("type")): int(p.get("rate"))
             for a in actors for p in a.findall("port")}
    edges = []
    for ch in graph.findall("channel"):
        src, dst = ch.get("srcActor"), ch.get("dstActor")
        edges.append([names.index(src), names.index(dst),
                      ports[src, ch.get("srcPort"), "out"], ports[dst, ch.get("dstPort"), "in"],
                      int(ch.get("initialTokens", "0"))])
    costs = {a.get("actor"): int(a.find("processor[@type='arm']/executionTime").get("time"))
             for a in app.findall("sdfProperties/actorProperties")}
    assert len(names) == 14 and len(edges) == 21
    return names, edges, [costs[name] for name in names]


def energy():
    data = fixture("energy.zip", "2fccf354445d886e7917620b0195db1f3e3e34d5a067a93b844694a4c561255a")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        rows = list(csv.DictReader(io.StringIO(z.read("energydata_complete.csv").decode())))
    times = [datetime.fromisoformat(row["date"]) for row in rows]
    assert len(times) == 19735
    assert all(b - a == timedelta(minutes=10) for a, b in zip(times, times[1:]))
    return [int(row["Appliances"]) for row in rows]


def verify_app(result, edges, costs):
    cycles, order, peaks, events, replay, bounds = result
    # One Huffman firing fixes the primitive vector. Each stereo firing
    # emits 96 blocks per branch. Each alias reduction consumes three.
    expected = [1, 2, 2, 2, 2, 2] + [64, 192, 192, 2] * 2
    assert cycles == expected and len(order) == len(events) == sum(expected)
    assert [Counter(order)[i] for i in range(14)] == expected
    assert len(peaks) == len(edges)
    assert replay == [order[i] for i in sorted(range(len(order)), key=lambda i: (events[i][1], i))]
    last = {}
    workers = [[], []]
    # Independent token-by-token replay. Record the producing event of
    # each token and the releasing event of every initially free slot.
    tokens = [deque([-1] * e[4]) for e in edges]
    slots = [deque([-1] * (peak - e[4])) for peak, e in zip(peaks, edges)]
    maxima = list(map(len, tokens))
    critical = []
    for i, actor in enumerate(order):
        worker, start, finish = events[i]
        assert worker in (0, 1) and start >= 0 and finish - start == costs[actor]
        workers[worker].append((start, finish))
        deps = {last.get(actor, -1)}
        for j, (src, dst, prod, cons, _) in enumerate(edges):
            if dst == actor:
                deps.update(tokens[j].popleft() for _ in range(cons))
                slots[j].extend([i] * cons)
            if src == actor:
                deps.update(slots[j].popleft() for _ in range(prod))
                tokens[j].extend([i] * prod)
                maxima[j] = max(maxima[j], len(tokens[j]))
        deps.difference_update((-1, i))
        assert all(events[p][2] <= start for p in deps)
        critical.append(max((critical[p] for p in deps), default=0) + costs[actor])
        last[actor] = i
    for jobs in workers:
        jobs.sort()
        assert all(a[1] <= b[0] for a, b in zip(jobs, jobs[1:]))
    assert maxima == peaks and list(map(len, tokens)) == [e[4] for e in edges]
    work = sum(costs[i] for i in order)
    assert bounds == [max(max(critical), (work + 1) // 2), max(t[2] for t in events)]
    print(f"SDF3 MP3: {len(order)} firings, {sum(peaks)} slots, work {work}, "
          f"critical {max(critical)}, lower bound and makespan {bounds}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repeats", type=int, default=64)
    args = parser.parse_args()
    if not 1 <= args.repeats <= 256:
        parser.error("repeats must be 1..256")
    names, edges, costs = application()
    samples = energy()
    payload = dict(names=names, edges=edges, costs=costs, samples=samples, repeats=args.repeats)
    run = subprocess.run(["node", BUILD / "js/release/build/examples/workload/workload.js"],
                         input=json.dumps(payload), text=True, stdout=subprocess.PIPE,
                         check=True, timeout=180)
    lines = list(map(json.loads, run.stdout.splitlines()))
    verify_app(lines[:6], edges, costs)
    result, (steps, rss), elapsed = lines[6:]
    hours, days = [[sum(samples[i:i+n]) for i in range(0, len(samples)-n+1, n)]
                   for n in (6, 144)]
    assert result == [hours, days, samples[-1:], hours[-1:]]
    assert sum(days) + hours[-1] + samples[-1] == sum(samples)
    assert steps == args.repeats * (len(samples) + len(hours) + len(days))
    print(f"UCI: {len(samples)} samples, {len(hours)} hours, {len(days)} full windows, "
          f"first {days[0]} Wh, tail {hours[-1]} + {samples[-1]} Wh")
    print(f"{steps} firings in {elapsed:.2f} ms, Node process peak RSS {rss} KiB")


if __name__ == "__main__":
    main()
