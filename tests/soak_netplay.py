#!/usr/bin/env python3
"""Soak: a long three-PC match (build-net, three peers on 127.0.0.1 in
rollback mode, each in a hidden OpenGL window, the 3-player config, p3 =
Daffy, Two views, Quick start), random play on every seat.

Not part of run_tests.py (it runs ~10 minutes of play). Each peer's own pad
drives its own seat. Checked every minute: every peer still answers, its
netplay tick advanced (a match that ended fails), no desync is reported, no own-view draw hit the watchdog, each peer draws only
its own seat's view and drew it during that minute, no frame took a second
or more and no GPU list looped (tests/bbt/frames.py); at the end the machine
digests of all three agree over the whole match, and the peers logged
digests well after the level load (a comparison of no ticks fails) and up
to near the newest digest any peer logged (a peer that stopped logging
fails; the Fighting Force session's rule, 256 ticks) and near the peers'
own ticks at the last check (all peers that stopped logging together fail).
Results: build-tests/out/soak_net/report.json.

Link: --lag MS (one-way delay added on every peer, the framework's link
simulator RNET_SIM_LATENCY_MS; both peers add theirs, so the round trip
grows by about 2x), --jitter MS (+/-, RNET_SIM_JITTER_MS) and --loss PCT
(dropped datagrams, RNET_SIM_LOSS_PCT), so rollback resimulates our hooks;
the report counts each peer's rollbacks. Digests of ticks a rollback
replayed are compared only as replayed (tests/bbt/net.py ROLLBACK). On
macOS the Mac is kept awake for the run (caffeinate).

Usage (repository root):
  python3 tests/soak_netplay.py [minutes] [--lag 40 --jitter 10 --loss 3]
"""
from __future__ import annotations

import argparse
import json
import os
import random
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bbt import config, frames  # noqa: E402
from bbt.client import pad  # noqa: E402
from bbt.game import LEVEL_GRANNY, Player, three_player_toml  # noqa: E402
from bbt.net import NetMatch, section_table  # noqa: E402

FEATS = {"p3": True, "bbt.own-view/two-views": True, "bbt.quick-start/quick-start": True}
SMALL_GL = {"PSX_GL_MAX_DIM": "2048", "PSX_GL_HIRES_WINDOW": "0", "SDL_AUDIODRIVER": "dummy"}
A3 = "bbt.third-character.p3-actor."
V = "bbt.own-view.two-views."
BUTTONS = ["up", "down", "left", "right", "cross", "square", "circle", "triangle"]
COMPARE_TAIL = 256      # ticks the last common digest may lag the newest one (peers quit apart)


class _Run:
    def __init__(self, client):
        self.client = client


def keep_awake():
    """macOS: keep the display and the system awake while this process runs
    (a sleeping Mac stretched a long run over the night in the Fighting Force
    session)."""
    tool = shutil.which("caffeinate")
    return subprocess.Popen([tool, "-u", "-d", "-i", "-w", str(os.getpid())]) if tool else None


def rollbacks(log: Path) -> int:
    text = log.read_text(encoding="utf-8", errors="replace") if log.is_file() else ""
    return sum(1 for line in text.splitlines() if "rb begin epoch=" in line or "rb follow epoch=" in line)


def match_problems(report: dict) -> list[str]:
    """Everything in a soak report that fails the soak (see the docstring)."""
    out = []
    early = not report.get("compared") or report.get("last_common_tick", 0) <= report.get("loaded_at", 0) + 100
    if early:
        out.append(f"{report.get('compared', 0)} ticks compared, the last at "
                   f"{report.get('last_common_tick', 0)}: no digests after the level load "
                   f"(~{report.get('loaded_at', 0)})")
    gap = report.get("newest_tick", 0) - report.get("last_common_tick", 0)
    if gap > COMPARE_TAIL:
        out.append(f"the comparison stops {gap} ticks before the newest digest a peer logged "
                   f"({report.get('newest_tick')}): a peer stopped logging")
    # The peers' own netplay ticks (the digests' time base) at the last check:
    # digests that stop together while the match goes on, or a match that
    # ended on every PC while the games run on (BUGS #69), are no pass
    # (outside review, 2026-12-15).
    rows = report.get("checks", [])
    ticks = [pr["tick"] for pr in rows[-1]["peers"] if pr.get("tick")] if rows else []
    if gap <= COMPARE_TAIL and not early and ticks and min(ticks) - report.get("last_common_tick", 0) > COMPARE_TAIL:
        out.append(f"the comparison stops at tick {report.get('last_common_tick')}, but every peer was "
                   f"at tick {min(ticks)} or later at the last check: the peers stopped logging digests")
    if report.get("digest_mismatches"):
        out.append(f"digests differ at ticks {report['digest_mismatches'][:5]}")
    # with the own view on, every peer draws its own seat's view every minute
    # (the soak stays in Granwich, where no hero is out; a peer whose hero
    # is out would watch a teammate's view instead)
    own_view = report.get("own_view", True)
    last_own: dict[int, int] = {}
    last_tick: dict[int, int] = {}
    for row in report.get("checks", []):
        for pr in row["peers"]:
            where = f"minute {row['minute']}, peer {pr['slot']}"
            if pr.get("desync"):
                out.append(f"{where}: desync {pr['desync']}")
            if "tick" in pr:                    # reports before 2026-12-15 lack it
                if not pr["tick"]:
                    out.append(f"{where}: no netplay tick (the match ended?)")
                elif pr["tick"] <= last_tick.get(pr["slot"], 0):
                    out.append(f"{where}: the match did not advance (tick {pr['tick']})")
                last_tick[pr["slot"]] = pr["tick"] or 0
            if pr.get("watchdog"):
                out.append(f"{where}: own-view watchdog {pr['watchdog']}")
            if own_view:
                if pr.get("other_views"):
                    out.append(f"{where}: drew another seat's view {pr['other_views']} times")
                if pr.get("own_view", 0) <= last_own.get(pr["slot"], 0):
                    out.append(f"{where}: its own view was not drawn")
                last_own[pr["slot"]] = pr.get("own_view", 0)
            out += frames.problems(pr.get("frame_times"), where)
    return out


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("minutes", nargs="?", type=int, default=10)
    ap.add_argument("--lag", type=int, default=0)
    ap.add_argument("--jitter", type=int, default=0)
    ap.add_argument("--loss", type=int, default=0)
    # To split a digest difference by feature (BUGS #48): Quick start's CD
    # speed (1 = authentic, no psx_mod_set_disc_speed), and the own view off.
    ap.add_argument("--cd-speed", type=int, default=0, help="Quick start cd_speed (default: the manifest's)")
    ap.add_argument("--no-own-view", action="store_true")
    a = ap.parse_args(argv)
    feats = dict(FEATS)
    if a.cd_speed:
        feats["bbt.quick-start/quick-start"] = {"enabled": True, "values": {"cd_speed": str(a.cd_speed)}}
    if a.no_own_view:
        feats["bbt.own-view/two-views"] = False
    minutes = a.minutes
    out = config.out_dir() / "soak_net"
    out.mkdir(parents=True, exist_ok=True)
    toml = three_player_toml(config.game_toml(), out / "game_3p.toml")
    rng = random.Random(8112026)
    env = dict(SMALL_GL)
    if a.lag:
        env.update(RNET_SIM_LATENCY_MS=str(a.lag), RNET_SIM_JITTER_MS=str(a.jitter), RNET_SIM_SEED="8112026")
    if a.loss:
        env["RNET_SIM_LOSS_PCT"] = str(a.loss)
    report = {"minutes": minutes, "lag_ms": a.lag, "jitter_ms": a.jitter, "loss_pct": a.loss,
              "cd_speed": a.cd_speed or "default", "own_view": not a.no_own_view, "checks": []}
    awake = keep_awake()
    with NetMatch(config.net_build(), "soak_net/match", [feats] * 3, toml=toml, window=True,
                  env=env) as m:
        host = m.peers[0]
        c, p = host.client, Player(_Run(host.client))
        assert c.wait_until(lambda: p.level() == 2, 6000, 2), "no language screen"
        c.wait_frames(200)
        assert p.language_to_title(), "no title"
        c.wait_frames(240); c.press(pad("start")); c.wait_frames(120)
        c.press(pad("cross")); c.wait_frames(60)
        c.press(pad("down")); c.wait_frames(30)
        c.press(pad("cross")); c.wait_frames(90)
        c.press(pad("cross"))
        assert c.wait_until(lambda: p.level() == LEVEL_GRANNY and p.players_ready(), 6000, 2), "no Granwich"
        loaded_at = c.frame()
        fts = {pe.slot: frames.FrameTimes(pe.client) for pe in m.peers}
        report["boot_frame_times"] = {pe.slot: fts[pe.slot].take() for pe in m.peers}
        assert c.wait_until(lambda: all(pe.client.counters().get(A3 + "spawned") for pe in m.peers), 900, 5)
        for _ in range(8):
            c.press(pad("cross")); c.wait_frames(150)
        for minute in range(minutes):
            for _ in range(60 * 60 // 20):                       # a minute of 20-frame steps
                for pe in m.peers:
                    pe.client.hold(pad(rng.choice(BUTTONS)))
                c.wait_frames(20)
            for pe in m.peers:
                pe.client.release()
            m.check_alive()
            row = {"minute": minute + 1, "level": p.level(), "peers": []}
            for pe in m.peers:
                k = {kk[len(V):]: v for kk, v in pe.client.counters().items() if kk.startswith(V)}
                st = pe.status()
                row["peers"].append({
                    "slot": pe.slot, "desync": st.get("desync"), "tick": st.get("tick"),
                    "own_view": k.get(f"local_view_{pe.slot}", 0),
                    "other_views": sum(k.get(f"local_view_{v}", 0) for v in range(3) if v != pe.slot),
                    "watchdog": pe.client.send({"cmd": "render_pass_stats"}).get("watchdog"),
                    "lives": pe.client.u8(0x800100A0),
                    "frame_times": fts[pe.slot].take(),
                })
            report["checks"].append(row)
            print(json.dumps(row), flush=True)
            (out / "report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    compared, bad = m.compare_digests()
    last_common = m.last_common_digest()
    report.update(compared=compared, digest_mismatches=bad[:20], loaded_at=loaded_at,
                  last_common_tick=last_common, newest_tick=m.newest_digest(),
                  rollbacks=[rollbacks(pe.log_path) for pe in m.peers],
                  differing=section_table([pe.log_path for pe in m.peers], bad))
    if awake:
        awake.terminate()
    (out / "report.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    problems = [line for slot, ft in report["boot_frame_times"].items()
                for line in frames.problems(ft, f"boot, peer {slot}")] + match_problems(report)
    worst = max((pr["frame_times"]["max_ms"] for row in report["checks"] for pr in row["peers"]), default=0)
    print(f"\n{compared} ticks compared up to {last_common}, {len(bad)} differ; "
          f"longest frame {worst / 1000:.2f} s; rollbacks per peer {report['rollbacks']}; "
          f"differing {report['differing']}; {len(problems)} problems", flush=True)
    for line in problems:
        print("  " + line, flush=True)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
