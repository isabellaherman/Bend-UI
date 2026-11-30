# Face: what the native layout needs from a font, behind one interface. A layout asks how far each
# character moves the pen, how tall a line is and where its baseline sits, all in whole numbers so a
# law can compute a layout; the painter asks for the items that draw a run of text.
#
# Today every face is FONT.bend's stroke font: sans at 400, 500 and 600 and mono all draw the same
# strokes and measure the same. Another package will put a real font behind these defs; their
# signatures stay as they are, so the layout and the painter do not change when it does.
#
# Units:
# - `px` is the text size in pixels (TOKENS.bend's text_md is 13).
# - `advance` is in 1/64 of a pixel, so a line of a hundred characters adds up with no rounding drift;
#   a layout sums advances and divides by 64 once, where it places a box.
# - `ascent`, `descent` and `line_px` are whole pixels.
# - A run's `x64` is in 1/64 of a pixel, as advances are; `baseline_y` is a pixel row. Both are read as
#   signed (PAINT.bend's display list), so a run may start left of or above its clip.
#
# Limits now:
# - The stroke font has capitals, digits and % / + . , ' - only (FONT.bend); a lower case letter is
#   its capital at 0.72 of the size, every other character a blank as wide as a space.
# - No kerning, no ligatures, no italic: a face is a family and a weight.

import Base
import ./PAINT.bend as Paint
import ./FONT.bend as Font

type Face is Data:
  sans{weight: U32}
  mono{}

# The faces Bend-UI uses: TOKENS.bend's weight_regular, weight_medium and weight_semibold.
def regular() -> Face:
  sans{400}

def medium() -> Face:
  sans{500}

def semibold() -> Face:
  sans{600}

# ---------- Measures ----------

# How far a glyph moves the pen, in half grid steps: the first character of FONT.bend's glyph.
def half_steps(g: String) -> U32:
  match g:
    case SNil{}:
      0
    case SCon{Chr{a}, pts}:
      (a - 48 : U32)

def round_div(+n: U32, +d: U32) -> U32:
  ((n + d / 2) / d : U32)

def advance.of(lower: Bool, +steps: U32, +px: U32) -> U32:
  match lower:
    case True{}:
      round_div((steps * px * 1008 : U32), 375)
    case False{}:
      round_div((steps * px * 56 : U32), 15)

# How far the code point `c` moves the pen at size px, in 1/64 of a pixel. FONT.bend's grid step is
# 7/60 of the size and a glyph moves on half steps, so a capital moves steps * px * 7/120 pixels
# (56/15 in 1/64), and a lower case letter 0.72 (18/25) of that.
def advance(+face: Face, +px: U32, +c: U32) -> U32:
  advance.of(Font.is_lower(c), half_steps(Font.glyph(Font.code(c))), px)

# How far the baseline is below the top of the text's box, in pixels (FONT.bend puts it at 0.88 of
# the size).
def ascent(+face: Face, +px: U32) -> U32:
  round_div((px * 88 : U32), 100)

# How far the box goes below the baseline, in pixels: ascent and descent add up to the size.
def descent(+face: Face, +px: U32) -> U32:
  (px - ascent(face, px) : U32)

# A line's height in pixels for a size and a leading given in percent (TOKENS.bend's leading_ui 1.4
# is 140), rounded to the nearest pixel.
def line_px(+px: U32, +leading: U32) -> U32:
  round_div((px * leading : U32), 100)

# How wide a text is at a size, in 1/64 of a pixel: the sum of its advances.
def width64.go(s: String, +face: Face, +px: U32, acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      width64.go(rest, face, px, (acc + advance(face, px, c) : U32))

def width64(+face: Face, +px: U32, s: String) -> U32:
  width64.go(s, face, px, 0)

# ---------- Paint ----------

def run.go(s: String, +face: Face, +px: U32, +sz: F32, +top: F32, +col: U32, +x64: U32, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match s:
    case SNil{}:
      segs
    case SCon{Chr{+c}, rest}:
      +x = (Paint.to_f32_signed(x64) / 64.0 : F32)
      run.go(rest, face, px, sz, top, col, (x64 + advance(face, px, c) : U32), Font.put(x, top, sz, col, SCon{Chr{c}, SNil{}}, segs))

# The paint items for one run of text: `text` at size px in the color col, its pen starting at x64
# (1/64 of a pixel) on the row baseline_y, added in front of `items`. Each character is placed where
# the sum of the advances before it says, so what is painted is exactly what the layout measured.
def run(+face: Face, +px: U32, +col: U32, +x64: U32, +baseline_y: U32, text: String, items: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  +sz = U32.to_f32(px)
  +top = (Paint.to_f32_signed(baseline_y) - Font.baseline(sz) : F32)
  Paint.Ink{run.go(text, face, px, sz, top, col, x64, Nil{})} <> items
