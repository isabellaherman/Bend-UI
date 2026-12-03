# Stage: the native drawer's input stage. It turns the window's events (Base's `Event`) into what the
# layout draws (hover, press, focus, the caret, each scroll's offset) and into the app's messages,
# the same messages with the same payloads the web side hands over (Web.bend, web-driver.js). It is a
# pure state machine: it never touches the app's state.
#
#   st0   = Stage.stage0(Ev)
#   fed   = Stage.feed(Ev, st, out, event)       one event: Fed{stage, told, wait, close}
#   env   = Stage.env(Ev, st, fonts, w, h, colors)   what LAYOUT.bend is told (Layout.Env)
#   st    = Stage.sync(Ev, st, fld)              the focused field as the app holds it (below)
#   st    = Stage.took(Ev, st, out)              what the layout answered (Layout.Out)
#   fed   = Stage.focus(Ev, st, out, id)          the app moves the focus (APP.bend's `focus{id}`)
#   pl    = Stage.place(Ev, st, out, id)          where a scroll shows (Place), to keep it
#   kept  = Stage.place.set(Ev, st, cache, id, pl) put it back at the next layout
#
# `out` is always the last `Layout.Out`: what is on the screen. Each `Told{msg, input}` is a
# handler's message and what the web would hand to the app's `on_input` with it: None for a click
# and a double click (web-driver.js dispatches those as they are), `typed{value}` (the WHOLE value
# after the edit) for input and change, `key{name, mods, code}` for a key, `point{x, y, buttons, mods}`
# for a pointer event. The app does exactly what it does on the web: `update(msg)` when input is None,
# else `update(on_input(msg, input))`.
#
# The focused field. The value is the app's (VIEW.bend's field{.., value, ..}); the stage holds the
# caret, the selection and a copy of the value. The spot a field leaves in the layout carries its Para
# but not its value, its `lines` or its attributes, so the shell finds the field in the view and hands
# `Fld{value, lines, send}` to `sync` before each layout (send: the field carries
# Web.attr{"enterkeyhint", "send"}). Until it does, a focused field is not `known` and keys only reach
# the app's key_down handlers. `feed` answers `wait` True after an event that changed the value or put
# the focus on a field: the shell lays out again (with the app's new value) before it feeds the next
# event of the same frame, so every edit reads a Para of the value it edits.
#
# ---------- The events (Bend's window source, bend2/effs/window.c, and Base's Event) ----------
#
# - Key{code, down}: `[ev.charactersIgnoringModifiers lowercaseString]`'s first UTF-16 unit, else
#   65536 + the key's keyCode (window.c 599-603). So Shift changes the code (Shift+1 is "!", Shift+Tab
#   is 25, the back tab), Cmd, Alt and Ctrl do not (Alt+A is "a"). The Mac's function keys come as
#   their private-use characters: arrows 63232 up, 63233 down, 63234 left, 63235 right, forward delete
#   63272, Home 63273, End 63275, PageUp 63276, PageDown 63277, F1.. 63236..; Backspace is 127,
#   Return 13 (keypad Enter 3), Tab 9, Esc 27. Modifiers come from flagsChanged as 65536 + keyCode,
#   down when a flag was added (window.c 701-705): Cmd 65591 (right 65590), Shift 65592 (65596), Alt
#   65594 (65597), Ctrl 65595 (65598), Caps Lock 65593. A held key repeats `Key{c, True}` (window_keep
#   lets a down of a key already down through, 444-460); an up of a key not down is dropped.
# - Text{text}: insertText's commits, cut into pieces of at most 16 bytes; control characters and the
#   function keys' characters are dropped (window_chunk, 388-419). With Cmd down no Text comes at all
#   (keyDown returns before interpretKeyEvents, 607-609); with Ctrl or Alt the input method decides
#   (Alt+e is a dead key, Alt+a "å"). Text comes after the Key that typed it.
# - Press{id, tool, x, y, time, button, down}: the mouse is id 0; x, y in window pixels from the top
#   left (isFlipped); time = the event's timestamp in ms (`ev.timestamp * 1000`, 731-733, it wraps);
#   button is W3C's: 0 the main one, 1 the middle, 2 the right (the Mac's 1 and 2 swapped, 761); an up
#   of a button not down is dropped (480-482).
# - Move{id, tool, x, y, time}: hover and drag; past the window only while a button holds it.
# - Leave{id}: the pointer with no button down left the window. Lost{id}: a pressed pointer was taken
#   away (the window lost the focus, 524-529).
# - Scroll{x, y, dx, dy}: scrollingDeltaX / Y (815-816), points (pixels at 1x), positive toward the
#   page's top and left (Base). A wheel that is not precise gives lines, not points: Bend does not say
#   which (hasPreciseScrollingDeltas is not passed on).
# - With the window's scale on (a proposed `Window.scale`), positions and a trackpad's deltas come in
#   the image's pixels; `points` (below) turns them into points where they enter, so everything here
#   reads points.
# - Focus{on}: the window became key or stopped being key; before Focus{False} Bend sends Lost for
#   each pressed pointer and a Key up for each key held (window_focus, 524-534).
# - Close{}: the close button (windowShouldClose answers NO, 965-968): the loop decides.
#
# ---------- The rules ----------
#
# What is under a point is `Layout.chain`: the front-most node that can be hit there (`at_point`, which
# stops at a layer's box: nothing behind it is hit), then its ancestors by the view tree, innermost
# first (a layer's ancestors go on with those of the node it is written in, as the web's menu lives in
# its dropdown). A message bubbles along that path as web-driver.js dispatches it: every node on it
# with a handler of that kind, innermost first. A message for a node by id (a key, an input, a change,
# a click from the keyboard) bubbles along `Layout.locate` and `Layout.above`: the node wherever it is,
# shown or not, then its ancestors.
# - Hover: the front-most spot with an id (a hit, a mark, a field, a scroll). A node with no id is hit
#   but shows no state. Leave clears it; it is found again after every layout (a scroll moved what is
#   under the pointer).
# - Press: the front-most id under the main button's down, until its up (or Lost).
# - Control with the main button is the Mac's secondary click: it is delivered as button 2 (pointer_down
#   and pointer_up with W3C's buttons 2; no click, no focus, no press). Web.bend has no context-menu
#   event: an app opens its own menu layer from pointer_down with buttons 2.
# - Click: the main button down and up on the same node with a click handler (the front-most one under
#   the point's path, known by its id and box), sent along the path under the up. Down on one node and up
#   on another sends no click (the web sends it to their common ancestor). Another button never clicks.
# - Clicks are counted: the next press on the same node (the front-most hit or field) within 500 ms (by
#   Press.time) and 4 px is the next in the series. The second click of a series also sends
#   double_click (along the path), after click.
# - pointer_down / move / up: along the path, x and y from each node's corner, buttons as W3C's mask
#   (1 main, 2 right, 4 middle), mods as for keys. A down on a node that also has pointer_move or
#   pointer_up captures the pointer to it (the web's setPointerCapture, there the outermost such node
#   wins; here the innermost): its moves and its up go to it and its ancestors until the up.
# - The app's `focus` on an id the last layout did not have (a layer it opens in the same frame) is kept
#   and given by the next layout, shown, a field's caret at its end; the shell then reads the field at
#   once, so the next event's text reaches it. An id the next layout does not have either is dropped.
# - Focus: a press of the main button on a field focuses it and places the caret (Text.index_at /
#   index_back on its Para); Shift extends the selection, a double click selects the word, a triple
#   the paragraph, and moving with the button down extends from where the press began (by words after
#   a double click). A press on a node with an id and a click or key handler makes it the focus without
#   showing it (the web's :focus-visible); a press on nothing focusable clears the focus. Tab and
#   Shift+Tab walk `out.focus` less what the keyboard cannot reach (`reachable`: what a click could
#   reach, so with a layer's box over the screen the cycle is that layer's controls, wrapping inside
#   it), from nothing the first or the last, and show the focus. A focused node that a layer opening
#   covers moves to the first entry of `out.focus` when it can be reached (the front layer's first
#   control), else to nothing; its field sends no change then (like a field removed);
#   Tab into a field selects its text (macOS). Moving the focus by the keyboard (Tab, the app's
#   `focus`), and any key or text going to the focused node, first brings it into view in every
#   scroll around it (`reveal`: the least movement that shows it whole, or its start when it is
#   larger than the viewport); a focused field takes keys wherever it is (it is found with
#   `Layout.locate`). Not across a layer: a node in a layer is revealed in the scrolls of the node the
#   layer is written in too (a menu's item may move its opener's list). A focused node that leaves `out.focus` (gone, disabled,
#   scrolled out of a virtual list) loses the focus. A node with no id cannot take the focus (on the
#   web a button without an id can).
# - Keys: every key down (modifiers too, as the web's keydown) goes to the focused node's key_down
#   and to its ancestors', `key{name, mods, code}` with web-driver.js's name
#   (KeyboardEvent.key lower-cased) and code (keyCode). With nothing focused no key_down is sent: on
#   the web the target is the body, outside the app's root. Then the default:
#   - Tab: the focus walk (never inserted).
#   - In a known field, EDIT.bend's op for the key (Backspace, Delete, arrows, Home, End, Cmd+A, with
#     Alt by word and Cmd by line); when the value changed, the field's input with `typed{value}`
#     (and its ancestors': the web's input bubbles).
#   - Return in a one-line field inserts nothing and sends the field's change (and around it) when
#     the value differs from the one at the last change or at the focus (the browser's rule). In a field
#     of several lines Return inserts a newline, but Cmd+Return does not; when the field carries
#     enterkeyhint="send", plain Return and Cmd+Return insert nothing (the app acts on the key_down it
#     got) and Shift+Return or Alt+Return insert the newline. (The web drawer needs the same rule in
#     web.js.)
#   - Return on a focused node that is not a field clicks it (along its path) on the way down, as the web
#     does (a held Return repeats it); but not with Cmd or Ctrl held: those are an app's shortcuts
#     (Cmd+Return "send from anywhere"), and the focused button must not act too (the web clicks a
#     focused button on Enter whatever the modifiers; this is a deliberate difference). The key_down
#     still goes to the node and its ancestors; Space clicks it once when it comes up, on that same node, its
#     repeats while held doing nothing (the web's button). Bend lets go of held keys when the window
#     loses the focus, so a Space held then clicks (the web's blur would not).
#   - PageUp / PageDown (a viewport less 40 px), Home (the start), End (the end), exactly, from any
#     offset, with no field focused: the scroll under the pointer that can move that way.
#   - Esc: only the key_down. Cmd+V: the shell reads the clipboard and its text comes as Text after
#     the key (`pastes`, `pasted`). Cmd+C, Cmd+X in a field: the selected text is kept for the shell,
#     which writes the clipboard (`clip`); Cmd+X erases it.
# - Text: inserted in a known focused field (EDIT.bend), then its input.
# - Leaving a field whose value differs from the one at the focus (or the last change) sends its change
#   (and its ancestors), as the browser does on blur. A field that is removed sends none. After an edit
#   the shell reads the app's value again before the next event (`edited`, `sync`): an app that refused
#   it keeps its value and no change is sent for a value it never took. Where the caret goes then:
#   when the app's value is the one before the stage's edits (it refused them), the caret, anchor and
#   affinity go back to where they were before the first of them; for any other value the app gives
#   (one it changed, upper-cased, cleared) the caret and anchor keep their index, held within the new
#   value's length.
# - Scroll: per axis, to the innermost scroll under the pointer that can move that way, else the next
#   one out (chaining). The stage asks the offset it holds (the last one the layout used, adopted in
#   `took`) less the delta, kept within 0..content - viewport; the layout's anchor rule keeps a
#   virtual list's rows where they were (LAYOUT.bend). A scroll moved to its end becomes stuck (LAYOUT
#   keeps a `stick` scroll stuck at its end as it grows), one moved away from it is not; a scroll first
#   seen is stuck (a stick scroll opens at its end; the others ignore it). Deltas are kept in 1/4096 px (each
#   event's delta rounded to the nearest 1/4096 px): a scroll's true position is kept with its
#   fraction, the offset being its whole pixels rounded down, so slow precise scrolling adds up
#   exactly in either direction (a move stopped at an end drops the fraction).
# - The window losing the focus (`Focus{False}`): hover, press, the button held and the modifiers are
#   cleared (a modifier let go elsewhere must not stick), and `env` shows no focus: no ring, no caret,
#   no selection, and a field's text shift goes back to 0 until the window is focused again (Env has no
#   "window inactive" flag; macOS keeps a grey selection there).
# - Close: reported in `Fed.close`.
#
# Not in v1: cursor shapes (Bend has none), tooltips, `every_ms`, scrollbars drawn, the caret
# blinking, drag and drop, a context menu, undo, a selection outside a field, the input method's composition, Ctrl
# key bindings (Ctrl+A, Ctrl+E), focus on a scroll area.

import Base
import ./Web.bend as Web
import ./FACE.bend as Face
import ./PAINT.bend as Paint
import ./TEXT.bend as Text
import ./IMAP.bend as IMap
import ./LAYOUT.bend as Layout
import ./EDIT.bend as Edit

# ---------- Types ----------

# A handler's message and what the web hands over with it (None: dispatched as it is).
type Told<-Ev: Data> is Data:
  Told{msg: Ev, input: Maybe<&2, Web.Input>}

# The focused field as the app holds it: its value, its lines (1: one line) and whether it carries
# enterkeyhint="send".
type Fld is Data:
  Fld{value: String, lines: U32, send: Bool}

# A node remembered between events: its id and its window box (a node with no id is known by its box).
type Who is Data:
  Who{id: U32, x: U32, y: U32, w: U32, h: U32}
  nobody{}

# The pointer: where it is (inside the window or not), W3C's mask of the buttons held, the id hovered
# and the id pressed.
type Ptr is Data:
  Ptr{x: U32, y: U32, in: Bool, buttons: U32, hover: U32, press: U32}

# The focus: its id (0: none), whether it shows, whether it is a field, whether the window is focused.
type Foc is Data:
  Foc{id: U32, shown: Bool, field: Bool, win: Bool}

# The focused field: whether the shell told its value (`known`), the value, one line, enterkeyhint
# send, the value at the focus or at the last change, the caret, anchor, back, goal x, and the text
# shift the layout last answered.
type Fd is Data:
  Fd{known: Bool, value: String, one: Bool, send: Bool, committed: String, caret: U32, anchor: U32, back: Bool, goal: U32, sx: U32, sy: U32}

# Clicks counted: how many in a row, and the last press's time, place and node.
type Clk is Data:
  Clk{n: U32, t: U32, x: U32, y: U32, who: Who}

# What the main button's press holds until its up: the click and double click targets, a text
# selection being dragged in field `fid` (from [s0, s1), by clicks n), the node that captured the
# pointer and its handlers.
type Hold<-Ev: Data> is Data:
  Hold{click: Who, dbl: Who, sel: Bool, fid: U32, s0: U32, s1: U32, n: U32, cap: Who, on: List<&2, Web.DomEvent<Ev>>}

# The stage. `mods`: a bit per modifier key held (bit k for key code 65590 + k). `rev` grows whenever
# something the layout draws changes, other than hover, press and focus (the caret, a scroll, the
# window's focus): the shell lays out and paints the whole frame when it moved. `clip`: the text a copy
# or a cut asked to put on the clipboard, until the shell takes it (see Copy and cut).
type Stage<-Ev: Data> is Data:
  Stage{ptr: Ptr, foc: Foc, fd: Fd, clk: Clk, hold: Hold<Ev>, mods: U32, scrolls: IMap.IMap<&2, Layout.Scrolled>, rev: U32, rem: IMap.IMap<&2, Layout.Scrolled>, dirty: Bool, space: U32, prior: Edit.Ed, want: U32, clip: Maybe<&2, String>}

# What one event gives: the stage, the messages, whether the next event must wait for a layout, and
# whether the window asked to close.
type Fed<-Ev: Data> is Data:
  Fed{stage: Stage<Ev>, told: List<&2, Told<Ev>>, wait: Bool, close: Bool}

# What a routed message carries: nothing, typed text, a key, or a point (window pixels).
type Pay is Data:
  p_none{}
  p_typed{value: String}
  p_key{name: String, mods: U32, code: U32}
  p_at{x: U32, y: U32, buttons: U32, mods: U32}

# ---------- Small helpers ----------

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def cat(-A: Data, xs: List<&2, A>, +ys: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(A, rest, ys)

def has(xs: List<&2, U32>, +k: U32) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{x, rest}:
      U32.is_eq(x, k) || has(rest, k)

def slt(+a: U32, +b: U32) -> Bool:
  Paint.lt_signed(a, b)

def sub0(+a: U32, +b: U32) -> U32:
  pick(U32, (a > b : U32), (a - b : U32), 0)

# The end of a field's value, before the shell says how long it is (`sync` keeps it inside).
def at_end() -> U32:
  4294967295

# A signed pixel from an event's F32, rounded to the nearest.
def round_s(+f: F32) -> U32:
  pick(U32, (f < 0.0 : F32), Paint.neg(F32.to_u32((0.5 - f : F32))), F32.to_u32((f + 0.5 : F32)))

# The F32 of a signed pixel.
def fsig(+n: U32) -> F32:
  Paint.to_f32_signed(n)

# ---------- The stage's parts ----------

def ptr0() -> Ptr:
  Ptr{0, 0, False{}, 0, 0, 0}

def foc0() -> Foc:
  Foc{0, False{}, False{}, True{}}

def fd0() -> Fd:
  Fd{False{}, "", True{}, False{}, "", 0, 0, False{}, Edit.nogoal(), 0, 0}

def clk0() -> Clk:
  Clk{0, 0, 0, 0, nobody{}}

def hold0(-Ev: Data) -> Hold<Ev>:
  Hold{nobody{}, nobody{}, False{}, 0, 0, 0, 0, nobody{}, Nil{}}

# The stage of a window just opened: nothing hovered, pressed or focused, the window focused.
def stage0(-Ev: Data) -> Stage<Ev>:
  Stage{ptr0(), foc0(), fd0(), clk0(), hold0(Ev), 0, IMap.new(&2, Layout.Scrolled), 0, IMap.new(&2, Layout.Scrolled), False{}, 0, Edit.Ed{"", 0, 0, False{}, Edit.nogoal()}, 0, None{}}

def s.ptr(-Ev: Data, +s: Stage<Ev>) -> Ptr:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      p

def s.foc(-Ev: Data, +s: Stage<Ev>) -> Foc:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      f

def s.fd(-Ev: Data, +s: Stage<Ev>) -> Fd:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      d

def s.clk(-Ev: Data, +s: Stage<Ev>) -> Clk:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      c

def s.hold(-Ev: Data, +s: Stage<Ev>) -> Hold<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      h

def s.mods(-Ev: Data, +s: Stage<Ev>) -> U32:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      m

def s.scrolls(-Ev: Data, +s: Stage<Ev>) -> IMap.IMap<&2, Layout.Scrolled>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      sc

def s.rev(-Ev: Data, +s: Stage<Ev>) -> U32:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      r

def with.ptr(-Ev: Data, +s: Stage<Ev>, +x: Ptr) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{x, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}

def with.foc(-Ev: Data, +s: Stage<Ev>, +x: Foc) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, x, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}

def with.fd(-Ev: Data, +s: Stage<Ev>, +x: Fd) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, x, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}

def with.clk(-Ev: Data, +s: Stage<Ev>, +x: Clk) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, x, h, m, sc, r, rm, dt, sp, pr, wn, cb}

def with.hold(-Ev: Data, +s: Stage<Ev>, +x: Hold<Ev>) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, x, m, sc, r, rm, dt, sp, pr, wn, cb}

def with.mods(-Ev: Data, +s: Stage<Ev>, +x: U32) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, x, sc, r, rm, dt, sp, pr, wn, cb}

def with.scrolls(-Ev: Data, +s: Stage<Ev>, +x: IMap.IMap<&2, Layout.Scrolled>) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, x, r, rm, dt, sp, pr, wn, cb}

def s.rem(-Ev: Data, +s: Stage<Ev>) -> IMap.IMap<&2, Layout.Scrolled>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      rm

def s.dirty(-Ev: Data, +s: Stage<Ev>) -> Bool:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      dt

def s.space(-Ev: Data, +s: Stage<Ev>) -> U32:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      sp

def with.rem(-Ev: Data, +s: Stage<Ev>, +x: IMap.IMap<&2, Layout.Scrolled>) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, x, dt, sp, pr, wn, cb}

def with.dirty(-Ev: Data, +s: Stage<Ev>, +x: Bool) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, rm, x, sp, pr, wn, cb}

def s.prior(-Ev: Data, +s: Stage<Ev>) -> Edit.Ed:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      pr

def with.prior(-Ev: Data, +s: Stage<Ev>, +x: Edit.Ed) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, x, wn, cb}

def s.want(-Ev: Data, +s: Stage<Ev>) -> U32:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      wn

def with.want0(-Ev: Data, +s: Stage<Ev>) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, 0, cb}

# The text a copy or a cut asked to put on the clipboard and the shell has not taken (None: none).
def clip(-Ev: Data, +s: Stage<Ev>) -> Maybe<&2, String>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      cb

def with.clip(-Ev: Data, +s: Stage<Ev>, +x: Maybe<&2, String>) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, x}

# The app asked to copy a text (a control of its own, as a code block's Copy): it waits as a field's does.
def clip.put(-Ev: Data, +s: Stage<Ev>, +text: String) -> Stage<Ev>:
  with.clip(Ev, s, Some{text})

# The shell took the text (it wrote the clipboard): none waits.
def clip.took(-Ev: Data, +s: Stage<Ev>) -> Stage<Ev>:
  with.clip(Ev, s, None{})

# The app asked for the focus on an id the last layout did not have (a layer it opens in the same frame
# with a field in it): the next layout gives it (`took`), and `rev` moves so that layout happens.
def want(-Ev: Data, +s: Stage<Ev>, +id: U32) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, (r + 1 : U32), rm, dt, sp, pr, id, cb}

def with.space(-Ev: Data, +s: Stage<Ev>, +x: U32) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, r, rm, dt, x, pr, wn, cb}

# The stage with `rev` moved on when `moved`.
def bump(-Ev: Data, +s: Stage<Ev>, +moved: Bool) -> Stage<Ev>:
  match s:
    case Stage{p, f, d, c, h, m, sc, r, rm, dt, sp, pr, wn, cb}:
      Stage{p, f, d, c, h, m, sc, (r + pick(U32, moved, 1, 0) : U32), rm, dt, sp, pr, wn, cb}

def ptr.x(+p: Ptr) -> U32:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      x

def ptr.y(+p: Ptr) -> U32:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      y

def ptr.in(+p: Ptr) -> Bool:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      i

def ptr.buttons(+p: Ptr) -> U32:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      b

def ptr.hover(+p: Ptr) -> U32:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      hv

def ptr.press(+p: Ptr) -> U32:
  match p:
    case Ptr{x, y, i, b, hv, pr}:
      pr

def foc.id(+f: Foc) -> U32:
  match f:
    case Foc{i, s, fl, w}:
      i

def foc.shown(+f: Foc) -> Bool:
  match f:
    case Foc{i, s, fl, w}:
      s

def foc.field(+f: Foc) -> Bool:
  match f:
    case Foc{i, s, fl, w}:
      fl

def foc.win(+f: Foc) -> Bool:
  match f:
    case Foc{i, s, fl, w}:
      w

def fd.known(+d: Fd) -> Bool:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      k

def fd.value(+d: Fd) -> String:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      v

def fd.one(+d: Fd) -> Bool:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      o

def fd.send(+d: Fd) -> Bool:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      se

def fd.committed(+d: Fd) -> String:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      cm

def fd.caret(+d: Fd) -> U32:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      c

def fd.anchor(+d: Fd) -> U32:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      a

def fd.back(+d: Fd) -> Bool:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      b

def fd.sx(+d: Fd) -> U32:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      sx

def fd.sy(+d: Fd) -> U32:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      sy

def fd.ed(+d: Fd) -> Edit.Ed:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      Edit.Ed{v, c, a, b, g}

# The field with an edit's result in it.
def fd.with_ed(+d: Fd, +e: Edit.Ed) -> Fd:
  match d e:
    case Fd{k, v0, o, se, cm, c0, a0, b0, g0, sx, sy} Edit.Ed{v, c, a, b, g}:
      Fd{k, v, o, se, cm, c, a, b, g, sx, sy}

def fd.with_committed(+d: Fd, +x: String) -> Fd:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      Fd{k, v, o, se, x, c, a, b, g, sx, sy}

def fd.with_shift(+d: Fd, +x: U32, +y: U32) -> Fd:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      Fd{k, v, o, se, cm, c, a, b, g, x, y}

def hold.click(-Ev: Data, +h: Hold<Ev>) -> Who:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      c

def hold.dbl(-Ev: Data, +h: Hold<Ev>) -> Who:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      d

def hold.sel(-Ev: Data, +h: Hold<Ev>) -> Bool:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      sl

def hold.fid(-Ev: Data, +h: Hold<Ev>) -> U32:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      f

def hold.cap(-Ev: Data, +h: Hold<Ev>) -> Who:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      cp

def hold.on(-Ev: Data, +h: Hold<Ev>) -> List<&2, Web.DomEvent<Ev>>:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      on

def clk.n(+c: Clk) -> U32:
  match c:
    case Clk{n, t, x, y, w}:
      n

# ---------- What the stage reads of the stage, for the shell ----------

# The id hovered, pressed, and the focus as `env` shows it (0: none).
def hover(-Ev: Data, +s: Stage<Ev>) -> U32:
  ptr.hover(s.ptr(Ev, s))

def press(-Ev: Data, +s: Stage<Ev>) -> U32:
  ptr.press(s.ptr(Ev, s))

def shown(-Ev: Data, +s: Stage<Ev>) -> U32:
  +f = s.foc(Ev, s)
  pick(U32, foc.win(f) && (foc.shown(f) || foc.field(f)), foc.id(f), 0)

def rev(-Ev: Data, +s: Stage<Ev>) -> U32:
  s.rev(Ev, s)

# The focus, shown or not (0: none), and the focused field's id (0 when the focus is not a field).
def focused(-Ev: Data, +s: Stage<Ev>) -> U32:
  foc.id(s.foc(Ev, s))

def fid(-Ev: Data, +s: Stage<Ev>) -> U32:
  +f = s.foc(Ev, s)
  pick(U32, foc.field(f), foc.id(f), 0)

# The focused field's caret and anchor (for laws and the shell).
def caret(-Ev: Data, +s: Stage<Ev>) -> U32:
  fd.caret(s.fd(Ev, s))

def anchor(-Ev: Data, +s: Stage<Ev>) -> U32:
  fd.anchor(s.fd(Ev, s))

# A scroll's state as the stage holds it.
def scrolled(-Ev: Data, +s: Stage<Ev>, +id: U32) -> Layout.Scrolled:
  IMap.at(Layout.Scrolled, Layout.scroll0(), s.scrolls(Ev, s), id)

# ---------- The environment ----------

# What the layout is told: the stage's hover, press, the focus when it shows (and the window is
# focused), the focused field's caret, selection, affinity and text shift, every scroll's state.
def env(-Ev: Data, +s: Stage<Ev>, +ff: Face.Fonts, +w: U32, +h: U32, +colors: Layout.Colors) -> Layout.Env:
  +d = s.fd(Ev, s)
  +fl = foc.field(s.foc(Ev, s))
  Layout.env.of(Text.fbox{ff}, hover(Ev, s), press(Ev, s), shown(Ev, s), pick(U32, fl, fd.caret(d), 0), pick(U32, fl, fd.anchor(d), 0), fl && fd.back(d), pick(U32, fl, fd.sx(d), 0), pick(U32, fl, fd.sy(d), 0), s.scrolls(Ev, s), w, h, colors, False{}, False{})

# ---------- Spots ----------

def what.id(-Ev: Data, +w: Layout.What<Ev>) -> U32:
  match w:
    case Layout.hit{id, on}:
      id
    case Layout.mark{id}:
      id
    case Layout.field{id, on, t, x, y}:
      id
    case Layout.scroll{id, cw, ch, ox, oy}:
      id
    case _:
      0

def what.on(-Ev: Data, +w: Layout.What<Ev>) -> List<&2, Web.DomEvent<Ev>>:
  match w:
    case Layout.hit{id, on}:
      on
    case Layout.field{id, on, t, x, y}:
      on
    case _:
      Nil{}

def what.is_field(-Ev: Data, +w: Layout.What<Ev>) -> Bool:
  match w:
    case Layout.field{id, on, t, x, y}:
      True{}
    case _:
      False{}

# A node: a hit or a field (what can be pressed).
def what.is_node(-Ev: Data, +w: Layout.What<Ev>) -> Bool:
  match w:
    case Layout.hit{id, on}:
      True{}
    case Layout.field{id, on, t, x, y}:
      True{}
    case _:
      False{}

def abs.what(-Ev: Data, +a: Layout.Abs<Ev>) -> Layout.What<Ev>:
  match a:
    case Layout.Abs{x, y, w, h, wh}:
      wh

def abs.x(-Ev: Data, +a: Layout.Abs<Ev>) -> U32:
  match a:
    case Layout.Abs{x, y, w, h, wh}:
      x

def abs.y(-Ev: Data, +a: Layout.Abs<Ev>) -> U32:
  match a:
    case Layout.Abs{x, y, w, h, wh}:
      y

def abs.who(-Ev: Data, +a: Layout.Abs<Ev>) -> Who:
  match a:
    case Layout.Abs{+x, +y, +w, +h, +wh}:
      Who{what.id(Ev, wh), x, y, w, h}

def who.eq(+a: Who, +b: Who) -> Bool:
  match a b:
    case Who{i, x, y, w, h} Who{i2, x2, y2, w2, h2}:
      U32.is_eq(i, i2) && U32.is_eq(x, x2) && U32.is_eq(y, y2) && U32.is_eq(w, w2) && U32.is_eq(h, h2)
    case _ _:
      False{}

def who.some(+a: Who) -> Bool:
  match a:
    case nobody{}:
      False{}
    case _:
      True{}

# The event kinds: 1 click, 2 double_click, 3 input, 4 change, 5 key_down, 6 pointer_down,
# 7 pointer_move, 8 pointer_up.
def ev.kind(-Ev: Data, +e: Web.DomEvent<Ev>) -> U32:
  match e:
    case Web.click{m}:
      1
    case Web.double_click{m}:
      2
    case Web.input{m}:
      3
    case Web.change{m}:
      4
    case Web.key_down{m}:
      5
    case Web.pointer_down{m}:
      6
    case Web.pointer_move{m}:
      7
    case Web.pointer_up{m}:
      8

def ev.msg(-Ev: Data, +e: Web.DomEvent<Ev>) -> Ev:
  match e:
    case Web.click{m}:
      m
    case Web.double_click{m}:
      m
    case Web.input{m}:
      m
    case Web.change{m}:
      m
    case Web.key_down{m}:
      m
    case Web.pointer_down{m}:
      m
    case Web.pointer_move{m}:
      m
    case Web.pointer_up{m}:
      m

# The message of the first handler of kind k (None: no handler).
def msg_of(-Ev: Data, on: List<&2, Web.DomEvent<Ev>>, +k: U32) -> Maybe<&2, Ev>:
  match on:
    case Nil{}:
      None{}
    case Con{+e, rest}:
      pick(Maybe<&2, Ev>, U32.is_eq(ev.kind(Ev, e), k), Some{ev.msg(Ev, e)}, msg_of(Ev, rest, k))

def handles(-Ev: Data, +on: List<&2, Web.DomEvent<Ev>>, +k: U32) -> Bool:
  Maybe.is_some(&2, Ev, msg_of(Ev, on, k))

def abs.handles(-Ev: Data, +a: Layout.Abs<Ev>, +k: U32) -> Bool:
  handles(Ev, what.on(Ev, abs.what(Ev, a)), k)

# The first spot of a list that has a handler of kind k.
def first_on(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +k: U32) -> Maybe<&2, Layout.Abs<Ev>>:
  match as:
    case Nil{}:
      None{}
    case Con{+a, rest}:
      pick(Maybe<&2, Layout.Abs<Ev>>, abs.handles(Ev, a, k), Some{a}, first_on(Ev, rest, k))

def who.of(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>) -> Who:
  match m:
    case None{}:
      nobody{}
    case Some{a}:
      abs.who(Ev, a)

# The front-most id under the point (hover, press).
def first_id(-Ev: Data, as: List<&2, Layout.Abs<Ev>>) -> U32:
  match as:
    case Nil{}:
      0
    case Con{+a, rest}:
      +i = what.id(Ev, abs.what(Ev, a))
      pick(U32, U32.is_eq(i, 0), first_id(Ev, rest), i)

# The front-most node (a hit or a field) under the point, for counting clicks.
def first_node(-Ev: Data, as: List<&2, Layout.Abs<Ev>>) -> Who:
  match as:
    case Nil{}:
      nobody{}
    case Con{+a, rest}:
      pick(Who, what.is_node(Ev, abs.what(Ev, a)), abs.who(Ev, a), first_node(Ev, rest))

# What can take the focus: a field, or a hit with an id and a click or key handler.
def focusable(-Ev: Data, +a: Layout.Abs<Ev>) -> Bool:
  +w = abs.what(Ev, a)
  what.is_field(Ev, w) || (Bool.not(U32.is_eq(what.id(Ev, w), 0)) && (handles(Ev, what.on(Ev, w), 1) || handles(Ev, what.on(Ev, w), 5)))

def first_focusable(-Ev: Data, as: List<&2, Layout.Abs<Ev>>) -> Maybe<&2, Layout.Abs<Ev>>:
  match as:
    case Nil{}:
      None{}
    case Con{+a, rest}:
      pick(Maybe<&2, Layout.Abs<Ev>>, focusable(Ev, a), Some{a}, first_focusable(Ev, rest))

# What is under a point: the front-most node that can be hit there, then its ancestors by the view
# tree, innermost first (LAYOUT.bend's `chain`: nothing behind a layer's box, nothing that only
# overlaps by position).
def hits(-Ev: Data, +out: Layout.Out<Ev>, +x: U32, +y: U32) -> List<&2, Layout.Abs<Ev>>:
  Layout.chain(Ev, Layout.out.laid(Ev, out), x, y)

# ---------- Routing a message ----------

def mods.web(+m: U32) -> U32:
  +cmd = Bool.not(U32.is_eq((m .&. 3 : U32), 0))
  +shift = Bool.not(U32.is_eq((m .&. 68 : U32), 0))
  +alt = Bool.not(U32.is_eq((m .&. 144 : U32), 0))
  (pick(U32, cmd, 1, 0) + pick(U32, shift, 2, 0) + pick(U32, alt, 4, 0) : U32)

def cmd(+m: U32) -> Bool:
  Bool.not(U32.is_eq((m .&. 3 : U32), 0))

def shift(+m: U32) -> Bool:
  Bool.not(U32.is_eq((m .&. 68 : U32), 0))

def ctrl(+m: U32) -> Bool:
  Bool.not(U32.is_eq((m .&. 288 : U32), 0))

def alt(+m: U32) -> Bool:
  Bool.not(U32.is_eq((m .&. 144 : U32), 0))

# What the web hands over, for a node whose box starts at (ax, ay).
def pay.input(+p: Pay, +ax: U32, +ay: U32) -> Maybe<&2, Web.Input>:
  match p:
    case p_none{}:
      None{}
    case p_typed{v}:
      Some{Web.typed{v}}
    case p_key{n, m, c}:
      Some{Web.key{n, m, c}}
    case p_at{+x, +y, b, m}:
      Some{Web.point{fsig((x - ax : U32)), fsig((y - ay : U32)), b, m}}

def told.of(-Ev: Data, +m: Maybe<&2, Ev>, +i: Maybe<&2, Web.Input>) -> List<&2, Told<Ev>>:
  match m:
    case None{}:
      Nil{}
    case Some{x}:
      [Told{x, i}]

def told.one(-Ev: Data, +a: Layout.Abs<Ev>, +k: U32, +p: Pay) -> List<&2, Told<Ev>>:
  told.of(Ev, msg_of(Ev, what.on(Ev, abs.what(Ev, a)), k), pay.input(p, abs.x(Ev, a), abs.y(Ev, a)))

# The messages of kind k along a path of nodes (innermost first), as the web's event bubbles from its
# target through every ancestor: each node with a handler of kind k gives its message, a point taken
# from that node's own corner.
def route(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +k: U32, +p: Pay) -> List<&2, Told<Ev>>:
  match as:
    case Nil{}:
      Nil{}
    case Con{+a, rest}:
      cat(Told<Ev>, told.one(Ev, a, k, p), route(Ev, rest, k, p))

def maybe.list(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>) -> List<&2, Layout.Abs<Ev>>:
  match m:
    case None{}:
      Nil{}
    case Some{a}:
      [a]

# The node with this id (wherever it is, shown or not) and its ancestors by the view tree, innermost
# first (LAYOUT.bend's `locate` and `above`): the path a key, an input or a change bubbles along.
def path.of(-Ev: Data, +out: Layout.Out<Ev>, +id: U32) -> List<&2, Layout.Abs<Ev>>:
  +l = Layout.out.laid(Ev, out)
  pick(List<&2, Layout.Abs<Ev>>, U32.is_eq(id, 0), Nil{}, cat(Layout.Abs<Ev>, maybe.list(Ev, Layout.locate(Ev, l, id)), Layout.above(Ev, l, id)))

# The messages of kind k for the node with this id and its ancestors.
def route.id(-Ev: Data, +out: Layout.Out<Ev>, +k: U32, +id: U32, +p: Pay) -> List<&2, Told<Ev>>:
  route(Ev, path.of(Ev, out, id), k, p)

# ---------- Keys: names and codes ----------

def is_mod(+c: U32) -> Bool:
  (c >= 65590 : U32) && (c <= 65598 : U32) && Bool.not(U32.is_eq(c, 65593))

def mod.bit(+c: U32) -> U32:
  U32.shln(1, U32.to_nat((c - 65590 : U32)))

def punct.code(+c: U32) -> U32:
  match c:
    case 59:
      186
    case 61:
      187
    case 44:
      188
    case 45:
      189
    case 46:
      190
    case 47:
      191
    case 96:
      192
    case 91:
      219
    case 92:
      220
    case 93:
      221
    case 39:
      222
    case _:
      0

# KeyboardEvent.key lower-cased, as web-driver.js sends it, for a Bend key code.
def key.name(+c: U32) -> String:
  match c:
    case 13:
      "enter"
    case 3:
      "enter"
    case 27:
      "escape"
    case 9:
      "tab"
    case 25:
      "tab"
    case 127:
      "backspace"
    case 63272:
      "delete"
    case 63232:
      "arrowup"
    case 63233:
      "arrowdown"
    case 63234:
      "arrowleft"
    case 63235:
      "arrowright"
    case 63273:
      "home"
    case 63275:
      "end"
    case 63276:
      "pageup"
    case 63277:
      "pagedown"
    case 65590:
      "meta"
    case 65591:
      "meta"
    case 65592:
      "shift"
    case 65596:
      "shift"
    case 65594:
      "alt"
    case 65597:
      "alt"
    case 65595:
      "control"
    case 65598:
      "control"
    case 65593:
      "capslock"
    case _:
      pick(String, (c >= 63236 : U32) && (c <= 63247 : U32), "f" ++ U32.show((c - 63235 : U32)), pick(String, (c < 65536 : U32) && (c >= 32 : U32), SCon{Chr{c}, SNil{}}, "unidentified"))

# KeyboardEvent.keyCode (web-driver.js's `code`) for a Bend key code; 0 when it cannot be known (a
# shifted character: Bend gives "!", the web the 1 key's 49).
def key.code(+c: U32) -> U32:
  match c:
    case 13:
      13
    case 3:
      13
    case 27:
      27
    case 9:
      9
    case 25:
      9
    case 127:
      8
    case 32:
      32
    case 63272:
      46
    case 63232:
      38
    case 63233:
      40
    case 63234:
      37
    case 63235:
      39
    case 63273:
      36
    case 63275:
      35
    case 63276:
      33
    case 63277:
      34
    case 65590:
      93
    case 65591:
      91
    case 65592:
      16
    case 65596:
      16
    case 65594:
      18
    case 65597:
      18
    case 65595:
      17
    case 65598:
      17
    case 65593:
      20
    case _:
      pick(U32, (c >= 97 : U32) && (c <= 122 : U32), (c - 32 : U32), pick(U32, (c >= 48 : U32) && (c <= 57 : U32), c, pick(U32, (c >= 63236 : U32) && (c <= 63247 : U32), (c - 63124 : U32), punct.code(c))))

def is_return(+c: U32) -> Bool:
  U32.is_eq(c, 13) || U32.is_eq(c, 3)

def is_tab(+c: U32) -> Bool:
  U32.is_eq(c, 9) || U32.is_eq(c, 25)

# What a key does in a known field (None: nothing): Backspace, Delete, arrows, Home, End, Cmd+A.
def by.of(+cm: Bool, +al: Bool) -> Edit.By:
  pick(Edit.By, cm, Edit.line{}, pick(Edit.By, al, Edit.word{}, Edit.stop{}))

def key.op.by(+c: U32, +m: U32, +by: Edit.By, +sh: Bool) -> Maybe<&2, Edit.Op>:
  match c:
    case 127:
      Some{Edit.erase{False{}, by}}
    case 63272:
      Some{Edit.erase{True{}, by}}
    case 63234:
      Some{Edit.go{False{}, by, sh}}
    case 63235:
      Some{Edit.go{True{}, by, sh}}
    case 63273:
      Some{Edit.go{False{}, Edit.line{}, sh}}
    case 63275:
      Some{Edit.go{True{}, Edit.line{}, sh}}
    case 63232:
      Some{pick(Edit.Op, cmd(m), Edit.go{False{}, Edit.doc{}, sh}, Edit.vert{False{}, sh})}
    case 63233:
      Some{pick(Edit.Op, cmd(m), Edit.go{True{}, Edit.doc{}, sh}, Edit.vert{True{}, sh})}
    case 97:
      pick(Maybe<&2, Edit.Op>, cmd(m), Some{Edit.all{}}, None{})
    case _:
      None{}

def key.op(+c: U32, +m: U32) -> Maybe<&2, Edit.Op>:
  key.op.by(c, m, by.of(cmd(m), alt(m)), shift(m))

# ---------- The focus ----------

def field.keep(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>) -> Maybe<&2, Layout.Abs<Ev>>:
  match m:
    case None{}:
      None{}
    case Some{+a}:
      pick(Maybe<&2, Layout.Abs<Ev>>, what.is_field(Ev, abs.what(Ev, a)), Some{a}, None{})

def field.at(-Ev: Data, +out: Layout.Out<Ev>, +id: U32) -> Maybe<&2, Layout.Abs<Ev>>:
  field.keep(Ev, Layout.locate(Ev, Layout.out.laid(Ev, out), id))

def is_field_id(-Ev: Data, +out: Layout.Out<Ev>, +id: U32) -> Bool:
  Maybe.is_some(&2, Layout.Abs<Ev>, field.at(Ev, out, id)) && Bool.not(U32.is_eq(id, 0))

# A focused field the stage does not know yet (its value comes with `sync`), the caret at c, the
# anchor at a.
def fd.fresh(+c: U32, +a: U32, +b: Bool) -> Fd:
  Fd{False{}, "", True{}, False{}, "", c, a, b, Edit.nogoal(), 0, 0}

# Leaving the focused field: its change (and around it) when its value is not the one it had at the
# focus or at the last change.
def leave(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>) -> List<&2, Told<Ev>>:
  +f = s.foc(Ev, s)
  +d = s.fd(Ev, s)
  +go = foc.field(f) && fd.known(d) && Bool.not(String.eq(fd.value(d), fd.committed(d)))
  pick(List<&2, Told<Ev>>, go, route.id(Ev, out, 4, foc.id(f), p_typed{fd.value(d)}), Nil{})

type SF<-Ev: Data> is Data:
  SF{stage: Stage<Ev>, told: List<&2, Told<Ev>>}

# The focus moved to id (0: none), shown or not, a field or not, a new field's caret at c and its
# anchor at a. The field left sends its change; the same id keeps its field as it was.
def refocus(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +id: U32, +sh: Bool, +fl: Bool, +c: U32, +a: U32, +b: Bool) -> SF<Ev>:
  +f = s.foc(Ev, s)
  +same = U32.is_eq(foc.id(f), id)
  +fd2 = pick(Fd, same, s.fd(Ev, s), fd.fresh(c, a, b))
  +f2 = {Foc{id, sh || (same && foc.shown(f)), fl && Bool.not(U32.is_eq(id, 0)), foc.win(f)} : Foc}
  SF{with.fd(Ev, with.foc(Ev, s, f2), fd2), pick(List<&2, Told<Ev>>, same, Nil{}, leave(Ev, s, out))}

def sf.fed(-Ev: Data, +r: SF<Ev>, +wait: Bool, +pre: List<&2, Told<Ev>>) -> Fed<Ev>:
  match r:
    case SF{s, t}:
      Fed{s, cat(Told<Ev>, pre, t), wait, False{}}

def fed0(-Ev: Data, +s: Stage<Ev>) -> Fed<Ev>:
  Fed{s, Nil{}, False{}, False{}}

def fed.pre(-Ev: Data, +pre: List<&2, Told<Ev>>, +f: Fed<Ev>) -> Fed<Ev>:
  match f:
    case Fed{s, t, w, c}:
      Fed{s, cat(Told<Ev>, pre, t), w, c}

# The next id after cur in xs, wrapping; the first when cur is not there; 0 when xs is empty.
def walk.after(xs: List<&2, U32>, +cur: U32, +first: U32, found: Bool) -> U32:
  match xs found:
    case Nil{} _:
      first
    case Con{x, rest} True{}:
      x
    case Con{+x, rest} False{}:
      walk.after(rest, cur, first, U32.is_eq(x, cur))

def walk.next(+xs: List<&2, U32>, +cur: U32) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{+x, rest}:
      walk.after(xs, cur, x, False{})

def rev.u(xs: List<&2, U32>, acc: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      acc
    case Con{x, rest}:
      rev.u(rest, x <> acc)

# ---------- Bringing a node into view ----------

def smin(+a: U32, +b: U32) -> U32:
  pick(U32, slt(a, b), a, b)

# How far a viewport [vp, vp + vs) must move (signed) to show [p, p + sz): the least movement that
# shows it whole, or its start when it is larger than the viewport.
def show.delta(+p: U32, +sz: U32, +vp: U32, +vs: U32) -> U32:
  pick(U32, slt(p, vp), (p - vp : U32), pick(U32, slt((vp + vs : U32), (p + sz : U32)), smin((p + sz - vp - vs : U32), (p - vp : U32)), 0))

def keep_within(+v: U32, +max: U32) -> U32:
  pick(U32, Paint.is_neg(v), 0, U32.min(v, max))

# Each enclosing scroll, innermost first, moves the least that shows the box (x, y, w, h) (the box then
# moves with it for the scrolls further out).
# A rectangle (x, y, w, h), signed.
type Rc is Data:
  Rc{x: U32, y: U32, w: U32, h: U32}

def rc.at(xy: U32 & U32, +x0: U32, +y0: U32, +lh: U32) -> Rc:
  match xy:
    case (+cx, +cy):
      Rc{(x0 + cx : U32), (y0 + cy : U32), 1, lh}

# The focused field's caret line on the screen (its box at x, y): the caret's x and the line it is on.
def caret.line(-Ev: Data, +wh: Layout.What<Ev>, +x: U32, +y: U32, +c: U32, +b: Bool, +d: Rc) -> Rc:
  match wh:
    case Layout.field{i, on, +t, +tx, +ty}:
      rc.at(Text.caret_at(t, c, b), (x + tx : U32), (y + ty : U32), Edit.para.lh(t))
    case _:
      d

# Each enclosing scroll, innermost first, moves the least that shows the box (x, y, w, h); on an axis
# where the box is larger than the viewport, the least that shows `line` (a focused field's caret line;
# the box itself for any other node) instead. Both move with the scroll for the scrolls further out.
def reveal.go(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +s: Stage<Ev>, +x: U32, +y: U32, +w: U32, +h: U32, +line: Rc) -> Stage<Ev>:
  match as:
    case Nil{}:
      s
    case Con{Layout.Abs{+vx, +vy, +vw, +vh, Layout.scroll{+id, +cw, +ch, +ox, +oy}}, rest}:
      match line:
        case Rc{+lx, +ly, +lw, +lh}:
          +tall = (h > vh : U32)
          +wide = (w > vw : U32)
          +ny = keep_within((oy + show.delta(pick(U32, tall, ly, y), pick(U32, tall, lh, h), vy, vh) : U32), sub0(ch, vh))
          +nx = keep_within((ox + show.delta(pick(U32, wide, lx, x), pick(U32, wide, lw, w), vx, vw) : U32), sub0(cw, vw))
          +moved = Bool.not(U32.is_eq(ny, oy)) || Bool.not(U32.is_eq(nx, ox))
          +s2 = pick(Stage<Ev>, moved, bump(Ev, with.scrolls(Ev, s, IMap.set(&2, Layout.Scrolled, s.scrolls(Ev, s), id, Layout.Scrolled{nx, ny, (ny >= sub0(ch, vh) : U32)})), True{}), s)
          +dx = (nx - ox : U32)
          +dy = (ny - oy : U32)
          reveal.go(Ev, rest, s2, (x - dx : U32), (y - dy : U32), w, h, Rc{(lx - dx : U32), (ly - dy : U32), lw, lh})
    case Con{a, rest}:
      reveal.go(Ev, rest, s, x, y, w, h, line)

def reveal.at(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>, +as: List<&2, Layout.Abs<Ev>>, +s: Stage<Ev>, +fld: Bool) -> Stage<Ev>:
  match m:
    case None{}:
      s
    case Some{Layout.Abs{+x, +y, +w, +h, +wh}}:
      +d = s.fd(Ev, s)
      +box = {Rc{x, y, w, h} : Rc}
      reveal.go(Ev, as, s, x, y, w, h, pick(Rc, fld, caret.line(Ev, wh, x, y, fd.caret(d), fd.back(d), box), box))

# The node with this id brought into view in every scroll around it (LAYOUT.bend's `locate` and
# `above`): what the keyboard focuses, and the focused node a key or text goes to (before the key acts,
# and the focused field again after, for its caret). A node that is not placed (a virtual row out of
# the placed range) is left as it is. A focused field larger than a scroll's viewport shows its caret's
# line there (the least movement that shows that line whole); one that fits is shown whole.
def reveal(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +id: U32) -> Stage<Ev>:
  +l = Layout.out.laid(Ev, out)
  +fld = U32.is_eq(fid(Ev, s), id) && fd.known(s.fd(Ev, s))
  pick(Stage<Ev>, U32.is_eq(id, 0), s, reveal.at(Ev, Layout.locate(Ev, l, id), Layout.above(Ev, l, id), s, fld))

def fed.reveal(-Ev: Data, +f: Fed<Ev>, +out: Layout.Out<Ev>, +id: U32) -> Fed<Ev>:
  match f:
    case Fed{st, t, w, c}:
      Fed{reveal(Ev, st, out, id), t, w, c}

# The focused field (if any) brought into view after a key or text acted: its caret may have moved.
def fed.reveal.field(-Ev: Data, +f: Fed<Ev>, +out: Layout.Out<Ev>) -> Fed<Ev>:
  match f:
    case Fed{+st, t, w, c}:
      Fed{reveal(Ev, st, out, fid(Ev, st)), t, w, c}

# ---------- What the keyboard can reach ----------

def clampv(+v: U32, +a: U32, +len: U32) -> U32:
  pick(U32, slt(v, a), a, pick(U32, slt(v, (a + len : U32)), v, (a + len - pick(U32, U32.is_eq(len, 0), 0, 1) : U32)))

# A point tested for a node, and what must be found there: the node, or the innermost scroll that hides
# the point (`set`: that scroll is chosen).
type Rp is Data:
  Rp{x: U32, y: U32, t: U32, set: Bool}

def reach.go(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +p: Rp) -> Rp:
  match as:
    case Nil{}:
      p
    case Con{Layout.Abs{+vx, +vy, +vw, +vh, Layout.scroll{+sid, cw, ch, ox, oy}}, rest}:
      match p:
        case Rp{+x, +y, +t, +set}:
          +nx = clampv(x, vx, vw)
          +ny = clampv(y, vy, vh)
          +moved = Bool.not(U32.is_eq(nx, x)) || Bool.not(U32.is_eq(ny, y))
          reach.go(Ev, rest, Rp{nx, ny, pick(U32, moved && Bool.not(set), sid, t), set || moved})
    case Con{a, rest}:
      reach.go(Ev, rest, p)

def has.id(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +id: U32) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{+a, rest}:
      U32.is_eq(what.id(Ev, abs.what(Ev, a)), id) || has.id(Ev, rest, id)

def reach.test(-Ev: Data, +l: Layout.Laid<Ev>, +r: Rp) -> Bool:
  match r:
    case Rp{+x, +y, +t, set}:
      has.id(Ev, Layout.at_point(Ev, l, x, y), t)

def reach.at(-Ev: Data, +l: Layout.Laid<Ev>, +m: Maybe<&2, Layout.Abs<Ev>>, +id: U32) -> Bool:
  match m:
    case None{}:
      False{}
    case Some{Layout.Abs{+x, +y, +w, +h, wh}}:
      reach.test(Ev, l, reach.go(Ev, Layout.above(Ev, l, id), Rp{(x + w / 2 : U32), (y + h / 2 : U32), id, False{}}))

# Whether the keyboard can reach the node with this id: what a click could reach. Its box's centre is
# taken (`locate`); if a scroll around it hides that point, the point is brought into each enclosing
# scroll's viewport (innermost first) and the innermost scroll that hid it stands for the node (a row to
# be revealed is reachable when its scroll is). Reachable when `at_point` there lists the node (or that
# scroll): `at_point` stops at a layer's cover, so nothing behind a layer's box is reachable. A node whose
# centre is under a layer's box is not reachable, even when part of it shows.
def reachable(-Ev: Data, +out: Layout.Out<Ev>, +id: U32) -> Bool:
  +l = Layout.out.laid(Ev, out)
  reach.at(Ev, l, Layout.locate(Ev, l, id), id)

def reach.keep(-Ev: Data, xs: List<&2, U32>, +out: Layout.Out<Ev>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{+x, rest}:
      +more = reach.keep(Ev, rest, out)
      pick(List<&2, U32>, reachable(Ev, out, x), x <> more, more)

# The focus order the keyboard walks: `out.focus` (the front layer's first) less what cannot be reached.
def focus.order(-Ev: Data, +out: Layout.Out<Ev>) -> List<&2, U32>:
  reach.keep(Ev, Layout.out.focus(Ev, out), out)

# Tab and Shift+Tab: the next (previous) id of the focus order, shown; a field gets its text selected.
def tab(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +back: Bool) -> Fed<Ev>:
  +xs = focus.order(Ev, out)
  +id = walk.next(pick(List<&2, U32>, back, rev.u(xs, Nil{}), xs), foc.id(s.foc(Ev, s)))
  +fl = is_field_id(Ev, out, id)
  pick(Fed<Ev>, U32.is_eq(id, 0), fed0(Ev, s), fed.reveal(Ev, sf.fed(Ev, refocus(Ev, s, out, id, True{}, fl, at_end(), 0, False{}), fl, Nil{}), out, id))

# ---------- Editing the focused field ----------

def what.para(-Ev: Data, +w: Layout.What<Ev>, +d: Text.Para) -> Text.Para:
  match w:
    case Layout.field{id, on, t, x, y}:
      t
    case _:
      d

def what.tx(-Ev: Data, +w: Layout.What<Ev>) -> U32:
  match w:
    case Layout.field{id, on, t, x, y}:
      x
    case _:
      0

def what.ty(-Ev: Data, +w: Layout.What<Ev>) -> U32:
  match w:
    case Layout.field{id, on, t, x, y}:
      y
    case _:
      0

def para0() -> Text.Para:
  Text.Para{Nil{}, 0, 0, 1, 0, Text.fbox0{}}

def abs.para(-Ev: Data, +a: Layout.Abs<Ev>) -> Text.Para:
  what.para(Ev, abs.what(Ev, a), para0())

def ed.same_place(+a: Edit.Ed, +b: Edit.Ed) -> Bool:
  match a b:
    case Edit.Ed{v, c, an, bk, g} Edit.Ed{v2, c2, an2, bk2, g2}:
      U32.is_eq(c, c2) && U32.is_eq(an, an2) && Layout.bool_eq(bk, bk2)

# An op on the focused field, whose spot is a: the new caret (rev moves when it moved), and when the
# value changed its input (and around it) and `wait`.
def edit.at(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +a: Layout.Abs<Ev>, +op: Edit.Op) -> Fed<Ev>:
  +d = s.fd(Ev, s)
  +e1 = fd.ed(d)
  +e2 = Edit.apply(abs.para(Ev, a), fd.one(d), e1, op)
  +changed = Bool.not(Edit.same_value(e1, e2))
  +moved = changed || Bool.not(ed.same_place(e1, e2))
  +d2 = fd.with_ed(d, e2)
  Fed{bump(Ev, with.dirty(Ev, with.fd(Ev, pick(Stage<Ev>, changed && Bool.not(s.dirty(Ev, s)), with.prior(Ev, s, e1), s), d2), s.dirty(Ev, s) || changed), moved), pick(List<&2, Told<Ev>>, changed, route.id(Ev, out, 3, what.id(Ev, abs.what(Ev, a)), p_typed{fd.value(d2)}), Nil{}), changed, False{}}

def edit.with(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +m: Maybe<&2, Layout.Abs<Ev>>, +op: Edit.Op) -> Fed<Ev>:
  match m:
    case None{}:
      fed0(Ev, s)
    case Some{a}:
      edit.at(Ev, s, out, a, op)

# An op on the focused field when it is known (else nothing).
def edit(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +op: Edit.Op) -> Fed<Ev>:
  +ok = foc.field(s.foc(Ev, s)) && fd.known(s.fd(Ev, s))
  pick(Fed<Ev>, ok, edit.with(Ev, s, out, field.at(Ev, out, foc.id(s.foc(Ev, s))), op), fed0(Ev, s))

def edit.maybe(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +m: Maybe<&2, Edit.Op>) -> Fed<Ev>:
  match m:
    case None{}:
      fed0(Ev, s)
    case Some{op}:
      edit(Ev, s, out, op)

# Return in a one-line field: its change when the value moved since the last one.
def commit(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>) -> Fed<Ev>:
  +d = s.fd(Ev, s)
  +go = Bool.not(String.eq(fd.value(d), fd.committed(d)))
  +t = pick(List<&2, Told<Ev>>, go, route.id(Ev, out, 4, foc.id(s.foc(Ev, s)), p_typed{fd.value(d)}), Nil{})
  Fed{with.fd(Ev, s, fd.with_committed(d, fd.value(d))), t, False{}, False{}}

# Return in a known field (see the header's three rules).
def field.return(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +m: U32) -> Fed<Ev>:
  +d = s.fd(Ev, s)
  +nl = pick(Bool, fd.send(d), shift(m) || alt(m), Bool.not(cmd(m)))
  pick(Fed<Ev>, fd.one(d), commit(Ev, s, out), pick(Fed<Ev>, nl, edit(Ev, s, out, Edit.insert{"\n"}), fed0(Ev, s)))

# ---------- Copy and cut ----------
#
# Cmd+C and Cmd+X (without Ctrl or Alt) in a known focused field with a selection: the selected text
# is kept in the stage (`clip`) for the shell, which writes the clipboard (Base's Window.copy) and
# says so (`clip.took`); a later copy before that replaces it. Cmd+X then erases the selection as
# Backspace would, and the field's input is sent. With no selection both do nothing, as macOS: the
# clipboard keeps what it had. Elsewhere than a field nothing is copied: no text outside a field can
# be selected.
def clip.key(+c: U32, +m: U32) -> Bool:
  (U32.is_eq(c, 99) || U32.is_eq(c, 120)) && cmd(m) && Bool.not(ctrl(m)) && Bool.not(alt(m))

def clip.some(+d: Fd) -> Bool:
  Bool.not(U32.is_eq(fd.caret(d), fd.anchor(d)))

def clip.text(+d: Fd) -> String:
  +lo = U32.min(fd.caret(d), fd.anchor(d))
  +hi = U32.max(fd.caret(d), fd.anchor(d))
  String.take(String.drop(fd.value(d), U32.to_nat(lo)), U32.to_nat((hi - lo : U32)))

# The stage after a copy or cut key in a known field: holding the selected text, when there is one.
def clip.keep(-Ev: Data, +s: Stage<Ev>, +c: U32, +m: U32) -> Stage<Ev>:
  +d = s.fd(Ev, s)
  pick(Stage<Ev>, clip.key(c, m) && clip.some(d), with.clip(Ev, s, Some{clip.text(d)}), s)

# A key's op in a known field: a cut with a selection erases it; else EDIT.bend's op for the key.
def field.op(+d: Fd, +c: U32, +m: U32) -> Maybe<&2, Edit.Op>:
  pick(Maybe<&2, Edit.Op>, U32.is_eq(c, 120) && clip.key(c, m) && clip.some(d), Some{Edit.erase{False{}, Edit.stop{}}}, key.op(c, m))

# A key in a known focused field.
def field.key(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32, +m: U32) -> Fed<Ev>:
  pick(Fed<Ev>, is_return(c), field.return(Ev, s, out, m), edit.maybe(Ev, clip.keep(Ev, s, c, m), out, field.op(s.fd(Ev, s), c, m)))

# ---------- Scrolling ----------

def scroll.max(+full: U32, +view: U32) -> U32:
  sub0(full, view)

# Keeps a signed offset within 0..max.
def keep_in(+v: U32, +max: U32) -> U32:
  pick(U32, Paint.is_neg(v), 0, U32.min(v, max))

# The modes of a scroll move: 0 the wheel, 1 PageUp, 2 PageDown, 3 Home, 4 End.
# Whole pixels of a signed amount in 1/4096 px, rounded down.
def floor4k(+t: U32) -> U32:
  pick(U32, Paint.is_neg(t), Paint.neg(((Paint.neg(t) + 4095) / 4096 : U32)), (t / 4096 : U32))

# Whether a mode moves toward the start (an offset going down): the wheel when its delta is positive.
def mode.back(+mode: U32, +d: U32) -> Bool:
  match mode:
    case 0:
      Bool.not(Paint.is_neg(d))
    case 1:
      True{}
    case 3:
      True{}
    case _:
      False{}

# Where a page key puts the offset `cur` (within 0..max): a viewport less 40 px up or down, the start,
# the end. Exact from any offset (nothing is subtracted past 0 or added past max).
def mode.to(+mode: U32, +cur: U32, +view: U32, +max: U32) -> U32:
  match mode:
    case 1:
      pick(U32, (cur > sub0(view, 40) : U32), (cur - sub0(view, 40) : U32), 0)
    case 2:
      U32.min((cur + sub0(view, 40) : U32), max)
    case 3:
      0
    case _:
      max

def sc.x(+s: Layout.Scrolled) -> U32:
  Layout.scroll.x(s)

def sc.y(+s: Layout.Scrolled) -> U32:
  Layout.scroll.y(s)

def sc.stuck(+s: Layout.Scrolled) -> Bool:
  Layout.scroll.stuck(s)

# The state a scroll's offset moves to: the new offset on its axis, stuck when a vertical move
# reached the end (a move back unsticks it).
def sc.moved(+old: Layout.Scrolled, +vert: Bool, +v: U32, +max: U32, +back: Bool) -> Layout.Scrolled:
  pick(Layout.Scrolled, vert, Layout.Scrolled{sc.x(old), v, Bool.not(back) && (v >= max : U32)}, Layout.Scrolled{v, sc.y(old), sc.stuck(old)})

# A scroll takes a move: its new offset (with the wheel, the pixels its kept fraction and this delta
# make, the fraction kept again for the next event on this scroll and axis).
# A scroll takes a move: its new offset. With the wheel, the scroll's true position is kept in 1/4096 px:
# the offset is that position's whole pixels (rounded down) and the fraction under it (0..4095) is kept
# per scroll and axis for the next event; so steps add up exactly whichever way they go (1,000 steps of
# 0.3 px down, then 500 up, leave it at 150). A move stopped at an end keeps no fraction.
def wheel.take(-Ev: Data, +s: Stage<Ev>, +id: U32, +old: Layout.Scrolled, +cur: U32, +max: U32, +view: U32, +d: U32, +mode: U32, +vert: Bool) -> Stage<Ev>:
  +r0 = IMap.at(Layout.Scrolled, Layout.Scrolled{0, 0, False{}}, s.rem(Ev, s), id)
  +q = (pick(U32, vert, sc.y(r0), sc.x(r0)) - d : U32)
  +w = floor4k(q)
  +want = (cur + w : U32)
  +wheel = U32.is_eq(mode, 0)
  +v = pick(U32, wheel, keep_in(want, max), mode.to(mode, cur, view, max))
  +left = pick(U32, U32.is_eq(v, want), (q - w * 4096 : U32), 0)
  +r1 = pick(Layout.Scrolled, vert, Layout.Scrolled{sc.x(r0), left, False{}}, Layout.Scrolled{left, sc.y(r0), False{}})
  +s1 = pick(Stage<Ev>, wheel, with.rem(Ev, s, IMap.set(&2, Layout.Scrolled, s.rem(Ev, s), id, r1)), s)
  pick(Stage<Ev>, U32.is_eq(v, cur), s1, bump(Ev, with.scrolls(Ev, s1, IMap.set(&2, Layout.Scrolled, s.scrolls(Ev, s1), id, sc.moved(old, vert, v, max, mode.back(mode, d)))), True{}))

# The first scroll among `as` (innermost first) that can move that way on this axis takes the move.
# `d` is the wheel's delta in 1/4096 px (positive toward the start), or 0 with a page key's mode.
def wheel.find(-Ev: Data, as: List<&2, Layout.Abs<Ev>>, +s: Stage<Ev>, +d: U32, +mode: U32, +vert: Bool) -> Stage<Ev>:
  match as:
    case Nil{}:
      s
    case Con{Layout.Abs{x, y, +w, +h, Layout.scroll{+id, +cw, +ch, +ox, +oy}}, rest}:
      +old = IMap.at(Layout.Scrolled, Layout.Scrolled{ox, oy, False{}}, s.scrolls(Ev, s), id)
      +max = pick(U32, vert, scroll.max(ch, h), scroll.max(cw, w))
      +cur = keep_in(pick(U32, vert, sc.y(old), sc.x(old)), max)
      +can = pick(Bool, mode.back(mode, d), (cur > 0 : U32), (cur < max : U32))
      pick(Stage<Ev>, can, wheel.take(Ev, s, id, old, cur, max, pick(U32, vert, h, w), d, mode, vert), wheel.find(Ev, rest, s, d, mode, vert))
    case Con{a, rest}:
      wheel.find(Ev, rest, s, d, mode, vert)

# The wheel at (x, y), deltas in 1/4096 px: each axis to the innermost scroll that can move that way.
def wheel(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32, +dx: U32, +dy: U32) -> Stage<Ev>:
  +as = hits(Ev, out, x, y)
  +s1 = pick(Stage<Ev>, U32.is_eq(dy, 0), s, wheel.find(Ev, as, s, dy, 0, True{}))
  pick(Stage<Ev>, U32.is_eq(dx, 0), s1, wheel.find(Ev, as, s1, dx, 0, False{}))

def page.mode(+c: U32) -> U32:
  match c:
    case 63276:
      1
    case 63277:
      2
    case 63273:
      3
    case 63275:
      4
    case _:
      0

def is_page(+c: U32) -> Bool:
  Bool.not(U32.is_eq(page.mode(c), 0))

# PageUp, PageDown, Home, End: the scroll under the pointer.
def page(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32) -> Fed<Ev>:
  +p = s.ptr(Ev, s)
  +as = pick(List<&2, Layout.Abs<Ev>>, ptr.in(p), hits(Ev, out, ptr.x(p), ptr.y(p)), Nil{})
  fed0(Ev, wheel.find(Ev, as, s, 0, page.mode(c), True{}))

# ---------- Keys ----------

# The key's default action, by `sel`: 0 Tab, 1 a key in a known field, 2 Return or Space clicks the
# focused node, 3 a page key scrolls, else nothing.
def key.act(-Ev: Data, +sel: U32, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32, +m: U32) -> Fed<Ev>:
  match sel:
    case 0:
      tab(Ev, s, out, U32.is_eq(c, 25) || shift(m))
    case 1:
      field.key(Ev, s, out, c, m)
    case 2:
      Fed{s, route.id(Ev, out, 1, foc.id(s.foc(Ev, s)), p_none{}), False{}, False{}}
    case 3:
      page(Ev, s, out, c)
    case 5:
      fed0(Ev, with.space(Ev, s, foc.id(s.foc(Ev, s))))
    case _:
      fed0(Ev, s)

# A key went down (not a modifier): the focused node's key_down and those around it, then the default.
def key.down(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32) -> Fed<Ev>:
  +m = s.mods(Ev, s)
  +f = s.foc(Ev, s)
  +id = foc.id(f)
  +known = foc.field(f) && fd.known(s.fd(Ev, s))
  +kd = pick(List<&2, Told<Ev>>, U32.is_eq(id, 0), Nil{}, route.id(Ev, out, 5, id, p_key{key.name(c), mods.web(m), key.code(c)}))
  +button = Bool.not(U32.is_eq(id, 0)) && Bool.not(foc.field(f))
  +sp = button && U32.is_eq(c, 32)
  +sel = pick(U32, is_tab(c), 0, pick(U32, known, 1, pick(U32, button && is_return(c) && Bool.not(cmd(m)) && Bool.not(ctrl(m)), 2, pick(U32, sp, 5, pick(U32, Bool.not(foc.field(f)) && is_page(c), 3, 4)))))
  fed.pre(Ev, kd, fed.reveal.field(Ev, key.act(Ev, sel, pick(Stage<Ev>, U32.is_eq(sel, 0), s, reveal(Ev, s, out, id)), out, c, m), out))

# A modifier key: held or let go; going down it is a key_down too (the web sends keydown for it).
def key.mod(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32, +down: Bool) -> Fed<Ev>:
  +m0 = s.mods(Ev, s)
  +m = pick(U32, down, (m0 .|. mod.bit(c) : U32), (m0 .&. U32.not(mod.bit(c)) : U32))
  +s2 = with.mods(Ev, s, m)
  +id = focused(Ev, s)
  +kd = pick(List<&2, Told<Ev>>, U32.is_eq(id, 0) || Bool.not(down), Nil{}, route.id(Ev, out, 5, id, p_key{key.name(c), mods.web(m), key.code(c)}))
  Fed{s2, kd, False{}, False{}}

# ---------- The pointer ----------

def fed.stage(-Ev: Data, +f: Fed<Ev>) -> Stage<Ev>:
  match f:
    case Fed{st, t, wt, cl}:
      st

def hold.s0(-Ev: Data, +h: Hold<Ev>) -> U32:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      s0

def hold.s1(-Ev: Data, +h: Hold<Ev>) -> U32:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      s1

def hold.n(-Ev: Data, +h: Hold<Ev>) -> U32:
  match h:
    case Hold{c, d, sl, f, s0, s1, n, cp, on}:
      n

# W3C's buttons mask bit of a button.
def button.bit(+b: U32) -> U32:
  match b:
    case 1:
      4
    case 2:
      2
    case _:
      U32.shln(1, U32.to_nat(U32.min(b, 31)))

def dist(+a: U32, +b: U32) -> U32:
  pick(U32, slt(a, b), (b - a : U32), (a - b : U32))

# Whether a press at (x, y), time t, on node continues the series of clicks c.
def clk.same(+c: Clk, +node: Who, +t: U32, +x: U32, +y: U32) -> Bool:
  match c:
    case Clk{n, t0, x0, y0, w0}:
      who.some(node) && who.eq(node, w0) && ((t - t0 : U32) <= 500 : U32) && (dist(x, x0) <= 4 : U32) && (dist(y, y0) <= 4 : U32)

def ptr.with(+p: Ptr, +x: U32, +y: U32, +buttons: U32, +hover: U32, +press: U32) -> Ptr:
  Ptr{x, y, True{}, buttons, hover, press}

def hold.with_sel(-Ev: Data, +h: Hold<Ev>, +fid: U32, +s0: U32, +s1: U32, +n: U32) -> Hold<Ev>:
  match h:
    case Hold{c, d, sl, f, a0, a1, n0, cp, on}:
      Hold{c, d, True{}, fid, s0, s1, n, cp, on}

# A press on a field: its caret (a new focus waits for its value), Shift extends, two clicks a word,
# three a paragraph; the drag that follows starts from here.
def press.field(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +a: Layout.Abs<Ev>, +x: U32, +y: U32, +n: U32) -> Fed<Ev>:
  +w = abs.what(Ev, a)
  +id = what.id(Ev, w)
  +pa = abs.para(Ev, a)
  +px = (x - abs.x(Ev, a) - what.tx(Ev, w) : U32)
  +py = (y - abs.y(Ev, a) - what.ty(Ev, w) : U32)
  +ix = Text.index_at(pa, px, py)
  +bk = Text.index_back(pa, px, py)
  +f = s.foc(Ev, s)
  +same = U32.is_eq(foc.id(f), id) && foc.field(f) && fd.known(s.fd(Ev, s))
  +ext = shift(s.mods(Ev, s)) && U32.is_eq(n, 1)
  +s1 = fed.stage(Ev, edit.at(Ev, s, out, a, Edit.click{ix, bk, ext, n}))
  +d = s.fd(Ev, s1)
  +lo = pick(U32, ext, fd.anchor(d), U32.min(fd.caret(d), fd.anchor(d)))
  +hi = pick(U32, ext, fd.anchor(d), U32.max(fd.caret(d), fd.anchor(d)))
  +h0 = s.hold(Ev, s)
  pick(Fed<Ev>, same, Fed{with.hold(Ev, s1, hold.with_sel(Ev, h0, id, lo, hi, n)), Nil{}, False{}, False{}}, sf.fed(Ev, refocus(Ev, with.hold(Ev, s, hold.with_sel(Ev, h0, id, ix, ix, 1)), out, id, True{}, True{}, ix, ix, bk), True{}, Nil{}))

# What a press of the main button focuses: a field, a node with an id and a click or key handler (its
# focus not shown), or nothing.
def press.focus(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +m: Maybe<&2, Layout.Abs<Ev>>, +x: U32, +y: U32, +n: U32) -> Fed<Ev>:
  match m:
    case None{}:
      sf.fed(Ev, refocus(Ev, s, out, 0, False{}, False{}, 0, 0, False{}), False{}, Nil{})
    case Some{+a}:
      pick(Fed<Ev>, what.is_field(Ev, abs.what(Ev, a)), press.field(Ev, s, out, a, x, y, n), sf.fed(Ev, refocus(Ev, s, out, what.id(Ev, abs.what(Ev, a)), False{}, False{}, 0, 0, False{}), False{}, Nil{}))

# The node a pointer_down captures: the front-most one with pointer_down when it also has
# pointer_move or pointer_up.
def cap.who(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>) -> Who:
  match m:
    case None{}:
      nobody{}
    case Some{+a}:
      pick(Who, abs.handles(Ev, a, 7) || abs.handles(Ev, a, 8), abs.who(Ev, a), nobody{})

def cap.on(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>) -> List<&2, Web.DomEvent<Ev>>:
  match m:
    case None{}:
      Nil{}
    case Some{+a}:
      what.on(Ev, abs.what(Ev, a))

# A message of kind k to the captured node.
def cap.told(-Ev: Data, +out: Layout.Out<Ev>, +w: Who, +on: List<&2, Web.DomEvent<Ev>>, +k: U32, +p: Pay) -> List<&2, Told<Ev>>:
  match w:
    case Who{+i, +x, +y, ww, wh}:
      pick(List<&2, Told<Ev>>, U32.is_eq(i, 0), told.of(Ev, msg_of(Ev, on, k), pay.input(p, x, y)), route.id(Ev, out, k, i, p))
    case nobody{}:
      Nil{}

# The main button went down at (x, y), time t.
def press.main(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +as: List<&2, Layout.Abs<Ev>>, +x: U32, +y: U32, +t: U32, +pd: List<&2, Told<Ev>>) -> Fed<Ev>:
  +node = first_node(Ev, as)
  +c = s.clk(Ev, s)
  +same = clk.same(c, node, t, x, y)
  +n = pick(U32, same, (clk.n(c) + 1 : U32), 1)
  +pdm = first_on(Ev, as, 6)
  +h = {Hold{who.of(Ev, first_on(Ev, as, 1)), who.of(Ev, first_on(Ev, as, 2)), False{}, 0, 0, 0, 0, cap.who(Ev, pdm), cap.on(Ev, pdm)} : Hold<Ev>}
  +s1 = with.hold(Ev, with.clk(Ev, s, Clk{n, t, x, y, node}), h)
  fed.pre(Ev, pd, press.focus(Ev, s1, out, first_focusable(Ev, as), x, y, n))

def press.down(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32, +t: U32, +b: U32) -> Fed<Ev>:
  +as = hits(Ev, out, x, y)
  +p = s.ptr(Ev, s)
  +bs = (ptr.buttons(p) .|. button.bit(b) : U32)
  +main = U32.is_eq(b, 0)
  +pd = route(Ev, as, 6, p_at{x, y, bs, mods.web(s.mods(Ev, s))})
  +s1 = with.ptr(Ev, s, ptr.with(p, x, y, bs, first_id(Ev, as), pick(U32, main, first_id(Ev, as), ptr.press(p))))
  pick(Fed<Ev>, main, press.main(Ev, s1, out, as, x, y, t, pd), Fed{s1, pd, False{}, False{}})

# A button came up at (x, y): pointer_up (to the captured node, if any), then for the main button the
# click when it came up on the node it went down on, and the double click on the second of a series.
def press.up(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32, +b: U32) -> Fed<Ev>:
  +as = hits(Ev, out, x, y)
  +p = s.ptr(Ev, s)
  +bs = (ptr.buttons(p) .&. U32.not(button.bit(b)) : U32)
  +h = s.hold(Ev, s)
  +pay = {p_at{x, y, bs, mods.web(s.mods(Ev, s))} : Pay}
  +pu = pick(List<&2, Told<Ev>>, who.some(hold.cap(Ev, h)), cap.told(Ev, out, hold.cap(Ev, h), hold.on(Ev, h), 8, pay), route(Ev, as, 8, pay))
  +main = U32.is_eq(b, 0)
  +ck = who.some(hold.click(Ev, h)) && who.eq(who.of(Ev, first_on(Ev, as, 1)), hold.click(Ev, h))
  +dk = U32.is_eq(clk.n(s.clk(Ev, s)), 2) && who.some(hold.dbl(Ev, h)) && who.eq(who.of(Ev, first_on(Ev, as, 2)), hold.dbl(Ev, h))
  +clicks = cat(Told<Ev>, pick(List<&2, Told<Ev>>, ck, route(Ev, as, 1, p_none{}), Nil{}), pick(List<&2, Told<Ev>>, dk, route(Ev, as, 2, p_none{}), Nil{}))
  +s1 = with.ptr(Ev, s, ptr.with(p, x, y, bs, ptr.hover(p), pick(U32, main, 0, ptr.press(p))))
  Fed{pick(Stage<Ev>, main, with.hold(Ev, s1, hold0(Ev)), s1), cat(Told<Ev>, pu, pick(List<&2, Told<Ev>>, main, clicks, Nil{})), False{}, False{}}

def drag.in(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +m: Maybe<&2, Layout.Abs<Ev>>, +x: U32, +y: U32) -> Stage<Ev>:
  match m:
    case None{}:
      s
    case Some{+a}:
      +w = abs.what(Ev, a)
      +pa = abs.para(Ev, a)
      +px = (x - abs.x(Ev, a) - what.tx(Ev, w) : U32)
      +py = (y - abs.y(Ev, a) - what.ty(Ev, w) : U32)
      +h = s.hold(Ev, s)
      fed.stage(Ev, edit.at(Ev, s, out, a, Edit.drag{Text.index_at(pa, px, py), Text.index_back(pa, px, py), hold.s0(Ev, h), hold.s1(Ev, h), hold.n(Ev, h)}))

def drag.if(-Ev: Data, +ok: Bool, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32) -> Stage<Ev>:
  match ok:
    case False{}:
      s
    case True{}:
      drag.in(Ev, s, out, field.at(Ev, out, hold.fid(Ev, s.hold(Ev, s))), x, y)

# Moving with the main button down after a press on a field extends its selection.
def drag.sel(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32) -> Stage<Ev>:
  +h = s.hold(Ev, s)
  drag.if(Ev, hold.sel(Ev, h) && U32.is_eq(fid(Ev, s), hold.fid(Ev, h)) && fd.known(s.fd(Ev, s)), s, out, x, y)

def drag.held(-Ev: Data, +held: Bool, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32) -> Stage<Ev>:
  match held:
    case False{}:
      s
    case True{}:
      drag.sel(Ev, s, out, x, y)

def move(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32) -> Fed<Ev>:
  +as = hits(Ev, out, x, y)
  +p = s.ptr(Ev, s)
  +h = s.hold(Ev, s)
  +pay = {p_at{x, y, ptr.buttons(p), mods.web(s.mods(Ev, s))} : Pay}
  +s1 = with.ptr(Ev, s, ptr.with(p, x, y, ptr.buttons(p), first_id(Ev, as), ptr.press(p)))
  +s2 = drag.held(Ev, Bool.not(U32.is_eq((ptr.buttons(p) .&. 1 : U32), 0)), s1, out, x, y)
  Fed{s2, pick(List<&2, Told<Ev>>, who.some(hold.cap(Ev, h)), cap.told(Ev, out, hold.cap(Ev, h), hold.on(Ev, h), 7, pay), route(Ev, as, 7, pay)), False{}, False{}}

# ---------- The window ----------

# The pointer left the window with no button down: nothing is hovered.
def leave.win(-Ev: Data, +s: Stage<Ev>) -> Stage<Ev>:
  +p = s.ptr(Ev, s)
  pick(Stage<Ev>, U32.is_eq(ptr.buttons(p), 0), with.ptr(Ev, s, Ptr{ptr.x(p), ptr.y(p), False{}, 0, 0, ptr.press(p)}), s)

# A pressed pointer was taken away: what its press held ends with no up.
def lost(-Ev: Data, +s: Stage<Ev>) -> Stage<Ev>:
  +p = s.ptr(Ev, s)
  with.hold(Ev, with.ptr(Ev, s, Ptr{ptr.x(p), ptr.y(p), ptr.in(p), 0, ptr.hover(p), 0}), hold0(Ev))

# The window gained or lost the focus; losing it clears hover, press, the buttons and the modifiers.
def win.focus(-Ev: Data, +s: Stage<Ev>, +on: Bool) -> Stage<Ev>:
  +f = s.foc(Ev, s)
  +p = s.ptr(Ev, s)
  +s1 = with.foc(Ev, s, Foc{foc.id(f), foc.shown(f), foc.field(f), on})
  +off = with.mods(Ev, with.hold(Ev, with.ptr(Ev, s1, Ptr{ptr.x(p), ptr.y(p), False{}, 0, 0, 0}), hold0(Ev)), 0)
  bump(Ev, pick(Stage<Ev>, on, s1, off), True{})

# ---------- One event ----------

# Space let go: the focused node it went down on is clicked, once (held, its repeats did nothing).
def space.up(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>) -> Fed<Ev>:
  +id = s.space(Ev, s)
  +go = Bool.not(U32.is_eq(id, 0)) && U32.is_eq(id, foc.id(s.foc(Ev, s)))
  Fed{with.space(Ev, s, 0), pick(List<&2, Told<Ev>>, go, route.id(Ev, out, 1, id, p_none{}), Nil{}), False{}, False{}}

def key.up(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32) -> Fed<Ev>:
  pick(Fed<Ev>, U32.is_eq(c, 32), space.up(Ev, s, out), fed0(Ev, s))

def feed.key(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +c: U32, +down: Bool) -> Fed<Ev>:
  pick(Fed<Ev>, is_mod(c), key.mod(Ev, s, out, c, down), pick(Fed<Ev>, down, key.down(Ev, s, out, c), key.up(Ev, s, out, c)))

# Control with the main button is the Mac's secondary click: it goes as button 2 (W3C's right button),
# so it gives pointer_down / pointer_up with buttons 2 and no click, no focus, no press.
def feed.press(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32, +t: U32, +b0: U32, +down: Bool) -> Fed<Ev>:
  +b = pick(U32, U32.is_eq(b0, 0) && ctrl(s.mods(Ev, s)), 2, b0)
  pick(Fed<Ev>, down, press.down(Ev, s, out, x, y, t, b), press.up(Ev, s, out, x, y, b))

def feed.scroll(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +x: U32, +y: U32, +dx: U32, +dy: U32) -> Fed<Ev>:
  +p = s.ptr(Ev, s)
  +s1 = with.ptr(Ev, s, Ptr{x, y, True{}, ptr.buttons(p), first_id(Ev, hits(Ev, out, x, y)), ptr.press(p)})
  fed0(Ev, wheel(Ev, s1, out, x, y, dx, dy))

# One event as the stage reads it, in whole pixels (signed): what `feed` makes of Base's Event (the
# window's F32 rounded to the nearest pixel; a wheel's deltas in 1/4096 px, signed, positive toward the
# start), and what laws feed (the checker does not compute F32).
type In is Data:
  i_key{code: U32, down: Bool}
  i_text{text: String}
  i_press{x: U32, y: U32, time: U32, button: U32, down: Bool}
  i_move{x: U32, y: U32}
  i_leave{}
  i_lost{}
  i_scroll{x: U32, y: U32, dxf: U32, dyf: U32}
  i_focus{on: Bool}
  i_close{}
  i_none{}

def in.of(+e: Event) -> In:
  match e:
    case Key{c, d}:
      i_key{c, d}
    case Text{t}:
      i_text{t}
    case Press{id, tool, x, y, t, b, d}:
      i_press{round_s(x), round_s(y), t, b, d}
    case Move{id, tool, x, y, t}:
      i_move{round_s(x), round_s(y)}
    case Leave{id}:
      i_leave{}
    case Lost{id}:
      i_lost{}
    case Look{dx, dy}:
      i_none{}
    case Scroll{x, y, dx, dy}:
      i_scroll{round_s(x), round_s(y), round_s((dx * 4096.0 : F32)), round_s((dy * 4096.0 : F32))}
    case Focus{on}:
      i_focus{on}
    case Close{}:
      i_close{}

# One event in whole pixels (see `feed`).
def feed.in(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +i: In) -> Fed<Ev>:
  match i:
    case i_key{c, d}:
      feed.key(Ev, s, out, c, d)
    case i_text{t}:
      fed.reveal.field(Ev, edit(Ev, reveal(Ev, s, out, fid(Ev, s)), out, Edit.insert{t}), out)
    case i_press{x, y, t, b, d}:
      feed.press(Ev, s, out, x, y, t, b, d)
    case i_move{x, y}:
      move(Ev, s, out, x, y)
    case i_leave{}:
      fed0(Ev, leave.win(Ev, s))
    case i_lost{}:
      fed0(Ev, lost(Ev, s))
    case i_scroll{x, y, dx, dy}:
      feed.scroll(Ev, s, out, x, y, dx, dy)
    case i_focus{on}:
      fed0(Ev, win.focus(Ev, s, on))
    case i_close{}:
      Fed{s, Nil{}, False{}, True{}}
    case i_none{}:
      fed0(Ev, s)

# One window event, against the screen `out` (the last layout): the next stage, the app's messages,
# whether the next event must wait for a layout, and whether the window asked to close.
def feed(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +e: Event) -> Fed<Ev>:
  feed.in(Ev, s, out, in.of(e))

# ---------- Paste ----------
#
# Bend's window sends Cmd+V as a key and no Text (see the events above), and it reads the clipboard only
# when asked (Base's Window.paste). So the shell asks, once per frame that needs it:
# - `pastes(events, mods)`: whether the frame's events hold a paste key: V going down with Cmd held and
#   neither Ctrl nor Alt (Shift may be held: Cmd+Shift+V pastes the same plain text). The modifiers
#   are read as the stage holds them before the frame (`s.mods`) and as the frame's own events move
#   them (a modifier key down or up; a window that loses the focus lets go of them all, as `win.focus`).
# - `pasted(events, mods, text)`: the frame's events with `Text{text}` after each paste key. The stage
#   inserts it as typed text (`feed`'s Text: EDIT.bend's insert, over the selection; in a one-line
#   field a line break or a tab becomes a space; a carriage return and control characters are dropped)
#   in the focused field, and nowhere when no field is focused. The key itself still goes to the
#   key_down handlers.
def paste.mods(+m: U32, +e: Event) -> U32:
  match e:
    case Key{+c, d}:
      pick(U32, is_mod(c), pick(U32, d, (m .|. mod.bit(c) : U32), (m .&. U32.not(mod.bit(c)) : U32)), m)
    case Focus{on}:
      pick(U32, on, m, 0)
    case other:
      m

def paste.is(+m: U32, +e: Event) -> Bool:
  match e:
    case Key{+c, d}:
      d && U32.is_eq(c, 118) && cmd(m) && Bool.not(ctrl(m)) && Bool.not(alt(m))
    case other:
      False{}

def pastes(es: List<&2, Event>, +m: U32) -> Bool:
  match es:
    case Nil{}:
      False{}
    case Con{+e, rest}:
      paste.is(m, e) || pastes(rest, paste.mods(m, e))

def pasted(es: List<&2, Event>, +m: U32, +text: String) -> List<&2, Event>:
  match es:
    case Nil{}:
      Nil{}
    case Con{+e, rest}:
      +tail = pasted(rest, paste.mods(m, e), text)
      Con{e, pick(List<&2, Event>, paste.is(m, e), Con{Text{text}, tail}, tail)}

# ---------- The display's scale: pixels in, points out ----------
#
# With the window's scale on (s pixels a point, 2 on a Retina display), Press, Move and Scroll
# positions and a trackpad's Scroll deltas come in pixels. The stage works in points, so the shell
# turns each event's numbers into points once, where the events enter (`points`), and everything
# after it is as at s = 1:
# - A position: the point whose s x s pixels hold the pixel the event names (the nearest whole pixel
#   to the window's F32, then divided by s rounded down, signed): pixel (2x, 2y) and (2x+1, 2y+1)
#   at s = 2 are point (x, y), as the picture painted at s shows that point there.
# - A wheel delta: the window's F32 rounded to the nearest 1/4096 px (as at s = 1), then divided by
#   s exactly: what the division leaves (0..s-1, in 1/4096 px) is kept per axis in `Px` and added to
#   the next delta, so a run of deltas scrolls their sum / s points with nothing lost (the stage keeps
#   its own fraction of a point per scroll as before). The remainder belongs to the wheel, not to a
#   scroll: at most s-1 4096ths of a pixel go on to the next scroll the wheel moves.
# - At s = 1 every number passes unchanged and nothing is kept: `points` is `in.of`.
# Bend does not say whether a Scroll came from a trackpad (precise, pixels) or a wheel (lines, which
# the window does not multiply by s): a wheel's line deltas are divided by s too (see the report).

# The scale (at least 1) and the wheel's remainders per axis, in 1/4096 px (0..s-1).
type Px is Data:
  Px{s: U32, rx: U32, ry: U32}

def px.of(+s: U32) -> Px:
  Px{U32.max(s, 1), 0, 0}

def px.scale(+p: Px) -> U32:
  match p:
    case Px{s, rx, ry}:
      s

# A signed number divided by d (at least 1), rounded down.
def fdiv(+v: U32, +d: U32) -> U32:
  pick(U32, Paint.is_neg(v), Paint.neg(((Paint.neg(v) + d - 1) / d : U32)), (v / d : U32))

# One event in points, and the remainders after it.
type Pt is Data:
  Pt{i: In, px: Px}

def pt.of(+i: In, +p: Px) -> Pt:
  match i p:
    case i_press{x, y, t, b, d} Px{+s, rx, ry}:
      Pt{i_press{fdiv(x, s), fdiv(y, s), t, b, d}, Px{s, rx, ry}}
    case i_move{x, y} Px{+s, rx, ry}:
      Pt{i_move{fdiv(x, s), fdiv(y, s)}, Px{s, rx, ry}}
    case i_scroll{x, y, dx, dy} Px{+s, rx, ry}:
      +qx = (dx + rx : U32)
      +qy = (dy + ry : U32)
      +ox = fdiv(qx, s)
      +oy = fdiv(qy, s)
      Pt{i_scroll{fdiv(x, s), fdiv(y, s), ox, oy}, Px{s, (qx - ox * s : U32), (qy - oy * s : U32)}}
    case other q:
      Pt{other, q}

def pt.in(+r: Pt) -> In:
  match r:
    case Pt{i, q}:
      i

def pt.px(+r: Pt) -> Px:
  match r:
    case Pt{i, q}:
      q

# Events as the stage reads them, in points, and the remainders after them.
type Pts is Data:
  Pts{ins: List<&2, In>, px: Px}

def ins.points(xs: List<&2, In>, +p: Px, +acc: List<&2, In>) -> Pts:
  match xs:
    case Nil{}:
      Pts{List.reverse(&2, In, acc), p}
    case Con{+i, rest}:
      +r = pt.of(i, p)
      ins.points(rest, pt.px(r), pt.in(r) <> acc)

def ins.of(es: List<&2, Event>) -> List<&2, In>:
  match es:
    case Nil{}:
      Nil{}
    case Con{+e, rest}:
      in.of(e) <> ins.of(rest)

# The window's events (in pixels when its scale is on) as the stage reads them, in points.
def points(+es: List<&2, Event>, +p: Px) -> Pts:
  ins.points(ins.of(es), p, Nil{})

# ---------- The app moves the focus ----------

# APP.bend's `focus{id}`: the focus on id, shown, a field's caret at the end of its value. An id that
# is not in the focus order (gone, disabled, a scroll) is ignored.
def focus(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +id: U32) -> Fed<Ev>:
  +fl = is_field_id(Ev, out, id)
  pick(Fed<Ev>, has(Layout.out.focus(Ev, out), id) && Bool.not(U32.is_eq(id, 0)), fed.reveal(Ev, sf.fed(Ev, refocus(Ev, s, out, id, True{}, fl, at_end(), at_end(), False{}), fl, Nil{}), out, id), fed0(Ev, pick(Stage<Ev>, U32.is_eq(id, 0), s, want(Ev, s, id))))

# ---------- What the shell tells ----------

def fld.one(+f: Fld) -> Bool:
  match f:
    case Fld{v, l, se}:
      (l <= 1 : U32)

def fld.value(+f: Fld) -> String:
  match f:
    case Fld{v, l, se}:
      v

def fld.send(+f: Fld) -> Bool:
  match f:
    case Fld{v, l, se}:
      se

def fd.of(+d: Fd, +f: Fld) -> Fd:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      +nv = fld.value(f)
      +n = Edit.len(nv)
      Fd{True{}, nv, fld.one(f), fld.send(f), pick(String, k, cm, nv), U32.min(c, n), U32.min(a, n), b, pick(U32, k && String.eq(v, nv), g, Edit.nogoal()), sx, sy}

def fd.unknown(+d: Fd) -> Fd:
  match d:
    case Fd{k, v, o, se, cm, c, a, b, g, sx, sy}:
      Fd{False{}, v, o, se, cm, c, a, b, g, sx, sy}

def sync.with(-Ev: Data, +s: Stage<Ev>, +m: Maybe<&2, Fld>) -> Stage<Ev>:
  match m:
    case None{}:
      with.fd(Ev, s, fd.unknown(s.fd(Ev, s)))
    case Some{+f}:
      +d = s.fd(Ev, s)
      +pr = s.prior(Ev, s)
      +back = s.dirty(Ev, s) && fd.known(d) && Bool.not(String.eq(fd.value(d), fld.value(f))) && Edit.same_value(pr, Edit.Ed{fld.value(f), 0, 0, False{}, 0})
      +d2 = pick(Fd, back, fd.with_ed(fd.of(d, f), pr), fd.of(d, f))
      +moved = Bool.not(fd.known(d)) || Bool.not(String.eq(fd.value(d), fd.value(d2))) || Bool.not(U32.is_eq(fd.caret(d), fd.caret(d2))) || Bool.not(U32.is_eq(fd.anchor(d), fd.anchor(d2)))
      bump(Ev, with.fd(Ev, s, d2), moved && (Bool.not(U32.is_eq(fd.caret(d), fd.caret(d2))) || Bool.not(U32.is_eq(fd.anchor(d), fd.anchor(d2))) || Bool.not(String.eq(fd.value(d), fd.value(d2)))))

# The focused field as the app holds it now (its value, lines and enterkeyhint; None when the focus
# is not a field or the shell did not find it): the stage takes the app's value (the app may have
# refused or changed what was typed, or cleared it), keeps the caret and the selection inside it, and
# from the first sync after the focus counts the value for `change`. `rev` moves when the caret or
# the value it holds changed.
def sync(-Ev: Data, +s: Stage<Ev>, +m: Maybe<&2, Fld>) -> Stage<Ev>:
  with.dirty(Ev, pick(Stage<Ev>, foc.field(s.foc(Ev, s)), sync.with(Ev, s, m), s), False{})

# Whether the stage edited a field's value since the last sync: the shell must then read the app's
# value again before the next event (the app may have refused the edit and said nothing changed).
def edited(-Ev: Data, +s: Stage<Ev>) -> Bool:
  s.dirty(Ev, s)

def so.id(+o: Layout.ScrollOut) -> U32:
  match o:
    case Layout.ScrollOut{id, vw, vh, cw, ch, ox, oy, dy}:
      id

# A scroll as the layout answered it: its offsets adopted; a scroll first seen is stuck (a stick
# scroll opens at its end), one already held stays stuck or becomes stuck at its end.
def so.state(+o: Layout.ScrollOut, +old: Maybe<&2, Layout.Scrolled>) -> Layout.Scrolled:
  match o old:
    case Layout.ScrollOut{id, vw, +vh, cw, +ch, +ox, +oy, dy} None{}:
      Layout.Scrolled{ox, oy, True{}}
    case Layout.ScrollOut{id, vw, +vh, cw, +ch, +ox, +oy, dy} Some{+sc}:
      Layout.Scrolled{ox, oy, sc.stuck(sc) || (oy >= sub0(ch, vh) : U32)}

# Whether a scroll first seen moves when it is made stuck (it is not at its end yet).
def so.jumps(+o: Layout.ScrollOut, +old: Maybe<&2, Layout.Scrolled>) -> Bool:
  match o old:
    case Layout.ScrollOut{id, vw, +vh, cw, +ch, ox, +oy, dy} None{}:
      (oy < sub0(ch, vh) : U32)
    case _ _:
      False{}

def took.scrolls(os: List<&2, Layout.ScrollOut>, +old: IMap.IMap<&2, Layout.Scrolled>, +acc: IMap.IMap<&2, Layout.Scrolled>, +jump: Bool) -> IMap.IMap<&2, Layout.Scrolled> & Bool:
  match os:
    case Nil{}:
      (acc, jump)
    case Con{+o, rest}:
      +m = IMap.find.go(Layout.Scrolled, IMap.path(so.id(o)), old)
      took.scrolls(rest, old, IMap.set(&2, Layout.Scrolled, acc, so.id(o), so.state(o, m)), jump || so.jumps(o, m))

def took.with(-Ev: Data, +s: Stage<Ev>, r: IMap.IMap<&2, Layout.Scrolled> & Bool) -> Stage<Ev>:
  match r:
    case (+m, +j):
      bump(Ev, with.scrolls(Ev, s, m), j)

# What the layout answered: each scroll's offset adopted (scrolls no longer on the screen dropped),
# the focused field's text shift, the focus dropped when its id left the focus order, the hover found
# again under the pointer (what is under it may have moved).
def first.u(+xs: List<&2, U32>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{x, rest}:
      x

def sf.stage(-Ev: Data, +r: SF<Ev>) -> Stage<Ev>:
  match r:
    case SF{st, t}:
      st

# A focus the app asked for an id the layout before did not have: given now if this layout has the id
# in its focus order (shown, a field's caret at its end), else dropped. (The change a field left then
# sends is not told: `took` tells nothing.)
def took.want(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>) -> Stage<Ev>:
  +id = s.want(Ev, s)
  +s0 = with.want0(Ev, s)
  +fl = is_field_id(Ev, out, id)
  +ok = Bool.not(U32.is_eq(id, 0)) && has(Layout.out.focus(Ev, out), id)
  pick(Stage<Ev>, ok, bump(Ev, reveal(Ev, sf.stage(Ev, refocus(Ev, s0, out, id, True{}, fl, at_end(), at_end(), False{})), out, id), True{}), s0)

def took(-Ev: Data, +s0: Stage<Ev>, +out: Layout.Out<Ev>) -> Stage<Ev>:
  +s = took.want(Ev, s0, out)
  +s1 = took.with(Ev, s, took.scrolls(Layout.out.scrolls(Ev, out), s.scrolls(Ev, s), IMap.new(&2, Layout.Scrolled), False{}))
  +f = s.foc(Ev, s1)
  +gone = Bool.not(U32.is_eq(foc.id(f), 0)) && Bool.not(has(Layout.out.focus(Ev, out), foc.id(f)))
  +covered = Bool.not(gone) && Bool.not(U32.is_eq(foc.id(f), 0)) && Bool.not(reachable(Ev, out, foc.id(f)))
  +first = first.u(Layout.out.focus(Ev, out))
  +to = pick(U32, Bool.not(U32.is_eq(first, 0)) && reachable(Ev, out, first), first, 0)
  +tofl = is_field_id(Ev, out, to)
  +s1b = pick(Stage<Ev>, covered, bump(Ev, with.fd(Ev, with.foc(Ev, s1, Foc{to, foc.shown(f), tofl, foc.win(f)}), fd.fresh(at_end(), at_end(), False{})), True{}), s1)
  +s2 = pick(Stage<Ev>, gone, bump(Ev, with.fd(Ev, with.foc(Ev, s1b, Foc{0, False{}, False{}, foc.win(f)}), fd0()), True{}), with.fd(Ev, s1b, fd.with_shift(s.fd(Ev, s1b), Layout.out.shift_x(Ev, out), Layout.out.shift_y(Ev, out))))
  +p = s.ptr(Ev, s2)
  pick(Stage<Ev>, ptr.in(p), with.ptr(Ev, s2, Ptr{ptr.x(p), ptr.y(p), True{}, ptr.buttons(p), first_id(Ev, hits(Ev, out, ptr.x(p), ptr.y(p))), ptr.press(p)}), s2)

# ---------- The app sends a scroll to its end ----------

# The scroll with this id (one the stage holds: on the screen at the last layout) goes to its end at
# the next layout: it is marked stuck, which a `stick` scroll's layout reads as "at the end" (LAYOUT.bend
# puts a stuck stick scroll at content - viewport, a virtual one at the end of all its rows, measured or
# estimated, without a large offset); it stays stuck, following new content, until the person scrolls
# it away. Its offset is also asked at the far end, which a scroll that is not `stick` is clamped to (a
# virtual one then to the end as estimated). Any other id: nothing. `rev` moves: the next draw lays out.
def to_end(-Ev: Data, +s: Stage<Ev>, +id: U32) -> Stage<Ev>:
  +m = IMap.find.go(Layout.Scrolled, IMap.path(id), s.scrolls(Ev, s))
  pick(Stage<Ev>, Maybe.is_some(&2, Layout.Scrolled, m), bump(Ev, with.rem(Ev, with.scrolls(Ev, s, IMap.set(&2, Layout.Scrolled, s.scrolls(Ev, s), id, Layout.Scrolled{sc.x(IMap.at(Layout.Scrolled, Layout.scroll0(), s.scrolls(Ev, s), id)), 2147483647, True{}})), IMap.del(&2, Layout.Scrolled, s.rem(Ev, s), id)), True{}), s)

# ---------- A scroll's place, read and set by the app ----------

# Where a scroll shows, in a form that survives a relayout and a change of content:
# - place_end: at its end (a chat at its latest line); set again, it goes to the end (stuck, for a
#   `stick` scroll) whatever the content then is;
# - place_row: a virtual list's row at the view's top, by its part key, and how far into it the view
#   starts (LAYOUT.bend's anchor), with the offset in pixels for when that row is gone;
# - place_px: a plain scroll's offset in pixels (x, y).
type Place is Data:
  place_end{}
  place_row{key: U32, dy: U32, x: U32, y: U32}
  place_px{x: U32, y: U32}

def so.find(os: List<&2, Layout.ScrollOut>, +id: U32) -> Maybe<&2, Layout.ScrollOut>:
  match os:
    case Nil{}:
      None{}
    case Con{+o, rest}:
      pick(Maybe<&2, Layout.ScrollOut>, U32.is_eq(so.id(o), id), Some{o}, so.find(rest, id))

def place.vs(-Ev: Data, +m: Maybe<&2, Layout.VS<Ev>>, +x: U32, +y: U32) -> Place:
  match m:
    case Some{Layout.VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, +ak, +aok, +ad, oy}}:
      pick(Place, aok, place_row{ak, ad, x, y}, place_px{x, y})
    case _:
      place_px{x, y}

def place.of(-Ev: Data, +m: Maybe<&2, Layout.ScrollOut>, +out: Layout.Out<Ev>, +id: U32) -> Maybe<&2, Place>:
  match m:
    case None{}:
      None{}
    case Some{Layout.ScrollOut{i, vw, +vh, cw, +ch, +ox, +oy, dy}}:
      +end = (ch > vh : U32) && (oy >= sub0(ch, vh) : U32)
      Some{pick(Place, end, place_end{}, place.vs(Ev, IMap.find.go(Layout.VS<Ev>, IMap.path(id), Layout.cache.panes(Ev, Layout.out.cache(Ev, out))), ox, oy))}

# Where the scroll with this id shows on the screen `out` (the last layout); None when it is not there.
# A scroll whose content fits its view is not "at its end": it reads as its offset (0).
def place(-Ev: Data, +s: Stage<Ev>, +out: Layout.Out<Ev>, +id: U32) -> Maybe<&2, Place>:
  place.of(Ev, so.find(Layout.out.scrolls(Ev, out), id), out, id)

# The index of the row with this key in a virtual list's chunks (4294967295: none).
def rows.index(-Ev: Data, rs: List<&2, Layout.Row<Ev>>, +key: U32, +i: U32) -> U32:
  match rs:
    case Nil{}:
      4294967295
    case Con{Layout.Row{mid, +k, v, h, w, m, e}, rest}:
      pick(U32, U32.is_eq(k, key), i, rows.index(Ev, rest, key, (i + 1 : U32)))

def chunks.index(-Ev: Data, cs: List<&2, Layout.Chunk<Ev>>, +key: U32, +i: U32) -> U32:
  match cs:
    case Nil{}:
      4294967295
    case Con{Layout.Chunk{+n, hs, nu, rs}, rest}:
      +j = rows.index(Ev, rs, key, i)
      pick(U32, U32.is_eq(j, 4294967295), chunks.index(Ev, rest, key, (i + n : U32)), j)

# The virtual list anchored on the row with this key, `dy` into it, the offset asked being `y`: the next
# layout finds that row by key (where it is then: rows above it may have come or gone) and puts the
# view's top at its top + dy (LAYOUT.bend's anchor rule). A key that is not in the list now keeps its
# index unknown: a list whose rows change finds it by key, one whose rows stay shows the offset `y`.
def vs.anchor(-Ev: Data, +v: Layout.VS<Ev>, +key: U32, +dy: U32, +y: U32) -> Layout.VS<Ev>:
  match v:
    case Layout.VS{g, p, n, +cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      Layout.VS{g, p, n, cs, est, ms, mc, r0, r1, cw, chunks.index(Ev, cs, key, 0), key, True{}, dy, y}

def cache.anchor.in(-Ev: Data, +m: Maybe<&2, Layout.VS<Ev>>, +pn: IMap.IMap<&2, Layout.VS<Ev>>, +id: U32, +key: U32, +dy: U32, +y: U32) -> IMap.IMap<&2, Layout.VS<Ev>>:
  match m:
    case None{}:
      pn
    case Some{+v}:
      IMap.set(&2, Layout.VS<Ev>, pn, id, vs.anchor(Ev, v, key, dy, y))

def cache.anchor(-Ev: Data, +c: Layout.Cache<Ev>, +id: U32, +key: U32, +dy: U32, +y: U32) -> Layout.Cache<Ev>:
  match c:
    case Layout.Cache{g, pa, +pn, gl}:
      Layout.Cache{g, pa, cache.anchor.in(Ev, IMap.find.go(Layout.VS<Ev>, IMap.path(id), pn), pn, id, key, dy, y), gl}

# A stage with a layout cache, as `place.set` gives them back.
type Kept<-Ev: Data> is Data:
  Kept{stage: Stage<Ev>, cache: Layout.Cache<Ev>}

def place.px(-Ev: Data, +s: Stage<Ev>, +id: U32, +x: U32, +y: U32) -> Stage<Ev>:
  bump(Ev, with.rem(Ev, with.scrolls(Ev, s, IMap.set(&2, Layout.Scrolled, s.scrolls(Ev, s), id, Layout.Scrolled{x, y, False{}})), IMap.del(&2, Layout.Scrolled, s.rem(Ev, s), id)), True{})

def place.put(-Ev: Data, +p: Place, +s: Stage<Ev>, +c: Layout.Cache<Ev>, +id: U32) -> Kept<Ev>:
  match p:
    case place_end{}:
      Kept{to_end(Ev, s, id), c}
    case place_px{+x, +y}:
      Kept{place.px(Ev, s, id, x, y), c}
    case place_row{+key, +dy, +x, +y}:
      Kept{place.px(Ev, s, id, x, y), cache.anchor(Ev, c, id, key, dy, y)}

# The scroll with this id put at a place read before (`place`), applied at the next layout: at its end,
# on the same row of a virtual list (found by key in the content then, `dy` into it), or at the offset
# (clamped by the layout). An id the stage does not hold (no such scroll on the screen at the last
# layout) changes nothing.
def place.set(-Ev: Data, +s: Stage<Ev>, +c: Layout.Cache<Ev>, +id: U32, +p: Place) -> Kept<Ev>:
  +known = Maybe.is_some(&2, Layout.Scrolled, IMap.find.go(Layout.Scrolled, IMap.path(id), s.scrolls(Ev, s)))
  pick(Kept<Ev>, known, place.put(Ev, p, s, c, id), Kept{s, c})

def kept.stage(-Ev: Data, +k: Kept<Ev>) -> Stage<Ev>:
  match k:
    case Kept{s, c}:
      s
