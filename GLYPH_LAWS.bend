# Laws of GLYPH.bend's whole-number parts: coverage of edges on a tiny square (full inside, nothing
# outside, half on a half-covered pixel), packing alphas into mask rows, masks of a box glyph at whole
# and quarter pixel positions, the cache key and the cache's limit. The lift is left out (mode 0, no
# lift): it is the one F32 step, and the checker does not compute F32.
import Base
import ./TTF.bend as TTF
import ./MASK.bend as Mask
import ./GLYPH.bend as Glyph
import ./FACE.bend as Face

# Font units are subpixels here: 1 px at 64 units per em, y turned down from the mask's height h.
def plain(+w: U32, +h: U32) -> Glyph.Scale:
  Glyph.Scale{1, 64, 0, (h * 64 : U32), w, h, (w + 1 : U32)}

# A rectangle from (0, 0) to (x, y) in font units (y up), as a closed contour.
def rect(+x: U32, +y: U32) -> List<&2, List<&2, TTF.Curve>>:
  [[TTF.Line{0, 0, 0, y}, TTF.Line{0, y, x, y}, TTF.Line{x, y, x, 0}, TTF.Line{x, 0, 0, 0}]]

# LAW: a pixel the shape covers is 255, one it does not touch 0.
law full_and_empty:
  {Glyph.cover(rect(64, 64), 2, 1, 0, plain(2, 1)) == [[255, 0]] : List<&2, List<&2, U32>>}

# LAW: a pixel half covered across (the edge at x = 1.5 px) is half: 128.
law half_across:
  {Glyph.cover(rect(96, 64), 2, 1, 0, plain(2, 1)) == [[255, 128]] : List<&2, List<&2, U32>>}

# LAW: a pixel half covered down (the shape 0.5 px tall in a 1 px row) is half too.
law half_down:
  {Glyph.cover(rect(64, 32), 1, 1, 0, plain(1, 1)) == [[128]] : List<&2, List<&2, U32>>}

# LAW: a quarter (half across and half down) is a quarter: 64.
law quarter:
  {Glyph.cover(rect(32, 32), 1, 1, 0, plain(1, 1)) == [[64]] : List<&2, List<&2, U32>>}

# LAW: a diagonal edge through a pixel's corners covers half of it.
law diagonal_half:
  {Glyph.cover([[TTF.Line{0, 0, 0, 64}, TTF.Line{0, 64, 64, 0}, TTF.Line{64, 0, 0, 0}]], 1, 1, 0, plain(1, 1)) == [[128]] : List<&2, List<&2, U32>>}

# LAW: two overlapping shapes count once where they cover a pixel fully.
law overlap_counts_once:
  {Glyph.cover(TTF.cat(List<&2, TTF.Curve>, rect(64, 64), rect(64, 64)), 1, 1, 0, plain(1, 1)) == [[255]] : List<&2, List<&2, U32>>}

# A rectangle from (x0, 0) to (x1, y) (y up), clockwise as a TrueType outline is.
def rect2(+x0: U32, +x1: U32, +y: U32) -> List<&2, TTF.Curve>:
  [TTF.Line{x0, 0, x0, y}, TTF.Line{x0, y, x1, y}, TTF.Line{x1, y, x1, 0}, TTF.Line{x1, 0, x0, 0}]

# The same rectangle wound the other way (a hole).
def hole(+x0: U32, +x1: U32, +y: U32) -> List<&2, TTF.Curve>:
  [TTF.Line{x0, 0, x1, 0}, TTF.Line{x1, 0, x1, y}, TTF.Line{x1, y, x0, y}, TTF.Line{x0, y, x0, 0}]

# LAW: two shapes winding the same way that overlap on a pixel they half cover count once there (the
# careful path: a sum of the two would give full).
law overlap_partial_counts_once:
  {Glyph.cover([rect2(0, 32, 64), rect2(0, 32, 64)], 1, 1, 0, plain(1, 1)) == [[128]] : List<&2, List<&2, U32>>}

# LAW: shapes overlapping in part: their union (0 to 48 of 64) is three quarters: 191.
law overlap_union:
  {Glyph.cover([rect2(0, 32, 64), rect2(16, 48, 64)], 1, 1, 0, plain(1, 1)) == [[191]] : List<&2, List<&2, U32>>}

# LAW: a hole (a contour wound the other way) takes its part away: half.
law hole_takes_away:
  {Glyph.cover([rect2(0, 64, 64), hole(32, 64, 64)], 1, 1, 0, plain(1, 1)) == [[128]] : List<&2, List<&2, U32>>}

# LAW: how many edges a curve becomes: a flat one 1; a bend of 64 subpixels 5; of 4096, 33 (each
# stays within 1/64 px of the curve).
law flat_counts:
  {(Glyph.flat.count(0, 0, 32, 0, 64, 0), Glyph.flat.count(0, 0, 32, 32, 64, 0), Glyph.flat.count(0, 0, 2048, 2048, 4096, 0)) == (1, 5, 33) : U32 & U32 & U32}

# LAW: masks keep MASK.bend's contract (each strip's 16 by h rectangle inside the box, h rows): the box
# glyph at 10, 13 and 56 px, every quarter, and at 100 px (two strips).
law masks_keep_the_contract:
  {(Mask.ok(Glyph.mask(box(), 2, 10, 0, 0)), Mask.ok(Glyph.mask(box(), 2, 13, 1, 0)), Mask.ok(Glyph.mask(box(), 2, 13, 3, 0)), Mask.ok(Glyph.mask(box(), 2, 56, 2, 0)), Mask.ok(Glyph.mask(box(), 2, 100, 3, 0))) == (True{}, True{}, True{}, True{}, True{}) : Bool & Bool & Bool & Bool & Bool}

# LAW: a job at 300 px (whose key would be the key of 44 px in face 1) is neither made nor kept.
law fill_refuses_past_limits:
  {(Glyph.key(2, 0, 300, 0, 0), Glyph.size(Glyph.fill(Glyph.cache0(), [Glyph.Job{Glyph.key(2, 0, 300, 0, 0), box(), 2, 300, 0, 0}]))) == (Glyph.key(2, 0, 44, 1, 0), 0) : U32 & U32}

# LAW: keep refuses what is not a key (2^29 or more).
law keep_refuses_non_keys:
  {Glyph.size(Glyph.keep(Glyph.cache0(), 536870912, Glyph.empty())) == 0 : U32}

# LAW: 16 alphas packed in a row: pixel k is byte k % 4 of word k / 4, missing pixels 0.
law row_packing:
  {Glyph.row16([1, 2, 3, 4, 5]) == Mask.Row{67305985, 5, 0, 0} : Mask.Row}

def box() -> TTF.Font:
  Face.font(Face.law_fonts(), Face.regular())

# LAW: the law font's box glyph (200 units square, upem 1000) at 10 px is 2 by 2 full pixels above the
# baseline (y -2 is 4294967294), one strip; the box is the strip's: 16 wide.
law mask_whole_pixel:
  {Glyph.mask(box(), 2, 10, 0, 0) == Mask.Mask{0, 4294967294, 16, 2, [Mask.Strip{0, 4294967294, 2, [Mask.Row{65535, 0, 0, 0}, Mask.Row{65535, 0, 0, 0}]}]} : Mask.Mask}

# LAW: the same with the pen half a pixel right (quarter 2): three pixels wide, half, full, half
# (128, 255, 128 is 8454016).
law mask_half_pixel:
  {Glyph.mask(box(), 2, 10, 2, 0) == Mask.Mask{0, 4294967294, 16, 2, [Mask.Strip{0, 4294967294, 2, [Mask.Row{8454016, 0, 0, 0}, Mask.Row{8454016, 0, 0, 0}]}]} : Mask.Mask}

# LAW: an empty glyph (the space) is the empty mask.
law mask_empty:
  {Glyph.mask(box(), 1, 13, 0, 0) == Glyph.empty() : Mask.Mask}

# LAW: the key: glyph | quarter << 14 | px << 16 | face << 24 | lift << 27.
law key_layout:
  {Glyph.key(2937, 3, 13, 4, 1) == 202230649 : U32}

# LAW: a glyph id from 16,384 or a size from 256 px is not kept; every token size is.
law keeps_limits:
  {(Glyph.keeps(16384, 13, 0, 0), Glyph.keeps(100, 256, 0, 0), Glyph.keeps(16383, 255, 7, 3), Glyph.keeps(2937, 56, 4, 1)) == (False{}, False{}, True{}, True{}) : Bool & Bool & Bool & Bool}

# LAW: a mask kept is found under its key.
law keep_then_find:
  {Glyph.find(Glyph.keep(Glyph.cache0(), 7, Glyph.empty()), 7) == Some{Glyph.empty()} : Maybe<&2, Mask.Mask>}

# LAW: a full cache is emptied before the next mask is kept.
law full_cache_empties:
  {Glyph.size(Glyph.keep.at(True{}, Glyph.TBr{Glyph.TNone{}, Glyph.TNone{}}, 8192, 7, Glyph.empty())) == 1 : U32}

def fst(r: Glyph.Cache & Mask.Mask) -> Glyph.Cache:
  (c, m) = r
  c

# LAW: getting a mask twice makes it once.
law get_twice:
  {Glyph.size(fst(Glyph.get(fst(Glyph.get(Glyph.cache0(), box(), 2, 10, 0, 0, 0)), box(), 2, 10, 0, 0, 0))) == 1 : U32}
