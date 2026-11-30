# Laws of the TrueType reader (TTF.bend), on the whole-number parts: reading big-endian fields (and 0
# past the end of the file, for any offset), signed fields, the table directory, the character map in
# formats 4 and 12, `load` refusing damaged or unsupported files, and the questions on a complete font
# of 480 bytes written here (lookup, has, advances past the long metrics, short and long loca, simple,
# moved, scaled, 2 by 2, nested and point-matched composite glyphs, glyph ids past the glyph count).
# Each is computed on bytes written here by hand, so a change that breaks one shows here. The reader
# is also checked against the real font files by a separate comparison (see the package report).
import Base
import ./TTF.bend as TTF

# ---------- Fields ----------

# LAW: a 16-bit field is big-endian, and may start in the middle of a 4-byte word.
law u16_is_big_endian:
  {TTF.u16(TTF.data_of([18, 52, 86, 120, 154]), 1) == 13398 : U32}

# LAW: a 32-bit field may cross from one 4-byte word into the next.
law u32_crosses_words:
  {TTF.u32(TTF.data_of([0, 0, 0, 1, 2, 3, 4, 5]), 3) == 16909060 : U32}

# LAW: a byte at or past the end of the file reads as 0, whatever the offset (a read never wraps
# around to the file's first bytes).
law past_the_end_is_zero:
  for +b: TTF.Bytes
  for +top: U32
  for +n: U32
  for +i: U32
  for e: {U32.is_lt(i, n) == False{} : Bool}
  {TTF.u8(TTF.Data8{b, top, n}, i) == 0 : U32}

# LAW: the same on a real list: 3 bytes, read at 3 (in the padding of the last word) and far past it.
law past_the_end_in_padding:
  {TTF.u8(TTF.data_of([7, 8, 9]), 3) == 0 : U32}

law past_the_end_far:
  {TTF.u16(TTF.data_of([7, 8, 9]), 4096) == 0 : U32}

# LAW: a 16-bit field with its top bit set is negative (0xFFFE is -2), and one without is itself.
law s16_negative:
  {TTF.s16(65534) == 4294967294 : U32}

law s16_positive:
  {TTF.s16(1200) == 1200 : U32}

# LAW: an 8-bit field is signed the same way (0xFB is -5).
law s8_negative:
  {TTF.s8(251) == 4294967291 : U32}

# LAW: half of a negative number rounds down (-3 / 2 is -2), as an arithmetic shift does.
law half_rounds_down:
  {TTF.half(4294967293) == 4294967294 : U32}

# LAW: a scale of 1.5 (24576 / 16384) on 3 gives 4.5, rounded to 5; on -3 it gives -4.5, to -4.
law over14_rounds:
  {TTF.over14(73728) == 5 : U32}

law over14_rounds_negative:
  {TTF.over14(4294893568) == 4294967292 : U32}

# ---------- The table directory ----------

# A directory of two tables: head at 44, cmap at 60.
def directory() -> List<&2, U32>:
  [0, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0,
    104, 101, 97, 100, 0, 0, 0, 0, 0, 0, 0, 44, 0, 0, 0, 16,
    99, 109, 97, 112, 0, 0, 0, 0, 0, 0, 0, 60, 0, 0, 0, 16]

# LAW: a table is found by its tag, whatever its place in the directory.
law table_found_first:
  {TTF.table(TTF.data_of(directory()), TTF.tag_head()) == 44 : U32}

law table_found_last:
  {TTF.table(TTF.data_of(directory()), TTF.tag_cmap()) == 60 : U32}

# LAW: a table the font does not have is at 0.
law table_missing_is_zero:
  {TTF.table(TTF.data_of(directory()), TTF.tag_glyf()) == 0 : U32}

# ---------- The character map ----------

# A cmap table (at 0, 58 bytes) with one format 4 subtable (at 12), then an hmtx (at 58) where glyph g
# moves the pen 100 + 10 g, for a font of 8 glyphs. Three segments: A..B by a delta (A is glyph 1), a..c through the glyph array (a is
# 5, b is unmapped, c is 7), and the closing 0xFFFF.
def cmap4() -> List<&2, U32>:
  [0, 0, 0, 1, 0, 3, 0, 1, 0, 0, 0, 12,
    0, 4, 0, 46, 0, 0, 0, 6, 0, 4, 0, 1, 0, 2,
    0, 66, 0, 99, 255, 255,
    0, 0,
    0, 65, 0, 97, 255, 255,
    255, 192, 0, 0, 0, 1,
    0, 0, 0, 4, 0, 0,
    0, 5, 0, 0, 0, 7,
    0, 100, 0, 0, 0, 110, 0, 0, 0, 120, 0, 0, 0, 130, 0, 0,
    0, 140, 0, 0, 0, 150, 0, 0, 0, 160, 0, 0, 0, 170, 0, 0]

def map4() -> TTF.Tab:
  TTF.cmap_of(TTF.data_of(cmap4()), 58, 8, 8, 0, 58)

# LAW: a code point in a segment mapped by its delta gives its glyph (low 16 bits) and the glyph's
# advance (high 16): A is glyph 1, 110 wide (1 + 110 * 65536).
law cmap4_by_delta:
  {TTF.tab_get(map4(), 65, 0) == 7208961 : U32}

law cmap4_by_delta_last:
  {TTF.tab_get(map4(), 66, 0) == 7864322 : U32}

# LAW: a code point in a segment mapped through the glyph array: a is glyph 5, 150 wide.
law cmap4_by_array:
  {TTF.tab_get(map4(), 97, 0) == 9830405 : U32}

law cmap4_by_array_last:
  {TTF.tab_get(map4(), 99, 0) == 11141127 : U32}

# LAW: a code point the array maps to glyph 0, one between segments, and 0xFFFF are not in the map.
law cmap4_array_zero_is_unmapped:
  {TTF.tab_get(map4(), 98, 42) == 42 : U32}

law cmap4_gap_is_unmapped:
  {TTF.tab_get(map4(), 67, 42) == 42 : U32}

# LAW: a glyph id at or past the glyph count is dropped: with 4 glyphs, c (glyph 7) is unmapped.
law cmap4_glyph_past_count_is_unmapped:
  {TTF.tab_get(TTF.cmap_of(TTF.data_of(cmap4()), 58, 8, 4, 0, 58), 99, 42) == 42 : U32}

law cmap4_ffff_is_unmapped:
  {TTF.tab_get(map4(), 65535, 42) == 42 : U32}

# A cmap table with a format 4 subtable (Unicode BMP, mapping nothing) and a format 12 subtable
# (Unicode full) of one group: U+1F600..U+1F601 to glyphs 3 and 4 (of 5). The hmtx (at 52) has two
# long metrics, 500 and 600: every glyph from 1 on moves the pen 600.
def cmap12() -> List<&2, U32>:
  [0, 0, 0, 2, 0, 3, 0, 1, 0, 0, 0, 20, 0, 3, 0, 10, 0, 0, 0, 24,
    0, 4, 0, 0,
    0, 12, 0, 0, 0, 0, 0, 28, 0, 0, 0, 0, 0, 0, 0, 1,
    0, 1, 246, 0, 0, 1, 246, 1, 0, 0, 0, 3,
    1, 244, 0, 0, 2, 88, 0, 0]

def map12() -> TTF.Tab:
  TTF.cmap_of(TTF.data_of(cmap12()), 52, 2, 5, 0, 52)

# LAW: format 12 is preferred to format 4, and maps code points past the first plane; a glyph past
# the long metrics moves the pen as the last one: U+1F601 is glyph 4, 600 wide.
law cmap12_past_the_first_plane:
  {TTF.tab_get(map12(), 128513, 0) == 39321604 : U32}

law cmap12_first_of_group:
  {TTF.tab_get(map12(), 128512, 0) == 39321603 : U32}

law cmap12_outside_group:
  {TTF.tab_get(map12(), 128514, 9) == 9 : U32}

# ---------- A whole font ----------

# A complete font of 480 bytes (480 with short loca, 496 with long), written by hand-made tables: cmap,
# glyf, head, hhea, hmtx, loca, maxp and an empty name table (its record at 124). 8 glyphs:
#   0 a box; 1 empty (a space); 2 a triangle (0,0) on, (10,20) a control point, (20,0) on;
#   3 glyph 2 moved by (100, -5) (word offsets); 4 glyph 2 scaled by 0.5 and moved by (4, 0);
#   5 glyph 2 turned a quarter by a 2 by 2 matrix; 6 glyph 3 moved by (0, 10) (a nested composite);
#   7 glyph 2 placed by matching points (placed at 0, 0, a limit of the reader).
# Advances: 500, 250, 600 (three long metrics); glyphs 3 to 7 move the pen 600 as the last one.
# cmap (format 4): space is 1, A..F are 2..7, G is 9 (past the glyph count, so unmapped).
def tiny_short() -> List<&2, U32>:
  [0, 1, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 99, 109, 97, 112, 0, 0, 0, 0, 0, 0, 0, 140, 0, 0, 0, 60,
    103, 108, 121, 102, 0, 0, 0, 0, 0, 0, 0, 200, 0, 0, 0, 136, 104, 101, 97, 100, 0, 0, 0, 0, 0,
    0, 1, 80, 0, 0, 0, 54, 104, 104, 101, 97, 0, 0, 0, 0, 0, 0, 1, 136, 0, 0, 0, 36, 104, 109, 116,
    120, 0, 0, 0, 0, 0, 0, 1, 172, 0, 0, 0, 22, 108, 111, 99, 97, 0, 0, 0, 0, 0, 0, 1, 196, 0, 0,
    0, 18, 109, 97, 120, 112, 0, 0, 0, 0, 0, 0, 1, 216, 0, 0, 0, 6, 110, 97, 109, 101, 0, 0, 0, 0,
    0, 0, 1, 224, 0, 0, 0, 0, 0, 0, 0, 1, 0, 3, 0, 1, 0, 0, 0, 12, 0, 4, 0, 48, 0, 0, 0, 8, 0, 0,
    0, 0, 0, 0, 0, 32, 0, 70, 0, 71, 255, 255, 0, 0, 0, 32, 0, 65, 0, 71, 255, 255, 255, 225, 255,
    193, 255, 194, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 50, 0, 70, 0, 3, 0, 0, 49,
    53, 51, 21, 50, 70, 70, 0, 0, 1, 0, 0, 0, 0, 0, 20, 0, 20, 0, 2, 0, 0, 49, 54, 23, 10, 10, 20,
    20, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 2, 0, 100, 255, 251, 255, 255, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 10, 0, 2, 4, 0, 32, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 130, 0, 2, 0, 0, 0, 0,
    64, 0, 192, 0, 0, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 3, 0, 10, 255, 255, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 2, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 95, 15, 60, 245, 0, 0, 3,
    232, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 2,
    0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 3, 32, 255, 56, 0, 0, 2, 88, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 1, 244, 0, 0, 0, 250, 0, 0, 2, 88, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 11, 0, 11, 0, 22, 0, 31, 0, 40, 0, 52, 0, 60, 0, 68, 0, 0, 0, 0, 80,
    0, 0, 8, 0, 0]

def tiny_long() -> List<&2, U32>:
  [0, 1, 0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 99, 109, 97, 112, 0, 0, 0, 0, 0, 0, 0, 140, 0, 0, 0, 60,
    103, 108, 121, 102, 0, 0, 0, 0, 0, 0, 0, 200, 0, 0, 0, 136, 104, 101, 97, 100, 0, 0, 0, 0, 0,
    0, 1, 80, 0, 0, 0, 54, 104, 104, 101, 97, 0, 0, 0, 0, 0, 0, 1, 136, 0, 0, 0, 36, 104, 109, 116,
    120, 0, 0, 0, 0, 0, 0, 1, 172, 0, 0, 0, 22, 108, 111, 99, 97, 0, 0, 0, 0, 0, 0, 1, 196, 0, 0,
    0, 36, 109, 97, 120, 112, 0, 0, 0, 0, 0, 0, 1, 232, 0, 0, 0, 6, 110, 97, 109, 101, 0, 0, 0, 0,
    0, 0, 1, 240, 0, 0, 0, 0, 0, 0, 0, 1, 0, 3, 0, 1, 0, 0, 0, 12, 0, 4, 0, 48, 0, 0, 0, 8, 0, 0,
    0, 0, 0, 0, 0, 32, 0, 70, 0, 71, 255, 255, 0, 0, 0, 32, 0, 65, 0, 71, 255, 255, 255, 225, 255,
    193, 255, 194, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 50, 0, 70, 0, 3, 0, 0, 49,
    53, 51, 21, 50, 70, 70, 0, 0, 1, 0, 0, 0, 0, 0, 20, 0, 20, 0, 2, 0, 0, 49, 54, 23, 10, 10, 20,
    20, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 2, 0, 100, 255, 251, 255, 255, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 10, 0, 2, 4, 0, 32, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 130, 0, 2, 0, 0, 0, 0,
    64, 0, 192, 0, 0, 0, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 3, 0, 10, 255, 255, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 2, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 95, 15, 60, 245, 0, 0, 3,
    232, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 2,
    0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 3, 32, 255, 56, 0, 0, 2, 88, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 1, 244, 0, 0, 0, 250, 0, 0, 2, 88, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 22, 0, 0, 0, 22, 0, 0, 0, 44, 0, 0, 0, 62, 0, 0, 0, 80,
    0, 0, 0, 104, 0, 0, 0, 120, 0, 0, 0, 136, 0, 0, 80, 0, 0, 8, 0, 0]

def none_font() -> TTF.Font:
  TTF.Font{TTF.data_of(Nil{}), 1000, 0, 0, 0, 0, 1, False{}, 0, 0, 0, 0, TTF.TNone{}, 0}

def the(m: Maybe<&2, TTF.Font>) -> TTF.Font:
  match m:
    case Some{f}:
      f
    case None{}:
      none_font()

def tiny() -> TTF.Font:
  the(TTF.load(tiny_short()))

def tiny_l() -> TTF.Font:
  the(TTF.load(tiny_long()))

def is_none(m: Maybe<&2, TTF.Font>) -> Bool:
  match m:
    case None{}:
      True{}
    case Some{f}:
      False{}

# The list with the 4 bytes after its first n replaced.
def set4(n: Nat, xs: List<&2, U32>, +a: U32, +b: U32, +c: U32, +d: U32) -> List<&2, U32>:
  match n xs:
    case 0n Con{_, Con{_, Con{_, Con{_, rest}}}}:
      a <> b <> c <> d <> rest
    case 1n+k Con{x, rest}:
      x <> set4(k, rest, a, b, c, d)
    case _ xs:
      xs

def take(n: Nat, xs: List<&2, U32>) -> List<&2, U32>:
  match n xs:
    case 1n+k Con{x, rest}:
      x <> take(k, rest)
    case _ _:
      Nil{}

# ---------- load refusing ----------

# LAW: no bytes, one byte, and a header with no tables are not fonts.
law load_refuses_empty:
  {is_none(TTF.load(Nil{})) == True{} : Bool}

law load_refuses_one_byte:
  {is_none(TTF.load([0])) == True{} : Bool}

law load_refuses_no_tables:
  {is_none(TTF.load([0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])) == True{} : Bool}

# LAW: the tiny font loads; with another magic ('OTTO', a CFF font) it does not.
law load_accepts_tiny:
  {is_none(TTF.load(tiny_short())) == False{} : Bool}

law load_refuses_wrong_magic:
  {is_none(TTF.load(set4(0n, tiny_short(), 79, 84, 84, 79))) == True{} : Bool}

# LAW: a file cut short, so its last table no longer lies inside it, is refused.
law load_refuses_table_past_end:
  {is_none(TTF.load(take(470n, tiny_short()))) == True{} : Bool}

# LAW: a font with an fvar table (a variable font) is refused: the name record renamed 'fvar'.
law load_refuses_fvar:
  {is_none(TTF.load(set4(124n, tiny_short(), 102, 118, 97, 114))) == True{} : Bool}

# ---------- Questions on the tiny font ----------

law tiny_metrics:
  {(TTF.units_per_em(tiny()), TTF.ascent(tiny()), TTF.descent(tiny()), TTF.glyph_count(tiny())) == (1000, 800, 200, 8) : U32 & U32 & U32 & U32}

# LAW: lookup gives the glyph and its advance in one word; glyph_id and char_advance its halves.
law tiny_lookup:
  {TTF.lookup(tiny(), 65) == 39321602 : U32}

law tiny_glyph_id:
  {TTF.glyph_id(tiny(), 70) == 7 : U32}

law tiny_char_advance_space:
  {TTF.char_advance(tiny(), 32) == 250 : U32}

# LAW: has says whether a code point has a glyph of its own: A yes; G (mapped past the glyph count),
# TAB and a code point past Unicode no.
law tiny_has:
  {(TTF.has(tiny(), 65), TTF.has(tiny(), 71), TTF.has(tiny(), 9), TTF.has(tiny(), 1114112)) == (True{}, False{}, False{}, False{}) : Bool & Bool & Bool & Bool}

# LAW: a code point the font lacks gives glyph 0 and glyph 0's advance.
law tiny_missing:
  {TTF.lookup(tiny(), 9) == 32768000 : U32}

# LAW: glyphs past the long metrics move the pen as the last one.
law tiny_advance_past_metrics:
  {(TTF.advance(tiny(), 2), TTF.advance(tiny(), 6)) == (600, 600) : U32 & U32}

# LAW: a simple glyph: a curve through the control point, then a line back.
law tiny_simple:
  {TTF.outline(tiny(), 2) == [[TTF.Quad{0, 0, 10, 20, 20, 0}, TTF.Line{20, 0, 0, 0}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: long loca reads the same glyphs as short loca.
law long_loca_same_as_short:
  {TTF.outline(tiny_l(), 6) == TTF.outline(tiny(), 6) : List<&2, List<&2, TTF.Curve>>}

law long_loca_simple:
  {TTF.outline(tiny_l(), 2) == [[TTF.Quad{0, 0, 10, 20, 20, 0}, TTF.Line{20, 0, 0, 0}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: a part moved by word offsets (-5 is 4294967291).
law composite_offset:
  {TTF.outline(tiny(), 3) == [[TTF.Quad{100, 4294967291, 110, 15, 120, 4294967291}, TTF.Line{120, 4294967291, 100, 4294967291}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: a part scaled by 0.5 (one scale, flag bit 3), rounded as floor((m.p + 8192) / 16384).
law composite_scaled:
  {TTF.outline(tiny(), 4) == [[TTF.Quad{4, 0, 9, 10, 14, 0}, TTF.Line{14, 0, 4, 0}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: a part turned by a 2 by 2 matrix (flag bit 7): (x, y) goes to (-y, x).
law composite_two_by_two:
  {TTF.outline(tiny(), 5) == [[TTF.Quad{0, 0, 4294967276, 10, 0, 20}, TTF.Line{0, 20, 0, 0}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: a composite of a composite: both moves add up.
law composite_nested:
  {TTF.outline(tiny(), 6) == [[TTF.Quad{100, 5, 110, 25, 120, 5}, TTF.Line{120, 5, 100, 5}]] : List<&2, List<&2, TTF.Curve>>}

# LAW: a part placed by matching points goes at 0, 0 (a limit, stated in TTF.bend).
law composite_point_matched_at_origin:
  {TTF.outline(tiny(), 7) == TTF.outline(tiny(), 2) : List<&2, List<&2, TTF.Curve>>}

# LAW: an empty glyph and a glyph id past the glyph count have no outline and an empty box.
law empty_glyph:
  {TTF.outline(tiny(), 1) == [] : List<&2, List<&2, TTF.Curve>>}

law glyph_past_count_is_empty:
  {(TTF.outline(tiny(), 8), TTF.bbox(tiny(), 4000000000)) == ([], TTF.Box{0, 0, 0, 0}) : List<&2, List<&2, TTF.Curve>> & TTF.Box}

# LAW: a glyph's box is read from its header, signed.
law bbox_is_read:
  {TTF.bbox(tiny(), 2) == TTF.Box{0, 0, 20, 20} : TTF.Box}

# ---------- Pieces ----------

# LAW: a repeated flag (bit 3, then a count) stands for that many more points: 1 + 8 (on the curve,
# repeated) twice more, then 1.
law flags_repeat:
  {TTF.flags.go(4n, True{}, TTF.data_of([9, 2, 1]), 0, 0, 0, Nil{}) == [1, 9, 9, 9] : List<&2, U32>}

# LAW: where the flags end, a repeat counted once.
law flags_stop_after_repeat:
  {TTF.flags.stop(4n, True{}, TTF.data_of([9, 2, 1]), 0, 0) == 3 : U32}

# LAW: a simple glyph that claims more points than it has bytes draws nothing: 1 contour ending at
# point 999 in a glyph of 14 bytes.
law points_bounded_by_bytes:
  {TTF.simple(TTF.data_of([0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 3, 231, 0, 0]), 0, 14, 1) == [] : List<&2, List<&2, TTF.Pt>>}

# LAW: a contour of control points only starts halfway between its last and first, and two control
# points in a row have an on-curve point implied halfway between them.
law all_control_points:
  {TTF.contour([TTF.Pt{0, 0, False{}}, TTF.Pt{4, 4, False{}}]) == [TTF.Quad{2, 2, 0, 0, 2, 2}, TTF.Quad{2, 2, 4, 4, 2, 2}] : List<&2, TTF.Curve>}

# LAW: a contour whose first point is a control point starts at its last point when that one is on
# the curve.
law starts_at_last_on_curve:
  {TTF.contour([TTF.Pt{0, 10, False{}}, TTF.Pt{10, 10, True{}}, TTF.Pt{0, 0, True{}}]) == [TTF.Quad{0, 0, 0, 10, 10, 10}, TTF.Line{10, 10, 0, 0}] : List<&2, TTF.Curve>}
