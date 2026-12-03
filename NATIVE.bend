# Native: Bend-UI in a window Bend opens. The shell joins the input stage (STAGE.bend), the layout
# (LAYOUT.bend) and the painter (PAINT.bend), and a window loop written by hand drives it. Its `main`
# is a gallery of the kit's components (KIT.bend, KIT_CHAT.bend).
#
#   bend NATIVE.bend -o native            from BU (the fonts are read from ./fonts)
#   ./native [dark] [frames N]            the gallery in a window (Esc does nothing: the close button quits)
#   ./native shot SCRIPT DIR [dark]       a script of events played headlessly, a BMP per step in DIR
#   ./native bench                        timings of the pure steps
#   shot and bench take `scale N`         drawn at N pixels a point (headless; a window asks its own)
#
# ---------- The shell ----------
#
# A `Shell` holds the stage, the layout's cache, the last `Out` (what is on the screen), the events
# waiting for a layout, and what the last picture showed. Two pure steps:
#
#   r = Native.input(Ev, shell, events)      In{shell, told, close}: the stage fed with the frame's events
#   d = Native.draw(~St, ~Ev, ~part, st, root, pen, colors, changed, shell, old_image)   Drawn{shell, image}
#
# input feeds the events in order; after one that changed a field's value or put the focus on a field
# (STAGE.bend's `wait`), the rest wait in the shell for the next frame: they are fed after the app took
# the new value and the screen was laid out again, so every edit reads the Para of the value it edits
# (at most one frame later; such bursts are rare: an input method's long commit, keys faster than a
# frame).
#
# draw lays out when the app says its state changed (`changed`), when the stage changed what the layout
# draws (hover, press, the focus shown, its `rev`: the caret, a scroll, the window's focus), or the
# last layout asked to be called again (`out.again`); the layout is called again, at most three times
# in all, while what the stage took from it moved what is drawn (a scroll first seen is stuck, the hover
# under a scrolled list). Then it repaints by this rule:
# - nothing changed: the SAME image is handed back untouched, with no layout and no paint;
# - only hover, press or the focus shown changed (no app change, no `rev` move, every scroll's offset
#   and size and the screen's size as before): `Paint.patch` over the union of the ink of the ids whose
#   state changed, in the old and the new screen (LAYOUT.bend's `ink`: everything painted for the node,
#   its ring, its text's ink past its box, its children, cut by the clips around it, so a ring whose
#   box is clipped away but which shows is counted). VIEW.bend promises a state never moves a pixel
#   and LAYOUT.bend that a layer anchored to a box does not move with its state, so the pixels outside
#   that ink are the same. The shot scripts and the fuzzers (build/p10) compare every picture with
#   `Paint.frame` of the same items. A hover moving between ids that have no hover look is patched for
#   nothing (its pixels do not change): telling that cheaply would need the display list compared over
#   the ink, which costs about what the patch of that small area costs, so it is not done;
# - anything else (an app change, typing, the caret, a scroll): `Paint.frame`.
#
# The focused field. Its value lives in the app; the spot the layout leaves for a field carries no value,
# no `lines`, no attributes. So draw finds the focused field in the view (`field.find`: the view's tree
# with its parts asked for, but not the parts of a scroll, which are a virtual list's rows: a field in a
# virtual row is not found and takes no keys) and hands the stage its value, its lines and whether it
# carries enterkeyhint="send" (`Stage.sync`), when the app changed, when the stage edited the value since
# the last sync (`Stage.edited`: the app may have refused the edit and said nothing changed), or when
# the stage does not know the field yet.
#
# ---------- Scale ----------
#
# `scaled(Ev, shell, s)` sets how many pixels a point is (1 at `shell0`; 2 on a Retina display once
# Bend's window can give them, see `window_scale`). The stage, the layout's spots, hit tests, focus
# order, scroll offsets and `ink` stay in points (LAYOUT.bend's "Scale"); only the picture is in
# pixels: `draw` lays out with `Layout.env.scaled(env, s)` and paints a w·s by h·s image (`Paint.frame`
# and `Paint.patch` at that size), and a state change patches its ids' ink × s. The window's events
# come in pixels when its scale is on: `input` turns them into points where they enter (STAGE.bend's
# `points`: positions divided by s rounded down, wheel deltas divided by s exactly, the remainder kept
# for the next delta), so the stage reads points. A change of s lays out again and paints a whole
# frame; the same s changes nothing. At s = 1 every step is what it was before the scale existed.
#
# ---------- The loop ----------
#
# `run` is a generic window loop, a template: it opens the window, then each frame shows the picture
# and takes the events (`Window.frame`, which hands the same image back), feeds them (`input`), hands
# the app the messages and lets it do its own IO for the frame (`~tick`: a chat pumps its socket here
# and feeds what came to its update), moves the focus if the app asked, and draws. A frame with no
# events and no change shows the same image again. An app that wants another shape writes the same loop
# around `input` and `draw` (see `run.turn`).
#
#   tick(told, st) -> IO(Turn{st, changed, focus, quit})
#     told:    the messages, each Told{msg, input}: update(msg) when input is None, else
#              update(on_input(msg, input)), as on the web
#     changed: whether the state changed (anything the view shows); False skips the layout
#     focus:   an id to move the focus to (APP.bend's focus{id}), 0 for none
#     quit:    close the window and end
#
# `run` needs the app's state as `Data` (the layout reads it through `part`) and holds it in its own
# continuations. An app whose state is not Data (it holds a socket, a Type) or is too wide for a native
# def (Bend's 247 words: box it in a recursive type) writes the same loop itself around `input`,
# `draw` and `focus`, keeping in Data only what its view and parts read (UniiBots's main.bend does):
#
#   def loop(fuel: Nat, window: Window, image: Image, shell: Shell<Ev>, app: App) -> IO(Unit):
#     match fuel:
#       case 0n:
#         Window.close(window)
#       case 1n+f:
#         IO.bind(Window & Image & List<Event>, Unit, Window.frame(window, image), shown => turn(shown, shell, app, w => i => sh => a => loop(f, w, i, sh, a)))
#
#   turn((window, image, events), shell, app, rest):
#     In{shell1, told, closing} = Native.input(Ev, shell, Native.events.data(events))
#     app1 <- the app applies `told` (update, or update(on_input(msg, input))), pumps its own IO
#     shell2 = Native.focus(Ev, shell1, id) for each focus{id} it asked for
#     Drawn{shell3, image2} = Native.draw(~St, ~Ev, ~part, view_state(app1), view(app1), pen, colors,
#                                        changed, shell2, image)
#     closing or quit: Window.close(window); else rest(window, image2, shell3, app1)
#
# (`turn` is written as defs above `loop` taking `rest` as a continuation: Bend allows no mutual
# recursion.) `changed` must be True whenever anything the view shows changed.
#
# Limits now:
# - The window is fixed in size (Bend's window cannot be resized) and drawn at 1x: Bend 2.0.40 cannot
#   give a window more pixels than points; `window_scale` is the one place that changes when it can.
# - No cursor shapes, no IME composition drawn, no caret blinking (Bend gaps or v1).
# - The clipboard is the app's loop's: for a paste it asks Bend's Window.paste when STAGE's `pastes`
#   says so and feeds STAGE's `pasted` events; for a copy or a cut it reads `clip` after the frame,
#   calls Bend's Window.copy and then `clip_took`. `run` below does neither.

import Base
import ./Web.bend as Web
import ./TOKENS.bend as T
import ./FACE.bend as Face
import ./PAINT.bend as Paint
import ./VIEW.bend as View
import ./TEXT.bend as Text
import ./IMAP.bend as IMap
import ./LAYOUT.bend as Layout
import ./STAGE.bend as Stage
import ./SHOT.bend as Shot
import ./UI.bend as Ui
import ./LOOK.bend as Look
import ./LOOK_CHAT.bend as LC
import ./KIT.bend as Kit
import ./KIT_CHAT.bend as KC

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

def is_none(-A: Data, +m: Maybe<&2, A>) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{x}:
      False{}

def slt(+a: U32, +b: U32) -> Bool:
  Paint.lt_signed(a, b)

# ---------- The shell ----------

# ph, pp, pf: the hover, press and focus shown of the last picture; prev: the stage's rev then; how:
# what the last draw did (0 the same image, 1 a patch, 2 a whole frame) and the area it patched.
type Shell<-Ev: Data> is Data:
  Shell{stage: Stage.Stage<Ev>, cache: Layout.Cache<Ev>, out: Maybe<&2, Layout.Out<Ev>>, ff: Text.Fbox, w: U32, h: U32, pending: List<&2, Stage.In>, later: List<&2, Stage.Told<Ev>>, ph: U32, pp: U32, pf: U32, prev: U32, how: U32, area: Paint.Area, px: Stage.Px}

# A shell for a window of w by h, with the loaded fonts (in a box: `Text.fbox{fonts}`, or
# `Text.fbox{Face.on_dark(fonts)}` for a dark screen).
def shell0(-Ev: Data, +ff: Text.Fbox, +w: U32, +h: U32) -> Shell<Ev>:
  Shell{Stage.stage0(Ev), Layout.cache0(Ev), None{}, ff, w, h, Nil{}, Nil{}, 0, 0, 0, 0, 0, Paint.Area{0, 0, 0, 0}, Stage.px.of(1)}

def sh.stage(-Ev: Data, +s: Shell<Ev>) -> Stage.Stage<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      st

def sh.out(-Ev: Data, +s: Shell<Ev>) -> Maybe<&2, Layout.Out<Ev>>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      o

def sh.pending(-Ev: Data, +s: Shell<Ev>) -> List<&2, Stage.In>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      pe

def sh.how(-Ev: Data, +s: Shell<Ev>) -> U32:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      hw

def sh.area(-Ev: Data, +s: Shell<Ev>) -> Paint.Area:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      ar

def sh.px(-Ev: Data, +s: Shell<Ev>) -> Stage.Px:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      sp

# The display's scale the shell draws at: how many pixels a point is (1 at `shell0`).
def sh.scale(-Ev: Data, +s: Shell<Ev>) -> U32:
  Stage.px.scale(sh.px(Ev, s))

def scaled.go(-Ev: Data, +same: Bool, +s: Shell<Ev>, +k: U32) -> Shell<Ev>:
  match same:
    case True{}:
      s
    case False{}:
      match s:
        case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
          Shell{Stage.bump(Ev, st, True{}), c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, Stage.px.of(k)}

# The shell at the display's scale k (pixels a point, 0 read as 1; see "Scale" in the header). The same
# k as now: the shell as it is (so the loop may ask every frame for nothing). Another: the next draw
# lays out again and paints a whole frame of w·k by h·k, and the wheel's kept remainders are dropped
# (less than 1/4096 of a point).
def scaled(-Ev: Data, +s: Shell<Ev>, +k: U32) -> Shell<Ev>:
  scaled.go(Ev, U32.is_eq(sh.scale(Ev, s), U32.max(k, 1)), s, k)

# The display list on the screen now (empty before the first draw).
def out.items(-Ev: Data, +m: Maybe<&2, Layout.Out<Ev>>) -> List<&2, Paint.Item>:
  match m:
    case None{}:
      Nil{}
    case Some{o}:
      Layout.laid.items(Ev, Layout.out.laid(Ev, o))

def sh.items(-Ev: Data, +s: Shell<Ev>) -> List<&2, Paint.Item>:
  out.items(Ev, sh.out(Ev, s))

def sh.with_stage(-Ev: Data, +s: Shell<Ev>, +x: Stage.Stage<Ev>) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{x, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

# The box of a mark, field or scroll on the screen now (scripts aim at it).
def out.box(-Ev: Data, +m: Maybe<&2, Layout.Out<Ev>>, +id: U32) -> Maybe<&2, Layout.Abs<Ev>>:
  match m:
    case None{}:
      None{}
    case Some{o}:
      Layout.find(Ev, Layout.out.laid(Ev, o), id)

def sh.box(-Ev: Data, +s: Shell<Ev>, +id: U32) -> Maybe<&2, Layout.Abs<Ev>>:
  out.box(Ev, sh.out(Ev, s), id)

# ---------- input ----------

type In<-Ev: Data> is Data:
  In{shell: Shell<Ev>, told: List<&2, Stage.Told<Ev>>, close: Bool}

type Fold<-Ev: Data> is Data:
  Fold{stage: Stage.Stage<Ev>, told: List<&2, Stage.Told<Ev>>, rest: List<&2, Stage.In>, close: Bool}

def fed.told(-Ev: Data, +f: Stage.Fed<Ev>) -> List<&2, Stage.Told<Ev>>:
  match f:
    case Stage.Fed{st, t, wt, cl}:
      t

def fed.wait(-Ev: Data, +f: Stage.Fed<Ev>) -> Bool:
  match f:
    case Stage.Fed{st, t, wt, cl}:
      wt

def fed.close(-Ev: Data, +f: Stage.Fed<Ev>) -> Bool:
  match f:
    case Stage.Fed{st, t, wt, cl}:
      cl

# Feeds the events in order until one asks to wait for a layout (the rest are kept).
def fold(-Ev: Data, +es: List<&2, Stage.In>, +s: Stage.Stage<Ev>, +out: Layout.Out<Ev>, +acc: List<&2, Stage.Told<Ev>>, +cl: Bool, +stop: Bool) -> Fold<Ev>:
  match es stop:
    case _ True{}:
      Fold{s, acc, es, cl}
    case Nil{} False{}:
      Fold{s, acc, Nil{}, cl}
    case Con{+e, +rest} False{}:
      +f = Stage.feed.in(Ev, s, out, e)
      fold(Ev, rest, Stage.fed.stage(Ev, f), out, cat(Stage.Told<Ev>, acc, fed.told(Ev, f)), cl || fed.close(Ev, f), fed.wait(Ev, f))

def has_close(es: List<&2, Stage.In>) -> Bool:
  match es:
    case Nil{}:
      False{}
    case Con{Stage.i_close{}, rest}:
      True{}
    case Con{e, rest}:
      has_close(rest)

def input.fin(-Ev: Data, +f: Fold<Ev>, +s: Shell<Ev>) -> In<Ev>:
  match f s:
    case Fold{s2, t, rest, cl} Shell{st, c, o2, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      In{Shell{s2, c, o2, ff, w, h, rest, Nil{}, ph, pp, pf, pv, hw, ar, sp}, cat(Stage.Told<Ev>, la, t), cl}

def input.with(-Ev: Data, +o: Maybe<&2, Layout.Out<Ev>>, +s: Shell<Ev>, +es: List<&2, Stage.In>) -> In<Ev>:
  match o s:
    case None{} Shell{st, c, o2, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      In{Shell{st, c, o2, ff, w, h, es, Nil{}, ph, pp, pf, pv, hw, ar, sp}, la, has_close(es)}
    case Some{+out} Shell{st, c, o2, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      input.fin(Ev, fold(Ev, es, st, out, Nil{}, False{}, False{}), Shell{st, c, o2, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp})

def input.pts(-Ev: Data, +p: Stage.Pts, +s: Shell<Ev>) -> In<Ev>:
  match p s:
    case Stage.Pts{ins, q} Shell{st, c, +o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      input.with(Ev, o, Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, q}, cat(Stage.In, pe, ins))

# The frame's events fed to the stage, after those still waiting from the frame before: the shell,
# the app's messages in order, and whether the window asked to close. This is where the window's
# events enter: they are turned into points here (STAGE.bend's `points`: pixels / the shell's scale,
# exact; at scale 1 unchanged), and everything after reads points.
def input(-Ev: Data, +s: Shell<Ev>, +events: List<&2, Event>) -> In<Ev>:
  input.pts(Ev, Stage.points(events, sh.px(Ev, s)), s)

def focus.with(-Ev: Data, +f: Stage.Fed<Ev>, +s: Shell<Ev>) -> Shell<Ev>:
  match f s:
    case Stage.Fed{s2, t, wt, cl} Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{s2, c, o, ff, w, h, pe, cat(Stage.Told<Ev>, la, t), ph, pp, pf, pv, hw, ar, sp}

# The fonts (and so the ground text is lifted for) the next draws use: a theme switch at runtime
# passes `Text.fbox{fonts}` for a light screen, `Text.fbox{Face.on_dark(fonts)}` for a dark one, with
# the theme's pen and colors to `draw`. The next draw lays out again and paints the whole frame.
def ground(-Ev: Data, +s: Shell<Ev>, +ff: Text.Fbox) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, f0, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{Stage.bump(Ev, st, True{}), c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

# The app sends the scroll with this id to its end (a chat after the person sent a message): at the
# next draw it is at its end and, a `stick` scroll, stuck there following new content until the person
# scrolls away (STAGE.bend's `to_end`). An id that is no scroll on the screen: nothing. It counts as a
# change: the next draw lays out and paints the frame.
# The text a copy or a cut asked to put on the clipboard (STAGE's `clip`; None: none), and the shell
# once the app's loop wrote it there (Base's Window.copy).
def clip(-Ev: Data, +s: Shell<Ev>) -> Maybe<&2, String>:
  Stage.clip(Ev, sh.stage(Ev, s))

def clip_put(-Ev: Data, +s: Shell<Ev>, +text: String) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{Stage.clip.put(Ev, st, text), c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

def clip_took(-Ev: Data, +s: Shell<Ev>) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{Stage.clip.took(Ev, st), c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

def to_end(-Ev: Data, +s: Shell<Ev>, +id: U32) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{Stage.to_end(Ev, st, id), c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

# Where the scroll with this id shows (STAGE.bend's `Place`: at its end, a virtual list's top row by key
# and how far into it, or a plain scroll's offset); None when it was not on the screen at the last draw.
# The app keeps it (a Bot's conversation when the person switches Bots) and gives it back to `put_place`.
def place(-Ev: Data, +s: Shell<Ev>, +id: U32) -> Maybe<&2, Stage.Place>:
  match s:
    case Shell{st, c, None{}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      None{}
    case Shell{+st, c, Some{+o}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Stage.place(Ev, st, o, id)

def kept.shell(-Ev: Data, +k: Stage.Kept<Ev>, +s: Shell<Ev>) -> Shell<Ev>:
  match k s:
    case Stage.Kept{st2, c2} Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{st2, c2, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}

# The scroll with this id put back at a place `place` read, at the next draw (clamped; at the end it
# stays at the end; a virtual list's row found by its key in the content then). An id that was no
# scroll on the screen at the last draw: nothing. It counts as a change: the next draw lays out.
def put_place(-Ev: Data, +s: Shell<Ev>, +id: U32, +p: Stage.Place) -> Shell<Ev>:
  match s:
    case Shell{+st, +c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      kept.shell(Ev, Stage.place.set(Ev, st, c, id, p), s)

# The app moves the focus (APP.bend's focus{id}); the field it leaves sends its change with the next
# frame's messages.
def focus(-Ev: Data, +s: Shell<Ev>, +id: U32) -> Shell<Ev>:
  match s:
    case Shell{st, c, None{}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{Stage.want(Ev, st, id), c, None{}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}
    case Shell{st, c, Some{+o}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      focus.with(Ev, Stage.focus(Ev, st, o, id), Shell{st, c, Some{o}, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp})

# ---------- The focused field, from the view ----------

def send.attr(-Ev: Data, as: List<&2, Web.Attr<Ev>>) -> Bool:
  Kit.attr.is(Ev, as, "enterkeyhint", "send")

# The view's nodes but the parts (a scroll's parts are a virtual list's rows: not asked for).
def no_parts(-Ev: Data, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{View.part{k, v}, rest}:
      no_parts(Ev, rest)
    case Con{View.mark{i, View.part{k, v}}, rest}:
      no_parts(Ev, rest)
    case Con{n, rest}:
      n <> no_parts(Ev, rest)

# The field with native id `id` in the view: its value, lines and enterkeyhint send. `d` bounds the
# parts, marks and layers walked through.
def field.find(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, +ns: List<&2, View.Node<Ev>>, +st: St, +id: U32) -> Maybe<&2, Stage.Fld>:
  match d ns:
    case _ Nil{}:
      None{}
    case 0n _:
      None{}
    case 1n+e Con{View.el{t, a, l, ks}, rest}:
      Maybe.or(&2, Stage.Fld, field.find(~St, ~Ev, ~part, d, ks, st, id), field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{View.field{t, +a, l, +i, +v, h, +n}, rest}:
      pick(Maybe<&2, Stage.Fld>, U32.is_eq(i, id), Some{Stage.Fld{v, n, send.attr(Ev, a)}}, field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{View.scroll{t, a, l, i, ax, sk, ks}, rest}:
      Maybe.or(&2, Stage.Fld, field.find(~St, ~Ev, ~part, e, no_parts(Ev, ks), st, id), field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{View.layer{z, at, kid}, rest}:
      Maybe.or(&2, Stage.Fld, field.find(~St, ~Ev, ~part, e, [kid], st, id), field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{View.mark{i, kid}, rest}:
      Maybe.or(&2, Stage.Fld, field.find(~St, ~Ev, ~part, e, [kid], st, id), field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{View.part{k, v}, rest}:
      Maybe.or(&2, Stage.Fld, field.find(~St, ~Ev, ~part, e, [part(st, k)], st, id), field.find(~St, ~Ev, ~part, d, rest, st, id))
    case 1n+e Con{x, rest}:
      field.find(~St, ~Ev, ~part, d, rest, st, id)

# ---------- draw ----------

type Drawn<-Ev: Data> is Data:
  Drawn{shell: Shell<Ev>, image: Image}

type LS<-Ev: Data> is Data:
  LS{stage: Stage.Stage<Ev>, out: Layout.Out<Ev>}

# The stage's part of the environment, as numbers: rev, hover, press, focus shown.
def sig(-Ev: Data, +s: Stage.Stage<Ev>) -> List<&2, U32>:
  [Stage.rev(Ev, s), Stage.hover(Ev, s), Stage.press(Ev, s), Stage.shown(Ev, s)]

def u32s.eq(xs: List<&2, U32>, +ys: List<&2, U32>) -> Bool:
  Layout.u32s_eq(xs, ys)

def lay.more(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +fuel: Nat, +done: Bool, +st: St, +root: View.Node<Ev>, +pen: View.Pen, +colors: Layout.Colors, +ff: Text.Fbox, +w: U32, +h: U32, +sc: U32, +s: Stage.Stage<Ev>, +out: Layout.Out<Ev>) -> LS<Ev>:
  match fuel done:
    case _ True{}:
      LS{s, out}
    case 0n False{}:
      LS{s, out}
    case 1n+f False{}:
      +out2 = Layout.layout(~St, ~Ev, ~part, st, root, pen, Layout.env.scaled(Stage.env(Ev, s, Text.unbox(ff), w, h, colors), sc), Layout.out.cache(Ev, out))
      +s2 = Stage.took(Ev, s, out2)
      lay.more(~St, ~Ev, ~part, f, u32s.eq(sig(Ev, s), sig(Ev, s2)) && Bool.not(Layout.out.again(Ev, out2)), st, root, pen, colors, ff, w, h, sc, s2, out2)

# Layout (in points, painted at the scale sc), then the stage takes what it answered; again (three
# layouts in all at most) while that moved what is drawn or the layout asked for it.
def lay(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +st: St, +root: View.Node<Ev>, +pen: View.Pen, +colors: Layout.Colors, +ff: Text.Fbox, +w: U32, +h: U32, +sc: U32, +s: Stage.Stage<Ev>, +cache: Layout.Cache<Ev>) -> LS<Ev>:
  +out = Layout.layout(~St, ~Ev, ~part, st, root, pen, Layout.env.scaled(Stage.env(Ev, s, Text.unbox(ff), w, h, colors), sc), cache)
  +s2 = Stage.took(Ev, s, out)
  lay.more(~St, ~Ev, ~part, 2n, u32s.eq(sig(Ev, s), sig(Ev, s2)) && Bool.not(Layout.out.again(Ev, out)), st, root, pen, colors, ff, w, h, sc, s2, out)

def so.sig(os: List<&2, Layout.ScrollOut>) -> List<&2, U32>:
  match os:
    case Nil{}:
      Nil{}
    case Con{Layout.ScrollOut{id, vw, vh, cw, ch, ox, oy, dy}, rest}:
      id <> vw <> vh <> cw <> ch <> ox <> oy <> so.sig(rest)

# Whether two screens differ only by states: the same size and every scroll the same.
def same_frame(-Ev: Data, +a: Layout.Out<Ev>, +b: Layout.Out<Ev>) -> Bool:
  +la = Layout.out.laid(Ev, a)
  +lb = Layout.out.laid(Ev, b)
  U32.is_eq(Layout.laid.w(Ev, la), Layout.laid.w(Ev, lb)) && U32.is_eq(Layout.laid.h(Ev, la), Layout.laid.h(Ev, lb)) && u32s.eq(so.sig(Layout.out.scrolls(Ev, a)), so.sig(Layout.out.scrolls(Ev, b)))

# An area being gathered: x0, y0, x1, y1 (signed), and whether it holds anything.
type Acc is Data:
  Acc{x0: U32, y0: U32, x1: U32, y1: U32, any: Bool}

def acc.box(+a: Acc, +bx0: U32, +by0: U32, +bx1: U32, +by1: U32) -> Acc:
  match a:
    case Acc{+x0, +y0, +x1, +y1, +any}:
      pick(Acc, any, Acc{pick(U32, slt(bx0, x0), bx0, x0), pick(U32, slt(by0, y0), by0, y0), pick(U32, slt(x1, bx1), bx1, x1), pick(U32, slt(y1, by1), by1, y1), True{}}, Acc{bx0, by0, bx1, by1, True{}})

# The area with a node's ink added (LAYOUT.bend's `ink`: everything painted for it, its ring, its
# text's ink past its box, its children, cut by the clips around it; None: nothing of it shows).
def acc.add(-Ev: Data, +a: Acc, +m: Maybe<&2, Layout.Rect>) -> Acc:
  match m:
    case None{}:
      a
    case Some{Layout.Rect{+x, +y, +w, +h}}:
      acc.box(a, x, y, (x + w : U32), (y + h : U32))

def acc.id.if(-Ev: Data, +go: Bool, +a: Acc, +old: U32, +new: U32, +lo: Layout.Laid<Ev>, +ln: Layout.Laid<Ev>) -> Acc:
  match go:
    case False{}:
      a
    case True{}:
      acc.add(Ev, acc.add(Ev, acc.add(Ev, acc.add(Ev, a, Layout.ink(Ev, lo, old)), Layout.ink(Ev, ln, old)), Layout.ink(Ev, lo, new)), Layout.ink(Ev, ln, new))

def acc.id(-Ev: Data, +a: Acc, +old: U32, +new: U32, +lo: Layout.Laid<Ev>, +ln: Layout.Laid<Ev>) -> Acc:
  acc.id.if(Ev, Bool.not(U32.is_eq(old, new)), a, old, new, lo, ln)

def acc.area(+a: Acc) -> Paint.Area:
  match a:
    case Acc{+x0, +y0, +x1, +y1, any}:
      Paint.Area{x0, y0, (x1 - x0 : U32), (y1 - y0 : U32)}

# An area in points as the pixels it covers at the scale s (x, y signed).
def area.px(+a: Paint.Area, +s: U32) -> Paint.Area:
  match a:
    case Paint.Area{+x, +y, +w, +h}:
      Paint.Area{(x * s : U32), (y * s : U32), (w * s : U32), (h * s : U32)}

# The pixels a change of hover, press and focus shown repaints, from the old screen `lo` to the new
# `ln` (the ids before, the ids after): the union of those ids' ink in both screens (points), times
# the scale s. None of them changed: nothing (`acc.any` False).
def states.acc(-Ev: Data, +ph: U32, +h: U32, +pp: U32, +p: U32, +pf: U32, +f: U32, +lo: Layout.Laid<Ev>, +ln: Layout.Laid<Ev>) -> Acc:
  acc.id(Ev, acc.id(Ev, acc.id(Ev, Acc{0, 0, 0, 0, False{}}, ph, h, lo, ln), pp, p, lo, ln), pf, f, lo, ln)

def states.area(-Ev: Data, +ph: U32, +h: U32, +pp: U32, +p: U32, +pf: U32, +f: U32, +lo: Layout.Laid<Ev>, +ln: Layout.Laid<Ev>, +s: U32) -> Paint.Area:
  area.px(acc.area(states.acc(Ev, ph, h, pp, p, pf, f, lo, ln)), s)

def acc.any(+a: Acc) -> Bool:
  match a:
    case Acc{x0, y0, x1, y1, any}:
      any

type Painted is Data:
  Painted{image: Image, how: U32, area: Paint.Area}

def paint.patch(+any: Bool, +w: U32, +h: U32, +bg: U32, +items: List<&2, Paint.Item>, +ar: Paint.Area, +old: Image) -> Painted:
  match any:
    case False{}:
      Painted{old, 0, ar}
    case True{}:
      Painted{Paint.patch(w, h, bg, items, ar, old), 1, ar}

def paint.by(+full: Bool, +any: Bool, +w: U32, +h: U32, +bg: U32, +items: List<&2, Paint.Item>, +ar: Paint.Area, +old: Image) -> Painted:
  match full:
    case True{}:
      Painted{Paint.frame(w, h, bg, items), 2, Paint.Area{0, 0, w, h}}
    case False{}:
      paint.patch(any, w, h, bg, items, ar, old)

def old.laid(-Ev: Data, +m: Maybe<&2, Layout.Out<Ev>>, +d: Layout.Out<Ev>) -> Layout.Out<Ev>:
  match m:
    case None{}:
      d
    case Some{o}:
      o

def draw.sync(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +go: Bool, +s: Stage.Stage<Ev>, +st: St, +root: View.Node<Ev>) -> Stage.Stage<Ev>:
  match go:
    case False{}:
      s
    case True{}:
      Stage.sync(Ev, s, field.find(~St, ~Ev, ~part, 64n, [root], st, Stage.fid(Ev, s)))

def draw.done(-Ev: Data, +p: Painted, +s2: Stage.Stage<Ev>, +out: Layout.Out<Ev>, +ff: Text.Fbox, +w: U32, +h: U32, +pe: List<&2, Stage.In>, +la: List<&2, Stage.Told<Ev>>, +sp: Stage.Px) -> Drawn<Ev>:
  match p:
    case Painted{img, how, area}:
      Drawn{Shell{s2, Layout.out.cache(Ev, out), Some{out}, ff, w, h, pe, la, Stage.hover(Ev, s2), Stage.press(Ev, s2), Stage.shown(Ev, s2), Stage.rev(Ev, s2), how, area, sp}, img}

# The new screen painted from the old picture, by the shell's rule (see the header).
def draw.laid(-Ev: Data, +ls: LS<Ev>, +o: Maybe<&2, Layout.Out<Ev>>, +colors: Layout.Colors, +changed: Bool, +ff: Text.Fbox, +w: U32, +h: U32, +pe: List<&2, Stage.In>, +la: List<&2, Stage.Told<Ev>>, +ph: U32, +pp: U32, +pf: U32, +pv: U32, +sp: Stage.Px, +old: Image) -> Drawn<Ev>:
  match ls:
    case LS{+s2, +out}:
      +ol = old.laid(Ev, o, out)
      +lo = Layout.out.laid(Ev, ol)
      +ln = Layout.out.laid(Ev, out)
      +full = changed || is_none(Layout.Out<Ev>, o) || Bool.not(U32.is_eq(Stage.rev(Ev, s2), pv)) || Layout.out.again(Ev, out) || Bool.not(same_frame(Ev, ol, out))
      +a = states.acc(Ev, ph, Stage.hover(Ev, s2), pp, Stage.press(Ev, s2), pf, Stage.shown(Ev, s2), lo, ln)
      +sc = Stage.px.scale(sp)
      draw.done(Ev, paint.by(full, acc.any(a), (w * sc : U32), (h * sc : U32), Layout.colors.bg(colors), Layout.laid.items(Ev, ln), area.px(acc.area(a), sc), old), s2, out, ff, w, h, pe, la, sp)

# After the layout: a field the layout just gave the focus to (one the app focused in a layer it opened
# in the same frame) is read from the view at once, so the next event's text reaches it.
def ls.sync(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +ls: LS<Ev>, +st: St, +root: View.Node<Ev>) -> LS<Ev>:
  match ls:
    case LS{+s2, +out}:
      LS{draw.sync(~St, ~Ev, ~part, Bool.not(U32.is_eq(Stage.fid(Ev, s2), 0)) && Bool.not(Stage.fd.known(Stage.s.fd(Ev, s2))), s2, st, root), out}

def draw.go(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +st: St, +root: View.Node<Ev>, +pen: View.Pen, +colors: Layout.Colors, +changed: Bool, +sh: Shell<Ev>, +old: Image) -> Drawn<Ev>:
  match sh:
    case Shell{+s0, +c, +o, +ff, +w, +h, +pe, +la, +ph, +pp, +pf, +pv, hw, ar, +sp}:
      +fid = Stage.fid(Ev, s0)
      +s1 = draw.sync(~St, ~Ev, ~part, Bool.not(U32.is_eq(fid, 0)) && (changed || Stage.edited(Ev, s0) || Bool.not(Stage.fd.known(Stage.s.fd(Ev, s0)))), s0, st, root)
      draw.laid(Ev, ls.sync(~St, ~Ev, ~part, lay(~St, ~Ev, ~part, st, root, pen, colors, ff, w, h, Stage.px.scale(sp), s1, c), st, root), o, colors, changed, ff, w, h, pe, la, ph, pp, pf, pv, sp, old)

def out.again(-Ev: Data, +m: Maybe<&2, Layout.Out<Ev>>) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{x}:
      Layout.out.again(Ev, x)

def sh_same(-Ev: Data, +s: Shell<Ev>) -> Shell<Ev>:
  match s:
    case Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, hw, ar, sp}:
      Shell{st, c, o, ff, w, h, pe, la, ph, pp, pf, pv, 0, ar, sp}

def draw.if(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +need: Bool, +st: St, +root: View.Node<Ev>, +pen: View.Pen, +colors: Layout.Colors, +changed: Bool, +sh: Shell<Ev>, +old: Image) -> Drawn<Ev>:
  match need:
    case False{}:
      Drawn{sh_same(Ev, sh), old}
    case True{}:
      draw.go(~St, ~Ev, ~part, st, root, pen, colors, changed, sh, old)

# The picture of the screen now: `root` (the app's view of `st`, parts asked for with `part`) in the
# root pen and the layout's colors, `changed` when the app's state changed since the last draw, from
# `old` (the picture the last draw gave: handed back untouched when nothing changed, patched when only
# states changed).
def draw(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +st: St, +root: View.Node<Ev>, +pen: View.Pen, +colors: Layout.Colors, +changed: Bool, +sh: Shell<Ev>, +old: Image) -> Drawn<Ev>:
  match sh:
    case Shell{+s, c, +o, ff, w, h, pe, la, +ph, +pp, +pf, +pv, hw, ar, sp}:
      +again = out.again(Ev, o)
      +unknown = Bool.not(U32.is_eq(Stage.fid(Ev, s), 0)) && Bool.not(Stage.fd.known(Stage.s.fd(Ev, s)))
      +need = changed || again || unknown || Bool.not(u32s.eq([pv, ph, pp, pf], sig(Ev, s)))
      draw.if(~St, ~Ev, ~part, need, st, root, pen, colors, changed, sh, old)

# ---------- The loop ----------

# The window's events (a list used once) as a reusable list.
def events.data(es: List<Event>) -> List<&2, Event>:
  match es:
    case Nil{}:
      Nil{}
    case Con{+e, rest}:
      e <> events.data(rest)

# What the app's tick answers for a frame (see the header).
type Turn<-St: Data> is Data:
  Turn{st: St, changed: Bool, focus: U32, quit: Bool}

def run.drawn(-Ev: Data, -St: Data, +d: Drawn<Ev>, +st: St, window: Window, rest: Window -> Image -> Shell<Ev> -> St -> IO(Unit)) -> IO(Unit):
  match d:
    case Drawn{sh, img}:
      rest(window, img, sh, st)

# The ONE place the window is asked for its scale (how many pixels a point is on the display it is on).
# Bend 2.0.40 has no way to ask: Window.open gives one pixel per point, so this answers 1 and the
# picture is the window's size in points. The day Bend has `Window.scale(window: Window, on: Bool) ->
# IO(Window & U32)` (proposed upstream), the body becomes
#     Window.scale(window, True{})
# and nothing else changes: the loop already hands the answer to `scaled` every frame (a display of
# another scale is followed at the next frame; the same answer costs one effect and no work).
def window_scale(window: Window) -> IO(Window & U32):
  IO.pure(Window & U32, (window, 1))

def run.scaled(-Ev: Data, ws: Window & U32, +sh: Shell<Ev>, k: Window -> Shell<Ev> -> IO(Unit)) -> IO(Unit):
  match ws:
    case (window, +s):
      k(window, scaled(Ev, sh, s))

def run.next(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, stop: Bool, window: Window, +image: Image, +sh: Shell<Ev>, +st: St, +ch: Bool, +fid: U32, +pen: View.Pen, +colors: Layout.Colors, rest: Window -> Image -> Shell<Ev> -> St -> IO(Unit)) -> IO(Unit):
  match stop:
    case True{}:
      Window.close(window)
    case False{}:
      +sh2 = pick(Shell<Ev>, U32.is_eq(fid, 0), sh, focus(Ev, sh, fid))
      IO.bind(Window & U32, Unit, window_scale(window), ws => run.scaled(Ev, ws, sh2, w2 => sh3 => run.drawn(Ev, St, draw(~St, ~Ev, ~part, st, view(st), pen, colors, ch, sh3, image), st, w2, rest)))

# What one frame leaves for the next: the window, its picture, the shell, the app's state.
def run.draw(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, window: Window, +image: Image, +sh: Shell<Ev>, +t: Turn<St>, +closing: Bool, +pen: View.Pen, +colors: Layout.Colors, rest: Window -> Image -> Shell<Ev> -> St -> IO(Unit)) -> IO(Unit):
  match t:
    case Turn{+st, +ch, +fid, +quit}:
      run.next(~St, ~Ev, ~view, ~part, closing || quit, window, image, sh, st, ch, fid, pen, colors, rest)

def run.fed(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, ~tick: @+ts: List<&2, Stage.Told<Ev>> -> @+s: St -> IO(Turn<St>), window: Window, +image: Image, +r: In<Ev>, +st: St, +pen: View.Pen, +colors: Layout.Colors, rest: Window -> Image -> Shell<Ev> -> St -> IO(Unit)) -> IO(Unit):
  match r:
    case In{+sh1, +told, +closing}:
      IO.bind(Turn<St>, Unit, tick(told, st), t => run.draw(~St, ~Ev, ~view, ~part, window, image, sh1, t, closing, pen, colors, rest))

# One frame: the events fed, the app's tick, the focus it asked for, the picture drawn.
def run.turn(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, ~tick: @+ts: List<&2, Stage.Told<Ev>> -> @+s: St -> IO(Turn<St>), shown: Window & Image & List<Event>, +sh: Shell<Ev>, +st: St, +pen: View.Pen, +colors: Layout.Colors, rest: Window -> Image -> Shell<Ev> -> St -> IO(Unit)) -> IO(Unit):
  (window, image, events) = shown
  run.fed(~St, ~Ev, ~view, ~part, ~tick, window, image, input(Ev, sh, events.data(events)), st, pen, colors, rest)

def run.loop(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, ~tick: @+ts: List<&2, Stage.Told<Ev>> -> @+s: St -> IO(Turn<St>), fuel: Nat, window: Window, image: Image, +sh: Shell<Ev>, +st: St, +pen: View.Pen, +colors: Layout.Colors) -> IO(Unit):
  match fuel:
    case 0n:
      Window.close(window)
    case 1n+f:
      IO.bind(Window & Image & List<Event>, Unit, Window.frame(window, image), shown => run.turn(~St, ~Ev, ~view, ~part, ~tick, shown, sh, st, pen, colors, w => i => s2 => st2 => run.loop(~St, ~Ev, ~view, ~part, ~tick, f, w, i, s2, st2, pen, colors)))

# A window of w by h titled `title`, the app's state `st`, its view and parts, its tick; at most `fuel`
# frames (4294967295n: as long as it runs). `ff` holds the loaded fonts (on_dark for a dark screen),
# `pen` and `colors` the theme's (LOOK.bend's `pen(th)`, `colors(th)`).
def run(~St: Data, ~Ev: Data, ~view: @+s: St -> View.Node<Ev>, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, ~tick: @+ts: List<&2, Stage.Told<Ev>> -> @+s: St -> IO(Turn<St>), title: String, +w: U32, +h: U32, +ff: Text.Fbox, +pen: View.Pen, +colors: Layout.Colors, +st: St, fuel: Nat) -> IO(Unit):
  do IO<Unit>:
    window : Window <- IO.try(Window, Window.open(title, w, h))
    run.loop(~St, ~Ev, ~view, ~part, ~tick, fuel, window, Pix{Layout.colors.bg(colors)}, shell0(Ev, ff, w, h), st, pen, colors)

# ---------- The gallery ----------

type G is Data:
  g_click{what: String}
  g_name{v: String}
  g_commit{v: String}
  g_draft{v: String}
  g_key{name: String, mods: U32}
  g_send{}
  g_menu{}
  g_pick{what: String}
  g_link{}
  g_row{i: U32}

# The gallery's state: the theme, the fonts (the composer measures with them), the name typed, the
# composer's draft, the lines sent (the stick scroll), whether the menu is open, and what happened last.
type GSt is Data:
  GSt{th: Look.Theme, fs: Text.Fbox, name: String, draft: String, lines: List<&2, String>, menu: Bool, said: String, ver: U32}

def gw() -> U32:
  1024

def gh() -> U32:
  720

def rows_n() -> Nat:
  2000n

def lines0(n: Nat, +i: U32) -> List<&2, String>:
  match n:
    case 0n:
      Nil{}
    case 1n+m:
      ("Line " ++ U32.show(i)) <> lines0(m, (i + 1 : U32))

def gst0(+th: Look.Theme, +fs: Text.Fbox) -> GSt:
  GSt{th, fs, "", "", lines0(24n, 1), False{}, "Nothing yet.", 0}

def on_input(+msg: G, +got: Web.Input) -> G:
  match msg got:
    case g_name{x} Web.typed{v}:
      g_name{v}
    case g_commit{x} Web.typed{v}:
      g_commit{v}
    case g_draft{x} Web.typed{v}:
      g_draft{v}
    case g_key{n0, m0} Web.key{n, m, c}:
      g_key{n, m}
    case _ _:
      msg

def g.send(+s: GSt) -> GSt:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      pick(GSt, String.is_empty(dr), GSt{th, fs, nm, dr, ls, mn, "Nothing to send.", (vr + 1 : U32)}, GSt{th, fs, nm, "", List.append(&2, String, ls, [dr]), mn, "Sent.", (vr + 1 : U32)})

def g.said(+s: GSt, +x: String) -> GSt:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      GSt{th, fs, nm, dr, ls, mn, x, (vr + 1 : U32)}

def update(+s: GSt, +m: G) -> GSt:
  match s:
    case GSt{+th, +fs, +nm, +dr, +ls, +mn, +sd, +vr}:
      match m:
        case g_click{w}:
          GSt{th, fs, nm, dr, ls, mn, "Clicked " ++ w ++ ".", (vr + 1 : U32)}
        case g_name{v}:
          GSt{th, fs, v, dr, ls, mn, "Typing the name.", (vr + 1 : U32)}
        case g_commit{v}:
          GSt{th, fs, nm, dr, ls, mn, "Name changed to " ++ v ++ ".", (vr + 1 : U32)}
        case g_draft{v}:
          GSt{th, fs, nm, v, ls, mn, "Typing a message.", (vr + 1 : U32)}
        case g_key{+n, +k}:
          pick(GSt, String.eq(n, "enter") && (U32.is_eq(k, 0) || U32.is_eq(k, 1)), g.send(s), GSt{th, fs, nm, dr, ls, mn, "Key " ++ n ++ " (mods " ++ U32.show(k) ++ ").", (vr + 1 : U32)})
        case g_send{}:
          g.send(s)
        case g_menu{}:
          GSt{th, fs, nm, dr, ls, Bool.not(mn), "Menu.", (vr + 1 : U32)}
        case g_pick{w}:
          GSt{th, fs, nm, dr, ls, False{}, "Picked " ++ w ++ ".", (vr + 1 : U32)}
        case g_link{}:
          GSt{th, fs, nm, dr, ls, mn, "Link clicked.", (vr + 1 : U32)}
        case g_row{i}:
          GSt{th, fs, nm, dr, ls, mn, "Row " ++ U32.show(i) ++ " opened.", (vr + 1 : U32)}

def told.apply(ts: List<&2, Stage.Told<G>>, +s: GSt) -> GSt:
  match ts:
    case Nil{}:
      s
    case Con{Stage.Told{m, None{}}, rest}:
      told.apply(rest, update(s, m))
    case Con{Stage.Told{m, Some{i}}, rest}:
      told.apply(rest, update(s, on_input(m, i)))

def gtick(+ts: List<&2, Stage.Told<G>>, +s: GSt) -> IO(Turn<GSt>):
  +ch = Bool.not(List.is_empty(&2, Stage.Told<G>, ts))
  IO.pure(Turn<GSt>, Turn{told.apply(ts, s), ch, 0, False{}})

def g.th(+s: GSt) -> Look.Theme:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      th

def lk(+ls: List<&2, View.LaySet>) -> View.Look:
  View.look(ls, [], [], [])

def row.node(+th: Look.Theme, +i: U32) -> View.Node<G>:
  View.el{"div", [], lk([View.dir{View.row{}}, View.gap{T.space_2()}, View.pad{4, 8, 4, 8}, View.align{View.center{}}, View.width{View.fill{1}}]), [View.el{"span", [], lk([View.width{View.fill{1}}]), [View.text{"Row " ++ U32.show(i)}]}, Kit.mark(G, (300000 + i : U32), Kit.button_on(G, th, [Ui.btn_sm{}], "Open", g_row{i}))]}

def rows(n: Nat, +i: U32) -> List<&2, View.Node<G>>:
  match n:
    case 0n:
      Nil{}
    case 1n+m:
      View.mark{(100000 + i : U32), View.part{(2000 + i : U32), 1}} <> rows(m, (i + 1 : U32))

# The list part (key 1000): a virtual scroll (#30) of 2,000 parts.
def list.node(+th: Look.Theme) -> View.Node<G>:
  View.scroll{"div", [], View.look([View.width{View.fill{1}}, View.height{View.fill{1}}, View.pad_all{1}], [View.border{1, Look.col(th, Look.c_border{})}, View.radius{8}], [], []), 30, View.vertical{}, False{}, rows(rows_n(), 0)}

def line.node(+s: String) -> View.Node<G>:
  View.el{"div", [], View.look([], [], [View.wrapping{View.pre_wrap{}}], []), [View.text{s}]}

def line.nodes(ls: List<&2, String>) -> List<&2, View.Node<G>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      line.node(l) <> line.nodes(rest)

def gleft(+s: GSt) -> View.Node<G>:
  match s:
    case GSt{+th, +fs, +nm, +dr, +ls, +mn, +sd, +vr}:
      +title = {View.el{"h1", [], View.look([], [], [View.size{T.text_xl()}, View.face{Face.semibold()}], []), [View.text{"Bend-UI, native"}]} : View.Node<G>}
      +status = {View.el{"p", [], View.look([], [], [View.color{Look.col(th, Look.c_text_2{})}], []), [View.text{sd}]} : View.Node<G>}
      +buttons = {View.el{"div", [], lk([View.dir{View.row{}}, View.gap{T.space_2()}]), [Kit.mark(G, 11, Kit.button_on(G, th, [], "Plain", g_click{"plain"})), Kit.mark(G, 12, Kit.button_on(G, th, [Ui.btn_filled{}], "Primary", g_click{"primary"})), Kit.mark(G, 13, Kit.button_with_on(G, th, [], "", [Web.attr{"disabled", ""}, Web.on{Web.click{g_click{"disabled"}}}], [View.text{"Disabled"}]))]} : View.Node<G>}
      +input = Kit.field_on(G, th, "name", "Your name", Kit.text_input_on(G, th, [], "name", nm, g_name{""}, g_commit{""}))
      +link = {View.mark{50, View.flow{"p", [], View.look0(), [View.plain{"Read "}, KC.link_span_on(G, th, "the guide", "https://example.org", g_link{}), View.plain{" for more."}]}} : View.Node<G>}
      +trigger = Kit.mark(G, 20, Kit.button_on(G, th, [], "Menu", g_menu{}))
      +menu = Kit.menu_on(G, th, [], [Kit.menu_item_on(G, th, "check", "First choice", g_pick{"first"}), Kit.menu_item_on(G, th, "x", "Second choice", g_pick{"second"})])
      +drop = {View.el{"div", [Web.on{Web.click{g_click{"the menu's box"}}}], View.look0(), [pick(View.Node<G>, mn, Kit.dropdown_open_on(G, th, trigger, menu), Kit.dropdown_on(G, th, trigger, menu))]} : View.Node<G>}
      +behind = Kit.mark(G, 21, Kit.button_on(G, th, [], "Behind the menu", g_click{"behind"}))
      View.el{"div", [], lk([View.gap{T.space_4()}, View.width{View.fix{300}}]), [title, status, buttons, input, link, drop, behind]}

def gright(+s: GSt) -> View.Node<G>:
  match s:
    case GSt{+th, +fs, +nm, +dr, +ls, +mn, +sd, +vr}:
      +stick = {View.scroll{"div", [], View.look([View.width{View.fill{1}}, View.height{View.fix{300}}, View.gap{4}, View.pad_all{8}], [View.border{1, Look.col(th, Look.c_border{})}, View.radius{8}], [], []), 40, View.vertical{}, True{}, line.nodes(ls)} : View.Node<G>}
      +box = KC.composer_box_on(G, th, fs, "msg", dr, "Message", g_draft{""}, g_key{"", 0}, g_send{})
      View.el{"div", [], lk([View.gap{T.space_3()}, View.width{View.fix{340}}]), [View.text{"Sent (stays at its end)"}, stick, KC.composer_on(G, th, [], box)]}

def g.ver(+s: GSt) -> U32:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, vr}:
      vr

def gpart.by(+k: U32, +s: GSt) -> View.Node<G>:
  match k:
    case 1:
      gleft(s)
    case 2:
      gright(s)
    case 1000:
      list.node(g.th(s))
    case _:
      row.node(g.th(s), (k - 2000 : U32))

def gpart(+s: GSt, +k: U32) -> View.Node<G>:
  gpart.by(k, s)

# The screen: the left and right columns are parts (key 1 and 2, at the state's ver: laid out again
# only when the state changed), the middle one the list part (key 1000, its rows parts 2000 and up).
def gview(+s: GSt) -> View.Node<G>:
  +mid = {View.el{"div", [], lk([View.gap{T.space_2()}, View.width{View.fill{1}}]), [View.text{"2,000 rows"}, View.part{1000, 1}]} : View.Node<G>}
  View.el{"main", [], lk([View.dir{View.row{}}, View.gap{T.space_5()}, View.pad_all{T.space_5()}, View.width{View.fix{gw()}}, View.height{View.fix{gh()}}, View.align{View.stretch{}}]), [View.part{1, g.ver(s)}, mid, View.part{2, g.ver(s)}]}

# ---------- Scripts (headless) ----------

# What a script does, aimed at the boxes on the screen: at the box of `id`, `fx` and `fy` hundredths
# of its width and height in; or at a window point.
type Act is Data:
  a_to{id: U32, fx: U32, fy: U32}
  a_down{id: U32, fx: U32, fy: U32}
  a_up{id: U32, fx: U32, fy: U32}
  a_at{x: U32, y: U32}
  a_key{code: U32}
  a_key_up{code: U32}
  a_text{text: String}
  a_wheel{id: U32, dy: U32}

type Step is Data:
  Step{name: String, acts: List<&2, Act>}

def gid.name() -> U32:
  Kit.id_of("name")

def gid.msg() -> U32:
  Kit.id_of("msg")

def abs.at(-Ev: Data, +m: Maybe<&2, Layout.Abs<Ev>>, +fx: U32, +fy: U32) -> U32 & U32:
  match m:
    case None{}:
      (0, 0)
    case Some{Layout.Abs{+x, +y, +w, +h, wh}}:
      ((x + w * fx / 100 : U32), (y + h * fy / 100 : U32))

def f32(+n: U32) -> F32:
  Paint.to_f32_signed(n)

# A window point (signed) as the window gives it at the scale s: its pixel.
def at.px(r: U32 & U32, +s: U32) -> U32 & U32:
  match r:
    case (+x, +y):
      ((x * s : U32), (y * s : U32))

def ev.press(r: U32 & U32, +t: U32, +down: Bool) -> Event:
  match r:
    case (+x, +y):
      Press{0, Tool.Mouse{}, f32(x), f32(y), t, 0, down}

def ev.move(r: U32 & U32, +t: U32) -> Event:
  match r:
    case (+x, +y):
      Move{0, Tool.Mouse{}, f32(x), f32(y), t}

def ev.wheel(r: U32 & U32, +dy: U32) -> Event:
  match r:
    case (+x, +y):
      Scroll{f32(x), f32(y), 0.0, f32(dy)}

# A script's act as the window would give it: aimed in points (boxes are in points), in pixels at the
# shell's scale (a wheel's delta too, as a trackpad's), so a script does the same at every scale.
def act.event.at(-Ev: Data, +a: Act, +sh: Shell<Ev>, +s: U32, +t: U32) -> Event:
  match a:
    case a_to{id, fx, fy}:
      ev.move(at.px(abs.at(Ev, sh.box(Ev, sh, id), fx, fy), s), t)
    case a_down{id, fx, fy}:
      ev.press(at.px(abs.at(Ev, sh.box(Ev, sh, id), fx, fy), s), t, True{})
    case a_up{id, fx, fy}:
      ev.press(at.px(abs.at(Ev, sh.box(Ev, sh, id), fx, fy), s), t, False{})
    case a_at{x, y}:
      ev.move(at.px((x, y), s), t)
    case a_key{c}:
      Key{c, True{}}
    case a_key_up{c}:
      Key{c, False{}}
    case a_text{s}:
      Text{s}
    case a_wheel{id, dy}:
      ev.wheel(at.px(abs.at(Ev, sh.box(Ev, sh, id), 50, 50), s), (dy * s : U32))

def act.event(-Ev: Data, +a: Act, +sh: Shell<Ev>, +t: U32) -> Event:
  act.event.at(Ev, a, sh, sh.scale(Ev, sh), t)

def acts.events(-Ev: Data, as: List<&2, Act>, +sh: Shell<Ev>, +t: U32) -> List<&2, Event>:
  match as:
    case Nil{}:
      Nil{}
    case Con{+a, rest}:
      act.event(Ev, a, sh, t) <> acts.events(Ev, rest, sh, (t + 5 : U32))

def click(+id: U32, +fx: U32, +fy: U32) -> List<&2, Act>:
  [a_down{id, fx, fy}, a_up{id, fx, fy}]

def st(+name: String, +acts: List<&2, Act>) -> Step:
  Step{name, acts}

def tabs(n: Nat, +k: U32) -> List<&2, Step>:
  match n:
    case 0n:
      Nil{}
    case 1n+m:
      st("tab" ++ U32.show(k), [a_key{9}]) <> tabs(m, (k + 1 : U32))

def wheels(n: Nat, +id: U32, +dy: U32, +k: U32, +name: String) -> List<&2, Step>:
  match n:
    case 0n:
      Nil{}
    case 1n+m:
      st(name ++ U32.show(k), [a_wheel{id, dy}]) <> wheels(m, id, dy, (k + 1 : U32), name)

# The scripts the brief asks for.
def script(+name: String) -> List<&2, Step>:
  pick(List<&2, Step>, String.eq(name, "hover"), [st("start", []), st("hover-plain", [a_to{11, 50, 50}]), st("hover-primary", [a_to{12, 50, 50}]), st("press-primary", [a_down{12, 50, 50}]), st("release-primary", [a_up{12, 50, 50}]), st("away", [a_at{600, 700}]), st("idle", [])],
  pick(List<&2, Step>, String.eq(name, "tab"), cat(Step, tabs(32n, 1), [st("shift-tab", [a_key{65592}, a_key{25}, a_key_up{65592}])]),
  pick(List<&2, Step>, String.eq(name, "type"), [st("start", []), st("click-name", click(gid.name(), 50, 50)), st("type", [a_text{"Olá, ação — é isso"}]), st("left3", [a_key{63234}, a_key{63234}, a_key{63234}]), st("shift-left4", [a_key{65592}, a_key{63234}, a_key{63234}, a_key{63234}, a_key{63234}, a_key_up{65592}]), st("double-click-word", cat(Act, click(gid.name(), 30, 50), click(gid.name(), 30, 50))), st("end", [a_key{63275}]), st("alt-backspace", [a_key{65594}, a_key{127}, a_key_up{65594}]), st("alt-backspace2", [a_key{65594}, a_key{127}, a_key_up{65594}]), st("return", [a_key{13}])],
  pick(List<&2, Step>, String.eq(name, "composer"), [st("start", []), st("click-composer", click(gid.msg(), 50, 50)), st("line1", [a_text{"line one"}]), st("shift-return", [a_key{65592}, a_key{13}, a_key_up{65592}]), st("line2", [a_text{"line two"}]), st("shift-return2", [a_key{65592}, a_key{13}, a_key_up{65592}]), st("line3", [a_text{"line three"}]), st("return-sends", [a_key{13}])],
  pick(List<&2, Step>, String.eq(name, "wheel"), cat(Step, [st("start", []), st("over-list", [a_to{30, 50, 50}])], cat(Step, wheels(5n, 30, Paint.neg(3000), 1, "down"), cat(Step, [st("hover-row-button", [a_to{30, 93, 20}])], cat(Step, wheels(5n, 30, Paint.neg(3000), 6, "down"), cat(Step, [st("hover-row-button2", [a_to{30, 93, 50}])], cat(Step, wheels(10n, 30, 3000, 1, "up"), [st("end", [a_key{63275}]), st("home", [a_key{63273}]), st("end-again", [a_key{63275}])])))))),
  pick(List<&2, Step>, String.eq(name, "layer"), [st("start", []), st("open-menu", click(20, 50, 50)), st("click-behind", click(21, 50, 50)), st("click-behind-right", click(21, 95, 50))],
  pick(List<&2, Step>, String.eq(name, "link"), [st("start", []), st("click-link", click(50, 40, 50))],
  [])))))))

# ---------- Comparing pictures ----------

def area.in(+x: U32, +y: U32, +side: U32, +w: U32, +h: U32) -> U32:
  pick(U32, (x >= w : U32) || (y >= h : U32), 0, (U32.min(side, (w - x : U32)) * U32.min(side, (h - y : U32)) : U32))

# How many pixels of the w by h window differ between two pictures.
def img.diff(k: Nat, a: Image, b: Image, +x: U32, +y: U32, +side: U32, +w: U32, +h: U32) -> U32:
  match k a b:
    case _ Pix{+c} Pix{+d}:
      pick(U32, U32.is_eq(c, d), 0, area.in(x, y, side, w, h))
    case 0n _ _:
      0
    case 1n+(+j) Qua{a1, a2, a3, a4} Qua{b1, b2, b3, b4}:
      +s = (side / 2 : U32)
      (img.diff(j, a1, b1, x, y, s, w, h) + img.diff(j, a2, b2, (x + s : U32), y, s, w, h) + img.diff(j, a3, b3, x, (y + s : U32), s, w, h) + img.diff(j, a4, b4, (x + s : U32), (y + s : U32), s, w, h) : U32)
    case 1n+(+j) Pix{+c} Qua{b1, b2, b3, b4}:
      +s = (side / 2 : U32)
      (img.diff(j, Pix{c}, b1, x, y, s, w, h) + img.diff(j, Pix{c}, b2, (x + s : U32), y, s, w, h) + img.diff(j, Pix{c}, b3, x, (y + s : U32), s, w, h) + img.diff(j, Pix{c}, b4, (x + s : U32), (y + s : U32), s, w, h) : U32)
    case 1n+(+j) Qua{a1, a2, a3, a4} Pix{+d}:
      +s = (side / 2 : U32)
      (img.diff(j, a1, Pix{d}, x, y, s, w, h) + img.diff(j, a2, Pix{d}, (x + s : U32), y, s, w, h) + img.diff(j, a3, Pix{d}, x, (y + s : U32), s, w, h) + img.diff(j, a4, Pix{d}, (x + s : U32), (y + s : U32), s, w, h) : U32)

def diff(+a: Image, +b: Image, +w: U32, +h: U32) -> U32:
  img.diff(16n, a, b, 0, 0, (2 * Shot.half_of(w, h) : U32), w, h)

# ---------- One frame of the gallery, headless ----------

type Fr is Data:
  Fr{sh: Shell<G>, st: GSt, img: Image, log: String}

def how.name(+n: U32) -> String:
  match n:
    case 0:
      "same"
    case 1:
      "patch"
    case _:
      "frame"

def area.show(+a: Paint.Area) -> String:
  match a:
    case Paint.Area{x, y, w, h}:
      Layout.sgn(x) ++ "," ++ Layout.sgn(y) ++ " " ++ U32.show(w) ++ "x" ++ U32.show(h)

def g.said.of(+s: GSt) -> String:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      sd

def g.draft(+s: GSt) -> String:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      dr

def g.name(+s: GSt) -> String:
  match s:
    case GSt{th, fs, nm, dr, ls, mn, sd, +vr}:
      nm

def fr.drawn(+d: Drawn<G>, +st2: GSt, +name: String, +ntold: U32) -> Fr:
  match d:
    case Drawn{+sh2, +img2}:
      +th = g.th(st2)
      +sc = sh.scale(G, sh2)
      +ref = Paint.frame((gw() * sc : U32), (gh() * sc : U32), Layout.colors.bg(Look.colors(th)), sh.items(G, sh2))
      +s = Stage.s.fd(G, sh.stage(G, sh2))
      Fr{sh2, st2, img2, name ++ ": " ++ how.name(sh.how(G, sh2)) ++ " " ++ area.show(sh.area(G, sh2)) ++ ", differs from frame in " ++ U32.show(diff(img2, ref, (gw() * sc : U32), (gh() * sc : U32))) ++ " px; told " ++ U32.show(ntold) ++ "; hover " ++ U32.show(Stage.hover(G, sh.stage(G, sh2))) ++ " press " ++ U32.show(Stage.press(G, sh.stage(G, sh2))) ++ " focus " ++ U32.show(Stage.focused(G, sh.stage(G, sh2))) ++ "/" ++ U32.show(Stage.shown(G, sh.stage(G, sh2))) ++ " caret " ++ U32.show(Stage.fd.caret(s)) ++ "-" ++ U32.show(Stage.fd.anchor(s)) ++ " list y " ++ U32.show(Layout.scroll.y(Stage.scrolled(G, sh.stage(G, sh2), 30))) ++ "; said: " ++ g.said.of(st2) ++ " name: [" ++ g.name(st2) ++ "] draft: [" ++ g.draft(st2) ++ "]"}

def g.show(+m: G) -> String:
  match m:
    case g_click{w}:
      "click(" ++ w ++ ")"
    case g_name{v}:
      "name[" ++ v ++ "]"
    case g_commit{v}:
      "commit[" ++ v ++ "]"
    case g_draft{v}:
      "draft"
    case g_key{n, k}:
      "key(" ++ n ++ ")"
    case g_send{}:
      "send"
    case g_menu{}:
      "menu"
    case g_pick{w}:
      "pick(" ++ w ++ ")"
    case g_link{}:
      "link"
    case g_row{i}:
      "row(" ++ U32.show(i) ++ ")"

def told.show(ts: List<&2, Stage.Told<G>>) -> String:
  match ts:
    case Nil{}:
      ""
    case Con{Stage.Told{m, None{}}, rest}:
      " " ++ g.show(m) ++ told.show(rest)
    case Con{Stage.Told{m, Some{i}}, rest}:
      " " ++ g.show(on_input(m, i)) ++ told.show(rest)

def len.told(ts: List<&2, Stage.Told<G>>) -> U32:
  match ts:
    case Nil{}:
      0
    case Con{t, rest}:
      (1 + len.told(rest) : U32)

def fr.fed(+r: In<G>, +st: GSt, +img: Image, +name: String) -> Fr:
  match r:
    case In{+sh1, +told, cl}:
      +st2 = told.apply(told, st)
      fr.drawn(draw(~GSt, ~G, ~gpart, st2, gview(st2), Look.pen(g.th(st2)), Look.colors(g.th(st2)), Bool.not(List.is_empty(&2, Stage.Told<G>, told)), sh1, img), st2, name ++ " [told:" ++ told.show(told) ++ "]", len.told(told))

# One frame: the events, the app's messages applied, the picture, and a line saying what was done.
def frame.one(+sh: Shell<G>, +st: GSt, +img: Image, +evs: List<&2, Event>, +name: String) -> Fr:
  fr.fed(input(G, sh, evs), st, img, name)

def fr.log(+f: Fr) -> String:
  match f:
    case Fr{sh, st, img, l}:
      l

def fr.idle(+f: Fr) -> Bool:
  match f:
    case Fr{sh, st, img, l}:
      List.is_empty(&2, Stage.In, sh.pending(G, sh))

type Fl is Data:
  Fl{fr: Fr, log: List<&2, String>}

# Frames with no new event while events still wait (at most k).
def flush(k: Nat, +done: Bool, +f: Fr, +acc: List<&2, String>) -> Fl:
  match k done:
    case _ True{}:
      Fl{f, acc}
    case 0n False{}:
      Fl{f, acc}
    case 1n+m False{}:
      match f:
        case Fr{+sh, +st, +img, +l}:
          +f2 = frame.one(sh, st, img, Nil{}, "  (events that waited)")
          flush(m, fr.idle(f2), f2, fr.log(f2) <> acc)

# ---------- shot: a script played headlessly ----------

def pad3(+n: U32) -> String:
  pick(String, (n < 10 : U32), "00", pick(String, (n < 100 : U32), "0", "")) ++ U32.show(n)

def print.all(ls: List<&2, String>) -> IO(Unit):
  match ls:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case Con{l, rest}:
      do IO<Unit>:
        IO.print(l)
        print.all(rest)

def shot.after(+fl: Fl, +k: U32, +dir: String, +name: String, next: Shell<G> -> GSt -> Image -> IO(Unit)) -> IO(Unit):
  match fl:
    case Fl{Fr{+sh, +st, +img, +l}, +log}:
      do IO<Unit>:
        print.all(List.reverse(&2, String, log))
        Shot.save(dir ++ "/" ++ name ++ "_" ++ pad3(k) ++ ".bmp", (gw() * sh.scale(G, sh) : U32), (gh() * sh.scale(G, sh) : U32), img)
        next(sh, st, img)

def shot.steps(steps: List<&2, Step>, +k: U32, +dir: String, +name: String, +sh: Shell<G>, +st: GSt, +img: Image, +t: U32) -> IO(Unit):
  match steps:
    case Nil{}:
      IO.print("done")
    case Con{Step{+sn, +acts}, rest}:
      +f = frame.one(sh, st, img, acts.events(G, acts, sh, t), pad3(k) ++ " " ++ sn)
      shot.after(flush(8n, fr.idle(f), f, [fr.log(f)]), k, dir, name, sh2 => st2 => img2 => shot.steps(rest, (k + 1 : U32), dir, name, sh2, st2, img2, (t + 1000 : U32)))

# ---------- bench: timings of the pure steps ----------

def drawn.fr(+d: Drawn<G>, +st: GSt) -> Fr:
  match d:
    case Drawn{sh2, img2}:
      Fr{sh2, st, img2, ""}

def fr.sh(+f: Fr) -> Shell<G>:
  match f:
    case Fr{sh, st, img, l}:
      sh

def fr.st(+f: Fr) -> GSt:
  match f:
    case Fr{sh, st, img, l}:
      st

def fr.img(+f: Fr) -> Image:
  match f:
    case Fr{sh, st, img, l}:
      img

def fl.fr(+f: Fl) -> Fr:
  match f:
    case Fl{fr, log}:
      fr

def fr.fast(+r: In<G>, +st: GSt, +img: Image) -> Fr:
  match r:
    case In{+sh1, +told, cl}:
      +st2 = told.apply(told, st)
      drawn.fr(draw(~GSt, ~G, ~gpart, st2, gview(st2), Look.pen(g.th(st2)), Look.colors(g.th(st2)), Bool.not(List.is_empty(&2, Stage.Told<G>, told)), sh1, img), st2)

def fr.in_only(+r: In<G>, +st: GSt, +img: Image) -> Fr:
  match r:
    case In{+sh1, +told, cl}:
      Fr{sh1, told.apply(told, st), img, ""}

# One op of a kind on a frame: 0 nothing, 1 a hover change (between two buttons), 2 a character typed,
# 3 a wheel step over the list, 4 input alone for one move.
def op.by(+kind: U32, +sh: Shell<G>, +st: GSt, +img: Image, +k: U32, +odd: Bool) -> Fr:
  match kind:
    case 0:
      fr.fast(input(G, sh, Nil{}), st, img)
    case 1:
      fr.fast(input(G, sh, acts.events(G, [a_to{pick(U32, odd, 11, 12), 50, 50}], sh, k)), st, img)
    case 2:
      fr.fast(input(G, sh, [Text{"a"}]), st, img)
    case 3:
      fr.fast(input(G, sh, acts.events(G, [a_wheel{30, Paint.neg(40)}], sh, k)), st, img)
    case _:
      fr.in_only(input(G, sh, acts.events(G, [a_at{pick(U32, odd, 100, 120), 300}], sh, k)), st, img)

def op.one(+kind: U32, +f: Fr, +k: U32) -> Fr:
  +sh = fr.sh(f)
  +st = fr.st(f)
  +img = fr.img(f)
  +odd = U32.is_eq((k .&. 1 : U32), 1)
  op.by(kind, sh, st, img, k, odd)

def ops(n: Nat, +kind: U32, +f: Fr, +k: U32) -> Fr:
  match n:
    case 0n:
      f
    case 1n+m:
      ops(m, kind, op.one(kind, f, k), (k + 1 : U32))

# Every pixel's color added up: reading it makes every pixel of the picture computed.
def img.sum(k: Nat, +i: Image) -> U32:
  match k i:
    case _ Pix{c}:
      c
    case 0n _:
      0
    case 1n+(+j) Qua{a, b, c, d}:
      (img.sum(j, a) + img.sum(j, b) + img.sum(j, c) + img.sum(j, d) : U32)

# A number that needs the whole frame: the picture and the stage (the bench reads it before the clock,
# so the timed work is done, not deferred).
def fr.force(+f: Fr) -> U32:
  match f:
    case Fr{sh, st, img, l}:
      +s = sh.stage(G, sh)
      (img.sum(16n, img) + Stage.rev(G, s) + Stage.hover(G, s) + Stage.caret(G, s) + Stage.focused(G, s) + Layout.scroll.y(Stage.scrolled(G, s, 30)) : U32)

def in.sh(-Ev: Data, +r: In<Ev>) -> Shell<Ev>:
  match r:
    case In{sh, t, c}:
      sh

def drawn.sum(+d: Drawn<G>) -> U32:
  match d:
    case Drawn{sh, img}:
      (img.sum(16n, img) + Stage.rev(G, sh.stage(G, sh)) : U32)

def fr.how(+f: Fr) -> U32:
  match f:
    case Fr{sh, st, img, l}:
      sh.how(G, sh)

type Bn is Data:
  Bn{fr: Fr, ts: List<&2, U32>}

def nat.u(+n: Nat) -> U32:
  U32.from_nat(n)

def samples.go(+t0: Nat, +f: Fr, +h: U32, +n: U32, +acc: List<&2, U32>, next: Fr -> List<&2, U32> -> IO(Bn)) -> IO(Bn):
  do IO<Bn>:
    t1 : Nat <- IO.now()
    next(f, ((nat.u(t1) - nat.u(t0)) * 1000 / n : U32) <> acc)

# m samples of n ops each: the microseconds per op of each sample.
def samples(m: Nat, +n: U32, +kind: U32, +f: Fr, +k: U32, +acc: List<&2, U32>) -> IO(Bn):
  match m:
    case 0n:
      IO.pure(Bn, Bn{f, acc})
    case 1n+r:
      do IO<Bn>:
        t0 : Nat <- IO.now()
        +f2 : Fr = ops(U32.to_nat(n), kind, f, k)
        +h : U32 = fr.force(f2)
        IO.write(pick(String, U32.is_eq(h, 1), "", ""))
        samples.go(t0, f2, h, n, acc, f3 => acc2 => samples(r, n, kind, f3, (k + n : U32), acc2))

def ins(+x: U32, xs: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      [x]
    case Con{+y, +rest}:
      pick(List<&2, U32>, (x <= y : U32), x <> y <> rest, y <> ins(x, rest))

def sort(xs: List<&2, U32>, +acc: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      acc
    case Con{x, rest}:
      sort(rest, ins(x, acc))

def at(xs: List<&2, U32>, +i: U32) -> U32:
  Layout.at(xs, i)

def bench.line(+name: String, +b: Bn, +n: U32) -> String:
  match b:
    case Bn{f, ts}:
      +s = sort(ts, Nil{})
      name ++ ": min " ++ U32.show(at(s, 0)) ++ " us, median " ++ U32.show(at(s, 10)) ++ " us per op (20 samples of " ++ U32.show(n) ++ " ops; last paint " ++ how.name(fr.how(f)) ++ ")"

def bn.fr(+b: Bn) -> Fr:
  match b:
    case Bn{f, ts}:
      f

def bench.click(+f: Fr) -> Fl:
  +f1 = frame.one(fr.sh(f), fr.st(f), fr.img(f), acts.events(G, click(gid.msg(), 50, 50), fr.sh(f), 100000), "click")
  flush(4n, fr.idle(f1), f1, Nil{})

def bench.run(+f0: Fr) -> IO(Unit):
  do IO<Unit>:
    IO.print("bench: 1024x720, real fonts; each sample ends by reading every pixel and the stage (about 1 ms, spread over its ops)")
    +b4 : Bn <- samples(20n, 500, 4, f0, 1, Nil{})
    IO.print(bench.line("input, one move event", b4, 500))
    +b0 : Bn <- samples(20n, 200, 0, bn.fr(b4), 1, Nil{})
    IO.print(bench.line("draw, nothing changed (input of no event + draw)", b0, 200))
    +b1 : Bn <- samples(20n, 50, 1, bn.fr(b0), 1, Nil{})
    IO.print(bench.line("hover change (input of one move + draw, patch)", b1, 50))
    +b3 : Bn <- samples(20n, 10, 3, bn.fr(b1), 1, Nil{})
    IO.print(bench.line("wheel step over the 2,000-row list (input + draw)", b3, 10))
    f2 : Fl = bench.click(bn.fr(b3))
    +b2 : Bn <- samples(20n, 10, 2, fl.fr(f2), 1, Nil{})
    IO.print(bench.line("one character typed in the composer (input + app update + view + draw)", b2, 10))


# ---------- Start ----------

def events.args(as: List<String>) -> List<&2, String>:
  match as:
    case Nil{}:
      Nil{}
    case Con{+a, rest}:
      a <> events.args(rest)

def theme.of(+dark: Bool) -> Look.Theme:
  pick(Look.Theme, dark, Look.dark{}, Look.light{})

def fonts.of(+dark: Bool, +f: Face.Fonts) -> Text.Fbox:
  Text.fbox{pick(Face.Fonts, dark, Face.on_dark(f), f)}

def start.shot(+fs: Text.Fbox, +th: Look.Theme, +name: String, +dir: String, +sc: U32) -> IO(Unit):
  shot.steps(script(name), 0, dir, name, scaled(G, shell0(G, fs, gw(), gh()), sc), gst0(th, fs), Pix{Layout.colors.bg(Look.colors(th))}, 1000)

def start.bench(+fs: Text.Fbox, +th: Look.Theme, +sc: U32) -> IO(Unit):
  do IO<Unit>:
    IO.print("bench: the first frame (scale " ++ U32.show(sc) ++ ")")
    +f : Fr = frame.one(scaled(G, shell0(G, fs, gw(), gh()), sc), gst0(th, fs), Pix{Layout.colors.bg(Look.colors(th))}, Nil{}, "first")
    IO.print(fr.log(f))
    bench.run(f)

def start.window(+fs: Text.Fbox, +th: Look.Theme, fuel: Nat) -> IO(Unit):
  run(~GSt, ~G, ~gview, ~gpart, ~gtick, "Bend-UI native", gw(), gh(), fs, Look.pen(th), Look.colors(th), gst0(th, fs), fuel)

def has.arg(as: List<&2, String>, +x: String) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{a, rest}:
      String.eq(a, x) || has.arg(rest, x)

def arg.head(+as: List<&2, String>, +d: String) -> String:
  match as:
    case Nil{}:
      d
    case Con{a, rest}:
      a

# The argument after `x`, or d.
def arg.after(as: List<&2, String>, +x: String, +d: String) -> String:
  match as:
    case Nil{}:
      d
    case Con{+a, +rest}:
      pick(String, String.eq(a, x), arg.head(rest, d), arg.after(rest, x, d))

def nat.of(+s: String) -> Nat:
  U32.to_nat(Maybe.default(&2, U32, U32.read(s), 4294967295))

# The scale headless modes draw at (`scale N`, 1 to 4; 1 when not given). A window asks its own.
def scale.arg(+as: List<&2, String>) -> U32:
  U32.min(U32.max(Maybe.default(&2, U32, U32.read(arg.after(as, "scale", "1")), 1), 1), 4)

def start.mode(+mode: U32, +fs: Text.Fbox, +th: Look.Theme, +as: List<&2, String>) -> IO(Unit):
  match mode:
    case 0:
      start.shot(fs, th, arg.after(as, "shot", "hover"), arg.after(as, arg.after(as, "shot", "hover"), "."), scale.arg(as))
    case 1:
      start.bench(fs, th, scale.arg(as))
    case _:
      start.window(fs, th, nat.of(arg.after(as, "frames", "4294967295")))

def start.with(+f: Face.Fonts, +as: List<&2, String>) -> IO(Unit):
  +dark = has.arg(as, "dark")
  +th = theme.of(dark)
  +fs = fonts.of(dark, f)
  start.mode(pick(U32, has.arg(as, "shot"), 0, pick(U32, has.arg(as, "bench"), 1, 2)), fs, th, as)

def start(+m: Maybe<&2, Face.Fonts>, +as: List<&2, String>) -> IO(Unit):
  match m:
    case None{}:
      IO.print_err("The fonts were not found: run from Bend-UI's folder (./fonts).")
    case Some{f}:
      start.with(f, as)

def script.known(+n: String) -> Bool:
  String.eq(n, "hover") || String.eq(n, "tab") || String.eq(n, "type") || String.eq(n, "composer") || String.eq(n, "layer") || String.eq(n, "link") || String.eq(n, "wheel")

# Whether the arguments are a form the usage names. `need`: 0 any option next, 1 the number after
# `frames` or `scale`, 2 the script after `shot`, 3 the folder after it.
def args.ok(as: List<&2, String>, +need: U32) -> Bool:
  match as:
    case Nil{}:
      U32.is_eq(need, 0)
    case Con{+a, rest}:
      +next = pick(U32, U32.is_eq(need, 0), pick(U32, String.eq(a, "frames") || String.eq(a, "scale"), 1, pick(U32, String.eq(a, "shot"), 2, 0)), pick(U32, U32.is_eq(need, 2), 3, 0))
      +fine = pick(Bool, U32.is_eq(need, 0), String.eq(a, "dark") || String.eq(a, "bench") || String.eq(a, "frames") || String.eq(a, "scale") || String.eq(a, "shot"), pick(Bool, U32.is_eq(need, 1), Maybe.is_some(&2, U32, U32.read(a)), pick(Bool, U32.is_eq(need, 2), script.known(a), Bool.not(String.is_empty(a)) && Bool.not(String.starts_with(a, "-")))))
      fine && args.ok(rest, next)

def usage() -> String:
  "usage: native [dark] [frames N]            the gallery in a window (N frames at most)\n       native shot SCRIPT DIR [dark]      a script played headlessly, a BMP per step in DIR\n                                          (SCRIPT: hover, tab, type, composer, layer, link, wheel)\n       native bench                       timings of the pure steps\n       shot and bench take [scale N]      drawn at N pixels a point (1 to 4; the window asks its own)\nRun it from Bend-UI's folder (it reads ./fonts)."

def main.go(+as: List<&2, String>, +ok: Bool) -> IO(Unit):
  match ok:
    case False{}:
      do IO<Unit>:
        IO.print_err(usage())
        IO.exit(2)
    case True{}:
      do IO<Unit>:
        fonts : Maybe<&2, Face.Fonts> <- Face.read("fonts")
        start(fonts, as)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    +as : List<&2, String> = List.drop(&2, String, events.args(args), 1n)
    main.go(as, args.ok(as, 0))
