# TTF: a TrueType font file read in Bend, for a window Bend opens where there is no browser to draw
# text. `load` takes the bytes of a .ttf (what `File.read_bytes` answers) and gives a `Font` that
# answers, with no parsing at each question: the glyph a code point maps to, how far a glyph moves the
# pen, the font's ascent, descent and units per em, and a glyph's outline as closed contours of lines
# and quadratic curves. Everything is in font units (`units_per_em` of them make the text size).
#
# How the font is held: a file is a list of bytes, and reading byte 300,000 of a list walks 300,000
# cells. So `load` packs the bytes four to a word into a perfect binary tree (`Bytes`): a read walks
# about 17 levels whatever the offset, and the tree is Data, so one loaded font is shared by the layout
# and the painter with no copy and no owner to hand back. The character map is read once, at load,
# into a trie keyed by the code point's 21 bits (`Tab`), whose value is the glyph id and its advance
# packed in one word: what a layout asks for each character is one walk of 21 levels. Outlines are
# read from the tree when asked; a painter keeps what it rasterizes, so each glyph is read once.
#
# Coordinates are U32 read as signed 32-bit numbers (two's complement), as in PAINT.bend's display
# list: Bend has no I32, and the checker cannot compute F32, so laws about outlines are stated in U32.
#
# A damaged file never hangs or crashes a question. `load` answers None, or a font for which every
# question answers in time bounded by the file's size:
# - A read past the end of the file is 0 (the tree knows the file's true length).
# - `load` answers None for: no TrueType magic (0x00010000 or 'true'), a missing glyf, loca, cmap,
#   head, hhea, hmtx or maxp table, a table that does not lie inside the file, a head shorter than 54
#   bytes, an hhea shorter than 36, a maxp shorter than 6, units per em outside 16..16384, no glyph, no
#   long horizontal metric, and any font with an fvar table (a variable font: drawing its default
#   instance silently would give the wrong weight).
# - Counts are bounded by the bytes that hold them: the table directory by the file, the glyph count
#   by loca, the long metrics by hmtx and the glyph count, cmap's records, segments and groups by the
#   subtable's length (itself cut to the cmap table), a simple glyph's contours and points by its own
#   bytes (no more points than bytes), a composite's part records by its bytes and 64.
# - The character map keeps code points 0..0x10FFFF and glyph ids below the glyph count (others map to
#   nothing); a group or segment maps at most as many code points as there are glyphs after its first
#   glyph; at most 131,072 code points are mapped in all (the budget of a corrupted table; Inter maps
#   about 2,800).
# - A glyph whose place in loca does not lie inside glyf, or whose id is past the glyph count, is
#   empty. An outline opens composites to a depth of 7 parts, visits at most 256 parts in all and
#   draws at most 65,536 points in all; past a limit the glyph is empty. The five shipped fonts reach
#   depth 1, 7 parts and 440 points (Inter: depth 1, 7 parts, 132 points; JetBrains Mono: depth 1, 3
#   parts, 440 points).
#
# Limits now:
# - No hinting: the font's instructions are skipped, so small text is not snapped to the pixel grid.
# - No kerning, no ligatures, no contextual forms (GPOS and GSUB are not read): text is one glyph per
#   code point, placed by its advance alone. Pairs like "To" or "AV" sit a little apart; "fi" is two
#   glyphs; combining accents are not placed over their letter (precomposed letters like é are fine).
# - Only outlines in `glyf` (TrueType, quadratic). A CFF font (.otf), a collection (.ttc) and a variable
#   font are refused (`load` answers None).
# - A composite glyph's part placed by matching points (not by an offset) is placed at 0, 0. Inter and
#   JetBrains Mono do not use that.
# - The character map is read from format 12 (any code point) or format 4 (the first 65,536).
# - A code point the font lacks gives glyph 0, the font's box (".notdef"). The reader does not decide
#   what to draw for TAB, a line break, a joiner, a variation selector or an emoji: `has` says whether
#   the font maps a code point, and the text layer decides.

import Base

def pick(c: Bool, a: U32, b: U32) -> U32:
  match c:
    case True{}:
      a
    case False{}:
      b

# ---------- Signed words ----------

# Whether a word read as signed is below 0.
def is_neg(+n: U32) -> Bool:
  (n >= 2147483648 : U32)

# A 16-bit field read as signed (int16, FWORD), as a signed word.
def s16(+v: U32) -> U32:
  pick((v >= 32768 : U32), (v .|. 4294901760 : U32), v)

# An 8-bit field read as signed (int8), as a signed word.
def s8(+v: U32) -> U32:
  pick((v >= 128 : U32), (v .|. 4294967040 : U32), v)

# Half of a signed word, rounded down (an arithmetic shift).
def half(+v: U32) -> U32:
  pick(is_neg(v), U32.not(U32.shr(U32.not(v))), U32.shr(v))

# A signed word over 16384 (F2Dot14's one), rounded to the nearest.
def over14(+v: U32) -> U32:
  +r = (v + 8192 : U32)
  pick(is_neg(r), U32.not(U32.shrn(U32.not(r), 14n)), U32.shrn(r, 14n))


# ---------- The bytes, for random reads ----------

# A perfect binary tree of 4-byte words, big-endian, the file's first bytes leftmost.
type Bytes is Data:
  BLeaf{w: U32}
  BNode{lo: Bytes, hi: Bytes}

# The bytes held for random reads: the tree, the top bit of a word index (0 for one leaf), and how
# many bytes the file has (a read at or past `len` is 0).
type Data8 is Data:
  Data8{bytes: Bytes, top: U32, len: U32}

# Words of a file, each a leaf, ending with how many bytes the file has (so its length is known with
# no second walk over the bytes).
type Words is Data:
  WordsEnd{n: U32}
  WordsCon{t: Bytes, rest: Words}

# The list's bytes four to a word (zeros past its end), each word a leaf; `n` counts the bytes so far.
def leaves(xs: List<&2, U32>, +n: U32) -> Words:
  match xs:
    case Con{a, Con{b, Con{c, Con{d, rest}}}}:
      WordsCon{BLeaf{(a * 16777216 + b * 65536 + c * 256 + d : U32)}, leaves(rest, (n + 4 : U32))}
    case Con{a, Con{b, Con{c, Nil{}}}}:
      WordsCon{BLeaf{(a * 16777216 + b * 65536 + c * 256 : U32)}, WordsEnd{(n + 3 : U32)}}
    case Con{a, Con{b, Nil{}}}:
      WordsCon{BLeaf{(a * 16777216 + b * 65536 : U32)}, WordsEnd{(n + 2 : U32)}}
    case Con{a, Nil{}}:
      WordsCon{BLeaf{(a * 16777216 : U32)}, WordsEnd{(n + 1 : U32)}}
    case Nil{}:
      WordsEnd{n}

# Trees of one depth joined two by two, the last one with the empty tree z of that depth when they
# are odd.
def pairs(ts: Words, +z: Bytes) -> Words:
  match ts:
    case WordsCon{a, WordsCon{b, rest}}:
      WordsCon{BNode{a, b}, pairs(rest, z)}
    case WordsCon{a, WordsEnd{n}}:
      WordsCon{BNode{a, z}, WordsEnd{n}}
    case WordsEnd{n}:
      WordsEnd{n}

def grow(fuel: Nat, ts: Words, +z: Bytes, +top: U32) -> Data8:
  match fuel ts:
    case _ WordsEnd{n}:
      Data8{BLeaf{0}, 0, n}
    case _ WordsCon{t, WordsEnd{n}}:
      Data8{t, top, n}
    case 1n+f ts:
      grow(f, pairs(ts, z), BNode{z, z}, pick(U32.is_eq(top, 0), 1, (top * 2 : U32)))
    case 0n ts:
      Data8{BLeaf{0}, 0, 0}

# A list of bytes made ready for random reads.
def data_of(xs: List<&2, U32>) -> Data8:
  grow(32n, leaves(xs, 0), BLeaf{0}, 0)

# How many bytes the file has.
def size(+d: Data8) -> U32:
  Data8{_, _, n} = d
  n

def word.go(t: Bytes, right: Bool, +i: U32, +m: U32) -> U32:
  match t right:
    case BLeaf{w} _:
      w
    case BNode{lo, hi} False{}:
      +h = U32.shr(m)
      word.go(lo, U32.is_ne((i .&. h : U32), 0), i, h)
    case BNode{lo, hi} True{}:
      +h = U32.shr(m)
      word.go(hi, U32.is_ne((i .&. h : U32), 0), i, h)

# The word holding bytes 4i to 4i + 3.
def word(+t: Bytes, +top: U32, +i: U32) -> U32:
  word.go(t, U32.is_ne((i .&. top : U32), 0), i, top)

def lane(hi: Bool, lo: Bool, +w: U32) -> U32:
  match hi lo:
    case False{} False{}:
      U32.shrn(w, 24n)
    case False{} True{}:
      (U32.shrn(w, 16n) .&. 255 : U32)
    case True{} False{}:
      (U32.shrn(w, 8n) .&. 255 : U32)
    case True{} True{}:
      (w .&. 255 : U32)

# The byte at offset i when `inside` the file, else 0.
def u8.at(inside: Bool, +t: Bytes, +top: U32, +i: U32) -> U32:
  match inside:
    case True{}:
      lane(U32.is_ne((i .&. 2 : U32), 0), U32.is_ne((i .&. 1 : U32), 0), word(t, top, U32.shrn(i, 2n)))
    case False{}:
      0

# The byte at offset i (uint8); 0 at or past the end of the file.
def u8(+d: Data8, +i: U32) -> U32:
  Data8{t, top, n} = d
  u8.at(U32.is_lt(i, n), t, top, i)

# The big-endian 16-bit field at offset i (uint16).
def u16(+d: Data8, +i: U32) -> U32:
  (u8(d, i) * 256 + u8(d, (i + 1 : U32)) : U32)

# The big-endian 32-bit field at offset i (uint32, Offset32, Tag).
def u32(+d: Data8, +i: U32) -> U32:
  (u16(d, i) * 65536 + u16(d, (i + 2 : U32)) : U32)

# How many whole records of 2^k bytes fit in n bytes after the first `head` (0 when none do).
def fits(+n: U32, +head: U32, +k: Nat) -> U32:
  pick((n >= head : U32), U32.shrn((n - head : U32), k), 0)

# ---------- The table directory ----------

# Where the record of the table tagged `tag` (its four letters as a big-endian word) sits in the
# directory, 0 when the font has none. Records are 16 bytes from offset 12: tag, checksum, offset,
# length; `n` counts the records left from `at`, `hit` says whether the one at `at` is it.
def table.go(n: Nat, hit: Bool, +d: Data8, +tag: U32, +at: U32) -> U32:
  match n hit:
    case 0n _:
      0
    case 1n+k True{}:
      at
    case 1n+k False{}:
      table.go(k, U32.is_eq(u32(d, (at + 16 : U32)), tag), d, tag, (at + 16 : U32))

# The record of table `tag`, 0 when none. The record count is bounded by the bytes after the header.
def record(+d: Data8, +tag: U32) -> U32:
  table.go(U32.to_nat(U32.min(u16(d, 4), fits(size(d), 12, 4n))), U32.is_eq(u32(d, 12), tag), d, tag, 12)

# Where table `tag` starts, 0 when the font has none.
def table(+d: Data8, +tag: U32) -> U32:
  +r = record(d, tag)
  pick(U32.is_eq(r, 0), 0, u32(d, (r + 8 : U32)))

# How long the table of record r is (0 for no record).
def table_len(+d: Data8, +r: U32) -> U32:
  pick(U32.is_eq(r, 0), 0, u32(d, (r + 12 : U32)))

# Whether the table of record r is there and lies inside the file.
def inside(+d: Data8, +r: U32) -> Bool:
  +off = u32(d, (r + 8 : U32))
  U32.is_ne(r, 0) && (off <= size(d) : U32) && (u32(d, (r + 12 : U32)) <= size(d) - off : U32)

def tag_cmap() -> U32:
  1668112752

def tag_glyf() -> U32:
  1735162214

def tag_head() -> U32:
  1751474532

def tag_hhea() -> U32:
  1751672161

def tag_hmtx() -> U32:
  1752003704

def tag_loca() -> U32:
  1819239265

def tag_maxp() -> U32:
  1835104368

def tag_fvar() -> U32:
  1719034226

# ---------- A trie keyed by code point ----------

# A sparse binary trie over the 21 bits of a code point (Unicode ends at 0x10FFFF), the highest bit
# first. A value sits where the 21 bits end.
type Tab is Data:
  TNone{}
  TVal{v: U32}
  TBr{lo: Tab, hi: Tab}

def tab_top() -> U32:
  1048576

# The trie with key k bound to v. `d` counts the bits still to read, `m` is the bit read now and `b`
# whether k has it.
def tab_set.go(d: Nat, t: Tab, b: Bool, +k: U32, +m: U32, +v: U32) -> Tab:
  match d t b:
    case 0n _ _:
      TVal{v}
    case 1n+e TBr{lo, hi} False{}:
      +h = U32.shr(m)
      TBr{tab_set.go(e, lo, U32.is_ne((k .&. h : U32), 0), k, h, v), hi}
    case 1n+e TBr{lo, hi} True{}:
      +h = U32.shr(m)
      TBr{lo, tab_set.go(e, hi, U32.is_ne((k .&. h : U32), 0), k, h, v)}
    case 1n+e _ False{}:
      +h = U32.shr(m)
      TBr{tab_set.go(e, TNone{}, U32.is_ne((k .&. h : U32), 0), k, h, v), TNone{}}
    case 1n+e _ True{}:
      +h = U32.shr(m)
      TBr{TNone{}, tab_set.go(e, TNone{}, U32.is_ne((k .&. h : U32), 0), k, h, v)}

def tab_set(t: Tab, +k: U32, +v: U32) -> Tab:
  tab_set.go(21n, t, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top(), v)

def tab_get.go(t: Tab, b: Bool, +k: U32, +m: U32, +none: U32) -> U32:
  match t b:
    case TVal{v} _:
      v
    case TBr{lo, hi} False{}:
      +h = U32.shr(m)
      tab_get.go(lo, U32.is_ne((k .&. h : U32), 0), k, h, none)
    case TBr{lo, hi} True{}:
      +h = U32.shr(m)
      tab_get.go(hi, U32.is_ne((k .&. h : U32), 0), k, h, none)
    case TNone{} _:
      none

# The value bound to k, or `none`. A key past 21 bits reads as its low 21 bits.
def tab_get(+t: Tab, +k: U32, +none: U32) -> U32:
  tab_get.go(t, U32.is_ne((k .&. tab_top() : U32), 0), k, tab_top(), none)


# ---------- The character map ----------

# How far glyph g moves the pen, from hmtx: the last long metric serves every glyph after it.
def advance_at(+d: Data8, +hmtx: U32, +metrics: U32, +g: U32) -> U32:
  u16(d, (hmtx + 4 * U32.min(g, (metrics - 1 : U32)) : U32))

# How much a cmap subtable is worth reading: 2 for format 12 (Unicode, every plane), 1 for format 4
# (Unicode, the first plane), 0 for anything else.
def cmap.score(+pid: U32, +eid: U32, +fmt: U32) -> U32:
  +uni = (U32.is_eq(pid, 0) || (U32.is_eq(pid, 3) && (U32.is_eq(eid, 1) || U32.is_eq(eid, 10))))
  pick((uni && U32.is_eq(fmt, 12)), 2, pick((uni && U32.is_eq(fmt, 4)), 1, 0))

# The best subtable's offset inside the cmap table (0 when none is worth it), from encoding record
# `at` on; `score` is the best's so far. A subtable must start inside the table.
def cmap.best(n: Nat, +d: Data8, +cmap: U32, +clen: U32, +at: U32, +best: U32, +score: U32) -> U32:
  match n:
    case 0n:
      best
    case 1n+k:
      +rel = u32(d, (at + 4 : U32))
      +s = pick((rel < clen : U32), cmap.score(u16(d, at), u16(d, (at + 2 : U32)), u16(d, (cmap + rel : U32))), 0)
      +better = (s > score : U32)
      cmap.best(k, d, cmap, clen, (at + 8 : U32), pick(better, rel, best), pick(better, s, score))

# The map being built and how many more code points it may take.
type CM is Data:
  CM{tab: Tab, left: U32}

def cm_tab(m: CM) -> Tab:
  CM{t, _} = m
  t

def cm_left(+m: CM) -> U32:
  CM{_, left} = m
  left

# The map with code point c mapped to glyph g and its advance; `skip` (g is 0, past the glyph count,
# or the budget is spent) leaves it.
def cmap.put(skip: Bool, +d: Data8, +hmtx: U32, +metrics: U32, m: CM, +c: U32, +g: U32) -> CM:
  match skip:
    case True{}:
      m
    case False{}:
      CM{t, left} = m
      CM{tab_set(t, c, (g + U32.shln(advance_at(d, hmtx, metrics, g), 16n) : U32)), (left - 1 : U32)}

def cmap.skip(+g: U32, +glyphs: U32, +m: CM) -> Bool:
  U32.is_eq(g, 0) || (g >= glyphs : U32) || U32.is_eq(cm_left(m), 0)

# Format 12: n code points from c mapped to glyphs from g.
def c12.run(n: Nat, +d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +c: U32, +g: U32, +m: CM) -> CM:
  match n:
    case 0n:
      m
    case 1n+k:
      c12.run(k, d, hmtx, metrics, glyphs, (c + 1 : U32), (g + 1 : U32),
        cmap.put(cmap.skip(g, glyphs, m), d, hmtx, metrics, m, c, g))

# How many code points a group maps: from first to last (last cut to 0x10FFFF), and no more than the
# glyphs from its first glyph on.
def c12.span(+first: U32, +last0: U32, +g: U32, +glyphs: U32) -> U32:
  +last = U32.min(last0, 1114111)
  +n = pick((last >= first : U32), (last - first + 1 : U32), 0)
  U32.min(n, pick((g < glyphs : U32), (glyphs - g : U32), 0))

# Format 12: groups of 12 bytes (first code, last code, first glyph) from `at`.
def c12.groups(n: Nat, +d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +at: U32, +m: CM) -> CM:
  match n:
    case 0n:
      m
    case 1n+k:
      +first = u32(d, at)
      +g = u32(d, (at + 8 : U32))
      c12.groups(k, d, hmtx, metrics, glyphs, (at + 12 : U32),
        c12.run(U32.to_nat(U32.min(c12.span(first, u32(d, (at + 4 : U32)), g, glyphs), cm_left(m))), d, hmtx, metrics, glyphs, first, g, m))

# Format 4: the glyph of code point c in a segment starting at `start`, mapped by its delta when
# `direct` (idRangeOffset 0), else through the glyph array, from where idRangeOffset sits (`ro_at`).
def c4.glyph(direct: Bool, +d: Data8, +c: U32, +start: U32, +delta: U32, +ro: U32, +ro_at: U32) -> U32:
  match direct:
    case True{}:
      ((c + delta) .&. 65535 : U32)
    case False{}:
      +g = u16(d, (ro_at + ro + 2 * (c - start) : U32))
      pick(U32.is_eq(g, 0), 0, ((g + delta) .&. 65535 : U32))

def c4.run(n: Nat, +d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +c: U32, +start: U32, +delta: U32, +ro: U32, +ro_at: U32, +m: CM) -> CM:
  match n:
    case 0n:
      m
    case 1n+k:
      +g = c4.glyph(U32.is_eq(ro, 0), d, c, start, delta, ro, ro_at)
      c4.run(k, d, hmtx, metrics, glyphs, (c + 1 : U32), start, delta, ro, ro_at,
        cmap.put(cmap.skip(g, glyphs, m), d, hmtx, metrics, m, c, g))

# Format 4's segments, i of them from byte `at` of each array: the arrays of end codes, start codes,
# deltas and range offsets follow one another from `ends`, segx2 bytes each, with 2 bytes between the
# first two. Code point 0xFFFF maps nothing.
def c4.segs(i: Nat, +d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +ends: U32, +segx2: U32, +at: U32, +m: CM) -> CM:
  match i:
    case 0n:
      m
    case 1n+k:
      +last = U32.min(u16(d, (ends + at : U32)), 65534)
      +start = u16(d, (ends + segx2 + 2 + at : U32))
      +delta = u16(d, (ends + 2 * segx2 + 2 + at : U32))
      +ro_at = (ends + 3 * segx2 + 2 + at : U32)
      +run = U32.min(pick((last >= start : U32), (last - start + 1 : U32), 0), cm_left(m))
      c4.segs(k, d, hmtx, metrics, glyphs, ends, segx2, (at + 2 : U32),
        c4.run(U32.to_nat(run), d, hmtx, metrics, glyphs, start, start, delta, u16(d, ro_at), ro_at, m))

# The character map from the subtable at `sub` (`slen` bytes of it inside the cmap table), in format
# 12 or 4; any other gives none. Groups and segments are counted by what fits in `slen`.
def cmap.read(twelve: Bool, four: Bool, +d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +sub: U32, +slen: U32) -> Tab:
  match twelve four:
    case True{} _:
      +n = U32.min(u32(d, (sub + 12 : U32)), (fits(U32.min(u32(d, (sub + 4 : U32)), slen), 16, 0n) / 12 : U32))
      cm_tab(c12.groups(U32.to_nat(n), d, hmtx, metrics, glyphs, (sub + 16 : U32), CM{TNone{}, 131072}))
    case False{} True{}:
      +segx2 = u16(d, (sub + 6 : U32))
      +n = U32.min(U32.shr(segx2), fits(U32.min(u16(d, (sub + 2 : U32)), slen), 16, 3n))
      cm_tab(c4.segs(U32.to_nat(n), d, hmtx, metrics, glyphs, (sub + 14 : U32), segx2, 0, CM{TNone{}, 131072}))
    case False{} False{}:
      TNone{}

def cmap.at(+d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +cmap: U32, +clen: U32, +rel: U32) -> Tab:
  +fmt = pick(U32.is_eq(rel, 0), 0, u16(d, (cmap + rel : U32)))
  cmap.read(U32.is_eq(fmt, 12), U32.is_eq(fmt, 4), d, hmtx, metrics, glyphs, (cmap + rel : U32), (clen - rel : U32))

# The character map of the font whose cmap table is at `cmap` (`clen` bytes), as a trie from code
# point to glyph id and advance. Encoding records are counted by what fits in the table.
def cmap_of(+d: Data8, +hmtx: U32, +metrics: U32, +glyphs: U32, +cmap: U32, +clen: U32) -> Tab:
  cmap.at(d, hmtx, metrics, glyphs, cmap, clen,
    cmap.best(U32.to_nat(U32.min(u16(d, (cmap + 2 : U32)), fits(clen, 4, 3n))), d, cmap, clen, (cmap + 4 : U32), 0, 0))

# ---------- Load ----------

# A loaded font. `cmap` maps a code point to its glyph id (low 16 bits) and that glyph's advance (high
# 16 bits); `missing` is the same for a code point the font lacks (glyph 0, the box). The other
# offsets are where the tables start in `data`; `glyf_len` is glyf's length. `glyphs` and `metrics` are
# maxp's and hhea's counts cut to what loca and hmtx hold. `ascent`, `descent` and `gap` are hhea's,
# the descent as a distance below the baseline (not negative).
type Font is Data:
  Font{data: Data8, upem: U32, ascent: U32, descent: U32, gap: U32, glyphs: U32, metrics: U32,
    long_loca: Bool, hmtx: U32, loca: U32, glyf: U32, glyf_len: U32, cmap: Tab, missing: U32}

def table_at(+d: Data8, +r: U32) -> U32:
  pick(U32.is_eq(r, 0), 0, u32(d, (r + 8 : U32)))

def load.at(ok: Bool, +d: Data8, +head: U32, +hhea: U32, +hmtx: U32, +loca: U32, +glyf: U32, +glen: U32, +cmap: U32, +clen: U32, +long: Bool, +glyphs: U32, +metrics: U32) -> Maybe<&2, Font>:
  match ok:
    case False{}:
      None{}
    case True{}:
      Some{Font{d, u16(d, (head + 18 : U32)), s16(u16(d, (hhea + 4 : U32))),
        (0 - s16(u16(d, (hhea + 6 : U32))) : U32), s16(u16(d, (hhea + 8 : U32))), glyphs, metrics,
        long, hmtx, loca, glyf, glen, cmap_of(d, hmtx, metrics, glyphs, cmap, clen),
        U32.shln(advance_at(d, hmtx, metrics, 0), 16n)}}

# The counts cut to their tables: loca holds glyphs + 1 offsets, hmtx 4 bytes a long metric.
def load.counts(ok: Bool, +d: Data8, +head: U32, +hhea: U32, +hmtx: U32, +hlen: U32, +loca: U32, +llen: U32, +glyf: U32, +glen: U32, +cmap: U32, +clen: U32, +maxp: U32) -> Maybe<&2, Font>:
  +long = U32.is_ne(u16(d, (head + 50 : U32)), 0)
  +slots = pick(long, U32.shrn(llen, 2n), U32.shr(llen))
  +glyphs = U32.min(u16(d, (maxp + 4 : U32)), pick((slots > 0 : U32), (slots - 1 : U32), 0))
  +metrics = U32.min(U32.min(u16(d, (hhea + 34 : U32)), U32.shrn(hlen, 2n)), glyphs)
  +upem = u16(d, (head + 18 : U32))
  load.at((ok && (upem >= 16 : U32) && (upem <= 16384 : U32) && (glyphs > 0 : U32) && (metrics > 0 : U32)),
    d, head, hhea, hmtx, loca, glyf, glen, cmap, clen, long, glyphs, metrics)

def load.recs(+d: Data8, +rglyf: U32, +rloca: U32, +rcmap: U32, +rhead: U32, +rhhea: U32, +rhmtx: U32, +rmaxp: U32, +rfvar: U32) -> Maybe<&2, Font>:
  +v = u32(d, 0)
  +ok = ((U32.is_eq(v, 65536) || U32.is_eq(v, 1953658213)) && inside(d, rglyf) && inside(d, rloca)
    && inside(d, rcmap) && inside(d, rhead) && inside(d, rhhea) && inside(d, rhmtx) && inside(d, rmaxp)
    && U32.is_eq(rfvar, 0) && (table_len(d, rhead) >= 54 : U32) && (table_len(d, rhhea) >= 36 : U32)
    && (table_len(d, rmaxp) >= 6 : U32))
  load.counts(ok, d, table_at(d, rhead), table_at(d, rhhea), table_at(d, rhmtx), table_len(d, rhmtx),
    table_at(d, rloca), table_len(d, rloca), table_at(d, rglyf), table_len(d, rglyf), table_at(d, rcmap),
    table_len(d, rcmap), table_at(d, rmaxp))

def load.with(+d: Data8) -> Maybe<&2, Font>:
  load.recs(d, record(d, tag_glyf()), record(d, tag_loca()), record(d, tag_cmap()), record(d, tag_head()),
    record(d, tag_hhea()), record(d, tag_hmtx()), record(d, tag_maxp()), record(d, tag_fvar()))

# A font from the bytes of a .ttf file, or None when they are not a usable TrueType font with glyf
# outlines (see the header for what is refused).
def load(bytes: List<&2, U32>) -> Maybe<&2, Font>:
  load.with(data_of(bytes))

# ---------- Questions ----------

def data(+f: Font) -> Data8:
  Font{d, _, _, _, _, _, _, _, _, _, _, _, _, _} = f
  d

# How many font units make the text size (the em).
def units_per_em(+f: Font) -> U32:
  Font{_, upem, _, _, _, _, _, _, _, _, _, _, _, _} = f
  upem

# How far the baseline is below the top of a line, in font units (hhea's ascender).
def ascent(+f: Font) -> U32:
  Font{_, _, a, _, _, _, _, _, _, _, _, _, _, _} = f
  a

# How far a line goes below the baseline, in font units (hhea's descender, made positive).
def descent(+f: Font) -> U32:
  Font{_, _, _, de, _, _, _, _, _, _, _, _, _, _} = f
  de

# The extra space between lines the font asks for, in font units (hhea's lineGap).
def line_gap(+f: Font) -> U32:
  Font{_, _, _, _, g, _, _, _, _, _, _, _, _, _} = f
  g

# How many glyphs the font has (maxp's count, cut to what loca holds).
def glyph_count(+f: Font) -> U32:
  Font{_, _, _, _, _, n, _, _, _, _, _, _, _, _} = f
  n

# The glyph id and advance of code point c packed in one word: the id in the low 16 bits, the advance
# (font units) in the high 16. A code point the font lacks (or past 0x10FFFF) gives glyph 0 and its
# advance. This is what a layout asks for each character: one walk of the trie.
def lookup(+f: Font, +c: U32) -> U32:
  Font{_, _, _, _, _, _, _, _, _, _, _, _, cmap, missing} = f
  pick((c <= 1114111 : U32), tab_get(cmap, c, missing), missing)

# The glyph id of code point c (0, the font's box, when it has none).
def glyph_id(+f: Font, +c: U32) -> U32:
  (lookup(f, c) .&. 65535 : U32)

# Whether the font maps code point c to a glyph of its own (not glyph 0, the box). What to draw for a
# code point it does not map (a control character, a joiner, an emoji) is the text layer's choice.
def has(+f: Font, +c: U32) -> Bool:
  U32.is_ne(glyph_id(f, c), 0)

# How far code point c moves the pen, in font units.
def char_advance(+f: Font, +c: U32) -> U32:
  U32.shrn(lookup(f, c), 16n)

# How far glyph g moves the pen, in font units (glyphs past the long metrics move it as the last one).
def advance(+f: Font, +g: U32) -> U32:
  Font{d, _, _, _, _, _, metrics, _, hmtx, _, _, _, _, _} = f
  advance_at(d, hmtx, metrics, g)

# ---------- Outlines ----------

# A point of a glyph in font units (signed), on the curve or a control point between two.
type Pt is Data:
  Pt{x: U32, y: U32, on: Bool}

# A piece of a contour, in font units (signed), y up as in the font: a straight line from a to b, or a
# quadratic curve from a to b pulled toward c.
type Curve is Data:
  Line{ax: U32, ay: U32, bx: U32, by: U32}
  Quad{ax: U32, ay: U32, cx: U32, cy: U32, bx: U32, by: U32}

# A glyph's box in font units (signed): xMin, yMin, xMax, yMax from its header.
type Box is Data:
  Box{x0: U32, y0: U32, x1: U32, y1: U32}

# Where offset i of loca points in glyf.
def loca_at(+f: Font, +i: U32) -> U32:
  Font{d, _, _, _, _, _, _, long, _, loca, _, _, _, _} = f
  pick(long, u32(d, (loca + 4 * i : U32)), (u16(d, (loca + 2 * i : U32)) * 2 : U32))

# Where glyph g's data starts in the file.
def glyph_start(+f: Font, +g: U32) -> U32:
  Font{_, _, _, _, _, _, _, _, _, _, glyf, _, _, _} = f
  (glyf + loca_at(f, g) : U32)

# How long glyph g's data is: 0 for an empty glyph (a space), an id past the glyph count, or a place
# in loca that does not lie inside glyf.
def glyph_len(+f: Font, +g: U32) -> U32:
  Font{_, _, _, _, _, glyphs, _, _, _, _, _, glen, _, _} = f
  +a = loca_at(f, g)
  +b = loca_at(f, (g + 1 : U32))
  pick(((g < glyphs : U32) && (a <= b : U32) && (b <= glen : U32)), (b - a : U32), 0)

def bbox.at(empty: Bool, +d: Data8, +at: U32) -> Box:
  match empty:
    case True{}:
      Box{0, 0, 0, 0}
    case False{}:
      Box{s16(u16(d, (at + 2 : U32))), s16(u16(d, (at + 4 : U32))), s16(u16(d, (at + 6 : U32))),
        s16(u16(d, (at + 8 : U32)))}

# Glyph g's box; an empty glyph (a space) has the box 0, 0, 0, 0.
def bbox(+f: Font, +g: U32) -> Box:
  bbox.at((glyph_len(f, g) < 10 : U32), data(f), glyph_start(f, g))

def rev(-A: Data, xs: List<&2, A>, acc: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      acc
    case Con{x, rest}:
      rev(A, rest, x <> acc)

def cat(-A: Data, xs: List<&2, A>, ys: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(A, rest, ys)

# n big-endian 16-bit fields from `at`, in order (a simple glyph's contour ends).
def u16s(n: Nat, +d: Data8, +at: U32) -> List<&2, U32>:
  match n:
    case 0n:
      Nil{}
    case 1n+k:
      u16(d, at) <> u16s(k, d, (at + 2 : U32))

def last(xs: List<&2, U32>, +x: U32) -> U32:
  match xs:
    case Nil{}:
      x
    case Con{y, rest}:
      last(rest, y)

# The flags of n points from `at`, a repeated flag (bit 3, then a count) written out, in reverse.
# `fresh` says whether the next flag is read from the file (else `f` is repeated `rep` more times).
def flags.go(n: Nat, fresh: Bool, +d: Data8, +at: U32, +rep: U32, +f: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match n fresh:
    case 0n _:
      acc
    case 1n+k False{}:
      flags.go(k, U32.is_eq(rep, 1), d, at, (rep - 1 : U32), f, f <> acc)
    case 1n+k True{}:
      +g = u8(d, at)
      +more = U32.is_ne((g .&. 8 : U32), 0)
      +r = pick(more, u8(d, (at + 1 : U32)), 0)
      flags.go(k, U32.is_eq(r, 0), d, (at + pick(more, 2, 1) : U32), r, g, g <> acc)

# Where the flags of n points from `at` end (the same walk as `flags.go`).
def flags.stop(n: Nat, fresh: Bool, +d: Data8, +at: U32, +rep: U32) -> U32:
  match n fresh:
    case 0n _:
      at
    case 1n+k False{}:
      flags.stop(k, U32.is_eq(rep, 1), d, at, (rep - 1 : U32))
    case 1n+k True{}:
      +more = U32.is_ne((u8(d, at) .&. 8 : U32), 0)
      +r = pick(more, u8(d, (at + 1 : U32)), 0)
      flags.stop(k, U32.is_eq(r, 0), d, (at + pick(more, 2, 1) : U32), r)

# How many bytes a coordinate takes by its flag: one when `short`, none when `same` (no change), else
# two.
def width(+f: U32, +short_bit: U32, +same_bit: U32) -> U32:
  pick(U32.is_ne((f .&. short_bit : U32), 0), 1, pick(U32.is_ne((f .&. same_bit : U32), 0), 0, 2))

# Where the xs end and the ys start: the flags in order, each adding its x's width.
def skip(fs: List<&2, U32>, +at: U32) -> U32:
  match fs:
    case Nil{}:
      at
    case Con{f, rest}:
      skip(rest, (at + width(f, 2, 16) : U32))

# A coordinate's change by its flag: `short` is one byte (`same` then says it is positive), else
# `same` means no change and otherwise a signed 16-bit field follows.
def delta(short: Bool, same: Bool, +d: Data8, +at: U32) -> U32:
  match short same:
    case True{} True{}:
      u8(d, at)
    case True{} False{}:
      (0 - u8(d, at) : U32)
    case False{} True{}:
      0
    case False{} False{}:
      s16(u16(d, at))

# The coordinates (x with flag bits 1 and 4, y with bits 2 and 5) for the flags in order, each the
# one before plus its change, in reverse.
def coords(fs: List<&2, U32>, +d: Data8, +at: U32, +short_bit: U32, +same_bit: U32, +v: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match fs:
    case Nil{}:
      acc
    case Con{+f, rest}:
      +nv = (v + delta(U32.is_ne((f .&. short_bit : U32), 0), U32.is_ne((f .&. same_bit : U32), 0), d, at) : U32)
      coords(rest, d, (at + width(f, short_bit, same_bit) : U32), short_bit, same_bit, nv, nv <> acc)

# Points from flags, xs and ys all in reverse, put back in order.
def zip(fs: List<&2, U32>, xs: List<&2, U32>, ys: List<&2, U32>, acc: List<&2, Pt>) -> List<&2, Pt>:
  match fs xs ys:
    case Con{f, fr} Con{x, xr} Con{y, yr}:
      zip(fr, xr, yr, Pt{x, y, U32.is_ne((f .&. 1 : U32), 0)} <> acc)
    case _ _ _:
      acc

# Whether a list of contour ends starts with i.
def ends_at(es: List<&2, U32>, +i: U32) -> Bool:
  match es:
    case Nil{}:
      False{}
    case Con{e, rest}:
      U32.is_eq(e, i)

def tail(es: List<&2, U32>) -> List<&2, U32>:
  match es:
    case Nil{}:
      Nil{}
    case Con{e, rest}:
      rest

# The points cut into contours: point i closes a contour when it is the next contour end (`close`).
# `cur` gathers the open contour in reverse.
def split(ps: List<&2, Pt>, close: Bool, +es: List<&2, U32>, +i: U32, cur: List<&2, Pt>, out: List<&2, List<&2, Pt>>) -> List<&2, List<&2, Pt>>:
  match ps close:
    case Nil{} _:
      rev(List<&2, Pt>, out, Nil{})
    case Con{p, rest} True{}:
      +more = tail(es)
      split(rest, ends_at(more, (i + 1 : U32)), more, (i + 1 : U32), Nil{}, rev(Pt, p <> cur, Nil{}) <> out)
    case Con{p, rest} False{}:
      split(rest, ends_at(es, (i + 1 : U32)), es, (i + 1 : U32), p <> cur, out)

def simple.go(+d: Data8, +ends: List<&2, U32>, +frev: List<&2, U32>, +at: U32) -> List<&2, List<&2, Pt>>:
  +fs = rev(U32, frev, Nil{})
  +pts = zip(frev, coords(fs, d, at, 2, 16, 0, Nil{}), coords(fs, d, skip(fs, at), 4, 32, 0, Nil{}), Nil{})
  split(pts, ends_at(ends, 0), ends, 0, Nil{}, Nil{})

# How many points a simple glyph of n contours at `at`, `len` bytes long, draws: 0 when its contour
# ends do not fit in its bytes or it claims more points than it has bytes.
def simple.points(+d: Data8, +at: U32, +len: U32, +n: U32) -> U32:
  +fit = (12 + 2 * n <= len : U32)
  +p = (u16(d, (at + 8 + 2 * n : U32)) + 1 : U32)
  pick((fit && (p <= len : U32) && (n > 0 : U32)), p, 0)

def simple.at(ok: Bool, +d: Data8, +at: U32, +n: U32, +points: U32) -> List<&2, List<&2, Pt>>:
  match ok:
    case False{}:
      Nil{}
    case True{}:
      +ends = u16s(U32.to_nat(n), d, (at + 10 : U32))
      +code = (at + 10 + 2 * n : U32)
      +fat = (code + 2 + u16(d, code) : U32)
      +frev = flags.go(U32.to_nat(points), True{}, d, fat, 0, 0, Nil{})
      simple.go(d, ends, frev, flags.stop(U32.to_nat(points), True{}, d, fat, 0))

# A simple glyph's contours of points: from `at`, n contour ends, the instructions (skipped), the
# flags, the xs, the ys. Nothing when its counts do not fit in its `len` bytes.
def simple(+d: Data8, +at: U32, +len: U32, +n: U32) -> List<&2, List<&2, Pt>>:
  +points = simple.points(d, at, len, n)
  simple.at(U32.is_ne(points, 0), d, at, n, points)

# ---------- Composite glyphs ----------

# Where a part of a composite glyph goes: its matrix (xx, yx, xy, yy; 16384 is one) and its offset.
type Place is Data:
  Place{xx: U32, yx: U32, xy: U32, yy: U32, dx: U32, dy: U32}

def place.pt(+m: Place, p: Pt) -> Pt:
  Place{xx, yx, xy, yy, dx, dy} = m
  Pt{+x, +y, on} = p
  Pt{(over14((xx * x + xy * y : U32)) + dx : U32), (over14((yx * x + yy * y : U32)) + dy : U32), on}

def place.contour(+m: Place, ps: List<&2, Pt>) -> List<&2, Pt>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, rest}:
      place.pt(m, p) <> place.contour(m, rest)

def place(+m: Place, cs: List<&2, List<&2, Pt>>) -> List<&2, List<&2, Pt>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      place.contour(m, c) <> place(m, rest)

# A part record at `at`: its flags, its glyph, where it goes, and where the next record starts.

# Where each place, innermost first, moves the contours.
def place.all(ms: List<&2, Place>, cs: List<&2, List<&2, Pt>>) -> List<&2, List<&2, Pt>>:
  match ms:
    case Nil{}:
      cs
    case Con{m, rest}:
      place.all(rest, place(m, cs))

# A part record at `at`: its flags, its glyph, where it goes, and where the next record starts.
type Part is Data:
  Part{flags: U32, glyph: U32, place: Place, next: U32}

# A part's matrix after its arguments (from `at`): a 2 by 2 (flag bit 7), x and y scales (bit 6),
# one scale (bit 3), or none.
def part.of(four: Bool, two: Bool, one: Bool, +flags: U32, +g: U32, +d: Data8, +at: U32, +dx: U32, +dy: U32) -> Part:
  match four two one:
    case True{} _ _:
      Part{flags, g, Place{s16(u16(d, at)), s16(u16(d, (at + 2 : U32))), s16(u16(d, (at + 4 : U32))),
        s16(u16(d, (at + 6 : U32))), dx, dy}, (at + 8 : U32)}
    case False{} True{} _:
      Part{flags, g, Place{s16(u16(d, at)), 0, 0, s16(u16(d, (at + 2 : U32))), dx, dy}, (at + 4 : U32)}
    case False{} False{} True{}:
      +a = s16(u16(d, at))
      Part{flags, g, Place{a, 0, 0, a, dx, dy}, (at + 2 : U32)}
    case False{} False{} False{}:
      Part{flags, g, Place{16384, 0, 0, 16384, dx, dy}, at}

# A part's offset from an argument: the argument itself when the part is placed by offset (flag bit
# 1); when it is placed by matching points instead, 0 (the part goes at 0, 0; see the limits).
def part.offset(xy: Bool, +v: U32) -> U32:
  match xy:
    case True{}:
      v
    case False{}:
      0

# The part record at `at`. Its arguments are words (flag bit 0) or bytes.
def part(+d: Data8, +at: U32) -> Part:
  +flags = u16(d, at)
  +words = U32.is_ne((flags .&. 1 : U32), 0)
  +xy = U32.is_ne((flags .&. 2 : U32), 0)
  part.of(U32.is_ne((flags .&. 128 : U32), 0), U32.is_ne((flags .&. 64 : U32), 0),
    U32.is_ne((flags .&. 8 : U32), 0), flags, u16(d, (at + 2 : U32)), d,
    (at + pick(words, 8, 6) : U32),
    part.offset(xy, pick(words, s16(u16(d, (at + 4 : U32))), s8(u8(d, (at + 4 : U32))))),
    part.offset(xy, pick(words, s16(u16(d, (at + 6 : U32))), s8(u8(d, (at + 5 : U32))))))

def part_next(+p: Part) -> U32:
  Part{_, _, _, next} = p
  next

def part_more(+p: Part) -> Bool:
  Part{flags, _, _, _} = p
  U32.is_ne((flags .&. 32 : U32), 0)

# The part records of a composite glyph from `at`, while each says another follows (bit 5) and the
# next starts before the glyph's `end`; at most n.
def parts.go(n: Nat, more: Bool, +d: Data8, +at: U32, +end: U32) -> List<&2, Part>:
  match n more:
    case 1n+k True{}:
      +p = part(d, at)
      p <> parts.go(k, (part_more(p) && (part_next(p) + 4 <= end : U32)), d, part_next(p), end)
    case _ _:
      Nil{}

# A glyph waiting to be opened: its id, how deep in parts it is, where its parts put it (innermost
# first).
type It is Data:
  It{g: U32, depth: U32, places: List<&2, Place>}

# A simple glyph to draw: where its data starts, its length, its contour count, its places.
type Leaf is Data:
  Leaf{at: U32, len: U32, n: U32, places: List<&2, Place>}

def its(ps: List<&2, Part>, +depth: U32, +places: List<&2, Place>, rest: List<&2, It>) -> List<&2, It>:
  match ps:
    case Nil{}:
      rest
    case Con{p, more}:
      Part{_, g, m, _} = p
      It{g, depth, m <> places} <> its(more, depth, places, rest)

# The stack after a composite glyph at `at` is opened (`open`): its parts first, in order.
def push(open: Bool, +d: Data8, +at: U32, +len: U32, +depth: U32, +places: List<&2, Place>, rest: List<&2, It>) -> List<&2, It>:
  match open:
    case True{}:
      its(parts.go(64n, (14 <= len : U32), d, (at + 10 : U32), (at + len : U32)), (depth + 1 : U32), places, rest)
    case False{}:
      rest

def emit(simple: Bool, +at: U32, +len: U32, +n: U32, +places: List<&2, Place>, out: List<&2, Leaf>) -> List<&2, Leaf>:
  match simple:
    case True{}:
      Leaf{at, len, n, places} <> out
    case False{}:
      out

# The simple glyphs a glyph is drawn from, parts opened depth first in order: a composite deeper than
# 7 parts is dropped, and None when more than `fuel` (256) glyphs would be visited.
def expand(fuel: Nat, stack: List<&2, It>, +f: Font, out: List<&2, Leaf>) -> Maybe<&2, List<&2, Leaf>>:
  match fuel stack:
    case _ Nil{}:
      Some{rev(Leaf, out, Nil{})}
    case 0n _:
      None{}
    case 1n+k Con{It{+g, +depth, +places}, rest}:
      +at = glyph_start(f, g)
      +len = glyph_len(f, g)
      +n = pick((len >= 10 : U32), s16(u16(data(f), at)), 0)
      +simple = (U32.is_ne(n, 0) && Bool.not(is_neg(n)))
      expand(k, push((is_neg(n) && (depth < 7 : U32)), data(f), at, len, depth, places, rest), f,
        emit(simple, at, len, n, places, out))

def total(ls: List<&2, Leaf>, +d: Data8, +n: U32) -> U32:
  match ls:
    case Nil{}:
      n
    case Con{l, rest}:
      Leaf{at, len, c, _} = l
      total(rest, d, U32.min((n + simple.points(d, at, len, c) : U32), 4294967295))

def draw(ls: List<&2, Leaf>, +d: Data8) -> List<&2, List<&2, Pt>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      Leaf{at, len, n, places} = l
      cat(List<&2, Pt>, place.all(places, simple(d, at, len, n)), draw(rest, d))

def points.ok(ok: Bool, +d: Data8, ls: List<&2, Leaf>) -> List<&2, List<&2, Pt>>:
  match ok:
    case True{}:
      draw(ls, d)
    case False{}:
      Nil{}

def points.of(+d: Data8, m: Maybe<&2, List<&2, Leaf>>) -> List<&2, List<&2, Pt>>:
  match m:
    case None{}:
      Nil{}
    case Some{+ls}:
      points.ok((total(ls, d, 0) <= 65536 : U32), d, ls)

# Glyph g's contours as points (on the curve or control points), composites opened, in font units.
# Empty past the limits in the header (256 glyphs visited, 65,536 points).
def points(+f: Font, +g: U32) -> List<&2, List<&2, Pt>>:
  points.of(data(f), expand(256n, [It{g, 0, Nil{}}], f, Nil{}))

# ---------- Contours as curves ----------

# The piece that ends at q (on the curve or not) after the pen at p, with a control point c pending
# when `has`: two control points in a row have an on-curve point implied halfway between them.
def piece(on: Bool, has: Bool, +px: U32, +py: U32, +cx: U32, +cy: U32, +qx: U32, +qy: U32, acc: List<&2, Curve>) -> List<&2, Curve>:
  match on has:
    case True{} True{}:
      Quad{px, py, cx, cy, qx, qy} <> acc
    case True{} False{}:
      Line{px, py, qx, qy} <> acc
    case False{} True{}:
      Quad{px, py, cx, cy, half((cx + qx : U32)), half((cy + qy : U32))} <> acc
    case False{} False{}:
      acc

# Where the pen is after q: at q when it is on the curve, at the implied point after a pending
# control point, else where it was.
def pen(on: Bool, has: Bool, +p: U32, +c: U32, +q: U32) -> U32:
  match on has:
    case True{} _:
      q
    case False{} True{}:
      half((c + q : U32))
    case False{} False{}:
      p

# The pieces through a contour's points after its start s, then the piece back to s, in reverse.
def walk(ps: List<&2, Pt>, +sx: U32, +sy: U32, +px: U32, +py: U32, +has: Bool, +cx: U32, +cy: U32, acc: List<&2, Curve>) -> List<&2, Curve>:
  match ps:
    case Nil{}:
      piece(True{}, has, px, py, cx, cy, sx, sy, acc)
    case Con{p, rest}:
      Pt{+qx, +qy, +on} = p
      walk(rest, sx, sy, pen(on, has, px, cx, qx), pen(on, has, py, cy, qy), Bool.not(on), qx, qy,
        piece(on, has, px, py, cx, cy, qx, qy, acc))

def lastp(ps: List<&2, Pt>, +p: Pt) -> Pt:
  match ps:
    case Nil{}:
      p
    case Con{q, rest}:
      lastp(rest, q)

def init(ps: List<&2, Pt>) -> List<&2, Pt>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, rest}:
      match rest:
        case Nil{}:
          Nil{}
        case Con{q, more}:
          p <> init(q <> more)

def tail_pts(ps: List<&2, Pt>) -> List<&2, Pt>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, rest}:
      rest

# A contour started on the curve: at its first point when on the curve, else at its last, else (every
# point a control point) halfway between its last and its first.
def start(first_on: Bool, last_on: Bool, +ps: List<&2, Pt>, +fx: U32, +fy: U32, +lx: U32, +ly: U32) -> List<&2, Curve>:
  match first_on last_on:
    case True{} _:
      rev(Curve, walk(tail_pts(ps), fx, fy, fx, fy, False{}, 0, 0, Nil{}), Nil{})
    case False{} True{}:
      rev(Curve, walk(init(ps), lx, ly, lx, ly, False{}, 0, 0, Nil{}), Nil{})
    case False{} False{}:
      +mx = half((lx + fx : U32))
      +my = half((ly + fy : U32))
      rev(Curve, walk(ps, mx, my, mx, my, False{}, 0, 0, Nil{}), Nil{})

def contour.of(+ps: List<&2, Pt>, first: Pt, final: Pt) -> List<&2, Curve>:
  Pt{fx, fy, fon} = first
  Pt{lx, ly, lon} = final
  start(fon, lon, ps, fx, fy, lx, ly)

# One contour's points as a closed run of lines and quadratic curves.
def contour(ps: List<&2, Pt>) -> List<&2, Curve>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{+first, +rest}:
      contour.of(first <> rest, first, lastp(rest, first))

def curves(cs: List<&2, List<&2, Pt>>) -> List<&2, List<&2, Curve>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      contour(c) <> curves(rest)


# Glyph g's outline: closed contours of lines and quadratic curves in font units, y up from the
# baseline, x from the pen's place. Filled by the nonzero rule, as TrueType asks.
def outline(+f: Font, +g: U32) -> List<&2, List<&2, Curve>>:
  curves(points(f, g))
