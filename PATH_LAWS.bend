# Laws of reading an SVG path (PATH.bend): the parts in whole numbers, which the checker computes.
# Numbers are signed thousandths of a unit (`Paint.neg(2000)` is -2); flags are 0 or 1000 as tokens
# and Bools as commands. The geometry (F32) is tested by running it: see the package's checks.
import Base
import ./PAINT.bend as Paint
import ./TOKENS.bend as T
import ./PATH.bend as Path

# ---------- Numbers ----------

# LAW: a point starts a number with no digit before it ("h.01").
law number_leading_dot:
  {Path.lex("M12 17h.01") == Some{[Path.TCmd{77}, Path.TNum{12000}, Path.TNum{17000}, Path.TCmd{104}, Path.TNum{10}]} : Maybe<&2, List<&2, Path.Tok>>}

# LAW: a minus sign starts a new number with no separator ("1-2-2").
law number_sign_splits:
  {Path.lex("a2 2 0 0 1-2-2") == Some{[Path.TCmd{97}, Path.TNum{2000}, Path.TNum{2000}, Path.TNum{0}, Path.TNum{0}, Path.TNum{1000}, Path.TNum{Paint.neg(2000)}, Path.TNum{Paint.neg(2000)}]} : Maybe<&2, List<&2, Path.Tok>>}

# LAW: a second decimal point starts a new number (".5.5" is two halves; "1.5.25" is 1.5 and .25).
law number_second_dot_splits:
  {Path.lex("l.5.5 1.5.25") == Some{[Path.TCmd{108}, Path.TNum{500}, Path.TNum{500}, Path.TNum{1500}, Path.TNum{250}]} : Maybe<&2, List<&2, Path.Tok>>}

# LAW: a sign may come before a point, and commas separate as spaces do.
law number_signs_and_commas:
  {Path.lex("l-.5,+3") == Some{[Path.TCmd{108}, Path.TNum{Paint.neg(500)}, Path.TNum{3000}]} : Maybe<&2, List<&2, Path.Tok>>}

# LAW: three decimals are kept; a fourth is dropped.
law number_three_decimals:
  {Path.number("21.1749") == Some{21174} : Maybe<&2, U32>}

# LAW: the icon stroke token reads as 1.75 units.
law number_stroke_token:
  {Path.number(T.icon_stroke()) == Some{1750} : Maybe<&2, U32>}

# LAW: a sign or a point alone is not a number.
law number_needs_a_digit:
  {Path.lex("M1 -") == None{} : Maybe<&2, List<&2, Path.Tok>>}

# LAW: an exponent is not read (no icon uses one).
law number_no_exponent:
  {Path.parse("M1e2 0") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# ---------- Arc flags ----------

# LAW: the large-arc and sweep flags are one character each ("011" is 0, 1 and then 1).
law flags_without_separators:
  {Path.parse("M0 0a1 1 0 011 1") == Some{[Path.CMove{False{}, 0, 0}, Path.CArc{True{}, 1000, 1000, 0, False{}, True{}, 1000, 1000}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a flag followed straight by a signed number ("1-6 0").
law flags_then_sign:
  {Path.parse("M0 0a5 5 0 0 1-6 0") == Some{[Path.CMove{False{}, 0, 0}, Path.CArc{True{}, 5000, 5000, 0, False{}, True{}, Paint.neg(6000), 0}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a flag that is not 0 or 1 makes the path unreadable.
law flags_only_0_or_1:
  {Path.parse("M0 0a1 1 0 2 1 1 1") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: the flags are found again in a repeated arc (the eighth and later numbers).
law flags_in_repeated_arc:
  {Path.parse("M0 0A1 1 0 0 0 1 1 1 1 0 101 2") == Some{[Path.CMove{False{}, 0, 0}, Path.CArc{False{}, 1000, 1000, 0, False{}, False{}, 1000, 1000}, Path.CArc{False{}, 1000, 1000, 0, True{}, False{}, 1000, 2000}]} : Maybe<&2, List<&2, Path.Cmd>>}

# ---------- Commands ----------

# LAW: further pairs after a moveto are linetos, absolute after M and relative after m.
law moveto_repeats_as_lineto:
  {Path.parse("M1 2 3 4m5 6 7 8") == Some{[Path.CMove{False{}, 1000, 2000}, Path.CLine{False{}, 3000, 4000}, Path.CMove{True{}, 5000, 6000}, Path.CLine{True{}, 7000, 8000}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: other commands repeat as themselves (two h's, two c's).
law commands_repeat:
  {Path.parse("M0 0h1 2c1 1 2 2 3 3 4 4 5 5 6 6") == Some{[Path.CMove{False{}, 0, 0}, Path.CHoriz{True{}, 1000}, Path.CHoriz{True{}, 2000}, Path.CCubic{True{}, 1000, 1000, 2000, 2000, 3000, 3000}, Path.CCubic{True{}, 4000, 4000, 5000, 5000, 6000, 6000}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: every command letter icons use, upper and lower case.
law all_commands:
  {Path.parse("M1 1L2 2H3V4C1 2 3 4 5 6S1 2 3 4A1 1 0 0 0 2 2Zm1 1l1 1h1v1c1 1 1 1 1 1s1 1 1 1a1 1 0 1 1 1 1z") == Some{[Path.CMove{False{}, 1000, 1000}, Path.CLine{False{}, 2000, 2000}, Path.CHoriz{False{}, 3000}, Path.CVert{False{}, 4000}, Path.CCubic{False{}, 1000, 2000, 3000, 4000, 5000, 6000}, Path.CSmooth{False{}, 1000, 2000, 3000, 4000}, Path.CArc{False{}, 1000, 1000, 0, False{}, False{}, 2000, 2000}, Path.CClose{}, Path.CMove{True{}, 1000, 1000}, Path.CLine{True{}, 1000, 1000}, Path.CHoriz{True{}, 1000}, Path.CVert{True{}, 1000}, Path.CCubic{True{}, 1000, 1000, 1000, 1000, 1000, 1000}, Path.CSmooth{True{}, 1000, 1000, 1000, 1000}, Path.CArc{True{}, 1000, 1000, 0, True{}, True{}, 1000, 1000}, Path.CClose{}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: Z needs no space before the next command ("zV7", from the scale icon).
law close_then_command:
  {Path.parse("M19 8zV7") == Some{[Path.CMove{False{}, 19000, 8000}, Path.CClose{}, Path.CVert{False{}, 7000}]} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a command icons do not use (Q) makes the path None.
law unknown_command_refused:
  {Path.parse("M0 0Q1 1 2 2") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a stray character makes the path None.
law stray_character_refused:
  {Path.parse("M0 0#1 1") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a group of numbers cut short makes the path None.
law short_group_refused:
  {Path.parse("M0 0L1 2 3") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a command with none of its numbers makes the path None.
law missing_numbers_refused:
  {Path.parse("M0 0L") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: numbers after Z make the path None.
law numbers_after_close_refused:
  {Path.parse("M0 0z 1 1") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: a path must start with a moveto.
law must_start_with_moveto:
  {Path.parse("L1 1") == None{} : Maybe<&2, List<&2, Path.Cmd>>}

# LAW: an empty path is no commands.
law empty_path:
  {Path.parse("") == Some{[]} : Maybe<&2, List<&2, Path.Cmd>>}

# ---------- Absolute points ----------

def abs_of(d: String) -> List<&2, Path.Abs>:
  Path.absolute(Maybe.default(&2, List<&2, Path.Cmd>, Path.parse(d), Nil{}))

# LAW: relative points add to where the pen is; H and V keep the other coordinate.
law absolute_relative:
  {abs_of("M10 10l2 -3h1v4H5V1") == [Path.AMove{10000, 10000}, Path.ALine{12000, 7000}, Path.ALine{13000, 7000}, Path.ALine{13000, 11000}, Path.ALine{5000, 11000}, Path.ALine{5000, 1000}] : List<&2, Path.Abs>}

# LAW: a dot: "M12 17h.01" is a line a hundredth of a unit long.
law absolute_dot:
  {abs_of("M12 17h.01") == [Path.AMove{12000, 17000}, Path.ALine{12010, 17000}] : List<&2, Path.Abs>}

# LAW: Z goes back to the subpath's start, and the next relative point counts from there.
law absolute_close:
  {abs_of("M2 3l4 0 0 4zl1 1") == [Path.AMove{2000, 3000}, Path.ALine{6000, 3000}, Path.ALine{6000, 7000}, Path.AClose{2000, 3000}, Path.ALine{3000, 4000}] : List<&2, Path.Abs>}

# LAW: a relative moveto after another subpath counts from the pen.
law absolute_second_moveto:
  {abs_of("M1 1L5 5m1 1h1") == [Path.AMove{1000, 1000}, Path.ALine{5000, 5000}, Path.AMove{6000, 6000}, Path.ALine{7000, 6000}] : List<&2, Path.Abs>}

# LAW: an S's first control point mirrors the last C's second one about the pen.
law absolute_smooth_reflects:
  {abs_of("M0 0C1 2 3 4 5 5s5 1 6 0") == [Path.AMove{0, 0}, Path.ACubic{1000, 2000, 3000, 4000, 5000, 5000}, Path.ACubic{7000, 6000, 10000, 6000, 11000, 5000}] : List<&2, Path.Abs>}

# LAW: an S after something that is not a C or an S takes the pen as its first control point.
law absolute_smooth_alone:
  {abs_of("M1 1S2 2 3 3") == [Path.AMove{1000, 1000}, Path.ACubic{1000, 1000, 2000, 2000, 3000, 3000}] : List<&2, Path.Abs>}

# LAW: a relative arc's end counts from the pen; its radii, angle and flags stay.
law absolute_arc:
  {abs_of("M4 4a2 2 0 0 1-2-2") == [Path.AMove{4000, 4000}, Path.AArc{2000, 2000, 0, False{}, True{}, 2000, 2000}] : List<&2, Path.Abs>}
