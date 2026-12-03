# Laws of the input stage (STAGE.bend) on small screens laid out with FACE.bend's law fonts in a 400
# by 300 window. A law plays a list of window events the way the shell does: before each event the
# focused field is synced with the value the app holds (the app here takes every typed value), the
# screen is laid out with the stage's environment and the stage takes what the layout answered; then
# the event is fed. It compares the messages told (in order) or what the stage holds after.
#
# The screens (`screen(k, value)`), boxes as (x, y, w, h):
#   1  two buttons in a column: mark #1 (0, 0, 100, 20) clicks go{1}, mark #2 (0, 20, 100, 20) clicks
#      go{2} and double-clicks dbl{2}.
#   2  mark #3 (0, 0, 100, 30), a button with no id (0, 30, 100, 20) clicking go{9}, and a layer below
#      mark #3, 60 by 40: it covers (0, 30)..(60, 70).
#   3  a one-line field #5 (0, 0, 100, 20) holding the value (input typed{""}, change chg{""},
#      key_down kd{5}), then buttons #1 and #2 (0, 20) and (0, 40).
#   4  the same field with 3 lines (0, 0, 100, 60), enterkeyhint="send" (as the shell would read it).
#   5  the field of 3 lines without it.
#   6  scroll #7 (100 by 50, content 70): inside it, scroll #8 (100 by 40 over 60) then a box 30 tall.
#   7  a stick scroll #7, 100 by 50 over three boxes 30 tall (content 90).
#   8  the one-line field inside a box with key_down kd{0}.
#   16 screen 1 with button #2 filled, another fill on hover (it paints, so it has ink).
import Base
import ./Web.bend as Web
import ./FACE.bend as Face
import ./VIEW.bend as View
import ./IMAP.bend as IMap
import ./PAINT.bend as Paint
import ./LAYOUT.bend as Layout
import ./STAGE.bend as Stage
import ./TEXT.bend as Text
import ./LOOK.bend as Look
import ./LOOK_CHAT.bend as LC
import ./NATIVE.bend as Native

type Ev is Data:
  go{n: U32}
  dbl{n: U32}
  kd{n: U32}
  typed{v: String}
  chg{v: String}

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def F() -> Face.Fonts:
  Face.law_fonts()

def sized(+w: U32, +h: U32) -> View.Look:
  View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [], [], [])

def btn(+id: U32, +n: U32) -> View.Node<Ev>:
  View.mark{id, View.el{"button", [Web.on{Web.click{go{n}}}], sized(100, 20), []}}

def btn2() -> View.Node<Ev>:
  View.mark{2, View.el{"button", [Web.on{Web.click{go{2}}}, Web.on{Web.double_click{dbl{2}}}], sized(100, 20), []}}

def col(+kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", [], View.look([], [], [], []), kids}

def field(+v: String, +lines: U32) -> View.Node<Ev>:
  View.field{"input", [Web.on{Web.input{typed{""}}}, Web.on{Web.change{chg{""}}}, Web.on{Web.key_down{kd{5}}}], sized(100, (lines * 20 : U32)), 5, v, "", lines}

def boxes(+n: Nat, +h: U32) -> List<&2, View.Node<Ev>>:
  match n:
    case 0n:
      []
    case 1n+m:
      View.el{"i", [], sized(100, h), []} <> boxes(m, h)

def clicky(+id: U32, +w: U32, +h: U32, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.mark{id, View.el{"button", [Web.on{Web.click{go{id}}}], sized(w, h), kids}}

# The four trees where position and ancestry part: a small button #2 over a big one #1 in a stack #3
# (0, 0, 100, 50); a child #5 (100 wide) wider than its parent #4 (60 by 20, at y 50); a button #8 half
# clipped by its scroll #6 (100 by 30 at y 70, a filler 20 tall before it), inside a box #9; an opener
# #10 (y 100) in a box #12 whose layer below #10 holds an item #11 (y 120).
def trees.stack() -> View.Node<Ev>:
  View.mark{3, View.el{"div", [Web.on{Web.click{go{3}}}], View.look([View.dir{View.stack{}}, View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), [clicky(1, 100, 50, []), clicky(2, 40, 20, [])]}}

def trees.over() -> View.Node<Ev>:
  clicky(4, 60, 20, [clicky(5, 100, 20, [])])

def trees.clip() -> View.Node<Ev>:
  View.mark{9, View.el{"div", [Web.on{Web.click{go{9}}}], View.look([], [], [], []), [View.scroll{"div", [], sized(100, 30), 6, View.vertical{}, False{}, [View.el{"i", [], sized(100, 20), []}, clicky(8, 100, 20, [])]}]}}

def trees.menu() -> View.Node<Ev>:
  View.mark{12, View.el{"div", [Web.on{Web.click{go{12}}}], View.look([], [], [], []), [clicky(10, 100, 20, []), View.layer{1, View.below{10, View.start{}, 0}, clicky(11, 100, 20, [])}]}}

# Parts with keys k, k + 1, ... (a virtual list's rows: each is a line of text, 18 px).
def pts(n: Nat, +k: U32) -> List<&2, View.Node<Ev>>:
  match n:
    case 0n:
      []
    case 1n+m:
      View.part{k, 1} <> pts(m, (k + 1 : U32))

def cat.nodes(xs: List<&2, View.Node<Ev>>, +ys: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat.nodes(rest, ys)

def screen(+k: U32, +v: String) -> View.Node<Ev>:
  match k:
    case 1:
      col([btn(1, 1), btn2()])
    case 2:
      col([View.mark{3, View.el{"m", [], sized(100, 30), []}}, View.el{"button", [Web.on{Web.click{go{9}}}], sized(100, 20), []}, View.layer{1, View.below{3, View.start{}, 0}, View.el{"i", [], sized(60, 40), []}}])
    case 3:
      col([field(v, 1), btn(1, 1), btn(2, 2)])
    case 4:
      col([field(v, 3)])
    case 5:
      col([field(v, 3)])
    case 6:
      View.scroll{"div", [], sized(100, 50), 7, View.vertical{}, False{}, [View.scroll{"div", [], sized(100, 40), 8, View.vertical{}, False{}, boxes(2n, 30)}, View.el{"i", [], sized(100, 30), []}]}
    case 7:
      View.scroll{"div", [], sized(100, 50), 7, View.vertical{}, True{}, boxes(3n, 30)}
    case 9:
      col([field(v, 1), btn(1, 1), btn(2, 2)])
    case 10:
      col([trees.stack(), trees.over(), trees.clip(), trees.menu()])
    case 11:
      View.scroll{"div", [], sized(100, 40), 7, View.vertical{}, False{}, [btn(21, 21), btn(22, 22), btn(23, 23), btn(24, 24)]}
    case 12:
      col([View.scroll{"div", [], sized(100, 30), 7, View.vertical{}, False{}, [field(v, 1), View.el{"i", [], sized(100, 60), []}]}])
    case 13:
      View.scroll{"div", [], sized(100, 50), 7, View.vertical{}, False{}, boxes(5n, 30)}
    case 14:
      View.scroll{"div", [], sized(100, 40), 7, View.vertical{}, False{}, [field(v, 5)]}
    case 26:
      View.el{"div", [], View.look([View.width{View.fix{400}}, View.height{View.fix{300}}], [], [], []), pick(List<&2, View.Node<Ev>>, String.is_empty(v), [col([btn(1, 1), btn(2, 2)])], [col([btn(1, 1), btn(2, 2)]), View.layer{1, View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, col([btn(3, 3), btn(4, 4)])}])}
    case 29:
      View.scroll{"div", [], sized(100, 50), 7, View.vertical{}, False{}, cat.nodes(pick(List<&2, View.Node<Ev>>, String.is_empty(v), [], pts(5n, 101)), pts(30n, 1))}
    case 28:
      col(pick(List<&2, View.Node<Ev>>, String.is_empty(v), [btn(1, 1)], [btn(1, 1), View.layer{1, View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, col([field(v, 1)])}]))
    case 27:
      col([btn(1, 1), btn(2, 2), btn(5, 5), View.layer{1, View.below{1, View.start{}, 0}, View.el{"i", [], sized(100, 20), []}}])
    case 15:
      View.scroll{"div", [], sized(100, 50), 7, View.vertical{}, True{}, boxes(pick(Nat, String.is_empty(v), 3n, 4n), 30)}
    case 16:
      col([btn(1, 1), View.mark{2, View.el{"button", [Web.on{Web.click{go{2}}}], View.look([View.width{View.fix{100}}, View.height{View.fix{20}}], [View.bg{15790320}], [], [View.on_hover{[View.bg{14737632}], []}]), []}}])
    case _:
      View.el{"div", [Web.on{Web.key_down{kd{0}}}], View.look([], [], [], []), [field(v, 1)]}

def fld(+k: U32, +v: String) -> Stage.Fld:
  Stage.Fld{v, pick(U32, U32.is_eq(k, 4) || U32.is_eq(k, 5), 3, pick(U32, U32.is_eq(k, 14), 5, 1)), U32.is_eq(k, 4)}

def parts(+s: U32, +k: U32) -> View.Node<Ev>:
  View.text{"part"}

def lay(+ff: Face.Fonts, +k: U32, +s: Stage.Stage<Ev>, +v: String) -> Layout.Out<Ev>:
  Layout.layout(~U32, ~Ev, ~parts, 0, screen(k, v), View.pen0(), Stage.env(Ev, s, ff, 400, 300, Layout.colors.light()), Layout.cache0(Ev))

# The state of a played script: the stage, every message told so far, the value the app holds.
type Sim is Data:
  Sim{s: Stage.Stage<Ev>, told: List<&2, Stage.Told<Ev>>, v: String}

def cat(xs: List<&2, Stage.Told<Ev>>, +ys: List<&2, Stage.Told<Ev>>) -> List<&2, Stage.Told<Ev>>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(rest, ys)

# The app takes every value an input hands over.
def adopt(ts: List<&2, Stage.Told<Ev>>, +v: String) -> String:
  match ts:
    case Nil{}:
      v
    case Con{Stage.Told{typed{x}, Some{Web.typed{+t}}}, rest}:
      adopt(rest, t)
    case Con{t, rest}:
      adopt(rest, v)

def after(+f: Stage.Fed<Ev>, +t: List<&2, Stage.Told<Ev>>, +v: String, +refuse: Bool) -> Sim:
  match f:
    case Stage.Fed{+s, +nt, w, c}:
      Sim{s, cat(t, nt), pick(String, refuse, v, adopt(nt, v))}

# The stage synced with the app's value and laid out: the screen and the stage that took it.
type Seen is Data:
  Seen{s: Stage.Stage<Ev>, out: Layout.Out<Ev>}

# As the shell does: sync, lay out, take what the layout answered, and lay out again (twice at most)
# while that moved what is drawn (a scroll first seen is stuck, a caret kept inside its value).
def see(+ff: Face.Fonts, +k: U32, +s: Stage.Stage<Ev>, +v: String) -> Seen:
  +s1 = Stage.sync(Ev, s, Some{fld(k, v)})
  +out = lay(ff, k, s1, v)
  +s2 = Stage.took(Ev, s1, out)
  +out2 = lay(ff, k, s2, v)
  +s3 = Stage.took(Ev, s2, out2)
  pick(Seen, U32.is_eq(Stage.rev(Ev, s1), Stage.rev(Ev, s2)), Seen{Stage.sync(Ev, s2, Some{fld(k, v)}), out}, Seen{Stage.sync(Ev, s3, Some{fld(k, v)}), out2})

def step.on(+seen: Seen, +t: List<&2, Stage.Told<Ev>>, +v: String, +e: Stage.In, +refuse: Bool) -> Sim:
  match seen:
    case Seen{+s, +out}:
      after(Stage.feed.in(Ev, s, out, e), t, v, refuse)

def step(+ff: Face.Fonts, +k: U32, +sim: Sim, +e: Stage.In) -> Sim:
  match sim:
    case Sim{+s, +t, +v}:
      step.on(see(ff, k, s, v), t, v, e, U32.is_eq(k, 9))

def play.go(+ff: Face.Fonts, +k: U32, es: List<&2, Stage.In>, +sim: Sim) -> Sim:
  match es:
    case Nil{}:
      sim
    case Con{+e, rest}:
      play.go(ff, k, rest, step(ff, k, sim, e))

# The script played on screen k from a fresh stage holding value v, then laid out once more.
def seen.s(+x: Seen) -> Stage.Stage<Ev>:
  match x:
    case Seen{s, out}:
      s

def fin(+ff: Face.Fonts, +k: U32, +sim: Sim) -> Sim:
  match sim:
    case Sim{+s, +t, +v}:
      Sim{seen.s(see(ff, k, s, v)), t, v}

def play(+ff: Face.Fonts, +k: U32, +v: String, +es: List<&2, Stage.In>) -> Sim:
  fin(ff, k, play.go(ff, k, es, Sim{Stage.stage0(Ev), [], v}))

def told(+sim: Sim) -> List<&2, Stage.Told<Ev>>:
  match sim:
    case Sim{s, t, v}:
      t

def stage(+sim: Sim) -> Stage.Stage<Ev>:
  match sim:
    case Sim{s, t, v}:
      s

def value(+sim: Sim) -> String:
  match sim:
    case Sim{s, t, v}:
      v

# Two numbers.
type P2 is Data:
  P2{a: U32, b: U32}

def focus(+sim: Sim) -> P2:
  P2{Stage.focused(Ev, stage(sim)), Stage.shown(Ev, stage(sim))}

def y.of(+sim: Sim, +id: U32) -> U32:
  Layout.scroll.y(Stage.scrolled(Ev, stage(sim), id))

# The caret and the anchor of the focused field.
def sel(+sim: Sim) -> P2:
  P2{Stage.caret(Ev, stage(sim)), Stage.anchor(Ev, stage(sim))}

# Screen 6's inner and outer offsets.
def ys(+sim: Sim) -> P2:
  P2{y.of(sim, 8), y.of(sim, 7)}

def down(+x: U32, +y: U32, +t: U32) -> Stage.In:
  Stage.i_press{x, y, t, 0, True{}}

def up(+x: U32, +y: U32, +t: U32) -> Stage.In:
  Stage.i_press{x, y, t, 0, False{}}

def click(+x: U32, +y: U32, +t: U32) -> List<&2, Stage.In>:
  [down(x, y, t), up(x, y, t)]

def move(+x: U32, +y: U32) -> Stage.In:
  Stage.i_move{x, y}

def key(+c: U32) -> Stage.In:
  Stage.i_key{c, True{}}

def key_up(+c: U32) -> Stage.In:
  Stage.i_key{c, False{}}

def text(+t: String) -> Stage.In:
  Stage.i_text{t}

def wheel(+x: U32, +y: U32, +dy: U32) -> Stage.In:
  Stage.i_scroll{x, y, 0, (dy * 4096 : U32)}

def cat3(xs: List<&2, Stage.In>, +ys: List<&2, Stage.In>) -> List<&2, Stage.In>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat3(rest, ys)

def all_within(xs: List<&2, U32>, +m: U32) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{x, rest}:
      (x <= m : U32) && all_within(rest, m)

def none() -> Maybe<&2, Web.Input>:
  None{}

def k(+name: String, +mods: U32, +code: U32) -> Maybe<&2, Web.Input>:
  Some{Web.key{name, mods, code}}

def tv(+v: String) -> Maybe<&2, Web.Input>:
  Some{Web.typed{v}}

# ---------- Clicks ----------

# LAW: down and up on the same node clicks it; down on one and up on another clicks nothing.
law click_needs_down_and_up_on_the_same_node:
  {[told(play(F(), 1, "", click(10, 5, 1000))), told(play(F(), 1, "", [down(10, 5, 1000), up(10, 25, 1000)]))] == [[Stage.Told{go{1}, none()}], []] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: dragging off a node before the up cancels its click; the press is the id under the down until
# the up, wherever the pointer went.
law drag_off_cancels:
  {(told(play(F(), 1, "", [down(10, 5, 1000), move(10, 25), up(10, 25, 1200)])), Stage.press(Ev, stage(play(F(), 1, "", [down(10, 5, 1000), move(10, 25)])))) == ([], 1) : List<&2, Stage.Told<Ev>> & U32}

# LAW: a node behind a layer's box is not clicked; beside the layer it is.
law a_layer_covers_what_is_behind_it:
  {[told(play(F(), 2, "", click(10, 35, 1000))), told(play(F(), 2, "", click(80, 35, 1000)))] == [[], [Stage.Told{go{9}, none()}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: only the main button clicks.
law only_the_main_button_clicks:
  {told(play(F(), 1, "", [Stage.i_press{10, 5, 1000, 2, True{}}, Stage.i_press{10, 5, 1000, 2, False{}}])) == [] : List<&2, Stage.Told<Ev>>}

# LAW: the second click of a series (same node, within 500 ms and 4 px) also double-clicks, after its
# click; 600 ms later it is a new series.
law double_click_timing:
  {[told(play(F(), 1, "", [down(10, 25, 1000), up(10, 25, 1050), down(12, 27, 1300), up(12, 27, 1350)])), told(play(F(), 1, "", [down(10, 25, 1000), up(10, 25, 1050), down(10, 25, 1600), up(10, 25, 1650)]))] == [[Stage.Told{go{2}, none()}, Stage.Told{go{2}, none()}, Stage.Told{dbl{2}, none()}], [Stage.Told{go{2}, none()}, Stage.Told{go{2}, none()}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# ---------- Hover ----------

# LAW: the hover is the front-most id under the pointer; leaving the window clears it; a node with no
# id shows none (screen 2's button).
law hover_follows_the_pointer:
  {[Stage.hover(Ev, stage(play(F(), 1, "", [move(10, 25)]))), Stage.hover(Ev, stage(play(F(), 1, "", [move(10, 25), Stage.i_leave{}]))), Stage.hover(Ev, stage(play(F(), 2, "", [move(80, 35)]))), Stage.hover(Ev, stage(play(F(), 2, "", [move(80, 10)])))] == [2, 0, 0, 3] : List<&2, U32>}

# ---------- Focus ----------

# LAW: Tab walks the focus order (field #5, #1, #2) and wraps; Shift+Tab (the back tab, 25) from
# nothing goes to the last.
law tab_order_wraps:
  {[focus(play(F(), 3, "ab", [key(9)])), focus(play(F(), 3, "ab", [key(9), key(9)])), focus(play(F(), 3, "ab", [key(9), key(9), key(9)])), focus(play(F(), 3, "ab", [key(9), key(9), key(9), key(9)])), focus(play(F(), 3, "ab", [key(25)]))] == [P2{5, 5}, P2{1, 1}, P2{2, 2}, P2{5, 5}, P2{2, 2}] : List<&2, P2>}

# LAW: a click on a button focuses it without showing it; Tab from there shows the focus; a click on
# nothing focusable clears the focus.
law mouse_focus_is_not_shown:
  {[focus(play(F(), 3, "ab", click(10, 25, 1000))), focus(play(F(), 3, "ab", cat3(click(10, 25, 1000), [key(9)]))), focus(play(F(), 3, "ab", cat3(click(10, 25, 1000), click(200, 200, 2000))))] == [P2{1, 0}, P2{2, 2}, P2{0, 0}] : List<&2, P2>}

# LAW: Return and Space on a focused button click it (the Tab that left the field was the field's
# key_down; the button has none; Space clicks when it comes up); Return in a one-line field does not
# click.
law return_and_space_click:
  {[told(play(F(), 3, "ab", [key(9), key(9), key(13), key(32), key_up(32)])), told(play(F(), 3, "ab", [key(9), key(13)]))] == [[Stage.Told{kd{5}, k("tab", 0, 9)}, Stage.Told{go{1}, none()}, Stage.Told{go{1}, none()}], [Stage.Told{kd{5}, k("enter", 0, 13)}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# ---------- Fields ----------

# LAW: typed text reaches the app as the field's input with the WHOLE value (after its key_down);
# a click places the caret (at the end here); Tab into a field selects its text.
law typed_text_gives_the_whole_value:
  {[told(play(F(), 3, "ab", cat3(click(90, 10, 1000), [key(99), text("c")]))), told(play(F(), 3, "ab", [key(9), key(120), text("x")]))] == [[Stage.Told{kd{5}, k("c", 0, 67)}, Stage.Told{typed{""}, tv("abc")}], [Stage.Told{kd{5}, k("x", 0, 88)}, Stage.Told{typed{""}, tv("x")}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: Return in a one-line field inserts nothing and sends its change when the value changed since
# the focus; leaving the field changed sends it too.
law one_line_return_commits:
  {[told(play(F(), 3, "ab", [key(9), key(13)])), told(play(F(), 3, "ab", cat3(click(90, 10, 1000), [text("c"), key(13)]))), told(play(F(), 3, "ab", cat3(click(90, 10, 1000), [text("c"), key(9)])))] == [[Stage.Told{kd{5}, k("enter", 0, 13)}], [Stage.Told{typed{""}, tv("abc")}, Stage.Told{kd{5}, k("enter", 0, 13)}, Stage.Told{chg{""}, tv("abc")}], [Stage.Told{typed{""}, tv("abc")}, Stage.Told{kd{5}, k("tab", 0, 9)}, Stage.Told{chg{""}, tv("abc")}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: with enterkeyhint="send", Return and Cmd+Return insert nothing (the app gets the key_down) and
# Shift+Return inserts a newline (after Shift's own key_down).
law send_field_return_rules:
  {[value(play(F(), 4, "ab", [key(9), key(13)])), value(play(F(), 4, "ab", [key(9), key(65591), key(13)])), value(play(F(), 4, "ab", [key(9), key(63235), key(65592), key(13)]))] == ["ab", "ab", "ab\n"] : List<&2, String>}

# LAW: without it, Return inserts a newline (replacing the selection Tab made); Cmd+Return does not.
law plain_field_return_inserts:
  {[told(play(F(), 5, "ab", [key(9), key(63235), key(13)])), told(play(F(), 5, "ab", [key(9), key(65591), key(13)]))] == [[Stage.Told{kd{5}, k("arrowright", 0, 39)}, Stage.Told{kd{5}, k("enter", 0, 13)}, Stage.Told{typed{""}, tv("ab\n")}], [Stage.Told{kd{5}, k("meta", 1, 91)}, Stage.Told{kd{5}, k("enter", 1, 13)}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: a key in a field reaches its key_down, then the key_down of the box around it.
law key_down_reaches_around:
  {told(play(F(), 8, "", [key(9), key(27)])) == [Stage.Told{kd{5}, k("escape", 0, 27)}, Stage.Told{kd{0}, k("escape", 0, 27)}] : List<&2, Stage.Told<Ev>>}

# LAW: a double click in a field selects a word, a triple click the paragraph; the second needs the
# first within 500 ms.
law clicks_select_in_a_field:
  {[sel(play(F(), 3, "ab cd", cat3(click(10, 10, 1000), click(10, 10, 1100)))), sel(play(F(), 3, "ab cd", cat3(click(10, 10, 1000), cat3(click(10, 10, 1100), click(10, 10, 1200))))), sel(play(F(), 3, "ab cd", cat3(click(10, 10, 1000), click(10, 10, 1700))))] == [P2{2, 0}, P2{5, 0}, P2{1, 1}] : List<&2, P2>}

# ---------- Scrolls ----------

# LAW: the wheel moves the innermost scroll under the pointer that can move that way; at its end, the
# next one out (inner #8 20 px down, then outer #7).
law scroll_chains_at_an_end:
  {[ys(play(F(), 6, "", [wheel(10, 10, Paint.neg(100))])), ys(play(F(), 6, "", [wheel(10, 10, Paint.neg(100)), wheel(10, 10, Paint.neg(100))]))] == [P2{20, 0}, P2{20, 20}] : List<&2, P2>}

# LAW: a stick scroll opens at its end, stuck; scrolled away it is not stuck; back at the end, stuck.
law stick_scroll_sticks_and_unsticks:
  {[Stage.scrolled(Ev, stage(play(F(), 7, "", [])), 7), Stage.scrolled(Ev, stage(play(F(), 7, "", [wheel(10, 10, 10)])), 7), Stage.scrolled(Ev, stage(play(F(), 7, "", [wheel(10, 10, 10), wheel(10, 10, Paint.neg(10))])), 7)] == [Layout.Scrolled{0, 40, True{}}, Layout.Scrolled{0, 30, False{}}, Layout.Scrolled{0, 40, True{}}] : List<&2, Layout.Scrolled>}

# ---------- The window ----------

# LAW: modifiers held when the window loses the focus are let go (Shift held, focus lost and back:
# Tab walks forward); hover and press are cleared.
law modifiers_cleared_on_focus_loss:
  {[Stage.s.mods(Ev, stage(play(F(), 3, "ab", [key(65592), Stage.i_focus{False{}}]))), Stage.focused(Ev, stage(play(F(), 3, "ab", [key(65592), Stage.i_focus{False{}}, Stage.i_focus{True{}}, key(9)]))), Stage.hover(Ev, stage(play(F(), 3, "ab", [move(10, 25), Stage.i_focus{False{}}]))), Stage.press(Ev, stage(play(F(), 3, "ab", [down(10, 25, 1000), Stage.i_focus{False{}}])))] == [0, 5, 0, 0] : List<&2, U32>}

# ---------- Bubbling, by ancestry ----------

# LAW: a click goes to the node under the point and every ancestor with a click, innermost first, as
# the web's event bubbles: the small button over a big sibling in a stack clicks itself and the stack,
# not the sibling; a child wider than its parent, clicked outside the parent, still reaches it; a button
# half clipped by its scroll reaches the box around the scroll; a menu item in a layer reaches the box
# its opener is written in.
law clicks_bubble_by_ancestry:
  {[told(play(F(), 10, "", click(10, 10, 1000))), told(play(F(), 10, "", click(80, 60, 1000))), told(play(F(), 10, "", click(10, 95, 1000))), told(play(F(), 10, "", cat3(click(10, 110, 1000), click(10, 130, 3000))))] == [[Stage.Told{go{2}, none()}, Stage.Told{go{3}, none()}], [Stage.Told{go{5}, none()}, Stage.Told{go{4}, none()}], [Stage.Told{go{8}, none()}, Stage.Told{go{9}, none()}], [Stage.Told{go{10}, none()}, Stage.Told{go{12}, none()}, Stage.Told{go{11}, none()}, Stage.Told{go{12}, none()}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# ---------- Focus into view ----------

# LAW: Tab onto a button below its scroll's viewport scrolls the least that shows it (#23 at 40..60 in a
# 40 px view: 20; #24: 40); Shift+Tab back onto #21 scrolls to its start.
law tab_scrolls_the_focus_into_view:
  {[y.of(play(F(), 11, "", [key(9), key(9)]), 7), y.of(play(F(), 11, "", [key(9), key(9), key(9)]), 7), y.of(play(F(), 11, "", [key(9), key(9), key(9), key(9)]), 7), y.of(play(F(), 11, "", [key(25)]), 7), y.of(play(F(), 11, "", [key(25), key(25), key(25), key(25)]), 7)] == [0, 20, 40, 40, 0] : List<&2, U32>}

# LAW: text typed into a focused field scrolled out of view reaches the app and brings the field back.
law typing_reaches_a_field_out_of_view:
  {(told(play(F(), 12, "ab", cat3(click(90, 10, 1000), [wheel(10, 10, Paint.neg(30)), text("c")]))), y.of(play(F(), 12, "ab", cat3(click(90, 10, 1000), [wheel(10, 10, Paint.neg(30)), text("c")])), 7)) == ([Stage.Told{typed{""}, tv("abc")}], 0) : List<&2, Stage.Told<Ev>> & U32}

# ---------- Page keys, fractions ----------

# LAW: with the pointer over a scroll (150 over 50: its end is 100), End goes to the end and Home to the
# start exactly, from any offset; PageDown moves a viewport less 40 px.
law home_and_end_are_exact:
  {[y.of(play(F(), 13, "", [move(10, 10), key(63277)]), 7), y.of(play(F(), 13, "", [move(10, 10), key(63275)]), 7), y.of(play(F(), 13, "", [move(10, 10), wheel(10, 10, Paint.neg(30)), key(63275)]), 7), y.of(play(F(), 13, "", [move(10, 10), key(63275), key(63273)]), 7), y.of(play(F(), 13, "", [move(10, 10), wheel(10, 10, Paint.neg(70)), key(63273)]), 7), y.of(play(F(), 13, "", [move(10, 10), key(63275), key(63275)]), 7)] == [10, 100, 100, 0, 0, 100] : List<&2, U32>}

# LAW: the wheel's fractions add up: two half-pixel steps move one pixel, one alone none.
law wheel_fractions_add_up:
  {[y.of(play(F(), 13, "", [Stage.i_scroll{10, 10, 0, Paint.neg(2048)}]), 7), y.of(play(F(), 13, "", [Stage.i_scroll{10, 10, 0, Paint.neg(2048)}, Stage.i_scroll{10, 10, 0, Paint.neg(2048)}]), 7)] == [0, 1] : List<&2, U32>}

# ---------- Space, refused edits ----------

# LAW: Space clicks a focused button once, when it comes up; held (its repeats) it does nothing more;
# Return clicks on the way down.
law space_clicks_on_the_way_up:
  {[told(play(F(), 3, "ab", [key(9), key(9), key(32)])), told(play(F(), 3, "ab", [key(9), key(9), key(32), key(32), key(32), key_up(32)])), told(play(F(), 3, "ab", [key(9), key(9), key(13)]))] == [[Stage.Told{kd{5}, k("tab", 0, 9)}], [Stage.Told{kd{5}, k("tab", 0, 9)}, Stage.Told{go{1}, none()}], [Stage.Told{kd{5}, k("tab", 0, 9)}, Stage.Told{go{1}, none()}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: an app that refuses what is typed keeps its value: the stage reads it again before the next key
# (the caret stays within it), Return sends no change, leaving sends none.
law refused_edits_do_not_drift:
  {(told(play(F(), 9, "ab", cat3(click(90, 10, 1000), [text("x"), text("y"), key(13), key(9)]))), sel(play(F(), 9, "ab", cat3(click(90, 10, 1000), [text("x"), text("y")])))) == ([Stage.Told{typed{""}, tv("abx")}, Stage.Told{typed{""}, tv("aby")}, Stage.Told{kd{5}, k("enter", 0, 13)}, Stage.Told{kd{5}, k("tab", 0, 9)}], P2{2, 2}) : List<&2, Stage.Told<Ev>> & P2}

# ---------- Second pass ----------

# LAW: in a field taller than its scroll (5 lines of 18 px in a 40 px view), Cmd+Down then a letter
# shows the caret's line (the last one, 72..90: the scroll goes to 50); the field's start is not what
# is shown.
law the_caret_line_of_a_tall_field_shows:
  {y.of(play(F(), 14, "1\n2\n3\n4\n5", [key(9), key(65591), key(63233), key_up(65591), text("q")]), 7) == 50 : U32}

# LAW: an edit the app refuses, in the middle of the text, leaves the caret where it was before it.
law a_refused_edit_puts_the_caret_back:
  {sel(play(F(), 9, "ab", cat3(click(90, 10, 1000), [key(63234), text("x")]))) == P2{1, 1} : P2}

# LAW: ten wheel events of 0.3 px (1229/4096 each, the nearest) move three pixels.
law small_wheel_steps_add_up:
  {y.of(play(F(), 13, "", [Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}, Stage.i_scroll{10, 10, 0, Paint.neg(1229)}]), 7) == 3 : U32}

# LAW: Cmd+Return and Ctrl+Return on a focused button do not click it (an app's shortcut); plain
# Return does.
law cmd_return_does_not_click_a_button:
  {[told(play(F(), 3, "ab", [key(9), key(9), key(65591), key(13)])), told(play(F(), 3, "ab", [key(9), key(9), key(65595), key(13)])), told(play(F(), 3, "ab", [key(9), key(9), key(13)]))] == [[Stage.Told{kd{5}, k("tab", 0, 9)}], [Stage.Told{kd{5}, k("tab", 0, 9)}], [Stage.Told{kd{5}, k("tab", 0, 9)}, Stage.Told{go{1}, none()}]] : List<&2, List<&2, Stage.Told<Ev>>>}

# ---------- The app sends a scroll to its end ----------

def sim.to_end(+sim: Sim, +id: U32) -> Sim:
  match sim:
    case Sim{+s, +t, +v}:
      Sim{Stage.to_end(Ev, s, id), t, v}

# The app's value changed (here: the stick scroll of screen 15 grows a row), laid out again.
def sim.grow(+ff: Face.Fonts, +sim: Sim, +v: String) -> Sim:
  match sim:
    case Sim{+s, +t, v0}:
      Sim{seen.s(see(ff, 15, s, v)), t, v}

def sc.of(+sim: Sim) -> Layout.Scrolled:
  Stage.scrolled(Ev, stage(sim), 7)

# LAW: a stick scroll (three rows of 30 in 50 px: its end is 40) scrolled up by the wheel is unstuck at
# 30; `to_end` puts it at its end, stuck; a row arriving keeps it at the (new) end, 70; a wheel up
# afterwards unsticks it.
law to_end_sticks_until_scrolled_away:
  {[sc.of(play(F(), 15, "", [wheel(10, 10, 10)])), sc.of(fin(F(), 15, sim.to_end(play(F(), 15, "", [wheel(10, 10, 10)]), 7))), sc.of(sim.grow(F(), fin(F(), 15, sim.to_end(play(F(), 15, "", [wheel(10, 10, 10)]), 7)), "x")), sc.of(step(F(), 15, sim.grow(F(), fin(F(), 15, sim.to_end(play(F(), 15, "", [wheel(10, 10, 10)]), 7)), "x"), wheel(10, 10, 10)))] == [Layout.Scrolled{0, 30, False{}}, Layout.Scrolled{0, 40, True{}}, Layout.Scrolled{0, 70, True{}}, Layout.Scrolled{0, 60, False{}}] : List<&2, Layout.Scrolled>}

# LAW: `to_end` of an id that is no scroll on the screen changes nothing.
law to_end_of_no_scroll_does_nothing:
  {Stage.rev(Ev, Stage.to_end(Ev, stage(play(F(), 15, "", [])), 99)) == Stage.rev(Ev, stage(play(F(), 15, "", []))) : U32}

# ---------- The display's scale ----------
#
# At scale s the screen is laid out in points and painted in pixels, and the window's events come in
# pixels: the shell turns them into points where they enter (STAGE.bend's `points`, here on the
# stage's own events: `pxs`). The script is played as above, laid out at s.

def lay.at(+ff: Face.Fonts, +k: U32, +s: Stage.Stage<Ev>, +v: String, +sc: U32) -> Layout.Out<Ev>:
  Layout.layout(~U32, ~Ev, ~parts, 0, screen(k, v), View.pen0(), Layout.env.scaled(Stage.env(Ev, s, ff, 400, 300, Layout.colors.light()), sc), Layout.cache0(Ev))

def see.at(+ff: Face.Fonts, +k: U32, +s: Stage.Stage<Ev>, +v: String, +sc: U32) -> Seen:
  +s1 = Stage.sync(Ev, s, Some{fld(k, v)})
  +out = lay.at(ff, k, s1, v, sc)
  +s2 = Stage.took(Ev, s1, out)
  +out2 = lay.at(ff, k, s2, v, sc)
  +s3 = Stage.took(Ev, s2, out2)
  pick(Seen, U32.is_eq(Stage.rev(Ev, s1), Stage.rev(Ev, s2)), Seen{s2, out}, Seen{s3, out2})

def step.at(+ff: Face.Fonts, +k: U32, +sc: U32, +sim: Sim, +e: Stage.In) -> Sim:
  match sim:
    case Sim{+s, +t, +v}:
      step.on(see.at(ff, k, s, v, sc), t, v, e, U32.is_eq(k, 9))

def play.at.go(+ff: Face.Fonts, +k: U32, +sc: U32, es: List<&2, Stage.In>, +sim: Sim) -> Sim:
  match es:
    case Nil{}:
      sim
    case Con{+e, rest}:
      play.at.go(ff, k, sc, rest, step.at(ff, k, sc, sim, e))

def pts.ins(+p: Stage.Pts) -> List<&2, Stage.In>:
  match p:
    case Stage.Pts{xs, q}:
      xs

# Events in pixels at scale sc, as the shell hands them to the stage: in points.
def pxs(+es: List<&2, Stage.In>, +sc: U32) -> List<&2, Stage.In>:
  pts.ins(Stage.ins.points(es, Stage.px.of(sc), Nil{}))

# The script (in pixels) played on screen k laid out at scale sc.
def play.at(+ff: Face.Fonts, +k: U32, +v: String, +sc: U32, +es: List<&2, Stage.In>) -> Sim:
  play.at.go(ff, k, sc, pxs(es, sc), Sim{Stage.stage0(Ev), [], v})

# LAW: at scale 2 a click at pixel (2x, 2y) hits what a click at point (x, y) hits at scale 1, and so
# does one at (2x+1, 2y+1) (the same point's pixels); pixel (20, 41) is point (10, 20): button #2.
law scaled_click_hits_the_same:
  {[told(play.at(F(), 1, "", 2, click(20, 10, 1000))), told(play.at(F(), 1, "", 2, click(21, 51, 1000))), told(play.at(F(), 1, "", 2, click(20, 41, 1000)))] == [told(play(F(), 1, "", click(10, 5, 1000))), told(play(F(), 1, "", click(10, 25, 1000))), told(play(F(), 1, "", click(10, 20, 1000)))] : List<&2, List<&2, Stage.Told<Ev>>>}

# LAW: at scale 2 the hover under pixel (2x, 2y) is the one under point (x, y) at scale 1.
law scaled_hover_is_the_same:
  {[Stage.hover(Ev, stage(play.at(F(), 1, "", 2, [move(20, 50)]))), Stage.hover(Ev, stage(play.at(F(), 1, "", 2, [move(20, 39)]))), Stage.hover(Ev, stage(play.at(F(), 2, "", 2, [move(160, 70)])))] == [Stage.hover(Ev, stage(play(F(), 1, "", [move(10, 25)]))), Stage.hover(Ev, stage(play(F(), 1, "", [move(10, 19)]))), Stage.hover(Ev, stage(play(F(), 2, "", [move(80, 35)])))] : List<&2, U32>}

# LAW: at scale 2 a wheel delta of d pixels scrolls d/2 points (60 px: 30 points, as 30 px at scale
# 1), with the fractions kept: three steps of 1 px are 1.5 points (1 whole), four are 2.
law scaled_wheel_scrolls_points:
  {[y.of(play.at(F(), 13, "", 2, [wheel(20, 20, Paint.neg(60))]), 7), y.of(play(F(), 13, "", [wheel(10, 10, Paint.neg(30))]), 7), y.of(play.at(F(), 13, "", 2, [wheel(20, 20, Paint.neg(1)), wheel(20, 20, Paint.neg(1)), wheel(20, 20, Paint.neg(1))]), 7), y.of(play.at(F(), 13, "", 2, [wheel(20, 20, Paint.neg(1)), wheel(20, 20, Paint.neg(1)), wheel(20, 20, Paint.neg(1)), wheel(20, 20, Paint.neg(1))]), 7)] == [30, 30, 1, 2] : List<&2, U32>}

# LAW: nothing of a delta is lost in the division: three deltas of -1/4096 px at scale 2 are
# -1, 0, -1 4096ths of a point, and 1/4096 px is kept for the next one (-3 = 2 x -2 + 1).
law scaled_wheel_keeps_the_remainder:
  {Stage.ins.points([Stage.i_scroll{0, 0, 0, Paint.neg(1)}, Stage.i_scroll{0, 0, 0, Paint.neg(1)}, Stage.i_scroll{0, 0, 0, Paint.neg(1)}], Stage.px.of(2), Nil{}) == Stage.Pts{[Stage.i_scroll{0, 0, 0, Paint.neg(1)}, Stage.i_scroll{0, 0, 0, 0}, Stage.i_scroll{0, 0, 0, Paint.neg(1)}], Stage.Px{2, 0, 1}} : Stage.Pts}

# LAW: at scale 1 every event passes unchanged and nothing is kept.
law scale_one_changes_no_event:
  {Stage.ins.points([down(10, 5, 1000), move(3, 4), Stage.i_scroll{1, 2, Paint.neg(1229), 7}, key(9), Stage.i_leave{}], Stage.px.of(1), Nil{}) == Stage.Pts{[down(10, 5, 1000), move(3, 4), Stage.i_scroll{1, 2, Paint.neg(1229), 7}, key(9), Stage.i_leave{}], Stage.Px{1, 0, 0}} : Stage.Pts}

def laid.at(+sim: Sim, +k: U32, +sc: U32) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, lay.at(F(), k, stage(sim), "", sc))

# LAW: at scale 2 the pixels a hover moving onto screen 16's button #2 repaints (NATIVE's `states.area`, what the
# shell patches) are its ink (0, 20, 100, 20 points) times 2; at scale 1 the ink itself.
law scaled_hover_patch_is_ink_times_scale:
  {[Native.states.area(Ev, 0, 2, 0, 0, 0, 0, laid.at(play.at(F(), 16, "", 2, []), 16, 2), laid.at(play.at(F(), 16, "", 2, [move(20, 50)]), 16, 2), 2), Native.states.area(Ev, 0, 2, 0, 0, 0, 0, laid.at(play(F(), 16, "", []), 16, 1), laid.at(play(F(), 16, "", [move(10, 25)]), 16, 1), 1)] == [Paint.Area{0, 40, 200, 40}, Paint.Area{0, 20, 100, 20}] : List<&2, Paint.Area>}

# ---------- What the keyboard can reach ----------

# The app's value changed on screen k (26: buttons #1, #2 and, when the value is not empty, a full-window layer holding #3, #4; 27: #1, #2, #5 and a layer over #2's box), laid out again.
def sim.seek(+ff: Face.Fonts, +k: U32, +sim: Sim, +v: String) -> Sim:
  match sim:
    case Sim{+s, +t, v0}:
      Sim{seen.s(see(ff, k, s, v)), t, v}

def fo(+sim: Sim) -> U32:
  Stage.focused(Ev, stage(sim))

# LAW: with a full-window layer open over buttons #1 and #2, Tab and Shift+Tab cycle the layer's #3 and #4
# only, wrapping inside it.
law tab_stays_in_a_full_window_layer:
  {[fo(play(F(), 26, "x", [key(9)])), fo(play(F(), 26, "x", [key(9), key(9)])), fo(play(F(), 26, "x", [key(9), key(9), key(9)])), fo(play(F(), 26, "x", [key(25)])), fo(play(F(), 26, "x", [key(25), key(25)]))] == [3, 4, 3, 4, 3] : List<&2, U32>}

# LAW: a layer covering only #2's box: #1 and #5, outside it, stay in the cycle; #2 does not.
law tab_skips_what_a_layer_covers:
  {[fo(play(F(), 27, "", [key(9)])), fo(play(F(), 27, "", [key(9), key(9)])), fo(play(F(), 27, "", [key(9), key(9), key(9)]))] == [1, 5, 1] : List<&2, U32>}

# LAW: the layer closing gives the whole screen back to Tab (its focused #3 is gone: no focus, then #1);
# a layer opening over the focused #1 moves the focus to the layer's first control, #3.
law layers_closing_and_opening_move_the_focus:
  {[fo(sim.seek(F(), 26, play(F(), 26, "x", [key(9)]), "")), fo(step(F(), 26, sim.seek(F(), 26, play(F(), 26, "x", [key(9)]), ""), key(9))), fo(sim.seek(F(), 26, play(F(), 26, "", [key(9)]), "x"))] == [0, 1, 3] : List<&2, U32>}

# ---------- Focus given before the layout has the node ----------

# The app opens a layer (its value becomes v, screen 28's layer holds field #5 then) and focuses #5 in the
# same frame, before any layout has the field: the stage keeps the request and the next layout gives it.
def sim.open_focus(+ff: Face.Fonts, +sim: Sim, +v: String) -> Sim:
  match sim:
    case Sim{+s, +t, v0}:
      Sim{Stage.fed.stage(Ev, Stage.focus(Ev, s, lay(ff, 28, s, v0), 5)), t, v}

# LAW: a field focused by the app in the frame its layer opens takes the next event's text.
law focus_on_a_field_that_just_appeared_takes_text:
  {told(fin(F(), 28, step(F(), 28, sim.open_focus(F(), play(F(), 28, "", []), "o"), text("x")))) == [Stage.Told{typed{""}, tv("ox")}] : List<&2, Stage.Told<Ev>>}

# ---------- A scroll's place ----------

# Screen 29: a virtual list #7 (50 px tall) of 30 parts (keys 1..30, 18 px each); with a value, five
# parts (keys 101..105) come before them. These laws carry the layout's cache from call to call, as the
# shell does (the virtual list's anchor lives there).
def layc(+ff: Face.Fonts, +k: U32, +s: Stage.Stage<Ev>, +v: String, +c: Layout.Cache<Ev>) -> Layout.Out<Ev>:
  Layout.layout(~U32, ~Ev, ~parts, 0, screen(k, v), View.pen0(), Stage.env(Ev, s, ff, 400, 300, Layout.colors.light()), c)

type Tr is Data:
  Tr{s: Stage.Stage<Ev>, out: Layout.Out<Ev>}

def tr.of(+s: Stage.Stage<Ev>, +out: Layout.Out<Ev>) -> Tr:
  Tr{Stage.took(Ev, s, out), out}

def tr0(+ff: Face.Fonts, +k: U32, +v: String) -> Tr:
  tr.of(Stage.stage0(Ev), layc(ff, k, Stage.stage0(Ev), v, Layout.cache0(Ev)))

# One event, then a layout (value v).
def tr.ev(+ff: Face.Fonts, +k: U32, +v: String, +t: Tr, +e: Stage.In) -> Tr:
  match t:
    case Tr{+s, +out}:
      +s2 = Stage.fed.stage(Ev, Stage.feed.in(Ev, s, out, e))
      tr.of(s2, layc(ff, k, s2, v, Layout.out.cache(Ev, out)))

# A layout with the value v (the content changed, or not).
def tr.lay(+ff: Face.Fonts, +k: U32, +v: String, +t: Tr) -> Tr:
  match t:
    case Tr{+s, +out}:
      tr.of(s, layc(ff, k, s, v, Layout.out.cache(Ev, out)))

def tr.kept(+ff: Face.Fonts, +k: U32, +v: String, +r: Stage.Kept<Ev>) -> Tr:
  match r:
    case Stage.Kept{+s, +c}:
      tr.of(s, layc(ff, k, s, v, c))

# The app puts scroll id at place p, then a layout.
def tr.set(+ff: Face.Fonts, +k: U32, +v: String, +t: Tr, +id: U32, +p: Stage.Place) -> Tr:
  match t:
    case Tr{+s, +out}:
      tr.kept(ff, k, v, Stage.place.set(Ev, s, Layout.out.cache(Ev, out), id, p))

def tr.place(+t: Tr, +id: U32) -> Maybe<&2, Stage.Place>:
  match t:
    case Tr{+s, +out}:
      Stage.place(Ev, s, out, id)

def place.get(+m: Maybe<&2, Stage.Place>) -> Stage.Place:
  match m:
    case None{}:
      Stage.place_px{0, 0}
    case Some{p}:
      p

# A row place's key and how far into the row (0, 0 for any other place).
def place.row(+p: Stage.Place) -> P2:
  match p:
    case Stage.place_row{k, d, x, y}:
      P2{k, d}
    case _:
      P2{0, 0}

def down.px(+n: U32) -> Stage.In:
  Stage.i_scroll{10, 10, 0, Paint.neg((n * 4096 : U32))}

def up.px(+n: U32) -> Stage.In:
  Stage.i_scroll{10, 10, 0, (n * 4096 : U32)}

# Scrolled 100 px down the list (row key 6 at the top, 10 px into it).
def tr.down(+ff: Face.Fonts) -> Tr:
  tr.ev(ff, 29, "", tr.ev(ff, 29, "", tr0(ff, 29, ""), Stage.i_move{10, 10}), down.px(100))

# LAW: a place read and set again on the same content is the same place (after the person scrolled
# elsewhere), at the same offset.
law place_read_then_set_is_the_identity:
  {(tr.place(tr.set(F(), 29, "", tr.ev(F(), 29, "", tr.down(F()), up.px(40)), 7, place.get(tr.place(tr.down(F()), 7))), 7), tr.place(tr.down(F()), 7)) == (tr.place(tr.down(F()), 7), Some{Stage.place_row{6, 10, 0, 100}}) : Maybe<&2, Stage.Place> & Maybe<&2, Stage.Place>}

# LAW: set on content that changed (five rows came before), the list shows the same row at its top, the
# same distance into it.
law place_on_changed_content_lands_on_the_same_row:
  {place.row(place.get(tr.place(tr.set(F(), 29, "x", tr.lay(F(), 29, "x", tr.ev(F(), 29, "", tr.down(F()), up.px(40))), 7, place.get(tr.place(tr.down(F()), 7))), 7))) == P2{6, 10} : P2}

# LAW: a place set for an id that is no scroll on the screen is dropped; a list at its end reads as at
# its end.
law place_for_no_scroll_is_dropped:
  {(Stage.rev(Ev, Stage.kept.stage(Ev, Stage.place.set(Ev, Stage.stage0(Ev), Layout.cache0(Ev), 99, Stage.place_end{}))), place.get(tr.place(tr.ev(F(), 29, "", tr.down(F()), down.px(2000)), 7))) == (0, Stage.place_end{}) : U32 & Stage.Place}

# LAW: Control with the main button is a secondary click: no click, no focus.
law control_click_is_a_secondary_click:
  {(told(play(F(), 1, "", [key(65595), down(10, 5, 1000), up(10, 5, 1050)])), Stage.focused(Ev, stage(play(F(), 1, "", [key(65595), down(10, 5, 1000), up(10, 5, 1050)])))) == ([], 0) : List<&2, Stage.Told<Ev>> & U32}

# ---------- Paste ----------

def ins(es: List<&2, Event>) -> List<&2, Stage.In>:
  match es:
    case Nil{}:
      Nil{}
    case Con{+e, rest}:
      Stage.in.of(e) <> ins(rest)

# Cmd down, V down, V up, Cmd up.
def cmd_v() -> List<&2, Event>:
  [Key{65591, True{}}, Key{118, True{}}, Key{118, False{}}, Key{65591, False{}}]

# LAW: the clipboard's text comes as Text right after the paste key, and the frame is said to paste.
law paste_key_is_followed_by_the_clipboard:
  {(ins(Stage.pasted(cmd_v(), 0, "hi")), Stage.pastes(cmd_v(), 0)) == ([key(65591), key(118), text("hi"), key_up(118), key_up(65591)], True{}) : List<&2, Stage.In> & Bool}

# LAW: the paste key is V going down with Cmd held (either Cmd, held before the frame or in it, Shift
# or not), and not with Alt or Ctrl, not V coming up, not another key, not after Cmd was let go or the
# window lost the focus.
law which_keys_paste:
  {[Stage.pastes([Key{118, True{}}], 2), Stage.pastes([Key{65590, True{}}, Key{118, True{}}], 0), Stage.pastes([Key{118, True{}}], 6), Stage.pastes([Key{118, True{}}], 0), Stage.pastes([Key{118, False{}}], 2), Stage.pastes([Key{99, True{}}], 2), Stage.pastes([Key{118, True{}}], 18), Stage.pastes([Key{118, True{}}], 34), Stage.pastes([Key{65591, True{}}, Key{65591, False{}}, Key{118, True{}}], 0), Stage.pastes([Focus{False{}}, Key{118, True{}}], 2)]
    == [True{}, True{}, True{}, False{}, False{}, False{}, False{}, False{}, False{}, False{}] : List<&2, Bool>}

# LAW: a paste is inserted where typed text would be: at the caret of the focused field, a line
# break and a tab a space each in a one-line field and kept in a field of several lines, a carriage
# return dropped; over the selection (Cmd+A, then Cmd+V); and nowhere with no field focused.
law paste_inserts_in_the_focused_field:
  {[value(play(F(), 3, "ab", cat3(click(90, 10, 1000), ins(Stage.pasted(cmd_v(), 0, "c\nd\te\r\n"))))), value(play(F(), 4, "ab", cat3(click(90, 10, 1000), ins(Stage.pasted(cmd_v(), 0, "c\nd\te\r\n"))))), value(play(F(), 3, "ab", cat3(click(90, 10, 1000), ins(Stage.pasted([Key{65591, True{}}, Key{97, True{}}, Key{97, False{}}, Key{118, True{}}, Key{118, False{}}, Key{65591, False{}}], 0, "z"))))), value(play(F(), 3, "ab", ins(Stage.pasted(cmd_v(), 0, "c"))))]
    == ["abc d e ", "abc\nd\te\n", "z", "ab"] : List<&2, String>}

# ---------- Copy and cut ----------

# Cmd held, then the keys.
def cmd_keys(+ks: List<&2, Stage.In>) -> List<&2, Stage.In>:
  key(65591) <> ks

# What a copy or a cut left: the text kept for the clipboard, and the field's value.
type CV is Data:
  CV{clip: Maybe<&2, String>, value: String}

# The script played on screen 3 (a one-line field holding "ab"), after a click at the text's end.
def cv(+es: List<&2, Stage.In>) -> CV:
  CV{Stage.clip(Ev, stage(play(F(), 3, "ab", cat3(click(90, 10, 1000), es)))), value(play(F(), 3, "ab", cat3(click(90, 10, 1000), es)))}

# LAW: Cmd+C in a field keeps the selected text for the clipboard and leaves the value; Cmd+X keeps
# it and erases it; a part selected (Shift+Left from the end) is that part; a later copy replaces an
# earlier one.
law copy_and_cut_keep_the_selection:
  {[cv(cmd_keys([key(97), key(99)])), cv(cmd_keys([key(97), key(120)])), cv([key(65592), key(63234), key_up(65592), key(65591), key(99)]), cv([key(65592), key(63234), key_up(65592), key(65591), key(99), key(97), key(99)])]
    == [CV{Some{"ab"}, "ab"}, CV{Some{"ab"}, ""}, CV{Some{"b"}, "ab"}, CV{Some{"ab"}, "ab"}] : List<&2, CV>}

# LAW: nothing is kept, and nothing erased, with no selection (C, X), without Cmd, or with Alt or
# Ctrl held too; nothing is kept with no field focused; and once the shell took the text none waits.
law copy_and_cut_need_a_selection_and_cmd:
  {([cv(cmd_keys([key(99)])), cv(cmd_keys([key(120)])), cv([key(65591), key(97), key_up(65591), key(120)]), cv([key(65591), key(97), key(65594), key(120)]), cv([key(65591), key(97), key(65595), key(120)])], Stage.clip(Ev, stage(play(F(), 3, "ab", cmd_keys([key(97), key(99)])))), Stage.clip(Ev, Stage.clip.took(Ev, stage(play(F(), 3, "ab", cat3(click(90, 10, 1000), cmd_keys([key(97), key(99)])))))))
    == ([CV{None{}, "ab"}, CV{None{}, "ab"}, CV{None{}, "ab"}, CV{None{}, "ab"}, CV{None{}, "ab"}], None{}, None{}) : List<&2, CV> & Maybe<&2, String> & Maybe<&2, String>}

# LAW: a text the app asks to copy (a control of its own, as a code block's Copy) waits for the
# clipboard as a field's does, in place of one that waited; once the shell took it none waits.
law app_copy_waits_for_the_clipboard:
  {(Stage.clip(Ev, Stage.clip.put(Ev, stage(play(F(), 3, "ab", [])), "x y")), Stage.clip(Ev, Stage.clip.put(Ev, stage(play(F(), 3, "ab", cat3(click(90, 10, 1000), cmd_keys([key(97), key(99)])))), "z")), Stage.clip(Ev, Stage.clip.took(Ev, Stage.clip.put(Ev, stage(play(F(), 3, "ab", [])), "x y"))))
    == (Some{"x y"}, Some{"z"}, None{}) : Maybe<&2, String> & Maybe<&2, String> & Maybe<&2, String>}

