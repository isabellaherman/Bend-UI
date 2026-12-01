# Laws of how a paragraph is set (TEXT.bend), on small texts in Bend-UI's body pen (sans 13 px,
# lines of 18 px), measured with FACE.bend's law fonts: every printable character moves the pen
# 499/64 px and a space 208/64 px, so "AAA" is 24 px wide rounded up and "AAA BBB" 51.
import Base
import ./FACE.bend as Face
import ./VIEW.bend as View
import ./TEXT.bend as Text

# The law fonts (FACE.bend's `law_fonts`: every printable ASCII character a 600-unit box, a space
# 250, upem 1000: at 13 px a character moves the pen 499/64 px and a space 208/64). Each call costs the
# checker about a second, so a law asks for them once per measure.
def F() -> Face.Fonts:
  Face.law_fonts()

# The body pen with a wrap mode.
def pen(+w: View.Wrap) -> View.Pen:
  View.pen(View.pen0(), View.ink([View.wrapping{w}]))

def body() -> Text.Style:
  Text.Style{0, Face.regular(), 13}

# "AB CD" in a field of several lines, 30 px wide: "AB " on the first line, "CD" on the second.
def two_lines() -> Text.Para:
  Text.lines(Text.measure1(F(), Text.field_mode(True{}), body(), "AB CD"), 30, 18)

# ---------- Measures ----------

# LAW: widths are sums of advances, in 1/64 px, rounded up once: "Save" is 1996/64, so 32 px.
law save_measures_32:
  {Text.px_up(Face.width64(F(), Face.regular(), 13, "Save")) == 32 : U32}

# LAW: min-content is the widest word, max-content the unwrapped line (spaces collapsed).
law min_and_max_content:
  {(Text.min_px(Text.measure1(F(), Text.mode(View.wrap{}), body(), "AAA BB  AAAA")), Text.max_px(Text.measure1(F(), Text.mode(View.wrap{}), body(), "AAA BB  AAAA"))) == (32, 77) : U32 & U32}

# ---------- Breaking ----------

# LAW: wrap breaks at spaces; a space at a line's end hangs (the line is as wide as its word).
law wrap_breaks_at_spaces:
  {Text.texts(Text.set(F(), pen(View.wrap{}), 40, "AAA BBB CCC")) == ["AAA ", "BBB ", "CCC"] : List<&2, String>}

law hanging_spaces_take_no_room:
  {Text.widths(Text.set(F(), pen(View.wrap{}), 40, "AAA BBB CCC")) == [24, 24, 24] : List<&2, U32>}

# LAW: in wrap, a word wider than the line stays whole and overflows.
law wrap_keeps_a_long_word:
  {Text.texts(Text.set(F(), pen(View.wrap{}), 20, "AAAAA B")) == ["AAAAA ", "B"] : List<&2, String>}

# LAW: break_any breaks a word wider than the line between characters.
law break_any_splits_a_long_word:
  {Text.texts(Text.set(F(), pen(View.break_any{}), 20, "AAAAA B")) == ["AA", "AA", "A B"] : List<&2, String>}

# LAW: wrap (CSS normal) drops the spaces the text starts with and folds a run of spaces, tabs and
# newlines into one space.
law wrap_collapses_spaces_and_newlines:
  {Text.texts(Text.set(F(), pen(View.wrap{}), 40, "  A  B\nC")) == ["A B C"] : List<&2, String>}

# LAW: a tab where spaces fold is a space.
law tab_folds_to_a_space:
  {Text.texts(Text.set(F(), pen(View.wrap{}), 100, "A\tB")) == ["A B"] : List<&2, String>}

# LAW: pre keeps every space and breaks only at newlines, however narrow the room.
law pre_keeps_spaces:
  {Text.texts(Text.set(F(), pen(View.pre{}), 20, "  A  B\nC")) == ["  A  B", "C"] : List<&2, String>}

# LAW: pre_wrap keeps the spaces and wraps after them.
law pre_wrap_keeps_spaces_and_wraps:
  {Text.texts(Text.set(F(), pen(View.pre_wrap{}), 40, "AAA  BBB  CCC")) == ["AAA  ", "BBB  ", "CCC"] : List<&2, String>}

# LAW: nowrap is one line: it never wraps and a newline is a space.
law nowrap_is_one_line:
  {Text.texts(Text.set(F(), pen(View.nowrap{}), 20, "AAA BBB\nC")) == ["AAA BBB C"] : List<&2, String>}

# LAW: where spaces are kept, a line may break after them when the next word does not fit (CSS
# pre-wrap), even if the line holds no word yet.
law pre_wrap_breaks_after_kept_spaces:
  {Text.texts(Text.set(F(), pen(View.pre_wrap{}), 20, "  AAA")) == ["  ", "AAA"] : List<&2, String>}

# LAW: a tab where spaces are kept moves to the next stop of 8 spaces: B starts at 8 * 208/64 px.
law tab_moves_to_the_next_stop:
  {Text.widths(Text.set(F(), pen(View.pre{}), 100, "A\tB")) == [34] : List<&2, U32>}

# LAW: a one-line field shows a newline as a space; pre_wrap keeps a last empty line.
law one_line_field_shows_a_newline_as_a_space:
  {Text.texts(Text.lines(Text.measure1(F(), Text.field_mode(False{}), body(), "A\nB"), 100, 18)) == ["A B"] : List<&2, String>}

# LAW: a block shows no last empty line after a final newline (CSS); a field of several lines does
# (a textarea puts the caret there).
law pre_wrap_drops_a_last_empty_line:
  {Text.texts(Text.set(F(), pen(View.pre_wrap{}), 100, "A\n")) == ["A"] : List<&2, String>}

law a_field_keeps_a_last_empty_line:
  {Text.texts(Text.lines(Text.measure1(F(), Text.field_mode(True{}), body(), "A\n"), 100, 18)) == ["A", ""] : List<&2, String>}

# LAW: a text of only white space makes no line where spaces fold (CSS makes no line box).
law white_space_alone_has_no_line:
  {(Text.texts(Text.set(F(), pen(View.wrap{}), 100, "  ")), Text.height(Text.set(F(), pen(View.nowrap{}), 100, " \n "))) == ([], 0) : List<&2, String> & U32}

# LAW: in pre, spaces at a line's end take room (A and three spaces: 499 + 3 * 208 = 1123/64 px).
law pre_counts_trailing_spaces:
  {Text.widths(Text.set(F(), pen(View.pre{}), 100, "A   ")) == [18] : List<&2, U32>}

# LAW: in pre_wrap a tab's stop counts from the line box: on the wrapped line "B<tab>C", C starts at
# 8 * 208/64 px from that line's start (the first line, nine A, overflows and hangs its space).
law pre_wrap_tab_stops_from_the_line_box:
  {Text.widths(Text.set(F(), pen(View.pre_wrap{}), 60, "AAAAAAAAA B\tC")) == [71, 34] : List<&2, U32>}

# LAW: an empty text has no line and no height.
law empty_text_has_no_height:
  {(Text.height(Text.set(F(), pen(View.wrap{}), 100, "")), Text.texts(Text.set(F(), pen(View.wrap{}), 100, ""))) == (0, []) : U32 & List<&2, String>}

# LAW: ellipsis keeps what fits with room for "…" and ends with it; a face without "…" (the law font)
# gets three periods: in 40 px, "AA" and "..." (998 + 1497 = 2495/64 px).
law ellipsis_cuts_and_appends:
  {Text.texts(Text.set(F(), pen(View.ellipsis{}), 40, "AAA BBB CCC")) == ["AA..."] : List<&2, String>}

# LAW: ellipsis leaves a text that fits as it is.
law ellipsis_leaves_what_fits:
  {Text.texts(Text.set(F(), pen(View.ellipsis{}), 400, "AAA BBB CCC")) == ["AAA BBB CCC"] : List<&2, String>}

# LAW: ellipsis is one line: a newline is a space.
law ellipsis_is_one_line:
  {Text.texts(Text.set(F(), pen(View.ellipsis{}), 400, "AAA\nBBB")) == ["AAA BBB"] : List<&2, String>}

# LAW: an ellipsis text that starts with a newline shows its text (the newline is a space, dropped at
# the start); in 20 px nothing fits beside "..." (1497/64 px), so it stands alone.
law ellipsis_after_a_leading_newline:
  {(Text.texts(Text.set(F(), pen(View.ellipsis{}), 40, "\nB")), Text.widths(Text.set(F(), pen(View.ellipsis{}), 20, "AAAAAA"))) == (["B"], [24]) : List<&2, String> & List<&2, U32>}

# LAW: a click on the "..." lands on the first index it hides (2), not one after.
law click_on_the_ellipsis:
  {Text.index_at(Text.set(F(), pen(View.ellipsis{}), 40, "AAA BBB CCC"), 32, 0) == 2 : U32}

# LAW: a paragraph's height is its lines times the line height.
law height_is_whole_lines:
  {Text.height(Text.set(F(), pen(View.wrap{}), 40, "AAA BBB CCC")) == 54 : U32}

# ---------- Caret ----------

# LAW: the caret before index 4 ("C") is on the second line, after one C: 499/64 px is 8 px.
law caret_on_second_line:
  {Text.caret_at(two_lines(), 4, False{}) == (8, 18) : U32 & U32}

# LAW: a click where that caret is lands on index 4 again.
law click_on_second_line:
  {Text.index_at(two_lines(), 8, 18) == 4 : U32}

# LAW: index 3 is both the end of the first line (after its space) and the start of the second: the
# caret's `back` says which. A click past the first line's end lands there with back.
law caret_affinity_at_a_soft_break:
  {(Text.caret_at(two_lines(), 3, True{}), Text.caret_at(two_lines(), 3, False{})) == ((19, 0), (0, 18)) : (U32 & U32) & (U32 & U32)}

law click_past_line_end_leans_back:
  {(Text.index_back(two_lines(), 100, 0), Text.index_back(two_lines(), 0, 18)) == (True{}, False{}) : Bool & Bool}

law click_past_line_end:
  {Text.index_at(two_lines(), 100, 0) == 3 : U32}

# LAW: a click below the last line lands on it; past its end, at the text's end.
law click_below_the_text:
  {Text.index_at(two_lines(), 100, 40) == 5 : U32}

# LAW: a click left of the middle of a character puts the caret before it.
law click_rounds_to_nearest:
  {(Text.index_at(two_lines(), 3, 18), Text.index_at(two_lines(), 5, 18)) == (3, 4) : U32 & U32}

# ---------- Characters that join the one before them ----------

# A text from its code points.
def cps(cs: List<&2, U32>) -> String:
  match cs:
    case Nil{}:
      SNil{}
    case Con{c, rest}:
      SCon{Chr{c}, cps(rest)}

# LAW: e + U+0301 measures as é, and a thumbs up with a skin tone as the thumbs up alone (the law
# font's replacement: 700 units, 582/64 px; the skin tone joins and takes no room).
law joined_characters_take_no_room:
  {(Text.widths(Text.set(F(), pen(View.pre{}), 100, cps([101, 769]))), Text.widths(Text.set(F(), pen(View.pre{}), 100, cps([233]))), Text.widths(Text.set(F(), pen(View.pre{}), 100, cps([128077, 127997])))) == ([8], [8], [10]) : List<&2, U32> & (List<&2, U32> & List<&2, U32>)}

# LAW: breaking anywhere never puts a line break between a base and what joins it: in 1 px each
# cluster is one line.
law no_break_inside_a_cluster:
  {Text.texts(Text.set(F(), pen(View.break_any{}), 1, cps([101, 769, 128077, 127997, 66]))) == [cps([101, 769]), cps([128077, 127997]), "B"] : List<&2, String>}

# LAW: an ellipsis never cuts a flag in two: in 41 px (room 2624 - 1497 = 1127/64 before "..."), A and
# the flag (499 + 582 + 0) stay and the next A does not.
law ellipsis_keeps_a_cluster_whole:
  {Text.texts(Text.set(F(), pen(View.ellipsis{}), 41, cps([65, 127463, 127479, 65, 65, 65, 65]))) == [cps([65, 127463, 127479, 46, 46, 46])] : List<&2, String>}

def accented() -> Text.Para:
  Text.set(F(), pen(View.pre{}), 100, cps([101, 769, 120]))

# LAW: the caret has no stop between e and its accent: a click past e's middle lands after the accent
# (2, not 1), index 1 is not a stop, the steps from 0 and from 2 skip it, and the caret before 1 is
# drawn where the cluster ends (8 px).
law the_caret_steps_over_a_cluster:
  {(Text.index_at(accented(), 5, 0), Text.is_stop(accented(), 1), Text.next_stop(accented(), 0), Text.prev_stop(accented(), 2), Text.caret_at(accented(), 1, False{})) == (2, False{}, 2, 0, (8, 0)) : U32 & (Bool & (U32 & (U32 & (U32 & U32))))}

# LAW: a character that takes no room (a ZERO WIDTH SPACE here) is not a place to break: in 1 px it
# stays on the line of the A before it.
law no_room_is_not_a_break:
  {Text.texts(Text.set(F(), pen(View.break_any{}), 1, cps([65, 8203, 66]))) == [cps([65, 8203]), "B"] : List<&2, String>}

# ---------- What one caret step is: emoji sequences ----------

def family() -> Text.Para:
  Text.set(F(), pen(View.pre{}), 300, cps([128104, 8205, 128105, 8205, 128103]))

# LAW: "👨‍👩‍👧" (three emoji joined by ZWJs) is one caret step: no stop at 1 to 4, from 0 the next stop is
# the end (5) and from the end the one before is 0.
law a_zwj_sequence_is_one_step:
  {(Text.is_stop(family(), 1), Text.is_stop(family(), 2), Text.is_stop(family(), 4), Text.next_stop(family(), 0), Text.prev_stop(family(), 5)) == (False{}, False{}, False{}, 5, 0) : Bool & (Bool & (Bool & (U32 & U32)))}

# LAW: "1️⃣" (1, VS16, keycap) is one step; "❤️A": the heart and its VS16 are one step, A another.
law a_variation_selector_sticks_to_its_base:
  {(Text.next_stop(Text.set(F(), pen(View.pre{}), 300, cps([49, 65039, 8419])), 0), Text.is_stop(Text.set(F(), pen(View.pre{}), 300, cps([10084, 65039, 65])), 1), Text.next_stop(Text.set(F(), pen(View.pre{}), 300, cps([10084, 65039, 65])), 0)) == (3, False{}, 2) : U32 & (Bool & U32)}

# ---------- Room around a run ----------

def padded(+w: View.Wrap, +max: U32) -> Text.Para:
  Text.lines(Text.measure.padded(F(), Text.mode(w), [Text.Run{body(), "A "}, Text.Run{Text.Style{1, Face.mono{}, 13}, "B"}, Text.Run{body(), " C"}], [0, 256, 0]), max, 18)

# LAW: a run's pad is room on both its sides: "A ", then 4 px + B + 4 px, then " C" (499 + 208 + 256 +
# 499 + 256 + 208 + 499 = 2425/64 px, 38 px); text before and after keeps its space.
law a_pad_is_room_around_its_run:
  {Text.widths(padded(View.wrap{}, 100)) == [38] : List<&2, U32>}

# LAW: a pad stays with its run when lines break: in 1 px, B's line is its pads and B (256 + 499 +
# 256 = 1011/64 px, 16 px).
law a_pad_breaks_with_its_run:
  {(Text.texts(padded(View.break_any{}, 1)), Text.widths(padded(View.break_any{}, 1))) == (["A ", "B ", "C"], [8, 16, 8]) : List<&2, String> & List<&2, U32>}

# ---------- pre_wrap_any: pre-wrap with overflow-wrap: anywhere ----------

def aaa(n: Nat, +acc: String) -> String:
  match n:
    case 0n:
      acc
    case 1n+m:
      aaa(m, SCon{Chr{65}, acc})

# LAW: newlines and runs of spaces are kept, and lines wrap at spaces: in 40 px, "AA  BB" (two spaces,
# 2412/64 px) then the written line "CC DD EE" (3410/64 px) wrapped after DD.
law pre_wrap_any_keeps_lines_and_spaces:
  {Text.texts(Text.set(F(), pen(View.pre_wrap_any{}), 40, "AA  BB\nCC DD EE")) == ["AA  BB", "CC DD ", "EE"] : List<&2, String>}

# LAW: a word of 300 characters is broken at the width: 12 A (5988/64 px, 94 px) a line in 100 px, 25
# lines of 18 px.
law pre_wrap_any_breaks_a_long_word:
  {(Text.height(Text.set(F(), pen(View.pre_wrap_any{}), 100, aaa(300n, SNil{}))), Text.width(Text.set(F(), pen(View.pre_wrap_any{}), 100, aaa(300n, SNil{})))) == (450, 94) : U32 & U32}

# LAW: never inside a cluster: in 1 px, e + U+0301 stays one line.
law pre_wrap_any_keeps_clusters:
  {Text.texts(Text.set(F(), pen(View.pre_wrap_any{}), 1, cps([101, 769, 66]))) == [cps([101, 769]), "B"] : List<&2, String>}

# LAW: its min-content width is its widest character (a word may break anywhere): 499/64 px, 8 px; its
# max-content the widest written line ("AAAA BB": 6 * 499 + 208 = 3202/64 px, 51 px).
law pre_wrap_any_min_and_max_content:
  {(Text.min_px(Text.measure1(F(), Text.mode(View.pre_wrap_any{}), body(), "AAAA BB\nA")), Text.max_px(Text.measure1(F(), Text.mode(View.pre_wrap_any{}), body(), "AAAA BB\nA"))) == (8, 51) : U32 & U32}
