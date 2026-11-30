# Font: Bend-UI's letters for a window Bend opens, where there is no browser to draw text. A letter is
# a few strokes on a small grid; `put` gives a line of text as strokes for PAINT.bend, and `width`
# says how wide that line is before anything is drawn, which is what a layout needs.
#
# The glyphs and their measures are the stroke font of Bend's own demo, unchanged
# (github.com/bendlang/bend, demos/app_slash_boss_3d/bend3d.bend, `Font.glyph` and `Text.*`,
# Apache License 2.0). There a stroke becomes a quad for a 3D scene; here it becomes a `Paint.Seg`.
#
# How a glyph is written: its first character is how far the pen moves on after it, in half grid
# steps (code - 48). Every other character is a point (code - 48 = x + 5 * y, on a grid 5 wide,
# y down from the top of a capital, 6 the baseline). A point after another draws a stroke between
# them; a space lifts the pen.
#
# Limits now:
# - Capitals, digits and % / + . , ' - only. A lower case letter is its capital at 0.72 of the
#   size. Any other character (? ! : ; ( ) " and every accented letter) is a blank space.
# - One weight, one face. Bend-UI's `font_sans` (Inter) is not read: that needs a reader for font
#   files written in Bend.

import Base
import ./PAINT.bend as Paint

def pick(c: Bool, a: F32, b: F32) -> F32:
  match c:
    case True{}:
      a
    case False{}:
      b

# ---------- The font's own measures, as parts of the text size ----------

# One grid step.
def step(sz: F32) -> F32:
  (sz * 0.116667 : F32)

# The baseline, down from the top of the line's box.
def baseline(sz: F32) -> F32:
  (sz * 0.88 : F32)

# Half of a stroke's thickness: 0.035 of the size, 0.8 of a pixel at least so small text holds.
def half_stroke(sz: F32) -> F32:
  F32.max(0.8, (sz * 0.035 : F32))

# A lower case letter's size beside its capital.
def lower_scale() -> F32:
  0.72

# ---------- Glyphs ----------

def glyph(c: U32) -> String:
  match c:
    case 65:
      ";N2R EG"
    case 66:
      ";N039>B? BHMQN"
    case 67:
      ";9315IOQM"
    case 68:
      ";N039MQN"
    case 69:
      ":40NR ?B"
    case 70:
      ":40N ?B"
    case 71:
      ";9315IOQMCA"
    case 72:
      ";0N ?C 4R"
    case 73:
      "50N"
    case 74:
      ":4MQOI"
    case 75:
      ";0N 4D @R"
    case 76:
      ":0NR"
    case 77:
      ";N0A4R"
    case 78:
      ";N0R4"
    case 79:
      ";139MQOI51"
    case 80:
      ";N039>B?"
    case 81:
      ";139MQOI51 FW"
    case 82:
      ";N039>B? AR"
    case 83:
      ";9315:@BHMQOI"
    case 84:
      ":04 2P"
    case 85:
      ";0IOQM4"
    case 86:
      ";0P4"
    case 87:
      "<0O<Q4"
    case 88:
      ";0R 4N"
    case 89:
      ";0A4 AP"
    case 90:
      ";04NR"
    case 48:
      ";139MQOI51"
    case 49:
      "8:2P"
    case 50:
      ";5139>NR"
    case 51:
      ";5139>B@ BHMQOI"
    case 52:
      ";Q3DH"
    case 53:
      ";40?BHMQOI"
    case 54:
      ";9315IOQMHB?"
    case 55:
      ":04O"
    case 56:
      ";@:5139>B@DIOQMHB"
    case 57:
      ";IOQM9315:@C"
    case 37:
      "<02<:0 4N FHRPF"
    case 47:
      "94N"
    case 43:
      ";7K ?C"
    case 46:
      "4IN"
    case 44:
      "4JOS"
    case 39:
      "40:"
    case 45:
      "8?B"
    case _:
      "6"

# How far the pen moves on after a glyph, in half grid steps.
def advance(g: String) -> F32:
  match g:
    case SNil{}:
      0.0
    case SCon{Chr{a}, pts}:
      U32.to_f32((a - 48 : U32))

def points(g: String) -> String:
  match g:
    case SNil{}:
      SNil{}
    case SCon{a, pts}:
      pts

# Whether c is a lower case letter, and the glyph's code for it.
def is_lower(+c: U32) -> Bool:
  ((c >= 97) && (c <= 122) : U32)

def code(+c: U32) -> U32:
  Paint.pick(is_lower(c), (c - 32 : U32), c)

# ---------- Measure ----------

def width.go(s: String, +u: F32, acc: F32) -> F32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      width.go(rest, u, (acc + advance(glyph(code(c))) * u * pick(is_lower(c), lower_scale(), 1.0) * 0.5 : F32))

# The width of a line of text at a size, in pixels: where the pen ends.
def width(s: String, sz: F32) -> F32:
  width.go(s, step(sz), 0.0)

# ---------- Strokes ----------

def stroke(on: Bool, ax: F32, ay: F32, bx: F32, by: F32, hw: F32, col: U32, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match on:
    case False{}:
      segs
    case True{}:
      Paint.Seg{ax, ay, bx, by, hw, col} <> segs

# A glyph's strokes from x on the baseline, u a grid step: (px, py) is the last point and `down`
# whether the pen was on the paper there.
def strokes(g: String, down: Bool, +px: F32, +py: F32, +x: F32, +base: F32, +u: F32, +hw: F32, +col: U32, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match g:
    case SNil{}:
      segs
    case SCon{Chr{+c}, rest}:
      +k = (c - 48 : U32)
      +on = (c > 32 : U32)
      +qx = (x + U32.to_f32((k % 5 : U32)) * u : F32)
      +qy = (base - (6.0 - U32.to_f32((k / 5 : U32))) * u : F32)
      strokes(rest, on, qx, qy, x, base, u, hw, col, stroke(Bool.and(down, on), px, py, qx, qy, hw, col, segs))

def line(s: String, +x: F32, +base: F32, +u: F32, +hw: F32, +col: U32, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match s:
    case SNil{}:
      segs
    case SCon{Chr{+c}, rest}:
      +k = (u * pick(is_lower(c), lower_scale(), 1.0) : F32)
      +g = glyph(code(c))
      line(rest, (x + advance(g) * k * 0.5 : F32), base, u, hw, col, strokes(points(g), False{}, 0.0, 0.0, x, base, k, hw, col, segs))

# A line of text of a size (pixels) and a color at (x, y), the top left of its box, added to the
# strokes already in `segs`.
def put(x: F32, y: F32, +sz: F32, col: U32, s: String, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  line(s, x, (y + baseline(sz) : F32), step(sz), half_stroke(sz), col, segs)
