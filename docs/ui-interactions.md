---
description: CamTool 3 UI interaction rules — gestures, keyframes, tooltips
paths:
  - "apps/lua/CamTool3/ui/**"
---
<!--
  Written by ATR's UX designer, adopted as is. The only changes:
  the frontmatter path (the real folder has no underscore) and this
  note.

  This is a CONTRACT, not a report: it says what the UI must do, not
  what it does. Progress is tracked in docs/etat.md.
-->

# UI interactions — CamTool 3

Rules to apply to **every** parameter field. They take precedence over the habit of wiring each field by hand.

## A single parameter component

All the `< value >` fields (the 21 in the Camera / Transform / Tracking columns, plus any new ones) go through **a single component**. We never write a field by hand. Adding a parameter = one more call, never new event handling.

Anatomy of a line:

```
◆ LABEL
< value unit >
```

- Diamond to the left of the label: keyframe state, clickable.
- Arrows: single step.
- Central area: drag and double-click.
- The unit is always displayed (m, deg, %).

## Gestures — contract, do not deviate

| Gesture | Effect |
|---|---|
| Click on the diamond | creates / deletes the parameter's keyframe at the current position |
| Click on an arrow | one step |
| Horizontal drag on the value | continuous change |
| Double-click on the value | keyboard entry |
| Right-click during a drag | undo, restores the previous value |
| Click elsewhere during an entry | discards what was typed |
| Ctrl held | step ÷ 4 |
| Shift held | step × 4 |

> ⚠️ **Deliberate deviation from the original contract, settled by Théo in game.** The
> contract asked for Escape to cancel a drag or an entry. In Assetto
> Corsa, **Escape quits the replay**: the app can hold the key while
> a field is open (`ui.captureKeyboard`), and it works, but it
> trains the hand to look for Escape in an application where the same key,
> a moment later with no field open, ends the session **with all
> cameras unsaved**. An undo gesture is not worth that. Escape
> is therefore left to the game, and cancellation goes through right-click (drag) or
> clicking elsewhere (entry).

**The scroll wheel never changes a value.** It is reserved for scrolling the window. A scroll does not let you distinguish intent, and since the fields scroll under the cursor during the gesture, a single notch of the wheel could change several parameters with nothing signalling it. No exception, not even behind a modifier.

## Drag details

- **Horizontal only.** A vertical drag would be ambiguous with scrolling.
- **Dead zone** of about 4 px before the drag takes effect: a click that slips must change nothing.
- **Cursor** as a horizontal arrow on hovering an editable value (ImGui: `ImGuiMouseCursor_ResizeEW`). This is what makes the drag discoverable, far better than a help line.
- Sensitivity proportional to the parameter's range; Ctrl and Shift apply as with the arrows.
- A disabled (greyed) field is neither draggable nor typable, and its cursor does not change.

## Undo

- **One drag = a single undo entry**, committed at the end of the gesture, with the value from before it started (ImGui: `IsItemDeactivatedAfterEdit`). Never one entry per frame: that would flood the stack.
- Same for a keyboard entry: one entry on commit.
- Every change goes through the existing single entry point. Never write directly into the camera data from UI code.

## Diamonds

- **Filled**: keyframed here. **Hollow**: keyframed elsewhere in this camera. **Empty**: never keyframed.
- An animated parameter must remain noticeable without staring at the diamond: tint the field slightly.

## Help and tooltips

The explanation block at the bottom of the window is removed. It is replaced by:

1. ~~**One tooltip per element.**~~ **One sentence per element**, which first says **what the parameter does**, then the useful gestures. Priority to cryptic names: `STRENGTH LO.`, `STRENGTH RO.`, `OFF TRACKING`, `STR PITCH`, `STR HEADING`, `MIX`, `AF`.
2. ~~**A delay before display.**~~ Not applicable.
3. **A contextual status line**, a single one, at the bottom of the window: describes what is under the cursor. Always visible, hence discoverable — unlike a tooltip, which you have to know to go looking for. **It is the only channel**: it carries the element's name, its sentence and its gestures.
4. **A `?` button** showing the full legend (diamonds, banner colour code, shortcuts). The only place where help is exhaustive.

> ⚠️ **Deliberate deviation from the original contract, settled by Théo in game.** The
> contract asked for one tooltip per element, with a delay. **There are none
> any more.** A bubble displays *over* the panel it explains,
> and what it covers is the line under the cursor and its neighbours —
> that is, precisely what you are looking at while you drag a value.
> Help that hides the work is not help.
>
> No sentence was lost: all 32 are written, and they go to the status
> line, always on screen, which costs not a pixel of height and covers
> nothing. Point 3 becomes the single channel instead of being the second one.
> A test sweeps the whole panel and fails if anything still
> displays a bubble.

Function names vary with the CSP Lua binding: check in the SDK before reusing the C++ names cited here.

## The ribbon — the main navigation surface

<!--
  Section added afterwards: the original contract was written before the
  ribbon and the map existed. The gestures below were requested by Théo,
  who decided explicitly against the previous version; the reasons are
  his and are written here so they are not rediscovered.
-->

The ribbon is **the** navigator: it is what you look at to know where you
are in the lap. The map says the same in space; it does not drive
the replay.

**Two horizontal zones, and the background distinguishes them.** It is the background that does
the work: it makes the split obvious without a word of explanation, which an
explained split never achieves.

| Zone | Content | What you do there |
|---|---|---|
| **The ruler**, at the top, about fifteen pixels | Distance graduations over the lap, names of the sections when the track provides them (`sections.ini`) | You move the playhead |
| **The segments**, below | One tint per camera, the diamonds of the edited camera | You pick a camera |

> The ruler is 16 px and not the ten-odd asked for: a line of text is
> 13, and a ruler on which you cannot write a distance is a
> row of marks that measure nothing.

**A name wins over a number.** Both do not fit on the same
line. Where the track has named the section, the distance drops its
label and keeps its mark — you read the number on the neighbouring marks.

### The playhead

A vertical line crossing both zones, with a triangular handle
in the ruler. It follows the replay playback on its own.

| Gesture | Effect |
|---|---|
| Click or drag **anywhere on the ruler** | Moves the playhead |
| Drag the handle | Same — it is the same gesture, the handle only says where the playhead is |

**Anywhere, and that is the whole ruler.** Aiming at a five-pixel triangle before
anything moves is a dexterity test, not a gesture. All
editing software lets you pull the whole ruler.

During the drag, the replay follows **roughly**: one jump per 100 ms
slice, a single probe, no convergence. Ordinary seeking probes on
every frame until it lands exactly — that is sixty repositionings per
second during a drag, and for nothing, since the pointer moved in between.
A wrong landing stays in place until the next tick; by then the
frame loop has noted where we landed, so the correction is better
informed than a second probe would have been. **The exact landing takes place
once, on release** — which is also the moment when being within a few metres
starts to matter.

**Sound is cut for the whole gesture**, not for each jump: CamTool 2
had artefacts on position changes, and replaying them once
per jump would be worse than what we avoid.

### The segments

| Gesture | Effect |
|---|---|
| Click | Selects the camera. **Does not move the playhead** |
| Double-click | Renames the camera |
| Drag the red handle | Moves the start of the selected camera |
| Right-click | Menu: bring the car here, add a camera here, delete this one |

**Selecting does not move the replay, and no modifier does.**
A previous state did the opposite — click = select *and* bring the
car, Shift+click to abstain — and both halves were wrong.
Moving the replay on every selection gets in the way of creating cameras: choosing
a camera to edit is not asking to go and watch it, and the instant you were
watching does not come back. And a modifier that disables a behaviour
is known only to its author: nothing on screen can say that Shift existed.

**Double-click keeps the same meaning everywhere: edit the element's text.**
On a value field you type the value, on a segment you type the name.
It is the universal convention, from the file manager to
Photoshop layers. "Bring the playhead to the start of a camera" is covered
twice elsewhere — Up/Down on the keyboard, and the right-click menu, which has
the advantage of being labelled in full words.

**What is written on a segment: its number, and nothing else.** The name goes
in the status line, on hover.

This is not what was done, and the old rule is the reason for the
change: the name if it fitted, otherwise the number if it fitted, otherwise nothing — except
the one under the cursor, written above the ribbon. Three states for the same
label, and nothing on screen to say which one you are in. *"It is not
clear that sometimes a number is shown, sometimes the name"* — Théo, and he is right:
a label that changes nature according to the available room is not read, it is
guessed.

The number alone is the right choice for the surface, because it is what makes
a set **countable**: it is short, it fits almost always, and it is the
same from one segment to the next. The name is longer, more useful, and has a place
made for it that never runs out of room — the status line, the only help
channel since the tooltips left.

**A segment too thin even for a digit stays empty, and that is of no
consequence**: it is always perfectly visible — its tint and its relay
stroke are drawn whatever its width — and hovering it names it.
What disappears is the writing above the ribbon, which was the third
state and occupied the diamond row.

**Diamonds do not move on the ribbon.** A diamond is four pixels
on a surface you also click to select: a near miss would move
a keyframe, and a keyframe moved by accident is only noticed
at editing time. The `KEYFRAME` field moves them, where the gesture cannot
be confused with anything.

### The `time` list: the ribbon along the replay

The `time` list places its cameras on **the replay** and not on the lap. The
ribbon then covers the whole replay, its ruler reads in seconds, and so do the
positions of the panel; the gestures do not change. Going
somewhere places the replay directly — no seeking, the position is a frame.
The map shows no cameras: an instant of the replay is not a place.

### Pit cameras: the `pit` button

`PIT ONLY` cameras only play when the car is in the pits: they are
a second list on the same lap. The ribbon and the map show **one at a
time** — the `pit` button switches from one to the other, and all the gestures remain
the same. A camera added in the pit view is a pit camera.

**The view follows the selection.** Choosing a pit camera, or ticking
`PIT ONLY` on the one you are editing, takes the ribbon with it: the edited
camera is always visible. Without that, ticking `PIT ONLY` made the camera disappear
from the ribbon, and a pit camera could only be selected while
it was playing. Settled by Théo between this button and a second fixed row
under the ribbon.

### Keyboard

**CamTool 2's keys are there, with no default key** (settled by
Théo): take the camera — already held, load the next file, like
F10 —, release it, and load files 1 to 5 of the track (Y to P). You
assign them in `keys`. Loading by a key asks for a second press if there is
unsaved work, like the button.

**AC's camera keys release the camera** — F1, F2, F3, F5, F6, F7,
the CamTool 2 list, read directly as CamTool 2 read them.
Watching AC's camera mode was tried and does not work: camera
held, F1 does not change the reported mode, and the takeover itself changes it.


The arrows move the playhead, like the jump keys from one edit point
to the next in Premiere or Resolve: Left/Right from one keyframe to
the next, Up/Down from one camera to the next. They **stop at the ends**:
looping would restart a lap backwards under a held key.

### The map

The map follows the ribbon's rule: **a click selects, nothing more**. It
must say the same thing as the ribbon or neither of the two can be trusted.

**It carries no name written on the trace**, and that is a choice of form, not
an oversight: a trace is a curve, a name is a rectangle, and putting one on
the other requires either rotating the text or pulling a leader line — two
things that are expensive and read badly on a track that folds back on
itself like Spa. The map says **where**, the ribbon says **who**.

The name of the camera under the cursor therefore goes where the ribbon's goes:
**the status line**. A single place for the same question, whichever
surface you hover.

### What none of this is

Moving the playhead **is not a data change**: no undo
entry, ever. A drag that crosses half the lap leaves
the undo stack exactly where it was.

## Cars: `ACTIVE CAR` and `EXTRA CAR`

Two rows with no value to type or drag: a car is not a
number you set. Only the **arrows** work, and they go to the
previous or next car **on the track**, not to the next number —
as in CamTool 2, because you are working back up a pack, not a list.

- `ACTIVE CAR` is the car the replay follows: its arrows **move the
  replay** onto another car.
- `EXTRA CAR` is the one `MIX` pivots the aim towards. It starts
  from **none** (`--`), and returns there when the arrows pass back over the
  active car: that is the only path to "no extra car", and that is where
  the step falls away by itself. Settled by Théo: starting from car 0,
  as CamTool 2 did, meant that `MIX` produced nothing without saying why.
- Neither is saved in the file, nor enters the
  undo stack: it is session state, as in CamTool 2.

## Saving a path: a button that says what it will do

The three paths — a camera's, the track lap, the pit lane —
are each saved with **a single button** whose label announces the next
step: `Record`, then `Stop` during recording, then `Remove` once
it exists. It is CamTool 2's tri-state button. `Record path` sits next
to the `SPLINE` title (it concerns the chosen camera); the track and
pit paths, which concern the file, are in `keys` with the other
settings. A whole recording is **one** undo entry: you
undo a take, not forty points.

## Mouse look: Alt

CamTool 2's gesture for **taking the camera back by hand**: Alt held,
it is on the mouse; Alt released, the file takes it back.

- **Left click + movement** turns the camera. Not on the raw movement: on
  the gap between the pointer and the average of its positions over the last
  second. A brief gesture therefore keeps turning for a moment, and releasing the
  button lets the camera finish on its momentum. That is what makes a
  hand-held pan usable on screen — the reason the gesture exists.
- **Shift / Ctrl**, only with Alt held, zoom in and out, with a smooth
  ramp up and down. Outside Alt they keep their ×4 / ÷4 meaning on
  values: the two uses never overlap.
- **Camera held**: playback yields control in one second and takes it back in
  two; the position stays frozen, only the aim and the optics change.
  **AC free camera**: it is the one being oriented, to aim a shot
  before pinning its values.
- **A click on a window stays with the window**, Alt held or not. Settled
  by Théo: in CamTool 2, Alt + click on a field also turned the
  camera.
- The three keys are reassignable like the other shortcuts; they are the
  only ones with a default key, CamTool 2's.

## What destroys work asks twice

Two gestures erase what is not saved: **Reset**, which empties the list of
cameras, and **loading a file**, which replaces the whole document and empties the
undo stack. Both ask for confirmation, in the same way.

| | First click | Second click |
|---|---|---|
| Reset | the button becomes `Reset?` | it empties the list — and `Undo` brings it back |
| File name | the button becomes `lose changes? <nom>` | it loads, and the stack goes with it |

**The armed state is read on the button, not only in the status line.**
Warning only at the bottom of the window puts the warning far from what you
just clicked, and the first click then reads as "nothing
happened". Reset learned this first.

**Loading only asks if there is something to lose** — the same signal as
the `Save *` star, so the warning appears exactly when the star
is there and the two cannot contradict each other. Asking the question every
time is the way to turn it into a reflex and make it stop being read.

**Any other action cancels the question.** Not any
movement: hovering the ribbon is not a decision, and it is the path
the mouse takes to come back to the button.

## What has no place in the UI

- **No work item notes.** "Not yet implemented", lists of what is missing compared with CamTool 2: that goes in GitHub issues or the README, never in the window.
- No technical error message aimed at the developer: log on the technical side, short message on the user side.

## Settled visual conventions

- Camera (purple) / Transform (green) / Tracking (orange) columns: colour as a header accent and a light field tint, not as a saturated flat fill.
- Camera strip: red = camera currently being edited, pale = camera active on screen.
- Inactive parameter: greyed, value replaced by `--`.
- The three columns are aligned line by line (ImGui table), equal widths.
- Map: all cameras visible, the active one highlighted.
