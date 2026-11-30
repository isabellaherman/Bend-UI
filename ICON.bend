# Icon: one of Bend-UI's icons (ICONS.bend) as paint items, for the native layout. On the web an icon
# is the SVG sprite drawn with `.icon` in ui.css (fill none, stroke currentColor, stroke width
# TOKENS.bend's icon_stroke in the 24-unit box, round caps and joins); here the same shapes become
# strokes (PATH.bend) painted by PAINT.bend.
#
#   Icon.items(name, w, h, col, rest)       what LAYOUT.bend's `icon_items` hook needs
#   Icon.strokes(name, x, y, size, col, rest)   the strokes alone, the 24-unit box at (x, y)
#
# An icon is drawn as big as the shorter side of its box and centered in it, on whole pixels. An id
# Bend-UI does not have draws nothing.
#
# Cost: `items` reads the icon's data and cuts its shapes into strokes on every call. At 16 pixels an
# icon is 2 to 82 strokes (14 for the middle one), made in about a microsecond (settings, the largest,
# about 9); painting them costs several times more than making them. An icon at a given size and color
# is always the same strokes, so a caller that draws many may keep the list per (name, size, color)
# and reuse it: the strokes are relative to the box, so one list serves every place the icon is drawn,
# through the Offset the layout already puts around a box.
#
# Limits:
# - A filled circle (only the tag's dot, r = .5) is drawn as its stroke, which already covers its
#   inside: a disk of radius r is within the stroke's half width (.875) of the circle when r is at most
#   that. A larger filled shape would need a fill, which no icon has.

import Base
import ./PAINT.bend as Paint
import ./ICONS.bend as Icons
import ./PATH.bend as Path

# A rect's corner radius on one axis as SVG resolves it: the attribute, or the other axis's when it is
# absent, or 0 when both are; at most half the side.
def radius(given: Maybe<&2, U32>, other: Maybe<&2, U32>, +half: U32) -> U32:
  U32.min(Maybe.default(&2, U32, Maybe.or(&2, U32, given, other), 0), half)

def path_or(m: Maybe<&2, List<&2, Paint.Seg>>, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match m:
    case Some{segs}:
      segs
    case None{}:
      rest

# The strokes of one shape, in front of rest. A path that cannot be read draws nothing.
def shape(s: Icons.Shape, +a: Path.At, +rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match s:
    case Icons.path{d}:
      path_or(Path.path(d, a, rest), rest)
    case Icons.circle{cx, cy, r, fill}:
      Path.circle(cx, cy, r, a, rest)
    case Icons.rect{x, y, +width, +height, +rx, +ry}:
      Path.rect(x, y, width, height, radius(rx, ry, (width / 2 : U32)), radius(ry, rx, (height / 2 : U32)), a, rest)
    case Icons.line{x1, y1, x2, y2}:
      Path.line(x1, y1, x2, y2, a, rest)
    case Icons.polyline{ps}:
      Path.points(ps, False{}, a, rest)
    case Icons.polygon{ps}:
      Path.points(ps, True{}, a, rest)

def shapes(ss: List<&2, Icons.Shape>, +a: Path.At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match ss:
    case Nil{}:
      rest
    case Con{s, more}:
      shapes(more, a, shape(s, a, rest))

def strokes.of(m: Maybe<&2, List<&2, Icons.Shape>>, +a: Path.At, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match m:
    case None{}:
      rest
    case Some{ss}:
      shapes(ss, a, rest)

# The strokes of the icon `name` with its 24-unit box at (x, y) pixels, `size` pixels wide, in the
# color col, in front of rest; rest alone for an id Bend-UI does not have.
def strokes(name: String, +x: F32, +y: F32, +size: F32, +col: U32, rest: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  strokes.of(Icons.shapes(name), Path.at(x, y, size, col), rest)

# Where an icon of the shorter side goes in a side of n pixels: centered, on a whole pixel.
def inset(+n: U32, +size: U32) -> U32:
  ((n - size) / 2 : U32)

def items.of(m: Maybe<&2, List<&2, Icons.Shape>>, +w: U32, +h: U32, +col: U32, rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match m:
    case None{}:
      rest
    case Some{ss}:
      +size = U32.min(w, h)
      Paint.Ink{shapes(ss, Path.at(U32.to_f32(inset(w, size)), U32.to_f32(inset(h, size)), U32.to_f32(size), col), Nil{})} <> rest

# The paint items of the icon `name` in a w by h box (coordinates from the box's top left corner),
# drawn in col, in front of rest: one Ink of its strokes, as big as the box's shorter side and centered.
# An id Bend-UI does not have adds nothing. The signature is LAYOUT.bend's `icon_items`.
def items(+name: String, +w: U32, +h: U32, +col: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  items.of(Icons.shapes(name), w, h, col, rest)
