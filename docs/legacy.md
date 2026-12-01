# CamTool 2 — accumulated knowledge

> Everything that has been **established** about the existing code and data: by
> running the real Python code, by reading the CSP SDK, or by testing in game.
> Stable once written — to be extended, rarely corrected.
>
> Progress is in `docs/etat.md`, the rules in `docs/project-notes.md`.

**Do not write anything here that has not been verified.** This document exists so
the same investigation is not done twice: an unverified hypothesis that slips in
costs more than a gap.

## DLL without source code (`CamTool_1-16.dll`)

Source code unavailable, tied to a specific AC version. Goal: **zero DLL calls in CamTool 3**.
Calls still used in `CamToolTool.py`:

| DLL function | Usage | CSP replacement candidate | Status |
|---|---|---|---|
| `IsAsyncKeyPressed` | Alt/Shift/Ctrl for mouse look | `ac.ext_isButtonPressed` (commented "keys not working") | to investigate |
| `GetPosition` (`get_position_old`) | avoids stuttering, issue #20 | `ac.ext_getCameraPositionAxis` (frame timing?) | to investigate |
| `GetHeading` | camera heading | `ac.ext_getCameraYawRad` / `ext_getCameraDirection` (sign/axis convention?) | to investigate |
| `GetRoll` | roll (via asin) | `ac.ext_getCameraRollRad` (commented "not working") | to investigate |
| `SetReplaySpeed` | replay speed | to be found | to investigate |
| `GetVolume` / `SetVolume` | audio fade on camera change | `ac.ext_*AudioVolume` causes sound bugs | to investigate |

The statuses above remain "to investigate": they concern the replacement
**in Python**, in `CamToolTool.py`, and nobody has tested these `ac.ext_*`.

### Lua/CSP equivalents — validated in game by Théo (POC `apps/lua/CamTool3/`)

| DLL function | Lua equivalent | Validated in game |
|---|---|---|
| `IsAsyncKeyPressed` | `ac.isKeyDown(ac.KeyIndex.Shift/Control/Menu)` | ✅ all 3 detected |
| `GetPosition` | `ac.grabCamera()` → `.transform.position` | ✅ continuous orbit **without stuttering** (#20) |
| `GetHeading` | `.transform.look` (vector, no more angle) | ✅ via the same orbit |
| `GetRoll` | `.transform.up` (vector, no more `asin`) | ✅ via the same orbit |
| `SetReplaySpeed` | **no equivalent**: `ac.setReplayPosition(frame, playCounter)` driven per frame | ✅ smooth slow motion and fast forward |

⚠️ **And still no equivalent for PAUSE.** Verified by scanning the
eighty `ac.set*` of the SDK: nothing puts a replay on pause.
`ui.setKeyboardButtonDown` does not help either — "affects current IMGUI
context only", it does not talk to the game. The only workaround would be the same as
above, CamTool driving the cursor permanently, which would change the
replay behaviour for everybody — **ruled out by Théo**.

On the other hand, **reading** the state is documented and reliable: `ac.getGameDeltaT()`
returns zero "if sim **or replay** are paused", so whatever the origin
of the pause. Hence an indicator, and not a button.
| `GetVolume` / `SetVolume` | `ac.getAudioVolume` / `ac.setAudioVolume` | ✅ ramps without sound artefact |

Also validated in game: `.fov` (degrees, direct), `.dofFactor`/`.dofDistance`,
and `.ownShare` (native AC ↔ script fade, smooth transition → serious candidate for **#16**).

**#38 not reproduced**: no artefact observed when dropping the FOV down to 2°.
That does not mean it is fixed — a case that reproduces the
bug in the Python version is needed first, to compare on an identical scene.

**Reading AC's live camera** (to create a keyframe from the current view):
solved. `transformOriginal` freezes at `ownShare = 1` because AC releases the camera,
but `ac.getCameraPosition/Forward/Up/FOV` keep reporting the live
camera as long as we do not hold it. ✅ Validated in game, including the full
round trip: capture of the current view → grab → exact restoration of the pose.
**This is the "I place the view → I keyframe → I replay" cycle: CamTool's
central building block is proven in Lua.**

**Mouse look**: ✅ works (`uiState.mouseDelta`, gated by a modifier
key as in CamTool 2). Ergonomics reservation: aiming is less
smooth than AC's free camera (F7), which visibly applies smoothing. The POC
sends the raw mouse delta — to be corrected with an exponential smoothing, this is not
an API limitation.

Rules:
- Never add a new DLL call.
- Only remove a DLL call with a CSP equivalent **validated in game** (see "Comparison probes" in `docs/project-notes.md`).
- Document every axis/sign conversion in the code (AC: Y vertical; CSP axis mapping already present in `get_position`).
- Update this table on every advance.

## Data compatibility

- Existing users' JSON files (`data/*.json`) must remain loadable. Reference examples: `data/spa_-init.json`, `data/ks_red_bull_ring_layout_gp-init.json` (to be copied as test fixtures).
- Introduce a schema `version` field + pure, tested migration functions. Never a silent break.
### Register of legacy oddities

Behaviours confirmed **by running the real Python code** or by reading the code
closely. All reproduced identically in the Lua port and pinned by a
test, so that no fix arrives by accident — except #8, a deliberate difference.

| # | Behaviour | Trigger | Observable effect | Test |
|---|---|---|---|---|
| 1 | `SolveCubic` writes `return result` instead of `self.result` → `NameError` | exact double root, simple root in [0,1] | `GetY` swallows it → `None` → `interpolate` swallows its `TypeError` → **camera parameter `None` for the frame** | `test_cubic.lua` |
| 2 | `convert_fov_2_focal_length` returns the sentinel `0.00001` **in both directions** | `val == 0` | `encode` and `decode` are not inverses: `decode(encode(0))` = 99985 | `test_fov.lua` |
| 3 | `1/(val+15)` unguarded | FOV exactly −15 | division by zero. Python raises (exact behaviour of the calling handler **not verified**); Lua returns `inf` which propagates | `test_fov.lua` |
| 4 | `SolveQuadratic(0, 0, c)` returns `c` | degenerate cubic, all coefficients zero except `d` | the constant is served as the curve parameter `t`, without the [0,1] bound | `cubic_golden.lua` |
| 5 | Position mixing: the Y and Z axes use `ctt.get_position(0)` — the **X** axis (`InterpolateFrame.py` ~156 and ~177) | `transform_loc_strength < 1` | Y and Z are mixed with the camera's X coordinate. Copy-paste. **Dormant**: equals 1.0 on all 566 reference cameras, never keyframed | — |
| 6 | `locCameraData.transform_rot_strength = loc_transform_loc_strength` (~119) | `transform_loc_strength` keyframed | the **translation** strength is written into the **rotation** strength cache. **Dormant**: never keyframed in the reference files | — |
| 7 | `self.__shake_offset / info.graphics.replayTimeMultiplier` (`Camera.py` ~644) — division **without assignment**, the result is discarded | offset shake active in slow motion or fast forward | the offset shake is **not** scaled by replay speed, unlike the rotation shake which is. Dividing now would change the rendering of existing cameras | `test_shake.lua` |
| 8 | `is_last_camera` picks the list (pit or track) depending on whether **the car** is in the pits, not on **the active camera** (`data.py` ~125) | car in the pits, file **without a pit camera** | the **first** track camera passes for "the last one": past 0.5 of the track, its keyframes are read one lap back and can freeze (same mechanism as #23). **Not reproduced** — the only difference in the register, settled by Théo: the port decides according to the type of the active camera, as `get_camera_out` already does | `test_pitlane.lua` |
| 9 | The extra car history (50 positions, for `OFF TRACKING` lead) is maintained only **while `MIX` > 0** (`InterpolateFrame.py` ~253) | `MIX` rising back above 0 | the lead is computed on a stale history, or one filled with zeros the first time: aiming wrong for ~50 frames, same family as #16. **Not reproduced**, deliberate difference: the port maintains the history on every frame, and starts a new one when the extra car changes | `test_mix.lua` |
| 10 | Extra car = followed car (the default case, both being 0): `calculate_cam_rot_to_tracking_car` is called twice per frame for the same car | `MIX` > 0 without an extra car chosen | the followed car's history advances two steps per frame, which slightly changes its lead while the mixing changes nothing. **Not reproduced**: the port does not mix a car with itself | `test_mix.lua` |
| 11 | Mouse look counted in **frames**: 60 samples, damping 0.95 and rotation applied per frame (`MouseLook.py`) | any machine that does not run at 60 FPS | at 144 FPS, the same gesture turns the camera ~2.4 times further and the momentum lasts 0.4 s. **Not reproduced**, settled by Théo: fixed 60 Hz clock, identical to CamTool 2 at 60 FPS | `test_mouselook.lua` |
| 12 | Zoom easing starts on "key just released" (`__t_zoom = 0`, mode `"in"`) | app load, free camera | the free camera zooms by several degrees during the first quarter of a second. **Not reproduced**: zoom starts at rest | `test_mouselook.lua` |

A different nature, therefore a different treatment:

- **#2 is an encoding choice**, so it disappears on its own if CamTool 3
  stores the FOV in degrees: the oddity then only lives on in the reader of the
  old files.
- **#1 and #4 are computation bugs.** Fixing them shifts the curves, therefore
  changes videos already edited. To be put behind the version selector.
- **#3 is a validation hole.** Fixing it is safe whatever the
  version: the old code produced no usable value (exception
  on one side, `inf` on the other), so no video can depend on it.

### Assetto Corsa's cameras: a cycle of six, not five

`CamMode.changeCamModeZero` (`classes/CamMode.py`) computes
`numberOfF1 = 6 - last_cam_offset + offset` then subtracts 6 if it overflows:
**the F1 family cycle has six positions** in CamTool 2's model, from
0 to 5.

| offset | CamTool 2 name | CSP `ac.DrivableCamera` |
|---|---|---|
| 0 | chase | `Chase` = 0 |
| 1 | chase far | `Chase2` = 1 |
| 2 | hood | `Bonnet` = 2 |
| 3 | subjective | `Bumper` = 3 |
| 4 | cockpit | `Dash` = 4 |
| 5 | **steering wheel** | **nothing — the enumeration stops at 4** |

The first five match one to one. The sixth has **no name** on the
CSP side, and the question arose whether it existed: requesting it
could have fallen back on the fifth, making `steering wheel` and `cockpit`
identical on screen.

**Verified in game by Théo: they are indeed two different views.** The sixth
position therefore exists, `ac.setCurrentDrivableCamera(5)` reaches it, and
**the SDK's `ac.DrivableCamera` enumeration is incomplete** — worth remembering before
trusting its bounds for anything else.

`CamTool3.lua` keeps the re-reading of `sim.driveableCameraMode` on the
next frame, which logs `WARNING ... settled on N` if the game retains something other
than what was requested. It no longer triggers here; it stays because
another CSP version might not behave the same, and a
silently replaced camera is otherwise invisible.

### One-way migration — settled by Théo

**CamTool 3 reads CamTool 2 files and always writes the new format.**
The new files must not carry the errors from the register above.

**Two distinct axes, never to be merged:**

| Field | Meaning |
|---|---|
| `version` | how the values are **encoded** on disk |
| `interpolation_mode` | which curve **computations** apply (`legacy` / `fixed`) |

Confusing them is the easy mistake: migrating a file to the new encoding must
**not** switch it to the corrected curves, otherwise videos already
edited would change. A migrated file is therefore `version = 1` **and**
`interpolation_mode = 'legacy'`. Only the cameras created in CamTool 3
get `'fixed'`, and the mode is preserved on save.

Implemented in `core/data.lua`, which takes an already parsed table (the JSON
parsing stays with the adapter, on the CSP side) — that is what makes the migration testable
outside the game.

Validation state: the **32** reference files pass the Lua loader,
566 cameras, 1768 FOV values, all decoded between 0.5° and 55.4°, none of them
null or negative. `camera_fov` is the only encoded field;
`camera_focus_point` contains raw metres.

Still open: `interpolation_mode` is **per file**. Making it per camera
would allow mixing old and new cameras in the same set, at the cost
of more complexity. To be decided if the need arises.

- Compatibility covers the **semantics**, not just the JSON syntax: `camera_fov` is stored in converted form `1/(fov+15)` (see `convert_fov_2_focal_length`), the angles are in radians, `camera_in`/`the_x` are normalized 0..1 positions, two modes `pos` and `time`. Any new implementation must reproduce these conventions identically (verified by golden master).

## Known problems and leads (GitHub issues)

Hypotheses from reading the code, **to be confirmed by a test** before any fix:

- **#34 key latency — CAUSE CONFIRMED by the author.** Théo in the thread:
  "I had to add a library to manage the new keyboard shortcuts I have added".
  That is `classes/hotkey.py`, which calls `keyboard.add_hotkey`, and the
  vendored `keyboard/` library installs a **global low-level hook**
  (`WH_KEYBOARD_LL`). Every key on the machine goes through it before
  reaching its recipient, and the callback runs in AC's embedded
  Python 3.3, already busy with `acUpdate`.

  The original reporter could no longer play with the keyboard; a second one
  (`xNAPx`) confirms the annoyance **without playing with the keyboard at all** — free
  camera, AI driver, ReShade toggle. Consistent: the hook is in the path of
  every key, not just of the app's shortcuts.

  ⚠️ **The thread mixes two problems.** The second half of `xNAPx`'s
  message — "the app starts acting weirdly after a while not allowing to
  access free camera anymore" — is not the hook: it is the bookkeeping of
  `CamMode.changeCamModeZero`, which presses F1 a certain number of times
  from a memorised offset (`last_cam_offset`) and desynchronises as soon as
  someone touches the cameras in another way. Both disappeared in Lua, but
  by different means: no hook on one side,
  `ac.setCurrentDrivableCamera` on the other.

- **#38 small-FOV artefacts**: the old `set_fov` adjusted the near clipping (`near = clamp(2 - fov/50, 0.1, 2)`, commented lines in `CamToolTool.set_fov`); the CSP version no longer does → probable z-fighting.
- **#37 interpolation**: each parameter is interpolated independently. Position/rotation: cubic Bézier per channel (`interpolate`) with special corrections on the first and last segment; FOV, shake, tracking offsets/strengths: sine easing (`interpolate_sin`) which marks a stop at every keyframe; recorded splines: linear (`interpolate_spline`). Rotations as separate Euler angles, with no ±π normalization visible in the keyframe interpolation (unlike tracking in `Camera.py`).
- See also the **register of oddities** higher up in this file: six confirmed behaviours, each reproduced and pinned by a
  test in the Lua port.
- **The heading is NOT `rot_z`.** A costly mistake, not to be made again. The final heading
  is a weighted blend of three sources (`InterpolateFrame.py` ~283), each
  brought to the nearest revolution by `normalize_angle` before the blend:
  1. keyframed `rot_z`, weighted by `transform_rot_strength`, blended with the current heading
  2. the recorded spline
  3. **the direction towards the followed car**, weighted by `tracking_strength_heading`
  **98 % of the 566 reference cameras use tracking** (only 8 aim
  without it): for almost all of them, it is source 3 that provides the aim. Any
  camera reading that applies only `rot_z` will point anywhere.
- **Angle convention, explicit in `Camera.calculate_cam_rot_to_tracking_car`** —
  no need to guess it:
  `heading = atan2(dx, dy) + pi/2` and `pitch = atan2(dz, sqrt(dx²+dy²))`,
  deltas in CamTool space (Z-up). Carried over into `core/angles.lua`, with a round-trip
  test that verifies `lookVector` exactly inverts `aimAt`.
- **Axes**: CamTool stores in **Z-up**, AC is in **Y-up**. `position AC =
  vec3(loc_x, loc_z, loc_y)`. Confirmed twice: the track splines put
  all the elevation in `loc_z` (Spa 102 m, Red Bull Ring 63 m), and
  `CamToolTool.get_position` maps CamTool 2's axis to CSP's axis 1.
- **Non-reentrant interpolator**: the `interpolation` singleton stores its working variables in `self` (`self.i`, `self.points`, `self.ratio`…) → possible state leak between calls. To be fixed first during the refactoring (local variables, pure functions).
- **#16 drift — ONE confirmed cause, NOT the whole issue.** `Camera.py`
  initialises its car position history with **50 null vectors**
  (`__max_tracked_car_positions = 50`, filled with `vec3()` = origin). During
  the first 50 tracking frames, the average is therefore pulled towards the world
  origin and the extrapolated position (`latest + (latest - avg)`) overflows in
  the opposite direction. Théo compared the two in game with the POC's checkbox:
  **the drift appears with the zero fill and disappears
  without it.** Quantified since then, outside the game: **20.5° over 0.82 s** for a
  trackside camera, and `tests/test_trace_replay.lua` measures **1.56 rad (89°)** on
  a real recorded session.

  ⚠️ **CamTool 3 no longer reproduces it** (`legacyZeroFill` is no longer driven by
  the file's mode), **and Théo still sees a drift**, intermittently.
  So this zero fill was *one* cause and not *the*
  cause. The follow-up — the sorted leads and the in-game measurement protocol — is in
  `docs/etat.md`, section #16.

  The second mechanism found in the same place: the same history was not
  cleared **after a replay jump**, which is worth 1 to 3° depending on the geometry.
  Fixed as well. Both were real and neither of them closes the issue.
- **#25 shake not keyframable — concrete element.** `camera_shake_strength` is
  indeed interpolated (sine easing), but `camera_offset_shake_strength` has a
  slot in every keyframe and is nevertheless read **at camera level**,
  never interpolated. Same for `spline_affect_pitch`/`roll`/`heading`.
- **#23 last camera buggy — CAUSE CONFIRMED in game by Théo.**
  The last camera is active from its `camera_in` until the end of the lap, then
  past the line until the first one takes over. To
  interpolate across that jump, CamTool reads its keyframes **one lap back**
  (`the_x -= 1`), which assumes they are stored negative.
  Two of the three last multi-keyframe cameras in the reference files
  are (Red Bull Ring `[-0.096 … 0.08]`, Spa `[-0.102 … 0.062]` with a
  `camera_in` of **1.0078**). **The third is not**: le_lancone has its keyframes
  at `[0.947, 0.962, 0.964]`, entirely before the line.
  Yet legacy shifts anyway — it only tests "is this the last one" and
  "`the_x > 0.5`". The query therefore lands at −0.05, before all the keyframes, and
  `interpolate` returns the first one: **the camera freezes on it all the way through.**
  Fix in `fixed` mode: only shift if the keyframes are actually
  stored shifted (`evaluate.hasWrappedKeyframes`). Both behaviours are
  behind a checkbox, legacy by default.
  **Confirmed in CamTool 2**: on `le_lancone` (file `lancia`), the last
  camera should go from 54.2° to 12.3° FOV at 96.36 % of the course. The zoom does
  not happen — it stays frozen on its first keyframe, exactly as
  the mechanism above predicts. The same file in CamTool 3 reproduces the
  bug with the box checked and zooms correctly with the box unchecked.
  Note: the trigger does not test whether this is a circuit, so the bug hits
  rally special stages too, where the shift does not even have a reason to exist.
  **Counter-test passed**: on `ks_red_bull_ring_layout_gp-init.json`, whose
  last camera (UI n°11) crosses the line with 6 keyframes stored shifted,
  the FOV sequence (1.00° → 3.32° → 2.50° → 4.50°) is **identical** with the box
  checked or unchecked. The `hasWrappedKeyframes` detection therefore correctly recognises the
  right case without modifying it. All three levels are validated: bug reproduced
  in CamTool 2, reproduced then fixed in CamTool 3, healthy case intact.
  **Still to be decided: should the fix become the default behaviour?**
  (see "Open decisions" in `docs/etat.md`)

  Two data anomalies found along the way, unrelated to the code:
  `spa_-ATR.json` has a last camera with **a single keyframe** (the shift has
  no observable effect then), and `spa_-init.json` has a last camera with
  `camera_in = 1.0078` — **never activated**, since the selection compares
  `position < camera_in` and the position never exceeds 1.
- No **undo/redo**: plan for a stack of camera state snapshots (small data, JSON) fed by a single modification entry point.
- Any new interpolation method must be **optional** (legacy mode by default) so as not to modify existing videos.
- Visualise the interpolation curves outside the game (matplotlib in `tools/`) to debug without launching AC.
