# Look: each component's ui.css recipe as a native `View.Look`, read from TOKENS.bend and nothing else.
# KIT.bend puts these looks on its nodes; the native layout and painter read them. On the web they are
# dropped: there ui.css draws the classes the nodes carry.
#
#   Look.btn(Look.light{}, [Ui.btn_filled{}])     the look of <button class="btn btn--filled">
#
# How a recipe is written:
# - One def per component and per part, named after its class, taking the component's modifiers (UI.bend's
#   types) and, where ui.css reads an attribute (aria-pressed, aria-checked, aria-current), that as a Bool.
# - Modifiers are folded as ui.css composes them, not in list order: when two of one kind meet (two
#   tones, two styles, two sizes), the one later in ui.css wins, as its cascade does. `btn--plain` with
#   `btn--neutral` is the ghost look (`.btn--plain.btn--neutral`).
# - Every length is a token. CSS here is `box-sizing: border-box` (ui.css's first rule), so a box's
#   height and width hold its border; the native layout paints a border inside the box and gives it no
#   room (VIEW.bend), so each recipe adds the border width to the padding: `.btn`'s `padding: 0 12px` and
#   1px border is pad{1, 13, 1, 13}.
# - Colors come through a `Theme`: `col(th, c_surface{})`. `light{}` reads the color_* tokens, `dark{}`
#   the dark_* ones as ui.js's DARK table maps them (the tones keep their light values). Every recipe
#   takes the theme first, so a dark screen is the same recipes with `dark{}`.
# - Widths follow `display`: a block-level box (a block, or a `flex`/`grid` container that is not
#   `inline-*`: div, p, h1-h6, section, details, summary, hr, and label/span/button made `display: flex`)
#   takes the room its parent gives it; an inline or `inline-flex` box (span, button, input, svg, .btn,
#   .segmented, .dropdown) hugs. Natively that is `self{stretch}`: in a column it takes the column's width
#   (block flow), in a row it keeps its own width, as a block made a flex item does. One difference: in a
#   row that centers (align center) a stretched child also takes the row's height, where CSS would follow
#   the row's centering; its text then sits at the top of the taller box. A box whose block-ness depends
#   on its tag (`.panel`, the text roles) is set by `by_tag`. The screen's root is given the window's
#   width but is not stretched (LAYOUT.bend), so a block at the root hugs: put it in a column.
# - States are VIEW.bend's: hover, focus (the outline as a ring 1px off, or the halo as a ring 3px wide
#   on the edge), disabled (the box's alpha at disabled_opacity). ui.css has no `:active`, so no
#   recipe has a press look.
#
# What a recipe leaves out (ui.css has it, the native side has no way to say it yet):
# - transitions and animations (every `transition`, `.dot--busy`'s pulse, the slide thumb's travel);
# - shadows: `.menu`'s shadow_float is asked for with `shadow{}`, which the painter skips for now;
# - `filter: brightness()` is not a filter here: the hover color is computed (`bright`) and set on the
#   background, the border and the text, which is what the filter does to a flat box;
# - text decoration (`.btn--link`'s underline), rotation
#   (`.disclosure__chevron` turned -90deg when closed), dashed borders (`[readonly]`), baseline alignment
#   (`.field__label`), and the browser's own focus ring on `.segmented button` (not in ui.css);
# - opacity is not a group opacity natively: a disabled box's own fill, border and text fade, its
#   child boxes (an icon) do not.

import Base
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./FACE.bend as Face
import ./VIEW.bend as View
import ./UI.bend as Ui
import ./LAYOUT.bend as Layout

# ---------- Small numbers ----------

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

# One of four by a size code: 0 md (the default), 1 sm, 2 lg, 3 xl.
def by_size(+z: U32, +md: U32, +sm: U32, +lg: U32, +xl: U32) -> U32:
  pick(U32, U32.is_eq(z, 1), sm, pick(U32, U32.is_eq(z, 2), lg, pick(U32, U32.is_eq(z, 3), xl, md)))

def cat(-A: Data, xs: List<&2, A>, +ys: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(A, rest, ys)

# `x` in front of `rest` when `c` holds.
def opt(-A: Data, +c: Bool, +x: A, +rest: List<&2, A>) -> List<&2, A>:
  pick(List<&2, A>, c, x <> rest, rest)

def hund.acc(+whole: Bool, +dot: Bool, +c: U32, +acc: U32, +w: U32) -> U32:
  pick(U32, dot, acc, pick(U32, whole, (acc * 10 + (c - 48) * 100 : U32), (acc + (c - 48) * w : U32)))

def hund.w(+whole: Bool, +dot: Bool, +w: U32) -> U32:
  pick(U32, whole, pick(U32, dot, 10, w), (w / 10 : U32))

def hund.go(s: String, +whole: Bool, +acc: U32, +w: U32) -> U32:
  match s:
    case SNil{}:
      acc
    case SCon{Chr{+c}, rest}:
      +dot = U32.is_eq(c, 46)
      hund.go(rest, whole && Bool.not(dot), hund.acc(whole, dot, c, acc, w), hund.w(whole, dot, w))

# A decimal token as hundredths: "1.08" is 108, "1.4" is 140, "1.25" is 125 (digits past the second
# decimal are dropped). How TOKENS.bend's leadings and the hover brightness become whole numbers.
def hundredths(s: String) -> U32:
  hund.go(s, True{}, 0, 0)

# A unitless line height token as VIEW.bend's percent leading.
def leading(s: String) -> View.Leading:
  View.lh_pct{hundredths(s)}

# A block-level box: as wide as its parent gives it (see the header).
def block() -> View.LaySet:
  View.self{View.stretch{}}

# Whether a tag is block-level by the browser's own style sheet.
def block_tag(+tag: String) -> Bool:
  String.eq(tag, "div") || String.eq(tag, "p") || String.eq(tag, "h1") || String.eq(tag, "h2") || String.eq(tag, "h3") || String.eq(tag, "h4") || String.eq(tag, "h5") || String.eq(tag, "h6") || String.eq(tag, "section") || String.eq(tag, "header") || String.eq(tag, "footer") || String.eq(tag, "nav") || String.eq(tag, "article") || String.eq(tag, "aside") || String.eq(tag, "main") || String.eq(tag, "ul") || String.eq(tag, "ol") || String.eq(tag, "li") || String.eq(tag, "form") || String.eq(tag, "pre") || String.eq(tag, "blockquote") || String.eq(tag, "figure") || String.eq(tag, "details") || String.eq(tag, "summary") || String.eq(tag, "hr")

def with_lay(+es: List<&2, View.LaySet>, +lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{l, sk, ik, st}:
      View.Look.of{View.lay.all(es, l), sk, ik, st}

# A look on a tag the page chose: block-level when the tag is (a `.panel` on a div or a section, an h2
# or a p in a text role), else as it is.
def by_tag(+tag: String, +lk: View.Look) -> View.Look:
  pick(View.Look, block_tag(tag), with_lay([block()], lk), lk)

# ---------- Colors ----------

type Theme is Data:
  light{}
  dark{}

# The colors ui.css reads, by the name of their CSS variable.
type Col is Data:
  c_bg{}
  c_surface{}
  c_surface_2{}
  c_border{}
  c_border_strong{}
  c_text{}
  c_text_2{}
  c_text_3{}
  c_text_detail{}
  c_accent{}
  c_accent_fg{}
  c_accent_soft{}
  c_accent_text{}
  c_success{}
  c_success_soft{}
  c_success_text{}
  c_warning{}
  c_warning_soft{}
  c_warning_text{}
  c_danger{}
  c_danger_soft{}
  c_danger_text{}

# ui.js's LIGHT table.
def light_hex(+c: Col) -> String:
  match c:
    case c_bg{}:
      T.color_bg()
    case c_surface{}:
      T.color_surface()
    case c_surface_2{}:
      T.color_surface_2()
    case c_border{}:
      T.color_border()
    case c_border_strong{}:
      T.color_border_strong()
    case c_text{}:
      T.color_text()
    case c_text_2{}:
      T.color_text_2()
    case c_text_3{}:
      T.color_text_3()
    case c_text_detail{}:
      T.color_text_detail()
    case c_accent{}:
      T.color_accent()
    case c_accent_fg{}:
      T.color_accent_fg()
    case c_accent_soft{}:
      T.color_accent_soft()
    case c_accent_text{}:
      T.color_accent_text()
    case c_success{}:
      T.color_success()
    case c_success_soft{}:
      T.color_success_soft()
    case c_success_text{}:
      T.color_success_text()
    case c_warning{}:
      T.color_warning()
    case c_warning_soft{}:
      T.color_warning_soft()
    case c_warning_text{}:
      T.color_warning_text()
    case c_danger{}:
      T.color_danger()
    case c_danger_soft{}:
      T.color_danger_soft()
    case c_danger_text{}:
      T.color_danger_text()

# ui.js's DARK table: grounds, text and words in a tone change; the tones and accent_fg do not.
def dark_hex(+c: Col) -> String:
  match c:
    case c_bg{}:
      T.dark_bg()
    case c_surface{}:
      T.dark_surface()
    case c_surface_2{}:
      T.dark_surface_2()
    case c_border{}:
      T.dark_border()
    case c_border_strong{}:
      T.dark_border_strong()
    case c_text{}:
      T.dark_text()
    case c_text_2{}:
      T.dark_text_2()
    case c_text_3{}:
      T.dark_text_3()
    case c_text_detail{}:
      T.dark_text_detail()
    case c_accent{}:
      T.color_accent()
    case c_accent_fg{}:
      T.color_accent_fg()
    case c_accent_soft{}:
      T.dark_accent_soft()
    case c_accent_text{}:
      T.dark_accent_text()
    case c_success{}:
      T.color_success()
    case c_success_soft{}:
      T.dark_success_soft()
    case c_success_text{}:
      T.dark_success_text()
    case c_warning{}:
      T.color_warning()
    case c_warning_soft{}:
      T.dark_warning_soft()
    case c_warning_text{}:
      T.dark_warning_text()
    case c_danger{}:
      T.color_danger()
    case c_danger_soft{}:
      T.dark_danger_soft()
    case c_danger_text{}:
      T.dark_danger_text()

# A color of the theme as the number a pixel holds.
def col(+th: Theme, +c: Col) -> U32:
  match th:
    case light{}:
      Paint.hex(light_hex(c))
    case dark{}:
      Paint.hex(dark_hex(c))

# The ink at the root of a screen in a theme: VIEW.bend's pen0 with the theme's text color. LAYOUT.bend
# takes it as its `p`, and the theme's `colors` in its Env: a screen passes both.
def pen.with(+p: View.Pen, +c: U32) -> View.Pen:
  match p:
    case View.Pen{f, z, old, l, lp, w, a}:
      View.Pen{f, z, c, l, lp, w, a}

def pen(+th: Theme) -> View.Pen:
  pen.with(View.pen0(), col(th, c_text{}))

# The colors LAYOUT.bend picks itself, in a theme: the backdrop at the root (body's --bg), a field's
# hint (`.input::placeholder`, --text-2) and the selection. ui.css sets no `::selection`, so the
# selection has no token: it stays what LAYOUT.bend's colors.light() uses, the accent at alpha 64, in
# both themes (the accent is the same in dark).
def colors(+th: Theme) -> Layout.Colors:
  Layout.Colors{col(th, c_bg{}), col(th, c_text_2{}), col(th, c_accent{}), 64}

# One channel times k hundredths, rounded, at most 255.
def bright.ch(+v: U32, +k: U32) -> U32:
  U32.min(255, ((v * k + 50) / 100 : U32))

# A color with each channel times k hundredths: what CSS's brightness(k / 100) does to a flat color.
def brighten(+c: U32, +k: U32) -> U32:
  +r = bright.ch((U32.shrn(c, 16n) .&. 255 : U32), k)
  +g = bright.ch((U32.shrn(c, 8n) .&. 255 : U32), k)
  +b = bright.ch((c .&. 255 : U32), k)
  (r * 65536 + g * 256 + b : U32)

# The hover of a filled or tinted button: btn_hover_brightness ("1.08") as 108 hundredths.
def bright(+c: U32) -> U32:
  brighten(c, hundredths(T.btn_hover_brightness()))

# A disabled box's alpha: disabled_opacity percent of 255, rounded (50 gives 128).
def disabled_alpha() -> U32:
  ((255 * T.disabled_opacity() + 50) / 100 : U32)

def disabled() -> View.When:
  View.on_disabled{[View.opacity{disabled_alpha()}], []}

# `.btn:focus-visible`: an outline focus_width wide, focus_offset off the box, in the accent.
def outline(+th: Theme) -> View.When:
  View.on_focus{[View.ring{T.focus_width(), col(th, c_accent{}), T.focus_offset()}], []}

# A field's or a summary's focus: a halo focus_halo wide on the box's edge (box-shadow 0 0 0 3px).
def halo(+c: U32) -> View.SkinSet:
  View.ring{T.focus_halo(), c, 0}

# ---------- Icon ----------

# 0 md, 1 sm, 2 lg (`.icon--lg` is later in ui.css than `.icon--sm`).
def icon.code(+m: Ui.Icon) -> U32:
  match m:
    case Ui.icon_sm{}:
      1
    case Ui.icon_lg{}:
      2

def icon.size(ms: List<&2, Ui.Icon>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{m, rest}:
      U32.max(icon.code(m), icon.size(rest))

# A square icon box of `px`; its strokes take the ink's color (stroke: currentColor).
def glyph(+px: U32) -> View.Look:
  View.look([View.width{View.fix{px}}, View.height{View.fix{px}}], [], [], [])

# `.icon`, `.icon--sm`, `.icon--lg`.
def icon(+ms: List<&2, Ui.Icon>) -> View.Look:
  +z = icon.size(ms)
  glyph(pick(U32, U32.is_eq(z, 1), T.icon_sm(), pick(U32, U32.is_eq(z, 2), T.icon_lg(), T.icon_md())))

# An icon in a color of its own (`.disclosure__chevron`, `.menu__check`).
def icon_in(+ms: List<&2, Ui.Icon>, +c: U32) -> View.Look:
  +z = icon.size(ms)
  +px = pick(U32, U32.is_eq(z, 1), T.icon_sm(), pick(U32, U32.is_eq(z, 2), T.icon_lg(), T.icon_md()))
  View.look([View.width{View.fix{px}}, View.height{View.fix{px}}], [], [View.color{c}], [])

# ---------- Button ----------

# Tone: 0 accent (the default), 1 neutral, 2 danger (later in ui.css, so it wins over neutral).
def btn.tone(+m: Ui.Btn) -> U32:
  match m:
    case Ui.btn_neutral{}:
      1
    case Ui.btn_danger{}:
      2
    case _:
      0

# Style, in ui.css's order: 0 the plain .btn, 1 filled (and primary), 2 tinted, 3 bordered, 4 plain,
# 5 ghost, 6 link.
def btn.style(+m: Ui.Btn) -> U32:
  match m:
    case Ui.btn_filled{}:
      1
    case Ui.btn_primary{}:
      1
    case Ui.btn_tinted{}:
      2
    case Ui.btn_bordered{}:
      3
    case Ui.btn_plain{}:
      4
    case Ui.btn_ghost{}:
      5
    case Ui.btn_link{}:
      6
    case _:
      0

# Size: 0 md, 1 sm, 2 lg, 3 xl.
def btn.size(+m: Ui.Btn) -> U32:
  match m:
    case Ui.btn_sm{}:
      1
    case Ui.btn_lg{}:
      2
    case Ui.btn_xl{}:
      3
    case _:
      0

# Shape: 0 by the size, 1 round or pill (radius_full), 2 sharp.
def btn.shape(+m: Ui.Btn) -> U32:
  match m:
    case Ui.btn_round{}:
      1
    case Ui.btn_pill{}:
      1
    case Ui.btn_sharp{}:
      2
    case _:
      0

# Flags: 1 wide, 2 icon, 4 toggle, 8 reveal, 16 hold, 32 async, 64 extend.
def btn.flag(+m: Ui.Btn) -> U32:
  match m:
    case Ui.btn_wide{}:
      1
    case Ui.btn_icon{}:
      2
    case Ui.btn_toggle{}:
      4
    case Ui.btn_reveal{}:
      8
    case Ui.btn_hold{}:
      16
    case Ui.btn_async{}:
      32
    case Ui.btn_extend{}:
      64
    case _:
      0

def btn.max(~f: @+m: Ui.Btn -> U32, ms: List<&2, Ui.Btn>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{m, rest}:
      U32.max(f(m), btn.max(~f, rest))

def btn.flags(ms: List<&2, Ui.Btn>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{m, rest}:
      (btn.flag(m) .|. btn.flags(rest) : U32)

def has(+flags: U32, +bit: U32) -> Bool:
  U32.is_ne((flags .&. bit : U32), 0)

# A button's colors: its background, its border (clear: transparent, still taking its width) and its text.
type Cols is Data:
  Cols{bg: View.Color, bd: View.Color, fg: U32}

def tone.main(+th: Theme, +t: U32) -> U32:
  pick(U32, U32.is_eq(t, 1), col(th, c_text{}), pick(U32, U32.is_eq(t, 2), col(th, c_danger{}), col(th, c_accent{})))

def tone.soft(+th: Theme, +t: U32) -> U32:
  pick(U32, U32.is_eq(t, 1), col(th, c_surface_2{}), pick(U32, U32.is_eq(t, 2), col(th, c_danger_soft{}), col(th, c_accent_soft{})))

def tone.fg(+th: Theme, +t: U32) -> U32:
  pick(U32, U32.is_eq(t, 1), col(th, c_surface{}), col(th, c_accent_fg{}))

def tone.text(+th: Theme, +t: U32) -> U32:
  pick(U32, U32.is_eq(t, 1), col(th, c_text{}), pick(U32, U32.is_eq(t, 2), col(th, c_danger_text{}), col(th, c_accent_text{})))

def clear() -> View.Color:
  View.clear{}

def rgb(+c: U32) -> View.Color:
  View.rgb{c}

# The colors at rest, by style (.btn, --filled, --tinted, --bordered, --plain, --ghost, --link).
def btn.style_cols(+th: Theme, +s: U32, +t: U32) -> Cols:
  pick(Cols, U32.is_eq(s, 1), Cols{rgb(tone.main(th, t)), rgb(tone.main(th, t)), tone.fg(th, t)},
  pick(Cols, U32.is_eq(s, 2), Cols{rgb(tone.soft(th, t)), clear(), tone.text(th, t)},
  pick(Cols, U32.is_eq(s, 3), Cols{rgb(col(th, c_surface{})), rgb(col(th, c_border_strong{})), tone.text(th, t)},
  pick(Cols, U32.is_eq(s, 4), Cols{clear(), clear(), tone.text(th, t)},
  pick(Cols, U32.is_eq(s, 5), Cols{clear(), clear(), col(th, c_text_2{})},
  pick(Cols, U32.is_eq(s, 6), Cols{clear(), clear(), tone.text(th, t)},
    Cols{rgb(col(th, c_surface{})), rgb(col(th, c_border_strong{})), col(th, c_text{})}))))))

# The colors at rest. A pressed toggle (`.btn--toggle[aria-pressed="true"]`) is the tinted tone with its
# border; the current ghost (`.btn--ghost[aria-current="page"]`) is on surface-2 in the text color.
def btn.rest(+th: Theme, +s: U32, +t: U32, +pressed: Bool, +current: Bool) -> Cols:
  pick(Cols, pressed, Cols{rgb(tone.soft(th, t)), rgb(tone.main(th, t)), tone.text(th, t)},
    pick(Cols, current && U32.is_eq(s, 5), Cols{rgb(col(th, c_surface_2{})), clear(), col(th, c_text{})}, btn.style_cols(th, s, t)))

def bright.col(+c: View.Color) -> View.Color:
  match c:
    case View.clear{}:
      View.clear{}
    case View.rgb{h}:
      View.rgb{bright(h)}

# brightness() over the whole box: background, border and text.
def bright.cols(+c: Cols) -> Cols:
  match c:
    case Cols{bg, bd, fg}:
      Cols{bright.col(bg), bright.col(bd), bright(fg)}

def with_bg(+c: Cols, +bg: View.Color) -> Cols:
  match c:
    case Cols{old, bd, fg}:
      Cols{bg, bd, fg}

def with_fg(+c: Cols, +fg: U32) -> Cols:
  match c:
    case Cols{bg, bd, old}:
      Cols{bg, bd, fg}

# The colors on hover, from the colors at rest. Filled and tinted brighten (a pressed toggle too: the
# filter still applies over its colors); the others change the background (and the ghost its text); a
# pressed toggle keeps its own background (its rule is later in ui.css than the hovers).
def btn.hover(+th: Theme, +s: U32, +t: U32, +pressed: Bool, +rest: Cols) -> Cols:
  pick(Cols, U32.is_eq(s, 1) || U32.is_eq(s, 2), bright.cols(rest),
  pick(Cols, pressed, rest,
  pick(Cols, U32.is_eq(s, 4), with_bg(rest, rgb(tone.soft(th, t))),
  pick(Cols, U32.is_eq(s, 5), with_fg(with_bg(rest, rgb(col(th, c_surface_2{}))), col(th, c_text{})),
  pick(Cols, U32.is_eq(s, 6), rest,
    with_bg(rest, rgb(col(th, c_surface_2{}))))))))

def bg.edit(+c: View.Color) -> List<&2, View.SkinSet>:
  match c:
    case View.clear{}:
      [View.no_bg{}]
    case View.rgb{h}:
      [View.bg{h}]

def bd.edit(+w: U32, +c: View.Color) -> List<&2, View.SkinSet>:
  match c:
    case View.clear{}:
      []
    case View.rgb{h}:
      [View.border{w, h}]

def bd.recolor(+c: View.Color) -> List<&2, View.SkinSet>:
  match c:
    case View.clear{}:
      []
    case View.rgb{h}:
      [View.border_col{h}]

def cols.skin(+w: U32, +c: Cols) -> List<&2, View.SkinSet>:
  match c:
    case Cols{bg, bd, fg}:
      cat(View.SkinSet, bg.edit(bg), bd.edit(w, bd))

def cols.over(+c: Cols) -> List<&2, View.SkinSet>:
  match c:
    case Cols{bg, bd, fg}:
      cat(View.SkinSet, bg.edit(bg), bd.recolor(bd))

def cols.fg(+c: Cols) -> U32:
  match c:
    case Cols{bg, bd, fg}:
      fg

# The horizontal padding before the border, by what ui.css lets win: a wide button's room, a reveal's
# room (its label plus half the icon it brings), an extend's or an icon button's none, a link's none
# (unless a size sets one), else the size's.
def btn.pad_x(+z: U32, +flags: U32, +link: Bool) -> U32:
  pick(U32, has(flags, 1), by_size(z, T.btn_wide_padding_x(), T.btn_wide_padding_x_sm(), T.btn_wide_padding_x_lg(), T.btn_wide_padding_x_xl()),
  pick(U32, has(flags, 8), (T.btn_padding_x() + (T.icon_md() + T.space_1()) / 2 : U32),
  pick(U32, has(flags, 64) || has(flags, 2) || (link && U32.is_eq(z, 0)), T.space_0(),
    by_size(z, T.btn_padding_x(), T.btn_padding_x_sm(), T.btn_padding_x_lg(), T.btn_padding_x_xl()))))

def btn.radius(+z: U32, +shape: U32) -> U32:
  pick(U32, U32.is_eq(shape, 1), T.radius_full(), pick(U32, U32.is_eq(shape, 2), T.space_0(), pick(U32, U32.is_eq(z, 1), T.radius_sm(), T.btn_radius())))

def btn.height(+z: U32, +link: Bool) -> View.Size:
  pick(View.Size, link && U32.is_eq(z, 0), View.hug{}, View.fix{by_size(z, T.btn_height(), T.control_sm(), T.control_lg(), T.control_xl())})

def btn.width(+z: U32, +icon: Bool) -> View.Size:
  pick(View.Size, icon, View.fix{by_size(z, T.control_md(), T.control_sm(), T.control_lg(), T.control_xl())}, View.hug{})

def btn.gap(+z: U32, +flags: U32) -> U32:
  pick(U32, has(flags, 64), T.space_0(), pick(U32, U32.is_eq(z, 3), T.space_2(), T.space_1()))

def btn.text_size(+z: U32) -> List<&2, View.InkSet>:
  pick(List<&2, View.InkSet>, U32.is_eq(z, 1), [View.size{T.text_sm()}], pick(List<&2, View.InkSet>, U32.is_eq(z, 3), [View.size{T.text_lg()}], []))

def btn.of(+th: Theme, +t: U32, +s: U32, +z: U32, +shape: U32, +flags: U32, +on: Bool, +current: Bool) -> View.Look:
  +link = U32.is_eq(s, 6)
  +b = pick(U32, link, 0, T.border_width())
  +px = (btn.pad_x(z, flags, link) + b : U32)
  +pressed = on && has(flags, 4)
  +rest = btn.rest(th, s, t, pressed, current)
  +hov = btn.hover(th, s, t, pressed, rest)
  +centered = has(flags, 2) || has(flags, 8) || has(flags, 16) || has(flags, 32)
  View.look(
    [View.dir{View.row{}}, View.gap{btn.gap(z, flags)}, View.pad{b, px, b, px}, View.height{btn.height(z, link)}, View.width{btn.width(z, has(flags, 2))}, View.align{View.center{}}, View.justify{pick(View.Justify, centered, View.pack_center{}, View.pack_start{})}],
    cat(View.SkinSet, cols.skin(b, rest), opt(View.SkinSet, has(flags, 16), View.clip{}, [View.radius{btn.radius(z, shape)}])),
    View.face{Face.medium()} <> View.color{cols.fg(rest)} <> btn.text_size(z),
    [View.on_hover{cols.over(hov), [View.color{cols.fg(hov)}]}, outline(th), disabled()])

# `.btn` and its modifiers, with what ui.css reads from the attributes: `on` is aria-pressed="true"
# (a pressed look only with btn_toggle{}), `current` is aria-current="page" (only the ghost reads it).
def btn_as(+th: Theme, +ms: List<&2, Ui.Btn>, +on: Bool, +current: Bool) -> View.Look:
  +s0 = btn.max(~btn.style, ms)
  +t = btn.max(~btn.tone, ms)
  +s = pick(U32, U32.is_eq(s0, 4) && U32.is_eq(t, 1), 5, s0)
  btn.of(th, t, s, btn.max(~btn.size, ms), btn.max(~btn.shape, ms), btn.flags(ms), on, current)

def btn(+th: Theme, +ms: List<&2, Ui.Btn>) -> View.Look:
  btn_as(th, ms, False{}, False{})

# The icon inside an icon button: icon_md, or icon_xl in `.btn--xl.btn--icon`.
def btn_glyph(+ms: List<&2, Ui.Btn>) -> View.Look:
  glyph(pick(U32, U32.is_eq(btn.max(~btn.size, ms), 3) && has(btn.flags(ms), 2), T.icon_xl(), T.icon_md()))

# ---------- Segmented ----------

# `.segmented`: a row of items, hairline padding and gap, on surface-2 in a border. Its height is the
# items' (segmented_item) plus padding and border on both sides: control_md.
def segmented(+th: Theme, +ms: List<&2, Ui.Seg>) -> View.Look:
  +p = (T.segmented_padding() + T.border_width() : U32)
  View.look([View.dir{View.row{}}, View.gap{T.space_hairline()}, View.pad_all{p}],
    [View.bg{col(th, c_surface_2{})}, View.border{T.border_width(), col(th, c_border{})}, View.radius{T.segmented_outer_radius()}], [], [])

def seg.has(+want: U32, ms: List<&2, Ui.Seg>) -> Bool:
  match ms:
    case Nil{}:
      False{}
    case Con{Ui.seg_icons{}, rest}:
      U32.is_eq(want, 1) || seg.has(want, rest)
    case Con{Ui.seg_extend{}, rest}:
      U32.is_eq(want, 2) || seg.has(want, rest)
    case Con{m, rest}:
      seg.has(want, rest)

# What a segmented's modifiers change in each of its items' layout: `.segmented--icons button` is
# segmented_item + space_1 wide with no padding, its icon centered; `.segmented--extend > button` has
# space_2 of padding.
def seg_item(+ms: List<&2, Ui.Seg>) -> List<&2, View.LaySet>:
  pick(List<&2, View.LaySet>, seg.has(1, ms), [View.width{View.fix{(T.segmented_item() + T.space_1() : U32)}}, View.pad_all{T.space_0()}, View.justify{View.pack_center{}}],
    pick(List<&2, View.LaySet>, seg.has(2, ms), [View.pad_xy{T.space_2(), 0}], []))

# `.segmented button`, pressed or not. Pressed: the surface, the text color and a hairline ring in the
# border color (box-shadow 0 0 0 1px). `font: inherit`, so it keeps the parent's weight.
def choice(+th: Theme, +on: Bool) -> View.Look:
  View.look([View.dir{View.row{}}, View.height{View.fix{T.segmented_item()}}, View.pad_xy{T.space_3(), 0}, View.align{View.center{}}, View.justify{View.pack_center{}}],
    pick(List<&2, View.SkinSet>, on, [View.bg{col(th, c_surface{})}, View.ring{T.border_width(), col(th, c_border{}), 0}, View.radius{T.segmented_inner_radius()}], [View.radius{T.segmented_inner_radius()}]),
    [View.color{pick(U32, on, col(th, c_text{}), col(th, c_text_2{}))}, View.wrapping{View.nowrap{}}],
    [disabled()])

# ---------- Dropdown and menu ----------

# `.dropdown`: an inline row around its button; the menu is a layer.
def dropdown() -> View.Look:
  View.look([View.dir{View.row{}}], [], [], [])

def menu.has(+want: U32, ms: List<&2, Ui.Menu>) -> Bool:
  match ms:
    case Nil{}:
      False{}
    case Con{Ui.menu_end{}, rest}:
      U32.is_eq(want, 1) || menu.has(want, rest)
    case Con{Ui.menu_up{}, rest}:
      U32.is_eq(want, 2) || menu.has(want, rest)
    case Con{Ui.menu_wide{}, rest}:
      U32.is_eq(want, 3) || menu.has(want, rest)

# `.menu`: a column at least space_8 * 3 wide (menu_wide wide with `--wide`, and no top padding), items
# stretched, hairline padding and gap, on the surface in a border, with the float shadow.
def menu(+th: Theme, +ms: List<&2, Ui.Menu>) -> View.Look:
  +b = T.border_width()
  +p = (T.space_hairline() + b : U32)
  +wide = menu.has(3, ms)
  View.look(
    [View.gap{T.space_hairline()}, View.pad{pick(U32, wide, b, p), p, p, p}, View.min_w{(T.space_8() * 3 : U32)}, View.width{pick(View.Size, wide, View.fix{T.menu_wide()}, View.hug{})}, View.align{View.stretch{}}],
    [View.bg{col(th, c_surface{})}, View.border{b, col(th, c_border{})}, View.radius{T.radius_md()}, View.shadow{}], [], [])

# Where a menu opens, against the box of the node with native id `id` (its button's mark): space_1
# under it at its left edge, at its right edge with `--end`, over it with `--up`.
def menu_at(+ms: List<&2, Ui.Menu>, +id: U32) -> View.Anchor:
  +al = pick(View.Align, menu.has(1, ms), View.end{}, View.start{})
  pick(View.Anchor, menu.has(2, ms), View.above{id, al, T.space_1()}, View.below{id, al, T.space_1()})

# `.menu__item` (a button made `display: flex`, so block-level): a row as tall as a control, its label in text-2 (the text color when checked, hovered
# or focused, and on surface-2 then).
def menu_item(+th: Theme, +checked: Bool) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.height{View.fix{T.control_md()}}, View.pad_xy{T.space_2(), 0}, View.align{View.center{}}, block()],
    [View.radius{T.radius_sm()}],
    [View.color{pick(U32, checked, col(th, c_text{}), col(th, c_text_2{}))}, View.wrapping{View.nowrap{}}],
    [View.on_hover{[View.bg{col(th, c_surface_2{})}], [View.color{col(th, c_text{})}]}, View.on_focus{[View.bg{col(th, c_surface_2{})}], [View.color{col(th, c_text{})}]}, disabled()])

# `.menu__item > span`: the label takes the room left.
def menu_label() -> View.Look:
  View.look([View.width{View.fill{1}}], [], [], [])

# `.separator`: a hairline in the border color, as wide as its parent.
def separator(+th: Theme) -> View.Look:
  View.look([block(), View.height{View.fix{T.border_width()}}],
    [View.border_on{T.border_width(), col(th, c_border{}), View.Sides{True{}, False{}, False{}, False{}}}], [], [])

# ---------- Input and field ----------

def inp.code(+m: Ui.Inp) -> U32:
  match m:
    case Ui.input_sm{}:
      1
    case Ui.input_lg{}:
      2
    case Ui.input_xl{}:
      3
    case Ui.input_mono{}:
      0

def inp.size(ms: List<&2, Ui.Inp>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{m, rest}:
      U32.max(inp.code(m), inp.size(rest))

def inp.mono(ms: List<&2, Ui.Inp>) -> Bool:
  match ms:
    case Nil{}:
      False{}
    case Con{Ui.input_mono{}, rest}:
      True{}
    case Con{m, rest}:
      inp.mono(rest)

# `.input`: as tall as a control of its size, space_2 of padding (space_3 lg, space_4 xl), a text-3
# border, the surface. Focused: an accent border and an accent-soft halo. `invalid` is
# aria-invalid="true": a danger border and a danger-soft halo. `--mono` is the mono face at text_sm;
# `--xl` sets text_lg after it.
def input(+th: Theme, +ms: List<&2, Ui.Inp>, +invalid: Bool) -> View.Look:
  +z = inp.size(ms)
  +mono = inp.mono(ms)
  +b = T.border_width()
  +px = (by_size(z, T.space_2(), T.space_2(), T.space_3(), T.space_4()) + b : U32)
  +fs = pick(List<&2, View.InkSet>, U32.is_eq(z, 3), [View.size{T.text_lg()}], pick(List<&2, View.InkSet>, U32.is_eq(z, 1) || mono, [View.size{T.text_sm()}], []))
  View.look([View.height{View.fix{by_size(z, T.control_md(), T.control_sm(), T.control_lg(), T.control_xl())}}, View.pad{b, px, b, px}, View.min_w{0}],
    [View.bg{col(th, c_surface{})}, View.border{b, pick(U32, invalid, col(th, c_danger{}), col(th, c_text_3{}))}, View.radius{T.radius_md()}],
    View.color{col(th, c_text{})} <> opt(View.InkSet, mono, View.face{Face.mono{}}, fs),
    [View.on_focus{[View.border_col{pick(U32, invalid, col(th, c_danger{}), col(th, c_accent{}))}, halo(pick(U32, invalid, col(th, c_danger_soft{}), col(th, c_accent_soft{})))], []}, disabled()])

# `.field` (a label made `display: flex`, column): the label over the control, field_gap apart; the
# column stretches its children (align-items' default), so the control is as wide as the field.
def field() -> View.Look:
  View.look([View.gap{T.field_gap()}, View.align{View.stretch{}}, block()], [], [], [])

# `.field__label` (a span made `display: flex`, so block-level): text_sm, medium, text-2.
def field_label(+th: Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, block()], [], [View.size{T.text_sm()}, View.face{Face.medium()}, View.color{col(th, c_text_2{})}], [])

# ---------- Panel ----------

# `.panel`: the surface in a border, radius_lg, its children in block flow. ui.css does not set its
# display: its tag does (KIT.bend's panel_as puts it through `by_tag`).
def panel(+th: Theme) -> View.Look:
  View.look([View.pad_all{T.border_width()}, View.align{View.stretch{}}],
    [View.bg{col(th, c_surface{})}, View.border{T.border_width(), col(th, c_border{})}, View.radius{T.radius_lg()}], [], [])

# `.panel__header` (a div made `display: flex`): a row, its ends apart, space_2 by space_4 of padding, a border under it, semibold.
def panel_header(+th: Theme) -> View.Look:
  +b = T.border_width()
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.pad{T.space_2(), T.space_4(), (T.space_2() + b : U32), T.space_4()}, View.align{View.center{}}, View.justify{View.between{}}, block()],
    [View.border_on{b, col(th, c_border{}), View.Sides{False{}, False{}, True{}, False{}}}], [View.face{Face.semibold()}], [])

# `.panel__body` (a div): panel_padding all round.
def panel_body() -> View.Look:
  View.look([View.pad_all{T.panel_padding()}, View.align{View.stretch{}}, block()], [], [], [])

# ---------- Disclosure ----------

# `.disclosure`: the <details>, a block.
def disclosure() -> View.Look:
  View.look([View.align{View.stretch{}}, block()], [], [], [])

# `.disclosure > summary` (`display: flex`): a row, space_2 of padding and gap, radius_md; surface-2 on hover, the
# accent-soft halo when focused.
def disclosure_summary(+th: Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.pad_all{T.space_2()}, View.align{View.center{}}, block()],
    [View.radius{T.radius_md()}], [],
    [View.on_hover{[View.bg{col(th, c_surface_2{})}], []}, View.on_focus{[halo(col(th, c_accent_soft{}))], []}])

# `.disclosure__title`: text_lg, semibold, leading_tight.
def disclosure_title() -> View.Look:
  View.look([], [], [View.size{T.text_lg()}, View.face{Face.semibold()}, View.line{leading(T.leading_tight())}], [])

# `.disclosure__chevron`: a small icon in text-3.
def disclosure_chevron(+th: Theme) -> View.Look:
  icon_in([Ui.icon_sm{}], col(th, c_text_3{}))

# `.menu__check`: a small icon in the accent.
def menu_check(+th: Theme) -> View.Look:
  icon_in([Ui.icon_sm{}], col(th, c_accent{}))

# ---------- Dot ----------

# 0 none, then ui.css's order: 1 busy, 2 success, 3 warning, 4 danger.
def dot.code(+m: Ui.Dot) -> U32:
  match m:
    case Ui.dot_busy{}:
      1
    case Ui.dot_success{}:
      2
    case Ui.dot_warning{}:
      3
    case Ui.dot_danger{}:
      4

def dot.tone(ms: List<&2, Ui.Dot>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{m, rest}:
      U32.max(dot.code(m), dot.tone(rest))

# `.dot`: dot_size square, round, a border_strong ring around nothing; a state fills it in its tone.
def dot(+th: Theme, +ms: List<&2, Ui.Dot>) -> View.Look:
  +t = dot.tone(ms)
  +c = pick(U32, U32.is_eq(t, 1), col(th, c_accent{}), pick(U32, U32.is_eq(t, 2), col(th, c_success{}), pick(U32, U32.is_eq(t, 3), col(th, c_warning{}), col(th, c_danger{}))))
  View.look([View.width{View.fix{T.dot_size()}}, View.height{View.fix{T.dot_size()}}],
    pick(List<&2, View.SkinSet>, U32.is_eq(t, 0), [View.border{T.border_width(), col(th, c_border_strong{})}, View.radius{T.radius_full()}], [View.bg{c}, View.border{T.border_width(), c}, View.radius{T.radius_full()}]),
    [], [])

# ---------- Text roles ----------

def role.look(+px: U32, +f: Face.Face, +lead: String, +c: U32) -> View.Look:
  View.look([], [], [View.size{px}, View.face{f}, View.line{leading(lead)}, View.color{c}], [])

# The look of a node by the class the page gives it (`says`, `box`): the four text roles
# (.section-title, .group-title, .item-title, .detail) and the parts that are a text style
# (.disclosure__title, .field__label). Any other class has no look of its own.
def role(+th: Theme, +class: String) -> View.Look:
  pick(View.Look, String.eq(class, "section-title"), role.look(T.role_section(), Face.semibold(), T.leading_tight(), col(th, c_text{})),
  pick(View.Look, String.eq(class, "group-title"), role.look(T.role_group(), Face.semibold(), T.leading_tight(), col(th, c_text{})),
  pick(View.Look, String.eq(class, "item-title"), role.look(T.role_item(), Face.medium(), T.leading_ui(), col(th, c_text{})),
  pick(View.Look, String.eq(class, "detail"), role.look(T.role_detail(), Face.regular(), T.leading_ui(), col(th, c_text_detail{})),
  pick(View.Look, String.eq(class, "disclosure__title"), disclosure_title(),
  pick(View.Look, String.eq(class, "field__label"), field_label(th),
    View.look0()))))))

# ---------- Agent ----------

def agent.px(+size: Ui.AgentSize) -> U32:
  match size:
    case Ui.agent_sm{}:
      T.agent_sm()
    case Ui.agent_lg{}:
      T.agent_lg()

# The face's box: agent_sm or agent_lg square. Nothing is drawn in it natively yet.
def agent(+size: Ui.AgentSize) -> View.Look:
  +px = agent.px(size)
  View.look([View.width{View.fix{px}}, View.height{View.fix{px}}], [], [], [])
