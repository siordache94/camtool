# Where we stand

> **Read this first when picking the project back up.** This file changes with every
> step forward. The rules and constraints are in `docs/project-notes.md`, the knowledge accumulated
> about CamTool 2 in `docs/legacy.md`.

## Branch state

| Branch | Role |
|---|---|
| `main` | **CamTool 3, and the only working branch.** Everything is integrated there as it goes. |
| `poc/lua` | The POC that founded the Lua decision. Kept as a reference point, frozen. |
| `develop`, `feature/*` | Predate the CamTool 3 project. |

⚠️ **Until now this table said the opposite** — "`main`: CamTool 2 in
production" — and that had been wrong for a long time: `main` already carried
more than a hundred CamTool 3 commits locally. The 2.x fix no longer has a
dedicated branch; if one is needed, it starts from the last CamTool 2 commit
in the history.

Validation before any change, from `apps/lua/CamTool3/`:
`luajit tests/run.lua` (720 tests at the last checkpoint). The binary is not
on the tooling sessions' `PATH`: see `docs/project-notes.md`.

## ✅ Settled decision: CamTool 3 will be a CSP Lua app

Decided by Théo after the POC (branch `poc/lua`, kept as a reference point).
Development continues on `main`, in `apps/lua/CamTool3/`. **CamTool 2 stays in
Python and continues to be maintained on `main`**; the Python sections of this
document remain valid for 2.x fixes.

What the POC proved **in game**, and what the decision rests on:

- The **6 DLL calls** have a working Lua replacement (see the table above).
  The "zero DLL" goal is met.
- The central building block: place the view → capture → replay the pose
  identically.
- The **replay of a real user camera** end to end: file read, migrated, camera
  selected by track position, parameters interpolated, camera driven, car
  followed.
- The **32 existing files** load: 566 cameras, 1768 FOV values, no loss.

And outside the game: a real test loop (LuaJIT + in-house runner), with the
three interpolators compared point by point against the real Python code.

### What can now be tested outside the game

The playback chain has moved out of `CamTool3.lua`: it lives in
`core/playback.lua`, pure, with no `ac` or CSP, inputs and outputs as plain
numbers. The app keeps only what talks to the game. `CamTool3.lua` goes from
1103 to 875 lines.

What this opens up, which until now required launching AC:

- **A whole lap outside the game** (`tests/lap.lua`), either through the app
  and the fake CSP, or directly in the core. The car follows the trace
  **actually recorded** in the camera file when there is one — two reference
  files carry one, so the distances and angles are those of the game.
- **Golden master** (`tests/fixtures/playback_golden.lua`): four scenarios
  frozen frame by frame. Sensitivity checked: 1e-6 rad on the aim brings all
  four down. Regenerate **only** for a deliberate behaviour change, and say so
  in the commit.
- **CamTool 2 trace replay** (`tests/trace.lua`): the oracle. CamTool 2
  records in game what it is given and what it asks of the camera; the replay
  feeds those inputs back to `core/playback` and measures the difference,
  parameter by parameter. **Two real traces are committed** (Silverstone
  `seb`, le_lancone `lancia`) — see the results below.
- **Invariant sweep** (`tests/sweep.lua`): `inf`/`nan`, non-unit look vector,
  FOV out of range, negative focus distance, camera teleporting mid-shot,
  unreachable camera. The thresholds are ratios (a shot is smooth at any
  speed), stable from 600 to 10800 frames per lap. Each rule has its bite
  test: a rule that never fires is worth nothing.

Nothing new found in the four reference files. **#23 is now measured and no
longer merely described**: the last camera of `le_lancone` holds 54° of FOV
where it should zoom to 12°, and the fix changes only that.

What this still does not cover: the image (blur, artefacts, UI).

### Already ported and validated in game

File migration, camera selection by track position, the three interpolators,
angle conventions, tracking with anticipation (lead/lag), recorded splines,
shake (rotation and offset), depth of field with autofocus, running with the
window closed.

**Assetto Corsa's cameras, including the sixth of the F1 family**:
`steering wheel` and `cockpit` really do give two different views, whereas the
SDK enumeration stops at the fifth. Details in `docs/legacy.md`.

**The track map and the panel's gestures** (validated by Théo at Spa): the
trace tinted camera by camera, the rotation that fills the strip, the height
bounded by the window, the hover ring, the click that selects the camera, the
`map` button, and the value drag with its dead zone, its ↔ cursor and its
Escape.

**Two bugs only the game could show**, both now pinned by a test that fails if
they are reintroduced:

- **Clicks on the map landed off target.** They were measured with
  `ui.mousePos()` (screen coordinates, subject to the UI scale) whereas the
  trace is drawn from `ui.getCursor()`. Two different rules. Fixed by
  measuring against the draw origin — and made **visible**: the hover ring is
  the same computation as the click, so a mismatch shows before you click.
- **The drag advanced only one step.** ImGui trap, now a hard rule in
  `docs/project-notes.md`: `##` hashes the whole label, only `###` isolates the identity.
  The visible part of the value button *being* the value, it changed the
  identity on the first step and ImGui released the active item.

**Issues addressed**: **#16** (drift on activation) and **#23** (last camera
frozen) have their cause identified, confirmed in game, and a fix available
behind a checkbox. **#20** (stuttering) does not reproduce in Lua. **#25** and
**#37** have concrete material in `docs/legacy.md`. **#38** could not be
reproduced.

## 🎮 Not yet confirmed in game — to test

The panel runs and Théo works on it: what follows is no longer "never seen",
it is **never verified**. Written, tested outside the game, committed, but
nobody has looked at whether the result is the right one. Work through it in
order; whatever breaks first probably breaks the rest.

**First of all: copy `apps/python/CamTool_2/data/` somewhere else.** The guard
rails are tested, but this is the first time this code writes, and it costs
nothing.

| # | What | How to know it is right |
|---|---|---|
| 1 | Shake and depth of field | Replay the same passage twice: the shake must be **identical**. DOF: a camera in `Autofocus`, the distance follows the car. Caveat: DOF requires **YEBIS** active in CSP. |
| 2 | FOV curves | A zoom should now follow the same curve as CamTool 2 — that is the interpolation-space fix. Compare by eye on the same passage. |
| 3 | Autofocus respected | A camera with `AF` off must no longer focus on the car (24 cameras out of 589 are in this case). |
| 4 | ATR panel, display | Diamonds with three states, units, aligned columns. Both strips have been seen and work. |
| 5 | ATR panel, units | The drag and the arrows are confirmed; the units are not. **Typing `35` into `FOV` must give `35.00 deg`**, and likewise on `PITCH` (degrees → radians) and `STR PITCH` (percent → 0..1). |
| 6 | Ctrl / Shift | Four times finer, four times bigger. Except on `FOV` and `Focus point`, where it is normal for them to do nothing. |
| 7 | Undo / redo | Buttons and Ctrl+Z / Ctrl+Y, including on camera and keyframe additions. |
| 8 | `+` / `−` | A keyframe is born **at the playhead** and selects itself. `−` refuses the last keyframe of a camera and the last camera of a file. |
| 9 | `Reset` | The **first** click only warns. |
| 10 | SPLINE section | Appears with the number of points on Silverstone `seb`, disappears on a camera without a trace. |
| 11 | **Save** | Writes into `apps/lua/CamTool3/data/`, **never** into CamTool 2's. Check that the original file's date has not changed. Reloading must find the changes again. |
| 12 | **AC cameras** | On `le_lancone`, camera 5 asks for the **steering wheel** view. CamTool 3 must hand over: the view becomes AC's, and returns when the next camera takes over. Eleven reference cameras are in this case. |
| 13 | Standalone session | Open **only** the ATR window and work without ever opening the probe panel. |
| 14 | **Action bar** | Shrink the window: the buttons must **wrap**, never run off to the right. All remain clickable. |
| 15 | **Track strip** | The ribbon under the numbered strips: one tint per camera, the diamonds of the edited camera, the playhead. Clicking a portion selects its camera — and **must not move anything** — while clicking a diamond selects the keyframe. |
| 16 | **`camera_in` handle** | The selected camera carries a handle (dot on the map, line on the ribbon). Dragging it moves its start. It must **bump** against neighbouring cameras. One `Undo` undoes **the whole drag**, not one frame. |
| 17 | `STARTING POINT` | Its arrows, its drag and its typing work **at last** — they did nothing until now. One step ≈ 5 m. |
| 18 | **Tooltips** | Hover over a value: the sentence appears after a moment. They **did not work at all** — the panel rebuilt the line and left the sentence along the way. |
| 19b | **Release then fly** | `Take camera` on a camera, `Release camera`, then fly elsewhere: `X`, `Y`, `Z` must **follow the view**, not stay frozen on the shot just left. The playhead must keep following the replay, and **no** segment of the ribbon must stay pale. |
| 19 | **Fields in free camera** | Fly in free camera: `X`, `Y`, `Z`, `PITCH`, `HEADING`, `FOV` must display the value **in grey**, and the diamond pin it as is. `ROLL` and `FOCUS POINT` stay at `--`, by design. |
| 20 | **Create a file** | New session, **double-click on "no file"**, type a name, Enter. Then `+cam` must work. The file must appear in the list with the track prefix. |
| 21 | **Save under a name** | ATR file loaded, **double-click on its name**: the field must open **and stay open** (it closed again immediately). Type, Enter. The original must not change date. |
| 22 | **Shortcuts** | By default **no key**. Flying in free camera with the arrows must no longer move anything in the panel. Assign a key in `?` → SHORTCUTS: it steps through keyframes or cameras, the playhead follows, and at the ends it stops. The old `camtool3/Next keyframe` entries and the Shift variants stay in `controls.ini` and must do nothing. |
| 23 | **The keyboard trap** | **Typing a value or naming a camera, with Space and the arrows**: it must write and move the cursor, never drive the panel. |
| 24 | **Reassign a key** | Panel `?` → SHORTCUTS → change a key, check that it takes effect and that it survives a restart (it is in `controls.ini`). |
| 25 | **▶ / ⏸ indicator** | Pause the replay **from the AC bar**: the icon must follow. It must not blink in slow motion. |
| 26 | **Cancel a gesture** | **Right click** during a drag restores the starting value. **Clicking elsewhere** abandons an entry. Escape must **no longer do anything** in the panel — it exits the replay, as always. |
| 27 | **Ribbon, editing** | **Right click** on a segment: add a camera here, delete this one. Dragging the handle = **one** `Undo` entry. A diamond must **not** move. |
| 28 | **Suggested name** | Double-click a camera without a name, on a named portion of the track: the field opens **pre-filled** ("Les Combes"). On a portion without a name: empty field. Typing clears the suggestion. |
| 29 | **Map the right way up** | A corner taken to the left must bend left on the map. The map was mirrored. |
| 30 | **Ruler = bring the car** | Clicking **the ruler** must move the replay to that precise spot, **on the nearest lap** and not the first. The sound must not crackle. |
| 31 | **Bring, edge case** | Click a portion the replay has never played: the car goes to the nearest spot and the panel **says** that passage does not exist. No silent jump elsewhere. |
| 32 | **Replay probe + bring** | Enable the probe panel's replay driving, then click the ruler: the jump must hold, and the probe must not pull the replay back on the next frame. |
| 33 | **Names on the ribbon** | The segment carries the name, or the number, or nothing if it is too thin — but the one under the mouse always speaks. **Double-click** to rename, Enter confirms, Escape abandons, `Undo` takes over. |
| 33b | **Rename a camera** | Double-click a segment: the field must open **with the cursor inside** — typing must write straight away. Clicking elsewhere closes it, including on a camera that had no name at all. |
| 33c | **File name** | The top bar shows only the name (`theo`), without `spa_-` or `.json`. Double-click, type `theo`, Enter: the file appears **selected**, without touching the arrows. Retyping `spa_-theo.json` in full must give the same file, not a duplicate. |
| 33d | **Create from nothing** | New session, replay running, **`+cam` straight away**: a camera must be born and the bar must say "unsaved set". `Save` must then **open the name field**, not refuse. |
| 33e | **No more tooltips** | Hover anything: **no bubble** must appear. The sentence and the gestures are in the bottom line. |
| 33f | **`keys` button** | Next to `?`. It opens the bindings alone; opening one must close the other. |
| 33g | **Numbers and names** | Segments carry only **digits**, never a name, even when a name would fit. Hovering a segment **or a point of the trace**: the bottom line says "Camera 4 — Fagnes". A segment too thin for a digit stays visible and names itself on hover. |
| 33h | **Load over unsaved work** | Make a change, then click the file name: the button must become `lose changes? …` and **load nothing**. A second click loads. Moving the mouse over the ribbon in between must **not** cancel the question. With no change pending, no question. |
| 33i | **#16, characterise** | Not a check: a **measurement**. Take the camera ten times in a row, noting on each attempt the AC camera active before, whether the replay was running, the probe panel's readback error, and drift yes/no. The table is worth more than any code reread — see the #16 section. |
| 34 | Legend `?` | Hover over a value: the bubble appears after a moment. The bottom line names what is under the cursor, immediately. `?` opens the legend. |
| 35 | **The ruler** | The top bar stands out from the rest at a glance. The distances are legible and do not overlap; **resizing the window** must add or remove them, never pile them up. At Spa, "Kemmel Straight" and "Eau Rouge" must appear in their place. |
| 36 | **Scrub** | Press the ruler and **drag without letting go**: the image must follow the hand, a little behind but continuously, with no jerk or jump back. On release, the car settles **exactly** where the line was let go. |
| 37 | **Sound during a scrub** | The sound cuts **at the start** of the drag and comes back **once** at the end — no chopping, no sound return mid-gesture. |
| 38 | **Cursors of the two zones** | The pointer changes shape over the ruler (horizontal arrow) and over the segments (hand). The status line says two different things depending on the zone. |
| 39 | **Selection without moving** | Click a segment while the replay runs: the camera changes in the panel and **the image does not move**. Same on the map. With Shift too: Shift must no longer change anything. |
| 40 | **Track without `sections.ini`** | On a track or mod layout without one, the ruler must show the distances alone, with no error and no hole in the panel. |

**Added since the gap audit against CamTool 2 (September 2026)** — one session
is enough, in this order:

| # | What | How to know it is right |
|---|---|---|
| 41 | **Mouse look — the keys** | Probe "9. Modifier keys": the `bindings:` line goes to `true` with Alt, Shift and Ctrl, **including Shift when Alt is already held**. Otherwise `ac.ControlButton` refuses a modifier alone: say so, we will read the keys directly. |
| 42 | Mouse look, free camera | F7, nothing taken: Alt + left click + movement turns the camera smoothly and it ends on its momentum; Alt + Shift / Ctrl zooms. Mouse to the right = turns right. *(Validated once by Théo.)* |
| 43 | Mouse look, camera held | Alt turns the camera **without moving it**; released, the shot returns in ~2 s. The blur on Alt is normal (focus at 300 m, like CamTool 2; noted in the ideas). Alt + click on a field turns nothing. |
| 44 | **`MIX` and `EXTRA CAR`** | `EXTRA CAR` shows `--` to start; the right arrow gives the **name** of the driver ahead. `MIX` 50 % aims between the two, 100 % frames the extra car. Going back to the active car restores `--`. The `ACTIVE CAR` arrows change the car the replay follows. |
| 45 | **Pit cameras** | A car entering the pits: the view switches to a `PIT ONLY` camera and returns on exit; when crossing the line in the pit lane, from one pit camera to another. |
| 46 | **`pit` button** | It shows the pit cameras on the ribbon and the map. Ticking `PIT ONLY` on a camera keeps it visible (the view goes to `[pit]`). `+cam` in this view creates a pit camera. |
| 47 | **Sound fade** | Camera held, at each cut (and change of followed car): the sound starts from zero and comes back in half a second. Nothing when the camera is not held. |
| 48 | `Free camera` | The button appears outside free camera and switches AC to F7; it disappears when a camera is held or already free. |
| 49 | **Load on startup** | Restart AC on the same track, open the panel: the last file reopens by itself. A checkbox in `keys` to turn it off, and it stays off across restarts. |
| 50 | **`Delete`** | On a CamTool 3 file: two clicks, and it lands in the **Windows Recycle Bin**. Never offered on a CamTool 2 file. |
| 51 | **CamTool 2 keys** | Assign "Take the camera": window closed, it loads a file and takes the camera; pressed again, next file. "Load file 2" loads the second; with unsaved work, two presses are needed. "Release the camera" releases. |
| 52 | ✅ **F1…F7 release** — *validated in game by Théo* | `Take camera` from F1 or F3: the camera is taken **and stays taken** (it was flickering). Then F1, F2, F3, F5, F6 or F7: CamTool releases, AC's view comes back, and the status line says so. An `AC CAMERA` (steering wheel, cockpit) must **not** cause a release. |
| 53 | **Record a path** | Free camera, replay playing: `Record path`, fly, `Stop`; the camera then follows that path. A single `Undo` removes everything. In `keys`, `Track path` with a camera following the car stops by itself at the line. |
| 54 | **Time mode** | `time` button: header and ruler in seconds, `STARTING POINT` in seconds. `+cam` at two instants, take the camera: the cuts fall at those instants, wherever the car is. Clicking the ruler jumps straight to the instant. |
| 55 | `OFFSET ALONG` | On a camera with a path: shown in metres, 5 m per click (it used to jump a quarter turn). |
| 56 | Car disconnected | Replay online, following a driver who leaves the session: the replay switches to car 0, the log says `car N disconnected: following car 0`. |

## ⏳ Waiting on Théo

What needs the game and is not in the checklist above.

### A trace that contains the last camera (#23)

Two traces are done — Silverstone `seb` and le_lancone `lancia`, 7200 frames
each. **What they gave is below.**

Scenario #23 is missing: le_lancone is 7.3 km, and two minutes of replay only
cover the **first third** of the lap. The recording therefore stops well
before the line, and the last camera — the one carrying #23 — is never active
in it. To catch it: **position the replay just before the finish line** before
enabling the app.

Procedure, from `apps/lua/CamTool3/`:

1. `"dev_record_trace": true` in `apps/python/CamTool_2/settings.json`
   (`load_settings` replaces the whole dictionary, so the `Settings.__init__`
   default is not enough — a real trap, documented and worked around).
2. Play the replay, app **enabled**. Automatic stop after two minutes.
3. `python tools/trace_to_lua.py <trace>.jsonl tests/fixtures/trace_<nom>.lua N`
4. Add the entry to `RECORDINGS` in `tests/test_trace_replay.lua`.

## 🎯 What the traces said

Two sessions, 7200 frames each, comparing what each side asks of the camera.
State after fixes:

| measurement | Silverstone `seb` | le_lancone `lancia` |
|---|---|---|
| position | 2.3 × 10⁻¹³ m | **0** |
| camera selection | 0 / 7200 | 0 / 7200 |
| FOV | 7.1 × 10⁻¹⁵ ° | 7.1 × 10⁻¹⁵ ° |
| focus | 6.4 × 10⁻⁶ m | 464 m (frame 0) |
| pitch | 0.014 rad | 8.6 × 10⁻¹² rad |
| roll | 9.9 × 10⁻⁷ rad | 0 |
| heading | 0.130 rad | 0.354 rad (3 frames) |

**#16 confirmed in a real session**: with `legacyZeroFill` disabled, the
heading starts at 1.56 rad on the first frames then sticks; enabled, the error
drops to 0.13. The diagnosis held.

**Three defects found and fixed**, all invisible without an oracle:

- **FOV interpolated in the wrong space.** CamTool 2 interpolates the stored
  shape `1/(fov+15)` and converts afterwards; the port converted at migration
  time. Up to **3.6° of difference on a 25°**, equal at the keyframes and
  diverging in between. Fixed in `core/evaluate`.
- **Autofocus on everywhere.** `camera_use_tracking_point` is 0 or 1 and **0
  is true in Lua** — 24 cameras out of 589 affected. Fixed via `data.isOn`.
- **Refocus gate and held distance.** CamTool 2 queries the gate with the
  **previous** frame's heading (`ctt` caches the heading, which `set_rotation`
  does not clear) and with the *raw* aim, normalised on the heading branch.
  And when it holds, it holds what the camera actually has, not the last value
  it computed. The focus goes from 500 m to 6 × 10⁻⁶.

**What remains is not porting, it is the state before the trace:**

- The **shake phase** (0.13 rad on Silverstone). CamTool 2's fallback clock
  accumulates `dt` since the app started; a trace that begins mid-session
  cannot reconstruct it. Cameras without shake are exactly at zero.
- The **heading and focus from before the first frame** (3 and 5 frames out of
  7200 for le_lancone, all at a camera change). The focus is now recorded
  (`focus0`, a non-cached CSP read so no risk); the heading cannot be, reading
  it in game would fill a cache that the game fills later.

## 🎨 The UI rework, in progress

`ATR UI` is a **second window** (`windowAtr`), next to the diagnostic panel
that it does not replace: the probes are still in use. It is now enough to
work on its own — choosing the file, loading, taking the camera.

What is in place: the three columns aligned in `ui.columns`, the camera strip
and the keyframe strip (with inert `+` / `−`), the three-state keyframe
diamond, the units, the greyed-out inactive fields, and a reminder at the
bottom listing what is still missing.

**The interaction contract is written**: `docs/ui-interactions.md`, written by
ATR's designer and adopted as is. It says what the UI **must** do; this file
says where we stand. Read it before touching `apps/lua/CamTool3/ui/`.

Remaining gap with that contract, in the order it presents them:

| Contract point | State |
|---|---|
| Single-parameter component, four gestures, Ctrl/Shift | ✅ |
| Scroll wheel forbidden | ✅ |
| Drag: horizontal, 4 px dead zone, ↔ cursor, inert greyed field | ✅ |
| Escape during a drag **and during typing** | ✅ |
| One drag = one undo entry, single entry point | ✅ |
| Three-state diamonds | ✅ |
| **Field tinted when the parameter is animated** | ✅ |
| Tooltip per element, with delay | ✅ (home-made delay: CSP does not expose `DelayNormal`) |
| Contextual status line at the bottom | ✅ |
| `?` button with the full legend | ✅ |
| Remove the help block at the bottom | ✅ |
| Columns aligned row by row, equal widths | ✅ (`ui.columns`) |
| Banner, greying, card | ✅ |

⚠️ **The 32 tooltip sentences are drafts.** They are inferred from the code
that implements each parameter, not from usage: **ATR must re-read them**, it
is ATR who uses them. They are all in `ui/atr.lua`, one per line of
`atr.COLUMNS` and `atr.SPLINE` — fixing a sentence is a one-line change. A
test checks that each parameter has one, so a parameter added later without a
sentence fails before it reaches the game.

One of them says that a parameter **does nothing today**, which is true and
useful to read in the window:

- `STRENGTH LO.` (`transform_loc_strength`) is not applied by the port.

`MIX` was the second case: **done, to be confirmed in game** (`core/cars.lua`,
and the blending in `core/playback`). It is not smart tracking: CamTool 2
applies it outside smart tracking (`InterpolateFrame.py` ~243-255). The aim
towards `EXTRA CAR`, with the same lead, is blended with the one towards the
active car in proportion to `MIX`; the autofocus focuses on whichever of the
two is nearest. The arrows of `ACTIVE CAR` and `EXTRA CAR` work as in CamTool
2: previous or next car **on the track**, and `ACTIVE CAR` moves the replay
(`ac.focusCar`). Both rows show the driver's name.

Settled with Théo: the extra car remains a **session state**, as in CamTool 2
(a car number only makes sense in a replay, and a camera file serves all those
of a track); and it starts from **none** instead of car 0, which is so often
the followed car that `MIX` did nothing without saying why. Two CamTool 2
defects are not reproduced: #9 and #10 of the register in `docs/legacy.md`.
The other avenue, "the car just ahead" defined relative to the followed car,
remains to be seen with ATR.

**What CamTool 2 has and CamTool 3 does not yet have** — audit of 2026-09-24,
done by going through `docs/ui-inventory.md` line by line and CamTool 2's
`acUpdate` loop. Théo does not want a beta with a missing feature: this list
must be empty before release. In the agreed order of processing:

1. ~~**Pit cameras are not editable.**~~ — **done, to be confirmed in game.**
   `pit` button next to `position` / `time` (option A, settled by Théo): the
   ribbon and the map show the pit cameras instead of the track ones, with the
   same gestures, and a camera added in that view is a pit camera. The view
   follows the selection: ticking `PIT ONLY` takes the ribbon with the camera
   instead of making it disappear.
2. ~~**The sound fade at cuts**~~ — **done, to be confirmed in game**
   (`core/cutfade.lua`). Absent from the inventory, found in `acUpdate`
   (`CamTool_2.py` ~116-132): on each change of camera or of followed car, the
   volume restarts from zero and rises over 0.5 s (quadratic curve). It goes
   through `ac.setAudioVolumeMultiplier`, which touches neither the player's
   setting nor the channel that the search cuts. Gap: only **camera held**;
   CamTool 2 cut the sound at every camera boundary even when disabled, since
   it computed the active camera anyway.
3. ~~**`Activate Free Camera`**~~ — **done, to be confirmed in game**:
   `Free camera` button next to `Take camera`, shown only when it would change
   something (camera not held, AC not already in free camera), as in CamTool 2
   which hid it in mode 6.
4. ~~**`Load on startup`**~~ — **done, to be confirmed in game**
   (`adapters/settings.lua`). The last opened file is remembered **per track**
   in `ac.storage` (CSP writes it in Documents, with no file of ours), and
   reopened the first time the panel opens on the track; failing that, the
   first file in the list, as in CamTool 2. Never over unsaved changes.
   Enabled by default as in CamTool 2; the checkbox is in the `keys` panel.
   Gap: loading waits for the panel to open (reading a folder has no business
   in the per-frame loop); the "Take the camera" shortcut does the same
   loading when the panel has never been opened.
5. ~~**Deleting a file**~~ — **done, to be confirmed in game**. `Delete`
   button in the action row, for the file the arrows are on; it asks twice
   like `Reset` and sends the file to the **Recycle Bin** (`io.recycle`), not
   to deletion. Only CamTool 3 files: the CamTool 2 folder stays read-only,
   the same promise as saving. The cameras of an open file that gets deleted
   stay open.
6. ~~**The keys**~~ — **done, to be confirmed in game.** Settled with Théo:
   **no default key**, the user assigns them in `keys`. "Take the camera" (F10
   of CamTool 2: takes the camera, and, already held, loads the next file),
   "Release the camera" (new), "Load file 1..5" (Y to P; asks for a second
   press if there is unsaved work). `Enable hotkeys` has no equivalent: a
   shortcut with no key is a disabled shortcut. **F1…F7**: F1, F2, F3, F5, F6
   and F7 release the camera, **read directly** (`ac.isKeyPressed`) as CamTool
   2 read them. The first version monitored AC's camera mode (an idea
   validated with Théo, which does not work): **tested by Théo**, camera held,
   F1 does not change the reported mode, so nothing released it; and the take
   itself changes that mode from F1 or F3, which released the camera the next
   frame — `Take camera` flickered and did nothing. Keys remapped in AC do not
   count, as in CamTool 2.
7. ~~**Time mode**~~ — **carried over in full, to be confirmed in game**
   (settled with Théo, even though none of the 33 files on his machine uses
   it). The `time` list plays on the **position in the replay, in frames**
   (`core/replaytime.lua`, a port of `get_interpolated_replay_pos`), which is
   the unit in which CamTool 2 stores `camera_in` and the keyframes of that
   list. Without the "Synchronizing" step: CSP gives the duration of a frame
   (`sim.replayFrameMs`), CamTool 2 measured it and rounded it. The offset
   along a spline, in seconds, is converted to frames as in
   `InterpolateFrame`. In the panel: the ribbon covers **the whole replay**
   with a ruler in seconds, `STARTING POINT` and the keyframe position are
   read in seconds (CamTool 2 displayed frames multiplied by the track length,
   followed by "m"), `+cam` / `+kf` place themselves at the current frame,
   going somewhere places the replay directly, and the map shows no cameras. A
   camera path recorded in time mode does not cross the line; tracks and pits
   stay in position mode. To be seen in use: a zoom of the ribbon, if the
   whole replay across the panel width is too tight.
8. ~~**Recording a spline**~~ — **done, to be confirmed in game**
   (`core/recorder.lua`). `Record path` next to the `SPLINE` title for the
   chosen camera; `Track path` and `Pit lane path` in the `keys` panel. Each
   button announces what it will do (`Record → Stop → Remove`), and a whole
   recording is **one** undo entry, `Remove` too. It records the camera **on
   screen** (AC's, or CamTool's if it is held), one point per second of replay
   time, with `the_x` continuing beyond 1 and the heading unwrapped, as in
   CamTool 2. The track spline starts in the first half of the lap and stops
   by itself at the line (the two flags of CamTool 2, kept). Gap: a paused
   replay records nothing (CamTool 2 wrote the same point every second).
   Tracks and pits: position mode only, as in CamTool 2.
9. ~~**Reset of `PITCH` and `ROLL`**~~ — **settled with Théo: no button.**
   Typing `0` does the same thing; the help sentence of both fields says so,
   and the rows stay identical to the others.
10. ~~**Followed car disconnected**~~ — **done, to be confirmed in game**
    (found after the audit, at the top of `acUpdate`): if the followed car
    disconnects (online replay), the replay switches back to car 0, as in
    CamTool 2. Without that, the camera was aiming at the last known position
    of the car that had left. Nothing is done when AC follows no car (`-1`).

Seen in passing, and fixed: the legend of `?` still talked about a "Camera
strip" that the ribbon had replaced; the line now describes the ribbon
colours, which are the ones it used to give.

Found while porting time mode, and fixed: `OFFSET ALONG` advanced by **0.25
lap** per click (more than a kilometre on most tracks) and was displayed
without a unit. It now advances by 5 m in position mode and by 10 s in time
mode, and is displayed in metres or seconds, as in CamTool 2 (`CamTool_2.py`
~1979-1987 and ~1284-1288).

**Decisions settled with Théo** (do not re-decide alone):

- **A single UI**, ATR. The old tabbed one is not reproduced.
- **The diamond carries the keyframe** (empty / hollow / full), which frees
  the value. Standard animation-software convention, and it removes the
  ambiguity of CamTool 2's red.
- **The value is dragged** to scrub and **typed** on the keyboard.
- Saturated colour as a header accent only; chips in a light tint.
- **Drag, never the scroll wheel** — settled after a round trip with ATR's
  designer. The wheel had been added then removed the next day. The reason
  that wins is not convention (Blender, Unity, Unreal, After Effects,
  Photoshop, Resolve and ImGui's `DragFloat` all leave it to windowing) but
  risk: it is **the same gesture** whether one wants to scroll or change a
  value, only the cursor position distinguishes them, and if the panel scrolls
  at the same time **the fields pass under the pointer** — a single wheel
  notch touches several parameters without signalling anything. On work whose
  errors are only visible at edit time, that is the worst case.

  What makes the drag safe, and what is in place: **horizontal only**
  (vertical would replay the scrolling ambiguity), **4 px dead zone** (a click
  that slips changes nothing), **↔ cursor on hover** (the only clue the panel
  gives), **Escape** which restores the starting value, and **one drag = a
  single undo entry** (`edit.continues`, the gesture identified by a counter
  and not by the row name, so that two drags of the same field remain two
  entries).
- **The map can be stowed** (`map` button). It takes space away from the
  parameters, so it must be able to disappear. Not persisted: CamTool 3 has no
  settings file yet.

**Save compatibility — settled by Théo**: a CamTool 3 save does **not** have
to be readable by CamTool 2. We write format v1 without worrying about going
back. ✅ **Done** (`core/serialise.lua`, `storage.saveCameraFile`).

⚠️ **Saving overwrites unrecoverable files** (`data/` is gitignored). Three
guard rails: the text is built and checked before opening anything (an `inf`
or a `nan` **cancels** the save), `io.save` writes to a temporary then moves,
and the first overwrite of a file keeps a `.camtool3-backup` copy.
`tools/check_serialise.py` replays a real file Lua → JSON → Python and
compares field by field.

**Agreed order for what follows** (proposed by the UX designer, validated):

1. ✅ **Done.** The single-parameter component, the single entry point
   (`core/edit.lua`) and the four gestures: diamond (keyframe), arrows (step),
   drag (scrub, 8 px per step), double-click (entry). Each modification
   returns a reversible record — undo/redo is already a stack, with a button.
   The units know how to go both ways: typing 45 in a field in degrees does
   arrive in radians.
2. **The ISO — done, except three things that are not UI.** Adding and
   removing cameras and keyframes, keyframe position, `Pit only`,
   `Specific cam`, position/time toggle, the 11 parameters of the Spline tab,
   `Save`, `Load`, `Reset` (with confirmation).

   "Settings tab" hid three different kinds of work. What really remains:
   **recording a spline** (a per-frame feature, not a panel — it is the port
   of `record_spline`), **`load on startup` and the shortcuts** (they need a
   settings file CamTool 3 does not have), and **`Activate Free Camera`**.

   ⚠️ **Assumed gap with CamTool 2**: `+` creates a keyframe **at the
   playhead**. The legacy creates it without a position (`keyframe = None`)
   and forces you to place it afterwards with the red bar — hence the role of
   that bar, which is not navigation but **the only way to place a keyframe**
   (`CamTool_2.py:1738`). The resulting file is the same, with one step fewer.
3. ✅ **Undo / redo done**, buttons and Ctrl+Z / Ctrl+Y, including on additions
   and removals of cameras and keyframes.
4. ✅ **The mini-map — done and validated in game at Spa.** The track outline
   in the ATR panel, tinted camera by camera: `core/trackmap.lua` (pure),
   `adapters/track.lua` (sampling), `ui/map.lua` (drawing). Clicking selects
   the camera that covers the targeted piece of track; editing from the map
   (dragging a `camera_in`) remains to be done.

   **The map rotates** to fill the strip — the angle is searched degree by
   degree over a half turn, and is only kept if it gains 15%, so an already
   wide track keeps the orientation everyone has in mind. And it takes **the
   height its shape asks for**, bounded by a third of the window: at Spa,
   about three times bigger than in the first draft.

   **The outline comes from the AI spline, not from `map.png`** — settled with
   Théo, who had suggested opening `content/tracks/` and did not need it.
   `ac.trackProgressToWorldCoordinate` returns the world from a 0..1
   progression, so **every point of the outline is a `camera_in` value**:
   placing a camera is an index lookup, not a projection inversion, and there
   is neither a `map.ini` to decode nor a missing file to handle. `map.png`
   remains possible later as a background.

   What it does not cover: the **pit lane** (the `fast_lane` stops at the
   track, so `camera_pit` cameras have no support — to be connected to the
   "pit cameras" work item), and tracks **without `fast_lane.ai`** (drift,
   gymkhana, some secondary layouts), where the map says so and abstains. To
   put in perspective: camera selection already reads `car.splinePosition`, so
   a track without a spline is a track where the app does nothing anyway.
5. ✅ **The track strip — done, never seen in game.** A ribbon 0 → finish line
   (`ui/band.lua`), in **two zones**: a fine ruler at the top (distances,
   portion names, playhead) and below it the segments, tinted by camera, with
   the keyframes of the edited camera as diamonds. Clicking a portion selects
   its camera — without moving anything —, clicking a diamond selects the
   keyframe. See "The navigable ribbon" below.

   Same property as the map, projected onto a line — hence
   `trackmap.bandSpans`, which differs only at the wrap-around: the camera
   that holds the finish line is **drawn at both ends**, since a straight
   ribbon cannot loop like an outline.

   It scales to issue **#6**: a ribbon does not care about the number of
   cameras where the grid gives one cell to each, twenty per row.

   ✅ **Both numbered strips are removed**, and the temporary toggle with them.
   Decided as the designer had proposed: hidden behind a toggle, a session of
   real work, and they were not missed. Nothing was removed on an argument.

   Where what they carried went: **selecting** a camera or a keyframe is a
   click on the ribbon segments, **adding and removing a camera** is its
   **right-click** menu — there is no button any more, and Théo did not find
   it, because the legend and the status line said "right click for more",
   which names nothing. They name the three entries now. The keyframe button
   pair has joined the action row — a keyframe is born at the playhead on the
   selected camera, so neither of them needs a place to aim at.

   `Starting point` and the `KEYFRAME` row remain, and that is deliberate: the
   ribbon gives the gesture, these fields give the value to the nearest metre.
6. ✅ **Editing from the map and from the strip — done, never seen in game.**
   The selected camera carries a **handle** where it takes over: a dot on the
   outline, a line on the ribbon. Dragging it moves its `camera_in`.

   A single handle, the chosen camera's: on a set of a hundred, one handle per
   camera would be a necklace of dots, and moving the wrong one is an error
   only visible at edit time. **The press must start on it** — a drag starting
   elsewhere does not catch it in passing, otherwise clicking to select would
   move the selected camera. Both rules have their biting test.

   **Found while wiring: `camera_in` had no editing path.** The
   `STARTING POINT` row was displayed, and its arrows, its drag and its entry
   did nothing — the dispatch loop only handles the keys of `edit.RULES`,
   where `camera_in` did not appear. It is there now, with a step of one
   thousandth of a lap (≈ 5 m on a normal track, and which follows the track
   length rather than being 5 m everywhere).

   ⚠️ **A `camera_in` can no longer cross its neighbours**
   (`edit.betweenNeighbours`). The list is sorted by `camera_in` and
   everything depends on it: the selection walks it in order, and the two
   projections cut their segments on consecutive starts. Crossing would break
   the three in silence. A camera therefore stops at its neighbour instead of
   swapping places — swapping would mean renumbering in the middle of a
   gesture, and the dragged camera would change index under the hand dragging
   it.

**Naming the cameras — done** (version 2 for the data, above). The ribbon
segment carries the name if it fits, the number if there is room only for
that, nothing at all if it is too thin — except the one **hovered or
selected**, which says who it is by borrowing its neighbours' room. That is
what keeps a set of a hundred cameras readable instead of a row of stumps.

**Double-click on a segment to rename in place.** The rename is held by the
**`id`**, not by the rank: inserting a camera while typing shifts the rank
under the field, and a rename that followed the rank would land on the wrong
camera. A test proves it. Escape abandons, as everywhere else in the panel.

**Diamonds do NOT drag** — removed at Théo's request after trying. A diamond
is four pixels on a ribbon that is also clicked to select a camera: a slightly
missed click moved a keyframe, and a keyframe moved by mistake is only visible
at edit time. They are moved from the `KEYFRAME` field, where the gesture
cannot be confused. The camera handle, on the other hand, remains draggable:
it is a deliberate grab on a marked landmark.

**Right-click opens a menu**: "add a camera here", "remove this camera". The
position comes from the place of the right click, not from the playhead — a
`+` must decide in your place where the camera goes, a right click has already
said it. And a removal behind a menu is not reached by mistake, which matters
more here than a click saved: the `−` of the numbered strip is glued to its
`+`.

**Corner names work** — verified in game by Théo at Spa:
`ac.getTrackSectorName` does read the track's `sections.ini` and returns
"Kemmel Straight", "Les Combes". The probe used to confirm it remains in the
diagnostic panel (section "11").

Renaming a camera **without a name** therefore offers the name of the place
where it stands. Offered, never imposed: the field selects everything, so the
first keystroke clears it and Escape abandons.

⚠️ **Sections do not cover the whole lap.** On the Spa read, `0.00` and `0.12`
come back empty where `0.25` gives "Kemmel Straight". `track.sectionNameAt`
therefore returns `nil` and not `""`: a camera on a portion nobody named opens
an empty field, not a blank that looks like a name. The track's
**`sections.ini`** defines `IN` / `OUT` / `TEXT` ("Tamburello"), and CSP's
`ac.getTrackSectorName(progress)` very probably reads that file — to be
verified in game before promising it. It would give a neutral automatic name
of the "14 — Tamburello" type for anyone placing forty cameras without naming
a single one.

## 📁 Files: two folders, two formats

**CamTool 3 never writes into CamTool 2's folder.**

| Folder | Role |
|---|---|
| `apps/python/CamTool_2/data/` | The user's files. **Read-only.** Outside git, some are years old. |
| `apps/lua/CamTool3/data/` | What CamTool 3 writes. Created on the first save, ignored by git. |

Opening a CamTool 2 file and saving it makes a **copy** in the CamTool 3
folder; the original stays as CamTool 2 left it. It is the one-way migration
of `docs/legacy.md`, made visible in the file system. The panel lists both,
its own first, the CamTool 2 ones marked — once a file has been saved here,
that copy is what we work on.

Concrete reason: CamTool 2 lists the `*.json` of its folder and **would fail**
to load a v1 document. Its loader walks the top-level keys as if they were
camera lists, would stumble on `version` and `interpolation_mode`, swallow the
exception and display nothing.

### Telling a CamTool 2 file from a CamTool 3 file

`data.versionOf(raw)`: **absence of a `version` field = CamTool 2** (version
0). CamTool 2 never wrote this field, CamTool 3 always writes it. The
detection is therefore reliable, and it is what triggers the migration.

### Version 2: a camera that keeps its identity

Added with the ribbon work item, on the ATR designer's analysis and verified
in the code: **the displayed number is the rank in the list, and the rank
moves.** `edit.addCamera` appends then sorts by `camera_in`, so inserting a
camera between the 5th and the 6th shifts everything after it — "camera 14"
becomes 15, and with it every note and every mental marker.

CamTool 2 seems to have solved this: each camera carries a `slot`. But
`sort_cameras` does `slot = i` on every sort
([data.py:455](../apps/python/CamTool_2/classes/data.py)). It is a cached
rank, not an identity. **There was therefore no stable identifier.**

- **`id`** — for the program. Never changes, never repeats, survives sorting,
  renaming and saving. The `next_camera_id` counter lives **on the document**:
  deriving it from the cameras present would give the next addition the `id`
  of the last deleted one.
- **`name`** — for the user, **optional**. A file where nobody named anything
  is perfectly normal: `data.cameraLabel` falls back to the rank. The rank
  remains what a shortcut targets and what two people talk about when
  discussing a bug.

The migration is one-way like the others, and a v2 file without an `id` is
**repaired** rather than trusted.

### ⚠️ The map does NOT flip the vertical axis

It did, on the reasoning that the screen grows downwards whereas the world
does not. Fine for a right-handed world; Assetto Corsa's is **left-handed**,
so the map came out **mirrored** — a left-hand corner leaned right on screen.
Théo saw it immediately, and that is the only way it could be settled: the
reasoning is precisely what was wrong.

The test therefore does not ask "where is north" but **whether the drawing
turns in the same direction as the track** — the sign of the transformation,
also checked at several rotation angles.

### The two axes, not to be confused

- **`version`** — how values are **encoded** on disk. v0: FOV as `1/(fov+15)`.
  v1: FOV in degrees. Migration tested, one-way.
- **`interpolation_mode`** — which **curve maths** apply. `legacy` reproduces
  CamTool 2, quirks included; `fixed` applies the corrections.

Collapsing them would be tempting and wrong: migrating the encoding must not
change the curves of an edit already made. A migrated CamTool 2 file is
therefore **v1 + legacy**.

**The two "legacy" checkboxes in the probes panel are no longer preferences.**
`playback.applyMode` derives them from `interpolation_mode` on load, and the
ATR panel shows the mode and lets you change it deliberately. Answer to the
question "should they be ticked for a CamTool 2 file?": **no, the file says
so.** The checkboxes remain in the probes panel as a diagnostic tool.

## Remaining work items, by increasing size

1. ~~**Complete `docs/ui-inventory.md`**~~ — **done.** Only one point remains,
   the spline sampling rate, and it requires the game: fifteen seconds of
   slow-motion replay with `dev_record_trace`, the `rtm` field of the trace
   gives the answer. Everything else is settled, including the step of each
   parameter, the two fine-setting divisors (`/5` and `/10`, probably an
   accident), and the fact that `Focus point` and `FOV` escape the general
   rule.
2. ~~**Pit cameras**~~ — **done, to confirm in game** (`core/pitlane.lua`).
   Car in the pits: second selection pass over the pit cameras only, the track
   camera remains if the file has none. "In the pits" is decided as in the
   legacy: by the `track_spline` and `pit_spline` of the file when it has both
   (which is the case for Red Bull Ring), otherwise by CSP's
   `car.isInPitlane`. A deliberate divergence from Théo, the "last camera" (#8
   of the `docs/legacy.md` register). The sweep, which runs on the track,
   still only sees 9 cameras out of 11 at Red Bull Ring: that is normal. The
   **map** and the **ribbon** show them with the `pit` button (see the
   divergence list above).
3. ~~**Smart tracking**~~ — **nothing to port: the feature is dead in CamTool
   2.** The idea: when an opponent comes within 50 m of the followed car,
   shift the aim between the two and open the FOV to frame the duel, with a
   2.5 s transition from one opponent to the other. But:
   - its only switch is commented out (`ui/settings_layout.py` ~40 and ~47),
     and `data.smart_tracking` starts at `False` with nothing changing it;
   - enabled, it would raise immediately: `update_smart_tracking_values` reads
     an `x` that does not exist (`Camera.py` ~190, the parameter is called
     `the_x`), swallowed by `debug(e)`;
   - `calculate_cam_rot_to_smart_tracking_car` is not called anywhere.

   No user has therefore ever had it. Redoing it would be a **new feature to
   design** (settings to find in game, place in the UI, ATR opinion), not a
   catch-up. Settled with Théo: out of the release.
4. ~~**`camera_use_specific_cam`**~~ — **done** (`core/cameramode.lua`). The
   field is called `AC CAMERA` in the panel and displays CamTool 2's names
   ("steering wheel", "behind", "cockpit"…) rather than a number.

   **What CSP brought**: `ac.setCurrentDrivableCamera` and
   `ac.setCurrentCarCamera` take the camera you want. CamTool 2 could not —
   for the F1 family it **pressed F1 the right number of times** from a
   memorised offset (`CamMode.changeCamModeZero`), hence the manual
   synchronisation the user had to do beforehand. It disappears.

   **The sixth camera of the F1 family exists**, although `ac.DrivableCamera`
   only names five: `steering wheel` and `cockpit` do give two different
   views, verified in game. See `docs/legacy.md`.

   Handing over = requesting the camera **and** ceasing to write the
   transform: `ownShare` at 0 lets AC's view through the grab we keep, so
   taking back control is just putting it back. The change happens on change,
   not every frame, so as not to fight with someone pressing F1.
5. **The UI** (ATR mockup) — the bulk of the work, with no known technical
   risk. The map is done; the track strip and editing from the map remain (see
   the ordered list of the UI section).
6. **File writing** — so far deliberately out of scope. See the one-way
   migration in `docs/legacy.md`: we always write the v1 format.

### Known caveats, non-blocking

- **The fields are empty until a camera is chosen.** `atrCamera` falls back on
  `pbOut.activeCam`, which only exists **once a camera is taken** (the
  playback computation exits early if the camera is not held). Without that,
  all fields display `--` and no gesture has any grip. Clicking a camera in
  the strip or on the map fills them, even without taking the camera. To
  settle: should opening a file be enough to see camera 1?

- ~~**Mouse look**~~ — **ported, to confirm in game** (`core/mouselook.lua`).
  The note that was here described probe 11 of the development window, absent
  from the zip: the real mouse look did not exist at all for the user. It
  covers both cases of CamTool 2: camera held (the file playback hands over in
  1 s and takes it back in 2 s, position frozen, focus at 300 m, shake
  attenuated) and **AC free camera** without holding anything (oriented by
  `ac.setCameraDirection` / `ac.setCameraFOV`). Sliding average over 60
  samples, momentum on release, softened Shift/Ctrl zoom.

  Settled with Théo: keys **Alt / Shift / Ctrl by default**, reassignable (the
  only exception to "no default key"); computation **timed to the clock**, not
  to frames; a click on a window does not turn the camera. **First point to
  check in game**: that `ac.ControlButton` accepts a lone modifier, and
  reports Shift when Alt is already held — the "9. Modifier keys" probe now
  displays the three states seen by the shortcuts next to the raw states.
- **`transform_loc_strength`** is not applied (it is 1.0 on the 566 reference
  cameras and is never keyframed, so has no effect today).
- **On a CSP without `isTrackOpen` (0.2.11), an A-B track is drawn closed**: a
  line joins its two ends on the map. Deliberate fallback of PR #39 — better
  than an app that does not open. The rest of the app was verified in game on
  0.2.11 by Théo (loading a camera, changing values, moving the slider). No
  minimum CSP version is declared in the manifest.

## 🎯 The navigable ribbon — branch `replay-seek`

**Two zones, and the background distinguishes them.** A thin rule at the top —
distances along the lap, names of the portions when the circuit provides them
— and below, the camera segments as before. The background of the rule is what
does the work: it makes the cut obvious without a word, which an explained cut
never achieves. It is 16 px and not the ten-odd requested, because a line of
text is 13 and a rule where you cannot write a distance is a row of marks that
measure nothing.

**A name wins over a number.** The two do not fit on the same line: where the
circuit has named the portion, the distance abandons its label and keeps its
mark. You read the number on the neighbouring marks, that is what a rule is
for.

**The names come from the file, not from a probe.** `ac.getTrackSectorName`
answers position by position; the rule draws a name **across** the portion it
covers, so it needs the bounds. `core/sections` cleans up what
`ac.INIConfig.trackData('sections.ini')` returns: reversed bounds, a name made
of three spaces, a portion straddling the line (split in two, like the camera
that holds the line), a value that is not a number. File read once per
circuit.

**The playhead** crosses both zones, with a triangular handle in the rule. It
follows the replay on its own. You move it by clicking or dragging **anywhere
on the rule** — aiming at five pixels of triangle before anything moves is a
test of dexterity, not a gesture. A click is a one-frame drag, so the two are
the same code.

**The drag is deliberately coarse**: one jump every 100 ms, a single probe, no
convergence. Ordinary seeking probes at **every frame** until it lands right —
that is sixty repositionings per second during a drag, and for nothing, since
the pointer moved in between. A wrong landing stays in place until the next
tick; by then the frame loop has noted where we landed, so the correction is
better informed than a second probe would have been. **The exact landing
happens once, on release.** Sound is muted for the whole gesture, not per jump
— which is why the volume was taken out of the `seekJob`.

**The click no longer moves the replay, and neither does Shift.** The previous
state made click = select *and* bring the car, Shift+click to abstain. Settled
by Théo: moving the replay on every selection hinders camera creation —
choosing a camera to edit is not asking to go and look at it — and a hidden
modifier is known only to its author. The map follows the same rule: it must
say the same thing as the ribbon or neither can be trusted. "Bring the car
here" remains in the right-click menu, in so many words.

**The double-click keeps the same meaning everywhere: edit the text of the
item.** On a field, the value; on a segment, the name. It is the universal
convention, from the file manager to Photoshop layers — so no "double-click =
go to the start of the camera", especially since the gesture is already
covered twice, by Up/Down and by the right-click menu.

**The bridge between the two worlds.** The ribbon speaks in track positions, a
replay is addressed by frame number, and nothing in the game converts. But the
app already reads both side by side every frame: `core/seek.lua` writes the
correspondence as it goes. One slot per quantised position (1024, i.e. ≈ 6.8 m
at Spa), the last frames where the car passed there. Cost per frame: a
multiply, a floor, a write. **No allocation**, a size that cannot grow, an
index cleared if the replay or the car changes.

**Several frames per slot, and that is the whole point.** A replay is laps
over the same positions: "bring the car here" means the **nearest passage in
time**, never the first lap. One frame per slot would always answer the first
— which looks right on a one-lap replay and sends you back to the start on
every real one.

**Zone never played**: estimate, jump, read the gap, correct, five attempts at
most. Each probe enriches the index. Without convergence, we stay at **the
nearest reached** and the status line says so — never a silent jump.

**Two traps found by the tests, not by reading:**

- **The shortest path is not always available.** Near the start of a replay,
  the nearest passage is often *before* frame zero; clamping at zero left the
  search stuck against the wall repeating itself. When the short path leaves
  the replay, we take the long one, which is the same place one lap later.
- **A car at a standstill** occupies thousands of frames in a slot: one
  passage, one entry, otherwise it chases away all the real laps.

**Escape is left to the game.** It quits the replay, and the app *can* hold it
(`ui.captureKeyboard`, tried and functional) — but holding the key leads the
hand to look for it, in an application where the same key, an instant later
with no field open, ends the session **with all unsaved cameras**. An undo
gesture is not worth that risk: settled by Théo. A drag is cancelled with a
**right-click**, an entry by **clicking elsewhere**. Deliberate divergence
from the designer's contract, noted in it.

**What it does not do**: no undo entry. Moving the replay is not a data
modification.

Sound is muted during jumps (CamTool 2 had artefacts on position changes),
unless the audio probe already holds the volume.

## ⌨️ Keyboard shortcuts and playback indicator

**The shortcuts** walk through keyframes and cameras, and **move the
playhead** — exactly the jump keys from one edit point to the next in Premiere
and Resolve. At the ends it **stops** — looping would send a lap backwards
under a held key, and order is the only thing a camera set possesses.

⚠️ **None has a default key, and that is the important point.** They were the
four arrows, which reads well on paper — an arrow jumps to the next edit
point, as everywhere. Here it is wrong: what you spend the session doing is
**flying in free camera** to place a shot, and AC's free camera moves with the
arrows. Every press intended to move the view also moved the selection and
took the replay with it. Found by Théo while placing his second camera.

No obvious free key to replace them — the free camera has the arrows, WASD and
the mouse —, so they are declared, listed in the `?` panel, and whoever wants
them picks. **The names changed at the same time as the defaults**:
`ac.ControlButton` retains a binding under its name, so removing the default
does nothing for anyone who already has the old one registered — that is,
exactly the person who reported the problem. A new name is a new entry, with
no key.

⚠️ **The four Shift variants have been removed.** They walked through without
moving the replay: the keyboard half of the ribbon's Shift+click. The click no
longer moves anything, so they no longer had anything to abstain from. Whoever
had bound them keeps four dead entries in `controls.ini` — no effect, and less
costly than dragging along a shortcut that does what the key alone does.

**Through `ac.ControlButton`, never through a keyboard hook.** CamTool 2's
mechanism is verifiable in its code: `classes/hotkey.py` calls
`keyboard.add_hotkey`, and the vendored `keyboard/` library installs a
**global low-level hook** (`WH_KEYBOARD_LL`). All the keys of the machine pass
through it before reaching their recipient, and the callback runs in AC's
embedded Python 3.3 — busy every frame with `acUpdate`. It is in the path of
**all** keys, including for those who do not use the app.

`ac.ControlButton` has nothing in that path: AC reads its inputs as usual and
tells us that a binding it already knows has triggered. Our cost is a handful
of comparisons **in our frame**, not in the keyboard's.

It is indeed issue **#34**, and its cause is confirmed by the author himself
in the thread. The `docs/legacy.md` register now documents it, with the second
problem the thread mixes with the first. The keys are **defaults**: they live
in `controls.ini` and are rebound from the `?` panel, SHORTCUTS section, with
CSP's widget.

⚠️ **The trap, handled in a single place**: when a field has the keyboard,
Space writes a space and the arrows move the cursor. `shortcuts.pressed`
checks `wantCaptureKeyboard` once for all shortcuts, present and future —
CamTool 2 handled this with its own flags and got it wrong in places.

**The ▶ / ⏸ indicator** shares the header line, without enlarging it. It
**reads** and does not command: `ac.getGameDeltaT()` returns zero when the sim
or the replay is paused, so it is correct whatever the origin — AC bar,
another app. A three-frame hysteresis prevents it from blinking, because a
blinking icon is the same lie told faster.

**No play/pause button**, and it is written in the DLL table of
`docs/legacy.md`: no CSP API pauses a replay. The only workaround — CamTool
driving the slider permanently — would change the replay's behaviour for
everyone. Ruled out by Théo.

## 🚫 No more tooltips

Settled by Théo in front of the game, and the reason generalises: **a bubble
displays on top of the panel it explains**. What it covers is the line under
the cursor and its neighbours — precisely what you look at while dragging a
value. A help that hides the work is not a help.

No sentence is lost: the 32 are written and the 32 reach the screen, in the
**status line**, always visible, which costs not a pixel of height and now
also carries the gestures — the second half of what the bubble contained. The
delay, which only existed to stop the bubbles blinking, goes with it.

The file name and the ▶/⏸ indicator each had one, and the file name's fell
right on the ribbon. A test sweeps the whole panel: it fails if anything still
displays one. The divergence is noted in `docs/ui-interactions.md`, next to
the one about Escape.

**The key bindings have their own `keys` button**, next to the `?`. They hung
at the end of the legend, on the grounds that whoever reads what a key does is
where they will want to change it — it was the opposite: those are two
separate errands, and the bindings were only reachable by opening a wall of
text on the diamonds. Only one of the two panels opens at a time.

## 🔎 Three gaps found by usage

None of them was visible outside the game, and all three came from a CamTool 2
gesture that had been lost without anyone noticing.

**The fields show the live camera.** A parameter with no value displayed `--`,
including in free camera — so you pinned with the diamond something you could
not see. Yet that is *the* gesture the tool is built on: place the view, then
pin it. `liveValue` now reads the game camera (`ac.getCameraPosition`,
`getCameraForward`, `getCameraFOV`) when the reading has nothing to say, and
the field displays it **in grey**: it is not yet this camera's value, the
diamond is what makes it become one.

Roll and focus distance have no reading: AC gives a vector, not an angle, and
nothing says what the lens is focusing on. They stay at `--` rather than
inventing a zero.

**Creating a file from nothing.** Every entry path went through loading: a
fresh session could only work on someone else's set, and `+cam` answered "load
a file first" — true and of no help, since there was no file of your own.
**Double-clicking the name with nothing loaded creates the file**
(`data.newDocument`), and the track prefix is added if missing, without which
the file would never have been offered again on that circuit.

### File names no longer show anything but the name

`spa_-theo.json` is three things stuck together: the track, the chosen name,
the format. Only one belongs to the user. The panel showed the whole string
**and gave it to the field that renames** — so the prefix and the extension,
editable, inside a box that asks for a name, and deleting a piece of it
produces a file that the app will never offer again on that track.

`core/filename` separates and reassembles, assuming that what was typed can be
anything: a prefix and an extension just seen, one of the two duplicated, a
stray slash, a trailing dot that Windows silently swallows. A name that leaves
nothing once cleaned up is refused rather than written as `.json`.

And **the browsing position follows the save.** Naming a set is what makes it
yours; leaving the arrows where they were made the file just written look as
if it did not exist.

### `+cam` can be the first thing you do

`+cam` with no file answered "no file yet". True, and unhelpful: naming a file
is a machine chore, asked at the only moment when nobody wants it — the one
where you are looking at the corner. So `+cam` creates the set, the banner
says "unsaved set", and `Save` **opens the name field** instead of refusing.

**Saving under a name**: there was no way to do it at all. `Save` overwrote
the loaded file, so a set could never become yours. **Double-click on the file
name** — the same gesture as renaming a camera on the ribbon, applied to the
thing whose name it changes.

**The `+cam` / `-cam` buttons are back.** The right-click menu remains: it
knows *where* you were aiming. But it costs a click for the common case, and
Théo is right that a click counts in a gesture done forty times. So: buttons
for "here and now", menu for "at this precise spot".

## 🏷️ The number on the segment, the name in the status line

**The segment carries its number, and nothing else; the name goes in the
status line.** Today the label has three states — the name if it fits,
otherwise the number if it fits, otherwise nothing, except the one under the
cursor written above the ribbon — and nothing on screen says which one you are
in. *"It is not clear that sometimes a number is shown, sometimes the name"*,
and that is right: a label whose nature changes with the space available does
not read, it is guessed. The number stays because it is what makes a set
**countable**; the name now has a place that never runs out of room.

**A segment too thin even for a digit stays empty**, and it costs nothing: it
keeps its tint and its relay stroke, so it can be seen and clicked, and
hovering names it. What goes away is the writing of the name **above** the
ribbon when the segment was too narrow — the third state, the one that
encroached on the diamond row.

**The same name on map hover.** Answer to Théo's question: yes, but **not
written on the trace**. A trace is a curve, a name a rectangle; laying one on
the other requires either rotating the text or drawing a leader line, two
things that cost a lot and read badly on a circuit that folds back on itself
like Spa. The map already knows which camera is under the cursor — it draws
the hover ring with it — so the name goes into the **status line**, the same
one as the ribbon. A single place for the same question, whatever surface is
hovered. A test fails if the map writes anything at all on the trace.

## 🛑 Loading no longer destroys silently — issue #26

Loading a file replaces the whole document and empties the undo stack: no
going back. And the button that does it is the one you click to read which
file is open. The ticket puts it better: *"if the user has started creating
cameras and presses by accident, he loses everything"*.

So: **if there is unsaved work, the first click arms and the second loads**,
as Reset already does. Armed, the button says so itself
(`lose changes? <name>`) rather than murmuring it in the status line — that is
the lesson Reset had already cost. What counts as "unsaved" is the depth of
the undo stack, that is **the same signal as the `Save *` asterisk**: the two
cannot contradict each other.

**A hole found along the way, in Reset.** The undo of the question tested
`next(actions) ~= nil` — but `hint` is an action, and it is set on every frame
where the pointer is somewhere on the ribbon or on the playback indicator. An
armed confirmation therefore disarmed itself as soon as the mouse crossed the
panel — which it does to get back to the button. `actedOn` ignores `hint`, and
a test fails if the rule comes back.

**What it does not do**: the `<` `>` arrows load nothing, they only move the
browsing position — nothing to confirm on that side.

## 🔍 #16 — two measured and fixed causes, **and the symptom remains**

⚠️ **Do not mark #16 as resolved.** Théo tested after the two fixes below:
*"sometimes I get no slip, sometimes I do, it is hard to say what causes it"*.
So what is written here is what we **know**, not the solution.

### What the camera aims at

Not the car: a blend built on its **last 50 positions** (`core/tracking`).
That is what makes the pan smooth, and it is the exact port of
`Camera.calculate_cam_rot_to_tracking_car`. The target is
`car + 0.1 × (car − mean)`.

Two moments fill this buffer with positions that no longer mean anything, and
both were real defects.

### 1. After a replay jump — fixed, 1 to 3°

The buffer was never cleared when the replay moved. The next frame, the 50
positions still speak of a place the car has left. `50 frames` to recover,
`49 m` of aim error on the first one for a 500 m jump.

**But what counts is the angle, not the distance** — the offset points *along*
the jump:

| Jump | Angular error |
|---|---|
| Straight toward the camera | **0.00°** |
| 500 m sideways | 0.99° |
| Oblique | 0.81° |
| Small jump, camera close | **2.61°** |

Fixed by `playback.jumped`, triggered on a car movement of more than 2 % of
the lap in a single frame — so the AC replay bar counts too.

### 2. On camera take — fixed, 20 to 89°

The history was primed with 50 copies of **the world origin**, to reproduce
what CamTool 2 does on startup. For 50 frames, the shot arrives from the
middle of the map.

**The geometry decides the magnitude, and that is what fooled me once.** A
first measurement gave 0.44° — camera 460 m from the car, origin almost
aligned behind it, the only arrangement that cancels the effect. With
realistic geometry (trackside camera at 40 m, circuit 1.1 km from its origin):
**20.5° over 0.82 s**. And `tests/test_trace_replay.lua` had been saying so
all along without anyone reading it: without the zero fill the aim was "out by
1.56 rad" — **89°** — on a real recorded session.

`legacyZeroFill` is therefore no longer driven by the file's mode. Reproducing
it buys nothing: that transient exists only at the instant the camera is
taken, and that instant is in no render — you activate, *then* you record. No
edit already made changes. The switch remains: `tests/trace.lua` asks for it
explicitly, and the probe panel can turn it on to compare.

> The trap found while fixing 1: the first draft called `resetHistory`,
> which obeys `legacyZeroFill`. On a legacy file, fixing the jump
> therefore made it **worse** — the aim arrived from the track origin.
> Hence `playback.jumped`, separate: a jump **always** re-primes from
> live.

**Golden master regenerated**: 24 lines, all between frame 8 and frame
48. Nothing beyond startup moves, which is the expected shape.

### What remains, and how to capture it

The symptom persists and **it is intermittent**. That is the most useful piece
of information we have: the two mechanisms above are themselves
geometry-dependent, so "sometimes yes, sometimes no" does not fully exonerate
them — but they are fixed, so something else remains.

Leads, in order of seriousness:

1. **`ownShare` and the camera mode change.** The SDK is explicit: "once
   `.ownShare` reaches 1, CSP would switch current camera mode to free
   camera". That switch could very well carry AC's own smoothing — and it
   **would depend on the AC camera active before the take**, which would
   explain exactly the intermittence. The probe panel already carries an
   `ownShare` ramp labelled "candidate fix for issue #16".
2. **The inertia of AC's free camera** once the mode has switched. The
   **playback error** probe is made for that: it compares what we request at
   frame *n* with what AC reports at frame *n+1*. If AC smooths, the
   difference is non-zero and decreasing.
3. **The priming of the held aim** (`haveAim`), which reads
   `cam.transformOriginal.look` — therefore where the view was pointing
   **before** the take.

**Protocol for turning "sometimes" into a table**, to be done in game:

| To note at each attempt | Why |
|---|---|
| The AC camera active before pressing `Take camera` (F1 cockpit, F3 TV, F7 free…) | discriminates lead 1 |
| Replay playing or paused | a time-related transient shows at standstill |
| The playback error in the probe panel, during the second that follows | discriminates lead 2 |
| Where the view was pointing before the take | discriminates lead 3 |
| Slip: yes / no | the column we are trying to explain |

Five to ten rows of that table are worth more than any rereading of the code:
twice already, the measurement has contradicted what the reading suggested.

## 📦 Shipping a version

**A single zip, both apps inside.** CamTool 3 is in beta and requires CSP;
CamTool 2 requires nothing and does everything. Shipping both means shipping
the fallback with the product — someone who hits a gap reopens CamTool 2 in
the same session, their files intact (CamTool 3 never writes into CamTool 2's
folder, and that is tested). We will split when 3 stands on its own.

The procedure:

```
git tag v3.0.0-beta.1
git push origin v3.0.0-beta.1
```

The rest is in `.github/workflows/release.yml`: it re-runs the tests and
**stops if they fail** — a pipeline that cannot refuse is only a faster way to
publish a broken build, and the tag is precisely the moment when nobody
watches the test output. Then it builds the zip, stamps `VERSION` into the
manifest from the tag, and creates a release **as a draft**. You write the
notes and you publish.

**What goes into the zip is decided by `.gitattributes`**, not by a second
list in the workflow that would drift from the first. Excluded are: `tests/`,
`tools/`, `docs/` (which holds the project notes), `.github/`, and the mockup `atr-new-ui.png` (2
MB, i.e. four fifths of the weight). `LICENSE` goes in — GPL v3 obligation,
not politeness — and `README.md` too, because it is the only manual someone
has once the zip is open.

The zip opens directly onto `apps/` and `content/`: **the repository already
has the shape of the game folder**, so `git archive` produces the install tree
with no reformatting at all. No wrapper folder — that is the classic way for a
mod to look installed and do nothing.

**CamTool 2 ships as it is in the repository**, that is, 2.2.2 plus the trace
recorder (`classes/trace.py`), which serves as the oracle for the port. Off by
default and impossible to turn on by accident: `settings.json` is not tracked
by git, so it never goes into the zip, and `load_settings` replaces the whole
dictionary with the file's contents — an existing setting does not have the
flag and will not get it. Off, the hot path is 2.2.2's: `trace.begin` returns
`None` and the caller takes the real `ctt`.

What that leaves: one method call per frame returning `None`, and one
`acShutdown` entry point under `try/except`. **Settled by Théo**, who verified
in game that CamTool 2 starts and works: we ship as is, and the release notes
do not mention it. Do not reopen this to exclude `trace.py` from the zip —
that would require neutralising the import and two calls in `CamTool_2.py`,
therefore modifying CamTool 2 for the sole purpose of the release, which is
riskier than what it avoids.

**The probe panel does not go into the release.** It is developer surface: it
knows how to drive the replay and confiscate the game's volume. It cannot
become a separate app — CSP would let two scripts talk to each other via
`ac.connect`, but the whole point of a probe is to read the app's local
variables **at the moment they are computed**; putting a wall between the two
means debugging the wall. The `[WINDOW_...] ID = main` block is therefore
removed from the manifest at packaging time: the Lua stays, no window points
at it any more, and you keep everything while working from the repository.

The cut is in **`core/manifest.lua`**, pure and tested, called by
`tools/strip_window.lua`. Not a `sed` in the YAML: an INI section has no end
marker, and that kind of cut written as a regular expression at the bottom of
a workflow file is how a release silently ships something other than intended.
The real trap — and it has its test: the paragraph that presents the ATR panel
sits **between** the last line of the probe window and the next header, so a
naive cut takes it along. The script **fails** if it does not find the window:
a renamed window would ship the panel we wanted removed, and nobody is going
to read a manifest inside a zip.

Verified locally: 96 entries, 1.0 MB compressed, `VERSION = 3.0.0-beta.1`, a
single window in the shipped manifest.

**The tag carries a `v`**, unlike the old ones (`2.2.0`…`2.2.2`), which stay
as they are. The `v` makes the workflow trigger clean and the version line
continues after 2.2.2.

### Continuous integration

`.github/workflows/tests.yml` runs on every push and every PR: the LuaJIT
suite, and `vermin` on the Python. Neither can say the app works in game —
nothing outside the game can. What they say is that what is verifiable without
it still holds, and they say it **on another machine**, the only way to
discover that a test was only passing on the one that wrote it.

### The icon

`apps/lua/CamTool3/icon.png`, 128 px, generated by `tools/make_icon.py`
(Pillow, on the machine's Python). A generator rather than a hand-drawn PNG:
an icon that nobody can reopen is an icon that nobody can change.

The drawing is not original, deliberately — same red disc, same ring, same
camera as CamTool 2, and a `3`. You find CamTool in a list of thirty apps by
its colour; a successor's icon must be recognised before it is read. The
palette is sampled from `CamTool_2_ON.png`, not invented.

⚠️ **`ICON` is declared per window, not in `[ABOUT]`.** The file alone is not
enough: without `ICON = icon.png` in each `[WINDOW_...]` block, the app list
shows the generic icon. That is nowhere in the SDK — it documents the Lua API,
not packaging — and it was found by looking at the manifests of the CSP apps
already installed alongside (PureConfig, PurePlanner, RSS_Settings): all three
do the same, and all three ship **64×64**.

## ❓ To ask the ATR designer

`docs/ui-interactions.md` **now has its "The ribbon" section**: the two zones,
every gesture, and the reason for those that were discussed. It was written on
Théo's trade-offs, not invented — and it says so at the head of the section.

Still to have him confirm, since the document is his:

- that the ribbon really is **the main browser** — he had said so in
  conversation, it is now written, but by us;
- that the numbered band has been **removed**, usage having settled it as he
  had proposed.

The **`?` legend covers every gesture** — that is what the contract demands of
it ("the only place where help is exhaustive"), and two tests fail: one if a
gesture exists without appearing in it, another if it still promises a removed
gesture.

## Ideas noted, not settled

- **One car per camera.** `ACTIVE CAR` is today a *runtime* line: it shows
  `sim.focusedCar`, the car the replay follows globally, and no file remembers
  one — it is the session state inherited from CamTool 2, reset to car 0 on
  every launch.

  The question came up while specifying "bring the car to the clicked spot":
  aiming for "the selected camera's car" would presuppose that field. Théo
  kept the focused car, which comes down to the same thing today, **noting
  that we could look at the car per camera later**. That would be a real
  feature: one more field in the file, therefore a schema version, and one
  more line in the panel.

- **Focus during mouse look.** Alt held, the focus slides toward 300 m at the
  pace of the re-grip (`InterpolateFrame.py` ~432): with a shallow depth of
  field set on the car, the car goes blurry as soon as Alt is pressed.
  Observed by Théo in game. **Kept as is for now (faithful to CamTool 2)**,
  Théo's decision. Leads for later: keep the file's focus during mouse look
  (the most predictable when you are aiming in order to pin afterwards), or
  keep the autofocus on the car when the camera has one. It is one line in
  `core/playback` (the "the focus goes long" block), plus its test in
  `tests/test_mouselook.lua`.

## Settled decisions (do not reopen alone)

Those four were listed as open, then closed by Théo. Kept here with their
reason, because a closed question with no trace gets asked again.

- **The repository stays in the game folder.** No Windows junction, no move.
  We leave it as it is.

- **`interpolation_mode` stays per file.** Making it per camera would allow
  mixing old and new cameras in the same set: no practical interest, and it
  would double the number of states to keep in mind.

- **#23 was no longer an open decision, just a stale entry.** The fix is no
  longer behind a checkbox since `playback.applyMode` derives both switches
  from `interpolation_mode`. The current behaviour, which suits:

  | File | Mode | #23 |
  |---|---|---|
  | Migrated CamTool 2 | `legacy` (`data.lua:96`) | keeps the bug |
  | Written by CamTool 3 | `fixed` (`data.lua:121`) | fixed |

  And the panel shows the mode and allows changing it deliberately. An edit
  already made therefore does not move, a new set does not inherit the bug.

- **The `SolveCubic` bug stays as it is, in both modes.** That is the point
  that required a verification: it has never been fixed anywhere. `solveCubic`
  takes no mode, the bug is reproduced unconditionally, and `fixed` does not
  touch it. The current behaviour suits, so we do not touch it.

  ⚠️ **Consequence to be aware of: `fixed` does not mean "everything fixed".**
  It covers exactly two things, `legacyLastCamera` (#23) and `legacyZeroFill`
  (#16). The solver's two oddities — **#1** (`SolveCubic` returns `nil` on a
  double root, the camera keeps its value from the previous frame) and **#4**
  (`SolveQuadratic(0, 0, c)` returns the constant) — are reproduced in both
  modes. The registry in `docs/legacy.md` describes them; what follows simply
  says that none of them is wired to the mode.
