# Path: an SVG path, circle, rectangle, line or polyline as the strokes PAINT.bend draws. This is how an
# icon drawn on the web as an SVG stroke (fill none, round caps, round joins) is drawn in a window Bend
# opens: a stroke with round caps is exactly a `Paint.Seg`, and two of them meeting make a round join,
# so a shape is cut into straight pieces and each piece becomes a Seg.
#
#   cmds = Path.parse("M12 17h.01")            the commands, or None when the path cannot be read
#   at   = Path.at(x, y, size, col)            where the 24-unit box goes, how big, which color
#   segs = Path.path(d, at, rest)              the strokes, in front of rest (None when d cannot be read)
#
# How it works, in three steps:
# 1. `lex` reads the `d` string into command letters and numbers, with SVG's number grammar: a sign, or
#    a second decimal point, starts a new number with no separator ("1-2-2", ".5.5"), and the large-arc
#    and sweep flags of an arc are one character each ("a1 1 0 011 1"). Numbers are whole thousandths
#    of a unit, signed as PAINT.bend's coordinates are (two's complement in a U32), so this step and
#    the next two are exact and laws can compute them.
# 2. `parse` groups the numbers by command, repeats a command for each further group of numbers (after
#    a moveto, the repeats are linetos), and `absolute` makes every point absolute: relative commands,
#    H and V, S's reflected control point, and Z (a line back to the subpath's start).
# 3. `flatten` (F32, in pixels) cuts curves into straight pieces and makes the strokes.
#
# The commands: M m L l H h V v C c S s A a Z z, the ones icons.js uses (no icon uses Q q T t, so they
# are not read). Anything else, an exponent ("1e3") included, makes the path None. A path must start
# with M or m; an empty path is no strokes.
#
# How many pieces: a curve is cut so that it is never more than tol() (1/8 pixel) from the true curve,
# at whatever size it is drawn, and into no more pieces than that needs.
# - A cubic Bezier: n = ceil(sqrt(0.75 * m / tol)), m being the larger of |p0 - 2 p1 + p2| and
#   |p1 - 2 p2 + p3| in pixels (Wang's bound: n equal steps of t stay within 0.75 m / n^2).
# - An elliptical arc or a circle: pieces of at most 2 acos(1 - tol / r) radians, r the larger radius
#   in pixels (a chord of that angle is tol from the arc at its middle).
# So the count grows about as the square root of the size: a circle of radius 10 units is 16 pieces
# at 14 pixels and 19 at 20.
#
# Limits:
# - Numbers keep three decimals (a fourth is dropped) and must lie within +-2,147,483 units.
# - A zero-length piece is drawn as a dot the width of the stroke (round caps), as SVG does for "M12
#   17h.01" or "M3 5z"; an arc whose ends are the same point is left out, as SVG says.

import Base
import ./PAINT.bend as Paint
import ./TOKENS.bend as T

# ---------- Small helpers ----------

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

def fpick(c: Bool, a: F32, b: F32) -> F32:
  match c:
    case True{}:
      a
    case False{}:
      b

# A whole number as a signed one below 0 when neg.
def signed(neg: Bool, +v: U32) -> U32:
  pick(neg, (0 - v : U32), v)

# ---------- 1. Letters and numbers ----------

# A token of a path: a command letter (its code point) or a number (signed thousandths of a unit).
type Tok is Data:
  TCmd{c: U32}
  TNum{v: U32}

# A number being read: its sign, where its next digit goes (0 the whole part; 1, 2 and 3 the first,
# second and third decimal; 4 a later decimal, dropped), its value so far in thousandths, and whether
# it has a digit yet.
type Num is Data:
  Num{neg: Bool, frac: U32, acc: U32, digits: Bool}

# What `lex` knows between two characters: the last command letter, how many numbers came after it,
# the number being read, whether something could not be read, and the tokens so far (last first).
type Lex is Data:
  Lex{cmd: U32, n: U32, cur: Maybe<&2, Num>, bad: Bool, out: List<&2, Tok>}

# How many numbers a command takes, by its letter; 99 for a letter that is not a command.
def arity(+c: U32) -> U32:
  match c:
    case 77:
      2
    case 109:
      2
    case 76:
      2
    case 108:
      2
    case 72:
      1
    case 104:
      1
    case 86:
      1
    case 118:
      1
    case 67:
      6
    case 99:
      6
    case 83:
      4
    case 115:
      4
    case 65:
      7
    case 97:
      7
    case 90:
      0
    case 122:
      0
    case _:
      99

def is_cmd(+c: U32) -> Bool:
  U32.is_ne(arity(c), 99)

def is_arc(+c: U32) -> Bool:
  U32.is_eq(c, 65) || U32.is_eq(c, 97)

def is_move(+c: U32) -> Bool:
  U32.is_eq(c, 77) || U32.is_eq(c, 109)

# Whether the next number of the command c, after n numbers, is an arc's large-arc or sweep flag.
def flag_pos(+c: U32, +n: U32) -> Bool:
  +p = (n % 7 : U32)
  is_arc(c) && (U32.is_eq(p, 3) || U32.is_eq(p, 4))

# Space, tab, line feed, carriage return and comma separate numbers.
def is_sep(+c: U32) -> Bool:
  U32.is_eq(c, 32) || U32.is_eq(c, 44) || U32.is_eq(c, 9) || U32.is_eq(c, 10) || U32.is_eq(c, 13)

# What a character is to the reader: 0 a digit, 1 a decimal point, 2 a sign, 3 a separator, 4 a
# command letter, 5 anything else.
def class(+c: U32) -> U32:
  pick(((c >= 48) && (c <= 57) : U32), 0, pick(U32.is_eq(c, 46), 1, pick(U32.is_eq(c, 43) || U32.is_eq(c, 45), 2,
    pick(is_sep(c), 3, pick(is_cmd(c), 4, 5)))))

# The value of a digit d at the place frac: a whole digit shifts what came before.
def place(+frac: U32) -> U32:
  match frac:
    case 1:
      100
    case 2:
      10
    case 3:
      1
    case _:
      0

def add_digit(+frac: U32, +acc: U32, +d: U32) -> U32:
  pick(U32.is_eq(frac, 0), (acc * 10 + d * 1000 : U32), (acc + d * place(frac) : U32))

def next_frac(+frac: U32) -> U32:
  pick(U32.is_eq(frac, 0), 0, U32.min((frac + 1 : U32), 4))

# The number being read, if any, ends: a sign or point with no digit is not a number.
def end_num(st: Lex) -> Lex:
  match st:
    case Lex{cmd, +n, cur, bad, out}:
      match cur:
        case None{}:
          Lex{cmd, n, None{}, bad, out}
        case Some{Num{neg, frac, acc, digits}}:
          Lex{cmd, (n + 1 : U32), None{}, bad || Bool.not(digits), TNum{signed(neg, acc)} <> out}

# A new number starts (after a sign or a point); a flag cannot start that way.
def start(st: Lex, neg: Bool, +frac: U32) -> Lex:
  match st:
    case Lex{+cmd, +n, cur, bad, out}:
      Lex{cmd, n, Some{Num{neg, frac, 0, False{}}}, bad || flag_pos(cmd, n), out}

def on_digit.new(flag: Bool, +cmd: U32, +n: U32, +d: U32, bad: Bool, out: List<&2, Tok>) -> Lex:
  match flag:
    case True{}:
      Lex{cmd, (n + 1 : U32), None{}, bad || (d > 1 : U32), TNum{(d * 1000 : U32)} <> out}
    case False{}:
      Lex{cmd, n, Some{Num{False{}, 0, (d * 1000 : U32), True{}}}, bad, out}

# A digit goes on the number being read, or starts one; where a flag goes it is the flag (0 or 1).
def on_digit(st: Lex, +d: U32) -> Lex:
  match st:
    case Lex{+cmd, +n, cur, bad, out}:
      match cur:
        case Some{Num{neg, +frac, +acc, digits}}:
          Lex{cmd, n, Some{Num{neg, next_frac(frac), add_digit(frac, acc, d), True{}}}, bad, out}
        case None{}:
          on_digit.new(flag_pos(cmd, n), cmd, n, d, bad, out)

def on_dot.in(whole: Bool, +cmd: U32, +n: U32, neg: Bool, +frac: U32, +acc: U32, digits: Bool, bad: Bool, out: List<&2, Tok>) -> Lex:
  match whole:
    case True{}:
      Lex{cmd, n, Some{Num{neg, 1, acc, digits}}, bad, out}
    case False{}:
      start(end_num(Lex{cmd, n, Some{Num{neg, frac, acc, digits}}, bad, out}), False{}, 1)

# A decimal point: the number's first one goes in it; a second one starts a new number (".5.5").
def on_dot(st: Lex) -> Lex:
  match st:
    case Lex{+cmd, +n, cur, bad, out}:
      match cur:
        case Some{Num{neg, +frac, acc, digits}}:
          on_dot.in(U32.is_eq(frac, 0), cmd, n, neg, frac, acc, digits, bad, out)
        case None{}:
          start(Lex{cmd, n, None{}, bad, out}, False{}, 1)

def on_letter.k(st: Lex, +c: U32) -> Lex:
  match st:
    case Lex{cmd, n, cur, bad, out}:
      Lex{c, 0, None{}, bad, TCmd{c} <> out}

def on_letter(st: Lex, +c: U32) -> Lex:
  on_letter.k(end_num(st), c)

def on_bad(st: Lex) -> Lex:
  match st:
    case Lex{cmd, n, cur, bad, out}:
      Lex{cmd, n, cur, True{}, out}

def step.k(+k: U32, st: Lex, +c: U32) -> Lex:
  match k:
    case 0:
      on_digit(st, (c - 48 : U32))
    case 1:
      on_dot(st)
    case 2:
      start(end_num(st), U32.is_eq(c, 45), 0)
    case 3:
      end_num(st)
    case 4:
      on_letter(st, c)
    case _:
      on_bad(st)

def step(st: Lex, +c: U32) -> Lex:
  step.k(class(c), st, c)

def lex.go(s: String, st: Lex) -> Lex:
  match s:
    case SNil{}:
      end_num(st)
    case SCon{Chr{+c}, rest}:
      lex.go(rest, step(st, c))

def lex.fin(st: Lex) -> Maybe<&2, List<&2, Tok>>:
  match st:
    case Lex{cmd, n, cur, bad, out}:
      match bad:
        case True{}:
          None{}
        case False{}:
          Some{List.reverse(&2, Tok, out)}

# The letters and numbers of a path, in order, or None when a character cannot be read.
def lex(s: String) -> Maybe<&2, List<&2, Tok>>:
  lex.fin(lex.go(s, Lex{0, 0, None{}, False{}, Nil{}}))

def number.of(ts: List<&2, Tok>) -> Maybe<&2, U32>:
  match ts:
    case Con{TNum{v}, Nil{}}:
      Some{v}
    case _:
      None{}

def number.fin(m: Maybe<&2, List<&2, Tok>>) -> Maybe<&2, U32>:
  match m:
    case None{}:
      None{}
    case Some{ts}:
      number.of(ts)

# One number written as SVG writes it ("1.75", "-.5"), in signed thousandths, or None.
def number(s: String) -> Maybe<&2, U32>:
  number.fin(lex(s))

# ---------- 2. Commands ----------

# A command as written, its numbers in thousandths; `rel` for a lower case letter. The arc's angle is
# in thousandths of a degree. (Names start with C: Base already has Move and Close.)
type Cmd is Data:
  CMove{rel: Bool, x: U32, y: U32}
  CLine{rel: Bool, x: U32, y: U32}
  CHoriz{rel: Bool, x: U32}
  CVert{rel: Bool, y: U32}
  CCubic{rel: Bool, x1: U32, y1: U32, x2: U32, y2: U32, x: U32, y: U32}
  CSmooth{rel: Bool, x2: U32, y2: U32, x: U32, y: U32}
  CArc{rel: Bool, rx: U32, ry: U32, rot: U32, large: Bool, sweep: Bool, x: U32, y: U32}
  CClose{}

# The commands made from a full group of numbers (`args`, last first). The fallbacks are never taken:
# `group` calls these with exactly as many numbers as the command takes.
def mk.move(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{y, Con{x, _}}:
      CMove{rel, x, y}
    case _:
      CClose{}

def mk.line(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{y, Con{x, _}}:
      CLine{rel, x, y}
    case _:
      CClose{}

def mk.horiz(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{v, _}:
      CHoriz{rel, v}
    case _:
      CClose{}

def mk.vert(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{v, _}:
      CVert{rel, v}
    case _:
      CClose{}

def mk.cubic(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{y, Con{x, Con{y2, Con{x2, Con{y1, Con{x1, _}}}}}}:
      CCubic{rel, x1, y1, x2, y2, x, y}
    case _:
      CClose{}

def mk.smooth(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{y, Con{x, Con{y2, Con{x2, _}}}}:
      CSmooth{rel, x2, y2, x, y}
    case _:
      CClose{}

def mk.arc(+rel: Bool, args: List<&2, U32>) -> Cmd:
  match args:
    case Con{y, Con{x, Con{+sw, Con{+la, Con{rot, Con{ry, Con{rx, _}}}}}}}:
      CArc{rel, rx, ry, rot, U32.is_ne(la, 0), U32.is_ne(sw, 0), x, y}
    case _:
      CClose{}

def mk.k(+u: U32, +rel: Bool, args: List<&2, U32>) -> Cmd:
  match u:
    case 67:
      mk.cubic(rel, args)
    case 83:
      mk.smooth(rel, args)
    case 65:
      mk.arc(rel, args)
    case 72:
      mk.horiz(rel, args)
    case 86:
      mk.vert(rel, args)
    case 77:
      mk.move(rel, args)
    case _:
      mk.line(rel, args)

def mk(+c: U32, args: List<&2, U32>) -> Cmd:
  +rel = (c >= 97 : U32)
  mk.k(pick(rel, (c - 32 : U32), c), rel, args)

# After a moveto's first point, its further points are linetos.
def after(+c: U32) -> U32:
  pick(U32.is_eq(c, 77), 76, pick(U32.is_eq(c, 109), 108, c))

# What `parse` knows between two tokens: the command, the numbers of its group so far (last first)
# and how many, whether it has had a full group, whether something is wrong, the commands so far
# (last first).
type Grp is Data:
  Grp{cmd: U32, args: List<&2, U32>, k: U32, any: Bool, bad: Bool, out: List<&2, Cmd>}

def grp.close(zero: Bool, out: List<&2, Cmd>) -> List<&2, Cmd>:
  match zero:
    case True{}:
      CClose{} <> out
    case False{}:
      out

# A command letter: the group before it must be whole, and a command with numbers must have had
# some; the first letter must be a moveto. Z takes no numbers and is a command at once.
def grp.letter(st: Grp, +c: U32) -> Grp:
  match st:
    case Grp{+cmd, args, +k, any, bad, out}:
      +zero = U32.is_eq(arity(c), 0)
      +open = U32.is_ne(cmd, 0) && U32.is_ne(arity(cmd), 0) && Bool.not(any)
      +first = U32.is_eq(cmd, 0) && Bool.not(is_move(c))
      Grp{c, Nil{}, 0, zero, bad || U32.is_ne(k, 0) || open || first, grp.close(zero, out)}

def grp.num.k(full: Bool, +cmd: U32, args: List<&2, U32>, +k: U32, any: Bool, bad: Bool, out: List<&2, Cmd>) -> Grp:
  match full:
    case True{}:
      Grp{after(cmd), Nil{}, 0, True{}, bad, mk(cmd, args) <> out}
    case False{}:
      Grp{cmd, args, k, any, bad, out}

# A number joins the command's group; a full group becomes a command.
def grp.num(st: Grp, +v: U32) -> Grp:
  match st:
    case Grp{+cmd, args, +k, any, bad, out}:
      +a = arity(cmd)
      +k1 = (k + 1 : U32)
      +wrong = U32.is_eq(a, 0) || U32.is_eq(a, 99)
      grp.num.k(U32.is_eq(k1, a), cmd, v <> args, k1, any, bad || wrong, out)

def group.go(ts: List<&2, Tok>, st: Grp) -> Grp:
  match ts:
    case Nil{}:
      st
    case Con{TCmd{+c}, rest}:
      group.go(rest, grp.letter(st, c))
    case Con{TNum{+v}, rest}:
      group.go(rest, grp.num(st, v))

def group.fin.k(bad: Bool, out: List<&2, Cmd>) -> Maybe<&2, List<&2, Cmd>>:
  match bad:
    case True{}:
      None{}
    case False{}:
      Some{List.reverse(&2, Cmd, out)}

def group.fin(st: Grp) -> Maybe<&2, List<&2, Cmd>>:
  match st:
    case Grp{+cmd, args, +k, any, bad, out}:
      +open = U32.is_ne(cmd, 0) && U32.is_ne(arity(cmd), 0) && Bool.not(any)
      group.fin.k(bad || U32.is_ne(k, 0) || open, out)

def parse.of(m: Maybe<&2, List<&2, Tok>>) -> Maybe<&2, List<&2, Cmd>>:
  match m:
    case None{}:
      None{}
    case Some{ts}:
      group.fin(group.go(ts, Grp{0, Nil{}, 0, False{}, False{}, Nil{}}))

# The commands of a path's `d`, or None when it cannot be read (an unknown command, a number missing,
# a stray character, not starting with a moveto).
def parse(d: String) -> Maybe<&2, List<&2, Cmd>>:
  parse.of(lex(d))

# ---------- Absolute points ----------

# A command with absolute points, in signed thousandths. AClose is the line back to (x, y), the start
# of its subpath. An SVG closepath joins its last piece to its first; with round caps and round joins
# both draw the same disk there, so it is drawn as that line.
type Abs is Data:
  AMove{x: U32, y: U32}
  ALine{x: U32, y: U32}
  ACubic{x1: U32, y1: U32, x2: U32, y2: U32, x: U32, y: U32}
  AArc{rx: U32, ry: U32, rot: U32, large: Bool, sweep: Bool, x: U32, y: U32}
  AClose{x: U32, y: U32}

# Where the pen is (cx, cy), where its subpath started (sx, sy), and the last cubic's second control
# point (qx, qy), which an S reflects when the command before it was a C or an S (`smooth`).
type Pos is Data:
  Pos{cx: U32, cy: U32, sx: U32, sy: U32, qx: U32, qy: U32, smooth: Bool}

def rel_to(rel: Bool, +base: U32, +v: U32) -> U32:
  pick(rel, (base + v : U32), v)

# Where the pen is after one more command, and the commands so far with it in front (absolute).
def absolute.step(c: Cmd, st: Pos & List<&2, Abs>) -> Pos & List<&2, Abs>:
  match c:
    case CMove{+rel, x, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +ax = rel_to(rel, cx, x)
      +ay = rel_to(rel, cy, y)
      (Pos{ax, ay, ax, ay, ax, ay, False{}}, AMove{ax, ay} <> out)
    case CLine{+rel, x, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +ax = rel_to(rel, cx, x)
      +ay = rel_to(rel, cy, y)
      (Pos{ax, ay, sx, sy, ax, ay, False{}}, ALine{ax, ay} <> out)
    case CHoriz{+rel, x}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +ax = rel_to(rel, cx, x)
      (Pos{ax, cy, sx, sy, ax, cy, False{}}, ALine{ax, cy} <> out)
    case CVert{+rel, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +ay = rel_to(rel, cy, y)
      (Pos{cx, ay, sx, sy, cx, ay, False{}}, ALine{cx, ay} <> out)
    case CCubic{+rel, x1, y1, x2, y2, x, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +bx = rel_to(rel, cx, x2)
      +by = rel_to(rel, cy, y2)
      +ax = rel_to(rel, cx, x)
      +ay = rel_to(rel, cy, y)
      (Pos{ax, ay, sx, sy, bx, by, True{}}, ACubic{rel_to(rel, cx, x1), rel_to(rel, cy, y1), bx, by, ax, ay} <> out)
    case CSmooth{+rel, x2, y2, x, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +fx = pick(smooth, (cx * 2 - qx : U32), cx)
      +fy = pick(smooth, (cy * 2 - qy : U32), cy)
      +bx = rel_to(rel, cx, x2)
      +by = rel_to(rel, cy, y2)
      +ax = rel_to(rel, cx, x)
      +ay = rel_to(rel, cy, y)
      (Pos{ax, ay, sx, sy, bx, by, True{}}, ACubic{fx, fy, bx, by, ax, ay} <> out)
    case CArc{+rel, rx, ry, rot, large, sweep, x, y}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      +ax = rel_to(rel, cx, x)
      +ay = rel_to(rel, cy, y)
      (Pos{ax, ay, sx, sy, ax, ay, False{}}, AArc{rx, ry, rot, large, sweep, ax, ay} <> out)
    case CClose{}:
      (p, out) = st
      Pos{+cx, +cy, +sx, +sy, +qx, +qy, +smooth} = p
      (Pos{sx, sy, sx, sy, sx, sy, False{}}, AClose{sx, sy} <> out)

def absolute.go(cs: List<&2, Cmd>, st: Pos & List<&2, Abs>) -> List<&2, Abs>:
  match cs:
    case Nil{}:
      (p, out) = st
      List.reverse(&2, Abs, out)
    case Con{c, rest}:
      absolute.go(rest, absolute.step(c, st))

# The commands with every point absolute, from a pen at (0, 0).
def absolute(cs: List<&2, Cmd>) -> List<&2, Abs>:
  absolute.go(cs, (Pos{0, 0, 0, 0, 0, 0, False{}}, Nil{}))

# ---------- 3. Strokes ----------

# Where a shape is drawn: the 24-unit box's top left corner (ox, oy) in pixels, k pixels per
# thousandth of a unit (size / 24000), the strokes' half width and color.
type At is Data:
  At{ox: F32, oy: F32, k: F32, hw: F32, col: U32}

# How far a piece may be from the true curve, in pixels.
def tol() -> F32:
  0.125

# The stroke's width in units of the 24-unit box: TOKENS.bend's icon_stroke ("1.75"), 0 if it could
# not be read.
def stroke_units() -> F32:
  (U32.to_f32(Maybe.default(&2, U32, number(T.icon_stroke()), 0)) / 1000.0 : F32)

# Half the stroke's width in pixels for an icon of `size` pixels.
def half_width(+size: F32) -> F32:
  (stroke_units() / 24.0 * size * 0.5 : F32)

# Where the 24-unit box of an icon of `size` pixels goes, (x, y) its top left corner, in color col.
def at(+x: F32, +y: F32, +size: F32, +col: U32) -> At:
  At{x, y, (size / 24000.0 : F32), half_width(size), col}

def px_x(+a: At, +v: U32) -> F32:
  match a:
    case At{+ox, oy, +k, hw, col}:
      (ox + Paint.to_f32_signed(v) * k : F32)

def px_y(+a: At, +v: U32) -> F32:
  match a:
    case At{ox, +oy, +k, hw, col}:
      (oy + Paint.to_f32_signed(v) * k : F32)

def px_len(+a: At, +v: U32) -> F32:
  match a:
    case At{ox, oy, +k, hw, col}:
      (Paint.to_f32_signed(v) * k : F32)

# One piece from (ax, ay) to (bx, by), in front of rest.
def seg(+a: At, +ax: F32, +ay: F32, +bx: F32, +by: F32, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match a:
    case At{ox, oy, k, +hw, +col}:
      Paint.Seg{ax, ay, bx, by, hw, col} <> rest

def ceil_n(+x: F32) -> U32:
  U32.max(1, F32.to_u32(F32.ceil(x)))

# ---------- Cubic Beziers ----------

def bez(+t: F32, +p0: F32, +p1: F32, +p2: F32, +p3: F32) -> F32:
  +u = (1.0 - t : F32)
  (u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3 : F32)

# How many pieces a cubic needs (Wang's bound, above).
def cubic_n(+x0: F32, +y0: F32, +x1: F32, +y1: F32, +x2: F32, +y2: F32, +x3: F32, +y3: F32) -> U32:
  +m = F32.max(F32.hypot((x0 - 2.0 * x1 + x2 : F32), (y0 - 2.0 * y1 + y2 : F32)), F32.hypot((x1 - 2.0 * x2 + x3 : F32), (y1 - 2.0 * y2 + y3 : F32)))
  ceil_n(F32.sqrt((0.75 * m / tol() : F32)))

# Pieces j..n of a cubic cut into n, from the point (px, py).
def cubic.go(i: Nat, +j: U32, +n: U32, +x0: F32, +y0: F32, +x1: F32, +y1: F32, +x2: F32, +y2: F32, +x3: F32, +y3: F32, +px: F32, +py: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match i:
    case 0n:
      rest
    case 1n+m:
      +t = (U32.to_f32(j) / U32.to_f32(n) : F32)
      +bx = bez(t, x0, x1, x2, x3)
      +by = bez(t, y0, y1, y2, y3)
      cubic.go(m, (j + 1 : U32), n, x0, y0, x1, y1, x2, y2, x3, y3, bx, by, a, seg(a, px, py, bx, by, rest))

def cubic(+x0: F32, +y0: F32, +x1: F32, +y1: F32, +x2: F32, +y2: F32, +x3: F32, +y3: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +n = cubic_n(x0, y0, x1, y1, x2, y2, x3, y3)
  cubic.go(U32.to_nat(n), 1, n, x0, y0, x1, y1, x2, y2, x3, y3, x0, y0, a, rest)

# ---------- Elliptical arcs ----------

def two_pi() -> F32:
  (2.0 * F32.pi() : F32)

# How many pieces an arc of `sweep` radians needs on an ellipse whose larger radius is r pixels.
def arc_n(+r: F32, +sweep: F32) -> U32:
  +most = (2.0 * F32.acos(F32.clamp((1.0 - tol() / r : F32), (0.0 - 1.0 : F32), 1.0)) : F32)
  ceil_n((F32.abs(sweep) / most : F32))

# Pieces j..n of the arc of the ellipse centered on (cx, cy), radii rx and ry, turned by the angle
# whose cosine and sine are cs and sn, from angle t1 through dt; the last piece ends exactly at
# (ex, ey). (px, py) is where the piece starts.
def arc.go(i: Nat, +j: U32, +n: U32, +cx: F32, +cy: F32, +rx: F32, +ry: F32, +cs: F32, +sn: F32, +t1: F32, +dt: F32, +ex: F32, +ey: F32, +px: F32, +py: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match i:
    case 0n:
      rest
    case 1n+m:
      +t = (t1 + dt * U32.to_f32(j) / U32.to_f32(n) : F32)
      +u = (rx * F32.cos(t) : F32)
      +v = (ry * F32.sin(t) : F32)
      +last = U32.is_eq(j, n)
      +bx = fpick(last, ex, (cx + cs * u - sn * v : F32))
      +by = fpick(last, ey, (cy + sn * u + cs * v : F32))
      arc.go(m, (j + 1 : U32), n, cx, cy, rx, ry, cs, sn, t1, dt, ex, ey, bx, by, a, seg(a, px, py, bx, by, rest))

# An arc by its center: all its pieces, from angle t1 through dt, ending at (ex, ey).
def arc.center(+cx: F32, +cy: F32, +rx: F32, +ry: F32, +cs: F32, +sn: F32, +t1: F32, +dt: F32, +ex: F32, +ey: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +n = arc_n(F32.max(rx, ry), dt)
  +u = (rx * F32.cos(t1) : F32)
  +v = (ry * F32.sin(t1) : F32)
  arc.go(U32.to_nat(n), 1, n, cx, cy, rx, ry, cs, sn, t1, dt, ex, ey, (cx + cs * u - sn * v : F32), (cy + sn * u + cs * v : F32), a, rest)

# The angle from one direction to another, with the sweep flag's sign: positive when sweep (the
# angle grows, clockwise on a screen), negative when not.
def sweep_of(sweep: Bool, +d: F32) -> F32:
  match sweep:
    case True{}:
      fpick((d < 0.0 : F32), (d + two_pi() : F32), d)
    case False{}:
      fpick((d > 0.0 : F32), (d - two_pi() : F32), d)

# SVG's arc from (x1, y1) to (x2, y2) (its implementation notes F.6.5 and F.6.6): radii too small to
# reach are scaled up until they just do; the center is the one the flags pick. In pixels.
def arc.svg(+x1: F32, +y1: F32, +rx0: F32, +ry0: F32, +phi: F32, large: Bool, +sweep: Bool, +x2: F32, +y2: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +cs = F32.cos(phi)
  +sn = F32.sin(phi)
  +hx = ((x1 - x2) * 0.5 : F32)
  +hy = ((y1 - y2) * 0.5 : F32)
  +x1p = (cs * hx + sn * hy : F32)
  +y1p = (cs * hy - sn * hx : F32)
  +lam = (x1p * x1p / (rx0 * rx0) + y1p * y1p / (ry0 * ry0) : F32)
  +grow = F32.sqrt(F32.max(lam, 1.0))
  +rx = (rx0 * grow : F32)
  +ry = (ry0 * grow : F32)
  +num = (rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p : F32)
  +den = (rx * rx * y1p * y1p + ry * ry * x1p * x1p : F32)
  +root = (fpick(Bool.xor(large, sweep), 1.0, (0.0 - 1.0 : F32)) * F32.sqrt(F32.max((num / den : F32), 0.0)) : F32)
  +cxp = (root * rx * y1p / ry : F32)
  +cyp = (0.0 - root * ry * x1p / rx : F32)
  +cx = (cs * cxp - sn * cyp + (x1 + x2) * 0.5 : F32)
  +cy = (sn * cxp + cs * cyp + (y1 + y2) * 0.5 : F32)
  +t1 = F32.atan2(((y1p - cyp) / ry : F32), ((x1p - cxp) / rx : F32))
  +t2 = F32.atan2(((0.0 - y1p - cyp) / ry : F32), ((0.0 - x1p - cxp) / rx : F32))
  arc.center(cx, cy, rx, ry, cs, sn, t1, sweep_of(sweep, (t2 - t1 : F32)), x2, y2, a, rest)

def arc.k(same: Bool, flat: Bool, +x1: F32, +y1: F32, +rx: F32, +ry: F32, +phi: F32, large: Bool, sweep: Bool, +x2: F32, +y2: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match same flat:
    case True{} _:
      rest
    case False{} True{}:
      seg(a, x1, y1, x2, y2, rest)
    case False{} False{}:
      arc.svg(x1, y1, rx, ry, phi, large, sweep, x2, y2, a, rest)

# An SVG arc in pixels: none when its ends are one point, a straight line when a radius is 0.
def arc(+x1: F32, +y1: F32, +rx: F32, +ry: F32, +deg: F32, large: Bool, sweep: Bool, +x2: F32, +y2: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +same = F32.is_eq(x1, x2) && F32.is_eq(y1, y2)
  +flat = F32.is_eq(rx, 0.0) || F32.is_eq(ry, 0.0)
  arc.k(same, flat, x1, y1, F32.abs(rx), F32.abs(ry), (deg * F32.pi() / 180.0 : F32), large, sweep, x2, y2, a, rest)

# ---------- A path ----------

# The strokes of absolute commands, the pen at (x, y) pixels.
def flatten.go(cs: List<&2, Abs>, +a: At, +x: F32, +y: F32, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match cs:
    case Nil{}:
      rest
    case Con{AMove{+bx, +by}, more}:
      flatten.go(more, a, px_x(a, bx), px_y(a, by), rest)
    case Con{ALine{+bx, +by}, more}:
      +ex = px_x(a, bx)
      +ey = px_y(a, by)
      flatten.go(more, a, ex, ey, seg(a, x, y, ex, ey, rest))
    case Con{AClose{+bx, +by}, more}:
      +ex = px_x(a, bx)
      +ey = px_y(a, by)
      flatten.go(more, a, ex, ey, seg(a, x, y, ex, ey, rest))
    case Con{ACubic{+x1, +y1, +x2, +y2, +bx, +by}, more}:
      +ex = px_x(a, bx)
      +ey = px_y(a, by)
      flatten.go(more, a, ex, ey, cubic(x, y, px_x(a, x1), px_y(a, y1), px_x(a, x2), px_y(a, y2), ex, ey, a, rest))
    case Con{AArc{+rx, +ry, +rot, large, sweep, +bx, +by}, more}:
      +ex = px_x(a, bx)
      +ey = px_y(a, by)
      flatten.go(more, a, ex, ey, arc(x, y, px_len(a, rx), px_len(a, ry), (Paint.to_f32_signed(rot) / 1000.0 : F32), large, sweep, ex, ey, a, rest))

# The strokes of absolute commands, in front of rest.
def flatten(cs: List<&2, Abs>, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  flatten.go(cs, a, px_x(a, 0), px_y(a, 0), rest)

def path.of(m: Maybe<&2, List<&2, Cmd>>, +a: At, rest: List<&2, Paint.Seg>) -> Maybe<&2, List<&2, Paint.Seg>>:
  match m:
    case None{}:
      None{}
    case Some{cs}:
      Some{flatten(absolute(cs), a, rest)}

# The strokes of a path's `d` drawn at `a`, in front of rest; None when d cannot be read.
def path(d: String, +a: At, rest: List<&2, Paint.Seg>) -> Maybe<&2, List<&2, Paint.Seg>>:
  path.of(parse(d), a, rest)

# ---------- Other shapes (numbers in signed thousandths of a unit) ----------

# A circle centered on (cx, cy) of radius r.
def circle(+cx: U32, +cy: U32, +r: U32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +x = px_x(a, cx)
  +y = px_y(a, cy)
  +rp = px_len(a, r)
  arc.center(x, y, rp, rp, 1.0, 0.0, 0.0, two_pi(), (x + rp : F32), y, a, rest)

# A quarter of an ellipse, centered on (cx, cy) with radii rx and ry, from angle t1 a quarter turn on.
def quarter(+cx: F32, +cy: F32, +rx: F32, +ry: F32, +t1: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +t2 = (t1 + F32.pi() * 0.5 : F32)
  arc.center(cx, cy, rx, ry, 1.0, 0.0, t1, (F32.pi() * 0.5 : F32), (cx + rx * F32.cos(t2) : F32), (cy + ry * F32.sin(t2) : F32), a, rest)

def rect.k(round: Bool, +x0: F32, +y0: F32, +x1: F32, +y1: F32, +rx: F32, +ry: F32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match round:
    case False{}:
      seg(a, x0, y0, x1, y0, seg(a, x1, y0, x1, y1, seg(a, x1, y1, x0, y1, seg(a, x0, y1, x0, y0, rest))))
    case True{}:
      +pi = F32.pi()
      +top = seg(a, (x0 + rx : F32), y0, (x1 - rx : F32), y0, rest)
      +tr = quarter((x1 - rx : F32), (y0 + ry : F32), rx, ry, (0.0 - pi * 0.5 : F32), a, top)
      +right = seg(a, x1, (y0 + ry : F32), x1, (y1 - ry : F32), tr)
      +br = quarter((x1 - rx : F32), (y1 - ry : F32), rx, ry, 0.0, a, right)
      +bottom = seg(a, (x1 - rx : F32), y1, (x0 + rx : F32), y1, br)
      +bl = quarter((x0 + rx : F32), (y1 - ry : F32), rx, ry, (pi * 0.5 : F32), a, bottom)
      +left = seg(a, x0, (y1 - ry : F32), x0, (y0 + ry : F32), bl)
      quarter((x0 + rx : F32), (y0 + ry : F32), rx, ry, pi, a, left)

# A rectangle at (x, y), w by h, its corners rounded to rx by ry (already as SVG resolves them: each
# at most half the side; a square corner when either is 0).
def rect(+x: U32, +y: U32, +w: U32, +h: U32, +rx: U32, +ry: U32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  rect.k(U32.is_ne(rx, 0) && U32.is_ne(ry, 0), px_x(a, x), px_y(a, y), px_x(a, (x + w : U32)), px_y(a, (y + h : U32)), px_len(a, rx), px_len(a, ry), a, rest)

# A line from (x1, y1) to (x2, y2).
def line(+x1: U32, +y1: U32, +x2: U32, +y2: U32, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  seg(a, px_x(a, x1), px_y(a, y1), px_x(a, x2), px_y(a, y2), rest)

def points.go(ps: List<&2, U32>, +a: At, +x: F32, +y: F32, +x0: F32, +y0: F32, closed: Bool, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match ps:
    case Con{+bx, Con{+by, more}}:
      +ex = px_x(a, bx)
      +ey = px_y(a, by)
      points.go(more, a, ex, ey, x0, y0, closed, seg(a, x, y, ex, ey, rest))
    case _:
      match closed:
        case True{}:
          seg(a, x, y, x0, y0, rest)
        case False{}:
          rest

# A polyline (closed: a polygon) through the points ps = [x0, y0, x1, y1, ...].
def points(ps: List<&2, U32>, closed: Bool, +a: At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match ps:
    case Con{+x, Con{+y, more}}:
      +x0 = px_x(a, x)
      +y0 = px_y(a, y)
      points.go(more, a, x0, y0, x0, y0, closed, rest)
    case _:
      rest
