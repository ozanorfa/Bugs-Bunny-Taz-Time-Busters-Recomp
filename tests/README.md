# Tests

```sh
python3 tests/run_tests.py              # everything that can run here
python3 tests/run_tests.py unit disc    # the fast tiers (~20 s)
python3 tests/run_tests.py game -k daffy
```

Exit status: 0 passed, 1 failed, 77 nothing could run (all skipped). The
runner configures and builds the tests' own CMake project (`tests/`) into
`build-tests/` first (`--no-build` skips that). Output goes to
`build-tests/out/`: game logs, screenshots per stage, the temporary memory
cards and savestates of each run. Git ignores all of it.

The same tiers are registered with CTest:

```sh
cmake -S tests -B build-tests && cmake --build build-tests
ctest --test-dir build-tests -L unit --output-on-failure
```

Standard library only (Python 3.8+, 3.11+ also parses TOML with `tomllib`).
Nothing here is macOS-specific: paths go through `pathlib`, the game runs
through `subprocess`, executables are looked up with `.exe` on Windows and
in per-configuration folders of multi-config generators.

## Tiers

| Tier | Needs | What it covers |
|---|---|---|
| `c-unit` | a C compiler | `src/mods/bouze.c`, `donor.c`, `donor_tex.c`, `clone_res.c`, `retarget.c`, `mod_blocks.c` on synthetic data built by `tests/unit/synth.c`: the LZ decoder (literals, matches, long lengths, the longest match, stopping at the token count), header and record/tag grammar (offsets that wrap refused), donor extraction, the synthetic spin and its attach node, Taz's record patch and timing fixes, the scale patch, texture analysis and rebuild (CLUT bit 15, CLUT blocks that declare more rows than they carry), the VRAM map, the target pool, packing (uploaded VRAM only, one texture page per block) and the record patch; the animation picker, the model relocation (as the loader's FUN_8005BB84), the strip packing for the third actor (half-height blocks, records sampling the kept rows), the hold animation, and the third actor's own resource list (with native idle timing); the retargeting's angle / matrix math (Euler round trip, RotMatrix layout, bone alignment), a skeleton retargeted onto itself keeping its rotations, resampling to any length, a parent byte past the 64-node tables; the mods' fixed guest memory layout (BUGS #56) |
| `python-unit` | Python | `tools/bouze/` (decoder, record parser, keyframe parser) against the C code's synthetic level and spin, the ISO 9660 reader on synthetic 2048- and 2352-byte images, disc lookup from `game.toml` / `.cue`, the 3-player `game.toml` writer, `mods/state.toml` writing and restoring |
| `disc` | the player's disc (`game.toml` `[game] disc`) | it is the known dump (size, MD5); file layout; all 63 `.BZZ` files decode identically in C and Python and parse to their end marker; Daffy as the third actor's plugin extracts him from `LEVEL1/RETRY.BZZ` (model 19, his animations, the synthetic spin on node 39, the hold pose, his 3 texture blocks / CLUTs) and where they go in VRAM: every block at full height (the 16-row one in the strip, the two taller ones in the tall area below x = 512), records sampling inside their blocks (BUGS #25)
| `game` | `build-dev` (2 seats, `PSX_DEBUG_TOOLS=ON`); `build-p3` (`-DBBT_MAX_PLAYERS=5`) for the 3-player test; `build-net` (`-DPSX_NETPLAY=ON -DRNET_ENABLE_ICE=OFF -DBBT_MAX_PLAYERS=5`) for the netplay test; the disc | end to end through the debug server, see below |

The C tiers also run under AddressSanitizer and UndefinedBehaviorSanitizer
(clang or gcc; the disc tier then runs the probe the same way):

```sh
cmake -S tests -B build-tests-asan -DCMAKE_BUILD_TYPE=Debug \
  -DCMAKE_C_FLAGS="-fsanitize=address,undefined -fno-omit-frame-pointer" \
  -DCMAKE_EXE_LINKER_FLAGS="-fsanitize=address,undefined"
cmake --build build-tests-asan
build-tests-asan/bbt_unit_tests
python3 tests/run_tests.py disc --no-build --tests-build build-tests-asan
```

### Game tests

Each test module starts the game once, headless, on a free localhost port,
with a fresh memory-card folder (so no save and no savestate of yours is
used or touched), and plays from a cold boot like a person would. The
build's `mods/state.toml` is replaced by the features the test needs and
put back afterwards (also after an interrupted run). The features on by
default (Quick start, the own view, the third player) are written as off
unless the test names them, and a named feature keeps the options the
tests were written with (third player appear "always", own view offline
"split", Quick start language "ask", skip_title and auto_players off),
so each test runs exactly the selection it names (`tests/bbt/game.py`
`state_toml`; `"_defaults": True` keeps the manifests' defaults). The tests refuse to
run against `build-release`, which holds your own mod selection
(`BBT_ALLOW_RELEASE=1` overrides).

- `test_game_stock.py` — every feature off: language screen, title,
  TWO PLAYERS (with pad 2 connected), Granwich with Bugs as P1 and Taz as
  P2, each pad moves only its own character, Taz keeps his own animations,
  no plugin activity.
- `test_game_p3.py` — the third player (feature `p3`, `build-p3` with a
  3-player `game.toml`): with the multitap on port 2 the 2-player game
  still works (pad 2 = tap slot A); the plugin's third record follows seat
  2 in the game's bit order once per game frame (driven with
  `{"cmd":"mod_cmd","name":"bbt.p3"}`); a third actor (Taz's copy drawn as
  Daffy) is spawned next to Taz with its own resources while Bugs and
  Taz keep theirs; his textures are in free VRAM at full height (pixel
  hashes from `{"cmd":"mod_cmd","name":"bbt.p3actor"}`) and he is drawn
  with them; seat 2 drives only him; ✕ □ ○ △ land him on the floor
  drawn; level jumps replace him; a savestate
  brings it back; random play on all three seats keeps the game running.
  Phase 5: a real hit (2 damage) brings in the third player's own HUD
  panel (sprites 15 / 16) under Bugs' panel, its bar blinks while the hit's
  invincibility runs and ends at 4/6 of 80 pixels, Bugs' panel does not
  move, the panel slides out and the invincibility ends.
- `test_game_quickstart.py` — Quick start (`bbt.quick-start`, defaults):
  no logo levels and the language screen at once; START GAME reaches
  Granwich without the intro ever running; afterwards both pads move their
  character, the HUD has set itself up, no cinema bars, the pause screen
  opens and closes; a level jump takes less than half the stock 470 frames
  at the default 2x CD speed. With skip_logos off the logos are shown.
- `test_game_ownview.py` — the engine's own two views (feature
  "Own view for every player", id `two-views`; formerly "Two views", experiment
  `bbt.own-view` "two-views", with Quick start): Granwich runs with the
  view count 2, view 0 follows Bugs and view 1 Taz, each pad moves only its
  own character, and every frame that draws the world sets the top-half and
  the bottom-half draw area (GP0 dump, `gpu_frame_dump`). Each view has a
  single-player camera: Taz walks more than 6000 units from Bugs (stock 2P
  freezes him at about 3050), each camera looks at its own player, and each
  pad's "up" turns its character to its own camera's forward direction.
  While two views run, the game presents from the main loop (frame wrap),
  not from its VSync callback, and still makes a frame every 2 vblanks
  while both players run (game.toml `[timing]` cycle scale gated on the
  view count).
- `test_game_ownview3.py` — three views (build-p3, 3-player game.toml, the
  third player "p3" + the own view + Quick start): the view count becomes 3,
  the views follow Bugs, Taz and the third actor with single-player
  cameras, seat 2 turns the third actor to camera 2's forward, the game
  keeps ≥ 0.44 frames per vblank with everyone running, the shared
  Actor_Update feature is activated implicitly, and the third actor's own
  sounds (sound slot table 0x80093274) keep the master volume when it is
  farther than 0x1000 from Bugs' and Taz's cameras. A hit brings in its HUD
  panel at the top centre of each 72-line band (the same check as in
  `test_game_p3.py`, `check_p3_panel`; screenshot `4b_hud_panel.png`); its
  invincibility then ends, so the next test can kill it. Its death (a hit put in
  RAM) leaves Taz and the lives alone and takes it out (not listed); after
  Bugs and Taz both go down and the team respawns (a life lost) it is back
  next to Taz with full health and moves again. A second run
  (EnemiesSeeTheThirdPlayer) jumps to TRCA01: a Transylvania enemy (model
  635) ignores the third player while the codes 4-7 rule is off (debug
  command `ref-third off`) and chases and hits it once it is on.
- `test_game_daffy.py` — Daffy as the third character (`p3`, build-p3): his donor is prepared (textures, 40+
  retargeted moves, image under 0x1E000 bytes), he spawns, running and
  jumping play the retargeted animations from the mod image and move him,
  he lands drawn, his HUD panel and the hit rule work (`check_p3_panel`),
  and a deadly hit takes him out. His attack (□, Taz's spin) plays Bugs'
  attack from the mod image, sets the attack state, attaches no tornado and
  is drawn (`spin_drawn`); his moves start only Bugs' sounds (the sound
  slots in the per-frame RAM ring), and with sounds = "quiet" none of
  Taz's or Bugs' (a run of its own).
- `test_game_quickstart.py` also walks Quick start's menus (its default
  options): no language screen, the main menu at once; with pad 2 in the
  game's ONE / TWO PLAYERS page asks (and △ goes back the game's own
  way); without pad 2 NEW GAME goes straight to START GAME with one
  player and △ back to the main menu; Granwich in that mode; the French
  option.
- `test_game_defaults.py` — nothing selected (the manifests' defaults,
  offline, 3-player config): Quick start goes straight to the main menu
  (with pad 2 in, the game asks ONE / TWO PLAYERS), skips the logos and
  the intro,
  the third player does not appear without a controller for seat 3,
  one PC keeps the game's shared screen, and the Turkish flag is off. `OfflineJoin`: with Player 3 set
  to the keyboard but no key pressed there is no Daffy; after a Player 3
  key press during the level he comes at once, next to Taz, moves with
  seat 3's input, and is there again at the next level start. `Defaults` test_2: every
  `bbt.*` function override is armed and none counted a guard miss
  (`func_override` debug command): after a framework update or a
  regenerate, a hook whose guard words no longer match silently stops
  working, and this test names it. test_3: the game polls the buttons
  (0x42) every frame and sends no DualShock config command (0x43..0x4F)
  over 100 frames (`DebugClient.pad_commands`, from the debug server's
  `sio_trace`). On psxrecomp v0.3.7 without `[controller] lock_mode` the
  game's pad driver loops the DualShock detection and short presses are
  lost (BUGS #49).
- `test_game_net.py` — netplay with our mods (`build-net`): two headless
  peers on 127.0.0.1 in a rollback match (`--netplay`, `PSX_NET_MODE=rollback`),
  each from a folder of its own under `build-tests/out/net-*/` (a link to
  the executable, its own `mods/`), so the build's `mods/state.toml` is not
  used. Both on the Turkish flag (`bbt.decor`): the host plays into
  Granwich, the mod is active on both peers, and the machine digests both
  logged every 32 ticks agree. One peer with the mod and one without: the
  match never starts ("LAN content differs between peers"; from psxrecomp
  6cf17f85 on, through the host-profile agreement: a peer may end with
  "host_profile_remote_rejected" while the other returns to the lobby). Both on Quick
  start and the flag: they act alike on both peers and the digests agree. Both on
  Quick start and the own view, each in a hidden OpenGL window
  (`NetMatch(window=True)`, GL scale capped at 2x with `PSX_GL_MAX_DIM`):
  each peer draws its own player's view full screen
  (`psx_mod_render_local_view`, counters `local_view_0` / `local_view_1`),
  none refused, the authoritative frame (`screenshot`) still split and the
  presented one (`screenshot_hires`) not (row brightness, `bbt/png.py`),
  digests equal. Three peers (host as relay, `NetMatch` with three feature
  sets) on the third character and Quick start with a 3-player game.toml:
  the third actor spawns on every peer, the third peer's own pad (seat 2)
  drives it the same way everywhere, digests equal; the same with Daffy
  (each peer builds his moves from its disc: SHA-256-identical images). Three peers on the
  third character + the own view in hidden windows: each peer draws its own
  seat's view (`local_view_0/1/2`), no watchdog, no split shown, digests
  equal. Two peers with the own view after Bugs is down (a hit put in RAM on
  both, so no digest check): Taz is player 1, the guest draws Taz (view 0)
  and the host, whose Bugs is out, his teammate Taz (`local_view_teammate`).
  About 4.5 min in all.
- `test_game_lanroom.py` — a LAN room through the real launcher (`build-net`;
  on macOS it keeps the display awake with `caffeinate`, the launchers stall
  while it sleeps):
  two launchers driven by recomp-ui's script hook (`LNG_SCRIPT`, hidden
  windows), host Host Lobby -> Create Lobby, guest Join Direct
  127.0.0.1:7777, host PLAY. The host selected the Turkish flag and Quick
  start, the guest nothing: both run the host's mods, the digests agree,
  and the guest's own selection is unchanged. Click positions are for the
  1100x750 launcher layout; when the launcher's layout changes, update them
  from the screenshots in `build-tests/out/lanroom/`. About 75 s.

Long soaks, run by hand (not by `run_tests.py`):

- `python3 tests/soak_level_tour.py [first last]` — every level id with
  Daffy, three views and Quick start: level jump, ~20 s of random play on
  three seats, spawn / error counters / speed per level, frame times
  (p50 / p95 / p99 / max, `tests/bbt/frames.py`) and the largest GPU list,
  a screenshot; restarts the game when a level does not load or 2-player
  mode is lost. It fails on a game that did not boot or stopped answering
  (also while going back to level 4 after an id that did not load), a
  played level without the third character, error counters, overwritten
  textures, a frame of 1 s or more, or a GPU list that loops; an id that
  does not load is no failure. `--window` runs a hidden OpenGL window with
  the players' renderer settings instead of headless, for real frame times.
  Report: `build-tests/out/soak_tour/report.json`. ~1 hour for 4-70.
- `python3 tests/soak_netplay.py [minutes]` — three netplay peers with
  their own views, random play on every peer's own pad; checks every minute
  (desync, watchdog, each peer drew its own view and only that, no frame of
  1 s or more, no looping GPU list, each peer's netplay tick advanced) and
  the digests at the end (it fails when the peers logged no digests well
  after the level load, or stopped logging before the newest digest or
  before their own ticks at the last check)
  (rollback-aware: a digest from a tick that was later replayed is not
  compared). `--lag MS --jitter MS --loss PCT` run it over the framework's
  link simulator (`RNET_SIM_*`), so rollbacks really happen; the report
  counts them; for the differing ticks the report also tabulates which
  digest sections differ and which peer is the odd one out. `--cd-speed N`
  sets Quick start's CD speed and `--no-own-view` turns the own view off,
  to split a difference by feature (BUGS #48). Report:
  `build-tests/out/soak_net/report.json`. On macOS
  both soaks keep the Mac awake (`caffeinate`).

`test_game_lanroom.py` also has `test_three_pcs_in_one_room`: three
launchers in one LAN room with the 3-player config, two guests by Direct IP,
the host's plan (Daffy appearing because seat 3 is taken, the own view,
Quick start) on all three, each PC its own view, digests equal, and each
guest's copy of the match card equal to the host's; and
`test_two_pcs_in_a_three_seat_room`: the shipped setup with two players
and nothing selected: the match starts with two of three seats, Quick
start is on, no third player appears, each PC its own view, digests
equal.

A game test takes 2–4 minutes (headless runs at ~74 frames/s; a cold boot to
Granwich is ~5,000 frames). Screenshots of every stage are in
`build-tests/out/<module>/` for a look when something fails.

## Rules for new tests

- No game data in the repository: tests may read the player's disc at run
  time, and may only compare sizes, counts, positions and hashes. Test
  output stays under `build-tests/`.
- Expected values come from facts verified in Ghidra or in the running
  game; say where in a comment.
- A test must be able to fail. The C unit tests were checked by running
  them against deliberately broken copies of the mod code (each mutation
  must make a test fail).
- Do not drive a host controller from a test; third-player input goes
  through the seat state netplay synchronizes (see `third_player.c`).
