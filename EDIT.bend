# Edit: what a key or a click does to a text field, as pure functions. A field's value lives in the
# app's state (VIEW.bend's `field{.., id, value, hint, lines}`); the input stage (STAGE.bend) holds
# the caret and asks this file for the next value and caret after each key or click:
#
#   ed2 = Edit.apply(para, one, ed, op)
#
# `ed` is the value with its caret, anchor (the other end of the selection; equal to the caret: no
# selection), back (at a soft line break, the caret is at the end of the line before when True, as
# TEXT.bend's `back`) and goal (the x kept across consecutive Up and Down, `nogoal()` when none).
# `para` is the value as the layout set it (the field spot's `Text.Para`, LAYOUT.bend), for caret
# stops and visual lines; `one` says the field is one line. Indexes count code points.
#
# The rules (macOS text fields, NSTextView's key bindings):
# - Insert (`insert{text}`): the text replaces the selection; the caret goes after it. In a one-line
#   field a newline or a tab in the text becomes a space; control characters (below U+0020 but newline
#   and tab, DEL, U+0080..U+009F) and a carriage return are dropped. An insert of nothing leaves the
#   value as it was, the selection too.
# - Erase (`erase{fwd, by}`, Backspace and forward Delete): the selection when there is one; else from
#   the caret one stop back (forward), a word (Alt: to the start of the word before, to the end of the
#   word after, as the Alt moves below) or to the start (end) of the visual line (Cmd). At a line's
#   start (end) a line erase takes one stop instead (Cocoa's deleteToBeginningOfLine joins the lines).
# - A stop is a caret stop (TEXT.bend's `next_stop` / `prev_stop`): a base and what joins it (an accent
#   written as a combining mark, a skin tone, a flag) is one step.
# - Left / Right (`go{fwd, by, ext}`): one stop; with a selection and no Shift (`ext` False), the caret
#   goes to the selection's edge on that side and nothing else moves. Alt: by word. Cmd and Home / End:
#   to the start / end of the visual line (TEXT.bend's lines: at a soft break the end of a line is
#   reached with `back` True, so the caret stays on that line). Home and End moving the caret is a
#   deliberate choice, not macOS's: NSTextView scrolls on Home / End and leaves the caret where it is
#   (the web's Windows convention, which people expect in a chat box). Cmd+Up / Cmd+Down: the start / end of
#   the text (`by: doc{}`). With a selection and no Shift, a word, line or text move starts from the
#   selection's edge on its side. Shift (`ext`) moves the caret and keeps the anchor.
# - Up / Down (`vert{down, ext}`): the same x on the line above / below (TEXT.bend's `index_at` at the
#   line's top); the x of the first of consecutive Ups and Downs is kept (`goal`) so a short line on the
#   way does not pull the caret left. On the first line Up goes to index 0, on the last line Down to
#   the end. With a selection and no Shift, from its top (Up) or bottom (Down) edge. Any other op
#   forgets the goal.
# - Select all (`all{}`, Cmd+A): anchor 0, caret at the end.
# - Click (`click{at, back, ext, count}`): `at` and `back` come from `Text.index_at`/`index_back` on
#   the field's Para. One click puts the caret there; Shift+click extends the selection as macOS does:
#   the end of the selection away from the click stays (a click before the selection keeps its end,
#   one after it or inside it keeps its start) and the caret goes to the click; a double
#   click selects the word there; a triple click the paragraph (the line between two newlines, with its
#   ending newline, as NSTextView's triple click takes it).
# - Drag (`drag{at, back, s0, s1, count}`): with the button down after a click whose selection was
#   [s0, s1), the selection runs from the press to `at`; after a double click it grows by whole words
#   (the word under `at`), after a triple click by whole paragraphs.
#
# Words (for Alt moves, Alt erase, the double click and the word drag) are read by clusters: a caret
# stop with the characters that join it, classed by its first character (its base). So no word op lands
# inside a cluster ("❤️" with its variation selector, "👍🏽" with its skin tone are one unit). The
# clusters are found with FACE.bend's `joins` in the field's face, character by character, as
# TEXT.bend's `is_stop` reads its pieces (a character after a space, a tab or a newline starts one).
# Every result of `apply` is a caret stop within 0..n (a law runs every op over a table of such texts).
# The classes, as macOS's word breaks treat these characters:
# - A word character is a letter or a digit (ASCII letters and digits, the underscore, and every code
#   point from U+00C0 on, combining marks included, except the multiplication and division signs,
#   U+2000..U+2BFF (punctuation, symbols, arrows), U+3000..U+303F, the variation selectors
#   U+FE00..U+FE0F (when TEXT.bend counts one as a stop of its own), U+FE30..U+FE4F, U+FF00..U+FF0F and
#   U+FFF0 on), plus U+00AA, U+00B5 and U+00BA.
# - A space is U+0020, tab, newline, carriage return, U+00A0, U+2000..U+200A, U+2028, U+2029, U+202F,
#   U+205F, U+3000. Anything else is punctuation.
# - Inside a word, one "." or "'" or U+2019 between two word characters joins them ("bar.baz",
#   "don't" are one word), and one "," between two digits does ("1,000"); two in a row do not.
# - Alt+Right skips what is not a word, then the word: it stops at the end of the next word. Alt+Left
#   skips back what is not a word, then the word: it stops at the start of the word before.
# - A double click on a word cluster selects its word; on a space, the run of spaces; on punctuation,
#   that one cluster. The clicked cluster is the one after `at`, or the one before when that one is a
#   word cluster and the one after is not (a click on a word's right half lands after its last letter),
#   or when `at` is the end of the text.
#
# Not here: the clipboard (STAGE.bend's: a paste arrives as an insert, `pasted`; a copy or a cut keeps
# the selected text for the shell, `clip`, and a cut is an erase), undo (none in v1), the
# input method's composition (Bend draws none; its commits arrive as Text and are inserted), Emacs keys
# (Ctrl+A, Ctrl+E, Ctrl+K), Alt+Up / Alt+Down by paragraph (they move as Up / Down), page moves.

import Base
import ./TEXT.bend as Text
import ./FACE.bend as Face

# ---------- Types ----------

# What a move or an erase goes by: a caret stop, a word, a visual line, the whole text.
type By is Data:
  stop{}
  word{}
  line{}
  doc{}

type Op is Data:
  insert{text: String}
  erase{fwd: Bool, by: By}
  go{fwd: Bool, by: By, ext: Bool}
  vert{down: Bool, ext: Bool}
  all{}
  click{at: U32, back: Bool, ext: Bool, count: U32}
  drag{at: U32, back: Bool, s0: U32, s1: U32, count: U32}

type Ed is Data:
  Ed{value: String, caret: U32, anchor: U32, back: Bool, goal: U32}

# A range of indexes [a, b).
type Rg is Data:
  Rg{a: U32, b: U32}

# ---------- Small helpers ----------

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

# No goal x kept.
def nogoal() -> U32:
  4294967295

def len.go(s: String, +n: U32) -> U32:
  match s:
    case SNil{}:
      n
    case SCon{c, rest}:
      len.go(rest, (n + 1 : U32))

# How many code points.
def len(s: String) -> U32:
  len.go(s, 0)

def take(+s: String, +n: U32) -> String:
  String.take(s, U32.to_nat(n))

def drop(+s: String, +n: U32) -> String:
  String.drop(s, U32.to_nat(n))

def codes(s: String) -> List<&2, U32>:
  match s:
    case SNil{}:
      Nil{}
    case SCon{Chr{c}, rest}:
      c <> codes(rest)

def rev.go(xs: List<&2, U32>, acc: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      acc
    case Con{x, rest}:
      rev.go(rest, x <> acc)

# The characters before index i, nearest first.
def before(+s: String, +i: U32) -> List<&2, U32>:
  rev.go(codes(take(s, i)), Nil{})

# The characters from index i on.
def after(+s: String, +i: U32) -> List<&2, U32>:
  codes(drop(s, i))

def head(+xs: List<&2, U32>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{x, rest}:
      x

def lo(+c: U32, +a: U32) -> U32:
  U32.min(c, a)

def hi(+c: U32, +a: U32) -> U32:
  U32.max(c, a)

def clamp(+i: U32, +n: U32) -> U32:
  U32.min(i, n)

# ---------- Characters ----------

def within(+c: U32, +a: U32, +b: U32) -> Bool:
  (c >= a : U32) && (c <= b : U32)

def is_space(+c: U32) -> Bool:
  U32.is_eq(c, 32) || U32.is_eq(c, 9) || U32.is_eq(c, 10) || U32.is_eq(c, 13) || U32.is_eq(c, 160) || within(c, 8192, 8202) || U32.is_eq(c, 8232) || U32.is_eq(c, 8233) || U32.is_eq(c, 8239) || U32.is_eq(c, 8287) || U32.is_eq(c, 12288)

def is_digit(+c: U32) -> Bool:
  within(c, 48, 57)

def is_wordc(+c: U32) -> Bool:
  +ascii = is_digit(c) || within(c, 65, 90) || within(c, 97, 122) || U32.is_eq(c, 95)
  +latin = U32.is_eq(c, 170) || U32.is_eq(c, 181) || U32.is_eq(c, 186)
  +punct = U32.is_eq(c, 215) || U32.is_eq(c, 247) || within(c, 8192, 11263) || within(c, 12288, 12351) || within(c, 65024, 65039) || within(c, 65072, 65103) || within(c, 65280, 65295) || (c >= 65520 : U32)
  ascii || latin || ((c >= 192 : U32) && Bool.not(punct))

# Whether c, between the word character `left` and `right`, joins them into one word.
def joins(+left: U32, +c: U32, +right: U32) -> Bool:
  +mid = U32.is_eq(c, 46) || U32.is_eq(c, 39) || U32.is_eq(c, 8217)
  +num = U32.is_eq(c, 44) && is_digit(left) && is_digit(right)
  is_wordc(left) && is_wordc(right) && (mid || num)

# 0 a space, 1 a word character, 2 punctuation.
def kind(+c: U32) -> U32:
  pick(U32, is_wordc(c), 1, pick(U32, is_space(c), 0, 2))

# ---------- Words ----------
#
# Words are read cluster by cluster: a cluster is a caret stop and the characters that join it (TEXT.bend's
# stops), classed by its first character (its base). So a word move, a word erase, a double click and a
# word drag always land on caret stops, and an emoji with a skin tone or a variation selector is one unit.

# A cluster: how many code points, and its base.
type Cl is Data:
  Cl{n: U32, c: U32}

# The indexes that are not caret stops, in order, read from the Para as TEXT.bend's `is_stop` reads it
# (inside a fragment, a character that `Text.sticks` to the one before it in its run's style), in one
# walk over the fragments.
def ns.chars(s: String, +ff: Face.Fonts, +st: Text.Style, +j: U32, +prev: U32, +first: Bool, +acc: List<&2, U32>) -> List<&2, U32>:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      ns.chars(rest, ff, st, (j + 1 : U32), c, False{}, pick(List<&2, U32>, Bool.not(first) && Text.sticks(ff, st, prev, c), j <> acc, acc))

def ns.frags(fs: List<&2, Text.Frag>, +ff: Face.Fonts, +acc: List<&2, U32>) -> List<&2, U32>:
  match fs:
    case Nil{}:
      acc
    case Con{Text.Frag{+st, +at, k, +text, x, w}, rest}:
      ns.frags(rest, ff, ns.chars(text, ff, st, at, 0, True{}, acc))

def ns.lines(ls: List<&2, Text.Line>, +ff: Face.Fonts, +acc: List<&2, U32>) -> List<&2, U32>:
  match ls:
    case Nil{}:
      acc
    case Con{Text.Line{+fs, w, x, at, end, sf}, rest}:
      ns.lines(rest, ff, ns.frags(fs, ff, acc))

def nonstops(+p: Text.Para) -> List<&2, U32>:
  match p:
    case Text.Para{+ls, w, h, lh, n, fs}:
      rev.go(ns.lines(ls, Text.para.ff(p), Nil{}), Nil{})

def cl.close(+cn: U32, +cb: U32, +acc: List<&2, Cl>) -> List<&2, Cl>:
  pick(List<&2, Cl>, U32.is_eq(cn, 0), acc, Cl{cn, cb} <> acc)

def ns.head(+ns: List<&2, U32>) -> U32:
  match ns:
    case Nil{}:
      4294967295
    case Con{x, rest}:
      x

def ns.tail(+ns: List<&2, U32>) -> List<&2, U32>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{x, rest}:
      rest

# The clusters of cs from index i, last first: a character starts a cluster unless its index is the next
# of the non-stops (in order).
def cl.go(cs: List<&2, U32>, +ns: List<&2, U32>, +i: U32, +cn: U32, +cb: U32, +acc: List<&2, Cl>) -> List<&2, Cl>:
  match cs:
    case Nil{}:
      cl.close(cn, cb, acc)
    case Con{+c, rest}:
      +joined = U32.is_eq(ns.head(ns), i) && Bool.not(U32.is_eq(cn, 0))
      cl.go(rest, pick(List<&2, U32>, U32.is_eq(ns.head(ns), i), ns.tail(ns), ns), (i + 1 : U32), pick(U32, joined, (cn + 1 : U32), 1), pick(U32, joined, cb, c), pick(List<&2, Cl>, joined, acc, cl.close(cn, cb, acc)))

def cl.rev(xs: List<&2, Cl>, acc: List<&2, Cl>) -> List<&2, Cl>:
  match xs:
    case Nil{}:
      acc
    case Con{x, rest}:
      cl.rev(rest, x <> acc)

# The value's clusters, in order (p: the value as set).
def clusters(+p: Text.Para, +s: String) -> List<&2, Cl>:
  cl.rev(cl.go(codes(s), nonstops(p), 0, 0, 0, Nil{}), Nil{})

def frags.style(fs: List<&2, Text.Frag>, +d: Text.Style) -> Text.Style:
  match fs:
    case Nil{}:
      d
    case Con{Text.Frag{st, at, k, tx, x, w}, rest}:
      st

def lines.style(ls: List<&2, Text.Line>) -> Text.Style:
  match ls:
    case Nil{}:
      Text.Style{0, Face.regular(), 13}
    case Con{Text.Line{+fs, w, x, at, end, sf}, rest}:
      frags.style(fs, lines.style(rest))

# The style the value is set in (a field's run), to set a new value the same way.
def para.style(+p: Text.Para) -> Text.Style:
  match p:
    case Text.Para{ls, w, h, lh, n, fs}:
      lines.style(ls)

# A new value as the field will set it (its stops do not depend on the width).
def reset(+p: Text.Para, +one: Bool, +s: String) -> Text.Para:
  Text.lines(Text.measure1(Text.para.ff(p), Text.field_mode(Bool.not(one)), para.style(p), s), 100000, 18)

# The clusters before index i (nearest first), those from it on, and i itself put on the stop at or
# before it.
type Sp is Data:
  Sp{bf: List<&2, Cl>, af: List<&2, Cl>, i: U32}

def split.go(+cls: List<&2, Cl>, +i: U32, +at: U32, +bf: List<&2, Cl>) -> Sp:
  match cls:
    case Nil{}:
      Sp{bf, Nil{}, at}
    case Con{Cl{+n, +c}, +rest}:
      pick(Sp, ((at + n : U32) > i : U32), Sp{bf, cls, at}, split.go(rest, i, (at + n : U32), Cl{n, c} <> bf))

def split(+p: Text.Para, +s: String, +i: U32) -> Sp:
  split.go(clusters(p, s), i, 0, Nil{})

def sp.bf(+x: Sp) -> List<&2, Cl>:
  match x:
    case Sp{b, a, i}:
      b

def sp.af(+x: Sp) -> List<&2, Cl>:
  match x:
    case Sp{b, a, i}:
      a

def sp.i(+x: Sp) -> U32:
  match x:
    case Sp{b, a, i}:
      i

# The stop at or before index i.
def snap(+p: Text.Para, +s: String, +i: U32) -> U32:
  sp.i(split(p, s, i))

def cbase(+xs: List<&2, Cl>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{Cl{n, c}, rest}:
      c

def clen(+xs: List<&2, Cl>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{Cl{n, c}, rest}:
      n

def cl.empty(+xs: List<&2, Cl>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case _:
      False{}

def step(+i: U32, +n: U32, +back: Bool) -> U32:
  pick(U32, back, (i - n : U32), (i + n : U32))

# Walks clusters (forward from index i, or backward with the clusters nearest first): with `inw`
# False it skips what is not a word, then the word; with `inw` True only the word. `last` is the base
# just passed (the one beside the start). Answers where it stopped.
def span(cs: List<&2, Cl>, +i: U32, +back: Bool, +inw: Bool, +last: U32, done: Bool) -> U32:
  match cs done:
    case _ True{}:
      i
    case Nil{} False{}:
      i
    case Con{Cl{+n, +c}, +rest} False{}:
      +w = is_wordc(c)
      +on = pick(Bool, inw, w || joins(last, c, cbase(rest)), True{})
      span(rest, pick(U32, on, step(i, n, back), i), back, inw || w, c, Bool.not(on))

# Alt+Right: the end of the next word.
def word_end(+p: Text.Para, +s: String, +i: U32) -> U32:
  +x = split(p, s, i)
  span(sp.af(x), sp.i(x), False{}, False{}, 0, False{})

# Alt+Left: the start of the word before.
def word_start(+p: Text.Para, +s: String, +i: U32) -> U32:
  +x = split(p, s, i)
  span(sp.bf(x), sp.i(x), True{}, False{}, 0, False{})

# A run of one kind of cluster (spaces) from i, forward or backward.
def run(cs: List<&2, Cl>, +i: U32, +back: Bool, +k: U32, done: Bool) -> U32:
  match cs done:
    case _ True{}:
      i
    case Nil{} False{}:
      i
    case Con{Cl{+n, +c}, rest} False{}:
      +same = U32.is_eq(kind(c), k)
      run(rest, pick(U32, same, step(i, n, back), i), back, k, Bool.not(same))

def word.range.by(+k: U32, +bf: List<&2, Cl>, +af: List<&2, Cl>, +i: U32, +kb: U32) -> Rg:
  match k:
    case 1:
      Rg{span(bf, i, True{}, True{}, cbase(af), False{}), span(af, i, False{}, True{}, cbase(bf), False{})}
    case 0:
      Rg{run(bf, i, True{}, 0, False{}), run(af, i, False{}, 0, False{})}
    case _:
      pick(Rg, U32.is_eq(kb, 2), Rg{i, (i + clen(af) : U32)}, Rg{(i - clen(bf) : U32), i})

# What a double click at index i selects (see the header): [start, end), on cluster boundaries.
def word.range(+p: Text.Para, +s: String, +i: U32) -> Rg:
  +x = split(p, s, i)
  +ka = pick(U32, cl.empty(sp.bf(x)), 3, kind(cbase(sp.bf(x))))
  +kb = pick(U32, cl.empty(sp.af(x)), 3, kind(cbase(sp.af(x))))
  +k = pick(U32, U32.is_eq(kb, 1) || U32.is_eq(ka, 1), 1, pick(U32, U32.is_eq(kb, 3), ka, kb))
  pick(Rg, U32.is_eq(ka, 3) && U32.is_eq(kb, 3), Rg{0, 0}, word.range.by(k, sp.bf(x), sp.af(x), sp.i(x), kb))

# The paragraph around index i: from after the newline before it to after the newline after it (or
# the text's end).
def nl.back(cs: List<&2, U32>, +i: U32, done: Bool) -> U32:
  match cs done:
    case _ True{}:
      i
    case Nil{} False{}:
      i
    case Con{+c, rest} False{}:
      +nl = U32.is_eq(c, 10)
      nl.back(rest, pick(U32, nl, i, (i - 1 : U32)), nl)

def nl.fwd(cs: List<&2, U32>, +i: U32, done: Bool) -> U32:
  match cs done:
    case _ True{}:
      i
    case Nil{} False{}:
      i
    case Con{+c, rest} False{}:
      nl.fwd(rest, (i + 1 : U32), U32.is_eq(c, 10))

def para.range(+s: String, +i: U32) -> Rg:
  Rg{nl.back(before(s, i), i, False{}), nl.fwd(after(s, i), i, False{})}

# ---------- Visual lines (the Para) ----------

def para.lh(+p: Text.Para) -> U32:
  match p:
    case Text.Para{ls, w, h, lh, n, fs}:
      U32.max(lh, 1)

def para.n(+p: Text.Para) -> U32:
  match p:
    case Text.Para{ls, w, h, lh, n, fs}:
      n

def line.of(+p: Text.Para, +i: U32, +back: Bool) -> Text.Line & U32:
  match p:
    case Text.Para{ls, w, h, lh, n, fs}:
      Text.line_of(ls, i, back, 4294967295, Text.line0(), False{})

def line.start(r: Text.Line & U32) -> U32:
  match r:
    case (Text.Line{fs, w, x, at, end, sf}, k):
      at

def line.end(r: Text.Line & U32) -> U32 & Bool:
  match r:
    case (Text.Line{fs, w, x, at, end, sf}, k):
      (end, sf)

def pair.a(+r: Rg) -> U32:
  match r:
    case Rg{a, b}:
      a

def pair.b(+r: Rg) -> U32:
  match r:
    case Rg{a, b}:
      b

# The caret one line up or down at the goal x: (index, back, goal).
type Vt is Data:
  Vt{at: U32, back: Bool, goal: U32}

def vert.at(r: U32 & U32, +p: Text.Para, +n: U32, +goal: U32, +down: Bool) -> Vt:
  match r:
    case (+x, +y):
      +g = pick(U32, U32.is_eq(goal, nogoal()), x, goal)
      +lh = para.lh(p)
      +k = (y / lh : U32)
      +ny = pick(U32, down, (y + lh : U32), (y - lh : U32))
      +first = Bool.not(down) && U32.is_eq(k, 0)
      +last = down && ((k + 1 : U32) >= para.n(p) : U32)
      pick(Vt, first, Vt{0, False{}, g}, pick(Vt, last, Vt{n, False{}, g}, Vt{clamp(Text.index_at(p, g, ny), n), Text.index_back(p, g, ny), g}))

def vert.to(+p: Text.Para, +n: U32, +i: U32, +back: Bool, +goal: U32, +down: Bool) -> Vt:
  vert.at(Text.caret_at(p, i, back), p, n, goal, down)

# ---------- Moves ----------

type To is Data:
  To{at: U32, back: Bool}

def next(+p: Text.Para, +n: U32, +i: U32) -> U32:
  pick(U32, (i >= n : U32), n, clamp(Text.next_stop(p, i), n))

def prev(+p: Text.Para, +i: U32) -> U32:
  pick(U32, U32.is_eq(i, 0), 0, Text.prev_stop(p, i))

def line.to(+fwd: Bool, r: Text.Line & U32, +n: U32) -> To:
  match r:
    case (Text.Line{fs, w, x, +at, +end, +sf}, k):
      pick(To, fwd, To{clamp(end, n), sf && (end < n : U32)}, To{clamp(at, n), False{}})

# Where a move by `by` from index i (with its back) lands.
def move(+by: By, +fwd: Bool, +p: Text.Para, +s: String, +n: U32, +i: U32, +back: Bool) -> To:
  match by:
    case stop{}:
      To{pick(U32, fwd, next(p, n, i), prev(p, i)), False{}}
    case word{}:
      To{pick(U32, fwd, word_end(p, s, i), word_start(p, s, i)), False{}}
    case line{}:
      line.to(fwd, line.of(p, i, back), n)
    case doc{}:
      To{pick(U32, fwd, n, 0), False{}}

def to.at(+t: To) -> U32:
  match t:
    case To{at, b}:
      at

# What an erase with no selection removes: [from, to).
def erase.range(+by: By, +fwd: Bool, +p: Text.Para, +s: String, +n: U32, +i: U32, +back: Bool) -> Rg:
  +j = to.at(move(by, fwd, p, s, n, i, back))
  +k = pick(U32, U32.is_eq(j, i), pick(U32, fwd, next(p, n, i), prev(p, i)), j)
  pick(Rg, fwd, Rg{i, k}, Rg{k, i})

# ---------- Applying an op ----------

def clean.char(+c: U32, +one: Bool) -> U32:
  pick(U32, U32.is_eq(c, 10) || U32.is_eq(c, 9), pick(U32, one, 32, c), c)

def clean.drop(+c: U32) -> Bool:
  ((c < 32 : U32) && Bool.not(U32.is_eq(c, 10)) && Bool.not(U32.is_eq(c, 9))) || within(c, 127, 159) || U32.is_eq(c, 13)

def clean.k(drop: Bool, +c: U32, +one: Bool, rest: String) -> String:
  match drop:
    case True{}:
      rest
    case False{}:
      SCon{Chr{clean.char(c, one)}, rest}

# The text as it goes into the field (see the header).
def clean(s: String, +one: Bool) -> String:
  match s:
    case SNil{}:
      SNil{}
    case SCon{Chr{+c}, rest}:
      clean.k(clean.drop(c), c, one, clean(rest, one))

# The value with [a, b) replaced by t, the caret after t.
def replace(+s: String, +a: U32, +b: U32, +t: String) -> Ed:
  +k = (a + len(t) : U32)
  Ed{take(s, a) ++ t ++ drop(s, b), k, k, False{}, nogoal()}

def to.ed(+s: String, +t: To, +anchor: U32, +ext: Bool) -> Ed:
  match t:
    case To{+at, +bk}:
      Ed{s, at, pick(U32, ext, anchor, at), bk, nogoal()}

def vt.ed(+s: String, +t: Vt, +anchor: U32, +ext: Bool) -> Ed:
  match t:
    case Vt{+at, +bk, +g}:
      Ed{s, at, pick(U32, ext, anchor, at), bk, g}

def by.stop(+by: By) -> Bool:
  match by:
    case stop{}:
      True{}
    case _:
      False{}

# Drag: the selection from the press to `at`, by characters (1), words (2) or paragraphs (3).
def drag.ed(+p: Text.Para, +s: String, +at: U32, +bk: Bool, +s0: U32, +s1: U32, +count: U32) -> Ed:
  +r = pick(Rg, (count >= 3 : U32), para.range(s, at), word.range(p, s, at))
  +left = (at < s0 : U32)
  pick(Ed, U32.is_eq(count, 1) || U32.is_eq(count, 0), Ed{s, at, s0, bk, nogoal()}, Ed{s, pick(U32, left, pair.a(r), pair.b(r)), pick(U32, left, s1, s0), False{}, nogoal()})

# A click: the caret at `at`; Shift keeps the end of the selection away from the click (macOS: a click
# before the selection extends its start, one after it or inside it its end); two clicks a word, three
# the paragraph.
def click.ed(+p: Text.Para, +s: String, +at: U32, +bk: Bool, +ext: Bool, +l: U32, +h: U32, +count: U32) -> Ed:
  +r = pick(Rg, (count >= 3 : U32), para.range(s, at), word.range(p, s, at))
  pick(Ed, (count >= 2 : U32), Ed{s, pair.b(r), pair.a(r), False{}, nogoal()}, Ed{s, at, pick(U32, ext, pick(U32, (at < l : U32), h, l), at), bk, nogoal()})

def up.stop(+p: Text.Para, +n: U32, +i: U32) -> U32:
  pick(U32, Text.is_stop(p, i), i, U32.min(Text.next_stop(p, i), n))

# An edit's new value can join what was apart (a mark typed after a letter, a space between a keycap
# and a mark taken away): the caret and the anchor go forward to the next stop of the new value.
def settle(+p: Text.Para, +one: Bool, +e: Ed) -> Ed:
  match e:
    case Ed{+v, +c, +a, +b, +g}:
      +q = reset(p, one, v)
      +n = len(v)
      Ed{v, up.stop(q, n, c), up.stop(q, n, a), b, g}

def apply.go(+op: Op, +p: Text.Para, +one: Bool, +s: String, +c: U32, +a: U32, +b: Bool, +g: U32, +n: U32, +l: U32, +h: U32) -> Ed:
  match op:
    case insert{t}:
      +t2 = clean(t, one)
      pick(Ed, String.is_empty(t2) && U32.is_eq(l, h), Ed{s, c, a, b, nogoal()}, settle(p, one, replace(s, l, h, t2)))
    case erase{+fwd, +by}:
      +r = erase.range(by, fwd, p, s, n, c, b)
      settle(p, one, pick(Ed, (l < h : U32), replace(s, l, h, ""), replace(s, pair.a(r), pair.b(r), "")))
    case go{+fwd, +by, +ext}:
      +sel = (l < h : U32)
      +from = pick(U32, Bool.not(ext) && sel, pick(U32, fwd, h, l), c)
      +fb = b && U32.is_eq(from, c)
      pick(Ed, Bool.not(ext) && sel && by.stop(by), Ed{s, from, from, False{}, nogoal()}, to.ed(s, move(by, fwd, p, s, n, from, fb), a, ext))
    case vert{+down, +ext}:
      +from = pick(U32, Bool.not(ext) && (l < h : U32), pick(U32, down, h, l), c)
      +fb = b && U32.is_eq(from, c)
      vt.ed(s, vert.to(p, n, from, fb, g, down), a, ext)
    case all{}:
      Ed{s, n, 0, False{}, nogoal()}
    case click{+at, +bk, +ext, +count}:
      click.ed(p, s, snap(p, s, clamp(at, n)), bk && (at < n : U32), ext, l, h, count)
    case drag{+at, +bk, +s0, +s1, +count}:
      drag.ed(p, s, snap(p, s, clamp(at, n)), bk && (at < n : U32), snap(p, s, clamp(s0, n)), snap(p, s, clamp(s1, n)), count)

# The value and caret after `op`, the value as the layout set it in `p` (the field's Para), in a
# one-line field when `one`. The caret and anchor are first kept within the value.
def apply(+p: Text.Para, +one: Bool, +ed: Ed, +op: Op) -> Ed:
  match ed:
    case Ed{+s, +c, +a, +b, +g}:
      +n = len(s)
      +c2 = clamp(c, n)
      +a2 = clamp(a, n)
      apply.go(op, p, one, s, c2, a2, b, g, n, lo(c2, a2), hi(c2, a2))

# Whether two states hold the same value (the stage sends `input` only when it changed).
def same_value(+a: Ed, +b: Ed) -> Bool:
  match a b:
    case Ed{s, c, an, bk, g} Ed{t, c2, an2, bk2, g2}:
      String.eq(s, t)
