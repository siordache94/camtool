# CamTool 2 UI inventory

> **What this document is for.** `docs/project-notes.md` sets the "functional ISO" rule:
> the new UI must cover **100 %** of what follows, and anything missing from the
> ATR mockup is an **omission** to be reinstated, not a simplification. Without
> this inventory, that rule cannot be checked.
>
> It describes **CamTool 2 as it is**, not what it should be.

## How it was put together

Reading `CamTool_2.py` (2604 lines), `ui/*.py`, `classes/hotkey.py`,
`classes/MouseLook.py`, **plus five screenshots of the five tabs provided
by Théo** (version 2.2.0). The elements and their click handlers were
extracted mechanically: the list is exhaustive. Labels, units and
colours come from the screenshots and are cross-checked against the code.

What remains uncertain is marked **⚠️**.

---

## 1. Reading the screen — the colour code

**It is the key to the whole interface, and it comes down to one rule.** There are only
two background colours (`ui/button.py`):

| Colour | Means | Displayed value |
|---|---|---|
| **Red** `(0.75, 0.1, 0.1)` | the parameter **is keyframed** on the current keyframe | the **keyframe's** value |
| **Grey** `(0.5, 0.5, 0.5)` | it **is not keyframed** | the camera's **live** value |

Verified in the code (`CamTool_2.py` ~1114-1160): if
`interpolation[param] == None`, it falls back to the camera value and turns
grey; otherwise red.

**Consequence for the redesign**: the UX rule "make the keyframed/non-keyframed state
visible" from `docs/project-notes.md` is **already satisfied** by this red background.
It is not a matter of inventing an indicator, but of not losing this one.

⚠️ **Screenshot reading trap**: the buttons are **semi-transparent** and
the replay shows through behind them. A grey parameter sitting on a yellow bodywork
looks olive (`Heading`, `Specific cam` in the screenshots). There is no
third state. **This is a legibility defect to fix in the redesign.**

A disabled state exists as well: `disable()` only changes the text's opacity
(alpha 0.5), not the background — see `Focus point` greyed out when `Autofocus` is True.

### Units

Values are **displayed in real units**, while they are **stored
normalised** (see `docs/legacy.md`):

| Displayed | Stored |
|---|---|
| metres (`157.06 m`) | track position 0..1 × circuit length |
| degrees (`8.70°`) | radians, and for FOV the converted form `1/(fov+15)` |
| percent (`100%`) | 0..1 |
| frames (time mode) | milliseconds / refresh rate |

The conversion is done at display time (`set_text(value, …, "m"/"degrees")`).

---

## 2. Header

```
[📹] ◆ CamTool v2.2.0 (1448 m)            [📍] [⏱] [⏻]
```

| Element | Behaviour |
|---|---|
| 📹 camera icon | **Activate Free Camera** (label confirmed by the tooltip) |
| ◆ orange diamond | **Not a CamTool widget** — see below |
| `CamTool v2.2.0` | Title and version |
| `(1448 m)` | **Current car position**, in metres. In time mode: seconds. Empty if unavailable. ⚠️ This is *not* the circuit length. |
| 📍 pin | **position** mode (`pos.png` / `pos_active.png`) |
| ⏱ stopwatch | **time** mode (`time.png` / `time_active.png`) |
| ⏻ power | **Enable / disable** CamTool (`on.png` / `off.png`). Also **F10**. |

### The orange diamond does not belong to CamTool

`__create_header` builds exactly six elements: `free_camera`, `title`,
`the_x`, `activate`, `mode-pos`, `mode-time`. No diamond, and no other
place in the code draws in the header. The app's icon
(`content/gui/icons/CamTool_2_ON.png`) is a red camera, not a diamond.

It is therefore an element of the **Assetto Corsa window frame**, not of
the application. Nothing to reproduce in the redesign.

### Position bar

```
[«] [‹]        157.06 m        [›] [»]
```

Follows the same colour code as the rest:

- **Red** → a keyframe exists here; the value is the **keyframe's**
- **Grey** → no keyframe; the value is the car's **live position**

Displayed in **metres** in position mode, in **frames** in time mode.

Four navigation buttons between **keyframes**: `«` and `»` (large step, images
`prev+.png` / `next+.png`), `‹` and `›` (small step). Two amplitudes on each
side, in both modes.

**Watch out for dead code**: `keyframes__pos_mmm` and `_ppp` (a third
amplitude) are defined but **wired to no button**. Likewise, the header's
replay buttons (`header_replay_mm`, `header_jump_to_keyframe`…) are
**entirely commented out** (`CamTool_2.py` ~262-265): they do not exist in
the application. A naive `grep` makes them show up — they are not to be reinstated.

---

## 3. Side panels

Two numbered columns on the left, side by side:

| Column | Content |
|---|---|
| **1st** | The **cameras**, numbered 1..N, with `-` at the top and `+` at the bottom |
| **2nd** | The **keyframes** of the selected camera, same controls |

The current selection is in **red**, consistent with the general colour code
(`highlight(True)` on the active element).

In the screenshots: 11 cameras, and 2 keyframes for camera 1. `-` deletes,
`+` adds.

---

## 4. Tabs

Five mutually exclusive tabs, stacked vertically: **Camera** · **Transform** ·
**Tracking** · **Spline** · **Settings**.

The ATR mockup removes them in favour of a single view — that is the heart of the
redesign. It only covers the first three (Camera → violet, Transform →
green, Tracking → orange). **Spline and Settings do not appear there: they are
omissions to be reinstated**, not removals.

### Camera tab

**Activation**

| Label | Example value | Type | Step |
|---|---|---|---|
| `Camera in:` | `149.98 m` | **keyboard input** | — |
| `Pit only:` | `True` | toggle | — |

`Camera in` is the **only field with direct keyboard input** in the whole UI. It is the
precedent to follow for the quick entry ATR wants.

**Camera**

| Label | Example value | Step (not keyframed) | Step (keyframed) | Bounded |
|---|---|---|---|---|
| `Focus point:` | `500.00 m` | **× 0.9 / × 1.1** | ± 0.5 m | ≥ 0 |
| `Autofocus:` | `True` | toggle | — | — |
| `FOV:` | `8.70°` | ± 5° | ± 0.5° | ≥ 0 |
| `Specific cam:` | `Camtool` | −1 → 13, cyclic | — | — |

`Focus point` is **greyed out when `Autofocus` is True** — a dependency between
fields to preserve. It is the **only** one in the whole application: `disable()`
is called only once in the 2600 lines of `CamTool_2.py`.

#### Those two do not follow the general rule

`Focus point` and `FOV` do not go through `set_data` but through branches
written by hand in `on_click__camera`. Three consequences, all to be
decided before reproducing them:

- **The focus step is multiplicative** outside a keyframe: `max(0, f − f × 0.1)`
  and `f + f × 0.1`. So **a focus at 0 stays there forever** — the arrows
  can no longer bring it back up. A real trap.
- **Neither Ctrl nor Shift has any effect** on these two fields: the ÷ 4 / × 4
  modifiers are read in `set_data` and `set_camera_data`, not here.
- **The fine-setting factor is not the same**: elsewhere it is the step
  divided by 5 or by 10 (see §8); here it is a second step hard-coded.

On a keyframed `FOV`, the value is decoded into degrees, changed by ± 0.5, then
re-encoded. Going down to 0 this way stores the `0.00001` sentinel of
`convert_fov_2_focal_length`, which reads back as `0.00001` and not `0` — the
only known way to reach this asymmetry from the UI.

`Specific cam` cycles through **−1 to 13**, with `−1` being `Camtool`. The
values 0 to 13 designate an Assetto Corsa camera to which CamTool 2 hands
over without interpolating anything; eleven reference cameras are in this case.

**Shake**

| Label | Example value | Step | Bounded |
|---|---|---|---|
| `Camera:` | `0%` | 0.1 | no |
| `Tracking:` | `0%` | 0.1 | no |

These are `camera_shake_strength` and `camera_offset_shake_strength`. Recall from
`docs/legacy.md`: **only the first is interpolated**, the second is read at the camera
level — that is the concrete element of issue **#25**.

### Transform tab

**Location**

| Label | Example value | Step | Bounded | Reset |
|---|---|---|---|---|
| `X:` | `-173.31 m` | 0.5 | no | — |
| `Y:` | `448.16 m` | 0.5 | no | — |
| `Z:` | `33.40 m` | 0.5 | no | — |
| `Strength:` | `100%` | 0.25 | yes | — |

**Rotation**

| Label | Example value | Step | Bounded | Reset |
|---|---|---|---|---|
| `Pitch:` | `0.76°` | 2.5° | no | **⟲** |
| `Roll:` | `-0.00°` | 2.5° | no | **⟲** |
| `Heading:` | `175.45°` | 2.5° | no | — |
| `Strength*:` | `100%` | 0.25 | yes | — |

A note at the bottom of the panel: **`*except roll`**. The rotation strength therefore applies
to pitch and heading but **not to roll**. That is
`lbl_rot_strength_exception`, whose meaning I was looking for.

`Pitch` and `Roll` have a reset button, **`Heading` does not** — and these are the only
ones in the whole UI with `Spline:` in the Spline tab.

The reset sets the value back to **0**, respecting both levels: on the
keyframe if it is keyframed, on the live camera otherwise.

The lack of a reset on heading is probably **deliberate**: pitch 0 (horizon)
and roll 0 (upright) are useful references, whereas a heading of 0 would point to an
arbitrary world axis. *(Inference, not a certainty.)*

### Tracking tab

**Tracking**

| Label | Example value | Step | Bounded |
|---|---|---|---|
| `Active car:` | `Player` | — | — |
| `Mix:` | `0%` | 0.25 | yes |
| `Extra car:` | `Player` | — | — |

**Offset**

| Label | Example value | Step | Bounded |
|---|---|---|---|
| `Tracking:` | `-0.10` | 0.1 | no |
| `Pitch:` | `0.00°` | 0.5° | no |
| `Heading:` | `0.00°` | 1° | no |

`Tracking` is the only parameter displayed **without a unit**. It is `tracking_offset`,
which sets the amount of anticipation: negative = the camera aims ahead of the car, positive =
behind (see `docs/legacy.md`). The value `-0.10` is the one used by **76 %** of the
reference cameras.

**Strength**

| Label | Example value | Step | Bounded |
|---|---|---|---|
| `Pitch:` | `100%` | 0.25 | yes |
| `Heading:` | `100%` | 0.25 | yes |

### Spline tab

| Label | Example value | Step | Bounded | Reset |
|---|---|---|---|---|
| **`Record`** | full-width **tri-state** button | — | — | — |
| `Speed:` | `100%` | 0.05 | no | — |

**Strength** — all bounded to [0, 1], step 0.1

| Label | Parameter |
|---|---|
| `Location XY:` | `spline_affect_loc_xy` |
| `Location Z:` | `spline_affect_loc_z` |
| `Pitch:` | `spline_affect_pitch` |
| `Roll:` | `spline_affect_roll` |
| `Heading:` | `spline_affect_heading` |

**Offset**

| Label | Step | Bounded | Reset |
|---|---|---|---|
| `Pitch:` | 1° | no | — |
| `Heading:` | 5° | no | — |
| `Location X:` | 0.25 | no | — |
| `Location Z:` | 0.25 | no | — |
| `Spline:` | **5 m in position mode, 10 in time mode** | no | **⟲** |

The `Spline` step is expressed in **real units then converted**:
`5 / ac.getTrackLength()` in position mode. The perceived step is therefore the same whatever
the circuit — to be reproduced.

### The trajectory recording

`Record` follows the same tri-state pattern as the spline buttons in Settings:
**Record → Stop → Remove → Record**.

During recording (`Camera.record_spline`), each sample captures the camera's
position (3 axes), pitch, roll and heading, plus the
track position.

Three details that matter for the port:

- **Cadence**: one sample per second of *replay time*
  (`dt * replayTimeMultiplier`), not real time — the density along the
  track therefore does not depend on the playback speed.
  ⚠️ The reference splines are denser than this rule would lead one to
  expect (31 points over ~5 % of a Silverstone lap). To be clarified.
- **Lap wrapping**: `if abs(x - prev) > abs(x + 1 - prev): x += 1`.
  **That is where the `the_x > 1`** observed in the files are born, and therefore
  what justifies the unrolling in `spline.queryPosition`.
- **The heading is unwrapped at recording time** (`normalize_angle` against
  the previous sample), so the stored values are continuous, without a jump at
  ±π. That is what allows them to be interpolated directly.

### Settings tab

| Label | Type |
|---|---|
| **`Save`** | full-width button |
| **`Load`** | full-width button |
| `Load on startup:` | toggle (`True`) |
| `Enable hotkeys:` | toggle (`True`) |
| `Track spline:` | **tri-state** button (see below) |
| `Pit spline:` | **tri-state** button |
| **`Reset`** | full-width button |

`Enable hotkeys` controls the registration of the Y/U/I/O/P shortcuts
(`classes/hotkey.py`). `Load on startup` corresponds to `load_last_used_data` in
`settings.json`.

**The spline buttons are tri-state**: a single button whose label announces
what it is going to do.

```
  no spline      →  [Record]  → click → recording in progress → [Stop]
  recording      →  [Stop]    → click → stop → [Remove] (or [Record] if empty)
  existing spline → [Remove] → click → deletion → [Record]
```

The screenshot shows `Remove` because Théo already has track and
pit splines recorded. These are the **track** splines (`track_spline`,
`pit_spline`), distinct from the **per-camera** splines of the Spline tab.

### ⚠️ `Reset` is completely destructive

`data.reset()` replaces **both camera lists** (`pos` *and* `time`) with
a single empty camera, **and** empties the track and pit splines.

```python
def reset(self):
    self.mode = {"pos": [Camera_Data(0)], "time": [Camera_Data(0)]}
    self.pit_spline  = {…empty…}
    self.track_spline = {…empty…}
```

**No confirmation is requested**, and CamTool 2 has no undo. An
accidental click destroys all unsaved work. To reproduce **with a
confirmation**, and it is one more argument for the undo stack planned
in `docs/project-notes.md`.

---

## 5. Loading and saving

The form opens **to the right of the main panel**:

```
[ init          ]  [ Load ] [ Cancel ]
─────────────────────────────────────
  init                            [✕]
```

| Element | Behaviour |
|---|---|
| text field | File name |
| `Load` | Loads (or `Save` depending on the entry) |
| `Cancel` | Closes the form |
| list | Files available **for the current track** |
| `✕` | Deletes the file from the list |

The files are named `<track>_<layout>-<name>.json` and only those of the current
track are offered (`files/data_files.py`).

---

## 6. Keyboard shortcuts

| Key | Action |
|---|---|
| **F10** | Enable CamTool |
| **F1, F2, F3, F5, F6, F7** | Disable (AC's camera keys) |
| **Y, U, I, O, P** | Load data files 1 to 5 |

Y/U/I/O/P are **conditional**: registered only if `Enable hotkeys` is
true, removed otherwise.

---

## 7. Mouse and modifiers

| Gesture | Effect |
|---|---|
| Mouse movement | Camera rotation (mouse look) |
| **Shift** held | Zoom in, progressive |
| **Ctrl** held | Zoom out, progressive |
| **Left button held** | **Drives the rotation** |
| Left button released | The camera **carries on with its inertia** |

### The smoothing already exists, and it is not exponential smoothing

`MouseLook` keeps an array of the **last 60 mouse positions**
(`__array_size = 60`, i.e. one second at 60 fps) and drives the camera with their
**average**. That is where the smoothness of the gesture comes from.

The left button controls the updating of this array:

- **held** → the array fills up, the camera follows the mouse
- **released** → the array freezes, the average remains, **the camera carries on with
  its momentum** and stops gradually

This corrects a reservation noted earlier in `docs/etat.md`: the port sends
the raw mouse delta, and I had assumed that exponential smoothing would be enough.
**Better to reproduce the moving average over 60 samples**, which is what
the videographers actually have in their hands.

The zoom also has its own inertia: `release_factor` follows a sine curve
on press as well as on release — it does not stop abruptly.

### In the panels, the same keys do something else

| Key | Effect on the step |
|---|---|
| **Ctrl** | ÷ 4 |
| **Shift** | × 4 |

⚠️ **Semantic collision**: Shift and Ctrl mean ×4 / ÷4 in the panels,
but zoom in / out in mouse look. `docs/project-notes.md` requires keeping the
modifiers — therefore also keeping this ambiguity, or resolving it
explicitly with Théo.

---

## 8. The interaction model — what constrains the redesign

Almost every parameter is an `Option` widget:

```
[ Label ]  [ ◀ ]  [   value   ]  [ ⟲ ]  [ ▶ ]
                                   ^ optional
```

### The panel edits the **selected** keyframe, not the playback position

A key point, and easy to miss: `CamTool2.data()` returns
`keyframes[self.__active_kf]`. The parameters you see and modify are
therefore those of the **keyframe selected in the right-hand column** (§3), not those
of the place where the car is. The two look alike when you have just
placed the keyframe, and diverge as soon as you navigate.

The code likewise distinguishes the **edited** camera and the **live** camera:
`data("camera", slot_camera=True)` reads `self.__active_cam`, the selection;
`slot_camera=False` reads `data.active_cam`, the one the car's position
has made active. You edit one camera while another is on screen.

### Clicking the value toggles the keyframe

**It is not an input field.** Clicking the central value adds or
removes that parameter **from the selected keyframe** (`set_data`, action `toogle` —
the typo is in the code):

| State | Effect of the click |
|---|---|
| keyframed (red) | value set to `None` → **keyframe removed** |
| not keyframed (grey) | **keyframe created**, with the camera-level value *or* the camera's live value depending on the parameter — see the table below |

This is the constraint `docs/project-notes.md` points out: the quick-entry gesture wanted by
ATR **cannot be the click**, which is already taken.

### The arrows act on two levels

| State | Target of ◀ ▶ | Step |
|---|---|---|
| **keyframed** | the **keyframe's** value | `step / 5` (`set_data`) or `step / 10` (`set_camera_data`) |
| **not keyframed** | the **camera-level** value | full `step` |

**There are two divisors, not one.** `set_data` divides by 5, `set_camera_data`
— used by the whole Spline tab — divides by 10. Two different numbers
in two functions that do the same thing: the question "intentional or
accident?" tips clearly towards accident. **To be unified in the
redesign, with Théo's agreement**: it changes the feel of adjustment on existing
cameras.

Ctrl (÷ 4) and Shift (× 4) apply in both functions, at both
levels — but **not** to `Focus point` or `FOV`, which have their own code.

#### The step of each parameter

Exhaustive survey of the calls. "Bounded" means clamped into 0..1.

| Parameter | Step | Bounded | Value when the keyframe is created |
|---|---|---|---|
| `loc_x` `loc_y` `loc_z` | 0.5 m | no | **camera's live position** |
| `rot_x` `rot_y` `rot_z` | 2.5° | no | **camera's live orientation** |
| `transform_rot_strength` | 0.25 | yes | camera level |
| `transform_loc_strength` | 0.25 | yes | camera level |
| `tracking_strength_pitch` | 0.25 | yes | camera level |
| `tracking_strength_heading` | 0.25 | yes | camera level |
| `tracking_offset` | 0.1 | no | camera level |
| `tracking_offset_pitch` | 0.5° | no | camera level |
| `tracking_offset_heading` | 1° | no | camera level |
| `tracking_mix` | 0.25 | yes | camera level |
| `camera_shake_strength` | 0.1 | no | camera level |
| `camera_offset_shake_strength` | 0.1 | no | camera level |
| `spline_speed` | 0.05 | no | camera level |
| `spline_affect_loc_xy` `_loc_z` | 0.1 | yes | camera level |
| `spline_affect_pitch` `_roll` `_heading` | 0.1 | yes | camera level |
| `spline_offset_pitch` | 1° | no | camera level |
| `spline_offset_heading` | 5° | no | camera level |
| `spline_offset_loc_x` `_loc_z` | 0.25 m | no | camera level |
| `camera_focus_point` | see Camera tab | ≥ 0 | **camera's live focus** |
| `camera_fov` | see Camera tab | ≥ 0 | **camera's live FOV** |

⚠️ Creating a keyframe therefore does not always take "the camera-level
value". For position, rotation, focus and FOV, it takes **the
camera's live value** read at the instant of the click (`ctt.get_position`, `get_pitch`, `get_roll`,
`get_heading`, `get_focus_point`, `get_fov`). That is what makes the gesture
useful: you place the camera, then click to freeze it.

---

## 9. What is still missing

A single point, and it needs the game.

### Spline sampling cadence

The code's rule is clear and has **never changed**: `record_spline` is
called once per frame from `Camera.refresh` with `dt × replayTimeMultiplier`,
accumulates, and takes a sample when the total exceeds 1 — i.e. **one
sample per second of replay time**. The line is kasperski's, imported on 7 August 2021
and never touched since (`git log -S`).

The reference files contain 6 to 8 times more than that. Measured by cross-checking
the splines of `ks_silverstone_gp-seb.json` with the time the car actually takes
to travel each portion, taken from a recorded trace:

| camera | points | lap portion | replay time | expected at 1/s |
|---|---|---|---|---|
| 2 | 31 | 0.0031 → 0.0512 | 3.7 s | ~4 |
| 3 | 35 | 0.0527 → 0.1114 | 5.3 s | ~5 |
| 4 | 47 | 0.1132 → 0.1930 | 12.3 s | ~12 |
| 5 | 39 | 0.1947 → 0.2622 | 5.5 s | ~6 |
| 13 | 44 | 0.8467 → 0.9326 | 11.4 s | ~11 |

Two hypotheses are **ruled out**: the code has not changed since these
files were created, and `record_spline` is not called several times per
frame.

Only one remains, and it can be checked in fifteen seconds of gameplay: **what
does `replayTimeMultiplier` equal in slow motion?** If Assetto Corsa answers with a
number **greater** than 1 — a time-stretch factor rather than a
speed — then filming in slow motion accumulates faster while the car
advances less, and the observed density is explained exactly. If the value is
less than 1, the density is invariant with playback speed and we will have to
look elsewhere.

**The test**: record a trace (`dev_record_trace`) while putting the replay
in slow motion for a few seconds. The `rtm` field of each frame gives the
answer directly, without instrumenting anything else.

### Traps noted, not to be reproduced

- **Dead code**: the header's replay buttons are commented out, and the
  third navigation amplitude (`_mmm` / `_ppp`) is wired to nothing. A
  `grep` makes them show up as if they existed.
- **`Reset` without confirmation** destroys both camera lists and both
  track splines, with no possible undo.
- **Panel transparency**: the replay shows through behind the values and
  distorts the reading of the colours.
- **Shift / Ctrl have two meanings** depending on whether you are in the panels (× 4 / ÷ 4) or
  in mouse look (zoom in / out).
- **A `Focus point` that has fallen to 0 no longer comes back up**: its step is multiplicative
  (× 0.9 / × 1.1), so the arrows can no longer do anything with it.
- **`Focus point` and `FOV` ignore Ctrl and Shift**, alone in the whole UI.
- **Two fine-setting divisors** coexist, `/ 5` and `/ 10`, depending on which
  function processes the parameter.
