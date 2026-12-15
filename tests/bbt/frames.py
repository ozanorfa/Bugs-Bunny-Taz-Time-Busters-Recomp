"""Frame times and GPU list sizes of a running game, from its debug server,
for the soaks (tests/soak_level_tour.py, tests/soak_netplay.py).

- `frame_wall_ring` (psxrecomp docs/HOST_WALL_TIME_RINGS.md): the host wall
  time of every guest frame; the ring keeps the newest 131072 frames.
- `dma_state` gpu_ot: the largest GPU linked list so far. The framework's
  list walk stops after 0x40000 nodes, so a list that loops onto itself
  shows as that many and freezes one frame for seconds (found by the Metal
  Slug X project; NOTES.md "Frame-time check"). The maximum is kept for the
  whole process and never reset (psxrecomp dma.c ~259), so a ring is blamed
  only on the window in which the maximum rose (the Metal Slug X session's
  catch: otherwise every later level would be named too).

Every frame gap counts: no gap is taken for a pause (a "pause" class hid a
5 s freeze in the Pink Panther project's play logger). A run with no frame
data fails too.

A frame of a second or more matters for netplay: a match ends when a peer
hears nothing for PSX_NET_LIVENESS_MS (1.5 s by default, 5 s in the start
files), and with three or more peers a 1 s stall of one peer already ended
a match (BUGS #61, #69). A sleeping Mac also shows as one long frame.
"""
from __future__ import annotations

import math

RING_NODES = 0x40000      # the list walk's limit: a list this long loops
LONG_MS = 100             # frames listed by number in a report
STALL_MS = 1000           # a frame this long fails a soak


def percentile(sorted_ms: list[float], q: float) -> float:
    """Nearest-rank percentile of an ascending list (0 when empty)."""
    if not sorted_ms:
        return 0.0
    k = max(0, min(len(sorted_ms) - 1, math.ceil(q / 100.0 * len(sorted_ms)) - 1))
    return sorted_ms[k]


def summarize(deltas: list[tuple[int, float]], nodes_max: int | None = None,
              nodes_rose: bool = True) -> dict:
    """[(frame, ms since the previous frame)] -> the report's frame-time entry.
    nodes_max: the process's largest GPU list so far; nodes_rose: whether
    that maximum rose during this window."""
    ms = sorted(d for _, d in deltas)
    out = {
        "frames": len(ms),
        "p50_ms": round(percentile(ms, 50), 1),
        "p95_ms": round(percentile(ms, 95), 1),
        "p99_ms": round(percentile(ms, 99), 1),
        "max_ms": round(ms[-1], 1) if ms else 0.0,
        "long": [[f, round(d)] for f, d in deltas if d >= LONG_MS][:20],
    }
    if nodes_max is not None:
        out["gpu_nodes_max"] = nodes_max
        out["gpu_nodes_rose"] = nodes_rose
    return out


def problems(ft: dict | None, where: str) -> list[str]:
    """What in one frame-time entry fails a soak."""
    if not ft:
        return []
    out = []
    if not ft.get("frames"):
        out.append(f"{where}: no frame times (the frame ring gave nothing)")
    if ft.get("max_ms", 0) >= STALL_MS:
        out.append(f"{where}: a frame of {ft['max_ms'] / 1000:.1f} s")
    if ft.get("gpu_nodes_max", 0) >= RING_NODES and ft.get("gpu_nodes_rose", True):
        out.append(f"{where}: a GPU list of {ft['gpu_nodes_max']} nodes (loops onto itself)")
    return out


class FrameTimes:
    """Reads the frames since the previous `take()`."""

    def __init__(self, client):
        self.client = client
        self.next = 0
        self.prev: tuple[int, int] | None = None   # (frame, wall us) of the last frame read
        self.nodes_before = 0                       # the GPU list maximum at the previous take

    def take(self) -> dict:
        deltas: list[tuple[int, float]] = []
        while True:
            r = self.client.send({"cmd": "frame_wall_ring", "from": self.next, "n": 4000})
            f, stride = r["f"], r["stride"]
            rows = [(f[i], f[i + 1]) for i in range(0, len(f), stride)]
            for frame, wall_us in rows:
                if self.prev and frame == self.prev[0] + 1:
                    deltas.append((frame, (wall_us - self.prev[1]) / 1000.0))
                self.prev = (frame, wall_us)
            if len(rows) < 4000:
                self.next = r["total"]      # read up to the newest frame
                break
            self.next = r["from"] + len(rows)
        ot = self.client.send({"cmd": "dma_state"}).get("gpu_ot") or {}
        nodes = ot.get("nodes_max")
        rose = nodes is not None and nodes > self.nodes_before
        if nodes is not None:
            self.nodes_before = max(self.nodes_before, nodes)
        return summarize(deltas, nodes, rose)
