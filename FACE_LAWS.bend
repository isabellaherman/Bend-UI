# Laws of FACE.bend: measures, the rules for characters a font lacks, and where a run puts its
# glyphs, computed on the law font (FACE.law_fonts: printable ASCII a 600-unit box, space 250,
# U+2009 100, U+200D mapped, U+FFFD 700, é 600, U+0301 a mark; the box 500; upem 1000) and on a font with no U+FFFD.
import Base
import ./TTF.bend as TTF
import ./GLYPH.bend as Glyph
import ./MASK.bend as Mask
import ./PAINT.bend as Paint
import ./FACE.bend as Face

def F() -> Face.Fonts:
  Face.law_fonts()

def R() -> Face.Face:
  Face.regular()

# The sum of the advances of some code points.
def adv_sum(cs: List<&2, U32>, +fs: Face.Fonts, +px: U32, +n: U32) -> U32:
  match cs:
    case Nil{}:
      n
    case Con{+c, rest}:
      adv_sum(rest, fs, px, (n + Face.advance(fs, Face.regular(), px, c) : U32))

# A font with no U+FFFD (TTF_LAWS.bend's 480-byte font: A..F, the space; the box moves 500 units).
def no_fffd() -> List<&2, U32>:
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

# A string from code points.
def str(cs: List<&2, U32>) -> String:
  match cs:
    case Nil{}:
      SNil{}
    case Con{c, rest}:
      SCon{Chr{c}, str(rest)}

def G() -> Face.Fonts:
  Face.law_fonts.of(TTF.load(no_fffd()))

# ---------- Faces ----------

# LAW: a weight picks Regular up to 449, Medium to 549, SemiBold above; every italic is the italic;
# mono is mono.
law faces_by_weight:
  {(Face.index(Face.sans{449}), Face.index(Face.sans{450}), Face.index(Face.sans{600}), Face.index(Face.italic{700}), Face.index(Face.mono{})) == (0, 1, 2, 3, 4) : U32 & U32 & U32 & U32 & U32}

# ---------- Measures ----------

# LAW: an advance is units * px * 64 / units per em, rounded half up: 600 units at 13 px is 499.2,
# 499; at 7 px it is 268.8, 269.
law advance_rounds_down:
  {Face.advance(F(), R(), 13, 65) == 499 : U32}

law advance_rounds_up:
  {Face.advance(F(), R(), 7, 65) == 269 : U32}

# LAW: a width is the sum of the advances.
law width_sums:
  {Face.width64(F(), R(), 13, "Save") == 1996 : U32}

# LAW: ascent and descent are the font's, rounded each: 800 and 200 units at 13 px are 10.4 and 2.6.
def ascent_descent.at(+fs: Face.Fonts) -> U32 & U32:
  (Face.ascent(fs, R(), 13), Face.descent(fs, R(), 13))

law ascent_descent:
  {ascent_descent.at(F()) == (10, 3) : U32 & U32}

law line_px_rounds:
  {(Face.line_px(13, 150), Face.line_px(13, 140)) == (20, 18) : U32 & U32}

# ---------- Characters the font lacks ----------

# LAW: has says whether the face maps a code point: A yes, è no, ZWJ yes (the law font maps it).
def has_maps.at(+fs: Face.Fonts) -> Bool & Bool & Bool:
  (Face.has(fs, R(), 65), Face.has(fs, R(), 232), Face.has(fs, R(), 8205))

law has_maps:
  {has_maps.at(F()) == (True{}, False{}, True{}) : Bool & Bool & Bool}

# LAW: LF, CR, the soft hyphen, U+200B, ZWNJ, ZWJ (even mapped), the word joiner, the variation
# selectors, the line and paragraph separators and the BOM take no room.
law no_room:
  {adv_sum([10, 13, 173, 8203, 8204, 8205, 8288, 65024, 65039, 8232, 8233, 65279], F(), 13, 0) == 0 : U32}

# LAW: TAB takes a space's room (250 units at 13 px: 208).
law tab_is_a_space:
  {Face.advance(F(), R(), 13, 9) == 208 : U32}

# LAW: a space character the font lacks (NO-BREAK SPACE, EM SPACE) takes a space's room; one it has
# (THIN SPACE, 100 units) its own.
def spaces.at(+fs: Face.Fonts) -> U32 & U32 & U32:
  (Face.advance(fs, R(), 13, 160), Face.advance(fs, R(), 13, 8195), Face.advance(fs, R(), 13, 8201))

law spaces:
  {spaces.at(F()) == (208, 208, 83) : U32 & U32 & U32}

# LAW: any other code point the font lacks (è, a CJK character, an emoji) is drawn as U+FFFD and
# moves the pen as it does (700 units: 582).
def replacement_fffd.at(+fs: Face.Fonts) -> U32 & U32 & U32:
  (Face.advance(fs, R(), 13, 232), Face.advance(fs, R(), 13, 20013), Face.advance(fs, R(), 13, 128512))

law replacement_fffd:
  {replacement_fffd.at(F()) == (582, 582, 582) : U32 & U32 & U32}

# LAW: with no U+FFFD in the font, the box (glyph 0, 500 units: 416) is drawn instead.
law replacement_box:
  {(Face.advance(G(), R(), 13, 233), Face.pens(G(), R(), 13, 0, str([233]))) == (416, [Face.Pen{0, 0, 0}]) : U32 & List<&2, Face.Pen>}

# ---------- Pens ----------

# LAW: a run's glyphs sit where the advances before them put the pen: from 40/64 px, A (whole pixel
# 0, quarter 2), the TAB moves the pen and draws nothing, B (747/64: pixel 11, quarter 2), è drawn as
# U+FFFD (1246/64: pixel 19, quarter 1).
law pens_of_a_run:
  {Face.pens(F(), R(), 13, 40, str([65, 9, 66, 232])) == [Face.Pen{0, 2, 2}, Face.Pen{11, 2, 2}, Face.Pen{19, 1, 3}] : List<&2, Face.Pen>}

# LAW: a pen left of 0 is placed at the whole pixel left of it (-10/64 px: pixel -1, quarter 3).
law pens_left_of_zero:
  {Face.pens(F(), R(), 13, 4294967286, "A") == [Face.Pen{4294967295, 3, 2}] : List<&2, Face.Pen>}

# LAW: a space the font has is a glyph like any other (its mask is empty, so the run places nothing
# for it): A at 0, the space at 499/64 (pixel 7, quarter 3), B at 707/64 (pixel 11, quarter 0).
law pens_with_space:
  {Face.pens(F(), R(), 13, 0, "A B") == [Face.Pen{0, 0, 2}, Face.Pen{7, 3, 1}, Face.Pen{11, 0, 2}] : List<&2, Face.Pen>}

# ---------- Runs ----------

# LAW: dark text gets the lift for light backgrounds, light text none.
law lift_by_color:
  {(Face.mode(1842969), Face.mode(16777215)) == (Glyph.lift_dark_text(), Glyph.lift_light_text()) : U32 & U32}

def D() -> Face.Fonts:
  Face.on_dark(Face.law_fonts())

def white_a() -> Glyph.Cache & List<&2, Paint.Item>:
  Face.run(D(), Face.cache0(), R(), 13, 16777215, 255, 0, 20, "A ", Nil{})

def cache_of(r: Glyph.Cache & List<&2, Paint.Item>) -> U32:
  (c, items) = r
  Glyph.size(c)

def items_of(r: Glyph.Cache & List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  (c, items) = r
  items

# LAW: a run is one Glyphs item: white "A " at 13 px on a dark ground is the 2.6 px box placed at
# (0, 20) (the space draws nothing), not lifted; its mask is one strip, its box 16 wide.
law run_is_one_item:
  {items_of(white_a()) == [Paint.Glyphs{16777215, 255, [Paint.Placed{0, 20, Mask.Mask{0, 4294967293, 16, 3, [Mask.Strip{0, 4294967293, 3, [Mask.Row{5937047, 0, 0, 0}, Mask.Row{9961471, 0, 0, 0}, Mask.Row{9961471, 0, 0, 0}]}]}}]}] : List<&2, Paint.Item>}

law run_fills_the_cache:
  {cache_of(white_a()) == 2 : U32}

# ---------- Control characters ----------

# LAW: NUL, BEL, ESC, DEL and the C1 controls take no room (Inter maps NUL to an empty glyph with room).
law controls_no_room:
  {adv_sum([0, 7, 27, 127, 128, 133, 159], F(), 13, 0) == 0 : U32}

# ---------- The ground ----------

# LAW: fonts are on a light ground unless marked: on light, masks get the lift for dark text; on dark,
# none; marking back gives light again.
def ground_lift.at(+fs: Face.Fonts, +ds: Face.Fonts) -> U32 & U32 & U32:
  (Face.ground_mode(fs), Face.ground_mode(ds), Face.ground_mode(Face.on_light(ds)))

law ground_lift:
  {ground_lift.at(F(), D()) == (Glyph.lift_dark_text(), Glyph.lift_light_text(), Glyph.lift_dark_text()) : U32 & U32 & U32}

# ---------- Sequences ----------

# LAW: a thumbs up with a skin tone is one replacement (700 units: 582), one glyph drawn.
def emoji_skin_tone.at(+fs: Face.Fonts) -> U32 & List<&2, Face.Pen>:
  (Face.width64(fs, R(), 13, str([128077, 127997])), Face.pens(fs, R(), 13, 0, str([128077, 127997])))

law emoji_skin_tone:
  {emoji_skin_tone.at(F()) == (582, [Face.Pen{0, 0, 3}]) : U32 & List<&2, Face.Pen>}

# LAW: a family joined by ZWJs is one replacement.
def emoji_zwj_family.at(+fs: Face.Fonts) -> U32 & List<&2, Face.Pen>:
  (Face.width64(fs, R(), 13, str([128104, 8205, 128105, 8205, 128103])), Face.pens(fs, R(), 13, 0, str([128104, 8205, 128105, 8205, 128103])))

law emoji_zwj_family:
  {emoji_zwj_family.at(F()) == (582, [Face.Pen{0, 0, 3}]) : U32 & List<&2, Face.Pen>}

# LAW: a flag (two regional indicators) is one replacement.
def emoji_flag.at(+fs: Face.Fonts) -> U32 & List<&2, Face.Pen>:
  (Face.width64(fs, R(), 13, str([127463, 127479])), Face.pens(fs, R(), 13, 0, str([127463, 127479])))

law emoji_flag:
  {emoji_flag.at(F()) == (582, [Face.Pen{0, 0, 3}]) : U32 & List<&2, Face.Pen>}

# LAW: a keycap "1" + U+FE0F + U+20E3 is the "1" alone.
def emoji_keycap.at(+fs: Face.Fonts) -> U32 & List<&2, Face.Pen>:
  (Face.width64(fs, R(), 13, str([49, 65039, 8419])), Face.pens(fs, R(), 13, 0, str([49, 65039, 8419])))

law emoji_keycap:
  {emoji_keycap.at(F()) == (499, [Face.Pen{0, 0, 2}]) : U32 & List<&2, Face.Pen>}

# LAW: what joins: a skin tone after a replacement, not after a letter; a replacement after a ZWJ; a
# regional indicator after one; the keycap and a combining mark after anything.
def joins_rules.at(+fs: Face.Fonts) -> Bool & Bool & Bool & Bool & Bool & Bool & Bool:
  (Face.joins(fs, R(), 128077, 127997), Face.joins(fs, R(), 65, 127997), Face.joins(fs, R(), 8205, 128105), Face.joins(fs, R(), 127463, 127479), Face.joins(fs, R(), 49, 8419), Face.joins(fs, R(), 101, 769), Face.joins(fs, R(), 65, 66))

law joins_rules:
  {joins_rules.at(F()) == (True{}, False{}, True{}, True{}, True{}, True{}, False{}) : Bool & Bool & Bool & Bool & Bool & Bool & Bool}

# ---------- Composition ----------

# LAW: e + U+0301 measures and draws as é.
law composed_e_acute:
  {(Face.width64(F(), R(), 13, str([101, 769])), Face.pens(F(), R(), 13, 0, str([101, 769]))) == (Face.width64(F(), R(), 13, str([233])), Face.pens(F(), R(), 13, 0, str([233]))) : U32 & List<&2, Face.Pen>}

# LAW: the precomposed glyph (5) at e's pen.
law composed_is_glyph_5:
  {Face.pens(F(), R(), 13, 0, str([101, 769])) == [Face.Pen{0, 0, 5}] : List<&2, Face.Pen>}

# LAW: a + U+0301 has no precomposed glyph in this font (á is missing): the mark's own glyph is drawn
# centered over the a (its pen at 208/64 px: pixel 3, quarter 1) and takes no room.
def mark_centered.at(+fs: Face.Fonts) -> U32 & List<&2, Face.Pen>:
  (Face.width64(fs, R(), 13, str([97, 769])), Face.pens(fs, R(), 13, 0, str([97, 769])))

law mark_centered:
  {mark_centered.at(F()) == (499, [Face.Pen{0, 0, 2}, Face.Pen{3, 1, 6}]) : U32 & List<&2, Face.Pen>}

# LAW: the composition table: e + acute is é, c + cedilla is ç, a + tilde is ã, q + acute nothing.
law compose_table:
  {(Face.compose(101, 769), Face.compose(99, 807), Face.compose(97, 771), Face.compose(113, 769)) == (233, 231, 227, 0) : U32 & U32 & U32 & U32}

# ---------- Warming ----------

def is_some(m: Maybe<&2, Mask.Mask>) -> Bool:
  match m:
    case Some{v}:
      True{}
    case None{}:
      False{}

# LAW: warming a run that starts at 40/64 px makes the mask of quarter 2, the one the run will use.
law warm_at_quarter:
  {is_some(Glyph.find(Face.warm_at(D(), Face.cache0(), R(), 13, 0, 40, "A"), Glyph.key(2, 2, 13, 0, Glyph.lift_light_text()))) == True{} : Bool}

# LAW: a size past the cache's limits (300 px) is neither made nor kept by warm.
law warm_past_limits:
  {Glyph.size(Face.warm(D(), Face.cache0(), R(), 300, 0, "A")) == 0 : U32}

# ---------- The fallback face ----------

# The checker cannot read the real fonts, so these laws use a pair of law fonts where the run's face
# lacks what the mono face has: the face is the font with no U+FFFD (A..F, the space, a 500-unit box),
# the mono font the law font (all printable ASCII, 600 units). In the real fonts the same rule draws
# ▾ (U+25BE) and ⋯ (U+22EF), which Inter lacks, from JetBrains Mono.
def two() -> Face.Fonts:
  Maybe.default(&2, Face.Fonts, Face.fonts(no_fffd(), no_fffd(), no_fffd(), no_fffd(), Face.law_font()), Face.law_fonts())

def one() -> Face.Fonts:
  Maybe.default(&2, Face.Fonts, Face.fonts(no_fffd(), no_fffd(), no_fffd(), no_fffd(), no_fffd()), Face.law_fonts())

# LAW: a character the face lacks and the mono face has is measured with the mono glyph's advance at
# the run's size (G: 600 units of 1000 at 13 px, 499/64 px, as in the mono font), not the face's box
# (416/64).
law a_missing_character_measures_as_the_mono_glyph:
  {(Face.advance(two(), R(), 13, 71), Face.advance(F(), R(), 13, 71), Face.advance(one(), R(), 13, 71)) == (499, 499, 416) : U32 & (U32 & U32)}

# LAW: it is drawn with the mono glyph (gid 2 with the mono bit, 65536 + 2), where the face's own A
# moved the pen; a mark after it follows its base's font (U+0301 from the mono font, glyph 6).
law a_missing_character_draws_the_mono_glyph:
  {(Face.pens(two(), R(), 13, 0, "AG"), Face.pens(two(), R(), 13, 0, str([71, 769]))) == ([Face.Pen{0, 0, 2}, Face.Pen{7, 3, 65538}], [Face.Pen{0, 0, 65538}, Face.Pen{3, 1, 65542}]) : List<&2, Face.Pen> & List<&2, Face.Pen>}

# LAW: a character neither font has is the face's box, as before (500 units: 416/64 px, glyph 0).
law a_character_in_neither_font_is_the_box:
  {(Face.advance(two(), R(), 13, 9662), Face.pens(two(), R(), 13, 0, str([9662]))) == (416, [Face.Pen{0, 0, 0}]) : U32 & List<&2, Face.Pen>}

# LAW: text the face covers measures the same with or without a fallback.
law covered_text_is_unchanged_by_the_fallback:
  {Face.width64(two(), R(), 13, "ABC") == Face.width64(one(), R(), 13, "ABC") : U32}
