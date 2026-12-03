# Kit of the chat: the conversation's pieces as neutral values (VIEW.bend's `Node`), for both drawers,
# in KIT.bend's way. Each node carries the markup README.md and ui.css document for the piece (its tag,
# its classes, its attributes in order) and the native look LOOK_CHAT.bend writes for it; HTML.bend's
# drawer gives that markup (CHAT_LAWS.bend holds each piece to it) and LAYOUT.bend lays it out.
#
#   KitChat.msg_me(Ev, [View.plain{"Why did this law fail?"}])
#   # <div class="msg msg--me">Why did this law fail?</div>; natively a bubble at the right
#
# Themes: every def X has a twin X_on taking the theme right after `Ev`, as KIT.bend's do.
#
# Ids: a scroll (the conversation, a code block's lines, a question) takes its native id from the
# caller; a field takes it from its web id (`Kit.id_of`); hover and focus need a `Kit.mark` around a
# piece, as in KIT.bend.
#
# What the web and the native side do differently, by piece (the native side cannot say these yet):
# - Lists: the browser draws a list's markers itself; the native side draws "•" or "N." in a span the
#   web hides (<span aria-hidden="true" hidden>•</span> before the item's <span>): an element, so it
#   takes no focus and no hit natively.
# - A paragraph of several lines: Html.ts writes <p>a<br>b</p>; a native paragraph cannot hold a line
#   break in a text that wraps anywhere, so each line is a <span> of its own with <br> between.
# - Margins: a prose block's margins become its padding (`prose`), collapsed as CSS collapses them;
#   between two painted blocks (a code block, a rule) the room is lost natively.
# - Tables: a cell takes a share of its row by the longest text of its column (in characters), so the
#   columns line up and the table is as wide as the reply; the browser sizes columns by their content
#   and lets a narrow table hug it.
# - The code block's Copy is a piece the app puts in the head (`code_copy_on`); no line numbers and no colors (see
#   CHAT_LAWS.bend's header); a clipped one simply leaves out the lines past code_clip_lines.
# - Pieces sized by --measure (the conversation, a question, the composer's box, the door's form) take
#   the loaded fonts `fs` (LOOK_CHAT.bend's `measure`).
# - The conversation's room above the first and under the last row is a spacer row (`chat_pad`).
# - The composer's field shows no halo when its text has the focus (`:focus-within`).

import Base
import ./Web.bend as Web
import ./TOKENS.bend as T
import ./VIEW.bend as View
import ./TEXT.bend as Text
import ./UI.bend as Ui
import ./FACE.bend as Face
import ./LOOK.bend as Look
import ./KIT.bend as Kit
import ./LOOK_CHAT.bend as LC

# ---------- Shared ----------

def theme() -> Look.Theme:
  Look.light{}

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def cls(-Ev: Data, +c: String) -> Web.Attr<Ev>:
  Web.attr{"class", c}

def opt(-A: Data, +c: Bool, +x: A, +rest: List<&2, A>) -> List<&2, A>:
  pick(List<&2, A>, c, x <> rest, rest)

def cat(-A: Data, xs: List<&2, A>, +ys: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(A, rest, ys)

def count(-A: Data, xs: List<&2, A>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{x, rest}:
      (1 + count(A, rest) : U32)

# A node's look with its layout edited (KIT.bend's relay, also through a flow).
def relay(-Ev: Data, +es: List<&2, View.LaySet>, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.flow{tag, as, lk, ss}:
      View.flow{tag, as, Look.with_lay(es, lk), ss}
    case _:
      Kit.relay(Ev, es, n)

# A text in a role, on a tag (KIT.bend's says).
def says_on(-Ev: Data, +th: Look.Theme, +tag: String, +class: String, +text: String) -> View.Node<Ev>:
  Kit.says_on(Ev, th, tag, class, text)

# An element with a class and a look of its own.
def el(-Ev: Data, +tag: String, +class: String, +lk: View.Look, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{tag, [Web.attr{"class", class}], lk, kids}

# A text in a look of its own: <tag class="class">text</tag>.
def text_in(-Ev: Data, +tag: String, +class: String, +lk: View.Look, +text: String) -> View.Node<Ev>:
  View.el{tag, [Web.attr{"class", class}], lk, [View.text{text}]}

# The face's slot, as UI.bend's agent writes it (web.js mounts the face), with a look of its own.
def face_slot(-Ev: Data, +size: Ui.AgentSize, +label: String, +lk: View.Look) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"data-ui-agent", "fairy"}, Web.attr{"data-size", Ui.agent_size(size)}, Web.attr{"data-state", "idle"}, Web.attr{"data-mood", "neutral"}, Web.attr{"role", "img"}, Web.attr{"aria-label", label}], lk, []}

# ---------- The conversation ----------

# <main class="page">…</main>: the column the conversation fills.
def page_on(-Ev: Data, +th: Look.Theme, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "main", "page", LC.page(), kids)

def page(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  page_on(Ev, theme(), kids)

# <div class="chat">…</div>: the conversation, a scroll kept at its end while it grows. `room` is the
# width the page gives it (LOOK_CHAT.bend's `chat`), `fs` the loaded fonts (for --measure), `id` its
# native id. Rows that are parts (each
# right inside a mark) make it a virtual scroll (LAYOUT.bend).
def chat_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +room: U32, +id: U32, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.scroll{"div", [Web.attr{"class", "chat"}], LC.chat(th, fs, room), id, View.vertical{}, True{}, kids}

def chat(-Ev: Data, +fs: Text.Fbox, +room: U32, +id: U32, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  chat_on(Ev, theme(), fs, room, id, kids)

# The conversation's first and last row: room above the first message and under the last that scrolls
# with them (LOOK_CHAT.bend's `chat`). Drawn natively only: on the web it is hidden,
# <span aria-hidden="true" hidden></span>, where `.chat`'s own padding does the job. An element:
# it takes no focus and no hit.
def chat_pad_on(-Ev: Data, +th: Look.Theme) -> View.Node<Ev>:
  View.el{"span", [Web.attr{"aria-hidden", "true"}, Web.attr{"hidden", ""}], LC.chat_pad(), []}

def chat_pad(-Ev: Data) -> View.Node<Ev>:
  chat_pad_on(Ev, theme())

# <div class="msg">…</div>: the agent's message.
def msg_on(-Ev: Data, +th: Look.Theme, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "msg", LC.msg(th), kids)

def msg(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  msg_on(Ev, theme(), kids)

# <div class="msg msg--me">…</div>: the person's message, its text as written (a newline is a "\n" in
# a plain span; pre-wrap keeps it on both sides).
def msg_me_on(-Ev: Data, +th: Look.Theme, +spans: List<&2, View.Span<Ev>>) -> View.Node<Ev>:
  View.flow{"div", [Web.attr{"class", "msg msg--me"}], LC.msg_me(th), spans}

def msg_me(-Ev: Data, +spans: List<&2, View.Span<Ev>>) -> View.Node<Ev>:
  msg_me_on(Ev, theme(), spans)

# <div class="msg__body">…</div>: a reply's parts, space_3 apart.
def msg_body_on(-Ev: Data, +th: Look.Theme, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "msg__body", LC.msg_body(), kids)

def msg_body(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  msg_body_on(Ev, theme(), kids)

# <div class="msg msg--face"><div class="msg__face"><div …agent…></div></div><div class="msg__body">…</div></div>:
# the agent's reply with its face (an empty box natively, as KIT.bend's agent).
def msg_face_on(-Ev: Data, +th: Look.Theme, +label: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "msg msg--face", LC.msg_face(th), [el(Ev, "div", "msg__face", LC.msg_face_cell(), [face_slot(Ev, Ui.agent_sm{}, label, LC.msg_face_slot())]), msg_body_on(Ev, th, kids)])

def msg_face(-Ev: Data, +label: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  msg_face_on(Ev, theme(), label, kids)

# <div class="chat__start"><div>…agent…</div>(composer)</div>: an empty chat, the face and the composer
# centered.
def chat_start_on(-Ev: Data, +th: Look.Theme, +label: String, +composer: View.Node<Ev>) -> View.Node<Ev>:
  el(Ev, "div", "chat__start", LC.chat_start(), [View.el{"div", [], View.look0(), [face_slot(Ev, Ui.agent_lg{}, label, LC.start_face())]}, composer])

def chat_start(-Ev: Data, +label: String, +composer: View.Node<Ev>) -> View.Node<Ev>:
  chat_start_on(Ev, theme(), label, composer)

# ---------- Spans ----------

# <code>x</code>: inline code on its chip.
def code_span_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Span<Ev>:
  View.span{"code", [], LC.code_ink(th), LC.code_chip(th), text}

def code_span(-Ev: Data, +text: String) -> View.Span<Ev>:
  code_span_on(Ev, theme(), text)

# <strong>x</strong>
def bold_span_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Span<Ev>:
  View.span{"strong", [], LC.bold_ink(), View.skin0(), text}

def bold_span(-Ev: Data, +text: String) -> View.Span<Ev>:
  bold_span_on(Ev, theme(), text)

# <em>x</em> (no italic face natively yet: LOOK_CHAT.bend's italic_ink).
def italic_span_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Span<Ev>:
  View.span{"em", [], LC.italic_ink(), View.skin0(), text}

def italic_span(-Ev: Data, +text: String) -> View.Span<Ev>:
  italic_span_on(Ev, theme(), text)

# <a href="url" target="_blank" rel="noopener">x</a>, with `msg` sent on a click (the browser also
# follows the link; natively only the message goes, the screen decides).
def link_span_on(-Ev: Data, +th: Look.Theme, +text: String, +url: String, +msg: Ev) -> View.Span<Ev>:
  View.span{"a", [Web.attr{"href", url}, Web.attr{"target", "_blank"}, Web.attr{"rel", "noopener"}, Web.on{Web.click{msg}}], LC.link_ink(th), View.skin0(), text}

def link_span(-Ev: Data, +text: String, +url: String, +msg: Ev) -> View.Span<Ev>:
  link_span_on(Ev, theme(), text, url, msg)

# An agent's name, as the web app draws it (a button), with the design system's link look:
# <button class="link link--icon" type="button">[Name]</button>
def name_span_on(-Ev: Data, +th: Look.Theme, +name: String, +msg: Ev) -> View.Span<Ev>:
  View.span{"button", [Web.attr{"class", "link link--icon"}, Web.attr{"type", "button"}, Web.on{Web.click{msg}}], LC.name_ink(th), View.skin0(), "[" ++ name ++ "]"}

def name_span(-Ev: Data, +name: String, +msg: Ev) -> View.Span<Ev>:
  name_span_on(Ev, theme(), name, msg)

# ---------- Prose ----------

# The margins ui.css gives a prose block (top, bottom), read from its tag and class as `.msg .prose`'s
# rules do, and whether it paints a box (then its margins cannot become padding).
def tag_of(-Ev: Data, +n: View.Node<Ev>) -> String:
  match n:
    case View.el{tag, as, lk, ks}:
      tag
    case View.flow{tag, as, lk, ss}:
      tag
    case View.mark{id, k}:
      tag_of(Ev, k)
    case _:
      ""

def margin_top(+tag: String) -> U32:
  pick(U32, String.eq(tag, "h1"), LC.heading_top(1), pick(U32, String.eq(tag, "h2"), LC.heading_top(2), pick(U32, String.eq(tag, "h4"), LC.h4_margin(), pick(U32, String.eq(tag, "h3") || String.eq(tag, "h5") || String.eq(tag, "h6"), LC.heading_top(3), pick(U32, String.eq(tag, "blockquote"), LC.quote_margin(), 0)))))

def margin_bottom(+tag: String) -> U32:
  pick(U32, String.eq(tag, "h2"), LC.heading_bottom(2), pick(U32, String.eq(tag, "h4"), LC.h4_margin(), pick(U32, String.eq(tag, "hr"), 0, pick(U32, String.eq(tag, "blockquote"), LC.quote_margin(), T.space_3()))))

def painted(+tag: String) -> Bool:
  String.eq(tag, "figure") || String.eq(tag, "hr")

def spaced(-Ev: Data, +top: U32, +bottom: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{tag, as, lk, ks}:
      View.el{tag, as, LC.spaced(top, bottom, lk), ks}
    case View.flow{tag, as, lk, ss}:
      View.flow{tag, as, LC.spaced(top, bottom, lk), ss}
    case View.mark{id, k}:
      View.mark{id, spaced(Ev, top, bottom, k)}
    case _:
      n

# The blocks with the room between each two: the larger of the margins that meet (CSS collapses them),
# as padding on the block after when it paints nothing, else on the block before; none before the first
# or after the last (`.msg .prose > :first-child`, `:last-child`).
def prose.go(-Ev: Data, ns: List<&2, View.Node<Ev>>, +cur: View.Node<Ev>, +mb: U32, +pc: Bool) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      [cur]
    case Con{+n, rest}:
      +t = tag_of(Ev, n)
      +s = U32.max(mb, margin_top(t))
      +free = Bool.not(painted(t))
      pick(View.Node<Ev>, Bool.not(free) && Bool.not(pc), spaced(Ev, 0, s, cur), cur) <> prose.go(Ev, rest, pick(View.Node<Ev>, free, spaced(Ev, s, 0, n), n), margin_bottom(t), painted(t))

def prose.all(-Ev: Data, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{+n, rest}:
      prose.go(Ev, rest, n, margin_bottom(tag_of(Ev, n)), painted(tag_of(Ev, n)))

# <div class="prose">…</div>: rendered Markdown, its blocks spaced as ui.css's margins say.
def prose_on(-Ev: Data, +th: Look.Theme, +blocks: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "prose", LC.prose(th), prose.all(Ev, blocks))

def prose(-Ev: Data, +blocks: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  prose_on(Ev, theme(), blocks)

def p.lines(-Ev: Data, ls: List<&2, List<&2, View.Span<Ev>>>) -> List<&2, View.Node<Ev>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, Nil{}}:
      [View.flow{"span", [], LC.p_line(), l}]
    case Con{l, rest}:
      View.flow{"span", [], LC.p_line(), l} <> View.el{"br", [], LC.br(), []} <> p.lines(Ev, rest)

# <p>…</p>: a paragraph, one span list per line. One line is the flow itself; several are
# <p><span>a</span><br><span>b</span></p> (see the header).
def p_on(-Ev: Data, +th: Look.Theme, +lines: List<&2, List<&2, View.Span<Ev>>>) -> View.Node<Ev>:
  match lines:
    case Con{l, Nil{}}:
      View.flow{"p", [], LC.p(), l}
    case _:
      View.el{"p", [], LC.p_lines(), p.lines(Ev, lines)}

def p(-Ev: Data, +lines: List<&2, List<&2, View.Span<Ev>>>) -> View.Node<Ev>:
  p_on(Ev, theme(), lines)

def h.tag(+k: U32) -> String:
  "h" ++ U32.show(U32.max(1, U32.min(k, 6)))

# <hK>…</hK>, K from 1 to 6.
def heading_on(-Ev: Data, +th: Look.Theme, +k: U32, +spans: List<&2, View.Span<Ev>>) -> View.Node<Ev>:
  View.flow{h.tag(k), [], LC.heading(k), spans}

def heading(-Ev: Data, +k: U32, +spans: List<&2, View.Span<Ev>>) -> View.Node<Ev>:
  heading_on(Ev, theme(), k, spans)

# The marker drawn natively before an item (hidden on the web, see the header).
def marker(-Ev: Data, +text: String) -> View.Node<Ev>:
  View.el{"span", [Web.attr{"aria-hidden", "true"}, Web.attr{"hidden", ""}], LC.marker(), [View.text{text}]}

def items(-Ev: Data, xs: List<&2, List<&2, View.Span<Ev>>>, +numbered: Bool, +k: U32) -> List<&2, View.Node<Ev>>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{x, rest}:
      View.el{"li", [], LC.li(), [marker(Ev, pick(String, numbered, U32.show(k) ++ ".", "•")), View.flow{"span", [], LC.li_text(), x}]} <> items(Ev, rest, numbered, (k + 1 : U32))

# <ul><li>…</li></ul>, or <ol> when numbered.
def list_on(-Ev: Data, +th: Look.Theme, +numbered: Bool, +xs: List<&2, List<&2, View.Span<Ev>>>) -> View.Node<Ev>:
  View.el{pick(String, numbered, "ol", "ul"), [], LC.list(), items(Ev, xs, numbered, 1)}

def list(-Ev: Data, +numbered: Bool, +xs: List<&2, List<&2, View.Span<Ev>>>) -> View.Node<Ev>:
  list_on(Ev, theme(), numbered, xs)

# <blockquote>…</blockquote>, its blocks spaced as prose's.
def quote_on(-Ev: Data, +th: Look.Theme, +blocks: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"blockquote", [], LC.quote(), prose.all(Ev, blocks)}

def quote(-Ev: Data, +blocks: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  quote_on(Ev, theme(), blocks)

# <hr class="separator">: a rule (KIT.bend's separator).
def rule_on(-Ev: Data, +th: Look.Theme) -> View.Node<Ev>:
  Kit.separator_on(Ev, th)

def rule(-Ev: Data) -> View.Node<Ev>:
  rule_on(Ev, theme())

# ---------- Table ----------

def spans.len(-Ev: Data, ss: List<&2, View.Span<Ev>>) -> U32:
  match ss:
    case Nil{}:
      0
    case Con{View.plain{t}, rest}:
      (U32.from_nat(String.length(t)) + spans.len(Ev, rest) : U32)
    case Con{View.span{tag, as, ik, sk, t}, rest}:
      (U32.from_nat(String.length(t)) + spans.len(Ev, rest) : U32)

# The larger of two lists of numbers, place by place (the longer list's tail kept).
def wmax(+a: List<&2, U32>, +b: List<&2, U32>) -> List<&2, U32>:
  match a b:
    case Con{x, ar} Con{y, br}:
      U32.max(x, y) <> wmax(ar, br)
    case Nil{} b:
      b
    case a Nil{}:
      a

def row.lens(-Ev: Data, cs: List<&2, List<&2, View.Span<Ev>>>) -> List<&2, U32>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, rest}:
      U32.max(3, U32.min(spans.len(Ev, c), 40)) <> row.lens(Ev, rest)

# Each column's share: its longest cell in characters, between 3 and 40.
def weights(-Ev: Data, rs: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> List<&2, U32>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      wmax(row.lens(Ev, r), weights(Ev, rest))

def rows.none(-Ev: Data, +rs: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> Bool:
  match rs:
    case Nil{}:
      True{}
    case _:
      False{}

def cells.none(-Ev: Data, +cs: List<&2, List<&2, View.Span<Ev>>>) -> Bool:
  match cs:
    case Nil{}:
      True{}
    case _:
      False{}

def at(+ws: List<&2, U32>, +i: U32) -> U32:
  Maybe.default(&2, U32, List.get(&2, U32, ws, U32.to_nat(i)), 1)

def cells(-Ev: Data, cs: List<&2, List<&2, View.Span<Ev>>>, +th: Look.Theme, +head: Bool, +last_row: Bool, +ws: List<&2, U32>, +i: U32) -> List<&2, View.Node<Ev>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{c, +rest}:
      View.flow{pick(String, head, "th", "td"), [], LC.cell(th, head, U32.is_eq(i, 0), cells.none(Ev, rest), last_row, at(ws, i)), c} <> cells(Ev, rest, th, head, last_row, ws, (i + 1 : U32))

def trs(-Ev: Data, rs: List<&2, List<&2, List<&2, View.Span<Ev>>>>, +th: Look.Theme, +ws: List<&2, U32>) -> List<&2, View.Node<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, +rest}:
      View.el{"tr", [], LC.tr(), cells(Ev, r, th, False{}, rows.none(Ev, rest), ws, 0)} <> trs(Ev, rest, th, ws)

def tbody(-Ev: Data, +th: Look.Theme, +ws: List<&2, U32>, +rs: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> List<&2, View.Node<Ev>>:
  pick(List<&2, View.Node<Ev>>, rows.none(Ev, rs), [], [View.el{"tbody", [], LC.table(), trs(Ev, rs, th, ws)}])

# <div class="table-block"><table><thead><tr><th>…</th></tr></thead><tbody><tr><td>…</td></tr></tbody></table></div>:
# the header row first, then the rows (see the header for the columns).
def table.of(-Ev: Data, +th: Look.Theme, +ws: List<&2, U32>, +rows: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> View.Node<Ev>:
  match rows:
    case Nil{}:
      el(Ev, "div", "table-block", LC.table_block(), [View.el{"table", [], LC.table(), []}])
    case Con{head, +rest}:
      el(Ev, "div", "table-block", LC.table_block(), [View.el{"table", [], LC.table(), View.el{"thead", [], LC.table(), [View.el{"tr", [], LC.tr(), cells(Ev, head, th, True{}, rows.none(Ev, rest), ws, 0)}]} <> tbody(Ev, th, ws, rest)}])

def table_on(-Ev: Data, +th: Look.Theme, +rows: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> View.Node<Ev>:
  table.of(Ev, th, weights(Ev, rows), rows)

def table(-Ev: Data, +rows: List<&2, List<&2, List<&2, View.Span<Ev>>>>) -> View.Node<Ev>:
  table_on(Ev, theme(), rows)

# ---------- Code block ----------

# One line of code: its mark (0 none, 43 "+" an added line, 45 "-" a removed one) and its text.
type Code is Data:
  Code{mark: U32, text: String}

def mark.class(+mark: U32) -> String:
  pick(String, U32.is_eq(mark, 43), "syntax__add", "syntax__del")

def line.of(-Ev: Data, +th: Look.Theme, +marked: Bool, +mark: U32, +text: String) -> View.Node<Ev>:
  match marked:
    case True{}:
      el(Ev, "span", "code-block__line", LC.code_line(th, 0), [text_in(Ev, "span", mark.class(mark), LC.code_line_mark(th, mark), text)])
    case False{}:
      text_in(Ev, "span", "code-block__line", LC.code_line(th, 0), text)

# <span class="code-block__line">text</span> (an empty line holds a space, as syntax.js writes it); an
# added or removed line's text in a <span class="syntax__add"> or "syntax__del" inside it.
def code_line_on(-Ev: Data, +th: Look.Theme, +c: Code) -> View.Node<Ev>:
  match c:
    case Code{+mark, text}:
      line.of(Ev, th, U32.is_eq(mark, 43) || U32.is_eq(mark, 45), mark, pick(String, String.is_empty(text), " ", text))

def line.shown(-Ev: Data, +hide: Bool, +n: View.Node<Ev>) -> View.Node<Ev>:
  match hide:
    case True{}:
      Kit.hide(Ev, n)
    case False{}:
      n

def code_lines(-Ev: Data, cs: List<&2, Code>, +th: Look.Theme, +k: U32, +clip: Bool, +at: U32) -> List<&2, View.Node<Ev>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{+c, rest}:
      line.shown(Ev, clip && (k >= at : U32), code_line_on(Ev, th, c)) <> code_lines(Ev, rest, th, (k + 1 : U32), clip, at)

# <span class="code-block__name">Bend</span>
def code_name_on(-Ev: Data, +th: Look.Theme, +name: String) -> View.Node<Ev>:
  text_in(Ev, "span", "code-block__name", LC.code_name(th), name)

def code_name(-Ev: Data, +name: String) -> View.Node<Ev>:
  code_name_on(Ev, theme(), name)

# <button type="button" class="btn btn--plain btn--neutral btn--sm code-block__copy"
# aria-label="Copy the code">(the copy icon)<span class="btn__label">Copy</span></button>: syntax.js's
# Copy, the last piece of a code block's head (the head lays its pieces between its ends, so it sits at
# the end). It sends `msg`: the app copies the code and says so. Natively the label does not turn into
# "Copied" (ui.js's data-copy does that on the web, with the icon's swap), the button has no id of its
# own (an app that wants the keyboard to reach it marks it, `mk`), and a block without a head has no
# Copy (the web puts it in the block's corner).
def code_copy_on(-Ev: Data, +th: Look.Theme, +msg: Ev) -> View.Node<Ev>:
  View.el{"button", [Web.attr{"type", "button"}, Web.attr{"class", "btn btn--plain btn--neutral btn--sm code-block__copy"}, Web.attr{"aria-label", "Copy the code"}, Web.on{Web.click{msg}}], LC.msg_more(th),
    [Kit.icon_on(Ev, th, "copy"), View.el{"span", [Web.attr{"class", "btn__label"}], View.look([], [], [], []), [View.text{"Copy"}]}]}

def code_copy(-Ev: Data, +msg: Ev) -> View.Node<Ev>:
  code_copy_on(Ev, theme(), msg)

# <span class="changes__add">+3</span><span class="changes__del">-1</span>: a diff's counts.
def changes_on(-Ev: Data, +th: Look.Theme, +adds: U32, +dels: U32) -> List<&2, View.Node<Ev>>:
  [text_in(Ev, "span", "changes__add", LC.change_ink(th, True{}), "+" ++ U32.show(adds)), text_in(Ev, "span", "changes__del", LC.change_ink(th, False{}), "-" ++ U32.show(dels))]

def changes(-Ev: Data, +adds: U32, +dels: U32) -> List<&2, View.Node<Ev>>:
  changes_on(Ev, theme(), adds, dels)

def more.label(+n: U32) -> String:
  "Show " ++ U32.show(n) ++ " more line" ++ pick(String, U32.is_eq(n, 1), "", "s")

# A node in a mark when the id is not 0 (0: no mark, no state).
def mk(-Ev: Data, +id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match id:
    case 0:
      n
    case _:
      Kit.mark(Ev, id, n)

# The button under a clipped message: "Show all" while clipped, "Show less" while whole (the web
# app's words), a small plain button sending `msg`.
def clip_button_on(-Ev: Data, +th: Look.Theme, +open: Bool, +msg: Ev) -> View.Node<Ev>:
  View.el{"button", [Web.attr{"type", "button"}, Web.attr{"class", "btn btn--plain btn--neutral btn--sm"}, Web.on{Web.click{msg}}], LC.msg_more(th), [View.text{pick(String, open, "Show less", "Show all")}]}

# A tall message clipped as the web app does (CHAT's `tall`: Html.ts TALL): the bubble (its head when
# closed) and under it, in a mark `id` (0: none), a small plain button sending `msg`: "Show more" while
# closed, "Show less" while open. On the web the column is inline styles (ui.css has no clip of a
# message).
def msg_me_clip_on(-Ev: Data, +th: Look.Theme, +id: U32, +open: Bool, +spans: List<&2, View.Span<Ev>>, +msg: Ev) -> View.Node<Ev>:
  View.el{"div", [Web.style{"display", "flex"}, Web.style{"flex-direction", "column"}, Web.style{"align-items", "flex-end"}], LC.msg_clip(),
    [msg_me_on(Ev, th, spans), mk(Ev, id, clip_button_on(Ev, th, open, msg))]}

def more.button(-Ev: Data, +th: Look.Theme, +id: U32, +n: U32, +msg: Ev) -> View.Node<Ev>:
  mk(Ev, id, View.el{"button", [Web.attr{"type", "button"}, Web.attr{"class", "btn btn--plain btn--neutral btn--sm code-block__more"}, Web.on{Web.click{msg}}], LC.code_more(th), [View.text{more.label(n)}]})

def more.if(-Ev: Data, +over: Bool, +th: Look.Theme, +id: U32, +n: U32, +msg: Ev) -> List<&2, View.Node<Ev>>:
  match over:
    case True{}:
      [more.button(Ev, th, id, n, msg)]
    case False{}:
      []

def more.tail(-Ev: Data, +th: Look.Theme, +id: U32, +n: U32, +at: U32, +m: Maybe<&2, Ev>) -> List<&2, View.Node<Ev>>:
  match m:
    case Some{msg}:
      more.if(Ev, (n > at : U32), th, id, (n - at : U32), msg)
    case None{}:
      []

def is_some(-A: Data, +m: Maybe<&2, A>) -> Bool:
  match m:
    case Some{x}:
      True{}
    case None{}:
      False{}

def block.class(+bare: Bool, +clip: Bool) -> String:
  "code-block syntax" ++ pick(String, bare, " code-block--bare", "") ++ pick(String, clip, " code-block--clip", "")

# The pre's attributes: the label syntax.js gives ("Code, NAME"), only when the block has a name.
def pre.attrs(-Ev: Data, +name: String) -> List<&2, Web.Attr<Ev>>:
  Web.attr{"class", "code-block__pre"} <> Web.attr{"tabindex", "0"} <> opt(Web.Attr<Ev>, Bool.not(String.is_empty(name)), Web.attr{"aria-label", "Code, " ++ name}, [])

# The same with the "Show N more lines" button in a mark `more_id` (0: none) and the clip at `at` lines.
def code_block_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +more_id: U32, +at: U32, +in_prose: Bool, +name: String, +head: List<&2, View.Node<Ev>>, +lines: List<&2, Code>, +more: Maybe<&2, Ev>) -> View.Node<Ev>:
  +n = count(Code, lines)
  +bare = List.is_empty(&2, View.Node<Ev>, head)
  +clip = is_some(Ev, more) && (n > at : U32)
  +pre = {View.scroll{"pre", pre.attrs(Ev, name), LC.code_pre(), id, View.horizontal{}, False{}, [View.el{"code", [], LC.code_lines(), code_lines(Ev, lines, th, 0, clip, at)}]} : View.Node<Ev>}
  View.el{"figure", [Web.attr{"class", block.class(bare, clip)}], LC.code_block(th, in_prose),
    opt(View.Node<Ev>, Bool.not(bare), View.el{"figcaption", [Web.attr{"class", "code-block__head"}], LC.code_head(th), head}, pre <> more.tail(Ev, th, more_id, n, at, more))}

# <figure class="code-block"><figcaption class="code-block__head">(head)</figcaption>
# <pre class="code-block__pre" tabindex="0" aria-label="Code, NAME"><code>(lines)</code></pre></figure>,
# as syntax.js's codeBlock writes it without Copy. `head` empty: `--bare`, no head. `more`: Some msg
# clips it (`--clip`): past code_clip_lines the lines are hidden natively and "Show N more lines" sends
# msg. `id`: the native id of the lines' sideways scroll. `in_prose`: inside a reply's prose (the
# surface behind it).
def code_block_on(-Ev: Data, +th: Look.Theme, +id: U32, +in_prose: Bool, +name: String, +head: List<&2, View.Node<Ev>>, +lines: List<&2, Code>, +more: Maybe<&2, Ev>) -> View.Node<Ev>:
  code_block_with_on(Ev, th, id, 0, T.code_clip_lines(), in_prose, name, head, lines, more)

# A code block whose lines are given as nodes (parts, for an open block drawn in chunks): no clip.
def code_block_nodes_on(-Ev: Data, +th: Look.Theme, +id: U32, +in_prose: Bool, +name: String, +head: List<&2, View.Node<Ev>>, +lines: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  +bare = List.is_empty(&2, View.Node<Ev>, head)
  View.el{"figure", [Web.attr{"class", block.class(bare, False{})}], LC.code_block(th, in_prose),
    opt(View.Node<Ev>, Bool.not(bare), View.el{"figcaption", [Web.attr{"class", "code-block__head"}], LC.code_head(th), head}, [View.scroll{"pre", pre.attrs(Ev, name), LC.code_pre(), id, View.horizontal{}, False{}, [View.el{"code", [], LC.code_lines(), lines}]}])}

# Code lines as nodes (a chunk of an open block): its lines in a column with no box on the web? They
# are the lines themselves; a chunk is a <span style="display:contents"> holding them.
def code_chunk_on(-Ev: Data, +th: Look.Theme, +lines: List<&2, Code>) -> View.Node<Ev>:
  View.el{"span", [Web.style{"display", "contents"}], LC.code_lines(), code_lines(Ev, lines, th, 0, False{}, 0)}

def code_block(-Ev: Data, +id: U32, +in_prose: Bool, +name: String, +head: List<&2, View.Node<Ev>>, +lines: List<&2, Code>, +more: Maybe<&2, Ev>) -> View.Node<Ev>:
  code_block_on(Ev, theme(), id, in_prose, name, head, lines, more)

# ---------- A turn ----------

def attrs.open(-Ev2: Data, as: List<&2, Web.Attr<Ev2>>) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{Web.attr{n, v}, rest}:
      String.eq(n, "open") || attrs.open(Ev2, rest)
    case Con{a, rest}:
      attrs.open(Ev2, rest)

def attrs.flat(-Ev2: Data, as: List<&2, Web.Attr<Ev2>>) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{Web.attr{n, v}, rest}:
      (String.eq(n, "class") && String.eq(v, "turn__more turn__more--flat")) || attrs.flat(Ev2, rest)
    case Con{a, rest}:
      attrs.flat(Ev2, rest)

# An open call that is not the turn's last row keeps space_1 under it (ui.css's
# `.turn__more[open]:not(.turn__more--flat):not(:last-child)`), natively as its padding.
def open.call(-Ev: Data, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{+tag, +as, +lk, ks}:
      View.el{tag, as, pick(View.Look, String.eq(tag, "details") && attrs.open(Ev, as) && Bool.not(attrs.flat(Ev, as)), LC.spaced(0, LC.more_open_after(), lk), lk), ks}
    case View.mark{id, k}:
      View.mark{id, open.call(Ev, k)}
    case _:
      n

def turn.room(-Ev: Data, ks: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{k, Nil{}}:
      [k]
    case Con{+k, rest}:
      open.call(Ev, k) <> turn.room(Ev, rest)

# <div class="turn">…</div>
def turn_on(-Ev: Data, +th: Look.Theme, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "turn", LC.turn(), turn.room(Ev, kids))

def turn(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  turn_on(Ev, theme(), kids)

# <span class="tool__kind">Read</span>
def kind_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  text_in(Ev, "span", "tool__kind", LC.tool_kind(th), text)

def kind(-Ev: Data, +text: String) -> View.Node<Ev>:
  kind_on(Ev, theme(), text)

# <span class="tool__what mono">GDD.md</span> (`mono` False: no "mono")
def what_on(-Ev: Data, +th: Look.Theme, +mono: Bool, +text: String) -> View.Node<Ev>:
  text_in(Ev, "span", pick(String, mono, "tool__what mono", "tool__what"), LC.tool_what(th, mono), text)

def what(-Ev: Data, +mono: Bool, +text: String) -> View.Node<Ev>:
  what_on(Ev, theme(), mono, text)

# <span class="tool__meta">5 lines</span>
def meta_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  text_in(Ev, "span", "tool__meta", LC.tool_meta(th), text)

def meta(-Ev: Data, +text: String) -> View.Node<Ev>:
  meta_on(Ev, theme(), text)

# A tool's icon before its kind: <svg class="icon icon--sm"><use href="#i-ID"/></svg> in text-3.
def tool_icon_on(-Ev: Data, +th: Look.Theme, +id: String) -> View.Node<Ev>:
  View.icon{[Web.attr{"class", "icon icon--sm"}], LC.tool_icon(th), id}

def tool_icon(-Ev: Data, +id: String) -> View.Node<Ev>:
  tool_icon_on(Ev, theme(), id)

# <span class="turn__line">…</span> (a <summary> takes no <div>: the turn's parts are spans in it).
def line_on(-Ev: Data, +th: Look.Theme, +tag: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, tag, "turn__line", LC.line_row(), kids)

def line(-Ev: Data, +tag: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  line_on(Ev, theme(), tag, kids)

# <pre class="turn__out">…</pre> (`--error` when it failed).
def out_on(-Ev: Data, +th: Look.Theme, +error: Bool, +text: String) -> View.Node<Ev>:
  text_in(Ev, "pre", pick(String, error, "turn__out turn__out--error", "turn__out"), LC.out(th, error), text)

def out(-Ev: Data, +error: Bool, +text: String) -> View.Node<Ev>:
  out_on(Ev, theme(), error, text)

# <span class="turn__mark">(mark)</span>, or a <div> outside a summary.
def mark_on(-Ev: Data, +th: Look.Theme, +tag: String, +sm: Bool, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, tag, "turn__mark", LC.mark(th, sm, 0), kids)

def mark(-Ev: Data, +tag: String, +sm: Bool, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  mark_on(Ev, theme(), tag, sm, kids)

# <div class="turn__row[ turn__row--sm]"><div class="turn__mark">(mark)</div><div class="turn__main">…</div></div>
def row_on(-Ev: Data, +th: Look.Theme, +sm: Bool, +mk: List<&2, View.Node<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", pick(String, sm, "turn__row turn__row--sm", "turn__row"), LC.row(th, sm, False{}), [mark_on(Ev, th, "div", sm, mk), el(Ev, "div", "turn__main", LC.main(T.space_2()), kids)])

def row(-Ev: Data, +sm: Bool, +mk: List<&2, View.Node<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  row_on(Ev, theme(), sm, mk, kids)

# What a row that opens shows: in place natively when open, else hidden (drawn on the web only).
def shown.if(-Ev: Data, +open: Bool, +body: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match open:
    case True{}:
      body
    case False{}:
      Kit.hide.all(Ev, body)

# <details class="turn__more[ turn__more--flat]"[ open]><summary class="turn__row turn__row--sm">
# <span class="turn__mark"><svg class="icon"><use href="#i-chevron-right"/></svg></span> (chevron-down
# when open: natively an icon cannot turn; on the web ui.css still turns the icon 90deg when [open],
# which its owner must drop for chevron-down)
# <span class="turn__main">(line)</span></summary>(body)</details>: a row that opens. A click on the
# summary sends `msg`; what it shows is drawn natively only when `open` (the screen holds that).
def more_on(-Ev: Data, +th: Look.Theme, +flat: Bool, +open: Bool, +msg: Ev, +line: View.Node<Ev>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"details", Web.attr{"class", pick(String, flat, "turn__more turn__more--flat", "turn__more")} <> opt(Web.Attr<Ev>, open, Web.attr{"open", ""}, []), LC.more(),
    View.el{"summary", [Web.attr{"class", "turn__row turn__row--sm"}, Web.on{Web.click{msg}}], LC.row(th, True{}, True{}), [mark_on(Ev, th, "span", True{}, [Kit.icon_on(Ev, th, pick(String, open, "chevron-down", "chevron-right"))]), el(Ev, "span", "turn__main", LC.main(T.space_2()), [line])]}
      <> shown.if(Ev, open, body)}

def more(-Ev: Data, +flat: Bool, +open: Bool, +msg: Ev, +line: View.Node<Ev>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  more_on(Ev, theme(), flat, open, msg, line, body)

def on.click(-Ev: Data, +m: Maybe<&2, Ev>) -> List<&2, Web.Attr<Ev>>:
  match m:
    case Some{e}:
      [Web.on{Web.click{e}}]
    case None{}:
      []

# A row that opens, sending `msg` when clicked; with None it sends nothing (a call still streaming).
def more_with_on(-Ev: Data, +th: Look.Theme, +flat: Bool, +open: Bool, +msg: Maybe<&2, Ev>, +line: View.Node<Ev>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"details", Web.attr{"class", pick(String, flat, "turn__more turn__more--flat", "turn__more")} <> opt(Web.Attr<Ev>, open, Web.attr{"open", ""}, []), LC.more(),
    View.el{"summary", Web.attr{"class", "turn__row turn__row--sm"} <> on.click(Ev, msg), LC.row(th, True{}, True{}), [mark_on(Ev, th, "span", True{}, [Kit.icon_on(Ev, th, pick(String, open, "chevron-down", "chevron-right"))]), el(Ev, "span", "turn__main", LC.main(T.space_2()), [line])]}
      <> shown.if(Ev, open, body)}

def relay.all(-Ev: Data, +es: List<&2, View.LaySet>, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{n, rest}:
      relay(Ev, es, n) <> relay.all(Ev, es, rest)

# A tool line's parts: the icon, then the name, head and device dropped as the browser drops them
# (LOOK_CHAT.bend's tool_text_drop).
def tool.texts(-Ev: Data, +th: Look.Theme, +icon: String, +name: String, +head: String, +device: String) -> List<&2, View.Node<Ev>>:
  tool_icon_on(Ev, th, icon) <> relay.all(Ev, [View.pad{LC.tool_text_drop(), 0, 0, 0}], kind_on(Ev, th, name) <> what_on(Ev, th, True{}, head) <> opt(View.Node<Ev>, Bool.not(String.is_empty(device)), meta_on(Ev, th, device), []))

# A tool call with its message optional (None: a call still streaming, its line sends nothing).
def tool_with_on(-Ev: Data, +th: Look.Theme, +icon: String, +name: String, +head: String, +device: String, +open: Bool, +msg: Maybe<&2, Ev>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  more_with_on(Ev, th, False{}, open, msg, line_on(Ev, th, "span", tool.texts(Ev, th, icon, name, head, device)), body)

# A tool call: its icon, name, head (mono) and device, folding what came of it under it.
def tool_on(-Ev: Data, +th: Look.Theme, +icon: String, +name: String, +head: String, +device: String, +open: Bool, +msg: Ev, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  more_on(Ev, th, False{}, open, msg, line_on(Ev, th, "span", tool.texts(Ev, th, icon, name, head, device)), body)

def tool(-Ev: Data, +icon: String, +name: String, +head: String, +device: String, +open: Bool, +msg: Ev, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  tool_on(Ev, theme(), icon, name, head, device, open, msg, body)

# <span class="turn__note">…</span> (`--error`).
def note_on(-Ev: Data, +th: Look.Theme, +error: Bool, +text: String) -> View.Node<Ev>:
  text_in(Ev, "span", pick(String, error, "turn__note turn__note--error", "turn__note"), LC.note(th, error), text)

def note(-Ev: Data, +error: Bool, +text: String) -> View.Node<Ev>:
  note_on(Ev, theme(), error, text)

# ---------- Working ----------

# <div class="working"><span class="dot dot--warning"></span><span class="working__verb">Running</span>
# <span class="working__what mono">npm test</span><span class="working__time">12s</span></div>
# (`what` and `time` left out when empty).
def working_on(-Ev: Data, +th: Look.Theme, +dot: List<&2, Ui.Dot>, +verb: String, +what: String, +time: String) -> View.Node<Ev>:
  el(Ev, "div", "working", LC.working(th),
    Kit.relay(Ev, LC.working_dot(), Kit.dot_on(Ev, th, dot)) <> text_in(Ev, "span", "working__verb", LC.working_verb(th), verb)
      <> opt(View.Node<Ev>, Bool.not(String.is_empty(what)), text_in(Ev, "span", "working__what mono", LC.with_ink([View.face{Face.mono{}}], LC.working_what()), what), opt(View.Node<Ev>, Bool.not(String.is_empty(time)), text_in(Ev, "span", "working__time", LC.working_time(th), time), [])))

def working(-Ev: Data, +dot: List<&2, Ui.Dot>, +verb: String, +what: String, +time: String) -> View.Node<Ev>:
  working_on(Ev, theme(), dot, verb, what, time)

# ---------- The question that waits ----------

# A card's button: <button class="btn btn--sm btn--primary" type="button"> for the main answer,
# `btn--bordered` for the others.
def ask_button_on(-Ev: Data, +th: Look.Theme, +main: Bool, +label: String, +msg: Ev) -> View.Node<Ev>:
  Kit.button_with_on(Ev, th, [Ui.btn_sm{}, pick(Ui.Btn, main, Ui.btn_primary{}, Ui.btn_bordered{})], "", [Web.attr{"type", "button"}, Web.on{Web.click{msg}}], [View.text{label}])

def ask_button(-Ev: Data, +main: Bool, +label: String, +msg: Ev) -> View.Node<Ev>:
  ask_button_on(Ev, theme(), main, label, msg)

# <div class="ask"><div class="turn__row"><div class="turn__mark"><span class="dot dot--warning"></span></div>
# <div class="turn__main"><span class="ask__title">…</span>(more)<div class="turn__actions">(buttons)</div></div></div></div>:
# the question that waits, at most three composers tall (it scrolls inside: `id`). ask_with_on takes its
# dot's modifiers: a question that no longer waits (a closed card) takes the plain dot
# (<span class="dot"></span>), the box's plain border and no halo (LOOK_CHAT's ask_quiet), and the
# class `ask ask--closed`; ask_on, the waiting one.
def ask_with_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +id: U32, +waiting: Bool, +title: String, +more: List<&2, View.Node<Ev>>, +buttons: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.scroll{"div", [Web.attr{"class", pick(String, waiting, "ask", "ask ask--closed")}], pick(View.Look, waiting, LC.ask(th, fs), LC.ask_quiet(th, fs)), id, View.vertical{}, False{},
    [el(Ev, "div", "turn__row", LC.row(th, False{}, False{}), [mark_on(Ev, th, "div", False{}, [Kit.dot_on(Ev, th, pick(List<&2, Ui.Dot>, waiting, [Ui.dot_warning{}], []))]),
      el(Ev, "div", "turn__main", LC.main(T.space_3()), text_in(Ev, "span", "ask__title", LC.ask_title(th), title) <> cat(View.Node<Ev>, more, [el(Ev, "div", "turn__actions", LC.actions(), buttons)]))])]}

def ask_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +id: U32, +title: String, +more: List<&2, View.Node<Ev>>, +buttons: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  ask_with_on(Ev, th, fs, id, True{}, title, more, buttons)

def ask(-Ev: Data, +fs: Text.Fbox, +id: U32, +title: String, +more: List<&2, View.Node<Ev>>, +buttons: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  ask_on(Ev, theme(), fs, id, title, more, buttons)

# ---------- The composer ----------

# <form class="composer">(above)(box)</form>: what waits over the box (questions, a banner), then the
# box.
def composer_on(-Ev: Data, +th: Look.Theme, +above: List<&2, View.Node<Ev>>, +box: View.Node<Ev>) -> View.Node<Ev>:
  el(Ev, "form", "composer", LC.composer(th), cat(View.Node<Ev>, above, [box]))

def composer(-Ev: Data, +above: List<&2, View.Node<Ev>>, +box: View.Node<Ev>) -> View.Node<Ev>:
  composer_on(Ev, theme(), above, box)

# <div class="composer__box"><div class="composer__field"><textarea class="composer__text" id="ID" rows="1"
# placeholder="…" aria-label="Message"></textarea><button class="btn btn--primary btn--sm btn--icon btn--round
# composer__send" type="submit" aria-label="Send"[ disabled]><svg class="icon"><use href="#i-arrow-up"/></svg></button></div></div>:
# the text (its native id from `id`, growing to composer_max), `typing` sent filled at each keystroke,
# `keyed` at each key (Web.Input.key: name, mods), `send` on the button, disabled while the text is
# empty. enterkeyhint="send": the input stage inserts no newline on Return or Cmd+Return (Shift+Return
# and Alt+Return do); the screen sends on "enter" (web.js needs the same rule).
def composer_box_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +id: String, +value: String, +hint: String, +typing: Ev, +keyed: Ev, +send: Ev) -> View.Node<Ev>:
  +off = String.is_empty(value)
  +arrow = {View.icon{[Web.attr{"class", "icon"}], Look.btn_glyph([Ui.btn_sm{}, Ui.btn_icon{}]), "arrow-up"} : View.Node<Ev>}
  el(Ev, "div", "composer__box", LC.composer_box(fs), [el(Ev, "div", "composer__field", LC.composer_field(th), [
    View.field{"textarea", [Web.attr{"class", "composer__text"}, Web.attr{"id", id}, Web.attr{"rows", "1"}, Web.attr{"placeholder", hint}, Web.attr{"aria-label", "Message"}, Web.attr{"enterkeyhint", "send"}, Web.prop{"value", value}, Web.on{Web.input{typing}}, Web.on{Web.key_down{keyed}}], LC.composer_text(th), Kit.id_of(id), value, hint, LC.composer_lines()},
    View.el{"button", Web.attr{"class", "btn btn--primary btn--sm btn--icon btn--round composer__send"} <> Web.attr{"type", "submit"} <> Web.attr{"aria-label", "Send"} <> opt(Web.Attr<Ev>, off, Web.attr{"disabled", ""}, [Web.on{Web.click{send}}]), LC.composer_send(th), [pick(View.Node<Ev>, off, Kit.hide(Ev, arrow), arrow)]}])])

# The same with the send button in a mark `send_id`.
def send.marked(-Ev: Data, +send_id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{t, a, l, Con{View.el{t2, a2, l2, Con{f, Con{b, Nil{}}}}, Nil{}}}:
      View.el{t, a, l, [View.el{t2, a2, l2, [f, mk(Ev, send_id, b)]}]}
    case _:
      n

def composer_box_with_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +send_id: U32, +id: String, +value: String, +hint: String, +typing: Ev, +keyed: Ev, +send: Ev) -> View.Node<Ev>:
  send.marked(Ev, send_id, composer_box_on(Ev, th, fs, id, value, hint, typing, keyed, send))

def composer_box(-Ev: Data, +fs: Text.Fbox, +id: String, +value: String, +hint: String, +typing: Ev, +keyed: Ev, +send: Ev) -> View.Node<Ev>:
  composer_box_on(Ev, theme(), fs, id, value, hint, typing, keyed, send)

# ---------- Side bar ----------

# <aside class="side is-open"><div class="side__head">(head)</div><nav class="side__body" aria-label="Bots">(body)</nav></aside>
def side_on(-Ev: Data, +th: Look.Theme, +head: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "aside", "side is-open", LC.side(th), [el(Ev, "div", "side__head", LC.side_head(), head), View.el{"nav", [Web.attr{"class", "side__body"}, Web.attr{"aria-label", "Bots"}], LC.side_col(), body}])

def side(-Ev: Data, +head: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  side_on(Ev, theme(), head, body)

# <h2 class="side__label side__text">Bots</h2>
def side_label_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  text_in(Ev, "h2", "side__label side__text", LC.side_label(th), text)

def side_label(-Ev: Data, +text: String) -> View.Node<Ev>:
  side_label_on(Ev, theme(), text)

# <span class="avatar avatar--accent">U</span>: a round avatar with an initial.
def avatar_on(-Ev: Data, +th: Look.Theme, +accent: Bool, +initial: String) -> View.Node<Ev>:
  text_in(Ev, "span", pick(String, accent, "avatar avatar--accent", "avatar"), LC.avatar(th, accent), initial)

def avatar(-Ev: Data, +accent: Bool, +initial: String) -> View.Node<Ev>:
  avatar_on(Ev, theme(), accent, initial)

# A Bot in the side bar: <div class="side__row"><button class="btn btn--ghost"[ aria-current="page"]>
# <span class="avatar avatar--accent">U</span><span class="side__text">Unii</span>(star)<span class="detail">Idle</span>
# <span class="dot …" role="img" aria-label="STATE"></span></button></div>. The primary Bot has the star
# (<svg class="icon icon--sm" role="img" aria-label="Main Bot">#i-star</svg>, the documentation's mockup's
# name). ui.css has no two-line row: the state line follows the name.
def side_bot_on(-Ev: Data, +th: Look.Theme, +name: String, +initial: String, +primary: Bool, +state: String, +dot: List<&2, Ui.Dot>, +current: Bool, +msg: Ev) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "side__row"}], LC.side_col(), [Kit.relay(Ev, LC.side_btn(), Kit.button_with_on(Ev, th, [Ui.btn_ghost{}], "", opt(Web.Attr<Ev>, current, Web.attr{"aria-current", "page"}, [Web.on{Web.click{msg}}]),
    avatar_on(Ev, th, True{}, initial) <> text_in(Ev, "span", "side__text", LC.side_text(), name) <> opt(View.Node<Ev>, primary, Kit.icon_with_on(Ev, th, [Ui.icon_sm{}], "", [Web.attr{"role", "img"}, Web.attr{"aria-label", "Main Bot"}], "star"), [Kit.says_on(Ev, th, "span", "detail", state), Kit.dot_with_on(Ev, th, dot, [Web.attr{"role", "img"}, Web.attr{"aria-label", state}])])))]}

def side_bot(-Ev: Data, +name: String, +initial: String, +primary: Bool, +state: String, +dot: List<&2, Ui.Dot>, +current: Bool, +msg: Ev) -> View.Node<Ev>:
  side_bot_on(Ev, theme(), name, initial, primary, state, dot, current, msg)

# ---------- The top bar ----------

# <div class="toolbar"><span class="item-title">Unii</span><span class="detail">Idle</span><div class="toolbar__spacer"></div>
# <button class="btn btn--ghost btn--icon" aria-label="Details">#i-info</button></div>
def topbar_on(-Ev: Data, +th: Look.Theme, +name: String, +state: String, +details: Ev) -> View.Node<Ev>:
  el(Ev, "div", "toolbar", LC.toolbar(th), [Kit.says_on(Ev, th, "span", "item-title", name), Kit.says_on(Ev, th, "span", "detail", state), el(Ev, "div", "toolbar__spacer", LC.spacer(), []), Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_icon{}], "Details", "info", details)])

def topbar(-Ev: Data, +name: String, +state: String, +details: Ev) -> View.Node<Ev>:
  topbar_on(Ev, theme(), name, state, details)

# ---------- The window ----------

# <div class="window">(side)<div class="window__main">(main)</div>(aside)</div>, natively w by h.
def window_on(-Ev: Data, +th: Look.Theme, +w: U32, +h: U32, +side: List<&2, View.Node<Ev>>, +main: List<&2, View.Node<Ev>>, +aside: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "window", LC.window(th, w, h), cat(View.Node<Ev>, side, el(Ev, "div", "window__main", LC.window_main(), main) <> aside))

def window(-Ev: Data, +w: U32, +h: U32, +side: List<&2, View.Node<Ev>>, +main: List<&2, View.Node<Ev>>, +aside: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  window_on(Ev, theme(), w, h, side, main, aside)

# ---------- The Details panel ----------

# <aside class="panel"><div class="panel__header"><h2 class="group-title">Details</h2>(close)</div>
# <div class="panel__body">(sections)</div></aside>: the panel at the window's right, `w` wide (LOOK_CHAT's
# details_column or details_layer).
def details_on(-Ev: Data, +th: Look.Theme, +w: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"aside", [Web.attr{"class", "panel"}], LC.details(th, w), [Kit.panel_header_on(Ev, th, [Kit.says_on(Ev, th, "h2", "group-title", "Details"), Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_sm{}, Ui.btn_icon{}], "Close", "x", close)]), Kit.relay(Ev, [View.gap{T.space_6()}], Kit.panel_body_with_on(Ev, th, "", [], sections))]}

def details(-Ev: Data, +w: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  details_on(Ev, theme(), w, close, sections)

# The Details over the window, as the web app draws it on a narrower window: a shade over everything
# (a click on it sends `close`; it covers what is behind it) at layer_side, the panel at its right at
# layer_menu, details_layer wide. On the web, in place: <div class="shade" aria-hidden="true"></div>
# and the panel (ui.css has no shade; the web needs its rule).
def details_layer_on(-Ev: Data, +th: Look.Theme, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  [View.layer{T.layer_side(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, View.el{"div", [Web.attr{"class", "shade"}, Web.attr{"aria-hidden", "true"}, Web.on{Web.click{close}}], LC.shade(), []}},
   View.layer{T.layer_menu(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.free{}}, details_on(Ev, th, LC.details_layer(), close, sections)}]

def details_layer(-Ev: Data, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  details_layer_on(Ev, theme(), close, sections)

# <section class="section"><h3 class="item-title">Computers</h3><p class="detail">…</p><div class="section__body">…</div></section>
def section_on(-Ev: Data, +th: Look.Theme, +title: String, +sub: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"section", [Web.attr{"class", "section"}], LC.section(), Kit.says_on(Ev, th, "h3", "item-title", title) <> opt(View.Node<Ev>, Bool.not(String.is_empty(sub)), Kit.says_on(Ev, th, "p", "detail", sub), [el(Ev, "div", "section__body", LC.section_body(), kids)])}

def section(-Ev: Data, +title: String, +sub: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  section_on(Ev, theme(), title, sub, kids)

# A computer: <div class="outline__item"><div class="outline__row">#i-monitor<span class="item-title">NAME</span></div>
# (a segmented of its settings)<p class="detail">(the setting's line)</p></div>
def computer_on(-Ev: Data, +th: Look.Theme, +name: String, +choices: List<&2, View.Node<Ev>>, +note: String) -> View.Node<Ev>:
  el(Ev, "div", "outline__item", LC.outline_item(), [el(Ev, "div", "outline__row", LC.outline_row(), [Kit.icon_on(Ev, th, "monitor"), Kit.says_on(Ev, th, "span", "item-title", name)]), Kit.segmented_on(Ev, th, [], "Setting for " ++ name, choices), Kit.says_on(Ev, th, "p", "detail", note)])

def computer(-Ev: Data, +name: String, +choices: List<&2, View.Node<Ev>>, +note: String) -> View.Node<Ev>:
  computer_on(Ev, theme(), name, choices, note)

# A rule, or an agent at work, with its control at the end: <div class="outline__row"><div class="outline__item">
# <span class="item-title">TITLE</span>(<span class="detail mono">WHAT</span>)</div><button class="btn btn--sm btn--bordered" type="button">LABEL</button></div>
def item_on(-Ev: Data, +th: Look.Theme, +title: String, +what: String, +label: String, +msg: Ev) -> View.Node<Ev>:
  el(Ev, "div", "outline__row", LC.outline_row(), [el(Ev, "div", "outline__item", LC.outline_item(), Kit.says_on(Ev, th, "span", "item-title", title) <> opt(View.Node<Ev>, Bool.not(String.is_empty(what)), View.el{"span", [Web.attr{"class", "detail mono"}], LC.with_ink([View.face{Face.mono{}}, View.wrapping{View.pre_wrap{}}], Look.role(th, "detail")), [View.text{what}]}, [])),
    Kit.button_with_on(Ev, th, [Ui.btn_sm{}, Ui.btn_bordered{}], "", [Web.attr{"type", "button"}, Web.on{Web.click{msg}}], [View.text{label}])])

def item(-Ev: Data, +title: String, +what: String, +label: String, +msg: Ev) -> View.Node<Ev>:
  item_on(Ev, theme(), title, what, label, msg)

# ---------- The sign-in door ----------

# <div class="page-center"><form class="form"><h1 class="section-title">TITLE</h1><p class="lead">LINE</p>
# (field)(button)<p class="detail">NOTE</p></form></div>
def door_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +title: String, +line: String, +field: View.Node<Ev>, +button: View.Node<Ev>, +note: String) -> View.Node<Ev>:
  el(Ev, "div", "page-center", LC.page_center(), [el(Ev, "form", "form", LC.form(fs), [Kit.says_on(Ev, th, "h1", "section-title", title), text_in(Ev, "p", "lead", LC.lead(th), line), field, button, Kit.says_on(Ev, th, "p", "detail", note)])])

def door(-Ev: Data, +fs: Text.Fbox, +title: String, +line: String, +field: View.Node<Ev>, +button: View.Node<Ev>, +note: String) -> View.Node<Ev>:
  door_on(Ev, theme(), fs, title, line, field, button, note)

def leads(-Ev: Data, +th: Look.Theme, ls: List<&2, String>) -> List<&2, View.Node<Ev>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      text_in(Ev, "p", "lead", LC.lead(th), l) <> leads(Ev, th, rest)

# The door's page with lines instead of a field: <div class="page-center"><form class="form">
# <h1 class="section-title">TITLE</h1><p class="lead">LINE</p>…(button)</form></div> (the screens the
# app shows before the conversation: starting, unreachable, the code to type).
def notice_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +title: String, +lines: List<&2, String>, +button: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "page-center", LC.page_center(), [el(Ev, "form", "form", LC.form(fs), Kit.says_on(Ev, th, "h1", "section-title", title) <> List.append(&2, View.Node<Ev>, leads(Ev, th, lines), button))])

# ---------- Notes (toasts) ----------

def note.items(-Ev: Data, ts: List<&2, String>, +th: Look.Theme) -> List<&2, View.Node<Ev>>:
  match ts:
    case Nil{}:
      Nil{}
    case Con{t, rest}:
      text_in(Ev, "p", "toast", LC.note_box(th), t) <> note.items(Ev, rest, th)

# The notes shown once (the newest three, the newest last), stacked and centered at the bottom of the
# conversation, space_3 above the composer: <div class="toasts" role="status"><p class="toast">…</p>…</div>,
# put in `main.page` after the conversation (a stack: it lies over the conversation's bottom). They are
# in the main tree, under any layer (the Details' shade dims them), and take no click (no events: what
# is under them is hit). ui.css has no toast: the web needs its rule.
def toasts_on(-Ev: Data, +th: Look.Theme, +texts: List<&2, String>) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "toasts"}, Web.attr{"role", "status"}], LC.notes(), note.items(Ev, List.drop(&2, String, texts, Nat.sub(List.length(&2, String, texts), 3n)), th)}

def toasts(-Ev: Data, +texts: List<&2, String>) -> View.Node<Ev>:
  toasts_on(Ev, theme(), texts)

# The "reconnecting" banner over the box: a `.working` line with a warning dot.
def reconnecting_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  working_on(Ev, th, [Ui.dot_warning{}], text, "", "")

def reconnecting(-Ev: Data, +text: String) -> View.Node<Ev>:
  reconnecting_on(Ev, theme(), text)

# ---------- Added in the second fix round: controls with ids, and the pieces they sit in ----------

# A reply's heading as the original page draws it: Markdown level k on <h{min(4, k + 1)}>, sizes
# descending (LOOK_CHAT.bend's reply_heading).
def reply_heading_on(-Ev: Data, +th: Look.Theme, +k: U32, +spans: List<&2, View.Span<Ev>>) -> View.Node<Ev>:
  +t = U32.min(4, (U32.max(k, 1) + 1 : U32))
  View.flow{h.tag(t), [], LC.reply_heading(t), spans}

# <div class="composer__bar">(controls)</div>: quiet controls under the box.
def composer_bar_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "composer__bar", LC.composer_bar(fs), kids)

# <div>(cards)</div>: the waiting cards, a scroll `id` at most `max_h` tall with its frame (on the web the
# frame is <div style="display:contents">).
def cards_on(-Ev: Data, +th: Look.Theme, +fs: Text.Fbox, +id: U32, +max_h: U32, +cards: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", [Web.style{"display", "contents"}], LC.cards(fs, max_h), [View.scroll{"div", [], LC.cards_inner(max_h), id, View.vertical{}, False{}, cards}]}

# The top bar with ids: the Bot's name a button that opens the Details (the documentation: "Click the
# Bot's name at the top of the chat (View conversation details)"), marked `id`; the web app's info
# button marked id + 2: <div class="toolbar"><button class="btn btn--ghost" type="button" aria-label="View
# conversation details"><span class="item-title">Unii</span></button><span class="detail">Idle</span>
# <div class="toolbar__spacer"></div><button class="btn btn--ghost btn--icon" aria-label="Details">#i-info</button></div>
def topbar_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +state: String, +details: Ev) -> View.Node<Ev>:
  el(Ev, "div", "toolbar", LC.toolbar(th), [mk(Ev, id, Kit.relay(Ev, [View.pad{T.border_width(), (T.space_2() + T.border_width() : U32), T.border_width(), (T.space_2() + T.border_width() : U32)}], Kit.button_with_on(Ev, th, [Ui.btn_ghost{}], "", [Web.attr{"type", "button"}, Web.attr{"aria-label", "View conversation details"}, Web.on{Web.click{details}}], [Kit.says_on(Ev, th, "span", "item-title", name)]))),
    Kit.says_on(Ev, th, "span", "detail", state), el(Ev, "div", "toolbar__spacer", LC.spacer(), []), mk(Ev, (id + 2 : U32), Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_icon{}], "Details", "info", details))])

# The side bar's Bot row with its button marked `id`.
def first.marked(-Ev: Data, +id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{t, a, l, Con{b, Nil{}}}:
      View.el{t, a, l, [mk(Ev, id, b)]}
    case _:
      n

def side_bot_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +initial: String, +primary: Bool, +state: String, +dot: List<&2, Ui.Dot>, +current: Bool, +msg: Ev) -> View.Node<Ev>:
  first.marked(Ev, id, side_bot_on(Ev, th, name, initial, primary, state, dot, current, msg))

# The person, at the side bar's foot (the web app's #me: their name, "Sign out"), marked `id`:
# <div class="side__row"><button class="btn btn--ghost" type="button"><span class="side__text">NAME</span>
# <span class="detail">Sign out</span></button></div>
def side_me_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +msg: Ev) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "side__row"}], LC.side_col(), [mk(Ev, id, Kit.relay(Ev, LC.side_btn(), Kit.button_with_on(Ev, th, [Ui.btn_ghost{}], "", [Web.attr{"type", "button"}, Web.on{Web.click{msg}}], [text_in(Ev, "span", "side__text", LC.side_text(), name), Kit.says_on(Ev, th, "span", "detail", "Sign out")])))]}

# The Details with its Close marked `close_id`.
def close.marked(-Ev: Data, +id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{t, a, l, Con{View.el{ht, ha, hl, Con{title, Con{close, Nil{}}}}, body}}:
      View.el{t, a, l, View.el{ht, ha, hl, [title, mk(Ev, id, close)]} <> body}
    case _:
      n

def details_with_on(-Ev: Data, +th: Look.Theme, +close_id: U32, +w: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  close.marked(Ev, close_id, details_on(Ev, th, w, close, sections))

def details_layer_with_on(-Ev: Data, +th: Look.Theme, +close_id: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  [View.layer{T.layer_side(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, View.el{"div", [Web.attr{"class", "shade"}, Web.attr{"aria-hidden", "true"}, Web.on{Web.click{close}}], LC.shade(), []}},
   View.layer{T.layer_menu(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.free{}}, details_with_on(Ev, th, close_id, LC.details_layer(), close, sections)}]

# The Details with its Close marked `close_id` and its body a scroll `scroll_id` under the heading
# (two computers and the rules run past a window's height). On the web the scroll is
# <div style="display:contents">: the panel's own CSS scrolls it.
def details_scroll_on(-Ev: Data, +th: Look.Theme, +close_id: U32, +scroll_id: U32, +w: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"aside", [Web.attr{"class", "panel"}], LC.details(th, w), [Kit.panel_header_on(Ev, th, [Kit.says_on(Ev, th, "h2", "group-title", "Details"), mk(Ev, close_id, Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_sm{}, Ui.btn_icon{}], "Close", "x", close))]),
    View.scroll{"div", [Web.style{"display", "contents"}], LC.details_scroll(), scroll_id, View.vertical{}, False{}, [Kit.relay(Ev, [View.gap{T.space_6()}], Kit.panel_body_with_on(Ev, th, "", [], sections))]}]}

def details_layer_scroll_on(-Ev: Data, +th: Look.Theme, +close_id: U32, +scroll_id: U32, +close: Ev, +sections: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  [View.layer{T.layer_side(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, View.el{"div", [Web.attr{"class", "shade"}, Web.attr{"aria-hidden", "true"}, Web.on{Web.click{close}}], LC.shade(), []}},
   View.layer{T.layer_menu(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.free{}}, details_scroll_on(Ev, th, close_id, scroll_id, LC.details_layer(), close, sections)}]

# A computer whose choices share the row equally (the web app's grid-auto-columns: 1fr); four wrap to
# two rows of two. `w`: the Details' width (the room is w less panel_padding each side, its left border,
# the group's padding and border). The choices come marked by the caller.
def choices.eq(-Ev: Data, +half: U32, +four: Bool, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  relay.all(Ev, opt(View.LaySet, four, View.min_w{half}, [View.width{View.fill{1}}]), ns)

def computer_with_on(-Ev: Data, +th: Look.Theme, +w: U32, +name: String, +choices: List<&2, View.Node<Ev>>, +note: String) -> View.Node<Ev>:
  +inner = (w - 2 * T.panel_padding() - T.border_width() - 2 * (T.segmented_padding() + T.border_width()) : U32)
  +four = (count(View.Node<Ev>, choices) > 3 : U32)
  el(Ev, "div", "outline__item", LC.outline_item(), [el(Ev, "div", "outline__row", LC.outline_row(), [Kit.icon_on(Ev, th, "monitor"), Kit.says_on(Ev, th, "span", "item-title", name)]),
    Kit.relay(Ev, opt(View.LaySet, four, View.wrap_rows{}, [View.width{View.fill{1}}]), Kit.segmented_on(Ev, th, [], "Setting for " ++ name, choices.eq(Ev, ((inner - T.space_hairline()) / 2 : U32), four, choices))), Kit.says_on(Ev, th, "p", "detail", note)])

# A rule or an agent at work with its control marked `id`.
def second.marked(-Ev: Data, +id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{t, a, l, Con{i, Con{b, Nil{}}}}:
      View.el{t, a, l, [i, mk(Ev, id, b)]}
    case _:
      n

def item_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +title: String, +what: String, +label: String, +msg: Ev) -> View.Node<Ev>:
  second.marked(Ev, id, item_on(Ev, th, title, what, label, msg))

# The side bar with a foot (the web app's #me under a growing gap): <aside class="side is-open">
# <div class="side__head">(head)</div><nav class="side__body" aria-label="Bots">(body)</nav>(foot)</aside>.
def side_foot_on(-Ev: Data, +th: Look.Theme, +head: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>, +foot: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "aside", "side is-open", LC.side(th), el(Ev, "div", "side__head", LC.side_head(), head) <> View.el{"nav", [Web.attr{"class", "side__body"}, Web.attr{"aria-label", "Bots"}], LC.side_body(), body} <> foot)

# ---------- Custom rules: adding and editing ----------

# A rule's one-line field: <input class="input input--sm" id=ID value=VALUE placeholder=HINT aria-label=NAME>,
# sending `typing` on input and `keyed` on a key (Enter adds or saves; the screen decides).
def rule_input_on(-Ev: Data, +th: Look.Theme, +id: String, +value: String, +hint: String, +name: String, +typing: Ev, +keyed: Ev) -> View.Node<Ev>:
  Kit.input_with_on(Ev, th, [Ui.input_sm{}], "", [Web.attr{"id", id}, Web.attr{"value", value}, Web.attr{"placeholder", hint}, Web.attr{"aria-label", name}, Web.on{Web.input{typing}}, Web.on{Web.key_down{keyed}}])

# The same field holding a rule of several lines: <textarea class="input input--sm" id=ID rows=LINES …>
# showing `lines` lines (a rule a card made may hold a command of several lines): natively as tall as
# its lines (not the one-line control's fixed height), its first line at the top.
def rule_text_on(-Ev: Data, +th: Look.Theme, +id: String, +value: String, +name: String, +lines: U32, +typing: Ev, +keyed: Ev) -> View.Node<Ev>:
  View.field{"textarea", [Web.attr{"class", "input input--sm"}, Web.attr{"id", id}, Web.attr{"rows", U32.show(lines)}, Web.attr{"aria-label", name}, Web.prop{"value", value}, Web.on{Web.input{typing}}, Web.on{Web.key_down{keyed}}],
    Look.with_lay([View.height{View.hug{}}, View.pad{T.space_1(), (T.space_2() + T.border_width() : U32), T.space_1(), (T.space_2() + T.border_width() : U32)}], Look.input(th, [Ui.input_sm{}], False{})), Kit.id_of(id), value, "", lines}

# A choice that shows the focus ring (`.btn:focus-visible`'s outline) when it has the focus: the kit's
# segmented choices show none natively.
def ringed(-Ev: Data, +th: Look.Theme, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{t, a, View.Look.of{l, sk, ik, st}, ks}:
      View.el{t, a, View.Look.of{l, sk, ik, View.states.all([Look.outline(th)], st)}, ks}
    case View.mark{i, k}:
      View.mark{i, ringed(Ev, th, k)}
    case other:
      other

# A closed question's line (GROK_V1.md 4.6: "A closed card shows **Expired** and says the Bot didn't do
# the action"): <div class="turn__line"><span class="item-title">LABEL</span><span class="turn__note">TEXT</span></div>,
# the label set apart and stronger than the sentence.
def closed_line_on(-Ev: Data, +th: Look.Theme, +label: String, +text: String) -> View.Node<Ev>:
  el(Ev, "div", "turn__line", LC.outline_row(), [Kit.says_on(Ev, th, "span", "item-title", label), note_on(Ev, th, False{}, text)])

# The form that adds a rule (GROK_V1.md 4.5): <div class="outline__item">(field: its label over the
# input, a <label class="field">)<div class="field"><span class="field__label">SHOULD</span>(a
# segmented named SHOULD of the choices)</div><div class="turn__actions">(the button)</div></div>.
def rule_form_on(-Ev: Data, +th: Look.Theme, +field: View.Node<Ev>, +should: String, +choices: List<&2, View.Node<Ev>>, +button: View.Node<Ev>) -> View.Node<Ev>:
  el(Ev, "div", "outline__item", LC.outline_item(), [field,
    View.el{"div", [Web.attr{"class", "field"}], Look.field(), [Kit.field_label_on(Ev, th, should), Kit.segmented_on(Ev, th, [], should, choices)]},
    el(Ev, "div", "turn__actions", LC.actions(), [button])])

# A rule with its two icon buttons at the end (natively its text takes the rest of the row, so the
# buttons line up at the right), each marked by the caller's id: <div class="outline__row">
# <div class="outline__item"><span class="item-title">TITLE</span>(<span class="detail mono">WHAT</span>)</div>
# <button class="btn btn--sm btn--ghost btn--icon" aria-label=EDIT>#i-pencil</button>
# <button class="btn btn--sm btn--ghost btn--icon" aria-label=REMOVE>#i-x</button></div>.
def rule_row_on(-Ev: Data, +th: Look.Theme, +edit_id: U32, +remove_id: U32, +title: String, +what: String, +edit: String, +edit_msg: Ev, +remove: String, +remove_msg: Ev) -> View.Node<Ev>:
  el(Ev, "div", "outline__row", LC.outline_row(), [Kit.relay(Ev, [View.width{View.fill{1}}], el(Ev, "div", "outline__item", LC.outline_item(), Kit.says_on(Ev, th, "span", "item-title", title) <> opt(View.Node<Ev>, Bool.not(String.is_empty(what)), View.el{"span", [Web.attr{"class", "detail mono"}], LC.with_ink([View.face{Face.mono{}}, View.wrapping{View.pre_wrap{}}], Look.role(th, "detail")), [View.text{what}]}, []))),
    mk(Ev, edit_id, Kit.icon_button_on(Ev, th, [Ui.btn_sm{}, Ui.btn_ghost{}, Ui.btn_icon{}], edit, "pencil", edit_msg)),
    mk(Ev, remove_id, Kit.icon_button_on(Ev, th, [Ui.btn_sm{}, Ui.btn_ghost{}, Ui.btn_icon{}], remove, "x", remove_msg))])

# A field (or an element) that takes the rest of its row (Kit.relay leaves a field as it is).
def filled(-Ev: Data, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.field{t, a, lk, i, v, h, l}:
      View.field{t, a, Look.with_lay([View.width{View.fill{1}}], lk), i, v, h, l}
    case View.mark{i, k}:
      View.mark{i, filled(Ev, k)}
    case other:
      Kit.relay(Ev, [View.width{View.fill{1}}], other)

# A rule being edited: its row becomes <div class="outline__row">(the field)<div class="turn__actions">
# (the buttons)</div></div>: the field takes the row's room and the buttons sit at its right, on the
# field's first line, so the stage's reveal of the focused field (the least scroll that shows it) shows
# the buttons with it.
def rule_edit_on(-Ev: Data, +th: Look.Theme, +field: View.Node<Ev>, +buttons: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "outline__row", LC.outline_row(), [filled(Ev, field), Kit.relay(Ev, [View.width{View.hug{}}], el(Ev, "div", "turn__actions", LC.actions(), buttons))])

# ---------- Routines ----------

# A switch: <button class="switch" type="button" role="switch" aria-checked=ON aria-label=LABEL>
# <span class="switch__knob"></span></button>, marked by the caller's id, sending `msg` on a click.
# Written here: the kit had no switch (Kit.toggle is a pressed button with a label); the documentation
# asks for "the switch on the row".
def switch_on(-Ev: Data, +th: Look.Theme, +id: U32, +label: String, +on: Bool, +msg: Ev) -> View.Node<Ev>:
  mk(Ev, id, View.el{"button", [Web.attr{"class", "switch"}, Web.attr{"type", "button"}, Web.attr{"role", "switch"}, Web.attr{"aria-checked", Ui.bool_text(on)}, Web.attr{"aria-label", label}, Web.on{Web.click{msg}}], LC.switch_track(th, on),
    [View.el{"span", [Web.attr{"class", "switch__knob"}], LC.switch_knob(th, on), []}]})

# A routine in the Details' list: <div class="outline__row"><button class="btn btn--plain routine"
# type="button"><span class="item-title">NAME</span><span class="detail">WORDS</span></button>
# (the switch)</div>. The name and "when it runs, or Paused" open the routine (`open_msg`, marked
# `open_id`, taking the row's room and as tall as its words: a long name or a schedule of two lines
# wraps and the row grows, its focus ring around all of it); the switch pauses or resumes it
# (`switch_msg`, marked `switch_id`).
def routine_row_on(-Ev: Data, +th: Look.Theme, +open_id: U32, +switch_id: U32, +name: String, +words: String, +on: Bool, +switch_label: String, +open_msg: Ev, +switch_msg: Ev) -> View.Node<Ev>:
  el(Ev, "div", "outline__row", LC.outline_row(), [
    mk(Ev, open_id, Kit.relay(Ev, [View.width{View.fill{1}}, View.height{View.hug{}}, View.min_w{0}, View.dir{View.col{}}, View.align{View.start{}}, View.gap{T.space_hairline()}, View.pad{T.space_1(), T.space_2(), T.space_1(), T.space_2()}],
      Kit.button_with_on(Ev, th, [Ui.btn_plain{}], "routine", [Web.attr{"type", "button"}, Web.on{Web.click{open_msg}}], [Kit.says_on(Ev, th, "span", "item-title", name), Kit.says_on(Ev, th, "span", "detail", words)]))),
    switch_on(Ev, th, switch_id, switch_label, on, switch_msg)])

# A run of a routine in the chat: a flat row that opens (`more_with_on`), its line the calendar icon,
# TITLE (the routine) and SUB (the kind of run) in the quiet tool look, and BODY (the instruction)
# under it when open. Written here: what a run looks like in chat is not documented.
def run_line_on(-Ev: Data, +th: Look.Theme, +open: Bool, +msg: Ev, +title: String, +sub: String, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  more_with_on(Ev, th, True{}, open, Some{msg}, line_on(Ev, th, "span", [tool_icon_on(Ev, th, "calendar"), kind_on(Ev, th, title), what_on(Ev, th, False{}, sub)]), body)

# The same flat row with another icon (ICON's id): a skill used is "book-open" (a skill is a set of
# instructions the Bot reads), not a routine's calendar.
def run_line_icon_on(-Ev: Data, +th: Look.Theme, +icon: String, +open: Bool, +msg: Ev, +title: String, +sub: String, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  more_with_on(Ev, th, True{}, open, Some{msg}, line_on(Ev, th, "span", [tool_icon_on(Ev, th, icon), kind_on(Ev, th, title), what_on(Ev, th, False{}, sub)]), body)

# Text kept as written, in the text face: <p class="pre">TEXT</p> (a skill's text, a used skill's text).
def says_pre_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  View.el{"p", [Web.attr{"class", "pre"}], LC.pre_text(th), [View.text{text}]}

# A card's field: <div class="card-field"><span class="detail">LABEL</span><p class="pre">VALUE</p></div>:
# the label quiet, the value in the text face, kept as written. Written here: a routine's or a skill's
# card shows what would be saved as labelled fields, not a command.
def card_field_on(-Ev: Data, +th: Look.Theme, +label: String, +value: String) -> View.Node<Ev>:
  el(Ev, "div", "card-field", LC.card_field(), [Kit.says_on(Ev, th, "span", "detail", label), says_pre_on(Ev, th, value)])

# A card's fields in a box at most `lines` card lines tall that scrolls (marked `id`), so a long text
# stays readable and the card's buttons stay under it.
def card_fields_on(-Ev: Data, +th: Look.Theme, +id: U32, +lines: U32, +fields: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.scroll{"div", [Web.attr{"class", "card-fields"}], LC.card_fields(lines), id, View.vertical{}, False{}, fields}

# ---------- A Bot's picture, the Bots in the side bar, Create New Bot ----------
#
# A Bot's picture is a shape in a colour (the documentation: "pick a shape and color for its picture").
# The shapes and colours are the hub's words: circle, square, triangle, diamond, hexagon; accent,
# success, warning, danger, neutral. Natively a circle is one round box and a square one box with
# radius_sm corners; the layout fills no other shape, so a triangle, a diamond and a hexagon are rows one
# pixel tall, each as wide as the shape is at that height, centred (their edges step by whole pixels:
# no antialiasing). The initial lies over the shape (a stack). Gap of the library's fonts: an emoji in a
# name draws as an empty box (the text faces have no emoji). On the web: <span class="avatar avatar--picture"
# data-shape="S" data-colour="C" role="img" aria-label="NAME"></span> (ui.css draws nothing for it yet).

def picture.col(+th: Look.Theme, +c: String) -> U32:
  pick(U32, String.eq(c, "success"), Look.col(th, Look.c_success{}),
    pick(U32, String.eq(c, "warning"), Look.col(th, Look.c_warning{}),
      pick(U32, String.eq(c, "danger"), Look.col(th, Look.c_danger{}),
        pick(U32, String.eq(c, "neutral"), Look.col(th, Look.c_text_3{}), Look.col(th, Look.c_accent{})))))

# The widths of the rows of a 20 px shape, top to bottom.
def picture.rows(+shape: String) -> List<&2, U32>:
  match shape:
    case "triangle":
      [2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14, 16, 16, 18, 18, 20, 20]
    case "diamond":
      [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 18, 16, 14, 12, 10, 8, 6, 4, 2]
    case "hexagon":
      [10, 12, 12, 14, 14, 16, 16, 18, 18, 20, 20, 18, 18, 16, 16, 14, 14, 12, 12, 10]
    case _:
      []

def picture.lines(-Ev: Data, ws: List<&2, U32>, +c: U32) -> List<&2, View.Node<Ev>>:
  match ws:
    case Nil{}:
      Nil{}
    case Con{+w, rest}:
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_box(w, 1, c, 0), []} <> picture.lines(Ev, rest, c)

# The soft fill and the text colour of a round or square picture (the avatar's: accent-soft and
# accent-text for accent; surface-2 and text-2 for neutral).
def picture.soft(+th: Look.Theme, +c: String) -> U32:
  pick(U32, String.eq(c, "success"), Look.col(th, Look.c_success_soft{}),
    pick(U32, String.eq(c, "warning"), Look.col(th, Look.c_warning_soft{}),
      pick(U32, String.eq(c, "danger"), Look.col(th, Look.c_danger_soft{}),
        pick(U32, String.eq(c, "neutral"), Look.col(th, Look.c_surface_2{}), Look.col(th, Look.c_accent_soft{})))))

def picture.ink(+th: Look.Theme, +c: String) -> U32:
  pick(U32, String.eq(c, "success"), Look.col(th, Look.c_success_text{}),
    pick(U32, String.eq(c, "warning"), Look.col(th, Look.c_warning_text{}),
      pick(U32, String.eq(c, "danger"), Look.col(th, Look.c_danger_text{}),
        pick(U32, String.eq(c, "neutral"), Look.col(th, Look.c_text_2{}), Look.col(th, Look.c_accent_text{})))))

# The letter's colour over a filled shape: the accent's foreground (as on a primary button).
def picture.fg(+th: Look.Theme) -> U32:
  Look.col(th, Look.c_accent_fg{})

# The shape, filled with the colour (one round box ringed in the surface, one square box, or the rows):
# solid, so every shape reads at 20 px on both grounds.
def picture.shape(-Ev: Data, +th: Look.Theme, +shape: String, +colour: String) -> View.Node<Ev>:
  match shape:
    case "square":
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_face(T.radius_sm(), picture.col(th, colour), picture.fg(th), Look.col(th, Look.c_surface{})), []}
    case "triangle":
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_rows(), picture.lines(Ev, picture.rows("triangle"), picture.col(th, colour))}
    case "diamond":
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_rows(), picture.lines(Ev, picture.rows("diamond"), picture.col(th, colour))}
    case "hexagon":
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_rows(), picture.lines(Ev, picture.rows("hexagon"), picture.col(th, colour))}
    case _:
      View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_face(T.radius_full(), picture.col(th, colour), picture.fg(th), Look.col(th, Look.c_surface{})), []}

# A name's initial, upper-cased (the avatar's letter; "" for no name).
def picture.initial(+name: String) -> String:
  match name:
    case SCon{Chr{+c}, rest}:
      SCon{Chr{pick(U32, (c >= 97 : U32) && (c <= 122 : U32), (c - 32 : U32), c)}, SNil{}}
    case SNil{}:
      ""

# THE picture of a Bot, wherever it shows (the side bar, the top bar, Details, the pickers, the form's
# preview): its shape filled in its colour, its initial over it in the accent's foreground.
def picture.of(-Ev: Data, +th: Look.Theme, +shape: String, +colour: String, +initial: String) -> List<&2, View.Node<Ev>>:
  [View.el{"i", [Web.attr{"aria-hidden", "true"}], LC.picture_stack(), [picture.shape(Ev, th, shape, colour), View.el{"b", [], LC.picture_letter(picture.fg(th)), [View.text{initial}]}]}]

# A Bot's picture with a given initial (the side bar's row passes it), named NAME for a screen reader.
def bot_picture_on(-Ev: Data, +th: Look.Theme, +shape: String, +colour: String, +initial: String, +name: String) -> View.Node<Ev>:
  View.el{"span", [Web.attr{"class", "avatar avatar--picture"}, Web.attr{"data-shape", shape}, Web.attr{"data-colour", colour}, Web.attr{"role", "img"}, Web.attr{"aria-label", name}], LC.picture(), picture.of(Ev, th, shape, colour, initial)}

# A Bot's picture for (shape, colour, name): the one def every place uses.
def bot_pic_on(-Ev: Data, +th: Look.Theme, +shape: String, +colour: String, +name: String) -> View.Node<Ev>:
  bot_picture_on(Ev, th, shape, colour, picture.initial(name), name)

# A Bot in the side bar with its picture, marked `id`: as side_bot_on, the picture in the avatar's place,
# its name semibold while it has unread activity (`unread`), the star for the primary Bot, its state's
# words and dot, with the handlers the screen gives (a click opens the Bot; a double click renames it; a
# right press opens its menu; a key on it: the menu's key); the state's words on one line, the name cut
# first. side_bot_pic_on: the same with a click only.
# <span class="tag">TEXT</span>: the design system's Tag (ui.css `.tag`): a few words in a small box.
def tag_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  text_in(Ev, "span", "tag", LC.tag(th), text)

# A tag between two pieces: the tag alone; nothing for no words.
def tag.one(-Ev: Data, +th: Look.Theme, +tag: String) -> List<&2, View.Node<Ev>>:
  match tag:
    case "":
      []
    case _:
      [tag_on(Ev, th, tag)]

def side_bot_row_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +initial: String, +shape: String, +colour: String, +primary: Bool, +unread: Bool, +state: String, +dot: List<&2, Ui.Dot>, +current: Bool, +ons: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "side__row"}], LC.side_col(), [mk(Ev, id, Kit.relay(Ev, LC.side_btn(), Kit.button_with_on(Ev, th, [Ui.btn_ghost{}], "", opt(Web.Attr<Ev>, current, Web.attr{"aria-current", "page"}, Web.attr{"type", "button"} <> ons),
    bot_picture_on(Ev, th, shape, colour, initial, "") <> text_in(Ev, "span", pick(String, unread, "side__text is-unread", "side__text"), pick(View.Look, unread, LC.side_text_unread(), LC.side_text()), name) <> opt(View.Node<Ev>, primary, Kit.icon_with_on(Ev, th, [Ui.icon_sm{}], "", [Web.attr{"role", "img"}, Web.attr{"aria-label", "Main Bot"}], "star"), [text_in(Ev, "span", "detail", LC.side_state(th), state), Kit.dot_with_on(Ev, th, dot, [Web.attr{"role", "img"}, Web.attr{"aria-label", state}])]))))]}

def side_bot_pic_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +initial: String, +shape: String, +colour: String, +primary: Bool, +unread: Bool, +state: String, +dot: List<&2, Ui.Dot>, +current: Bool, +msg: Ev) -> View.Node<Ev>:
  side_bot_row_on(Ev, th, id, name, initial, shape, colour, primary, unread, state, dot, current, [Web.on{Web.click{msg}}])

# A Bot's row while its name is edited in place: its picture and a one-line field (FIELD_ID, VALUE;
# typing sends `typing`, a key `keyed`), and the hub's refusal under it when there is one.
def side_bot_edit_on(-Ev: Data, +th: Look.Theme, +shape: String, +colour: String, +name: String, +field_id: String, +value: String, +hint: String, +err: String, +typing: Ev, +keyed: Ev) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "side__row"}], LC.side_col(), Kit.relay(Ev, [View.dir{View.row{}}, View.gap{T.space_2()}, View.align{View.center{}}, View.width{View.fill{1}}, View.pad{T.border_width(), T.space_2(), T.border_width(), T.space_2()}], View.el{"div", [], LC.side_col(), [bot_pic_on(Ev, th, shape, colour, name), Kit.relay(Ev, [View.width{View.fill{1}}, View.min_w{0}], rule_input_on(Ev, th, field_id, value, hint, hint, typing, keyed))]}) <> opt(View.Node<Ev>, Bool.not(String.is_empty(err)), Kit.relay(Ev, [View.pad{0, T.space_2(), 0, T.space_2()}], Kit.says_on(Ev, th, "p", "detail", err)), [])}

# A small menu at a box (the node marked `at`: a Bot's row), under it and lined up with its start, kept
# inside the window by the layout (it opens upward when there is no room below); a click outside it
# (on a clear shade over the window) sends `close`: <div class="menu" role="menu">(items)</div>.
def menu_at_on(-Ev: Data, +th: Look.Theme, +at: U32, +close: Ev, +items: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  [View.layer{T.layer_side(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, View.el{"div", [Web.attr{"class", "menu-shade"}, Web.attr{"aria-hidden", "true"}, Web.on{Web.click{close}}, Web.on{Web.pointer_down{close}}], LC.clear_shade(), []}},
   View.layer{T.layer_menu(), View.below{at, View.start{}, T.space_1()}, View.el{"div", [Web.attr{"class", "menu"}, Web.attr{"role", "menu"}], Look.menu(th, []), items}}]

# A menu's item marked `id`: its words; a click sends `msg`, a key `keyed` (the arrows move between
# items).
def menu_item_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +label: String, +msg: Ev, +keyed: Ev) -> View.Node<Ev>:
  mk(Ev, id, View.el{"button", [Web.attr{"class", "menu__item"}, Web.attr{"role", "menuitem"}, Web.attr{"type", "button"}, Web.on{Web.click{msg}}, Web.on{Web.key_down{keyed}}], Look.with_lay([View.width{View.fill{1}}], Look.menu_item(th, False{})), [Kit.menu_label(Ev, label, Look.menu_label())]})

# The top bar with the Bot's picture before its name (otherwise topbar_with_on).
# topbar_pic_with_on with a tag (TAG; "" none) after the Bot's name, before its state's words.
def topbar_pic_tag_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +shape: String, +colour: String, +state: String, +tag: String, +details: Ev) -> View.Node<Ev>:
  el(Ev, "div", "toolbar", LC.toolbar(th), Kit.relay(Ev, [View.pad{0, 0, 0, T.space_2()}], bot_pic_on(Ev, th, shape, colour, name)) <> (mk(Ev, id, Kit.relay(Ev, [View.pad{T.border_width(), (T.space_2() + T.border_width() : U32), T.border_width(), (T.space_2() + T.border_width() : U32)}], Kit.button_with_on(Ev, th, [Ui.btn_ghost{}], "", [Web.attr{"type", "button"}, Web.attr{"aria-label", "View conversation details"}, Web.on{Web.click{details}}], [Kit.says_on(Ev, th, "span", "item-title", name)]))) <>
    cat(View.Node<Ev>, tag.one(Ev, th, tag), [Kit.says_on(Ev, th, "span", "detail", state), el(Ev, "div", "toolbar__spacer", LC.spacer(), []), mk(Ev, (id + 2 : U32), Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_icon{}], "Details", "info", details))])))

def topbar_pic_with_on(-Ev: Data, +th: Look.Theme, +id: U32, +name: String, +shape: String, +colour: String, +state: String, +details: Ev) -> View.Node<Ev>:
  topbar_pic_tag_with_on(Ev, th, id, name, shape, colour, state, "", details)

# The side bar's head: the label ("Bots") and, at its end, the New Bot button (an icon button, "plus",
# named LABEL), marked `id`: <h2 class="side__label side__text">Bots</h2><div class="toolbar__spacer"></div>
# <button class="btn btn--ghost btn--sm btn--icon" aria-label="New Bot">#i-plus</button>.
def side_head_new_on(-Ev: Data, +th: Look.Theme, +id: U32, +title: String, +label: String, +msg: Ev) -> List<&2, View.Node<Ev>>:
  [Kit.relay(Ev, [View.width{View.fill{1}}], side_label_on(Ev, th, title)), mk(Ev, id, Kit.icon_button_on(Ev, th, [Ui.btn_ghost{}, Ui.btn_sm{}, Ui.btn_icon{}], label, "plus", msg))]

# The side bar with a head, a body that scrolls (marked `scroll_id`: twenty Bots run past the window's
# height) and a foot: <aside class="side is-open"><div class="side__head">(head)</div><nav
# class="side__body" aria-label="Bots">(body)</nav>(foot)</aside>.
def side_scroll_on(-Ev: Data, +th: Look.Theme, +scroll_id: U32, +head: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>, +foot: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "aside", "side is-open", LC.side(th), el(Ev, "div", "side__head", LC.side_head(), head) <> View.scroll{"nav", [Web.attr{"class", "side__body"}, Web.attr{"aria-label", "Bots"}], LC.side_body(), scroll_id, View.vertical{}, False{}, body} <> foot)

# A picker's choice: the picture (or nothing) and its words, pressed when chosen, marked `id`, with the
# focus ring: <button aria-pressed="true|false" type="button">(picture)WORDS</button>.
def pick_choice_on(-Ev: Data, +th: Look.Theme, +id: U32, +on: Bool, +kids: List<&2, View.Node<Ev>>, +msg: Ev) -> View.Node<Ev>:
  mk(Ev, id, ringed(Ev, th, Kit.relay(Ev, [View.gap{T.space_2()}, View.dir{View.row{}}, View.align{View.center{}}], Kit.choice_with_on(Ev, th, on, [Web.attr{"type", "button"}, Web.on{Web.click{msg}}], kids))))

# A labelled picker: <div class="field"><span class="field__label">LABEL</span><div class="picker"
# role="group" aria-label="LABEL">(choices)</div></div>.
def picker_on(-Ev: Data, +th: Look.Theme, +label: String, +choices: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "field", LC.section(), [Kit.says_on(Ev, th, "span", "field__label", label), View.el{"div", [Web.attr{"class", "picker"}, Web.attr{"role", "group"}, Web.attr{"aria-label", label}], LC.picker(), choices}])

# A dialog over a shade (a click on the shade sends `close`), centred in the window:
# <div class="shade" aria-hidden="true"></div><div class="dialog" role="dialog" aria-label="TITLE">
# <h2 class="group-title">TITLE</h2>(body)</div>.
def dialog_layer_on(-Ev: Data, +th: Look.Theme, +title: String, +close: Ev, +body: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  [View.layer{T.layer_side(), View.window{View.inset{0}, View.inset{0}, View.inset{0}, View.inset{0}}, View.el{"div", [Web.attr{"class", "shade"}, Web.attr{"aria-hidden", "true"}, Web.on{Web.click{close}}], LC.shade(), []}},
   View.layer{T.layer_menu(), View.window{View.free{}, View.free{}, View.free{}, View.free{}}, View.el{"div", [Web.attr{"class", "dialog"}, Web.attr{"role", "dialog"}, Web.attr{"aria-label", title}], LC.dialog(th, LC.dialog_w()), Kit.says_on(Ev, th, "h2", "group-title", title) <> body}}]

# The dialog's buttons, at its end.
def dialog_buttons_on(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  el(Ev, "div", "dialog__buttons", LC.dialog_buttons(), kids)
