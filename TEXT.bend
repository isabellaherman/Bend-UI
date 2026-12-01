# Text: how the native layout sets a paragraph. A paragraph is a list of runs (each in one face and
# size, from a `text`, a `flow`'s spans or a field's value); `measure` reads it once and `lines` breaks
# it into lines for a width. Every measure is a whole number of 1/64 pixel from `Face.advance`, summed,
# so what is measured is exactly what `Face.run` paints; a width in pixels is rounded up once, where a
# line or a box is sized.
#
# The fonts: every entry point takes the loaded `Face.Fonts` (the app reads them once with
# `Face.read`; laws use `Face.law_fonts()`), and a measured paragraph keeps them in an `Fbox` for
# breaking and for the caret. `adv` and `adv.j` are the one place TEXT asks FACE for a width. FACE
# decides what a character it has no glyph for does (no room, a space's room or the replacement, see
# FACE.bend); TEXT never breaks there for that reason: a character that takes no room is not a break
# opportunity. Tabs are TEXT's (below).
#
# The two steps and what they cost (n characters, t tokens, l lines):
# - `measure` walks the characters once, with one `Face.advance` per character, and groups them into
#   tokens: words (glued pieces, one per run they cross, with their width), spaces and line breaks.
#   It also gives the min-content width (the widest word, or what the mode says) and the max-content
#   width (the widest line unwrapped) for free. O(n).
# - `lines` walks the tokens once and places them greedily: a word goes on the line if it fits, else
#   it starts the next one. It never walks a string again, except a word wider than a whole line in a
#   mode that breaks it anywhere (its characters are measured again, once) and the one cut of an
#   ellipsis. Lines and their pieces are built in reverse and turned around once. O(t + l).
# So a text laid out at several widths (a row sharing space, a window resized) is measured once.
# - `caret_at` and `index_at` walk the lines to one line, then the characters of one piece. O(l + n of
#   that piece).
#
# The modes (VIEW.bend's Wrap), as CSS's white-space reads them, five questions (`Mode`):
#   keep: spaces are kept as written (pre, pre_wrap, a field); else a run of spaces, tabs and (where
#         newlines do not break) newlines is one space, dropped at the start of the text.
#   nl: a newline breaks the line (pre, pre_wrap, a field of several lines); elsewhere it is a space,
#       as CSS's `white-space: normal` and `nowrap` collapse it.
#   wrap: the text breaks after spaces when a line is full (wrap, pre_wrap, break_any).
#   split: a word wider than the line breaks between any two characters (break_any; a field of several
#         lines). In `wrap` and `pre_wrap` such a word stays whole and overflows, as VIEW.bend says.
#   cut: one line, ended by "…" (U+2026) when the text does not fit (ellipsis).
#
#   VIEW      keep  nl  wrap  split  cut    CSS
#   wrap      -     -   yes   -      -      white-space: normal
#   nowrap    -     -   -     -      -      white-space: nowrap (one line)
#   ellipsis  -     -   -     -      yes    nowrap + text-overflow: ellipsis (one line)
#   pre       yes   yes -     -      -      white-space: pre
#   pre_wrap  yes   yes yes   -      -      white-space: pre-wrap
#   break_any -     -   yes   yes    -      normal + overflow-wrap: anywhere
#   pre_wrap_any yes yes yes  yes    -      pre-wrap + overflow-wrap: anywhere (a field of several
#                                           lines' mode, but a final newline makes no empty line)
#   field 1   yes   -   -     -      -      an input: a newline in its value shows as a space
#   field n   yes   yes yes   yes    -      a textarea
#
# So a text's own line breaks show only in pre and pre_wrap: a chat message that keeps its line
# breaks is set in pre_wrap (or written as one node per line).
# Spaces at the end of a wrapped line hang: they take no room, and the line's width leaves them out.
# Where spaces are kept, a line may also break after them when the next word does not fit (CSS
# pre-wrap), even if the line holds no word yet.
# A tab where spaces are kept moves the pen to the next multiple of 8 spaces from the start of its
# line box (CSS tab-size: 8; on a wrapped pre_wrap line, from that line's start); elsewhere it is a
# space.
# Where spaces are kept, spaces at a line's end count in its width (pre, a one-line field: CSS counts
# them there; in pre_wrap they hang).
# An empty text has no line and no height (as an empty text in CSS); a field still shows one line. A
# text of white space alone has no line either where spaces fold (wrap, nowrap, break_any, ellipsis).
# A block in pre or pre_wrap ending with a newline shows no empty line after it (CSS); a field of
# several lines does (a textarea puts the caret there).
#
# Characters that join the one before them (`Face.joins`: a combining mark, a skin tone, what follows
# a ZWJ, a flag's second half, a keycap) take no room. The character before is looked for in the same
# piece (one span, one word): FACE draws each fragment as one run from its start, so a mark at the
# start of a span or right after a space is measured and drawn alone, as FACE does.
#
# What one caret step is: a character and every character after it, in the same piece, that sticks to
# the one before it (`sticks`): what FACE's `joins` says takes no room (a combining mark U+0300..036F,
# a skin tone after an emoji, a flag's second half, a keycap U+20E3), and also, whatever FACE draws, a
# ZWJ (U+200D), a variation selector (U+FE00..FE0F, U+E0100..E01EF) and any character after a ZWJ. So
# "👨‍👩‍👧", "1️⃣" and "❤️" are one step each. A line break (break_any, a field of several lines) never
# falls inside a step, an ellipsis cut keeps a step whole when its characters take no room, and the
# caret and a click never stop inside one (`is_stop`, `next_stop`, `prev_stop`, `index_at`). Room is
# FACE's alone: a character after a ZWJ that FACE draws (it has a glyph) moves the pen.
# This is narrower than Unicode's extended grapheme clusters: no Hangul jamo sequences, no spacing
# marks or Indic conjuncts, combining marks only in U+0300..036F, no prepend characters, CR LF is two
# steps, a skin tone sticks only after a character drawn as the replacement, every regional indicator
# after one sticks (four in a row are one step, not two flags), and a step never crosses a span.
#
# Caret functions (`caret_at`, `index_at`, `index_back`, the stops) are defined for fields, which
# never use the ellipsis mode. On a paragraph cut by an ellipsis they still answer: `index_at` gives at
# most the first hidden index (a click on the "…"), `caret_at` of a hidden index is the end of the
# line after the "…", and every hidden index counts as a stop.
#
# Indexes: a character index counts code points from the start of the whole paragraph (all runs). A
# caret "before index i" sits between characters i - 1 and i. At a soft break (a wrap) the index at
# the end of one line is also the start of the next: `back` says which (the end of the line before
# when True, as a click past that line's end gives; the start of the next when False).
#
# Room around a run: `measure.padded` takes a side pad per run (a chip's padding): an empty piece of
# that width glued at the run's start and end, so it is room in the line, breaks with the run, and the
# text around keeps its spaces. A pad is never a caret stop of its own (it holds no character).
#
# The ellipsis is "…" (U+2026) when the face has it (`Face.has`; Inter and JetBrains Mono do), else
# three periods.
#
# Limits now:
# - The line height is the paragraph's: a span with a larger size sits on the same baseline grid.
# - No bidi, no hyphens, no kerning, no carriage return handling (it is a character).
# - One fallback face: a character the run's face lacks is measured and drawn from JetBrains Mono when
#   it has it (FACE.bend decides it per character in `advance`, `pens` and `run`, so TEXT's measure and
#   the paint agree by construction); a joined cluster follows its base's font; a character neither
#   has draws FACE's replacement box (an emoji sequence: one box). No other fallback (no emoji font).
# - A cluster longer than 256 joined characters is more than one caret step.

import Base
import ./FACE.bend as Face
import ./VIEW.bend as View

# ---------- Types ----------

type Mode is Data:
  Mode{keep: Bool, wrap: Bool, split: Bool, cut: Bool, nl: Bool, last: Bool}

# The face and size a run is set in. `tag` says where it came from, for the layout: 0 for plain text,
# k for the k-th span of a flow (so its color, chip and events can be found again).
type Style is Data:
  Style{tag: U32, face: Face.Face, size: U32}

type Run is Data:
  Run{style: Style, text: String}

# Characters of one style with no break inside: `at` is the index of the first, `n` how many, `w` the
# width in 1/64 px.
type Piece is Data:
  Piece{style: Style, at: U32, n: U32, text: String, w: U32}

# A word is one or more pieces glued together (a word that crosses from one span into the next), with
# its whole width. A space is one piece of spaces. A newline is the index of its character.
type Tok is Data:
  word{pieces: List<&2, Piece>, w: U32}
  space{piece: Piece}
  newline{at: U32}

# A paragraph measured: its tokens, its min-content and max-content widths in 1/64 px, how many
# characters it has, and the style of its first run (the "…" of an empty line is set in it).
type Meas is Data:
  Meas{mode: Mode, toks: List<&2, Tok>, lo: U32, hi: U32, n: U32, st0: Style, fs: Fbox}

# A piece placed on a line: `x` and `w` in 1/64 px from the line's start.
type Frag is Data:
  Frag{style: Style, at: U32, n: U32, text: String, x: U32, w: U32}

# A line: its pieces in order, its width without the spaces that hang at its end (`w`) and with them
# (`x`), both in 1/64 px, the index of its first character and the index just past its last one
# (a newline that ends it is not in it), and whether it ends at a wrap (`soft`: its end is also the
# next line's start).
type Line is Data:
  Line{frags: List<&2, Frag>, w: U32, x: U32, at: U32, end: U32, soft: Bool}

# A paragraph set: its lines, its width in pixels (the widest line, rounded up), its height (lines
# times the line height), the line height and the number of lines.
type Para is Data:
  Para{lines: List<&2, Line>, w: U32, h: U32, lh: U32, n: U32, fs: Fbox}

# The loaded fonts in a box: one word wherever it is kept or passed. FACE's `Fonts` is a wide record
# stored flat, and a native def or continuation may hold at most 247 words; a recursive datatype is
# stored as a pointer, so this one is recursive (`fmore` is never made).
type Fbox is Data:
  fbox{fonts: Face.Fonts}
  fbox0{}
  fmore{b: Fbox}

def unbox(+b: Fbox) -> Face.Fonts:
  match b:
    case fbox{f}:
      f
    case _:
      Face.law_fonts()

# ---------- Modes ----------

def mode(+w: View.Wrap) -> Mode:
  match w:
    case View.wrap{}:
      Mode{False{}, True{}, False{}, False{}, False{}, False{}}
    case View.nowrap{}:
      Mode{False{}, False{}, False{}, False{}, False{}, False{}}
    case View.ellipsis{}:
      Mode{False{}, False{}, False{}, True{}, False{}, False{}}
    case View.pre{}:
      Mode{True{}, False{}, False{}, False{}, True{}, False{}}
    case View.pre_wrap{}:
      Mode{True{}, True{}, False{}, False{}, True{}, False{}}
    case View.break_any{}:
      Mode{False{}, True{}, True{}, False{}, False{}, False{}}
    case View.pre_wrap_any{}:
      Mode{True{}, True{}, True{}, False{}, True{}, False{}}

# A field's text: kept as typed; one line never wraps and shows a newline as a space, several lines
# break at newlines, wrap and break a long word.
def field_mode(+many: Bool) -> Mode:
  Mode{True{}, many, many, False{}, many, many}

def keeps(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      k

def wraps(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      w

def splits(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      s

def cuts(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      c

def breaks(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      n

# Whether a last empty line (after a final newline) is shown: in a field, not in a block.
def lasts(+m: Mode) -> Bool:
  match m:
    case Mode{k, w, s, c, n, l}:
      l

# Whether the spaces at a line's end take room: where spaces are kept and lines never wrap (CSS pre,
# a one-line field); elsewhere they hang.
def counts(+m: Mode) -> Bool:
  keeps(m) && Bool.not(wraps(m))

# ---------- Small helpers ----------

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

# How far character c moves the pen in a style, in 1/64 px: the one place TEXT measures. A character
# the face has no glyph for is measured here too (today the face gives it a space's width; when FACE
# exposes `has(face, cp)`, a fallback face is chosen here).
def adv(+ff: Face.Fonts, +s: Style, +c: U32) -> U32:
  match s:
    case Style{t, f, z}:
      Face.advance(ff, f, z, c)

# Whether c, after prev in the same piece (0 at a piece's start, as FACE sees a run), joins prev and
# takes no room: a combining mark, a skin tone, what follows a ZWJ, a flag's second half, a keycap.
def joins(+ff: Face.Fonts, +s: Style, +prev: U32, +c: U32) -> Bool:
  match s:
    case Style{t, f, z}:
      Face.joins(ff, f, prev, c)

# Whether c, after prev, belongs to the same caret step (see "What one caret step is" in the header):
# FACE's `joins`, or c a ZWJ (U+200D) or a variation selector (U+FE00..FE0F, U+E0100..E01EF), or prev
# a ZWJ. Room is FACE's alone (`joins`); this decides stops and where a line may not break.
def is_vs(+c: U32) -> Bool:
  ((c >= 65024 : U32) && (c <= 65039 : U32)) || ((c >= 917760 : U32) && (c <= 917999 : U32))

def sticks(+ff: Face.Fonts, +s: Style, +prev: U32, +c: U32) -> Bool:
  U32.is_eq(c, 8205) || is_vs(c) || U32.is_eq(prev, 8205) || joins(ff, s, prev, c)

# The advance of c after prev: 0 when it joins prev.
def adv.j(+ff: Face.Fonts, +s: Style, +prev: U32, +c: U32) -> U32:
  pick(U32, joins(ff, s, prev, c), 0, adv(ff, s, c))

# 1/64 px to whole pixels, rounded up.
def px_up(+w64: U32) -> U32:
  ((w64 + 63) / 64 : U32)

def ellipsis_char() -> U32:
  8230

def is_empty(+s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{h, t}:
      False{}

# What a character is to the scanner: 0 a newline that breaks, 1 a space (a newline that does not
# break and a tab where spaces fold are spaces too), 3 a tab where spaces are kept, 2 anything else.
def class(+c: U32, +nl: Bool, +keep: Bool) -> U32:
  pick(U32, U32.is_eq(c, 10), pick(U32, nl, 0, 1), pick(U32, U32.is_eq(c, 32), 1, pick(U32, U32.is_eq(c, 9), pick(U32, keep, 3, 1), 2)))

# ---------- Measure ----------

# The scanner's state, character by character.
# toks: the tokens so far, last first. word: the pieces of the open word, last first; ww their width.
# cur: the open piece's characters, last first; cw its width; cn its length; cat its first index.
# kind: 0 at the start of a line written in the text, 1 inside a word, 2 after a space.
# pos: the index of the next character. sp: the width of the spaces since the last word.
# line: the width of the line so far (up to its last word). hi: the widest line. lo: the widest word.
# mc: the widest character.
type Scan is Data:
  Scan{toks: List<&2, Tok>, word: List<&2, Piece>, ww: U32, cur: String, cw: U32, cn: U32, cat: U32, kind: U32, pos: U32, sp: U32, line: U32, hi: U32, lo: U32, mc: U32}

def scan0() -> Scan:
  Scan{Nil{}, Nil{}, 0, SNil{}, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}

# The open piece put on the open word (nothing when it is empty); the next piece starts at `pos`.
def close_piece.if(empty: Bool, +st: Style, s: Scan) -> Scan:
  match empty:
    case True{}:
      s
    case False{}:
      Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc} = s
      Scan{toks, Piece{st, cat, cn, String.reverse(cur), cw} <> wd, (ww + cw : U32), SNil{}, 0, 0, pos, kind, pos, sp, line, hi, lo, mc}

def close_piece(+st: Style, +s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      close_piece.if(is_empty(cur), st, s)

# The open word (its pieces closed first) as a token: the line grows by the spaces before it and by it.
def close_word.of(s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      Scan{word{List.reverse(&2, Piece, wd), ww} <> toks, Nil{}, 0, cur, cw, cn, cat, kind, pos, 0, (line + sp + ww : U32), hi, U32.max(lo, ww), mc}

def close_word(+st: Style, +s: Scan) -> Scan:
  close_word.of(close_piece(st, s))

# The open spaces (keep mode) as a token, when there are any.
def close_space.if(empty: Bool, +st: Style, s: Scan) -> Scan:
  match empty:
    case True{}:
      s
    case False{}:
      Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc} = s
      Scan{space{Piece{st, cat, cn, String.reverse(cur), cw}} <> toks, wd, ww, SNil{}, 0, 0, pos, kind, pos, sp, line, hi, lo, mc}

def close_space(+st: Style, +s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      close_space.if(is_empty(cur), st, s)

# Whatever is open, closed: a word or the kept spaces.
def close_open.by(+k: U32, +st: Style, +s: Scan) -> Scan:
  match k:
    case 1:
      close_word(st, s)
    case 2:
      close_space(st, s)
    case _:
      s

def close_open(+st: Style, +s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      close_open.by(kind, st, s)

def on_newline(+cnt: Bool, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      Scan{newline{pos} <> toks, wd, ww, cur, cw, cn, (pos + 1 : U32), 0, (pos + 1 : U32), 0, 0, U32.max(hi, (line + pick(U32, cnt, sp, 0) : U32)), lo, mc}

# A character appended to the open piece (`kind` says what it now is inside).
def push(+k: U32, +c: U32, +a: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      Scan{toks, wd, ww, SCon{Chr{c}, cur}, (cw + a : U32), (cn + 1 : U32), cat, k, (pos + 1 : U32), sp, line, hi, lo, U32.max(mc, a)}

# The open word closed, if a word is open (kept spaces stay open).
def end_word.by(+k: U32, +st: Style, +s: Scan) -> Scan:
  match k:
    case 1:
      close_word(st, s)
    case _:
      s

def end_word(+st: Style, +s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      end_word.by(kind, st, s)

# A space in keep mode: it joins the open spaces, and counts if a word follows.
def keep_space.of(+a: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      Scan{toks, wd, ww, cur, cw, cn, cat, kind, pos, (sp + a : U32), line, hi, lo, mc}

def keep_space(+a: U32, s: Scan) -> Scan:
  keep_space.of(a, push(2, 32, a, s))

def fold_space.put(+st: Style, +a: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      Scan{space{Piece{st, pos, 1, " ", a}} <> toks, wd, ww, cur, cw, cn, (pos + 1 : U32), 2, (pos + 1 : U32), (sp + a : U32), line, hi, lo, mc}

# A space in a collapsing mode: dropped at the start of a line or after a space, else one space token.
def fold_space.by(+k: U32, +st: Style, +a: U32, s: Scan) -> Scan:
  match k:
    case 1:
      fold_space.put(st, a, close_word(st, s))
    case _:
      Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc} = s
      Scan{toks, wd, ww, cur, cw, cn, (pos + 1 : U32), kind, (pos + 1 : U32), sp, line, hi, lo, mc}

def fold_space(+st: Style, +a: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      fold_space.by(kind, st, a, Scan{toks, wd, ww, cur, cw, cn, cat, kind, pos, sp, line, hi, lo, mc})

def on_space.keep(keep: Bool, +st: Style, +a: U32, s: Scan) -> Scan:
  match keep:
    case True{}:
      keep_space(a, end_word(st, s))
    case False{}:
      fold_space(st, a, s)

# The character before the next one in the open word's piece (0 when none: FACE measures a run from
# its start the same way).
def prev.of(+kind: U32, +cur: String) -> U32:
  match cur:
    case SCon{Chr{+c}, r}:
      pick(U32, U32.is_eq(kind, 1), c, 0)
    case SNil{}:
      0

# A character of a word: after spaces, the spaces close and a word opens at this index.
def word_char.by(+k: U32, +st: Style, +c: U32, +a: U32, s: Scan) -> Scan:
  match k:
    case 1:
      push(1, c, a, s)
    case _:
      push(1, c, a, close_space(st, s))

def word_char(+ff: Face.Fonts, +st: Style, +c: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, +cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      word_char.by(kind, st, c, adv.j(ff, st, prev.of(kind, cur), c), Scan{toks, wd, ww, cur, cw, cn, cat, kind, pos, sp, line, hi, lo, mc})

# A tab where spaces are kept: its own space token, as wide as it takes to reach the next stop.
def tab.put(+ff: Face.Fonts, +st: Style, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      +stop = (8 * adv(ff, st, 32) : U32)
      +tw = (stop - (line + sp) % U32.max(stop, 1) : U32)
      Scan{space{Piece{st, pos, 1, SCon{Chr{9}, SNil{}}, tw}} <> toks, wd, ww, cur, cw, cn, (pos + 1 : U32), 2, (pos + 1 : U32), (sp + tw : U32), line, hi, lo, mc}

def step.by(+ff: Face.Fonts, +k: U32, +st: Style, +keep: Bool, +cnt: Bool, +c: U32, s: Scan) -> Scan:
  match k:
    case 0:
      on_newline(cnt, close_open(st, s))
    case 1:
      on_space.keep(keep, st, adv(ff, st, 32), s)
    case 3:
      tab.put(ff, st, close_space(st, end_word(st, s)))
    case _:
      word_char(ff, st, c, s)

def scan(+ff: Face.Fonts, cs: String, +st: Style, +keep: Bool, +nl: Bool, +cnt: Bool, s: Scan) -> Scan:
  match cs:
    case SNil{}:
      s
    case SCon{Chr{+c}, rest}:
      scan(ff, rest, st, keep, nl, cnt, step.by(ff, class(c, nl, keep), st, keep, cnt, c, s))

# At a run's end: the open piece of a word closes (the word stays open, to glue to the next run), or
# the open spaces close.
def close_run.by(+k: U32, +st: Style, +s: Scan) -> Scan:
  match k:
    case 1:
      close_piece(st, s)
    case 2:
      close_space(st, s)
    case _:
      s

def close_run(+st: Style, +s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      close_run.by(kind, st, s)

# Each run scanned in turn; at a run's end its open piece closes (a word stays open across runs).
def scan_runs(+ff: Face.Fonts, rs: List<&2, Run>, +keep: Bool, +nl: Bool, +cnt: Bool, s: Scan) -> Scan:
  match rs:
    case Nil{}:
      s
    case Con{Run{+st, text}, rest}:
      scan_runs(ff, rest, keep, nl, cnt, close_run(st, scan(ff, text, st, keep, nl, cnt, s)))

# Room around a run (a chip's side padding), w in 1/64 px: an empty piece (no character, `n` 0) of
# that width glued into the word at the run's start and again at its end, so the text before and after
# keeps its distance and no line breaks between the pad and the run's text.
def pad.piece(+st: Style, +w: U32, s: Scan) -> Scan:
  match s:
    case Scan{toks, wd, +ww, cur, cw, cn, cat, kind, +pos, sp, line, hi, lo, mc}:
      Scan{toks, Piece{st, pos, 0, SNil{}, w} <> wd, (ww + w : U32), cur, cw, cn, pos, 1, pos, sp, line, hi, lo, mc}

def pad.add.if(none: Bool, +st: Style, +w: U32, s: Scan) -> Scan:
  match none:
    case True{}:
      s
    case False{}:
      pad.piece(st, w, close_space(st, s))

def pad.add(+st: Style, +w: U32, s: Scan) -> Scan:
  pad.add.if(U32.is_eq(w, 0), st, w, s)

def pads.head(+ps: List<&2, U32>) -> U32:
  match ps:
    case Con{p, rest}:
      p
    case Nil{}:
      0

def pads.tail(+ps: List<&2, U32>) -> List<&2, U32>:
  match ps:
    case Con{p, rest}:
      rest
    case Nil{}:
      Nil{}

def scan_runs.p(+ff: Face.Fonts, rs: List<&2, Run>, +ps: List<&2, U32>, +keep: Bool, +nl: Bool, +cnt: Bool, s: Scan) -> Scan:
  match rs:
    case Nil{}:
      s
    case Con{Run{+st, text}, rest}:
      +p = pads.head(ps)
      scan_runs.p(ff, rest, pads.tail(ps), keep, nl, cnt, pad.add(st, p, close_run(st, scan(ff, text, st, keep, nl, cnt, pad.add(st, p, s)))))

def meas.lo(+m: Mode, +wd: U32, +ch: U32, +ln: U32) -> U32:
  pick(U32, cuts(m), 0, pick(U32, splits(m), ch, pick(U32, wraps(m), wd, ln)))

def meas.end(+ff: Face.Fonts, +m: Mode, +st0: Style, s: Scan) -> Meas:
  match s:
    case Scan{toks, wd, +ww, cur, +cw, +cn, +cat, +kind, +pos, +sp, +line, +hi, +lo, +mc}:
      +top = U32.max(hi, (line + pick(U32, counts(m), sp, 0) : U32))
      Meas{m, List.reverse(&2, Tok, toks), meas.lo(m, lo, mc, top), top, pos, st0, fbox{ff}}

def dummy_style() -> Style:
  Style{0, Face.regular(), 0}

def first_style(+rs: List<&2, Run>) -> Style:
  match rs:
    case Con{Run{st, t}, rest}:
      st
    case _:
      dummy_style()

# A paragraph measured once, in a mode, with the loaded fonts (kept in the result, for breaking it
# and for the caret).
def measure(+ff: Face.Fonts, +m: Mode, +rs: List<&2, Run>) -> Meas:
  meas.end(ff, m, first_style(rs), close_open(dummy_style(), scan_runs(ff, rs, keeps(m), breaks(m), counts(m), scan0())))

# As `measure`, with room around runs: `pads` gives each run's side pad in 1/64 px, in order (0 or
# missing: none). A flow's chip spans are measured so (LAYOUT.bend).
def measure.padded(+ff: Face.Fonts, +m: Mode, +rs: List<&2, Run>, +pads: List<&2, U32>) -> Meas:
  meas.end(ff, m, first_style(rs), close_open(dummy_style(), scan_runs.p(ff, rs, pads, keeps(m), breaks(m), counts(m), scan0())))

# One text in one style.
def measure1(+ff: Face.Fonts, +m: Mode, +st: Style, s: String) -> Meas:
  measure(ff, m, [Run{st, s}])

# The min-content and max-content widths in whole pixels: the narrowest a box can make the text
# (the widest word, or what the mode allows), and its width on lines that never wrap.
def min_px(+m: Meas) -> U32:
  match m:
    case Meas{md, toks, lo, hi, n, s0, f}:
      px_up(lo)

def max_px(+m: Meas) -> U32:
  match m:
    case Meas{md, toks, lo, hi, n, s0, f}:
      px_up(hi)

# ---------- Lines ----------

# The breaker's state: the lines done (last first), the open line's pieces (last first), its pen
# position `x` and width up to its last word `w` (1/64 px), its first index, whether it holds a word,
# how many lines are done and the widest of them in pixels.
type Brk is Data:
  Brk{done: List<&2, Line>, frags: List<&2, Frag>, x: U32, w: U32, at: U32, has: Bool, n: U32, wmax: U32}

def brk0() -> Brk:
  Brk{Nil{}, Nil{}, 0, 0, 0, False{}, 0, 0}

# The open line closed at `end`; the next one starts at `next`.
def finish.as(+end: U32, +next: U32, +soft: Bool, +cnt: Bool, b: Brk) -> Brk:
  match b:
    case Brk{done, frags, +x, +w0, at, has, n, wmax}:
      +w = pick(U32, cnt, x, w0)
      Brk{Line{List.reverse(&2, Frag, frags), w, x, at, end, soft} <> done, Nil{}, 0, 0, next, False{}, (n + 1 : U32), U32.max(wmax, px_up(w))}

# The open line closed at `end`; the next one starts at `next`. (Where trailing spaces count, the
# line's width is its pen, spaces included: `finish.as`.)
def finish(+end: U32, +next: U32, +soft: Bool, b: Brk) -> Brk:
  finish.as(end, next, soft, False{}, b)

# A piece put at the pen. A word moves the line's width with it; a space only the pen.
def is_tab1(+s: String) -> Bool:
  match s:
    case SCon{Chr{9}, rest}:
      True{}
    case _:
      False{}

def put(+p: Piece, +is_word: Bool, b: Brk) -> Brk:
  match p b:
    case Piece{st, at, k, text, +pw} Brk{done, frags, +x, w, la, has, n, wmax}:
      +nx = (x + pw : U32)
      Brk{done, Frag{st, at, k, text, x, pw} <> frags, nx, pick(U32, is_word, nx, w), la, has || is_word, n, wmax}

def put_all(ps: List<&2, Piece>, b: Brk) -> Brk:
  match ps:
    case Nil{}:
      b
    case Con{p, rest}:
      put_all(rest, put(p, True{}, b))

# A word broken anywhere: its characters fill the line, and the next line starts at the first one
# that does not fit. `cur` is the open fragment's characters (last first), from index `fat`, `fx` its
# pen position, `fw` its width.
type Cut is Data:
  Cut{b: Brk, cur: String, cn: U32, fat: U32, fx: U32, fw: U32}

def Cut.b(c: Cut) -> Brk:
  match c:
    case Cut{b, cur, cn, fat, fx, fw}:
      b

def cut.flush.if(empty: Bool, +st: Style, c: Cut) -> Brk:
  match empty:
    case True{}:
      Cut.b(c)
    case False{}:
      Cut{b, cur, cn, fat, fx, fw} = c
      put(Piece{st, fat, cn, String.reverse(cur), fw}, True{}, b)

def cut.flush(+st: Style, +c: Cut) -> Brk:
  match c:
    case Cut{b, cur, cn, fat, fx, fw}:
      cut.flush.if(is_empty(cur), st, c)

def brk.x(+b: Brk) -> U32:
  match b:
    case Brk{done, frags, x, w, at, has, n, wmax}:
      x

def brk.has(+b: Brk) -> Bool:
  match b:
    case Brk{done, frags, x, w, at, has, n, wmax}:
      has

def cut.char.if(full: Bool, +st: Style, +c: U32, +a: U32, +i: U32, +cs: Cut) -> Cut:
  match full:
    case True{}:
      +b = finish(i, i, True{}, cut.flush(st, cs))
      Cut{b, SCon{Chr{c}, SNil{}}, 1, i, 0, a}
    case False{}:
      Cut{b, cur, cn, fat, fx, fw} = cs
      Cut{b, SCon{Chr{c}, cur}, (cn + 1 : U32), fat, fx, (fw + a : U32)}

# Whether the line already holds something and this character would pass its end.
def cut.full(+max: U32, +a: U32, +cs: Cut) -> Bool:
  match cs:
    case Cut{b, cur, cn, fat, fx, fw}:
      (brk.has(b) || U32.is_ne(cn, 0)) && (brk.x(b) + fw + a > max : U32)

# A character that joins the one before it, or takes no room, never starts a line: it stays with the
# one before.
def cut.chars(+ff: Face.Fonts, s: String, +st: Style, +max: U32, +i: U32, +prev: U32, +cs: Cut) -> Cut:
  match s:
    case SNil{}:
      cs
    case SCon{Chr{+c}, rest}:
      +j = sticks(ff, st, prev, c)
      +a = adv.j(ff, st, prev, c)
      cut.chars(ff, rest, st, max, (i + 1 : U32), c, cut.char.if(Bool.not(j) && U32.is_ne(a, 0) && cut.full(max, a, cs), st, c, a, i, cs))

# A pad (an empty piece) is put whole, as room that moves the line's width but does not count as
# something on the line: the character after it is never broken off from it.
def put.pad(+p: Piece, b: Brk) -> Brk:
  match p b:
    case Piece{st, at, k, text, +pw} Brk{done, frags, +x, w, la, has, n, wmax}:
      +nx = (x + pw : U32)
      Brk{done, Frag{st, at, k, text, x, pw} <> frags, nx, nx, la, has, n, wmax}

def cut.piece.if(pad: Bool, +ff: Face.Fonts, +max: U32, p: Piece, +b: Brk) -> Brk:
  match pad:
    case True{}:
      put.pad(p, b)
    case False{}:
      Piece{+st, +at, k, text, w} = p
      cut.flush(st, cut.chars(ff, text, st, max, at, 0, Cut{b, SNil{}, 0, at, brk.x(b), 0}))

def cut.piece(+ff: Face.Fonts, +max: U32, p: Piece, +b: Brk) -> Brk:
  match p:
    case Piece{+st, +at, +k, text, +w}:
      cut.piece.if(U32.is_eq(k, 0), ff, max, Piece{st, at, k, text, w}, b)

def split_all(+ff: Face.Fonts, ps: List<&2, Piece>, +max: U32, b: Brk) -> Brk:
  match ps:
    case Nil{}:
      b
    case Con{p, rest}:
      split_all(ff, rest, max, cut.piece(ff, max, p, b))

def first_at(+ps: List<&2, Piece>) -> U32:
  match ps:
    case Nil{}:
      0
    case Con{Piece{st, at, k, text, w}, rest}:
      at

# What to do with a word: 0 put it on this line, 1 break and put it, 2 break and split it, 3 split it
# here (the line holds no word yet).
# Where spaces are kept, a line that holds only spaces may break after them (CSS pre-wrap).
def word.action(+m: Mode, +max: U32, +w: U32, +b: Brk) -> U32:
  +fits = (brk.x(b) + w <= max : U32)
  +wide = (w > max : U32)
  +full = brk.has(b) || (keeps(m) && (brk.x(b) > 0 : U32))
  pick(U32, Bool.not(wraps(m)) || fits, 0,
    pick(U32, full, pick(U32, splits(m) && wide, 2, 1), pick(U32, splits(m), 3, 0)))

def word.by(+ff: Face.Fonts, +k: U32, +max: U32, +ps: List<&2, Piece>, +b: Brk) -> Brk:
  match k:
    case 0:
      put_all(ps, b)
    case 1:
      put_all(ps, finish(first_at(ps), first_at(ps), True{}, b))
    case 2:
      split_all(ff, ps, max, finish(first_at(ps), first_at(ps), True{}, b))
    case _:
      split_all(ff, ps, max, b)

# A tab where spaces are kept is as wide as it takes, from where it is on its line, to the next stop
# of 8 spaces (on a wrapped line: from the line box's start, as CSS does).
def tab.at(+ff: Face.Fonts, +p: Piece, +x: U32) -> Piece:
  match p:
    case Piece{+st, at, n, +text, w}:
      +stop = U32.max((8 * adv(ff, st, 32) : U32), 1)
      Piece{st, at, n, text, pick(U32, is_tab1(text), (stop - x % stop : U32), w)}

def on_tok(+ff: Face.Fonts, +m: Mode, +max: U32, +t: Tok, +b: Brk) -> Brk:
  match t:
    case word{ps, w}:
      word.by(ff, word.action(m, max, w, b), max, ps, b)
    case space{p}:
      put(tab.at(ff, p, brk.x(b)), False{}, b)
    case newline{at}:
      finish.as(at, (at + 1 : U32), False{}, counts(m), b)

def brk(+ff: Face.Fonts, ts: List<&2, Tok>, +m: Mode, +max: U32, b: Brk) -> Brk:
  match ts:
    case Nil{}:
      b
    case Con{t, rest}:
      brk(ff, rest, m, max, on_tok(ff, m, max, t, b))


# ---------- Ellipsis ----------

def frag(+st: Style, +at: U32, +k: U32, +text: String, +x: U32, +w: U32) -> Frag:
  Frag{st, at, k, text, x, w}

# "…" when the face has it (Inter and JetBrains Mono do), else three periods.
def ell.text(+ff: Face.Fonts, +st: Style) -> String:
  match st:
    case Style{t, +f, z}:
      pick(String, Face.has(ff, f, ellipsis_char()), SCon{Chr{ellipsis_char()}, SNil{}}, "...")

def ell.w(+ff: Face.Fonts, +st: Style, s: String) -> U32:
  match s:
    case SNil{}:
      0
    case SCon{Chr{+c}, rest}:
      (adv(ff, st, c) + ell.w(ff, st, rest) : U32)

def ell.frag(+ff: Face.Fonts, +st: Style, +at: U32, +x: U32) -> Frag:
  Frag{st, at, 0, ell.text(ff, st), x, ell.w(ff, st, ell.text(ff, st))}

# The characters of a text that fit before `max` from the pen x (1/64 px): their count, the pen after
# them, and the characters, last first. `stop` says the character before did not fit.
# A character that joins the one kept before it takes no room, so it is kept with it.
def fit(+ff: Face.Fonts, s: String, +st: Style, +max: U32, +x: U32, +k: U32, +prev: U32, +acc: String, stop: Bool) -> U32 & U32 & String:
  match s stop:
    case _ True{}:
      (k, x, acc)
    case SNil{} False{}:
      (k, x, acc)
    case SCon{Chr{+c}, rest} False{}:
      +a = adv.j(ff, st, prev, c)
      +ok = (x + a <= max : U32)
      fit(ff, rest, st, max, pick(U32, ok, (x + a : U32), x), pick(U32, ok, (k + 1 : U32), k), c, pick(String, ok, SCon{Chr{c}, acc}, acc), Bool.not(ok))

# The part of a fragment that fits, then the "…".
def cut.part(+ff: Face.Fonts, +st: Style, +at: U32, +x: U32, r: U32 & U32 & String, acc: List<&2, Frag>) -> List<&2, Frag>:
  match r:
    case (+k, (+end, chars)):
      ell.frag(ff, st, (at + k : U32), end) <> frag(st, at, k, String.reverse(chars), x, (end - x : U32)) <> acc

def cut.one(+ff: Face.Fonts, whole: Bool, +st: Style, +at: U32, +k: U32, +text: String, +x: U32, +w: U32, +ew: U32, +max: U32, acc: List<&2, Frag>) -> List<&2, Frag>:
  match whole:
    case True{}:
      frag(st, at, k, text, x, w) <> acc
    case False{}:
      cut.part(ff, st, at, x, fit(ff, text, st, (max - U32.min(max, ew) : U32), x, 0, 0, SNil{}, False{}), acc)

# The fragments of a line, kept while they fit with room for "…", then cut. When all of them fit (the
# text goes on past this line), "…" follows the last one.
def cut.go(+ff: Face.Fonts, fs: List<&2, Frag>, +max: U32, +lw: U32, +at: U32, +last: Style, acc: List<&2, Frag>, done: Bool) -> List<&2, Frag>:
  match fs done:
    case _ True{}:
      acc
    case Nil{} False{}:
      ell.frag(ff, last, at, lw) <> acc
    case Con{Frag{+st, +fat, +k, +text, +x, +w}, rest} False{}:
      +ew = ell.w(ff, st, ell.text(ff, st))
      +whole = (x + w + ew <= max : U32)
      cut.go(ff, rest, max, lw, (fat + k : U32), st, cut.one(ff, whole, st, fat, k, text, x, w, ew, max, acc), Bool.not(whole))

def frag.end(+fs: List<&2, Frag>) -> U32:
  match fs:
    case Nil{}:
      0
    case Con{Frag{st, at, k, text, +x, +w}, rest}:
      (x + w : U32)

def cut.line.of(+at: U32, +end: U32, +rev: List<&2, Frag>) -> Line:
  +e = frag.end(rev)
  Line{List.reverse(&2, Frag, rev), e, e, at, end, False{}}

def cut.line.if(+ff: Face.Fonts, need: Bool, +max: U32, +st0: Style, l: Line) -> Line:
  match need:
    case False{}:
      l
    case True{}:
      Line{fs, +w, x, +at, +end, sf} = l
      cut.line.of(at, end, cut.go(ff, fs, max, w, at, st0, Nil{}, False{}))

# The line of an ellipsis text: cut when it is too wide. (Its newlines are spaces, so it is one line.)
def cut.line(+ff: Face.Fonts, +max: U32, +st0: Style, +l: Line) -> Line:
  match l:
    case Line{fs, w, x, at, end, sf}:
      cut.line.if(ff, (w > max : U32), max, st0, l)

# ---------- Paragraph ----------

def line.w(+l: Line) -> U32:
  match l:
    case Line{fs, w, x, at, end, sf}:
      w

def para.cut(+ff: Face.Fonts, +lh: U32, +max: U32, +st0: Style, ls: List<&2, Line>) -> Para:
  match ls:
    case Nil{}:
      Para{Nil{}, 0, 0, lh, 0, fbox{ff}}
    case Con{l, rest}:
      +c = cut.line(ff, max, st0, l)
      Para{[c], px_up(line.w(c)), lh, lh, 1, fbox{ff}}

def line.empty_end(+l: Line, +n: U32) -> Bool:
  match l:
    case Line{fs, w, x, +at, +end, sf}:
      U32.is_eq(at, n) && U32.is_eq(end, n)

# The lines, last first, without the empty last line a final newline makes, unless it is shown (a
# field shows it; a block does not, as CSS).
def drop.last(+keep: Bool, +n: U32, +done: List<&2, Line>) -> List<&2, Line>:
  match done:
    case Con{+l, rest}:
      pick(List<&2, Line>, Bool.not(keep) && line.empty_end(l, n) && Bool.not(List.is_empty(&2, Line, rest)), rest, done)
    case _:
      done

def lines.max(ls: List<&2, Line>) -> U32:
  match ls:
    case Nil{}:
      0
    case Con{+l, rest}:
      U32.max(px_up(line.w(l)), lines.max(rest))

def para.lines(+ff: Face.Fonts, +lh: U32, +ls: List<&2, Line>) -> Para:
  +k = (U32.from_nat(List.length(&2, Line, ls)) : U32)
  Para{ls, lines.max(ls), (k * lh : U32), lh, k, fbox{ff}}

def para.of(+ff: Face.Fonts, +m: Mode, +lh: U32, +max: U32, +st0: Style, +total: U32, b: Brk) -> Para:
  match b:
    case Brk{done, frags, x, w, at, has, +n, wmax}:
      +ls = List.reverse(&2, Line, drop.last(lasts(m), total, done))
      pick(Para, cuts(m), para.cut(ff, lh, max, st0, ls), para.lines(ff, lh, ls))

def para.empty(+ff: Face.Fonts, +lh: U32) -> Para:
  Para{Nil{}, 0, 0, lh, 0, fbox{ff}}

def has_word(ts: List<&2, Tok>) -> Bool:
  match ts:
    case Nil{}:
      False{}
    case Con{word{ps, w}, rest}:
      True{}
    case Con{t, rest}:
      has_word(rest)

# A measured paragraph broken into lines no wider than `max_px` (where the mode wraps), each `lh`
# pixels tall. An empty text has no line; nor has a text of only white space where spaces fold (CSS
# makes no line box for it).
def lines(+me: Meas, +max_px: U32, +lh: U32) -> Para:
  match me:
    case Meas{+m, +toks, lo, hi, +n, +st0, +fb}:
      +ff = unbox(fb)
      pick(Para, U32.is_eq(n, 0) || (Bool.not(keeps(m)) && Bool.not(has_word(toks))), para.empty(ff, lh), para.of(ff, m, lh, (max_px * 64 : U32), st0, n, finish.as(n, n, False{}, counts(m), brk(ff, toks, m, (max_px * 64 : U32), brk0()))))

# A plain text in a pen: measured and broken in one call.
def set(+ff: Face.Fonts, +p: View.Pen, +max_px: U32, s: String) -> Para:
  match p:
    case View.Pen{face, size, col, lead, lh, wr, al}:
      lines(measure1(ff, mode(wr), Style{0, face, size}, s), max_px, lh)

# ---------- Reading lines back ----------

# A paragraph's width (its widest line, whole pixels) and height (lines times the line height).
def width(+p: Para) -> U32:
  match p:
    case Para{ls, w, h, lh, n, f}:
      w

def height(+p: Para) -> U32:
  match p:
    case Para{ls, w, h, lh, n, f}:
      h

def frag.text(+f: Frag) -> String:
  match f:
    case Frag{st, at, k, text, x, w}:
      text

def line.text.go(fs: List<&2, Frag>, acc: List<&2, String>) -> List<&2, String>:
  match fs:
    case Nil{}:
      acc
    case Con{f, rest}:
      line.text.go(rest, frag.text(f) <> acc)

# A line's characters as one string (each fragment's text, in order).
def line.text(+l: Line) -> String:
  match l:
    case Line{fs, w, x, at, end, sf}:
      String.concat(List.reverse(&2, String, line.text.go(fs, Nil{})))

def texts.go(ls: List<&2, Line>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      line.text(l) <> texts.go(rest)

# Each line's text, for laws and for debugging.
def texts(+p: Para) -> List<&2, String>:
  match p:
    case Para{ls, w, h, lh, n, f}:
      texts.go(ls)

def widths.go(ls: List<&2, Line>) -> List<&2, U32>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      px_up(line.w(l)) <> widths.go(rest)

# Each line's width in whole pixels.
def widths(+p: Para) -> List<&2, U32>:
  match p:
    case Para{ls, w, h, lh, n, f}:
      widths.go(ls)

# ---------- Caret ----------

# The pen after the first k characters of a text, from x (1/64 px).
def pen_after(+ff: Face.Fonts, s: String, +st: Style, +k: Nat, +prev: U32, +x: U32) -> U32:
  match s k:
    case _ 0n:
      x
    case SNil{} 1n+j:
      x
    case SCon{Chr{+c}, rest} 1n+j:
      pen_after(ff, rest, st, j, c, (x + adv.j(ff, st, prev, c) : U32))

# Index i on a fragment that starts at index `at`: before it, the fragment's start; inside it, the pen
# after the characters before i (only then is the text walked).
def x_val(+ff: Face.Fonts, before: Bool, inside: Bool, +i: U32, +st: Style, +at: U32, text: String, +x: U32) -> U32:
  match before inside:
    case True{} _:
      x
    case False{} True{}:
      pen_after(ff, text, st, U32.to_nat((i - at : U32)), 0, x)
    case False{} False{}:
      0

# Where index i falls on a line, in 1/64 px from its start; past every fragment, the line's end with
# its spaces (`lx`). `done` says the fragment before held it, at `res`.
def x_in(+ff: Face.Fonts, fs: List<&2, Frag>, +i: U32, +lx: U32, +res: U32, done: Bool) -> U32:
  match fs done:
    case _ True{}:
      res
    case Nil{} False{}:
      lx
    case Con{Frag{+st, +at, +k, text, +x, w}, rest} False{}:
      +before = (i < at : U32)
      +inside = (i < at + k : U32)
      x_in(ff, rest, i, lx, x_val(ff, before, inside, i, st, at, text, x), before || inside)

def line.end(+l: Line) -> U32:
  match l:
    case Line{fs, w, x, at, end, sf}:
      end

def line0() -> Line:
  Line{Nil{}, 0, 0, 0, 0, False{}}

def line.soft(+l: Line) -> Bool:
  match l:
    case Line{fs, w, x, at, end, sf}:
      sf

# Whether index i is on line l: before its end, or at its end when the line ends at a newline or the
# text's end, or at a soft break when the caret leans back.
def holds(+l: Line, +i: U32, +back: Bool) -> Bool:
  (i < line.end(l) : U32) || (U32.is_eq(i, line.end(l)) && (Bool.not(line.soft(l)) || back))

# The line that holds index i, else the last; with its number (counted from 0; `k` starts one before
# 0 and wraps).
def line_of(ls: List<&2, Line>, +i: U32, +back: Bool, +k: U32, +cur: Line, done: Bool) -> Line & U32:
  match ls done:
    case _ True{}:
      (cur, k)
    case Nil{} False{}:
      (cur, k)
    case Con{+l, rest} False{}:
      line_of(rest, i, back, (k + 1 : U32), l, holds(l, i, back))

def caret.of(+ff: Face.Fonts, +i: U32, +lh: U32, r: Line & U32) -> U32 & U32:
  match r:
    case (Line{fs, w, +x, at, end, sf}, +k):
      (((x_in(ff, fs, i, x, 0, False{}) + 32) / 64 : U32), (k * lh : U32))

# The caret before index i: its x in whole pixels (rounded to the nearest) from the paragraph's left
# and the top of its line, as laid out by `lines` (before any alignment the layout adds). `back`
# chooses the end of the line before at a soft break.
def caret_at(+p: Para, +i: U32, +back: Bool) -> U32 & U32:
  match p:
    case Para{ls, w, h, +lh, n, +fb}:
      caret.of(unbox(fb), i, lh, line_of(ls, i, back, 4294967295, line0(), False{}))

# The index whose caret is nearest x among a fragment's characters: past the middle of a character,
# the caret goes after it.
# A character that joins the one before it is never a stop: the click goes past it with its base.
def chix(+ff: Face.Fonts, s: String, +st: Style, +x64: U32, +cx: U32, +i: U32, +prev: U32, done: Bool) -> U32:
  match s done:
    case _ True{}:
      i
    case SNil{} False{}:
      i
    case SCon{Chr{+c}, rest} False{}:
      +j = sticks(ff, st, prev, c)
      +a = adv.j(ff, st, prev, c)
      +before = Bool.not(j) && (x64 < cx + a / 2 : U32)
      chix(ff, rest, st, x64, pick(U32, before, cx, (cx + a : U32)), pick(U32, before, i, (i + 1 : U32)), c, before)

def ix_val(+ff: Face.Fonts, inside: Bool, text: String, +st: Style, +x64: U32, +x: U32, +at: U32) -> U32:
  match inside:
    case True{}:
      chix(ff, text, st, x64, x, at, 0, False{})
    case False{}:
      0

# A fragment that is one tab or an "…" (no character of the text: k is 0) is one cell: its first
# half is before it, its second after it (the "…" has nothing after it, so both are before).
def ix_cell(+tab: Bool, +k: U32, +x64: U32, +x: U32, +w: U32, +at: U32) -> U32:
  pick(U32, U32.is_eq(k, 0), at, pick(U32, (x64 < x + w / 2 : U32), at, (at + 1 : U32)))

def is_tab(+s: String) -> Bool:
  match s:
    case SCon{Chr{9}, rest}:
      True{}
    case _:
      False{}

def ix_in(+ff: Face.Fonts, fs: List<&2, Frag>, +x64: U32, +end: U32, +res: U32, done: Bool) -> U32:
  match fs done:
    case _ True{}:
      res
    case Nil{} False{}:
      end
    case Con{Frag{+st, +at, +k, +text, +x, +w}, rest} False{}:
      +inside = (x64 < x + w : U32)
      +cell = U32.is_eq(k, 0) || is_tab(text)
      ix_in(ff, rest, x64, end, pick(U32, cell, ix_cell(is_tab(text), k, x64, x, w, at), ix_val(ff, inside, text, st, x64, x, at)), inside)

def nth_line(ls: List<&2, Line>, +k: Nat, +last: Line) -> Line:
  match ls k:
    case Nil{} _:
      last
    case Con{l, rest} 0n:
      l
    case Con{+l, rest} 1n+j:
      nth_line(rest, j, l)

def not_neg(+n: U32) -> U32:
  pick(U32, (n >= 2147483648 : U32), 0, n)

def index.of(+ff: Face.Fonts, +x: U32, l: Line) -> U32:
  match l:
    case Line{fs, w, lx, at, +end, sf}:
      ix_in(ff, fs, (not_neg(x) * 64 : U32), end, 0, False{})

def para.ff(+p: Para) -> Face.Fonts:
  match p:
    case Para{ls, w, h, lh, n, fb}:
      unbox(fb)

def line.at(+p: Para, +y: U32) -> Line:
  match p:
    case Para{ls, w, h, +lh, n, +ff}:
      nth_line(ls, U32.to_nat((not_neg(y) / U32.max(lh, 1) : U32)), line0())

# The index a click at (x, y) lands on, x and y in pixels from the paragraph's top left (signed: a
# click left of or above it lands on the first line or at a line's start).
def index_at(+p: Para, +x: U32, +y: U32) -> U32:
  index.of(para.ff(p), x, line.at(p, y))

# Whether that index means the end of the clicked line at a soft break (the caret's `back`).
def index_back(+p: Para, +x: U32, +y: U32) -> Bool:
  +l = line.at(p, y)
  U32.is_eq(index.of(para.ff(p), x, l), line.end(l)) && line.soft(l)

# ---------- Caret stops ----------

# Index i is a caret stop unless the character at i joins the one before it in its piece (an accent
# written as a combining mark, a skin tone, an emoji after a ZWJ, a flag's second half, a keycap): the
# caret, a click and a selection's ends never fall between a base and what joins it. `caret_at` on
# such an index draws where the whole cluster ends (the joined characters take no room); `index_at`
# never returns one; a stage that moves the caret by one character steps with `next_stop` and
# `prev_stop`, so a cluster is one step.

# The characters at n - 1 and n (0 before the first).
def char.pair(s: String, +n: Nat, +prev: U32) -> U32 & U32:
  match s n:
    case SNil{} _:
      (prev, 0)
    case SCon{Chr{+c}, rest} 0n:
      (prev, c)
    case SCon{Chr{+c}, rest} 1n+j:
      char.pair(rest, j, c)

def pair.joins(+ff: Face.Fonts, +st: Style, r: U32 & U32) -> Bool:
  match r:
    case (+a, +b):
      Bool.not(sticks(ff, st, a, b))

# Inside a fragment (not at its start), the stop is decided by its characters at i - 1 and i.
def stop.val(inside: Bool, +ff: Face.Fonts, +i: U32, +st: Style, +at: U32, text: String) -> Bool:
  match inside:
    case True{}:
      pair.joins(ff, st, char.pair(text, U32.to_nat((i - at : U32)), 0))
    case False{}:
      True{}

def stop.frags(+ff: Face.Fonts, fs: List<&2, Frag>, +i: U32, +res: Bool, done: Bool) -> Bool:
  match fs done:
    case _ True{}:
      res
    case Nil{} False{}:
      True{}
    case Con{Frag{+st, +at, +k, text, x, w}, rest} False{}:
      +inside = (at < i : U32) && (i < at + k : U32)
      stop.frags(ff, rest, i, stop.val(inside, ff, i, st, at, text), inside)

def stop.lines(+ff: Face.Fonts, ls: List<&2, Line>, +i: U32) -> Bool:
  match ls:
    case Nil{}:
      True{}
    case Con{Line{fs, w, x, at, end, sf}, rest}:
      stop.frags(ff, fs, i, True{}, False{}) && stop.lines(ff, rest, i)

# Whether the caret may stand before index i.
def is_stop(+p: Para, +i: U32) -> Bool:
  match p:
    case Para{ls, w, h, lh, n, +fb}:
      stop.lines(unbox(fb), ls, i)

def next.go(fuel: Nat, +p: Para, +i: U32, ok: Bool) -> U32:
  match fuel ok:
    case _ True{}:
      i
    case 0n False{}:
      i
    case 1n+m False{}:
      next.go(m, p, (i + 1 : U32), is_stop(p, (i + 1 : U32)))

def prev.go(fuel: Nat, +p: Para, +i: U32, ok: Bool) -> U32:
  match fuel ok:
    case _ True{}:
      i
    case 0n False{}:
      i
    case 1n+m False{}:
      prev.go(m, p, (i - 1 : U32), is_stop(p, (i - 1 : U32)) || U32.is_eq(i, 1))

# The caret stop after i and before i (a cluster of up to 256 joined characters is one step).
def next_stop(+p: Para, +i: U32) -> U32:
  next.go(256n, p, (i + 1 : U32), is_stop(p, (i + 1 : U32)))

def prev_stop(+p: Para, +i: U32) -> U32:
  prev.go(256n, p, (i - pick(U32, U32.is_eq(i, 0), 0, 1) : U32), is_stop(p, (i - pick(U32, U32.is_eq(i, 0), 0, 1) : U32)) || (i <= 1 : U32))
