# Face: what the native side draws text with, the fonts of TOKENS.bend (Inter at 400, 500 and 600,
# Inter Italic, JetBrains Mono) read by TTF.bend and rasterized by GLYPH.bend. A layout asks how far
# each character moves the pen, how tall a line is and where its baseline sits, all in whole numbers
# so a law can compute a layout; the painter gets one `Glyphs` item (PAINT.bend) per run of text.
#
# The fonts: `read(dir)` reads the five files of BU/fonts/ from the directory the app installed them
# in (Inter-Regular.ttf, Inter-Medium.ttf, Inter-SemiBold.ttf, Inter-Italic.ttf,
# JetBrainsMono-Regular.ttf); `fonts(...)` makes them from bytes. `Fonts` is Data: one loaded set is
# shared by everything that measures or paints, with no copy.
#
# Faces: `sans{weight}` is Inter: weight up to 449 Regular, 450..549 Medium, 550 and up SemiBold.
# `italic{weight}` is Inter Italic, the only italic shipped: every weight draws it (bold italic falls
# back to italic at 400: the emphasis shows, the extra weight does not). `mono{}` is JetBrains Mono.
#
# Units:
# - `px` is the text size in pixels (TOKENS.bend's text_md is 13).
# - An advance is in 1/64 of a pixel: units * px * 64 / units_per_em, rounded half up (one TTF trie
#   walk per character). A layout sums advances and divides by 64 once, where it places a box.
# - `ascent` and `descent` are whole pixels from the font's own hhea measures, units * px / upem
#   rounded half up each. They need not add up to px: Inter's ascent and descent are 1.21 em (13 px
#   text: ascent 13, descent 3), JetBrains Mono's 1.32 em.
# - A run's `x64` is in 1/64 of a pixel, `baseline_y` a pixel row, both read as signed. A glyph is
#   placed at the whole pixel at or left of its pen, its mask made for the quarter pixel the pen is in
#   ((x64 / 16) % 4).
#
# Characters the font has no glyph for, decided here so every caller agrees:
# - These take no room and draw nothing, whatever the font says: the control characters but TAB (C0
#   U+0000..U+001F with LF and CR, DEL, C1 U+0080..U+009F: Inter maps NUL to an empty glyph with 7.6
#   px of room), ZERO WIDTH SPACE U+200B, ZWNJ U+200C, ZWJ U+200D, WORD JOINER U+2060, the variation
#   selectors U+FE00..U+FE0F, LINE and PARAGRAPH SEPARATOR U+2028/2029, the BOM U+FEFF and SOFT HYPHEN
#   U+00AD.
# - TAB takes the room of a space and draws nothing (the text layer widens it as it likes).
# - NO-BREAK SPACE U+00A0, the spaces U+2000..U+200A, U+202F, U+205F and IDEOGRAPHIC SPACE U+3000: the
#   font's own glyph when it has one, else the room of a space, drawing nothing.
# - Any other code point the face has no glyph for falls back to JetBrains Mono (the mono font) when
#   that one has it (arrows, ▾, ⋯, ✓, box drawing...): measured with the mono glyph's advance at the
#   run's size and drawn with its glyph on the run's baseline (`advance`, `width64`, `pens`, `run` and
#   `warm_at` all make the same choice, so what is measured is what is drawn). A pen from the mono font
#   has bit 16 set in its gid (`mono_bit`). A mark or precomposed letter joined to such a character is
#   taken from the mono font too (a cluster follows its base's font).
# - A code point neither font has (an emoji, CJK, a rare symbol) draws the run face's replacement: its
#   U+FFFD (JetBrains Mono has one) or else its box (glyph 0, Inter), with that glyph's advance; an
#   emoji sequence (joined by ZWJs, skin tones, flags, keycaps) is still one replacement. Nothing
#   counts how often this happens. `joins` reads "draws the replacement" over both fonts.
# `has` says whether the face maps a code point to a glyph of its own, for a text layer that wants to
# choose otherwise.
#
# Characters that join the one before them (`joins(fonts, face, prev, c)`) take no room:
# - after a character that draws the replacement, a skin tone modifier (U+1F3FB..U+1F3FF) draws
#   nothing; after a ZWJ, a character that would draw the replacement draws nothing; after a regional
#   indicator (U+1F1E6..U+1F1FF), a regional indicator draws nothing; U+20E3 (the keycap) draws
#   nothing. So "👍🏽", "👨‍👩‍👧" and "🇧🇷" are one replacement each and "1️⃣" is the "1".
# - a combining mark (U+0300..U+036F) after a character: when the base and the mark compose into one
#   letter the font has (Unicode's composition, `compose`, for the marks U+0300..0304, 0306..0308,
#   030A..030C, 0327, 0328 over Latin letters: e + U+0301 is é), that letter is drawn in the base's
#   place (moving the pen as the base does); else the mark's own glyph is drawn centered over the base
#   (its ink's middle at the middle of the base's advance), or nothing when the font lacks the mark.
# `width64`, `pens` and `run` follow these rules. `advance` measures one character alone: a text layer
# that sums `advance` character by character must count 0 for a character when `joins` says it
# joins the one before it.
#
# The ground: `Fonts` carry whether their text sits on a light ground (as `read` and `fonts` give
# them) or a dark one (`on_dark(fonts)`); `run` and `warm` lift masks by it (GLYPH.bend), whatever the
# text's color. A dark screen or a dark block lays out its text with `on_dark(fonts)`.
#
# Limits now:
# - Emoji are not drawn (no color font is shipped): each sequence is one replacement glyph, as is
#   each CJK character.
# - No kerning: pairs like "To", "AV" or "Ty" sit a little apart. No ligatures: "fi" is two glyphs.
#   No contextual forms, no mark positioning (GPOS): a mark with no precomposed letter is centered by
#   its box, which is close for most Latin marks and wrong for marks meant to sit on one side.
# - Two flags in a row show one replacement (a regional indicator after one always joins).
# - No hinting: small text is softer than a hinted renderer's (see GLYPH.bend).
# - Only one italic (400).

import Base
import ./TTF.bend as TTF
import ./GLYPH.bend as Glyph
import ./MASK.bend as Mask
import ./PAINT.bend as Paint

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

type Face is Data:
  sans{weight: U32}
  italic{weight: U32}
  mono{}

# The faces Bend-UI uses: TOKENS.bend's weight_regular, weight_medium and weight_semibold, and the
# italic.
def regular() -> Face:
  sans{400}

def medium() -> Face:
  sans{500}

def semibold() -> Face:
  sans{600}

def italic() -> Face:
  italic{400}

# A run being read: where the pen is (1/64 px), the last character, the character drawn last (the
# base marks go over: 0 when none) with its pen and advance, whether the last pen in `acc` is that
# base's, and the pens so far (last first).
type Walk is Data:
  Walk{x64: U32, prev: U32, base: U32, bx64: U32, badv: U32, head: Bool, acc: List<&2, Pen>}

# A glyph to draw: the whole pixel of its pen (signed), the quarter pixel (0..3), the glyph id.
type Pen is Data:
  Pen{x: U32, sub: U32, gid: U32}

# ---------- Fonts ----------

# The five fonts, and the ground the text is drawn on: `dark` False (the default: a light ground) or
# True (see `on_dark`); it picks how glyph masks are lifted (GLYPH.bend).
type Fonts is Data:
  Fonts{regular: TTF.Font, medium: TTF.Font, semibold: TTF.Font, italic: TTF.Font, mono: TTF.Font, dark: Bool}

def fonts.all(a: Maybe<&2, TTF.Font>, b: Maybe<&2, TTF.Font>, c: Maybe<&2, TTF.Font>, d: Maybe<&2, TTF.Font>, e: Maybe<&2, TTF.Font>) -> Maybe<&2, Fonts>:
  match a b c d e:
    case Some{fa} Some{fb} Some{fc} Some{fd} Some{fe}:
      Some{Fonts{fa, fb, fc, fd, fe, False{}}}
    case _ _ _ _ _:
      None{}

# The five fonts from the bytes of their files (Inter Regular, Medium, SemiBold, Italic, JetBrains
# Mono), each read on its own core; None when any of them is not a usable font.
def fonts(r: List<&2, U32>, m: List<&2, U32>, s: List<&2, U32>, i: List<&2, U32>, mo: List<&2, U32>) -> Maybe<&2, Fonts>:
  a b c d e = TTF.load(r) TTF.load(m) TTF.load(s) TTF.load(i) TTF.load(mo)
  fonts.all(a, b, c, d, e)

def bytes.ok(r: Result<&1, &1, U32 & String, List<&2, U32>>) -> List<&2, U32>:
  match r:
    case Done{b}:
      b
    case Fail{e}:
      Nil{}

def bytes.of(r: File & Result<&1, &1, U32 & String, List<&2, U32>>) -> IO(List<&2, U32>):
  (file, res) = r
  do IO<List<&2, U32>>:
    File.close(file)
    IO.pure(List<&2, U32>, bytes.ok(res))

def bytes.open(r: Result<&1, &1, U32 & String, File>) -> IO(List<&2, U32>):
  match r:
    case Fail{e}:
      IO.pure(List<&2, U32>, Nil{})
    case Done{file}:
      IO.bind(File & Result<&1, &1, U32 & String, List<&2, U32>>, List<&2, U32>, File.read_bytes(file, 16777216), bytes.of)

# A file's bytes (up to 16 MB), or none when it cannot be read (no bytes is not a font).
def bytes(path: String) -> IO(List<&2, U32>):
  IO.bind(Result<&1, &1, U32 & String, File>, List<&2, U32>, File.open(path, "r"), bytes.open)

# The five fonts read from the directory `dir` (the app's own, where BU/fonts/ was installed), or
# None when a file is missing or not a usable font.
def read(+dir: String) -> IO(Maybe<&2, Fonts>):
  do IO<Maybe<&2, Fonts>>:
    r : List<&2, U32> <- bytes(dir ++ "/Inter-Regular.ttf")
    m : List<&2, U32> <- bytes(dir ++ "/Inter-Medium.ttf")
    s : List<&2, U32> <- bytes(dir ++ "/Inter-SemiBold.ttf")
    i : List<&2, U32> <- bytes(dir ++ "/Inter-Italic.ttf")
    mo : List<&2, U32> <- bytes(dir ++ "/JetBrainsMono-Regular.ttf")
    return fonts(r, m, s, i, mo)

# The face's number in the glyph cache's key: 0 Regular, 1 Medium, 2 SemiBold, 3 Italic, 4 Mono.
def index(+face: Face) -> U32:
  match face:
    case sans{+w}:
      pick((w < 450 : U32), 0, pick((w < 550 : U32), 1, 2))
    case italic{w}:
      3
    case mono{}:
      4

def font.pick(z: Bool, o: Bool, t: Bool, th: Bool, a: TTF.Font, b: TTF.Font, c: TTF.Font, d: TTF.Font, e: TTF.Font) -> TTF.Font:
  match z o t th:
    case True{} _ _ _:
      a
    case False{} True{} _ _:
      b
    case False{} False{} True{} _:
      c
    case False{} False{} False{} True{}:
      d
    case False{} False{} False{} False{}:
      e

def font.at(+i: U32, +fs: Fonts) -> TTF.Font:
  Fonts{a, b, c, d, e, _} = fs
  font.pick(U32.is_eq(i, 0), U32.is_eq(i, 1), U32.is_eq(i, 2), U32.is_eq(i, 3), a, b, c, d, e)

# The font a face draws with.
def font(+fs: Fonts, +face: Face) -> TTF.Font:
  font.at(index(face), fs)

# The same fonts marked for text on a dark ground (a dark theme's screen, a dark block): their runs'
# masks are not lifted. `on_light` marks them back (the fonts `read` and `fonts` give are on light).
def on_dark(+fs: Fonts) -> Fonts:
  Fonts{a, b, c, d, e, _} = fs
  Fonts{a, b, c, d, e, True{}}

def on_light(+fs: Fonts) -> Fonts:
  Fonts{a, b, c, d, e, _} = fs
  Fonts{a, b, c, d, e, False{}}

def ground.at(dark: Bool) -> U32:
  match dark:
    case True{}:
      Glyph.lift_light_text()
    case False{}:
      Glyph.lift_dark_text()

# The lift a run's masks get, from the ground the fonts are marked for: on light, the lift for dark
# text (alpha^0.8); on dark, none.
def ground_mode(+fs: Fonts) -> U32:
  Fonts{_, _, _, _, _, dark} = fs
  ground.at(dark)

# ---------- What a character is drawn as ----------

# Whether c takes no room and draws nothing (see the header): the control characters but TAB (C0
# U+0000..U+001F, DEL, C1 U+0080..U+009F), and the list of the header.
def no_room(+c: U32) -> Bool:
  ((c < 32 : U32) && U32.is_ne(c, 9)) || ((c >= 127 : U32) && (c <= 159 : U32)) || U32.is_eq(c, 173) || U32.is_eq(c, 8203) || U32.is_eq(c, 8204)
    || U32.is_eq(c, 8205) || U32.is_eq(c, 8288) || ((c >= 65024 : U32) && (c <= 65039 : U32))
    || U32.is_eq(c, 8232) || U32.is_eq(c, 8233) || U32.is_eq(c, 65279)

# Whether c is a space that takes a space's room when the font lacks it (see the header).
def spacey(+c: U32) -> Bool:
  U32.is_eq(c, 160) || ((c >= 8192 : U32) && (c <= 8202 : U32)) || U32.is_eq(c, 8239) || U32.is_eq(c, 8287)
    || U32.is_eq(c, 12288)

# What a character is drawn as, one word: the glyph id in the low 16 bits, the advance (font units) in
# bits 16..30, and bit 31 set when nothing is drawn.
def quiet(+units: U32) -> U32:
  (U32.shln((units .&. 32767 : U32), 16n) + 2147483648 : U32)

def spaced(+f: TTF.Font) -> U32:
  quiet(TTF.char_advance(f, 32))

def found(+v: U32) -> U32:
  (v .&. 2147483647 : U32)

def resolve.missing(space: Bool, +f: TTF.Font, +c: U32) -> U32:
  match space:
    case True{}:
      spaced(f)
    case False{}:
      found(TTF.lookup(f, 65533))

def resolve.found(has: Bool, +f: TTF.Font, +c: U32, +v: U32) -> U32:
  match has:
    case True{}:
      found(v)
    case False{}:
      resolve.missing(spacey(c), f, c)

def resolve.kind(none: Bool, tab: Bool, +f: TTF.Font, +c: U32) -> U32:
  match none tab:
    case True{} _:
      quiet(0)
    case False{} True{}:
      spaced(f)
    case False{} False{}:
      +v = TTF.lookup(f, c)
      resolve.found(U32.is_ne((v .&. 65535 : U32), 0), f, c, v)

# Code point c in font f, by the rules of the header.
def resolve(+f: TTF.Font, +c: U32) -> U32:
  resolve.kind(no_room(c), U32.is_eq(c, 9), f, c)

def res_glyph(+v: U32) -> U32:
  (v .&. 65535 : U32)

def res_units(+v: U32) -> U32:
  (U32.shrn(v, 16n) .&. 32767 : U32)

def res_ink(+v: U32) -> Bool:
  (v < 2147483648 : U32)

# Whether the face maps code point c to a glyph of its own (not its box).
def has(+fs: Fonts, +face: Face, +c: U32) -> Bool:
  TTF.has(font(fs, face), c)

# ---------- Sequences ----------

# Whether c is a combining mark (U+0300..U+036F).
def is_mark(+c: U32) -> Bool:
  (c >= 768 : U32) && (c <= 879 : U32)

# Whether c is a skin tone modifier (U+1F3FB..U+1F3FF).
def is_skin(+c: U32) -> Bool:
  (c >= 127995 : U32) && (c <= 127999 : U32)

# Whether c is a regional indicator (U+1F1E6..U+1F1FF, two make a flag).
def is_flag(+c: U32) -> Bool:
  (c >= 127462 : U32) && (c <= 127487 : U32)

# Whether font f draws the replacement for c (it has no glyph for it, and c is not one of the
# characters that take no room or a space's room).
def draws_replacement(+f: TTF.Font, +c: U32) -> Bool:
  Bool.not(no_room(c)) && U32.is_ne(c, 9) && Bool.not(spacey(c)) && Bool.not(TTF.has(f, c))

def joins.slow(maybe: Bool, +f: TTF.Font, +prev: U32, +c: U32) -> Bool:
  match maybe:
    case False{}:
      False{}
    case True{}:
      (is_mark(c) && U32.is_ne(prev, 0)) || U32.is_eq(c, 8419) || (is_skin(c) && draws_replacement(f, prev))
        || (U32.is_eq(prev, 8205) && draws_replacement(f, c)) || (is_flag(c) && is_flag(prev))

# Every joining character is U+0300 or above, or follows a ZWJ: the rest is answered at once.
def joins.in(+f: TTF.Font, +prev: U32, +c: U32) -> Bool:
  joins.slow(((c >= 768 : U32) || U32.is_eq(prev, 8205)), f, prev, c)



# The precomposed letters: (base * 64 + mark - 0x300) << 16 | the letter, for a Latin base (U+0041 to
# U+024F) and the marks U+0300..0304, 0306..0308, 030A..030C, 0327 and 0328, when Unicode composes them
# into one character of Latin-1, Latin Extended-A or -B or Latin Extended Additional. Data generated
# from Python's unicodedata (Unicode 14.0) by the package's compose_table.py: regenerate it with that
# script, never by hand.
def compose_table() -> List<&2, U32>:
  [272629952, 272695489, 272761026, 272826563, 272892160, 273023234, 273089062, 273154244, 273285317, 273416653, 275251460, 277290498, 281084166, 281149704, 281477386, 281805068, 283574471, 285679114, 285999374, 287776272, 289407176, 289472713, 289538250, 289611452, 289669394, 289800468, 289866006, 289931467, 290193690, 291963432, 292028696, 294067742, 297861620, 297926940, 298065440, 298189086, 298254624, 298582502, 300351778, 302121252, 302456354, 302521894, 302776862, 304553512, 306184396, 306249933, 306315470, 306381096, 306446634, 306577708, 306643248, 306708687, 306971087, 308805934, 310509876, 314646064, 315359720, 317129014, 318832953, 319553853, 321323323, 323034686, 323427904, 327156216, 327221571, 327352529, 327622212, 327942471, 329711941, 331350226, 331415763, 331481300, 331546837, 331612492, 331743566, 331809326, 331874518, 332071248, 332136913, 333971946, 335617620, 336010838, 343998804, 344399448, 344719704, 346489174, 348193114, 348258652, 348593760, 348914016, 350683486, 352788074, 353108324, 354877794, 356516057, 356581594, 356647131, 356712808, 356778346, 356909420, 357040348, 357171566, 357237104, 357302739, 359137650, 360914556, 364912256, 364977794, 365035892, 365371014, 365436548, 369565322, 369630860, 373300978, 373358813, 373424502, 373497592, 373555762, 373759630, 373817720, 377553273, 377626256, 377946491, 378274173, 406847712, 406913249, 406978786, 407044323, 407109889, 407240963, 407306791, 407372004, 407503077, 407634382, 409469189, 411508227, 415301895, 415367433, 415695115, 416022797, 417792231, 419896843, 420217103, 421994001, 423624936, 423690473, 423756010, 423829181, 423887123, 424018197, 424083735, 424149227, 424411419, 426181161, 426246425, 428285471, 432079349, 432144669, 432283169, 432406815, 432472353, 432800231, 434569507, 436338981, 436674083, 436739623, 436994591, 438771241, 440402156, 440467693, 440533230, 440598825, 440664363, 440795437, 440926447, 441188816, 443023663, 444727605, 445383152, 448863793, 449577449, 451346743, 453050682, 453771582, 455541052, 457252415, 457645633, 461373945, 461439300, 461570289, 461839941, 462160200, 463929670, 465567986, 465633523, 465699060, 465764597, 465830221, 465961295, 466027055, 466092278, 466288977, 466354642, 468189675, 469835349, 470228567, 478216533, 478617177, 478937433, 480706903, 482410843, 482476381, 482811489, 483131745, 484901215, 487005803, 487071383, 487326053, 489095523, 490733817, 490799354, 490864891, 490930537, 490996075, 491127149, 491258108, 491389295, 491454833, 491520468, 493355379, 495132285, 499129985, 499195523, 499253621, 499588743, 499654277, 499785368, 503783051, 503848589, 507518707, 507576573, 507642231, 507715321, 507773491, 507977359, 508035327, 508173977, 511771002, 511843985, 512164220, 512491902, 813702822, 813768356, 813899434, 822346206, 826343930, 830538236, 830734818, 834739720, 847257280, 847322814, 847453892, 868294190, 889200338, 889265872, 889396950, 893460044, 893649452, 893918798, 897843754, 906035710, 922747355, 922812887, 923009493, 923533785, 947920551, 947986085, 948117163, 956563935, 960561659, 964755965, 964952547, 968957449, 981475009, 981540543, 981671621, 1002511919, 1023418067, 1023483601, 1023614679, 1027677773, 1027867181, 1028136527, 1032061483, 1040253439, 1056965084, 1057030616, 1057227222, 1057751514, 1082138288, 1082203822, 1082334900, 1086332593, 1086398127, 1086529205, 1101471240, 1105665545, 1149246996, 1149312534, 1153441301, 1153506839, 1160191516, 1164385821, 1392516688, 1392582226, 1395130860, 1396710993, 1396776531, 1399325165, 1451695716, 1455890021, 1476861542, 1481055847, 1510022776, 1514217081, 1518870138, 1523064443, 1606885019, 1744838364, 1744903898, 1745034976, 1749032669, 1749098203, 1749229281, 1807752938, 1807818472, 1807949550, 1811947243, 1812012777, 1812143855, 1842086382, 2055471596, 2059665901, 2307129824, 2311324129, 2315656732, 2319851037, 2340684336, 2344878641]

def compose.go(ts: List<&2, U32>, +k: U32) -> U32:
  match ts:
    case Nil{}:
      0
    case Con{+t, rest}:
      pick(U32.is_eq(U32.shrn(t, 16n), k), (t .&. 65535 : U32), compose.go(rest, k))

# The one character base + mark composes into, or 0 when Unicode has none in the table.
def compose(+base: U32, +mark: U32) -> U32:
  pick(((base < 1024 : U32) && is_mark(mark) && (mark < 832 : U32)), compose.go(compose_table(), (base * 64 + mark - 768 : U32)), 0)

# ---------- Measures ----------

def round_div(+n: U32, +d: U32) -> U32:
  ((n + d / 2) / d : U32)

# Font units at a size in 1/64 pixel, rounded half up.
def adv64(+units: U32, +px: U32, +upem: U32) -> U32:
  round_div((units * px * 64 : U32), upem)

# ---------- The fallback face ----------
#
# A character the run's font lacks is drawn from the mono font (JetBrains Mono) when that one has it
# (`falls`): measured with the mono font's advance at the run's size and drawn with its glyph on the
# run's baseline. A character neither font has draws the run font's replacement as before. So the
# replacement ("what neither font draws") is decided over both fonts: `draws_replacement.fb`.

# Whether c is drawn from the mono font m in a run of font f.
def falls(+f: TTF.Font, +m: TTF.Font, +c: U32) -> Bool:
  draws_replacement(f, c) && TTF.has(m, c)

def draws_replacement.fb(+f: TTF.Font, +m: TTF.Font, +c: U32) -> Bool:
  draws_replacement(f, c) && Bool.not(TTF.has(m, c))

def joins.slow.fb(maybe: Bool, +f: TTF.Font, +m: TTF.Font, +prev: U32, +c: U32) -> Bool:
  match maybe:
    case False{}:
      False{}
    case True{}:
      (is_mark(c) && U32.is_ne(prev, 0)) || U32.is_eq(c, 8419) || (is_skin(c) && draws_replacement.fb(f, m, prev))
        || (U32.is_eq(prev, 8205) && draws_replacement.fb(f, m, c)) || (is_flag(c) && is_flag(prev))

def joins.fb(+f: TTF.Font, +m: TTF.Font, +prev: U32, +c: U32) -> Bool:
  joins.slow.fb(((c >= 768 : U32) || U32.is_eq(prev, 8205)), f, m, prev, c)

# Code point c resolved in a run of font f with the fallback m: m's when `fb`.
def res.fb(fb: Bool, +f: TTF.Font, +m: TTF.Font, +c: U32) -> U32:
  match fb:
    case True{}:
      found(TTF.lookup(m, c))
    case False{}:
      resolve(f, c)

# c's advance in 1/64 px at size px in a run of font f with the fallback m.
def adv.fb(+f: TTF.Font, +m: TTF.Font, +px: U32, +c: U32) -> U32:
  +fb = falls(f, m, c)
  adv64(res_units(res.fb(fb, f, m, c)), px, pick(fb, TTF.units_per_em(m), TTF.units_per_em(f)))

def mono.of(+fs: Fonts) -> TTF.Font:
  font.at(4, fs)

# Whether c, after prev (0 at the start of a text), takes no room because it belongs to prev:
# - a combining mark (U+0300..U+036F) after any character: drawn over it (see `pens`);
# - U+20E3 (the keycap) after any character, a skin tone modifier after a character that drew the
#   replacement, a character after a ZWJ that would draw the replacement itself, a regional indicator
#   after a regional indicator: drawn as nothing, so an emoji sequence shows one replacement.
# A text layer that sums `advance` one character at a time counts 0 for c when this says True;
# `width64` and `pens` do so already. (Two flags in a row show one replacement: after a regional
# indicator every regional indicator joins.)
def joins(+fs: Fonts, +face: Face, +prev: U32, +c: U32) -> Bool:
  joins.fb(font(fs, face), mono.of(fs), prev, c)

# How far code point c moves the pen in face `face` at size px, in 1/64 of a pixel.
def advance(+fs: Fonts, +face: Face, +px: U32, +c: U32) -> U32:
  adv.fb(font(fs, face), mono.of(fs), px, c)

# How far the baseline is below the top of the font's line box, in whole pixels (hhea's ascender).
def ascent(+fs: Fonts, +face: Face, +px: U32) -> U32:
  +f = font(fs, face)
  round_div((TTF.ascent(f) * px : U32), TTF.units_per_em(f))

# How far the font's line box goes below the baseline, in whole pixels (hhea's descender).
def descent(+fs: Fonts, +face: Face, +px: U32) -> U32:
  +f = font(fs, face)
  round_div((TTF.descent(f) * px : U32), TTF.units_per_em(f))

# A line's height in pixels for a size and a leading given in percent (TOKENS.bend's leading_ui 1.4
# is 140), rounded to the nearest pixel.
def line_px(+px: U32, +leading: U32) -> U32:
  round_div((px * leading : U32), 100)

# The advances of a text summed one character at a time, with no joining (kept for its callers;
# `width64` follows the joining rules).
def width64.go(s: String, +f: TTF.Font, +px: U32, +upem: U32, acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      width64.go(rest, f, px, upem, (acc + adv64(res_units(resolve(f, c)), px, upem) : U32))

# The advances of a text summed with the joining rules: a character that joins the one before it
# counts 0 (the same sum `pens` places, without making pens).
def width64.join(s: String, +f: TTF.Font, +px: U32, +upem: U32, +prev: U32, +acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      width64.join(rest, f, px, upem, c, (acc + pick(joins.in(f, prev, c), 0, adv64(res_units(resolve(f, c)), px, upem)) : U32))

# ---------- Pens ----------

# The pen's whole pixel: x64 / 64 rounded down, x64 read as signed.
def whole(+x64: U32) -> U32:
  pick(TTF.is_neg(x64), U32.not(U32.shrn(U32.not(x64), 6n)), U32.shrn(x64, 6n))

def pen.add(ink: Bool, +x64: U32, +g: U32, acc: List<&2, Pen>) -> List<&2, Pen>:
  match ink:
    case True{}:
      Pen{whole(x64), (U32.shrn(x64, 4n) .&. 3 : U32), g} <> acc
    case False{}:
      acc

# The pens of a text one character at a time, with no joining (kept for its callers; `pens`
# follows the joining rules).
def pens.go(s: String, +f: TTF.Font, +px: U32, +upem: U32, +x64: U32, acc: List<&2, Pen>) -> List<&2, Pen>:
  match s:
    case SNil{}:
      TTF.rev(Pen, acc, Nil{})
    case SCon{Chr{+c}, rest}:
      +v = resolve(f, c)
      pens.go(rest, f, px, upem, (x64 + adv64(res_units(v), px, upem) : U32), pen.add(res_ink(v), x64, res_glyph(v), acc))

# The pens with the last one drawing glyph g instead (a base replaced by its precomposed letter).
def head_set(acc: List<&2, Pen>, +g: U32) -> List<&2, Pen>:
  match acc:
    case Con{Pen{x, sub, _}, rest}:
      Pen{x, sub, g} <> rest
    case Nil{}:
      Nil{}

def mark_x64.box(b: TTF.Box, +px: U32, +upem: U32, +bx64: U32, +badv: U32) -> U32:
  TTF.Box{+x0, _, +x1, _} = b
  (bx64 + U32.shr(badv) - Glyph.sdiv(((x0 + x1) * px * 32 : U32), upem) : U32)

# Where a mark's pen goes so that its ink is centered over its base's advance (1/64 px): the base's
# pen plus half its advance, less the middle of the mark's box.
def mark_x64(+f: TTF.Font, +g: U32, +px: U32, +upem: U32, +bx64: U32, +badv: U32) -> U32:
  mark_x64.box(TTF.bbox(f, g), px, upem, bx64, badv)

# A character that does not join: drawn by the rules of the header, moving the pen.
def walk.normal(+f: TTF.Font, +px: U32, +upem: U32, +c: U32, w: Walk) -> Walk:
  Walk{+x64, _, _, _, _, _, acc} = w
  +v = resolve(f, c)
  +a = adv64(res_units(v), px, upem)
  Walk{(x64 + a : U32), c, pick(res_ink(v), c, 0), x64, a, res_ink(v), pen.add(res_ink(v), x64, res_glyph(v), acc)}

def walk.mark.at(compose: Bool, +f: TTF.Font, +px: U32, +upem: U32, +c: U32, +k: U32, w: Walk) -> Walk:
  match compose:
    case True{}:
      Walk{x64, _, _, bx64, badv, _, acc} = w
      Walk{x64, c, k, bx64, badv, True{}, head_set(acc, TTF.glyph_id(f, k))}
    case False{}:
      Walk{x64, _, base, +bx64, +badv, _, acc} = w
      +g = TTF.glyph_id(f, c)
      Walk{x64, c, base, bx64, badv, False{}, pen.add(U32.is_ne(g, 0), mark_x64(f, g, px, upem, bx64, badv), g, acc)}

# A combining mark after its base: the precomposed letter in the base's place when there is one and
# the font has it; else the mark's own glyph centered over the base (nothing when the font lacks it).
def walk.mark(+f: TTF.Font, +px: U32, +upem: U32, +c: U32, w: Walk) -> Walk:
  Walk{x64, prev, +base, bx64, badv, +head, acc} = w
  +k = compose(base, c)
  walk.mark.at((head && U32.is_ne(k, 0) && TTF.has(f, k)), f, px, upem, c, k, Walk{x64, prev, base, bx64, badv, head, acc})

# One character: a mark that joins, another character that joins (nothing, no room), or a normal one.
def walk.kind(joined: Bool, mark: Bool, +f: TTF.Font, +px: U32, +upem: U32, +c: U32, w: Walk) -> Walk:
  match joined mark:
    case True{} True{}:
      walk.mark(f, px, upem, c, w)
    case True{} False{}:
      Walk{x64, _, base, bx64, badv, head, acc} = w
      Walk{x64, c, base, bx64, badv, head, acc}
    case False{} _:
      walk.normal(f, px, upem, c, w)

def walk.prev(+w: Walk) -> U32:
  Walk{_, p, _, _, _, _, _} = w
  p

# A text read character by character from a walk.
def walk(s: String, +f: TTF.Font, +px: U32, +upem: U32, w: Walk) -> Walk:
  match s:
    case SNil{}:
      w
    case SCon{Chr{+c}, rest}:
      +ww = w
      walk(rest, f, px, upem, walk.kind(joins.in(f, walk.prev(ww), c), is_mark(c), f, px, upem, c, ww))

# A text walked from its pen at x64 (1/64 px) in a face at a size.
def walk.of(+fs: Fonts, +face: Face, +px: U32, +x64: U32, s: String) -> Walk:
  +f = font(fs, face)
  walk(s, f, px, TTF.units_per_em(f), Walk{x64, 0, 0, x64, 0, False{}, Nil{}})

def walk.end(w: Walk) -> U32:
  Walk{x64, _, _, _, _, _, _} = w
  x64

def walk.pens(w: Walk) -> List<&2, Pen>:
  Walk{_, _, _, _, _, _, acc} = w
  TTF.rev(Pen, acc, Nil{})

# ---------- Walking with the fallback ----------

# A walk as `Walk`, and whether the base marks go over was drawn from the fallback (mono) font: a mark
# (and a precomposed letter) follows its base's font. A pen's glyph from the mono font has bit 16 set
# in its gid (`mono_bit`).
type Walk2 is Data:
  Walk2{x64: U32, prev: U32, base: U32, bx64: U32, badv: U32, head: Bool, bm: Bool, acc: List<&2, Pen>}

def mono_bit() -> U32:
  65536

def walk2.normal(+f: TTF.Font, +m: TTF.Font, +px: U32, +c: U32, w: Walk2) -> Walk2:
  Walk2{+x64, _, _, _, _, _, _, acc} = w
  +fb = falls(f, m, c)
  +v = res.fb(fb, f, m, c)
  +a = adv64(res_units(v), px, pick(fb, TTF.units_per_em(m), TTF.units_per_em(f)))
  Walk2{(x64 + a : U32), c, pick(res_ink(v), c, 0), x64, a, res_ink(v), fb, pen.add(res_ink(v), x64, (res_glyph(v) + pick(fb, mono_bit(), 0) : U32), acc)}

def walk2.mark.at(compose: Bool, +bf: TTF.Font, +bit: U32, +px: U32, +c: U32, +k: U32, w: Walk2) -> Walk2:
  match compose:
    case True{}:
      Walk2{x64, _, _, bx64, badv, _, bm, acc} = w
      Walk2{x64, c, k, bx64, badv, True{}, bm, head_set(acc, (TTF.glyph_id(bf, k) + bit : U32))}
    case False{}:
      Walk2{x64, _, base, +bx64, +badv, _, bm, acc} = w
      +g = TTF.glyph_id(bf, c)
      Walk2{x64, c, base, bx64, badv, False{}, bm, pen.add(U32.is_ne(g, 0), mark_x64(bf, g, px, TTF.units_per_em(bf), bx64, badv), (g + bit : U32), acc)}

# A combining mark after its base, in its base's font (the run's, or the fallback's).
def walk2.mark.in(bm: Bool, +f: TTF.Font, +m: TTF.Font, +px: U32, +c: U32, +k: U32, +head: Bool, w: Walk2) -> Walk2:
  match bm:
    case True{}:
      walk2.mark.at((head && U32.is_ne(k, 0) && TTF.has(m, k)), m, mono_bit(), px, c, k, w)
    case False{}:
      walk2.mark.at((head && U32.is_ne(k, 0) && TTF.has(f, k)), f, 0, px, c, k, w)

def walk2.mark(+f: TTF.Font, +m: TTF.Font, +px: U32, +c: U32, w: Walk2) -> Walk2:
  Walk2{x64, prev, +base, bx64, badv, +head, +bm, acc} = w
  walk2.mark.in(bm, f, m, px, c, compose(base, c), head, Walk2{x64, prev, base, bx64, badv, head, bm, acc})

def walk2.kind(joined: Bool, mark: Bool, +f: TTF.Font, +m: TTF.Font, +px: U32, +c: U32, w: Walk2) -> Walk2:
  match joined mark:
    case True{} True{}:
      walk2.mark(f, m, px, c, w)
    case True{} False{}:
      Walk2{x64, _, base, bx64, badv, head, bm, acc} = w
      Walk2{x64, c, base, bx64, badv, head, bm, acc}
    case False{} _:
      walk2.normal(f, m, px, c, w)

def walk2.prev(+w: Walk2) -> U32:
  Walk2{_, p, _, _, _, _, _, _} = w
  p

def walk2(s: String, +f: TTF.Font, +m: TTF.Font, +px: U32, w: Walk2) -> Walk2:
  match s:
    case SNil{}:
      w
    case SCon{Chr{+c}, rest}:
      +ww = w
      walk2(rest, f, m, px, walk2.kind(joins.fb(f, m, walk2.prev(ww), c), is_mark(c), f, m, px, c, ww))

def walk2.pens(w: Walk2) -> List<&2, Pen>:
  Walk2{_, _, _, _, _, _, _, acc} = w
  TTF.rev(Pen, acc, Nil{})

# The glyphs a run draws, each where the sum of the advances before it puts the pen (from x64), in
# order; characters that draw nothing are left out (they still move the pen). Characters that join
# the one before them (`joins`) take no room: an emoji sequence shows one replacement, and a combining
# mark is drawn as the precomposed letter (e + U+0301 as é) or centered over its base.
def pens(+fs: Fonts, +face: Face, +px: U32, +x64: U32, s: String) -> List<&2, Pen>:
  walk2.pens(walk2(s, font(fs, face), mono.of(fs), px, Walk2{x64, 0, 0, x64, 0, False{}, False{}, Nil{}}))

# How wide a text is at a size, in 1/64 of a pixel: the sum of its advances, a character that joins
# the one before it (`joins`) counting 0. What `pens` and `run` place, to the 1/64 px.
def width64.fb(s: String, +f: TTF.Font, +m: TTF.Font, +px: U32, +prev: U32, +acc: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      width64.fb(rest, f, m, px, c, (acc + pick(joins.fb(f, m, prev, c), 0, adv.fb(f, m, px, c)) : U32))

def width64(+fs: Fonts, +face: Face, +px: U32, s: String) -> U32:
  width64.fb(s, font(fs, face), mono.of(fs), px, 0, 0)

# ---------- Paint ----------

# The glyph cache a caller threads through its runs (GLYPH.bend: Data, shared freely).
def cache0() -> Glyph.Cache:
  Glyph.cache0()

# Which lift a color's text would get judged by the color alone (light text, luma at least half, the
# one for dark backgrounds). Kept for callers that have no ground; `run` and `warm` no longer use it:
# a mid-tone color (text_3 on light, some dark-theme colors) is misjudged by it.
def mode(+col: U32) -> U32:
  +r = (U32.shrn(col, 16n) .&. 255 : U32)
  +g = (U32.shrn(col, 8n) .&. 255 : U32)
  +b = (col .&. 255 : U32)
  pick(((r * 299 + g * 587 + b * 114 : U32) >= 127500 : U32), Glyph.lift_light_text(), Glyph.lift_dark_text())

def place.at(none: Bool, +x: U32, +by: U32, +m: Mask.Mask, acc: List<&2, Paint.Placed>) -> List<&2, Paint.Placed>:
  match none:
    case True{}:
      acc
    case False{}:
      Paint.Placed{x, by, m} <> acc

def place(+x: U32, +by: U32, r: Glyph.Cache & Mask.Mask, acc: List<&2, Paint.Placed>) -> Glyph.Cache & List<&2, Paint.Placed>:
  (c, +m) = r
  Mask.Mask{_, _, +w, _, _} = m
  (c, place.at(U32.is_eq(w, 0), x, by, m, acc))

def run.go(ps: List<&2, Pen>, +f: TTF.Font, +fi: U32, +px: U32, +md: U32, +by: U32, r: Glyph.Cache & List<&2, Paint.Placed>) -> Glyph.Cache & List<&2, Paint.Placed>:
  match ps:
    case Nil{}:
      r
    case Con{Pen{+x, +sub, +g}, rest}:
      (c, acc) = r
      run.go(rest, f, fi, px, md, by, place(x, by, Glyph.get(c, f, g, px, sub, fi, md), acc))

# A pen's mask from its font: the mono font (index 4) when its gid has the mono bit, else the run's.
def mask.of(fb: Bool, +c: Glyph.Cache, +f: TTF.Font, +m: TTF.Font, +g: U32, +px: U32, +sub: U32, +fi: U32, +md: U32) -> Glyph.Cache & Mask.Mask:
  match fb:
    case True{}:
      Glyph.get(c, m, (g - mono_bit() : U32), px, sub, 4, md)
    case False{}:
      Glyph.get(c, f, g, px, sub, fi, md)

def run.go.fb(ps: List<&2, Pen>, +f: TTF.Font, +m: TTF.Font, +fi: U32, +px: U32, +md: U32, +by: U32, r: Glyph.Cache & List<&2, Paint.Placed>) -> Glyph.Cache & List<&2, Paint.Placed>:
  match ps:
    case Nil{}:
      r
    case Con{Pen{+x, +sub, +g}, rest}:
      (c, acc) = r
      run.go.fb(rest, f, m, fi, px, md, by, place(x, by, mask.of((g >= mono_bit() : U32), c, f, m, g, px, sub, fi, md), acc))

def run.fin(+col: U32, +alpha: U32, r: Glyph.Cache & List<&2, Paint.Placed>, items: List<&2, Paint.Item>) -> Glyph.Cache & List<&2, Paint.Item>:
  (c, marks) = r
  (c, Paint.Glyphs{col, alpha, TTF.rev(Paint.Placed, marks, Nil{})} <> items)

# The paint items for one run of text: `text` in face `face` at size px, in the color col with alpha,
# its pen starting at x64 (1/64 of a pixel) on the row baseline_y, as one Glyphs item in front of
# `items`; beside it the cache, with the masks this run made added. Each glyph is placed where the
# sum of the advances before it says, so what is painted is exactly what the layout measured.
def run(+fs: Fonts, cache: Glyph.Cache, +face: Face, +px: U32, +col: U32, +alpha: U32, +x64: U32, +baseline_y: U32, text: String, items: List<&2, Paint.Item>) -> Glyph.Cache & List<&2, Paint.Item>:
  +f = font(fs, face)
  run.fin(col, alpha, run.go.fb(pens(fs, face, px, x64, text), f, mono.of(fs), index(face), px, ground_mode(fs), baseline_y, (cache, Nil{})), items)

def jobs(ps: List<&2, Pen>, +f: TTF.Font, +fi: U32, +px: U32, +md: U32, acc: List<&2, Glyph.Job>) -> List<&2, Glyph.Job>:
  match ps:
    case Nil{}:
      acc
    case Con{Pen{_, +sub, +g}, rest}:
      jobs(rest, f, fi, px, md, Glyph.Job{Glyph.key(g, sub, px, fi, md), f, g, px, sub, md} <> acc)

def job.of(fb: Bool, +f: TTF.Font, +m: TTF.Font, +g: U32, +px: U32, +sub: U32, +fi: U32, +md: U32) -> Glyph.Job:
  match fb:
    case True{}:
      +gm = (g - mono_bit() : U32)
      Glyph.Job{Glyph.key(gm, sub, px, 4, md), m, gm, px, sub, md}
    case False{}:
      Glyph.Job{Glyph.key(g, sub, px, fi, md), f, g, px, sub, md}

def jobs.fb(ps: List<&2, Pen>, +f: TTF.Font, +m: TTF.Font, +fi: U32, +px: U32, +md: U32, acc: List<&2, Glyph.Job>) -> List<&2, Glyph.Job>:
  match ps:
    case Nil{}:
      acc
    case Con{Pen{_, +sub, +g}, rest}:
      jobs.fb(rest, f, m, fi, px, md, job.of((g >= mono_bit() : U32), f, m, g, px, sub, fi, md) <> acc)

# The cache with every mask a run of `text` would need made at once on all cores (a start-up screen's
# text, so the first frame does not make them one by one), for a run whose pen starts at x64 (the
# quarter pixels depend on it). Masks past the cache's limits (`Glyph.keeps`) are neither made nor
# kept: such a run makes them as it draws. The lift is the fonts' ground's, as `run`'s.
def warm_at(+fs: Fonts, cache: Glyph.Cache, +face: Face, +px: U32, +col: U32, +x64: U32, text: String) -> Glyph.Cache:
  +f = font(fs, face)
  Glyph.fill(cache, jobs.fb(pens(fs, face, px, x64, text), f, mono.of(fs), index(face), px, ground_mode(fs), Nil{}))

# `warm_at` for a run whose pen starts at x = 0 (a whole pixel): it warms exactly the masks of such a
# run; a run starting elsewhere may need other quarter pixels (use `warm_at`). `col` is not used (the
# lift comes from the fonts' ground).
def warm(+fs: Fonts, cache: Glyph.Cache, +face: Face, +px: U32, +col: U32, text: String) -> Glyph.Cache:
  warm_at(fs, cache, face, px, col, 0, text)

# ---------- A font for laws ----------

# A font of 660 bytes for laws that measure text (the checker cannot read the real fonts quickly):
# every printable ASCII character is a 600-unit box (glyph 2), the space 250 units (glyph 1), U+2009
# 100 units (glyph 4, empty), U+200D the box, U+FFFD 700 units (glyph 3), é 600 units (glyph 5),
# U+0301 a 100-unit square of no advance (glyph 6), the box glyph 0 500 units; upem 1000, ascender
# 800, descender 200. At 13 px a printable character is 499/64 px, a space 208/64.
def law_font() -> List<&2, U32>:
  [0, 1, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 99, 109, 97, 112, 0, 0, 0, 0, 0, 0, 0, 124, 0, 0, 1, 24,
    103, 108, 121, 102, 0, 0, 0, 0, 0, 0, 1, 148, 0, 0, 0, 110, 104, 101, 97, 100, 0, 0, 0, 0, 0,
    0, 2, 4, 0, 0, 0, 54, 104, 104, 101, 97, 0, 0, 0, 0, 0, 0, 2, 60, 0, 0, 0, 36, 104, 109, 116,
    120, 0, 0, 0, 0, 0, 0, 2, 96, 0, 0, 0, 28, 108, 111, 99, 97, 0, 0, 0, 0, 0, 0, 2, 124, 0, 0, 0,
    16, 109, 97, 120, 112, 0, 0, 0, 0, 0, 0, 2, 140, 0, 0, 0, 6, 0, 0, 0, 1, 0, 3, 0, 1, 0, 0, 0,
    12, 0, 4, 1, 12, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0, 32, 0, 126, 0, 233, 3, 1, 32, 9, 32, 13,
    255, 253, 255, 255, 0, 0, 0, 32, 0, 33, 0, 233, 3, 1, 32, 9, 32, 13, 255, 253, 255, 255, 255,
    225, 0, 0, 255, 28, 253, 5, 223, 251, 223, 245, 0, 6, 0, 1, 0, 0, 0, 14, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0, 2, 0,
    2, 0, 1, 0, 0, 0, 0, 0, 200, 0, 200, 0, 3, 0, 0, 49, 53, 51, 21, 200, 200, 200, 0, 0, 1, 0, 0,
    0, 0, 0, 200, 0, 200, 0, 3, 0, 0, 49, 53, 51, 21, 200, 200, 200, 0, 0, 1, 0, 0, 0, 0, 0, 220,
    0, 200, 0, 3, 0, 0, 49, 53, 51, 21, 220, 200, 200, 0, 0, 1, 0, 0, 0, 0, 0, 200, 0, 250, 0, 3,
    0, 0, 49, 53, 51, 21, 200, 250, 250, 0, 0, 1, 0, 0, 0, 0, 0, 100, 0, 100, 0, 3, 0, 0, 49, 53,
    51, 21, 100, 100, 100, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 95, 15, 60, 245, 0, 0, 3,
    232, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 2,
    0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 3, 32, 255, 56, 0, 0, 2, 188, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 1, 244, 0, 0, 0, 250, 0, 0, 2, 88, 0, 0, 2, 188, 0, 0, 0,
    100, 0, 0, 2, 88, 0, 0, 0, 0, 0, 0, 0, 0, 0, 11, 0, 11, 0, 22, 0, 33, 0, 33, 0, 44, 0, 55, 0,
    0, 80, 0, 0, 7, 0, 0]

def law_fonts.of(m: Maybe<&2, TTF.Font>) -> Fonts:
  match m:
    case Some{+f}:
      Fonts{f, f, f, f, f, False{}}
    case None{}:
      +z = {TTF.Font{TTF.data_of(Nil{}), 1000, 0, 0, 0, 0, 1, False{}, 0, 0, 0, 0, TTF.TNone{}, 0} : TTF.Font}
      Fonts{z, z, z, z, z, False{}}

# The law font in all five faces.
def law_fonts() -> Fonts:
  law_fonts.of(TTF.load(law_font()))
