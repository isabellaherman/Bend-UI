# Look of the chat: each chat recipe of ui.css (the conversation, the messages, prose, the code block,
# the turn and its rows, the question that waits, the composer, the side bar, the top bar) as a native
# `View.Look`, read from TOKENS.bend and nothing else, in LOOK.bend's way (theme first, every length a
# token, a border added to the padding). KIT_CHAT.bend puts these looks on its nodes.
#
#   LookChat.msg_me(Look.light{})      the look of <div class="msg msg--me">
#
# The shape is ui.css's default, `[data-radius="rounded"]`: --chat-box-x is space_3, --chat-box-radius
# radius_lg, --chat-card-radius radius_md, --input-radius radius_md. The pill and sharp shapes are not
# read (no theme here holds a shape).
#
# Margins: the native side has no margin. Where ui.css spaces a box by its margin, the box gets the same
# room as padding (only on boxes with no fill or border, so nothing painted moves), or the parent's gap
# when every child has it; each recipe says which.
#
# What a recipe leaves out (ui.css has it, the native side cannot say it yet), beside LOOK.bend's list:
# - `ch`: --measure is 68ch, the advance of "0" in the body face; natively it is 68 times FACE.bend's
#   advance of "0" in Inter Regular at text_md, rounded once (`measure`), so the looks that read it take
#   the loaded fonts (`fs`, in TEXT.bend's box).
# - baseline alignment (`.turn__line`, `.side__label`): rows align their items at the top;
# - `:focus-within` (`.composer__field`): the field's halo cannot follow its textarea's focus;
# - a hover that recolors a descendant (`.turn__more > summary:hover .tool__kind`);
# - the 3 px `margin-bottom` that centers `.composer__send` on the first line of text;
# - the 4 px `margin-right` of `.working > .dot`;
# - `.code-block--clip`'s fading mask (the hidden lines are simply not drawn);
# - inline code's padding (2 by 8): LAYOUT.bend's chip is 2 px outside the text on each side;
# - underlines (links), list markers' exact place (the browser's own), `field-sizing: content`.

import Base
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./FACE.bend as Face
import ./VIEW.bend as View
import ./TEXT.bend as Text
import ./UI.bend as Ui
import ./LOOK.bend as Look

# ---------- Small numbers ----------

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def sub0(+a: U32, +b: U32) -> U32:
  pick(U32, (a > b : U32), (a - b : U32), 0)

def col(+th: Look.Theme, +c: Look.Col) -> U32:
  Look.col(th, c)

# A token's color in the theme: the light token, or its dark twin.
def tone(+th: Look.Theme, +light: String, +dark: String) -> U32:
  match th:
    case Look.light{}:
      Paint.hex(light)
    case Look.dark{}:
      Paint.hex(dark)

# A look with more skin edits over it.
def with_skin(+es: List<&2, View.SkinSet>, +lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{l, sk, ik, st}:
      View.Look.of{l, View.skin.all(es, sk), ik, st}

def with_ink(+es: List<&2, View.InkSet>, +lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{l, sk, ik, st}:
      View.Look.of{l, sk, View.ink.all(es, ik), st}

# A look whose disabled state is the given edits (instead of the half alpha).
def with_disabled(+sk: List<&2, View.SkinSet>, +lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{l, s, ik, st}:
      View.Look.of{l, s, ik, View.states.set(st, View.on_disabled{sk, []})}

# The block-level edit (LOOK.bend's `block`).
def block() -> View.LaySet:
  Look.block()

# ---------- The shape and the measure ----------

def chat_box_x() -> U32:
  T.space_3()

def chat_box_radius() -> U32:
  T.radius_lg()

def chat_card_radius() -> U32:
  T.radius_md()

def input_radius() -> U32:
  T.radius_md()

# One `ch` of the body text, in 1/64 px: the advance of "0" at text_md.
def ch64(+fs: Text.Fbox) -> U32:
  Face.width64(Text.unbox(fs), Face.regular(), T.text_md(), "0")

# --measure (68ch) in whole pixels.
def measure(+fs: Text.Fbox) -> U32:
  ((T.measure_ch() * ch64(fs) + 32) / 64 : U32)

# A line of text in pixels at a size and a leading token.
def line(+px: U32, +lead: String) -> U32:
  Face.line_px(px, Look.hundredths(lead))

# A body line of a message (text_lg at leading_body): the face cell's height, a turn row's mark.
def body_line() -> U32:
  line(T.text_lg(), T.leading_body())

# A line of small text (text_sm at leading_ui): a work row's mark.
# A tool line's texts under its icon: `.turn__line { align-items: baseline }` puts the 14 px icon's
# bottom on the text's baseline, so the browser draws the texts 2 px below the line's top and the row
# 18.8 px tall (measured: Inter at text_sm, leading_ui). Natively the texts take it as padding.
def tool_text_drop() -> U32:
  2

def small_line() -> U32:
  line(T.text_sm(), T.leading_ui())

# ---------- The conversation ----------

# `main.page`: what the window leaves, holding the conversation and, over its bottom, the notes: a stack
# (each child at its corner, stretched to its size).
def page() -> View.Look:
  View.look([View.dir{View.stack{}}, View.width{View.fill{1}}, View.height{View.fill{1}}, View.align{View.stretch{}}, block()], [], [], [])

# `.chat` as the scroll the conversation is: centered at most --measure wide (its padding inside),
# msg_gap between rows. CSS centers it with `margin: 0 auto`; natively the scroll takes the whole room
# (so the wheel works over all of it) and its side padding is what centering leaves, worked out from
# `room`, the width the page gives it. Rows stretch; the scroll aligns at the end, so the person's
# bubble (which hugs) sits at the right, as `.msg--me`'s align-self does. The padding above and below
# (space_7) must scroll with the rows, and a scroll's padding stays put (LAYOUT.bend: the viewport is
# its content box), so it is not padding here: the first and the last row are spacers (`chat_pad`).
def chat(+th: Look.Theme, +fs: Text.Fbox, +room: U32) -> View.Look:
  +inner = sub0(U32.min(measure(fs), room), (2 * T.space_5() : U32))
  +side = ((room - inner) / 2 : U32)
  View.look([View.gap{0}, View.pad{0, side, 0, side}, View.width{View.fill{1}}, View.height{View.fill{1}}, View.align{View.end{}}], [], [], [])

# The spacer row at each end of the conversation: space_7 with the gap after (or before) it.
def chat_pad() -> View.Look:
  View.look([View.height{View.fix{(T.space_7() - T.msg_gap() : U32)}}, block()], [], [], [])

# `.msg`: text_lg at leading_body, long words broken anywhere.
def msg(+th: Look.Theme) -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}, View.wrapping{View.break_any{}}], [])

# `.msg--me`: a bubble at the right, at most msg_max wide, 12 by --chat-box-x of padding, on accent-soft,
# its line breaks kept (pre-wrap).
def msg_me(+th: Look.Theme) -> View.Look:
  View.look([View.self{View.end{}}, View.max_w{T.msg_max()}, View.pad{T.space_3(), chat_box_x(), T.space_3(), chat_box_x()}],
    [View.bg{col(th, Look.c_accent_soft{})}, View.radius{chat_box_radius()}],
    [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}, View.wrapping{View.pre_wrap_any{}}], [])

# `.msg--face`: the face's column (msg_face) and the body, space_3 apart.
def msg_face(+th: Look.Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_3()}, View.align{View.start{}}, block()], [], [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}, View.wrapping{View.break_any{}}], [])

# `.msg__face`: one body line tall, the face centered on it (overflowing it, as `overflow: visible`).
def msg_face_cell() -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{T.msg_face()}}, View.height{View.fix{body_line()}}, View.align{View.center{}}], [], [], [])

# `.msg__face .agent`: the face's box, msg_face square. Nothing is drawn in it natively yet.
def msg_face_slot() -> View.Look:
  View.look([View.width{View.fix{T.msg_face()}}, View.height{View.fix{T.msg_face()}}], [], [], [])

# `.msg__body`: the reply's parts stacked space_3 apart, taking the room left.
def msg_body() -> View.Look:
  View.look([View.gap{T.space_3()}, View.width{View.fill{1}}, View.align{View.stretch{}}], [], [], [])

# `.chat__start`: the face and the composer centered, space_5 apart, space_7 by space_5 of padding.
def chat_start() -> View.Look:
  View.look([View.gap{T.space_5()}, View.pad_xy{T.space_5(), T.space_7()}, View.width{View.fill{1}}, View.height{View.fill{1}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [], [])

# `.chat__start .agent`: the face at agent_xl.
def start_face() -> View.Look:
  View.look([View.width{View.fix{T.agent_xl()}}, View.height{View.fix{T.agent_xl()}}], [], [], [])

# ---------- Prose ----------

# `.prose` (in `.msg`: the size inherited): the text color, its blocks one under the other with no gap
# of their own (each block's margins are its padding, see `spaced`).
def prose(+th: Look.Theme) -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [View.color{col(th, Look.c_text{})}], [])

# A prose block's room above and below, as its padding (KIT_CHAT.bend collapses neighbouring margins
# into it, as CSS does).
def spaced(+top: U32, +bottom: U32, +lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{View.Lay{d, g, View.Pad{t, r, b, l}, w, h, nw, xw, nh, xh, al, j, s, wr}, sk, ik, st}:
      View.Look.of{View.Lay{d, g, View.Pad{(t + top : U32), r, (b + bottom : U32), l}, w, h, nw, xw, nh, xh, al, j, s, wr}, sk, ik, st}

# `.prose p`: a paragraph (its margin 0 0 space_3 is given by `spaced`).
def p() -> View.Look:
  View.look([block()], [], [], [])

# A paragraph of several lines: its lines one under the other (each a span on the web, a <br> between).
def p_lines() -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [], [])

def p_line() -> View.Look:
  View.look([block()], [], [], [])

# <br>: nothing natively (the lines are boxes of their own).
def br() -> View.Look:
  View.look0()

# Headings: `.prose h1` section (semibold, leading_tight), `.prose h2` group (semibold, leading_tight),
# `.msg .prose h3` text_xl at medium; h4 to h6 have no rule in ui.css: the body size at semibold (the
# browser's bold).
def heading(+k: U32) -> View.Look:
  pick(View.Look, U32.is_eq(k, 1), View.look([block()], [], [View.size{T.role_section()}, View.face{Face.semibold()}, View.line{Look.leading(T.leading_tight())}], []),
  pick(View.Look, U32.is_eq(k, 2), View.look([block()], [], [View.size{T.role_group()}, View.face{Face.semibold()}, View.line{Look.leading(T.leading_tight())}], []),
  pick(View.Look, U32.is_eq(k, 3), View.look([block()], [], [View.size{T.text_xl()}, View.face{Face.medium()}], []),
    View.look([block()], [], [View.face{Face.semibold()}], []))))

# A heading's margins (top, bottom): h1 0 / space_3, h2 space_6 / space_2, h3 (in `.msg`) space_4 /
# space_3; h4 to h6 take h3's (ui.css has none; the browser's 1.33em is no token).
def heading_top(+k: U32) -> U32:
  pick(U32, U32.is_eq(k, 1), 0, pick(U32, U32.is_eq(k, 2), T.space_6(), T.space_4()))

# A reply's h4: ui.css gives `.prose` no h4 rule, so the browser's own margins hold, 1.33em above and
# below (20 px at text_lg), the body's leading; its weight is the browser's bold (700), which FACE does
# not have: semibold.
def h4_margin() -> U32:
  ((T.text_lg() * 133 + 50) / 100 : U32)

# What an open call keeps under it when a row follows it in the same turn
# (`.turn__more[open]:not(.turn__more--flat):not(:last-child)`).
def more_open_after() -> U32:
  T.space_1()

def heading_bottom(+k: U32) -> U32:
  pick(U32, U32.is_eq(k, 2), T.space_2(), T.space_3())

# `.msg .prose :is(ul, ol)`: its items space_1 apart (`.prose li`'s margin); its indent space_5 is the
# marker's column.
def list() -> View.Look:
  View.look([View.gap{T.space_1()}, block(), View.align{View.stretch{}}], [], [], [])

# `.prose li`: the marker in the list's indent, then the item.
def li() -> View.Look:
  View.look([View.dir{View.row{}}, block(), View.align{View.start{}}], [], [], [])

# The marker: a text in the indent (space_5 wide), space_2 in from its left.
def marker() -> View.Look:
  View.look([View.width{View.fix{T.space_5()}}, View.pad{0, 0, 0, T.space_2()}], [], [], [])

def li_text() -> View.Look:
  View.look([View.width{View.fill{1}}], [], [], [])

# <blockquote>: ui.css has no rule; the browser's margins of 40 px (space_6 + space_2) at both sides
# and 1em (text_lg) above and below.
def quote() -> View.Look:
  View.look([View.pad{0, (T.space_6() + T.space_2() : U32), 0, (T.space_6() + T.space_2() : U32)}, block(), View.align{View.stretch{}}], [], [], [])

def quote_margin() -> U32:
  T.text_lg()

# Inline code (`.prose code`, `.msg .prose :not(pre) > code`): mono at text_sm, in the text color, on a
# surface-2 chip with radius_sm.
def code_ink(+th: Look.Theme) -> List<&2, View.InkSet>:
  [View.face{Face.mono{}}, View.size{T.text_sm()}, View.color{col(th, Look.c_text{})}]

def code_chip(+th: Look.Theme) -> View.Skin:
  View.skin([View.bg{col(th, Look.c_surface_2{})}, View.radius{T.radius_sm()}])

# <strong>: semibold. <em>: Inter Italic (FACE.bend's `italic`; at any weight it draws at 400).
def bold_ink() -> List<&2, View.InkSet>:
  [View.face{Face.semibold()}]

def italic_ink() -> List<&2, View.InkSet>:
  [View.face{Face.italic()}]

# `.prose a`: the accent's text color (no underline natively).
def link_ink(+th: Look.Theme) -> List<&2, View.InkSet>:
  [View.color{col(th, Look.c_accent_text{})}]

# An agent's name, a `.link` button: text-2.
def name_ink(+th: Look.Theme) -> List<&2, View.InkSet>:
  [View.color{col(th, Look.c_text_2{})}]

# ---------- Table ----------

# `.prose .table-block` and `table`: text_md at leading_ui, rows one under the other.
def table_block() -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [], [])

def table() -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [View.size{T.text_md()}, View.line{Look.leading(T.leading_ui())}], [])

# A row: its cells side by side, as tall as the tallest (so their rules line up).
def tr() -> View.Look:
  View.look([View.dir{View.row{}}, block(), View.align{View.stretch{}}], [], [], [])

# `.prose :is(th, td)`: space_2 by space_3 of padding (none on the left of the first, the right of the
# last), a rule under it (border, or border-strong under a header; none on the last row). A cell takes
# a share `weight` of the row (see KIT_CHAT.bend's table).
def cell(+th: Look.Theme, +head: Bool, +first: Bool, +last: Bool, +last_row: Bool, +weight: U32) -> View.Look:
  +b = pick(U32, last_row, 0, T.border_width())
  View.look([View.width{View.fill{weight}}, View.pad{T.space_2(), pick(U32, last, 0, T.space_3()), (T.space_2() + b : U32), pick(U32, first, 0, T.space_3())}],
    pick(List<&2, View.SkinSet>, last_row, [], [View.border_on{b, pick(U32, head, col(th, Look.c_border_strong{}), col(th, Look.c_border{})), View.Sides{False{}, False{}, True{}, False{}}}]),
    pick(List<&2, View.InkSet>, head, [View.face{Face.semibold()}], []), [])

# ---------- Code block ----------

def syntax_bg(+th: Look.Theme) -> U32:
  tone(th, T.syntax_bg(), T.dark_syntax_bg())

def syntax_border(+th: Look.Theme) -> U32:
  tone(th, T.syntax_border(), T.dark_syntax_border())

def syntax_fg(+th: Look.Theme) -> U32:
  tone(th, T.syntax_fg(), T.dark_syntax_fg())

def syntax_added(+th: Look.Theme) -> U32:
  tone(th, T.syntax_added(), T.dark_syntax_added())

def syntax_removed(+th: Look.Theme) -> U32:
  tone(th, T.syntax_removed(), T.dark_syntax_removed())

# `.code-block` in a reply: a syntax-border border, --chat-card-radius, clipped, in syntax-fg; on the
# surface inside prose (`.msg .prose .code-block`), on syntax-bg elsewhere.
def code_block(+th: Look.Theme, +in_prose: Bool) -> View.Look:
  View.look([View.pad_all{T.border_width()}, block(), View.align{View.stretch{}}],
    [View.bg{pick(U32, in_prose, col(th, Look.c_surface{}), syntax_bg(th))}, View.border{T.border_width(), syntax_border(th)}, View.radius{chat_card_radius()}, View.clip{}],
    [View.color{syntax_fg(th)}], [])

# `.msg .code-block__head`: its name and what follows at its ends, space_3 apart and space_3 in, a rule
# under it.
def code_head(+th: Look.Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_3()}, View.pad{T.space_3(), T.space_3(), (T.space_3() + T.border_width() : U32), T.space_3()}, View.align{View.center{}}, View.justify{View.between{}}, block()],
    [View.border_on{T.border_width(), syntax_border(th), View.Sides{False{}, False{}, True{}, False{}}}], [], [])

# `.code-block__name`: mono, text_xs, text-2.
def code_name(+th: Look.Theme) -> View.Look:
  View.look([], [], [View.face{Face.mono{}}, View.size{T.text_xs()}, View.color{col(th, Look.c_text_2{})}], [])

# `.code-block__pre`: space_3 above and below, mono text_sm at leading_body, lines kept as written; it
# scrolls sideways.
def code_pre() -> View.Look:
  View.look([View.pad{T.space_3(), 0, T.space_3(), 0}, block(), View.align{View.stretch{}}], [], [View.face{Face.mono{}}, View.size{T.text_sm()}, View.line{Look.leading(T.leading_body())}, View.wrapping{View.pre{}}], [])

# `.code-block__pre code`: the lines as a column as wide as the widest.
def code_lines() -> View.Look:
  View.look([View.align{View.stretch{}}], [], [], [])

# `.code-block__line`: space_3 in on the left, space_4 on the right; an added or removed line in its
# syntax color (SYNTAX.bend's Diff kinds).
def code_line(+th: Look.Theme, +mark: U32) -> View.Look:
  View.look([View.pad{0, T.space_4(), 0, T.space_3()}, block()], [],
    pick(List<&2, View.InkSet>, U32.is_eq(mark, 43), [View.color{syntax_added(th)}], pick(List<&2, View.InkSet>, U32.is_eq(mark, 45), [View.color{syntax_removed(th)}], [])), [])

# `.syntax__add`, `.syntax__del` inside a line: the syntax colors of an added or removed line.
def code_line_mark(+th: Look.Theme, +mark: U32) -> View.Look:
  View.look([], [], [View.color{pick(U32, U32.is_eq(mark, 43), syntax_added(th), syntax_removed(th))}], [])

# `.code-block__more`: a plain neutral small button as wide as the block, its label centered, square,
# a rule over it.
# A tall message clipped (the web app's `.clip` and its `.more`): the bubble at the right with its
# button under it, space_1 apart.
def msg_clip() -> View.Look:
  View.look([View.gap{T.space_1()}, block(), View.align{View.end{}}], [], [], [])

# The button that shows the rest of a tall message, or its head again: a small plain button.
def msg_more(+th: Look.Theme) -> View.Look:
  Look.btn(th, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}])

def code_more(+th: Look.Theme) -> View.Look:
  with_skin([View.radius{0}, View.border_on{T.border_width(), syntax_border(th), View.Sides{True{}, False{}, False{}, False{}}}],
    Look.with_lay([block(), View.justify{View.pack_center{}}], Look.btn(th, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}])))

# `.changes__add`, `.changes__del`: mono, success-text or danger-text.
def change_ink(+th: Look.Theme, +add: Bool) -> View.Look:
  View.look([], [], [View.face{Face.mono{}}, View.color{pick(U32, add, col(th, Look.c_success_text{}), col(th, Look.c_danger_text{}))}], [])

# ---------- A turn ----------

# `.turn`: its rows and groups space_3 apart.
def turn() -> View.Look:
  View.look([View.gap{T.space_3()}, block(), View.align{View.stretch{}}], [], [], [])

# `.turn__more` (a <details>): its summary row, then what it shows.
def more() -> View.Look:
  View.look([block(), View.align{View.stretch{}}], [], [], [])

# `.turn__row`: the mark's column (space_4) and the text, space_2 apart; `--sm` is text_sm at
# leading_ui in text-2, else text_lg at leading_body. As a summary: radius_sm, the accent-soft halo when
# focused.
def row(+th: Look.Theme, +sm: Bool, +summary: Bool) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.align{View.start{}}, block()],
    pick(List<&2, View.SkinSet>, summary, [View.radius{T.radius_sm()}], []),
    pick(List<&2, View.InkSet>, sm, [View.size{T.text_sm()}, View.line{Look.leading(T.leading_ui())}, View.color{col(th, Look.c_text_2{})}], [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}]),
    pick(List<&2, View.When>, summary, [View.on_focus{[Look.halo(col(th, Look.c_accent_soft{}))], []}], []))

# `.turn__mark`: one line of its row tall, its content centered, in text-3 (success-text or
# warning-text with `--success`, `--warning`: tone 1, 2).
def mark(+th: Look.Theme, +sm: Bool, +tone: U32) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{T.space_4()}}, View.height{View.fix{pick(U32, sm, small_line(), body_line())}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [],
    [View.color{pick(U32, U32.is_eq(tone, 1), col(th, Look.c_success_text{}), pick(U32, U32.is_eq(tone, 2), col(th, Look.c_warning_text{}), col(th, Look.c_text_3{})))}], [])

# `.turn__main`: what the row says, a column space_2 apart (space_3 in `.ask`), taking the room left.
def main(+gap: U32) -> View.Look:
  View.look([View.gap{gap}, View.width{View.fill{1}}, View.align{View.stretch{}}], [], [], [])

# `.turn__line`: one line of parts, space_2 apart.
def line_row() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.align{View.start{}}, block()], [], [], [])

# `.tool__kind`: semibold, text-2, at least menu_lead wide.
def tool_kind(+th: Look.Theme) -> View.Look:
  View.look([View.min_w{T.menu_lead()}], [], [View.face{Face.semibold()}, View.color{col(th, Look.c_text_2{})}, View.wrapping{View.nowrap{}}], [])

# `.turn__line .tool__what`: the text color, one line ending in "…", taking the room left; `mono`.
def tool_what(+th: Look.Theme, +mono: Bool) -> View.Look:
  View.look([View.width{View.fill{1}}, View.min_w{0}], [], View.color{col(th, Look.c_text{})} <> View.wrapping{View.ellipsis{}} <> pick(List<&2, View.InkSet>, mono, [View.face{Face.mono{}}], []), [])

# `.tool__meta`: text-detail.
def tool_meta(+th: Look.Theme) -> View.Look:
  View.look([], [], [View.color{col(th, Look.c_text_detail{})}, View.wrapping{View.nowrap{}}], [])

# The tool's icon before its kind: a small icon in text-3 (`.tool > summary > .icon`'s color).
def tool_icon(+th: Look.Theme) -> View.Look:
  Look.icon_in([Ui.icon_sm{}], col(th, Look.c_text_3{}))

# `.turn__out` under its summary (`.turn__more > :not(summary)`'s margin space_1 above, space_4 +
# space_2 in): mono text_sm at leading_ui in text-2, line breaks kept (danger-text when it failed).
def out(+th: Look.Theme, +error: Bool) -> View.Look:
  View.look([View.pad{T.space_1(), 0, 0, (T.space_4() + T.space_2() : U32)}, block()], [],
    [View.face{Face.mono{}}, View.size{T.text_sm()}, View.line{Look.leading(T.leading_ui())}, View.color{pick(U32, error, col(th, Look.c_danger_text{}), col(th, Look.c_text_2{}))}, View.wrapping{View.pre_wrap{}}], [])

# What a flat `.turn__more--flat` shows (`margin: space_2 0 0`): its rows, from the mark's column.
def flat_body() -> View.Look:
  View.look([View.pad{T.space_2(), 0, 0, 0}, View.gap{T.msg_gap()}, block(), View.align{View.stretch{}}], [], [], [])

# `.turn__note`: text_sm at leading_ui in text-2 (danger-text with `--error`).
def note(+th: Look.Theme, +error: Bool) -> View.Look:
  View.look([block()], [], [View.size{T.text_sm()}, View.line{Look.leading(T.leading_ui())}, View.color{pick(U32, error, col(th, Look.c_danger_text{}), col(th, Look.c_text_2{}))}], [])

# `.turn__actions`: buttons at the end, space_2 apart, wrapping.
def actions() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.justify{View.pack_end{}}, View.wrap_rows{}, block()], [], [], [])

# ---------- Working ----------

# `.working`: a dot, the verb, what, how long; text_sm in text-2 on the surface, 12 by --chat-box-x.
def working(+th: Look.Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.pad{T.space_3(), chat_box_x(), T.space_3(), chat_box_x()}, View.align{View.center{}}, block()],
    [View.bg{col(th, Look.c_surface{})}, View.radius{chat_box_radius()}],
    [View.size{T.text_sm()}, View.color{col(th, Look.c_text_2{})}], [])

# `.working > .dot`: working_dot square.
def working_dot() -> List<&2, View.LaySet>:
  [View.width{View.fix{T.working_dot()}}, View.height{View.fix{T.working_dot()}}]

# `.working__verb`: semibold in the text color.
def working_verb(+th: Look.Theme) -> View.Look:
  View.look([], [], [View.face{Face.semibold()}, View.color{col(th, Look.c_text{})}, View.wrapping{View.nowrap{}}], [])

# `.working__what`: one line ending in "…", taking the room (so `.working__time` goes to the end).
def working_what() -> View.Look:
  View.look([View.width{View.fill{1}}, View.min_w{0}], [], [View.wrapping{View.ellipsis{}}], [])

# `.working__time`: text-detail.
def working_time(+th: Look.Theme) -> View.Look:
  View.look([], [], [View.color{col(th, Look.c_text_detail{})}, View.wrapping{View.nowrap{}}], [])

# ---------- The question that waits ----------

# `.ask`: at most --measure wide, centered, space_3 of padding, an accent border with the accent-soft
# halo, --chat-box-radius, on the surface; it never grows past three composers (it scrolls inside).
def ask(+th: Look.Theme, +fs: Text.Fbox) -> View.Look:
  +p = (T.space_3() + T.border_width() : U32)
  View.look([View.pad_all{p}, View.width{View.fill{1}}, View.max_w{measure(fs)}, View.max_h{(T.composer_max() * 3 : U32)}, View.self{View.center{}}, View.align{View.stretch{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border{T.border_width(), col(th, Look.c_accent{})}, View.radius{chat_box_radius()}, View.ring{T.focus_halo(), col(th, Look.c_accent_soft{}), 0}],
    [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}], [])

# A question that no longer waits (a closed card): the same box with the plain border and no accent
# halo, so it does not look like one that waits.
def ask_quiet(+th: Look.Theme, +fs: Text.Fbox) -> View.Look:
  +p = (T.space_3() + T.border_width() : U32)
  View.look([View.pad_all{p}, View.width{View.fill{1}}, View.max_w{measure(fs)}, View.max_h{(T.composer_max() * 3 : U32)}, View.self{View.center{}}, View.align{View.stretch{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border{T.border_width(), col(th, Look.c_border{})}, View.radius{chat_box_radius()}],
    [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}], [])

# `.ask__title`: medium, the text color, long words broken anywhere.
def ask_title(+th: Look.Theme) -> View.Look:
  View.look([block()], [], [View.face{Face.medium()}, View.color{col(th, Look.c_text{})}, View.wrapping{View.break_any{}}], [])

# ---------- The composer ----------

# `.composer`: space_3 above, space_5 on the sides and below, on the page's ground; what it holds
# centered, with nothing between (ui.css puts no room between a question, the banner and the box).
def composer(+th: Look.Theme) -> View.Look:
  View.look([View.gap{0}, View.pad{T.space_3(), T.space_5(), T.space_5(), T.space_5()}, View.align{View.center{}}, block()], [View.bg{col(th, Look.c_bg{})}], [], [])

# `.composer__box`: at most --measure wide, centered, a row aligned at the bottom, space_2 apart.
def composer_box(+fs: Text.Fbox) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.width{View.fill{1}}, View.max_w{measure(fs)}, View.align{View.end{}}, View.self{View.center{}}], [], [], [])

# What `.composer__field` leaves inside: control_lg less its padding (hairline) and border, each side.
def field_inner() -> U32:
  (T.control_lg() - T.space_hairline() * 2 - T.border_width() * 2 : U32)

# `.composer__field`: one box holding the text and the send button at its bottom, a hairline of padding,
# a text-3 border, min(--input-radius, radius_lg), the surface.
def composer_field(+th: Look.Theme) -> View.Look:
  +p = (T.space_hairline() + T.border_width() : U32)
  View.look([View.dir{View.row{}}, View.gap{T.space_1()}, View.pad_all{p}, View.width{View.fill{1}}, View.min_w{0}, View.align{View.end{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border{T.border_width(), col(th, Look.c_text_3{})}, View.radius{U32.min(input_radius(), T.radius_lg())}], [], [])

# How many lines the text grows to: composer_max of lines field_inner tall.
def composer_lines() -> U32:
  (T.composer_max() / field_inner() : U32)

# `.composer__text`: as tall as field_inner at least, lines field_inner tall, space_2 in on the sides, the
# text color.
def composer_text(+th: Look.Theme) -> View.Look:
  View.look([View.width{View.fill{1}}, View.min_h{field_inner()}, View.pad{0, T.space_2(), 0, T.space_2()}], [], [View.color{col(th, Look.c_text{})}, View.line{View.lh_px{field_inner()}}], [])

# `.composer__send`: the primary small round icon button; disabled (empty box) it is not drawn and keeps
# its room (`transform: scale(0); opacity: 0`).
def composer_send(+th: Look.Theme) -> View.Look:
  with_disabled([View.opacity{0}], Look.btn(th, [Ui.btn_primary{}, Ui.btn_sm{}, Ui.btn_icon{}, Ui.btn_round{}]))

# ---------- Side bar ----------

# `.side.is-open`: side_width wide, side_padding on the sides, space_1 above and below, items a hairline
# apart, on the surface with a border at its right.
def side(+th: Look.Theme) -> View.Look:
  +b = T.border_width()
  View.look([View.gap{T.space_hairline()}, View.pad{T.space_1(), (T.side_padding() + b : U32), T.space_1(), T.side_padding()}, View.width{View.fix{T.side_width()}}, View.height{View.fill{1}}, View.align{View.stretch{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border_on{b, col(th, Look.c_border{}), View.Sides{False{}, True{}, False{}, False{}}}], [], [])

# `.side__head`: a row, space_1 apart, space_2 under it (its margin, as padding).
def side_head() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_1()}, View.pad{0, 0, T.space_2(), 0}, View.align{View.center{}}, block()], [], [], [])

# `.side__label`: role_detail at leading_ui in text-2, space_3 space_2 space_1 of padding.
def side_label(+th: Look.Theme) -> View.Look:
  View.look([View.pad{T.space_3(), T.space_2(), T.space_1(), T.space_2()}, block()], [], [View.size{T.role_detail()}, View.line{Look.leading(T.leading_ui())}, View.color{col(th, Look.c_text_2{})}, View.wrapping{View.nowrap{}}], [])

# `.side__body`, `.side__section`, `.side__items`: columns, a hairline apart.
def side_col() -> View.Look:
  View.look([View.gap{T.space_hairline()}, block(), View.align{View.stretch{}}], [], [], [])

# `.side .btn`: as wide as the bar, its content at the start, space_2 in on the sides (and its border).
def side_btn() -> List<&2, View.LaySet>:
  [View.width{View.fill{1}}, View.justify{View.pack_start{}}, View.pad{T.border_width(), (T.space_2() + T.border_width() : U32), T.border_width(), (T.space_2() + T.border_width() : U32)}, block()]

# `.side .btn > .side__text`: one line ending in "…" when the bar is too narrow for it.
def side_text() -> View.Look:
  View.look([View.min_w{0}], [], [View.wrapping{View.ellipsis{}}], [])

# `.avatar` (`--accent`): avatar_size round, the first letter centered (text_xs, semibold), surface-2 in
# text-2 (accent-soft in accent-text), ringed avatar_ring in the surface.
def avatar(+th: Look.Theme, +accent: Bool) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}],
    [View.bg{pick(U32, accent, col(th, Look.c_accent_soft{}), col(th, Look.c_surface_2{}))}, View.radius{T.radius_full()}, View.clip{}, View.ring{T.avatar_ring(), col(th, Look.c_surface{}), 0}],
    [View.size{T.text_xs()}, View.face{Face.semibold()}, View.line{View.lh_pct{100}}, View.color{pick(U32, accent, col(th, Look.c_accent_text{}), col(th, Look.c_text_2{}))}], [])

# ---------- The top bar ----------

# `.toolbar`: a row, space_1 apart, space_1 by space_2 of padding, a border under it, on the surface.
def toolbar(+th: Look.Theme) -> View.Look:
  +b = T.border_width()
  View.look([View.dir{View.row{}}, View.gap{T.space_1()}, View.pad{T.space_1(), T.space_2(), (T.space_1() + b : U32), T.space_2()}, View.align{View.center{}}, block()],
    [View.bg{col(th, Look.c_surface{})}, View.border_on{b, col(th, Look.c_border{}), View.Sides{False{}, False{}, True{}, False{}}}], [], [])

# `.toolbar__spacer`: takes the room left.
def spacer() -> View.Look:
  View.look([View.width{View.fill{1}}], [], [], [])

# ---------- Pages around the chat ----------

# `.window`: the side bar, the main column (and the Details panel), on the page's ground.
def window(+th: Look.Theme, +w: U32, +h: U32) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{w}}, View.height{View.fix{h}}, View.align{View.stretch{}}], [View.bg{col(th, Look.c_bg{})}], [], [])

# `.window__main`: a column taking the room left.
def window_main() -> View.Look:
  View.look([View.width{View.fill{1}}, View.min_w{0}, View.align{View.stretch{}}], [], [], [])

# The Details panel: a `.panel` `w` wide, as tall as the window, square (its radius and side borders
# off, a border at its left). ui.css has no side panel; the widths come from the web app (style.css:
# a third column of 360 px, or a layer of 380 px with a shade under 1100 px): `details_column`,
# `details_layer`, `details_breakpoint` are no tokens (listed for the tokens' owner).
def details_column() -> U32:
  360

def details_layer() -> U32:
  380

def details_breakpoint() -> U32:
  1100

def details(+th: Look.Theme, +w: U32) -> View.Look:
  View.look([View.width{View.fix{w}}, View.height{View.fill{1}}, View.pad{0, 0, 0, T.border_width()}, View.align{View.stretch{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border_on{T.border_width(), col(th, Look.c_border{}), View.Sides{False{}, False{}, False{}, True{}}}], [], [])

# The Details' body as a scroll under its heading: the rest of the panel's height.
def details_scroll() -> View.Look:
  View.look([View.height{View.fill{1}}, View.min_h{0}, View.align{View.stretch{}}], [], [], [])

# The shade under a Details layer: black at dialog_backdrop_percent (the web app's is 45%), the whole
# window.
def shade() -> View.Look:
  View.look([View.width{View.fill{1}}, View.height{View.fill{1}}], [View.bg{0}, View.opacity{((255 * T.dialog_backdrop_percent() + 50) / 100 : U32)}], [], [])

# `.section`: its title over its content, space_4 apart; `.section__body` space_5 apart.
def section() -> View.Look:
  View.look([View.gap{T.space_4()}, block(), View.align{View.stretch{}}], [], [], [])

def section_body() -> View.Look:
  View.look([View.gap{T.space_5()}, block(), View.align{View.stretch{}}], [], [], [])

# `.outline__row`: a row, space_2 apart, centered.
def outline_row() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.align{View.center{}}, block()], [], [], [])

# `.outline__item`: a column a hairline apart.
def outline_item() -> View.Look:
  View.look([View.gap{T.space_hairline()}, block(), View.align{View.stretch{}}], [], [], [])

# `.mono`: the mono face.
def mono() -> View.Look:
  View.look([], [], [View.face{Face.mono{}}], [])

# `.page-center`: one thing in the middle of the page, space_5 around.
def page_center() -> View.Look:
  View.look([View.pad_all{T.space_5()}, View.width{View.fill{1}}, View.height{View.fill{1}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [], [])

# `.form`: a column, form_gap apart, its controls as wide as it; in `.page-center` it hugs its widest
# child (grid's place-items: center), at most --measure wide.
def form(+fs: Text.Fbox) -> View.Look:
  View.look([View.gap{T.form_gap()}, View.max_w{measure(fs)}, View.align{View.stretch{}}], [], [], [])

# `.lead`: text_lg at leading_body in text-2.
def lead(+th: Look.Theme) -> View.Look:
  View.look([block()], [], [View.size{T.text_lg()}, View.line{Look.leading(T.leading_body())}, View.color{col(th, Look.c_text_2{})}], [])

# `.heading`: the display face at text_2xl, line-height 1, upper case (the case is not drawn natively).
def heading_role() -> View.Look:
  View.look([block()], [], [View.size{T.text_2xl()}, View.line{View.lh_pct{100}}], [])

# The notes (toasts) over the bottom of the conversation: a column as big as the page, its notes at
# its bottom, centered, space_2 apart, space_3 above the composer. They belong to the conversation's
# column: under the Details' shade, never over the top bar (the page ends there). ui.css has no toast; each note takes the
# web app's way (dark on light: the text color as its ground, the surface as its words), with
# `.tooltip`'s colors and radius_lg, space_2 by space_3 of padding, text_md, at most msg_max wide.
def notes() -> View.Look:
  View.look([View.gap{T.space_2()}, View.pad{0, 0, T.space_3(), 0}, View.width{View.fill{1}}, View.height{View.fill{1}}, View.align{View.center{}}, View.justify{View.pack_end{}}], [], [], [])

def note_box(+th: Look.Theme) -> View.Look:
  View.look([View.pad_xy{T.space_3(), T.space_2()}, View.max_w{T.msg_max()}], [View.bg{col(th, Look.c_text{})}, View.radius{T.radius_lg()}, View.shadow{}], [View.size{T.text_md()}, View.color{col(th, Look.c_surface{})}], [])

# ---------- Added in the second fix round ----------

# A reply's headings as the original page draws them: Markdown's level k on h(min(4, k + 1)), and
# sizes that descend as the browser's own (h2 1.5em, h3 1.17em, h4 1em, bold): text_2xl, text_xl and
# the body size, at semibold; leading_tight for the first two. ui.css's `.msg .prose h3` (text_xl over
# `.prose h2`'s role_group) would draw h3 bigger than h2 on the web: its owner should know.
def reply_heading(+tag: U32) -> View.Look:
  pick(View.Look, U32.is_eq(tag, 2), View.look([block()], [], [View.size{T.text_2xl()}, View.face{Face.semibold()}, View.line{Look.leading(T.leading_tight())}], []),
    pick(View.Look, U32.is_eq(tag, 3), View.look([block()], [], [View.size{T.text_xl()}, View.face{Face.semibold()}, View.line{Look.leading(T.leading_body())}], []),
      View.look([block()], [], [View.face{Face.semibold()}], [])))

# `.composer__bar`: quiet controls under the box, at most --measure wide, centered, a hairline apart,
# space_1 under the box (its margin, as padding).
def composer_bar(+fs: Text.Fbox) -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_hairline()}, View.pad{T.space_1(), 0, 0, 0}, View.width{View.fill{1}}, View.max_w{measure(fs)}, View.self{View.center{}}, View.align{View.center{}}, View.wrap_rows{}], [], [], [])

# The waiting cards: at most `max_h` tall, as wide as the box, focus_halo of room around them. The room
# above and below is the frame's (`cards`), the scroll inside it (`cards_inner`) clips there: a card
# scrolled under the edge is cut inside the frame, its edge never on the composer's or the
# conversation's.
def cards(+fs: Text.Fbox, +max_h: U32) -> View.Look:
  View.look([View.pad{T.focus_halo(), 0, T.focus_halo(), 0}, View.width{View.fill{1}}, View.max_w{(measure(fs) + 2 * T.focus_halo() : U32)}, View.self{View.center{}}, View.align{View.stretch{}}], [], [], [])

# The scroll of the cards inside their frame: the cards space_3 apart (ui.css has nothing between two
# questions), focus_halo at their sides so their halo shows.
def cards_inner(+max_h: U32) -> View.Look:
  View.look([View.gap{T.space_3()}, View.pad{0, T.focus_halo(), 0, T.focus_halo()}, View.width{View.fill{1}}, View.max_h{(max_h - 2 * T.focus_halo() : U32)}, View.align{View.stretch{}}], [], [], [])

# A command line's height in a card (text_sm at leading_body).
def card_line() -> U32:
  line(T.text_sm(), T.leading_body())

# A card's command shown whole in a box of n lines that scrolls (the buttons under it stay).
def card_box(+n: U32) -> View.Look:
  View.look([View.max_h{(n * card_line() + 2 * T.space_3() + 2 * T.border_width() : U32)}, View.align{View.stretch{}}], [], [], [])

# How many lines of a card's command show before "Show N more lines": ui.css's `.code-block--clip`
# (code_clip_lines, under its fade).
def card_lines() -> U32:
  T.code_clip_lines()

# A chunk of the conversation's rows: a column msg_gap apart, as wide as the conversation, its rows
# placed as the conversation places them (stretched, the bubble at the end).
def rows_chunk() -> View.Look:
  View.look([View.gap{T.msg_gap()}, View.pad{T.msg_gap(), 0, 0, 0}, block(), View.align{View.end{}}], [], [], [])

# Rows inside a row of the conversation (an open block's, with no bar): msg_gap apart, no room above
# (the row that holds them brings it).
def rows_col() -> View.Look:
  View.look([View.gap{T.msg_gap()}, block(), View.align{View.end{}}], [], [], [])

# A row of the conversation that is not a chunk (a stream row, a long reply's group): msg_gap above it
# (the conversation's column has no gap of its own: each row brings its room, so a long reply's groups
# can follow each other with the room their blocks keep inside one reply), or `top`; its row placed as
# the conversation places it.
def row_top(+top: U32) -> View.Look:
  View.look([View.pad{top, 0, 0, 0}, block(), View.align{View.end{}}], [], [], [])

# `.side__body` taking the bar's height (its foot, the person, at the bar's bottom).
def side_body() -> View.Look:
  View.look([View.gap{T.space_hairline()}, View.height{View.fill{1}}, block(), View.align{View.stretch{}}], [], [], [])

# ---------- A switch (routines) ----------

# `.switch` (a button with role="switch"): a pill switch_w by switch_h, switch_pad in, its knob at the
# end when on (accent) and at the start when off (border-strong). Written here: the web kit has no
# switch; its sizes follow the toggle's small button.
def switch_w() -> U32:
  32

def switch_h() -> U32:
  18

def switch_pad() -> U32:
  2

def switch_track(+th: Look.Theme, +on: Bool) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{switch_w()}}, View.height{View.fix{switch_h()}}, View.pad{switch_pad(), switch_pad(), switch_pad(), switch_pad()}, View.align{View.center{}}, View.justify{pick(View.Justify, on, View.pack_end{}, View.pack_start{})}],
    [View.bg{pick(U32, on, col(th, Look.c_accent{}), col(th, Look.c_border_strong{}))}, View.radius{T.radius_full()}], [], [])

# `.switch__knob`: a circle filling the track's height, in the accent's foreground (on) or the surface.
def switch_knob(+th: Look.Theme, +on: Bool) -> View.Look:
  View.look([View.width{View.fix{(switch_h() - 2 * switch_pad() : U32)}}, View.height{View.fix{(switch_h() - 2 * switch_pad() : U32)}}],
    [View.bg{pick(U32, on, col(th, Look.c_accent_fg{}), col(th, Look.c_surface{}))}, View.radius{T.radius_full()}], [], [])

# A run's instruction (or a used skill's text), opened under its line, starts under the line's label:
# past the chevron's mark and the line's own icon (each icon_sm wide, space_2 after it) and the label's
# own step in (a hairline).
def run_indent() -> U32:
  (2 * (T.icon_sm() + T.space_2()) + T.space_hairline() : U32)

# Text kept as written (line breaks and spaces), wrapped at spaces, a long word broken anywhere: a
# skill's text, a card field's value. role_detail's size in the text color (not the quiet detail color).
def pre_text(+th: Look.Theme) -> View.Look:
  View.look([block(), View.min_w{0}], [], [View.size{T.role_detail()}, View.line{Look.leading(T.leading_ui())}, View.color{col(th, Look.c_text{})}, View.wrapping{View.pre_wrap_any{}}], [])

# A card's field: its label over its value, a hairline apart.
def card_field() -> View.Look:
  View.look([View.gap{T.space_hairline()}, block(), View.align{View.stretch{}}], [], [], [])

# A card's fields: a column space_2 apart, at most `n` card lines tall (then it scrolls), as wide as the
# card.
def card_fields(+n: U32) -> View.Look:
  View.look([View.gap{T.space_2()}, View.max_h{(n * card_line() + 2 * T.space_3() : U32)}, View.align{View.stretch{}}, block()], [], [], [])

# ---------- A Bot's picture, Create New Bot ----------

# A Bot's picture's box: avatar_size square, its shape inside, its rows centred (a stack of rows for the
# shapes the layout cannot draw as one box: see KIT_CHAT's bot_picture_on).
def picture() -> View.Look:
  View.look([View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [], [])

# The picture's layers: its shape under its letter, avatar_size square, both centred.
def picture_stack() -> View.Look:
  View.look([View.dir{View.stack{}}, View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [], [])

# The rows of a shape the layout cannot fill as one box: a column, centred, avatar_size square.
def picture_rows() -> View.Look:
  View.look([View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [], [])

# The picture's letter: the avatar's (text_xs, semibold, line 100%) in `ink`, centred on the shape.
def picture_letter(+ink: U32) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}], [], [View.size{T.text_xs()}, View.face{Face.semibold()}, View.line{View.lh_pct{100}}, View.color{ink}], [])

# One box of the picture, `w` by `h`, filled with `c`, its corners `r`.
def picture_box(+w: U32, +h: U32, +c: U32, +r: U32) -> View.Look:
  View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [View.bg{c}, View.radius{r}], [], [])

# A round or square picture with the Bot's initial, as `.avatar` (avatar_size, the letter centred,
# text_xs semibold, ringed avatar_ring in the surface) in the given fill and ink, corners `r`.
def picture_face(+r: U32, +fill: U32, +ink: U32, +ring: U32) -> View.Look:
  View.look([View.dir{View.row{}}, View.width{View.fix{T.avatar_size()}}, View.height{View.fix{T.avatar_size()}}, View.align{View.center{}}, View.justify{View.pack_center{}}],
    [View.bg{fill}, View.radius{r}, View.clip{}, View.ring{T.avatar_ring(), ring, 0}],
    [View.size{T.text_xs()}, View.face{Face.semibold()}, View.line{View.lh_pct{100}}, View.color{ink}], [])

# A clear shade over the window (under a menu: a click outside the menu closes it).
def clear_shade() -> View.Look:
  View.look([View.width{View.fill{1}}, View.height{View.fill{1}}], [View.opacity{0}], [], [])

# A side bar row's state words: role_detail in the detail colour, on one line (the name is cut first).
def side_state(+th: Look.Theme) -> View.Look:
  View.look([], [], [View.size{T.role_detail()}, View.line{Look.leading(T.leading_ui())}, View.color{col(th, Look.c_text_detail{})}, View.wrapping{View.nowrap{}}], [])

# `.tag`: tag_height tall, tag_padding_x in on the sides, radius_sm corners, text_xs in the medium face,
# surface-2 in text-2, on one line.
def tag(+th: Look.Theme) -> View.Look:
  View.look([View.dir{View.row{}}, View.height{View.fix{T.tag_height()}}, View.pad{0, T.tag_padding_x(), 0, T.tag_padding_x()}, View.align{View.center{}}],
    [View.bg{col(th, Look.c_surface_2{})}, View.radius{T.radius_sm()}],
    [View.size{T.text_xs()}, View.face{Face.medium()}, View.line{View.lh_pct{100}}, View.color{col(th, Look.c_text_2{})}, View.wrapping{View.nowrap{}}], [])

# A side bar row's name with unread activity: the side text in the semibold face.
def side_text_unread() -> View.Look:
  View.look([View.min_w{0}], [], [View.wrapping{View.ellipsis{}}, View.face{Face.semibold()}], [])

# The Create New Bot dialog: `w` wide, centred over the shade, on the surface with a border and the
# panel's corners, space_5 between its parts and panel_padding in.
def dialog(+th: Look.Theme, +w: U32) -> View.Look:
  View.look([View.width{View.fix{w}}, View.gap{T.space_5()}, View.pad_all{T.panel_padding()}, View.align{View.stretch{}}],
    [View.bg{col(th, Look.c_surface{})}, View.border{T.border_width(), col(th, Look.c_border{})}, View.radius{T.radius_lg()}, View.shadow{}], [], [])

def dialog_w() -> U32:
  420

# The dialog's buttons: a row at its end, space_2 apart.
def dialog_buttons() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_2()}, View.justify{View.pack_end{}}, block()], [], [], [])

# A picker's choices: a row that wraps, space_1 apart.
def picker() -> View.Look:
  View.look([View.dir{View.row{}}, View.gap{T.space_1()}, View.wrap_rows{}, block()], [], [], [])
