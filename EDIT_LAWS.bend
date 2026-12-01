# Laws of text editing (EDIT.bend) on small values. The value is set as a field sets it (TEXT.bend's
# field mode, Bend-UI's body: sans 13 px, lines of 18 px) with FACE.bend's law fonts: a printable
# character moves the pen 499/64 px, a space 208/64. `e` is a state with no goal and `back` False:
# e(value, caret, anchor).
import Base
import ./FACE.bend as Face
import ./TEXT.bend as Text
import ./EDIT.bend as Edit

# The law fonts. Each call costs the checker about a second: a law asks for them once.
def F() -> Face.Fonts:
  Face.law_fonts()

def body() -> Text.Style:
  Text.Style{0, Face.regular(), 13}

# The value as a field of one line (one) or several lines `w` pixels wide sets it.
def para(+one: Bool, +w: U32, s: String) -> Text.Para:
  Text.lines(Text.measure1(F(), Text.field_mode(Bool.not(one)), body(), s), w, 18)

def e(+s: String, +c: U32, +a: U32) -> Edit.Ed:
  Edit.Ed{s, c, a, False{}, Edit.nogoal()}

# One op on a field of several lines 400 px wide.
def run(+s: String, +c: U32, +a: U32, +op: Edit.Op) -> Edit.Ed:
  Edit.apply(para(False{}, 400, s), False{}, e(s, c, a), op)

# One op on a one-line field.
def run1(+s: String, +c: U32, +a: U32, +op: Edit.Op) -> Edit.Ed:
  Edit.apply(para(True{}, 400, s), True{}, e(s, c, a), op)

# One op on a field `w` wide, from a state with its back and goal.
def run.at(+w: U32, +ed: Edit.Ed, +op: Edit.Op) -> Edit.Ed:
  match ed:
    case Edit.Ed{+s, c, a, b, g}:
      Edit.apply(para(False{}, w, s), False{}, ed, op)

# Two ops in a row on a field 400 px wide (the second reads the first's value as set again).
def run2(+s: String, +c: U32, +a: U32, +op1: Edit.Op, +op2: Edit.Op) -> Edit.Ed:
  run.at(400, run(s, c, a, op1), op2)

def caret(+e: Edit.Ed) -> U32:
  match e:
    case Edit.Ed{v, c, a, b, g}:
      c

# Where Alt+Right (fwd) or Alt+Left lands from index i.
def wpos(+s: String, +i: U32, +fwd: Bool) -> U32:
  caret(run(s, i, i, Edit.go{fwd, Edit.word{}, False{}}))

def cp(+n: U32) -> String:
  SCon{Chr{n}, SNil{}}

# "a", "e" with a combining acute (U+0301), "b": four code points, three stops.
def accented() -> String:
  "a" ++ cp(101) ++ cp(769) ++ "b"

def words() -> String:
  "  foo, bar.baz  "

def bksp() -> Edit.Op:
  Edit.erase{False{}, Edit.stop{}}

def del() -> Edit.Op:
  Edit.erase{True{}, Edit.stop{}}

def left(+ext: Bool) -> Edit.Op:
  Edit.go{False{}, Edit.stop{}, ext}

def right(+ext: Bool) -> Edit.Op:
  Edit.go{True{}, Edit.stop{}, ext}

# ---------- Empty text, ends ----------

# LAW: every op on an empty value leaves it empty with the caret at 0 (but an insert).
law empty_text_stays_put:
  {[run("", 0, 0, bksp()), run("", 0, 0, del()), run("", 0, 0, left(False{})), run("", 0, 0, right(True{})), run("", 0, 0, Edit.go{True{}, Edit.word{}, False{}}), run("", 0, 0, Edit.go{False{}, Edit.line{}, False{}}), run("", 0, 0, Edit.vert{True{}, False{}}), run("", 0, 0, Edit.all{}), run("", 0, 0, Edit.click{3, False{}, False{}, 2})] == [e("", 0, 0), e("", 0, 0), e("", 0, 0), e("", 0, 0), e("", 0, 0), e("", 0, 0), Edit.Ed{"", 0, 0, False{}, 0}, e("", 0, 0), e("", 0, 0)] : List<&2, Edit.Ed>}

# LAW: an insert into an empty value puts the caret after it.
law insert_into_empty:
  {run("", 0, 0, Edit.insert{"ab"}) == e("ab", 2, 2) : Edit.Ed}

# LAW: Backspace at the start and Delete at the end change nothing; Left at the start and Right at
# the end stay.
law ends_change_nothing:
  {[run("ab", 0, 0, bksp()), run("ab", 2, 2, del()), run("ab", 0, 0, left(False{})), run("ab", 2, 2, right(False{}))] == [e("ab", 0, 0), e("ab", 2, 2), e("ab", 0, 0), e("ab", 2, 2)] : List<&2, Edit.Ed>}

# ---------- Selections, both ways ----------

# LAW: an insert replaces the selection, whichever end the caret is at.
law insert_replaces_the_selection:
  {[run("hello", 1, 4, Edit.insert{"X"}), run("hello", 4, 1, Edit.insert{"X"})] == [e("hXo", 2, 2), e("hXo", 2, 2)] : List<&2, Edit.Ed>}

# LAW: Backspace and Delete take the selection, whichever end the caret is at.
law erase_takes_the_selection:
  {[run("hello", 1, 4, bksp()), run("hello", 4, 1, del())] == [e("ho", 1, 1), e("ho", 1, 1)] : List<&2, Edit.Ed>}

# LAW: Left and Right with a selection and no Shift go to its edge on that side.
law arrows_collapse_to_the_edge:
  {[run("hello", 4, 1, left(False{})), run("hello", 1, 4, left(False{})), run("hello", 1, 4, right(False{})), run("hello", 4, 1, right(False{}))] == [e("hello", 1, 1), e("hello", 1, 1), e("hello", 4, 4), e("hello", 4, 4)] : List<&2, Edit.Ed>}

# LAW: Shift moves the caret and keeps the anchor, across it too.
law shift_extends:
  {[run("hello", 2, 2, right(True{})), run2("hello", 2, 3, left(True{}), left(True{}))] == [e("hello", 3, 2), e("hello", 0, 3)] : List<&2, Edit.Ed>}

# LAW: Cmd+A selects everything.
law select_all:
  {run("hello", 2, 2, Edit.all{}) == e("hello", 5, 0) : Edit.Ed}

# ---------- Stops ----------

# LAW: "é" written as e and a combining mark is one stop: Right and Left step over both, Backspace
# and Delete take both.
law accent_is_one_stop:
  {[run(accented(), 1, 1, right(False{})), run(accented(), 3, 3, left(False{})), run(accented(), 3, 3, bksp()), run(accented(), 1, 1, del())] == [e(accented(), 3, 3), e(accented(), 1, 1), e("ab", 1, 1), e("ab", 1, 1)] : List<&2, Edit.Ed>}

# ---------- Words ----------

# LAW: Alt+Right goes to the end of the next word ("foo", then "bar.baz": one "." between letters
# joins them), then to the end; Alt+Left back to each word's start.
law alt_moves_by_word:
  {[wpos(words(), 0, True{}), wpos(words(), 5, True{}), wpos(words(), 14, True{}), wpos(words(), 16, False{}), wpos(words(), 7, False{}), wpos(words(), 2, False{}), wpos(words(), 9, False{})] == [5, 14, 16, 7, 2, 0, 7] : List<&2, U32>}

# LAW: Alt+Backspace takes the word before; Alt+Delete the next word (and the space before it).
law alt_erase_by_word:
  {[run(words(), 14, 14, Edit.erase{False{}, Edit.word{}}), run(words(), 5, 5, Edit.erase{True{}, Edit.word{}})] == [e("  foo,   ", 7, 7), e("  foo  ", 5, 5)] : List<&2, Edit.Ed>}

# LAW: a double click selects the word under it (from its right half too), a run of spaces, or one
# punctuation mark.
law double_click_selects_a_word:
  {[run(words(), 9, 9, Edit.click{9, False{}, False{}, 2}), run(words(), 0, 0, Edit.click{5, False{}, False{}, 2}), run(words(), 0, 0, Edit.click{0, False{}, False{}, 2}), run(words(), 0, 0, Edit.click{6, False{}, False{}, 2}), run("a,,b", 0, 0, Edit.click{2, False{}, False{}, 2})] == [e(words(), 14, 7), e(words(), 5, 2), e(words(), 2, 0), e(words(), 7, 6), e("a,,b", 3, 2)] : List<&2, Edit.Ed>}

# LAW: "1,000" is one word; "a,b" is not.
law comma_joins_digits_only:
  {[wpos("1,000 x", 0, True{}), wpos("a,b", 0, True{})] == [5, 1] : List<&2, U32>}

# LAW: a triple click selects the paragraph with its newline; dragging after a double click grows by
# whole words.
law triple_click_and_word_drag:
  {[run("ab\ncd\nef", 0, 0, Edit.click{4, False{}, False{}, 3}), run(words(), 0, 0, Edit.drag{12, False{}, 2, 5, 2}), run(words(), 0, 0, Edit.drag{1, False{}, 7, 14, 2})] == [e("ab\ncd\nef", 6, 3), e(words(), 14, 2), e(words(), 0, 14)] : List<&2, Edit.Ed>}

# ---------- Lines ----------

# "AB CD" in a field 30 px wide: "AB " on the first line, "CD" on the second; index 3 is both the
# first line's end and the second's start.

# LAW: Cmd+Right goes to the end of the visual line, with back True at a soft break; Cmd+Left from
# there goes to that line's start, from the second line's start it stays.
law line_ends_at_a_soft_break:
  {[run.at(30, e("AB CD", 1, 1), Edit.go{True{}, Edit.line{}, False{}}), run.at(30, Edit.Ed{"AB CD", 3, 3, True{}, Edit.nogoal()}, Edit.go{False{}, Edit.line{}, False{}}), run.at(30, e("AB CD", 3, 3), Edit.go{False{}, Edit.line{}, False{}}), run.at(30, e("AB CD", 3, 3), Edit.go{True{}, Edit.line{}, False{}})] == [Edit.Ed{"AB CD", 3, 3, True{}, Edit.nogoal()}, e("AB CD", 0, 0), e("AB CD", 3, 3), e("AB CD", 5, 5)] : List<&2, Edit.Ed>}

# LAW: Cmd+Backspace takes the line before the caret; at a line's start it joins the lines.
law erase_to_line_start:
  {[run("ab\ncd", 4, 4, Edit.erase{False{}, Edit.line{}}), run("ab\ncd", 3, 3, Edit.erase{False{}, Edit.line{}})] == [e("ab\nd", 3, 3), e("abcd", 2, 2)] : List<&2, Edit.Ed>}

# LAW: Down keeps the x of the first move across a short line (31 px: four characters in), and Up on
# the first line goes to 0, Down on the last to the end.
law up_down_keep_the_goal:
  {[run2("AAAA\nA\nAAAA", 4, 4, Edit.vert{True{}, False{}}, Edit.vert{True{}, False{}}), run("AAAA\nA\nAAAA", 2, 2, Edit.vert{False{}, False{}}), run("AAAA\nA\nAAAA", 9, 9, Edit.vert{True{}, False{}})] == [Edit.Ed{"AAAA\nA\nAAAA", 11, 11, False{}, 31}, Edit.Ed{"AAAA\nA\nAAAA", 0, 0, False{}, 16}, Edit.Ed{"AAAA\nA\nAAAA", 11, 11, False{}, 16}] : List<&2, Edit.Ed>}

# LAW: Cmd+Up and Cmd+Down go to the start and the end of the text; Shift keeps the anchor.
law cmd_up_down_go_to_the_ends:
  {[run("ab\ncd", 4, 4, Edit.go{False{}, Edit.doc{}, False{}}), run("ab\ncd", 1, 1, Edit.go{True{}, Edit.doc{}, True{}})] == [e("ab\ncd", 0, 0), e("ab\ncd", 5, 1)] : List<&2, Edit.Ed>}

# ---------- One line ----------

# LAW: a one-line field takes a newline (and a tab) as a space; one of several lines keeps them.
# Control characters are dropped.
law one_line_refuses_a_newline:
  {[run1("", 0, 0, Edit.insert{"a\nb\tc"}), run("", 0, 0, Edit.insert{"a\nb"}), run("", 0, 0, Edit.insert{"a" ++ cp(7) ++ cp(13) ++ "b"})] == [e("a b c", 5, 5), e("a\nb", 3, 3), e("ab", 2, 2)] : List<&2, Edit.Ed>}

# ---------- Clusters ----------

def heart() -> String:
  cp(10084) ++ cp(65039)

def thumb() -> String:
  cp(128077) ++ cp(127997)

# LAW: a double click at the end of "ab!" selects the "!"; Alt+Left from the end of heart+VS16+"a" stops
# at the "a" and Alt+Backspace takes only it (the heart, punctuation, stays whole); a double click on a
# thumb with its skin tone selects both; one on the "a" selects the "a".
law words_step_by_clusters:
  {[run("ab!", 3, 3, Edit.click{3, False{}, False{}, 2}), run(heart() ++ "a", 3, 3, Edit.go{False{}, Edit.word{}, False{}}), run(heart() ++ "a", 3, 3, Edit.erase{False{}, Edit.word{}}), run(thumb(), 0, 0, Edit.click{0, False{}, False{}, 2}), run(heart() ++ "a", 0, 0, Edit.click{2, False{}, False{}, 2})] == [e("ab!", 3, 2), e(heart() ++ "a", 2, 2), e(heart(), 2, 2), e(thumb(), 2, 0), e(heart() ++ "a", 3, 2)] : List<&2, Edit.Ed>}

# LAW: Shift+click keeps the end of the selection away from the click (macOS): before the selection
# [2, 4) it keeps 4, after it or inside it keeps 2.
law shift_click_keeps_the_far_end:
  {[run("abcdef", 4, 2, Edit.click{0, False{}, True{}, 1}), run("abcdef", 2, 4, Edit.click{6, False{}, True{}, 1}), run("abcdef", 4, 2, Edit.click{3, False{}, True{}, 1})] == [e("abcdef", 0, 4), e("abcdef", 6, 2), e("abcdef", 3, 2)] : List<&2, Edit.Ed>}

# The texts every op runs over: clusters of several code points, punctuation at the ends, a newline.
def nasty() -> List<&2, String>:
  ["b!", heart() ++ "a", thumb() ++ "x", cp(101) ++ cp(769) ++ "."]

# Every op, from caret i.
def ops(+i: U32) -> List<&2, Edit.Op>:
  [Edit.insert{"q"}, Edit.erase{False{}, Edit.stop{}}, Edit.erase{True{}, Edit.stop{}}, Edit.erase{False{}, Edit.word{}}, Edit.erase{True{}, Edit.word{}}, Edit.erase{False{}, Edit.line{}}, Edit.erase{True{}, Edit.line{}}, Edit.go{True{}, Edit.stop{}, True{}}, Edit.go{False{}, Edit.stop{}, False{}}, Edit.go{True{}, Edit.word{}, False{}}, Edit.go{False{}, Edit.word{}, True{}}, Edit.go{True{}, Edit.line{}, False{}}, Edit.go{False{}, Edit.doc{}, True{}}, Edit.vert{True{}, False{}}, Edit.vert{False{}, True{}}, Edit.all{}, Edit.click{i, False{}, False{}, 1}, Edit.click{(i + 1 : U32), False{}, True{}, 1}, Edit.click{(i + 1 : U32), False{}, False{}, 2}, Edit.click{i, False{}, False{}, 3}, Edit.drag{(i + 1 : U32), False{}, 0, 1, 2}, Edit.drag{i, False{}, 1, 3, 1}]

# The value as a field of several lines 400 px wide sets it, with the fonts given (bound once).
def para.with(+ff: Face.Fonts, s: String) -> Text.Para:
  Text.lines(Text.measure1(ff, Text.field_mode(True{}), body(), s), 400, 18)

def run.with(+ff: Face.Fonts, +s: String, +i: U32, +op: Edit.Op) -> Edit.Ed:
  Edit.apply(para.with(ff, s), False{}, e(s, i, i), op)

# Whether the state's caret and anchor are caret stops within its value.
def ok(+ff: Face.Fonts, +e: Edit.Ed) -> Bool:
  match e:
    case Edit.Ed{+v, +c, +a, b, g}:
      +p = para.with(ff, v)
      +n = Edit.len(v)
      (c <= n : U32) && (a <= n : U32) && Text.is_stop(p, c) && Text.is_stop(p, a)

def pick.u(+c: Bool, +a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  match c:
    case True{}:
      a
    case False{}:
      b

def cat.u(xs: List<&2, U32>, +ys: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat.u(rest, ys)

def bad.ops(+ff: Face.Fonts, os: List<&2, Edit.Op>, +s: String, +i: U32, +k: U32) -> List<&2, U32>:
  match os:
    case Nil{}:
      Nil{}
    case Con{+o, rest}:
      +r = bad.ops(ff, rest, s, i, (k + 1 : U32))
      pick.u(ok(ff, run.with(ff, s, i, o)), r, (i * 100 + k : U32) <> r)

def caret.of(+e: Edit.Ed) -> U32:
  match e:
    case Edit.Ed{v, c, a, b, g}:
      c

# Each op from every caret stop of s (found by stepping Right from 0): the failures as 100 * caret + op.
def bad.at(n: Nat, +ff: Face.Fonts, +s: String, +i: U32, +acc: List<&2, U32>) -> List<&2, U32>:
  match n:
    case 0n:
      acc
    case 1n+m:
      +r = bad.ops(ff, ops(i), s, i, 0)
      +j = caret.of(run.with(ff, s, i, Edit.go{True{}, Edit.stop{}, False{}}))
      pick.u(U32.is_eq(j, i), cat.u(r, acc), bad.at(m, ff, s, j, cat.u(r, acc)))

def bad(+ff: Face.Fonts, ss: List<&2, String>, +k: U32) -> List<&2, U32>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{+s, rest}:
      cat.u(bad.at(8n, ff, s, 0, Nil{}), bad(ff, rest, (k + 1 : U32)))

# LAW: every op, from every caret stop of every text of the table, leaves the caret and the anchor on
# caret stops within the value (the failures, as 100 * caret + op, are none).
law every_op_lands_on_a_stop:
  {bad(F(), nasty(), 0) == [] : List<&2, U32>}
