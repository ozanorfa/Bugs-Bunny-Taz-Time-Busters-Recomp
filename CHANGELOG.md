# Changelog

The notable changes, newest first.

A version is the netplay compatibility number, `0.<N>.0`. It lives in
`VERSION` and in every `bbt.*` mod package, and it is raised whenever a change
alters what the game does. Every player in a match needs the same version: the
room refuses a guest whose packages are another version. A version marked
**players' ZIP** was given to players.

## 0.6.0 — not yet given to players

### Added
- **Player 3 joins at any time on one PC.** When Player 3 presses a button,
  Daffy comes next to Taz at once, also in the middle of a level. Before, he
  came only at the next level start.
- **Daffy comes back on his own.** 5 seconds after he is out he returns next
  to Taz (or next to Bugs if Taz is out), with full health and no life lost.
  A new option, "When Daffy is out", keeps the game's rule for Bugs and Taz
  instead: he waits until the team comes back.
- **A package brings Daffy back too.** In the original game a package
  revives an out player 2; now it also revives an out third player.
- **One file to send after a test.** The desktop shortcut starts
  `windows\Play_with_log.bat`. When the game closes, it puts the game's log,
  its last-run report, the installed version and, after a crash, the crash
  note into one ZIP under `reports\`, then opens that folder. It keeps the
  newest 20.
- **The host shares the game.** After `Setup.bat`, the host runs
  `Share_Game.bat`, which puts the built game into one ZIP. Friends extract
  it and start `Play.bat`: nothing is built or installed on their PCs, and
  everyone plays the same game file, which the newer framework requires
  for a match. Not yet tried on Windows.
- **A public repository** with an MIT license (see `NOTICE.md` for the parts
  that keep other terms), this changelog, and a README covering the original
  PlayStation game, what this project is and each mod with pictures.

### Removed
- **The Transylvania enemy as a character.** Daffy is now always the third
  player: the "Character" choice and its "Size" option are gone, and so are
  two older developer tests, "Taz becomes the Transylvania enemy" and
  "Swap test: Taz uses Bugs' model". The enemy is still in the game as an
  enemy, as in the original.

### Changed
- **Newer framework:** psxrecomp `6cf17f85` (2026-11-27) and recomp-ui
  `a74258b` (2026-11-30); before, `d9605697` and `839a6f9`. For players:
  - The LAN room now measures the delay between the PCs, so the automatic
    input delay fits the connection instead of a fixed guess.
  - Every PC in a match must run the very same game file, so everyone uses
    the same ready-built download. PCs that each built the game themselves
    can no longer play together.
  - The game declares which computers it is qualified for: Windows x64 for
    matches, Macs for our own tests.

  Not yet tried on Windows.
- **Matches tolerate short silences.** A match ends on every PC when one PC
  goes silent. The start files now wait 5 seconds before that, instead of the
  framework's 1.5 seconds, because matches over Radmin VPN ended after a few
  minutes with no PC crashed. Not yet tried in a real match. It does not
  help when one of three PCs stalls for a second or more: that still ends
  the match about 20 seconds later on every PC (a framework issue, found in
  a test with three games on one Mac).
- **True colour by default:** the picture is drawn without the PlayStation's
  dither pattern. To bring it back: Settings -> Display -> Dithering = on
  (the game's own menu calls it Console; before the framework update it was
  Mods -> Image Filtering).
- **The Turkish flag is off by default.** To turn it on: Mods ->
  Decorations. In a LAN room the host's choice counts for every PC.
- The launcher no longer labels Own View and Third Character "in development".

### Fixed
- **Taz and Daffy run with a gamepad's stick in a match.** A gamepad chosen
  in the launcher reached the game as an analog pad in a match. The original
  game then walks a hero slowly while the stick is not pushed all the way or
  is pushed diagonally, and Daffy did not follow the stick at all, only the
  d-pad. Every seat is now a plain digital pad, as offline: the stick works
  like the d-pad, and every hero runs. Measured in matches on our test
  machine; not yet tried on Windows PCs.
- **Own view no longer slows a match down.** With every PC showing its own
  player, the game ran at about a third of its speed, with choppy sound. A
  match now skips drawing the shared picture that no PC shows, and the game's
  drawing buffer no longer fills up. Three players with own view on run at
  full speed on our test machine. Not yet tried on Windows PCs.
- **Changing Mods in a LAN room should no longer split the next match.**
  The mods' memory now sits at the same place on every PC whatever was
  played before, and it is cleared before every match. Not yet tried in a
  real room, so the guides still ask everyone to
  restart the game after the host changes Mods.
- Setup takes a disc path typed at its prompt also when it is relative
  (for example `..\disc\game.cue`); before, it stopped with "no disc at".
  Dropping the .cue on the window and the automatic search were not
  affected. Not yet tried on Windows.
- Checks against a damaged disc file: the game's file reader no longer
  writes past its buffer on an unusually long copy, and animation data that
  is too short or names a bone out of range is refused. The checked disc
  never had any of these; the game plays the same.
- **The Turkish flag stays at a distance.** The game draws far-away walls
  with a half-size copy of their texture. That copy now has a half-size flag,
  so the flag of a farther window no longer vanishes and pops back. The
  6-pane window that shares the wall's colours lost its red and white specks.
- **Daffy is drawn at full detail.** His textures had room for only 16 rows
  of video memory, so his two taller texture pieces lost every second row
  and looked coarse. They now go to a part of video memory that no level
  uses (measured over 32 levels), at full height.

## 0.5.0 — 2026-11-14 — players' ZIP

The first version played on Windows: three PCs over Radmin VPN, 2026-11-16.

### Added
- **Decorations: a Turkish flag** hangs from the windows on both sides of
  Granny's house in Granwich.
- **Setup finds the disc by itself.** It searches its own folder, the two
  folders above it and their subfolders for the game's `.cue` and its own
  `.bin`, and remembers the disc after a good build.
- `windows\Play_with_log.bat`: a start with the game's whole output in
  `logs\last_run.log`.
- The guides ask players to send `psx_last_run_report.json` when the game
  closes by itself.

### Changed
- **Online matches at full speed:** the start files cap the surface the game
  draws on at 2x. At the 4x default every PC's second, own-view drawing took
  longer than a frame, and matches crawled.
- The start files turn the framework's runtime compiler off. Setup compiles
  the game code once, so the compiler would only cost CPU while playing.

## 0.4.0 — 2026-11-09 — players' ZIP

### Changed
- Daffy's kick is shown whole.
- The desktop shortcut gets the game's logo as its icon, taken from the
  player's own disc.

## 0.3.0 — 2026-11-09 — players' ZIP

### Added
- **The self-build players' ZIP.** It holds no game data and no game code:
  extract it, double-click `Setup.bat`, choose the disc once, and play from
  the desktop shortcut. Each PC builds the game from its own disc.

### Changed
- The framework stays on psxrecomp `d9605697` and recomp-ui `839a6f9`.
  PSXRecomp v0.3.7-alpha was tried and dropped: short button presses got
  lost, and rollback replays drifted mid-game.

## 0.2.0 — 2026-11-09

### Added
- **The netplay compatibility number.** Two different builds cannot start a
  match.
- **Daffy's own attack and sounds:** □ is his kick, and it hits like Taz's
  spin.
- **Quick start:** the game opens on its main menu, with no logos, language
  screen or PRESS START. In a LAN room the players come from the seats.
- **On one PC,** Player 3 joins by pressing any button, and Daffy comes at
  the next level start.

### Changed
- Quick start, the own view and the third player are on by default.

## 0.1.0 — 2026-11-06 to 2026-11-08 — development

- The game runs natively on macOS, recompiled with psxrecomp, from boot to
  gameplay for one and two players.
- **Third character**, first as the hunched Transylvania enemy drawn in Taz's
  place, then as a real third player controlled from seat 3. He has his own
  death rule, his own health panel, and enemies that go for him.
- **Daffy Duck** as the third player. His model is read from the player's own
  disc, and Bugs' animations are fitted to his skeleton.
- **Netplay:** a separate netplay build. Mods are kept in a match; the room
  sends the host's selection.
- **Own view for every player:** each player gets their own camera, with up
  to three views. Every PC in a match shows its own player full screen, and
  sound is heard from every view.
- **Three players in one LAN room,** each on their own PC.
