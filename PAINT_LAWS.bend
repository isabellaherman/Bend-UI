# Laws of the painter's whole-number parts (PAINT.bend): signed coordinates, the mix of two colors,
# boxes against squares, and how a square sorts a mark. Each is a case the checker computes.
import Base
import ./PAINT.bend as P
import ./MASK.bend as M

# LAW: -5 is before 3, and 3 is not before -5 (coordinates read as signed).
law signed_order:
  {Bool.and(P.lt_signed(P.neg(5), 3), Bool.not(P.lt_signed(3, P.neg(5)))) == True{} : Bool}

# LAW: a coordinate far before the frame is pulled in to just past it (c + 2 before 0), shifted.
law edge_pulled_in:
  {U32.is_eq(P.edge(P.neg(5000), 4, 1024), (P.bias() - 6 : U32)) == True{} : Bool}

# LAW: mixing with no coverage keeps the color under; with all of it gives the color over.
law mix8_ends:
  {Bool.and(U32.is_eq(P.mix8(1193046, 16711680, 0), 1193046), U32.is_eq(P.mix8(1193046, 16711680, 256), 16711680)) == True{} : Bool}

# LAW: half of white over black is mid grey on every channel (128 rounds 127.5 up).
law mix8_half:
  {U32.is_eq(P.mix8(0, 16777215, 128), 8421504) == True{} : Bool}

# LAW: alpha 255 is all of a pixel, alpha 0 none of it.
law alpha_ends:
  {Bool.and(U32.is_eq(P.alpha_t(255), 256), U32.is_eq(P.alpha_t(0), 0)) == True{} : Bool}

# LAW: boxes that only touch at an edge share no pixel.
law meets_edge_is_apart:
  {P.meets(0, 0, 10, 10, 10, 0, 20, 10) == False{} : Bool}

# LAW: a square in the middle of a box with corners of radius 8 is in its straight part; the corner
# square is not.
law cross_middle_not_corner:
  {Bool.and(P.in_cross(P.round_of(0, 0, 100, 50, 8, 1024, 720), (P.bias() + 16 : U32), (P.bias() + 16 : U32), (P.bias() + 32 : U32), (P.bias() + 32 : U32)),
    Bool.not(P.in_cross(P.round_of(0, 0, 100, 50, 8, 1024, 720), P.bias(), P.bias(), (P.bias() + 4 : U32), (P.bias() + 4 : U32)))) == True{} : Bool}

# LAW: a pixel deep inside a rounded corner is covered and one outside its arc is not (the band on
# the arc is F32, which the checker does not compute).
law corner_coverage:
  {Bool.and(U32.is_eq(P.round_cov(P.round_of(0, 0, 40, 40, 10, 1024, 720), (P.bias() + 5 : U32), (P.bias() + 5 : U32)), 256),
    U32.is_eq(P.round_cov(P.round_of(0, 0, 40, 40, 10, 1024, 720), P.bias(), P.bias()), 0)) == True{} : Bool}

# LAW: a straight edge on a pixel boundary is sharp: the last pixel in is all covered, the next none.
law straight_edge_sharp:
  {Bool.and(U32.is_eq(P.round_cov(P.round_of(0, 0, 40, 40, 6, 1024, 720), (P.bias() + 39 : U32), (P.bias() + 20 : U32)), 256),
    U32.is_eq(P.round_cov(P.round_of(0, 0, 40, 40, 6, 1024, 720), (P.bias() + 40 : U32), (P.bias() + 20 : U32)), 0)) == True{} : Bool}

# LAW: an opaque fill covering a square is code 3 (it hides everything under it); half transparent, 2.
law opaque_fill_hides:
  {Bool.and(U32.is_eq(P.code(P.PFill{P.bias(), P.bias(), (P.bias() + 64 : U32), (P.bias() + 64 : U32), P.round_of(0, 0, 64, 64, 0, 1024, 720), 255, 256, P.NoClips{}}, False{}, (P.bias() + 16 : U32), (P.bias() + 16 : U32), (P.bias() + 32 : U32), (P.bias() + 32 : U32)), 3),
    U32.is_eq(P.code(P.PFill{P.bias(), P.bias(), (P.bias() + 64 : U32), (P.bias() + 64 : U32), P.round_of(0, 0, 64, 64, 0, 1024, 720), 255, 129, P.NoClips{}}, False{}, (P.bias() + 16 : U32), (P.bias() + 16 : U32), (P.bias() + 32 : U32), (P.bias() + 32 : U32)), 2)) == True{} : Bool}

# A glyph piece of item `id` at the frame's top-left 4 by 4 square whose first row has coverage a at
# pixel 0, of a run key (color and alpha in the top byte).
def piece(+a: U32, +key: U32, +id: U32) -> P.Prim:
  P.PMask{P.bias(), P.bias(), (P.bias() + 16 : U32), (P.bias() + 4 : U32), P.bias(), P.bias(), key, id, a, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, P.NoClips{}}

# A 1 by 1 blue fill at (x, 0).
def dot(+x: U32) -> P.Prim:
  P.PFill{(P.bias() + x : U32), P.bias(), (P.bias() + x + 1 : U32), (P.bias() + 1 : U32), P.round_of(x, 0, 1, 1, 0, 1024, 720), 255, 256, P.NoClips{}}

# The pixel (0, 0) over white under a list of marks.
def at0(ps: List<&2, P.Prim>) -> U32:
  P.shade8(ps, P.bias(), P.bias(), 16777215, 16777215, 4294967295, 0)

# LAW: two pieces of one item's run (red, opaque) take the larger coverage once: a pixel covered 100
# and 200 is white with 200 of red, not red mixed twice.
law run_keeps_largest:
  {U32.is_eq(at0([piece(100, 4294901760, 0), piece(200, 4294901760, 0)]), P.mix8(16777215, 16711680, P.alpha_t(200))) == True{} : Bool}

# LAW (D1): a mark that does not cover the pixel (a dot elsewhere) between two pieces of a run does
# not end the run there.
law run_not_broken_by_mark_elsewhere:
  {U32.is_eq(at0([piece(100, 4294901760, 0), dot(9), piece(200, 4294901760, 0)]), at0([piece(100, 4294901760, 0), piece(200, 4294901760, 0)])) == True{} : Bool}

# LAW: a mark that covers the pixel between them does end the run: the second piece mixes over it.
law run_broken_by_mark_here:
  {U32.is_eq(at0([piece(100, 4294901760, 0), dot(0), piece(200, 4294901760, 0)]), P.mix8(255, 16711680, P.alpha_t(200))) == True{} : Bool}

# LAW (N1): a piece of another item with coverage 0 at the pixel (inside its box) does not end the run.
law run_not_broken_by_zero_coverage:
  {U32.is_eq(at0([piece(100, 4294901760, 0), piece(0, 255, 1), piece(200, 4294901760, 0)]), at0([piece(100, 4294901760, 0), piece(200, 4294901760, 0)])) == True{} : Bool}

# LAW: the run's alpha (here 128) applies once to its largest coverage; all coverage at alpha 255 is
# exactly the color, coverage 0 leaves the pixel.
law run_alpha_once:
  {Bool.and(Bool.and(U32.is_eq(at0([piece(255, 2164195328, 0), piece(255, 2164195328, 0)]), P.mix8(16777215, 16711680, P.alpha_t(128))),
    U32.is_eq(at0([piece(255, 4294901760, 0)]), 16711680)), U32.is_eq(at0([piece(0, 4294901760, 0)]), 16777215)) == True{} : Bool}

# LAW (N2): a run never spans items: two black alpha-128 marks covering the pixel, in two items, are
# composited twice (over); in one item, once.
law run_not_spanning_items:
  {Bool.and(U32.is_eq(at0([piece(255, 2147483648, 0), piece(255, 2147483648, 1)]), P.mix8(P.mix8(16777215, 0, P.alpha_t(128)), 0, P.alpha_t(128))),
    U32.is_eq(at0([piece(255, 2147483648, 0), piece(255, 2147483648, 0)]), P.mix8(16777215, 0, P.alpha_t(128)))) == True{} : Bool}

# LAW (D3): a size past 2^31 stops the far edge at 2^31 - 1 instead of wrapping below 0; from a start
# below 0 the far edge is exact.
law far_edge_saturates:
  {Bool.and(Bool.and(U32.is_eq(P.far(0, 3000000000), 2147483647), U32.is_eq(P.far(2147483000, 4294967295), 2147483647)),
    Bool.and(U32.is_eq(P.far(P.neg(10), 30), 20), U32.is_eq(P.far(P.neg(2147483641), 2147483648), 7))) == True{} : Bool}

# LAW (D3): from below 0 a size can still reach past 2^31 - 1, and stops there.
law far_edge_saturates_from_below:
  {U32.is_eq(P.far(P.neg(1047411128), 4294967295), 2147483647) == True{} : Bool}

# A mark's 16 words whose bytes count 1, 2, 3, ... in reading order (row by row, pixel 0 first).
def w(+j: U32) -> U32:
  (j * 4 + 1 + U32.shln((j * 4 + 2 : U32), 8n) + U32.shln((j * 4 + 3 : U32), 16n) + U32.shln((j * 4 + 4 : U32), 24n) : U32)

# The coverage the pixel loop reads at column k, row r of a piece at the frame's corner.
def cov_at(+k: U32, +r: U32) -> U32:
  P.mask_cov(True{}, P.bias(), P.bias(), w(0), w(1), w(2), w(3), w(4), w(5), w(6), w(7), w(8), w(9), w(10), w(11), w(12), w(13), w(14), w(15), (P.bias() + k : U32), (P.bias() + r : U32))

# LAW: pixel k of row r is byte k % 4 (low byte first) of word 4 r + k / 4.
law mask_layout:
  {Bool.and(Bool.and(Bool.and(U32.is_eq(cov_at(0, 0), P.alpha_t(1)), U32.is_eq(cov_at(3, 0), P.alpha_t(4))), Bool.and(U32.is_eq(cov_at(5, 1), P.alpha_t(22)), U32.is_eq(cov_at(10, 2), P.alpha_t(43)))),
    Bool.and(U32.is_eq(cov_at(15, 3), P.alpha_t(64)), U32.is_eq(cov_at(12, 3), P.alpha_t(61)))) == True{} : Bool}

# One red glyph whose mask is one 16-pixel row (words 1, 2, 3, 4) at its pen, placed at (0, y).
def one_row(+y: U32) -> List<&2, P.Item>:
  [P.Glyphs{16711680, 255, [P.Placed{0, y, M.Mask{0, 0, 16, 1, [M.Strip{0, 0, 1, [M.Row{1, 2, 3, 4}]}]}}]}]

def gathered(items: List<&2, P.Item>) -> List<&2, P.Prim>:
  P.marks(items, 16, 16, P.bias(), P.bias(), (P.bias() + 16 : U32), (P.bias() + 16 : U32))

# The piece that row makes at frame row y: on the 4-row grid at y - y % 4, in its row y % 4.
def packed(+top: U32, +a: U32, +b: U32, +c: U32, +d: U32, +e: U32, +f: U32, +g: U32, +h: U32, +i: U32, +j: U32, +k: U32, +l: U32, +m: U32, +n: U32, +o: U32, +q: U32) -> List<&2, P.Prim>:
  [P.PMask{P.bias(), (P.bias() + top : U32), (P.bias() + 16 : U32), (P.bias() + top + 4 : U32), P.bias(), (P.bias() + top : U32), 4294901760, 0, a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, q, P.NoClips{}}]

# LAWS: the four-row packing at each of the four phases of the frame's 4-row grid (rows 0..3), and on
# the next band (row 5).
law mask_phase0:
  {gathered(one_row(0)) == packed(0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) : List<&2, P.Prim>}

law mask_phase1:
  {gathered(one_row(1)) == packed(0, 0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0) : List<&2, P.Prim>}

law mask_phase2:
  {gathered(one_row(2)) == packed(0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0) : List<&2, P.Prim>}

law mask_phase3:
  {gathered(one_row(3)) == packed(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4) : List<&2, P.Prim>}

law mask_next_band:
  {gathered(one_row(5)) == packed(4, 0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0) : List<&2, P.Prim>}

# LAW (N1): an InkA or Glyphs item with alpha 0 makes no mark (and is not read).
law alpha0_items_drop:
  {gathered([P.InkA{[P.Seg{1.0, 1.0, 9.0, 9.0, 1.0, 255}], 0}, P.Glyphs{255, 0, [P.Placed{0, 3, M.Mask{0, 0, 16, 1, [M.Strip{0, 0, 1, [M.Row{1, 2, 3, 4}]}]}}]}]) == Nil{} : List<&2, P.Prim>}

# LAW: Mask.ok holds for a mask whose box holds its strip and whose strip has its h rows; not when the
# box misses the strip, nor when h is not the number of rows.
law mask_ok:
  {Bool.and(M.ok(M.Mask{0, P.neg(2), 16, 2, [M.Strip{0, P.neg(2), 2, [M.Row{1, 0, 0, 0}, M.Row{0, 0, 0, 1}]}]}),
    Bool.and(Bool.not(M.ok(M.Mask{40, 0, 4, 4, [M.Strip{0, P.neg(2), 2, [M.Row{1, 0, 0, 0}, M.Row{0, 0, 0, 1}]}]})),
      Bool.not(M.ok(M.Mask{0, P.neg(2), 16, 2, [M.Strip{0, P.neg(2), 2, [M.Row{1, 0, 0, 0}]}]})))) == True{} : Bool}
