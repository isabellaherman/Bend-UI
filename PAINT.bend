# Paint: the native drawer's ink. A screen is a list of marks in pixels (x to the right, y down, from
# the window's top left corner), and `image` turns that list into the `Image` a Bend window shows.
# Nothing here knows HTML, CSS or a browser: it is what lets Bend-UI draw in a window Bend opens.
#
# The one mark now is a stroke (`Seg`): every point within `hw` pixels of the line from a to b, in one
# color. Text is made of strokes (FONT.bend). Boxes come next.
#
# How a frame is painted: the window reads an Image as a square split in four, again and again. `image`
# walks the same squares and, for each one, keeps only the strokes that reach it. A square no stroke
# reaches is one flat `Pix` of the background, so an empty area costs one step whatever its size. A
# pixel a stroke's edge crosses gets a mix of the two colors, by how much of the pixel the stroke
# covers, so thin lines stay smooth.
#
# Limits now:
# - Colors are opaque 0xRRGGBB. Strokes of one color that overlap count once; a stroke of another
#   color paints over what came before it in the list.
# - The mix is done on the stored color values, as a browser does by default.

import Base

type Seg is Data:
  Seg{ax: F32, ay: F32, bx: F32, by: F32, hw: F32, col: U32}

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

def pick_nat(c: Bool, a: Nat, b: Nat) -> Nat:
  match c:
    case True{}:
      a
    case False{}:
      b

# ---------- Colors ----------

# One hex digit's value: "0".."9", "a".."f" or "A".."F".
def hex_digit(+c: U32) -> U32:
  pick((c >= 97 : U32), (c - 87 : U32), pick((c >= 65 : U32), (c - 55 : U32), (c - 48 : U32)))

def hex.go(s: String, +acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      hex.go(rest, pick(U32.is_eq(c, 35), acc, (acc * 16 + hex_digit(c) : U32)))

# A color token as TOKENS.bend writes it ("#1c1b19") as the number a pixel holds (0x1c1b19).
def hex(s: String) -> U32:
  hex.go(s, 0)

def mix_channel(a: U32, b: U32, t: F32) -> U32:
  F32.to_u32((F32.lerp(U32.to_f32(a), U32.to_f32(b), t) + 0.5 : F32))

# Color a with t of color b over it: t 0.0 is a, 1.0 is b.
def mix(+a: U32, +b: U32, +t: F32) -> U32:
  +r = mix_channel((U32.shrn(a, 16n) .&. 255 : U32), (U32.shrn(b, 16n) .&. 255 : U32), t)
  +g = mix_channel((U32.shrn(a, 8n) .&. 255 : U32), (U32.shrn(b, 8n) .&. 255 : U32), t)
  +l = mix_channel((a .&. 255 : U32), (b .&. 255 : U32), t)
  (r * 65536 + g * 256 + l : U32)

# ---------- One pixel ----------

# How far the point p is from the line a to b.
def dist(+px: F32, +py: F32, +ax: F32, +ay: F32, +bx: F32, +by: F32) -> F32:
  +dx = (bx - ax : F32)
  +dy = (by - ay : F32)
  +t = F32.clamp((((px - ax) * dx + (py - ay) * dy) / F32.max((dx * dx + dy * dy : F32), 0.000001) : F32), 0.0, 1.0)
  F32.hypot((px - ax - t * dx : F32), (py - ay - t * dy : F32))

# How much of the pixel centered on p the stroke covers, 0.0 to 1.0.
def cover(s: Seg, +px: F32, +py: F32) -> F32:
  Seg{ax, ay, bx, by, hw, col} = s
  F32.clamp((hw + 0.5 - dist(px, py, ax, ay, bx, by) : F32), 0.0, 1.0)

def seg_col(s: Seg) -> U32:
  Seg{ax, ay, bx, by, hw, col} = s
  col

# The color of the pixel centered on p: `under` is what is painted so far, `ink` the color of the
# strokes being gathered and `cov` how much of the pixel they cover. Strokes of the same color keep
# the largest cover; a new color settles the one before it.
def shade.next(same: Bool, +under: U32, +ink: U32, +cov: F32, +col: U32, +c: F32) -> U32 & U32 & F32:
  match same:
    case True{}:
      (under, ink, F32.max(cov, c))
    case False{}:
      (mix(under, ink, cov), col, c)

def shade.go(segs: List<&2, Seg>, +px: F32, +py: F32, state: U32 & U32 & F32) -> U32:
  match segs:
    case Nil{}:
      (under, ink, cov) = state
      mix(under, ink, cov)
    case Con{+s, rest}:
      (under, +ink, cov) = state
      +col = seg_col(s)
      shade.go(rest, px, py, shade.next(U32.is_eq(col, ink), under, ink, cov, col, cover(s, px, py)))

def shade(segs: List<&2, Seg>, x: U32, y: U32, +bg: U32) -> U32:
  shade.go(segs, (U32.to_f32(x) + 0.5 : F32), (U32.to_f32(y) + 0.5 : F32), (bg, bg, 0.0))

# ---------- Which strokes reach a square ----------

# Whether the stroke can color a pixel of the square centered on c whose corners are r away.
def reaches(s: Seg, +cx: F32, +cy: F32, +r: F32) -> Bool:
  Seg{ax, ay, bx, by, hw, col} = s
  (dist(cx, cy, ax, ay, bx, by) < hw + r + 0.5 : F32)

def keep.one(yes: Bool, s: Seg, rest: List<&2, Seg>) -> List<&2, Seg>:
  match yes:
    case True{}:
      s <> rest
    case False{}:
      rest

# The strokes that reach the square of side `side` whose top left corner is (x0, y0), in order.
def keep.go(segs: List<&2, Seg>, +cx: F32, +cy: F32, +r: F32) -> List<&2, Seg>:
  match segs:
    case Nil{}:
      Nil{}
    case Con{+s, rest}:
      keep.one(reaches(s, cx, cy, r), s, keep.go(rest, cx, cy, r))

def keep(segs: List<&2, Seg>, x0: U32, y0: U32, +side: U32) -> List<&2, Seg>:
  +half = (U32.to_f32(side) * 0.5 : F32)
  keep.go(segs, (U32.to_f32(x0) + half : F32), (U32.to_f32(y0) + half : F32), (half * 1.4143 : F32))

def none(segs: List<&2, Seg>) -> Bool:
  match segs:
    case Nil{}:
      True{}
    case Con{s, rest}:
      False{}

# A square is one flat color when no stroke reaches it or when it lies off the frame.
def is_flat(segs: List<&2, Seg>, x0: U32, y0: U32, w: U32, h: U32) -> Bool:
  none(segs) || (x0 >= w : U32) || (y0 >= h : U32)

# ---------- The frame ----------

# A square of side 2^d, one quarter after another: the last levels, down to each pixel.
def fine(+d: Nat, flat: Bool, +x0: U32, +y0: U32, +w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  match d:
    case 0n:
      Pix{shade(segs, x0, y0, bg)}
    case 1n+e:
      match flat:
        case True{}:
          Pix{bg}
        case False{}:
          +s = U32.shln(1, e)
          +x1 = (x0 + s : U32)
          +y1 = (y0 + s : U32)
          +a = keep(segs, x0, y0, s)
          +b = keep(segs, x1, y0, s)
          +c = keep(segs, x0, y1, s)
          +f = keep(segs, x1, y1, s)
          tl = fine(e, is_flat(a, x0, y0, w, h), x0, y0, w, h, bg, a)
          tr = fine(e, is_flat(b, x1, y0, w, h), x1, y0, w, h, bg, b)
          bl = fine(e, is_flat(c, x0, y1, w, h), x0, y1, w, h, bg, c)
          br = fine(e, is_flat(f, x1, y1, w, h), x1, y1, w, h, bg, f)
          Qua{tl, tr, bl, br}

# A square of side 2^(k + d): k levels whose four quarters are painted at the same time, each on
# its own core, then `fine` for the last d levels.
def tiles(+k: Nat, +d: Nat, flat: Bool, +x0: U32, +y0: U32, +w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  match k:
    case 0n:
      fine(d, flat, x0, y0, w, h, bg, segs)
    case 1n+j:
      match flat:
        case True{}:
          Pix{bg}
        case False{}:
          +s = U32.shln(1, Nat.add(j, d))
          +x1 = (x0 + s : U32)
          +y1 = (y0 + s : U32)
          +a = keep(segs, x0, y0, s)
          +b = keep(segs, x1, y0, s)
          +c = keep(segs, x0, y1, s)
          +f = keep(segs, x1, y1, s)
          tl tr bl br = tiles(j, d, is_flat(a, x0, y0, w, h), x0, y0, w, h, bg, a)
            tiles(j, d, is_flat(b, x1, y0, w, h), x1, y0, w, h, bg, b)
            tiles(j, d, is_flat(c, x0, y1, w, h), x0, y1, w, h, bg, c)
            tiles(j, d, is_flat(f, x1, y1, w, h), x1, y1, w, h, bg, f)
          Qua{tl, tr, bl, br}

# How many times a square of 16 pixels doubles to cover n pixels (16 -> 0, 512 -> 5, 760 -> 6).
def doublings(fuel: Nat, +n: U32, +side: U32) -> Nat:
  match fuel:
    case 0n:
      0n
    case 1n+f:
      Nat.add(pick_nat((side < n : U32), 1n, 0n), doublings(f, n, (side * 2 : U32)))

# The frame of a w by h window: `bg` everywhere, the strokes over it. The square the window reads is
# the smallest power of two that holds the frame, 16 pixels at least.
def image(+w: U32, +h: U32, +bg: U32, +segs: List<&2, Seg>) -> Image:
  tiles(doublings(16n, U32.max(w, h), 16), 4n, is_flat(segs, 0, 0, w, h), 0, 0, w, h, bg, segs)

# ---------- The display list ----------
#
# What a native frame is made of once the layout has placed every box: a list of items, painted in
# order, each over the ones before it. The painter for these items comes in the next package; today
# `image` above still paints strokes only, and nothing here changes what it does.
#
# Coordinates are pixels, x to the right and y down from the top left of whatever holds the item (the
# window, or the `Clip` or `Offset` around it). They are U32 read as signed 32-bit numbers (two's
# complement): an `Offset` that scrolls a block up gives it a y below 0, and a box partly above the
# window starts there. Why U32 and not F32 or a signed type: Bend has no I32, and the checker cannot
# compute F32, so laws about a layout or a display list could not be stated. Adding and subtracting
# wrap around, which is exactly signed arithmetic; only order needs care: compare with `lt_signed`, not
# `<`. Widths, heights, radii and stroke widths are never below 0, so they are plain U32.
#
# Colors are 0xRRGGBB; `alpha` is how opaque, 0 (not drawn) to 255 (opaque).
#
# - Fill: a rectangle w by h at (x, y) with corners rounded to r.
# - Ring: a border of `width` drawn inside the same rectangle, following its corners (a box's border;
#   for a focus ring outside a box, the layout gives the larger rectangle).
# - Ink: strokes, as `image` draws them today (text from FACE.bend, a rule, an icon's lines). Their
#   coordinates are F32 already and are moved by the `Offset`s and cut by the `Clip`s around them.
# - Clip: the items inside are painted only within the rectangle (its corners rounded to r).
# - Offset: the items inside are painted moved by (dx, dy). A block laid out once is drawn again at
#   another place this way, which is how a scrolled or cached part is reused without walking it again.
#   (The brief named it Move; Base's Event already has a constructor Move, and constructor names
#   cannot repeat Base's.)

type Item is Data:
  Fill{x: U32, y: U32, w: U32, h: U32, r: U32, col: U32, alpha: U32}
  Ring{x: U32, y: U32, w: U32, h: U32, r: U32, width: U32, col: U32, alpha: U32}
  Ink{segs: List<&2, Seg>}
  Clip{x: U32, y: U32, w: U32, h: U32, r: U32, items: List<&2, Item>}
  Offset{dx: U32, dy: U32, items: List<&2, Item>}

# A coordinate n pixels before 0 (n is how far before it).
def neg(+n: U32) -> U32:
  (0 - n : U32)

# Whether a coordinate is below 0.
def is_neg(+n: U32) -> Bool:
  (n >= 2147483648 : U32)

# a < b, both read as signed coordinates.
def lt_signed(+a: U32, +b: U32) -> Bool:
  (U32.xor(a, 2147483648) < U32.xor(b, 2147483648) : U32)

def to_f32_signed.if(below: Bool, +n: U32) -> F32:
  match below:
    case True{}:
      (0.0 - U32.to_f32(neg(n)) : F32)
    case False{}:
      U32.to_f32(n)

# A signed coordinate as F32 pixels, for the strokes.
def to_f32_signed(+n: U32) -> F32:
  to_f32_signed.if(is_neg(n), n)
