# Laws of the chat's pieces (KIT_CHAT.bend, LOOK_CHAT.bend): one value, two drawers.
# 1. The web: HTML.bend's drawer on each piece gives the markup README.md and ui.css document for it,
#    written out here as the expected `Web.HTML` (UI.bend's defs where a piece holds one of its
#    components).
# 2. The native side's measures: each piece laid out by LAYOUT.bend is as big as ui.css says where the
#    tokens fix it (padding, a face's cell, gaps, a field's height, a card's padding, line heights). The
#    pen is Bend-UI's body; a text's width is what FACE.bend measures with its law font.
# 3. The looks: colors and corners the recipes compose, from the tokens.
import Base
import ./Web.bend as Web
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./FACE.bend as Face
import ./TEXT.bend as Text
import ./VIEW.bend as View
import ./LAYOUT.bend as Layout
import ./UI.bend as Ui
import ./LOOK.bend as Look
import ./KIT.bend as Kit
import ./LOOK_CHAT.bend as LC
import ./KIT_CHAT.bend as K
import ./HTML.bend as Html

type Ev is Data:
  go{}
  typing{value: String}
  more{}

def at(+n: String, +v: String) -> Web.Attr<Ev>:
  Web.attr{n, v}

def node(+tag: String, +as: List<&2, Web.Attr<Ev>>, +ks: List<&2, Web.HTML<Ev>>) -> Web.HTML<Ev>:
  Web.node{tag, as, ks}

def txt(+s: String) -> Web.HTML<Ev>:
  Web.text{s}

def dv(+c: String, +ks: List<&2, Web.HTML<Ev>>) -> Web.HTML<Ev>:
  Web.node{"div", [Web.attr{"class", c}], ks}

def sp(+c: String, +s: String) -> Web.HTML<Ev>:
  Web.node{"span", [Web.attr{"class", c}], [Web.text{s}]}

def plain(+s: String) -> View.Span<Ev>:
  View.plain{s}

# The fonts laws measure with (FACE.bend's law font in every face).
def fs() -> Text.Fbox:
  Text.fbox{Face.law_fonts()}

def draw(+n: View.Node<Ev>) -> Web.HTML<Ev>:
  Html.draw(Ev, n)

# ---------- 1. The web drawer gives the documented markup ----------

# README Chat: <div class="msg msg--me">Why did this law fail?</div>
law msg_me_is_its_markup:
  {draw(K.msg_me(Ev, [plain("Why did this law fail?")])) == dv("msg msg--me", [txt("Why did this law fail?")]) : Web.HTML<Ev>}

# A line break in the person's text stays a newline (pre-wrap shows it on the web).
law msg_me_keeps_its_lines:
  {draw(K.msg_me(Ev, [plain("one\ntwo")])) == dv("msg msg--me", [txt("one\ntwo")]) : Web.HTML<Ev>}

# README Chat: <div class="msg">It doesn't say how much a spell costs.</div>
law msg_is_its_markup:
  {draw(K.msg(Ev, [View.text{"It doesn't say"}])) == dv("msg", [txt("It doesn't say")]) : Web.HTML<Ev>}

# README Chat: the reply with its face, the face's slot as UI.bend's agent writes it.
law msg_face_is_its_markup:
  {draw(K.msg_face(Ev, "Unii", [View.text{"Hello"}])) == dv("msg msg--face", [dv("msg__face", [node("div", [at("data-ui-agent", "fairy"), at("data-size", "sm"), at("data-state", "idle"), at("data-mood", "neutral"), at("role", "img"), at("aria-label", "Unii")], [])]), dv("msg__body", [txt("Hello")])]) : Web.HTML<Ev>}

law chat_start_is_its_markup:
  {draw(K.chat_start(Ev, "Unii", K.composer(Ev, [], View.text{"box"}))) == dv("chat__start", [node("div", [], [node("div", [at("data-ui-agent", "fairy"), at("data-size", "lg"), at("data-state", "idle"), at("data-mood", "neutral"), at("role", "img"), at("aria-label", "Unii")], [])]), node("form", [at("class", "composer")], [txt("box")])]) : Web.HTML<Ev>}

# README Chat: <main class="page"><div class="chat">…</div></main>
law page_and_chat_are_their_markup:
  {draw(K.page(Ev, [K.chat(Ev, fs(), 600, 2, [K.msg_me(Ev, [plain("Hi")])])])) == node("main", [at("class", "page")], [dv("chat", [dv("msg msg--me", [txt("Hi")])])]) : Web.HTML<Ev>}

# README Prose: headings, paragraphs, inline code, a list, a rule; a list item's native marker is an
# empty element on the web (KIT_CHAT.bend's header).
law prose_is_its_markup:
  {draw(K.prose(Ev, [K.heading(Ev, 1, [plain("Spells")]), K.p(Ev, [[plain("Costs "), K.code_span(Ev, "mana"), plain(".")]]), K.list(Ev, False{}, [[plain("one")], [K.bold_span(Ev, "two")]]), K.rule(Ev)]))
    == dv("prose", [node("h1", [], [txt("Spells")]), node("p", [], [txt("Costs "), node("code", [], [txt("mana")]), txt(".")]),
      node("ul", [], [node("li", [], [node("span", [at("aria-hidden", "true"), at("hidden", "")], [txt("•")]), node("span", [], [txt("one")])]), node("li", [], [node("span", [at("aria-hidden", "true"), at("hidden", "")], [txt("•")]), node("span", [], [node("strong", [], [txt("two")])])])]),
      Ui.separator(Ev)]) : Web.HTML<Ev>}

law numbered_list_is_an_ol:
  {draw(K.list(Ev, True{}, [[plain("a")]])) == node("ol", [], [node("li", [], [node("span", [at("aria-hidden", "true"), at("hidden", "")], [txt("1.")]), node("span", [], [txt("a")])])]) : Web.HTML<Ev>}

# A paragraph of several lines: its lines as spans with <br> between.
law paragraph_lines:
  {draw(K.p(Ev, [[plain("a")], [plain("b")]])) == node("p", [], [node("span", [], [txt("a")]), node("br", [], []), node("span", [], [txt("b")])]) : Web.HTML<Ev>}

law headings_one_to_six:
  {(draw(K.heading(Ev, 3, [plain("x")])), draw(K.heading(Ev, 9, [plain("y")]))) == (node("h3", [], [txt("x")]), node("h6", [], [txt("y")])) : Web.HTML<Ev> & Web.HTML<Ev>}

law quote_is_a_blockquote:
  {draw(K.quote(Ev, [K.p(Ev, [[plain("q")]])])) == node("blockquote", [], [node("p", [], [txt("q")])]) : Web.HTML<Ev>}

# Spans: <em>, a link that also sends its message, an agent's name as a `.link` button.
law spans_are_their_markup:
  {draw(K.p(Ev, [[K.italic_span(Ev, "so"), K.link_span(Ev, "docs", "https://x.ai", go{}), K.name_span(Ev, "Scout", go{})]]))
    == node("p", [], [node("em", [], [txt("so")]), node("a", [at("href", "https://x.ai"), at("target", "_blank"), at("rel", "noopener"), Web.on{Web.click{go{}}}], [txt("docs")]), node("button", [at("class", "link link--icon"), at("type", "button"), Web.on{Web.click{go{}}}], [txt("[Scout]")])]) : Web.HTML<Ev>}

# README Prose: <div class="table-block"><table><thead><tr><th>…</th></tr></thead><tbody><tr><td>…</td></tr></tbody></table></div>
law table_is_its_markup:
  {draw(K.table(Ev, [[[plain("Spell")], [plain("Mana")]], [[plain("Spark")], [plain("1")]]]))
    == dv("table-block", [node("table", [], [node("thead", [], [node("tr", [], [node("th", [], [txt("Spell")]), node("th", [], [txt("Mana")])])]), node("tbody", [], [node("tr", [], [node("td", [], [txt("Spark")]), node("td", [], [txt("1")])])])])]) : Web.HTML<Ev>}

def code2() -> List<&2, K.Code>:
  [K.Code{0, "ls"}, K.Code{0, ""}]

# syntax.js codeBlock without Copy: a head with the name, the lines (an empty one holds a space).
law code_block_is_its_markup:
  {draw(K.code_block(Ev, 4, True{}, "Shell", [K.code_name(Ev, "Shell")], code2(), None{}))
    == node("figure", [at("class", "code-block syntax")], [node("figcaption", [at("class", "code-block__head")], [sp("code-block__name", "Shell")]),
      node("pre", [at("class", "code-block__pre"), at("tabindex", "0"), at("aria-label", "Code, Shell")], [node("code", [], [sp("code-block__line", "ls"), sp("code-block__line", " ")])])]) : Web.HTML<Ev>}

def ten() -> List<&2, K.Code>:
  [K.Code{0, "1"}, K.Code{0, "2"}, K.Code{0, "3"}, K.Code{0, "4"}, K.Code{0, "5"}, K.Code{0, "6"}, K.Code{0, "7"}, K.Code{0, "8"}, K.Code{0, "9"}, K.Code{0, "10"}]

def ten_html() -> List<&2, Web.HTML<Ev>>:
  [sp("code-block__line", "1"), sp("code-block__line", "2"), sp("code-block__line", "3"), sp("code-block__line", "4"), sp("code-block__line", "5"), sp("code-block__line", "6"), sp("code-block__line", "7"), sp("code-block__line", "8"), sp("code-block__line", "9"), sp("code-block__line", "10")]

# A bare, clipped block: no head, no name (no label), every line in the markup (CSS clips), "Show 2
# more lines".
law code_block_bare_clip:
  {draw(K.code_block(Ev, 4, False{}, "", [], ten(), Some{more{}}))
    == node("figure", [at("class", "code-block syntax code-block--bare code-block--clip")], [node("pre", [at("class", "code-block__pre"), at("tabindex", "0")], [node("code", [], ten_html())]),
      node("button", [at("type", "button"), at("class", "btn btn--plain btn--neutral btn--sm code-block__more"), Web.on{Web.click{more{}}}], [txt("Show 2 more lines")])]) : Web.HTML<Ev>}

# A diff's lines carry SYNTAX.bend's Diff classes on an inner span (as syntax.js writes them); its counts
# are `.changes__add` and `.changes__del` ("-" as the model writes it).
law diff_lines_and_counts:
  {draw(K.code_block(Ev, 4, True{}, "a.txt", View.el{"span", [], View.look0(), [K.code_name(Ev, "a.txt")]} <> K.changes(Ev, 1, 1), [K.Code{45, "- old"}, K.Code{43, "+ new"}], None{}))
    == node("figure", [at("class", "code-block syntax")], [node("figcaption", [at("class", "code-block__head")], [node("span", [], [sp("code-block__name", "a.txt")]), sp("changes__add", "+1"), sp("changes__del", "-1")]),
      node("pre", [at("class", "code-block__pre"), at("tabindex", "0"), at("aria-label", "Code, a.txt")], [node("code", [], [dv0("code-block__line", sp("syntax__del", "- old")), dv0("code-block__line", sp("syntax__add", "+ new"))])])]) : Web.HTML<Ev>}

def dv0(+c: String, +k: Web.HTML<Ev>) -> Web.HTML<Ev>:
  Web.node{"span", [Web.attr{"class", c}], [k]}

def summary.with(+icon: String, +line: List<&2, Web.HTML<Ev>>) -> Web.HTML<Ev>:
  node("summary", [at("class", "turn__row turn__row--sm"), Web.on{Web.click{go{}}}], [node("span", [at("class", "turn__mark")], [Ui.icon(Ev, icon)]), node("span", [at("class", "turn__main")], [node("span", [at("class", "turn__line")], line)])])

def tool_line() -> Web.HTML<Ev>:
  node("summary", [at("class", "turn__row turn__row--sm"), Web.on{Web.click{go{}}}], [sp("turn__mark", ""), sp("turn__main", "")])

def summary(+line: List<&2, Web.HTML<Ev>>) -> Web.HTML<Ev>:
  node("summary", [at("class", "turn__row turn__row--sm"), Web.on{Web.click{go{}}}], [node("span", [at("class", "turn__mark")], [Ui.icon(Ev, "chevron-right")]), node("span", [at("class", "turn__main")], [node("span", [at("class", "turn__line")], line)])])

# README turn: a tool call is a `details.turn__more` whose summary is the row (a chevron-right in its
# mark; the tool's icon, kind, what in mono and meta on its line); what it shows follows the summary,
# in place on the web even when closed.
law tool_is_its_markup:
  {draw(K.tool(Ev, "terminal", "shell", "ls -la", "mac", False{}, go{}, [K.out(Ev, False{}, "a.txt")]))
    == node("details", [at("class", "turn__more")], [summary([Ui.icon_with(Ev, [Ui.icon_sm{}], "", [], "terminal"), sp("tool__kind", "shell"), sp("tool__what mono", "ls -la"), sp("tool__meta", "mac")]), node("pre", [at("class", "turn__out")], [txt("a.txt")])]) : Web.HTML<Ev>}

# An open row's chevron points down (natively an icon cannot turn).
law tool_open_has_open:
  {draw(K.tool(Ev, "book-open", "read", "a.md", "", True{}, go{}, [])) == node("details", [at("class", "turn__more"), at("open", "")], [summary.with("chevron-down", [Ui.icon_with(Ev, [Ui.icon_sm{}], "", [], "book-open"), sp("tool__kind", "read"), sp("tool__what mono", "a.md")])]) : Web.HTML<Ev>}

# A folded block: a flat `.turn__more` whose line says how many.
law folded_block_is_flat_more:
  {draw(K.more(Ev, True{}, False{}, go{}, K.line(Ev, "span", [K.kind(Ev, "8x"), K.what(Ev, False{}, "Talked about spells")]), []))
    == node("details", [at("class", "turn__more turn__more--flat")], [summary([sp("tool__kind", "8x"), sp("tool__what", "Talked about spells")])]) : Web.HTML<Ev>}

law turn_row_is_its_markup:
  {draw(K.turn(Ev, [K.row(Ev, True{}, [Kit.dot(Ev, [Ui.dot_success{}])], [K.note(Ev, True{}, "failed")])]))
    == dv("turn", [dv("turn__row turn__row--sm", [dv("turn__mark", [Ui.dot(Ev, [Ui.dot_success{}])]), dv("turn__main", [sp("turn__note turn__note--error", "failed")])])]) : Web.HTML<Ev>}

# README Working: <div class="working"><span class="dot dot--warning"></span><span class="working__verb">Running</span>
# <span class="working__what mono">npm test</span><span class="working__time">12s</span></div>
law working_is_its_markup:
  {draw(K.working(Ev, [Ui.dot_warning{}], "Running", "npm test", "12s")) == dv("working", [Ui.dot(Ev, [Ui.dot_warning{}]), sp("working__verb", "Running"), sp("working__what mono", "npm test"), sp("working__time", "12s")]) : Web.HTML<Ev>}

# README Chat, the question that waits: the warning dot, the title, what it shows, the buttons.
law ask_is_its_markup:
  {draw(K.ask(Ev, fs(), 6, "Run a command", [K.note(Ev, False{}, "on mac · asked by Unii")], [K.ask_button(Ev, False{}, "Deny", go{}), K.ask_button(Ev, True{}, "Allow once", go{})]))
    == dv("ask", [dv("turn__row", [dv("turn__mark", [Ui.dot(Ev, [Ui.dot_warning{}])]), dv("turn__main", [sp("ask__title", "Run a command"), sp("turn__note", "on mac · asked by Unii"), dv("turn__actions", [
      Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_bordered{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("Deny")]), Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_primary{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("Allow once")])])])])]) : Web.HTML<Ev>}

def send_icon() -> Web.HTML<Ev>:
  Ui.icon(Ev, "arrow-up")

# README Chat, one field with the send button inside: disabled while empty; Enter is the screen's
# (enterkeyhint="send", each key sent as key_down).
law composer_is_its_markup:
  {draw(K.composer(Ev, [], K.composer_box(Ev, fs(), "say", "", "Message Unii", typing{""}, typing{""}, go{})))
    == node("form", [at("class", "composer")], [dv("composer__box", [dv("composer__field", [node("textarea", [at("class", "composer__text"), at("id", "say"), at("rows", "1"), at("placeholder", "Message Unii"), at("aria-label", "Message"), at("enterkeyhint", "send"), Web.prop{"value", ""}, Web.on{Web.input{typing{""}}}, Web.on{Web.key_down{typing{""}}}], []),
      node("button", [at("class", "btn btn--primary btn--sm btn--icon btn--round composer__send"), at("type", "submit"), at("aria-label", "Send"), at("disabled", ""), Web.on{Web.click{go{}}}], [send_icon()])])])]) : Web.HTML<Ev>}

law composer_with_text_sends:
  {draw(K.composer_box(Ev, fs(), "say", "hi", "Message Unii", typing{""}, typing{""}, go{}))
    == dv("composer__box", [dv("composer__field", [node("textarea", [at("class", "composer__text"), at("id", "say"), at("rows", "1"), at("placeholder", "Message Unii"), at("aria-label", "Message"), at("enterkeyhint", "send"), Web.prop{"value", "hi"}, Web.on{Web.input{typing{""}}}, Web.on{Web.key_down{typing{""}}}], []),
      node("button", [at("class", "btn btn--primary btn--sm btn--icon btn--round composer__send"), at("type", "submit"), at("aria-label", "Send"), Web.on{Web.click{go{}}}], [send_icon()])])]) : Web.HTML<Ev>}

# README Side bar: <aside class="side is-open"><div class="side__head">…</div><nav class="side__body">…</nav></aside>;
# the primary Bot with its star (named "Main Bot", as the documentation's mockup), its state after
# its name, its dot.
law side_is_its_markup:
  {draw(K.side(Ev, [], [K.side_label(Ev, "Bots"), K.side_bot(Ev, "Unii", "U", True{}, "Idle", [], True{}, go{})]))
    == node("aside", [at("class", "side is-open")], [dv("side__head", []), node("nav", [at("class", "side__body"), at("aria-label", "Bots")], [node("h2", [at("class", "side__label side__text")], [txt("Bots")]),
      dv("side__row", [Ui.button_with(Ev, [Ui.btn_ghost{}], "", [at("aria-current", "page"), Web.on{Web.click{go{}}}], [sp("avatar avatar--accent", "U"), sp("side__text", "Unii"), Ui.icon_with(Ev, [Ui.icon_sm{}], "", [at("role", "img"), at("aria-label", "Main Bot")], "star"), sp("detail", "Idle"), Ui.dot_with(Ev, [], [at("role", "img"), at("aria-label", "Idle")])])])])]) : Web.HTML<Ev>}

# README Toolbar: the Bot's name and state, a spacer, the Details button.
law topbar_is_its_markup:
  {draw(K.topbar(Ev, "Unii", "Idle", go{})) == dv("toolbar", [sp("item-title", "Unii"), sp("detail", "Idle"), dv("toolbar__spacer", []), Ui.icon_button(Ev, [Ui.btn_ghost{}, Ui.btn_icon{}], "Details", "info", go{})]) : Web.HTML<Ev>}

# The Details panel: a `.panel` with its sections; a computer's setting is a `.segmented`; a rule has
# its Remove button.
law details_is_its_markup:
  {draw(K.details(Ev, LC.details_layer(), go{}, [K.section(Ev, "Computers", "Where this Bot may run commands.", [K.computer(Ev, "mac", [Kit.choice(Ev, "Ask every time", True{}, go{})], "Each action waits for your answer.")]), K.section(Ev, "Allow automatically", "", [K.item(Ev, "Run a command", "ls", "Remove", go{})])]))
    == Ui.panel_as(Ev, "aside", "", [], [Ui.panel_header(Ev, [Ui.says(Ev, "h2", "group-title", "Details"), Ui.icon_button(Ev, [Ui.btn_ghost{}, Ui.btn_sm{}, Ui.btn_icon{}], "Close", "x", go{})]), Ui.panel_body_with(Ev, "", [], [
      node("section", [at("class", "section")], [Ui.says(Ev, "h3", "item-title", "Computers"), Ui.says(Ev, "p", "detail", "Where this Bot may run commands."), dv("section__body", [dv("outline__item", [dv("outline__row", [Ui.icon(Ev, "monitor"), sp("item-title", "mac")]), Ui.segmented(Ev, [], "Setting for mac", [Ui.choice(Ev, "Ask every time", True{}, go{})]), Ui.says(Ev, "p", "detail", "Each action waits for your answer.")])])]),
      node("section", [at("class", "section")], [Ui.says(Ev, "h3", "item-title", "Allow automatically"), dv("section__body", [dv("outline__row", [dv("outline__item", [sp("item-title", "Run a command"), sp("detail mono", "ls")]), Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_bordered{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("Remove")])])])])])]) : Web.HTML<Ev>}

# The sign-in door: `.page-center` holding a `.form`.
law door_is_its_markup:
  {draw(K.door(Ev, fs(), "UniiBots", "One Bot.", Kit.input_with(Ev, [], "", [at("id", "who")]), Kit.button(Ev, [Ui.btn_primary{}], "Continue with email", go{}), ""))
    == dv("page-center", [node("form", [at("class", "form")], [Ui.says(Ev, "h1", "section-title", "UniiBots"), node("p", [at("class", "lead")], [txt("One Bot.")]), Ui.input_with(Ev, [], "", [at("id", "who")]), Ui.button(Ev, [Ui.btn_primary{}], "Continue with email", go{}), Ui.says(Ev, "p", "detail", "")])]) : Web.HTML<Ev>}

# The notes: a status stack of `.toast` lines, the newest three.
law toasts_markup:
  {draw(K.toasts(Ev, ["Old.", "Saved.", "Sent.", "Newest."])) == node("div", [at("class", "toasts"), at("role", "status")], [node("p", [at("class", "toast")], [txt("Saved.")]), node("p", [at("class", "toast")], [txt("Sent.")]), node("p", [at("class", "toast")], [txt("Newest.")])]) : Web.HTML<Ev>}

# The Details over the window: the shade (a click closes) then the panel, in place on the web.
law details_layer_markup:
  {Html.draw_all(Ev, K.details_layer(Ev, go{}, [])) == [node("div", [at("class", "shade"), at("aria-hidden", "true"), Web.on{Web.click{go{}}}], []), Ui.panel_as(Ev, "aside", "", [], [Ui.panel_header(Ev, [Ui.says(Ev, "h2", "group-title", "Details"), Ui.icon_button(Ev, [Ui.btn_ghost{}, Ui.btn_sm{}, Ui.btn_icon{}], "Close", "x", go{})]), Ui.panel_body_with(Ev, "", [], [])])] : List<&2, Web.HTML<Ev>>}

# The conversation's spacer: an empty element on the web.
law chat_pad_markup:
  {draw(K.chat_pad(Ev)) == node("span", [at("aria-hidden", "true"), at("hidden", "")], []) : Web.HTML<Ev>}

# The theme never changes the markup.
law dark_markup_is_the_same:
  {(draw(K.msg_me_on(Ev, Look.dark{}, [plain("Hi")])), draw(K.ask_on(Ev, Look.dark{}, fs(), 6, "Run", [], []))) == (draw(K.msg_me(Ev, [plain("Hi")])), draw(K.ask(Ev, fs(), 6, "Run", [], []))) : Web.HTML<Ev> & Web.HTML<Ev>}

# ---------- 2. Measures on the native side ----------

def no_part(+s: U32, +k: U32) -> View.Node<Ev>:
  View.text{""}

def lay(+n: View.Node<Ev>) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, Layout.layout(~U32, ~Ev, ~no_part, 0, n, View.pen0(), Layout.env0(Face.law_fonts(), 600, 400), Layout.cache0(Ev)))

def rect.of(+m: Maybe<&2, Layout.Abs<Ev>>) -> U32 & (U32 & (U32 & U32)):
  match m:
    case Some{Layout.Abs{x, y, w, h, what}}:
      (x, (y, (w, h)))
    case None{}:
      (0, (0, (0, 0)))

def find(+n: View.Node<Ev>, +id: U32) -> U32 & (U32 & (U32 & U32)):
  rect.of(Layout.find(Ev, lay(n), id))

# A column of 600 px, as the conversation gives its rows, with the piece marked 1 in it.
def host(+n: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [], View.look([View.width{View.fix{600}}, View.align{View.stretch{}}], [], [], []), [Kit.mark(Ev, 1, n)]}

def h_of(r: U32 & (U32 & (U32 & U32))) -> U32:
  match r:
    case (x, (y, (w, h))):
      h

def w_of(r: U32 & (U32 & (U32 & U32))) -> U32:
  match r:
    case (x, (y, (w, h))):
      w

def wh_of(r: U32 & (U32 & (U32 & U32))) -> U32 & U32:
  match r:
    case (x, (y, (w, h))):
      (w, h)

def box1(+n: View.Node<Ev>) -> U32 & (U32 & (U32 & U32)):
  find(host(n), 1)

def fixed(+w: U32, +h: U32) -> View.Node<Ev>:
  View.el{"i", [], View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [], [], []), []}

def wid(+px: U32, +s: String) -> U32:
  Text.px_up(Face.width64(Face.law_fonts(), Face.regular(), px, s))

def body_line() -> U32:
  Face.line_px(T.text_lg(), 165)

# LAW: the person's bubble hugs its text plus space_3 by --chat-box-x of padding, one body line tall,
# at the right of its column.
law bubble_padding_and_place:
  {box1(K.msg_me(Ev, [plain("Hi")])) == ((600 - wid(T.text_lg(), "Hi") - 2 * T.space_3() : U32), (0, ((wid(T.text_lg(), "Hi") + 2 * T.space_3() : U32), (body_line() + 2 * T.space_3() : U32)))) : U32 & (U32 & (U32 & U32))}

# LAW: a long bubble stops at msg_max.
law bubble_stops_at_msg_max:
  {w_of(box1(K.msg_me(Ev, [plain("A long message that is much wider than four hundred and eighty pixels once it is set at fifteen")]))) == T.msg_max() : U32}

# LAW: the reply's body starts after the face's cell (msg_face) and space_3; the cell is one body line.
law face_cell_and_gap:
  {(find(host(K.msg_face(Ev, "Unii", [Kit.mark(Ev, 2, fixed(40, 10))])), 2), wh_of(box1(K.msg_face(Ev, "Unii", [])))) == (((T.msg_face() + T.space_3() : U32), (0, (40, 10))), (600, body_line())) : (U32 & (U32 & (U32 & U32))) & (U32 & U32)}

# LAW: the composer's box is control_lg tall when empty: the text is field_inner tall (control_lg less
# a hairline and the border each side), a hairline and the border in.
law composer_field_heights:
  {(h_of(box1(K.composer_box(Ev, fs(), "say", "", "Message", typing{""}, typing{""}, go{}))), find(host(K.composer_box(Ev, fs(), "say", "", "Message", typing{""}, typing{""}, go{})), Kit.id_of("say")))
    == (T.control_lg(), (((600 - U32.min(LC.measure(fs()), 600)) / 2 + T.space_hairline() + T.border_width() : U32), ((T.space_hairline() + T.border_width() : U32), ((U32.min(LC.measure(fs()), 600) - 2 * (T.space_hairline() + T.border_width()) - T.space_1() - T.control_sm() : U32), (T.control_lg() - 2 * (T.space_hairline() + T.border_width()) : U32))))) : U32 & (U32 & (U32 & (U32 & U32)))}

# LAW: the text grows a field_inner line at a time, to composer_max's whole lines.
law composer_grows_to_its_lines:
  {(h_of(find(host(K.composer_box(Ev, fs(), "say", "a\nb\nc", "", typing{""}, typing{""}, go{})), Kit.id_of("say"))), h_of(find(host(K.composer_box(Ev, fs(), "say", "1\n2\n3\n4\n5\n6\n7\n8", "", typing{""}, typing{""}, go{})), Kit.id_of("say"))))
    == ((3 * LC.field_inner() : U32), (T.composer_max() / LC.field_inner() * LC.field_inner() : U32)) : U32 & U32}

# LAW: a question (centered, at most --measure wide) has its title space_3 and its border in, past the mark's column and space_2; what it
# shows comes space_3 under the title's body line.
law ask_padding_and_gaps:
  {find(host(K.ask(Ev, fs(), 6, "A", [Kit.mark(Ev, 2, fixed(10, 10))], [])), 2) == (((600 - U32.min(LC.measure(fs()), 600)) / 2 + T.space_3() + T.border_width() + T.space_4() + T.space_2() : U32), ((T.space_3() + T.border_width() + body_line() + T.space_3() : U32), (10, 10))) : U32 & (U32 & (U32 & U32))}

# LAW: a tool call's row is one small line (text_sm at leading_ui) plus the drop the browser gives its
# texts under the icon (`.turn__line { align-items: baseline }`: 18.8 px in the browser).
law tool_line_height:
  {h_of(box1(K.tool(Ev, "terminal", "shell", "ls", "", False{}, go{}, [K.out(Ev, False{}, "x")]))) == (Face.line_px(T.text_sm(), 140) + LC.tool_text_drop() : U32) : U32}

# LAW: what a call shows starts space_1 under its summary (a small line and the icon's drop), space_4 +
# space_2 in.
law tool_out_place:
  {find(host(K.tool(Ev, "terminal", "shell", "ls", "", True{}, go{}, [Kit.mark(Ev, 2, K.out(Ev, False{}, "x"))])), 2) == (0, ((Face.line_px(T.text_sm(), 140) + LC.tool_text_drop() : U32), (600, (T.space_1() + Face.line_px(T.text_sm(), 140) : U32)))) : U32 & (U32 & (U32 & U32))}

# LAW: the working line: space_3 above and below its tallest part (its working_dot), --chat-box-x in.
law working_padding:
  {box1(K.working(Ev, [Ui.dot_warning{}], "Run", "", "")) == (0, (0, (600, (2 * T.space_3() + U32.max(T.working_dot(), Face.line_px(T.text_sm(), 140)) : U32)))) : U32 & (U32 & (U32 & U32))}

# LAW: a code block with a head: the border, the head (space_3 round its text_xs name, a rule), the
# lines (space_3 above and below, text_sm at leading_body), the border.
law code_block_heights:
  {h_of(box1(K.code_block(Ev, 4, True{}, "Shell", [K.code_name(Ev, "Shell")], code2(), None{})))
    == (T.border_width() + T.space_3() + Face.line_px(T.text_xs(), 140) + T.space_3() + T.border_width() + T.space_3() + 2 * Face.line_px(T.text_sm(), 165) + T.space_3() + T.border_width() : U32) : U32}

# LAW: a clipped block draws code_clip_lines lines and its button.
law code_block_clip_height:
  {h_of(box1(K.code_block(Ev, 4, False{}, "Bend", [], ten(), Some{more{}})))
    == (T.border_width() + T.space_3() + T.code_clip_lines() * Face.line_px(T.text_sm(), 165) + T.space_3() + T.control_sm() + T.border_width() : U32) : U32}

# LAW: prose margins become padding: a paragraph after an h2 starts space_2 (the h2's margin) under it;
# a paragraph after a paragraph space_3.
law prose_spacing:
  {(find(host(K.prose(Ev, [K.heading(Ev, 2, [plain("T")]), Kit.mark(Ev, 2, K.p(Ev, [[plain("a")]]))])), 2), find(host(K.prose(Ev, [K.p(Ev, [[plain("a")]]), Kit.mark(Ev, 2, K.p(Ev, [[plain("b")]]))])), 2))
    == ((0, (Face.line_px(T.role_group(), 125), (600, (T.space_2() + Face.line_px(T.text_md(), 140) : U32)))), (0, (Face.line_px(T.text_md(), 140), (600, (T.space_3() + Face.line_px(T.text_md(), 140) : U32))))) : (U32 & (U32 & (U32 & U32))) & (U32 & (U32 & (U32 & U32)))}

# LAW: a table cell: space_2 above, the rule under a header row (and its border), none in the first
# column's left.
law table_cell_padding:
  {h_of(box1(K.table(Ev, [[[plain("A")], [plain("B")]], [[plain("C")], [plain("D")]]])))
    == (2 * (2 * T.space_2() + Face.line_px(T.text_md(), 140)) + T.border_width() : U32) : U32}

# LAW: the conversation: its spacer row above (space_7 less msg_gap: the column has no gap, each row of
# the conversation brings msg_gap above it, ROWS's rows_chunk and row_top), its content --measure less
# 2 x space_5 wide, centered in its room (the side padding is what centering leaves, rounded down); the
# person's bubble at the content's right end.
law chat_padding:
  {find(View.el{"div", [], View.look([View.width{View.fix{1000}}, View.height{View.fix{400}}], [], [], []), [K.chat(Ev, fs(), 1000, 8, [K.chat_pad(Ev), Kit.mark(Ev, 2, K.msg_me(Ev, [plain("Hi")]))])]}, 2)
    == ((1000 - (1000 - (LC.measure(fs()) - 2 * T.space_5())) / 2 - wid(T.text_lg(), "Hi") - 2 * T.space_3() : U32), ((T.space_7() - T.msg_gap() : U32), ((wid(T.text_lg(), "Hi") + 2 * T.space_3() : U32), (body_line() + 2 * T.space_3() : U32)))) : U32 & (U32 & (U32 & U32))}

# LAW: the measure is 68 advances of "0" at text_md.
law measure_is_68ch:
  {LC.measure(fs()) == ((68 * Face.width64(Face.law_fonts(), Face.regular(), 13, "0") + 32) / 64 : U32) : U32}

# ---------- 3. Looks ----------

def skin.of(+lk: View.Look) -> View.Skin:
  match lk:
    case View.Look.of{l, s, i, st}:
      s

def hex(+s: String) -> U32:
  Paint.hex(s)

# LAW: the bubble is accent-soft with radius_lg corners; the question's border is the accent with the
# accent-soft halo focus_halo wide; the working line is the surface.
law chat_colors:
  {(skin.of(LC.msg_me(Look.light{})), (skin.of(LC.ask(Look.light{}, fs())), skin.of(LC.working(Look.dark{}))))
    == (View.Skin{View.rgb{hex(T.color_accent_soft())}, View.Border{0, 0, View.all_sides()}, T.radius_lg(), 255, View.Ring{0, 0, 0}, False{}, False{}},
      (View.Skin{View.rgb{hex(T.color_surface())}, View.Border{T.border_width(), hex(T.color_accent()), View.all_sides()}, T.radius_lg(), 255, View.Ring{T.focus_halo(), hex(T.color_accent_soft()), 0}, False{}, False{}},
       View.Skin{View.rgb{hex(T.dark_surface())}, View.Border{0, 0, View.all_sides()}, T.radius_lg(), 255, View.Ring{0, 0, 0}, False{}, False{}})) : View.Skin & (View.Skin & View.Skin)}

# LAW: a code block in prose is the surface in a syntax-border border with --chat-card-radius, clipped;
# in the dark, the dark syntax border.
law code_block_colors:
  {(skin.of(LC.code_block(Look.light{}, True{})), skin.of(LC.code_block(Look.dark{}, False{})))
    == (View.Skin{View.rgb{hex(T.color_surface())}, View.Border{T.border_width(), hex(T.syntax_border()), View.all_sides()}, T.radius_md(), 255, View.Ring{0, 0, 0}, True{}, False{}},
      View.Skin{View.rgb{hex(T.dark_syntax_bg())}, View.Border{T.border_width(), hex(T.dark_syntax_border()), View.all_sides()}, T.radius_md(), 255, View.Ring{0, 0, 0}, True{}, False{}}) : View.Skin & View.Skin}

# LAW: the disabled send button draws nothing (alpha 0) and keeps its room.
def disabled.of(+lk: View.Look) -> View.Over:
  match lk:
    case View.Look.of{l, s, i, View.States{h, p, f, d}}:
      d

law send_disabled_is_invisible:
  {disabled.of(LC.composer_send(Look.light{})) == View.Over{[View.opacity{0}], []} : View.Over}

# LAW: the shade is black at dialog_backdrop_percent; the Details panel is the surface with a border
# at its left.
law shade_and_details_colors:
  {(skin.of(LC.shade()), skin.of(LC.details(Look.light{}, 380))) == (View.Skin{View.rgb{0}, View.Border{0, 0, View.all_sides()}, 0, 102, View.Ring{0, 0, 0}, False{}, False{}}, View.Skin{View.rgb{hex(T.color_surface())}, View.Border{T.border_width(), hex(T.color_border()), View.Sides{False{}, False{}, False{}, True{}}}, 0, 255, View.Ring{0, 0, 0}, False{}, False{}}) : View.Skin & View.Skin}

# ---------- 4. The second fix round ----------

def ink.size(+lk: View.Look) -> View.Inh<U32>:
  match lk:
    case View.Look.of{l, s, View.Ink{f, z, c, ln, w, a}, st}:
      z

# LAW: a reply's headings go on h{min(4, k + 1)} as the original page's, their sizes descending
# (text_2xl, text_xl, the body's).
law reply_headings_descend:
  {((draw(K.reply_heading_on(Ev, Look.light{}, 1, [plain("a")])), (draw(K.reply_heading_on(Ev, Look.light{}, 2, [plain("b")])), draw(K.reply_heading_on(Ev, Look.light{}, 5, [plain("c")])))), (ink.size(LC.reply_heading(2)), (ink.size(LC.reply_heading(3)), ink.size(LC.reply_heading(4)))))
    == ((node("h2", [], [txt("a")]), (node("h3", [], [txt("b")]), node("h4", [], [txt("c")]))), (View.own{T.text_2xl()}, (View.own{T.text_xl()}, View.inherit{}))) : (Web.HTML<Ev> & (Web.HTML<Ev> & Web.HTML<Ev>)) & (View.Inh<U32> & (View.Inh<U32> & View.Inh<U32>))}

def four() -> View.Node<Ev>:
  K.computer_with_on(Ev, Look.light{}, LC.details_layer(), "mac", [Kit.mark(Ev, 11, Kit.choice(Ev, "Ask every time", True{}, go{})), Kit.mark(Ev, 12, Kit.choice(Ev, "Always allow", False{}, go{})), Kit.mark(Ev, 13, Kit.choice(Ev, "Never allow", False{}, go{})), Kit.mark(Ev, 14, Kit.choice(Ev, "Review", False{}, go{}))], "note")

def three() -> View.Node<Ev>:
  K.computer_with_on(Ev, Look.light{}, LC.details_layer(), "mac", [Kit.mark(Ev, 11, Kit.choice(Ev, "Ask", True{}, go{})), Kit.mark(Ev, 12, Kit.choice(Ev, "Always", False{}, go{})), Kit.mark(Ev, 13, Kit.choice(Ev, "Never", False{}, go{}))], "note")

def panel_w() -> U32:
  (LC.details_layer() - 2 * T.panel_padding() - T.border_width() : U32)

def in_panel(+n: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [], View.look([View.width{View.fix{panel_w()}}, View.align{View.stretch{}}], [], [], []), [n]}

def x_of(r: U32 & (U32 & (U32 & U32))) -> U32:
  match r:
    case (x, (y, (w, h))):
      x

def y_of(r: U32 & (U32 & (U32 & U32))) -> U32:
  match r:
    case (x, (y, (w, h))):
      y

# LAW: three choices share the panel's row equally (within a pixel), with no room left at the end; four
# wrap to two rows of two, the second row under the first.
law choices_share_the_row:
  {((w_of(find(in_panel(three()), 11)) + 1 >= w_of(find(in_panel(three()), 13)) : U32) && (w_of(find(in_panel(three()), 13)) + 1 >= w_of(find(in_panel(three()), 11)) : U32) && U32.is_eq((x_of(find(in_panel(three()), 13)) + w_of(find(in_panel(three()), 13)) : U32), (panel_w() - T.segmented_padding() - T.border_width() : U32)),
    (U32.is_eq(y_of(find(in_panel(four()), 11)), y_of(find(in_panel(four()), 12))) && (y_of(find(in_panel(four()), 13)) > y_of(find(in_panel(four()), 11)) : U32) && U32.is_eq(x_of(find(in_panel(four()), 13)), x_of(find(in_panel(four()), 11)))))
    == (True{}, True{}) : Bool & Bool}

# LAW: the composer puts nothing between the banner and the box (ui.css has no room there).
law composer_banner_touches_the_box:
  {y_of(find(host(K.composer(Ev, [Kit.mark(Ev, 2, K.reconnecting(Ev, "Reconnecting…"))], Kit.mark(Ev, 3, K.composer_box(Ev, fs(), "say", "", "Message", typing{""}, typing{""}, go{})))), 3)) == (y_of(find(host(K.composer(Ev, [Kit.mark(Ev, 2, K.reconnecting(Ev, "Reconnecting…"))], Kit.mark(Ev, 3, K.composer_box(Ev, fs(), "say", "", "Message", typing{""}, typing{""}, go{})))), 2)) + h_of(find(host(K.composer(Ev, [Kit.mark(Ev, 2, K.reconnecting(Ev, "Reconnecting…"))], Kit.mark(Ev, 3, K.composer_box(Ev, fs(), "say", "", "Message", typing{""}, typing{""}, go{})))), 2)) : U32) : U32}

# LAW: the top bar's name is a button that opens the Details, named "View conversation details"; the
# info button follows.
law topbar_name_opens_details:
  {draw(K.topbar_with_on(Ev, Look.light{}, 0, "Unii", "Idle", go{})) == dv("toolbar", [Ui.button_with(Ev, [Ui.btn_ghost{}], "", [at("type", "button"), at("aria-label", "View conversation details"), Web.on{Web.click{go{}}}], [Ui.says(Ev, "span", "item-title", "Unii")]), sp("detail", "Idle"), dv("toolbar__spacer", []), Ui.icon_button(Ev, [Ui.btn_ghost{}, Ui.btn_icon{}], "Details", "info", go{})]) : Web.HTML<Ev>}

# LAW: the "fold all" bar and the person's row are their markup.
law bar_and_me_markup:
  {(draw(K.composer_bar_on(Ev, Look.light{}, fs(), [Kit.button_with(Ev, [Ui.btn_ghost{}, Ui.btn_sm{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [View.text{"fold all"}])])), draw(K.side_me_on(Ev, Look.light{}, 0, "Ada", go{})))
    == (dv("composer__bar", [Ui.button_with(Ev, [Ui.btn_ghost{}, Ui.btn_sm{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("fold all")])]), dv("side__row", [Ui.button_with(Ev, [Ui.btn_ghost{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [sp("side__text", "Ada"), sp("detail", "Sign out")])])) : Web.HTML<Ev> & Web.HTML<Ev>}

# ---------- 5. The third round ----------

def word(n: Nat, +acc: String) -> String:
  match n:
    case 0n:
      acc
    case 1n+m:
      word(m, "x" ++ acc)

# LAW: a 300-character word in the person's bubble wraps inside it (View.pre_wrap_any, ui.css's
# `.msg { overflow-wrap: anywhere }`): the bubble stays at msg_max and takes several lines.
law bubble_breaks_a_long_word:
  {((w_of(box1(K.msg_me(Ev, [plain(word(300n, ""))]))) <= T.msg_max() : U32), (h_of(box1(K.msg_me(Ev, [plain(word(300n, ""))]))) > body_line() * 3 : U32)) == (True{}, True{}) : Bool & Bool}

# LAW: a clipped message's button says the web app's words: "Show all" while clipped, "Show less".
law clip_button_words:
  {(draw(K.clip_button_on(Ev, Look.light{}, False{}, go{})), draw(K.clip_button_on(Ev, Look.light{}, True{}, go{})))
    == (node("button", [at("type", "button"), at("class", "btn btn--plain btn--neutral btn--sm"), Web.on{Web.click{go{}}}], [txt("Show all")]), node("button", [at("type", "button"), at("class", "btn btn--plain btn--neutral btn--sm"), Web.on{Web.click{go{}}}], [txt("Show less")])) : Web.HTML<Ev> & Web.HTML<Ev>}

# LAW: a call still streaming (no message yet) is open and its line sends nothing.
law streaming_call_sends_nothing:
  {draw(K.tool_with_on(Ev, Look.light{}, "terminal", "shell", "ls", "", True{}, None{}, []))
    == node("details", [at("class", "turn__more"), at("open", "")], [node("summary", [at("class", "turn__row turn__row--sm")], [node("span", [at("class", "turn__mark")], [Ui.icon(Ev, "chevron-down")]), node("span", [at("class", "turn__main")], [node("span", [at("class", "turn__line")], [Ui.icon_with(Ev, [Ui.icon_sm{}], "", [], "terminal"), sp("tool__kind", "shell"), sp("tool__what mono", "ls")])])])]) : Web.HTML<Ev>}

def tall.details() -> View.Node<Ev>:
  View.el{"div", [], View.look([View.width{View.fix{380}}, View.height{View.fix{400}}, View.align{View.stretch{}}], [], [], []), [K.details_scroll_on(Ev, Look.light{}, 3, 5, 380, go{}, [fixed(300, 900)])]}

# LAW: the Details' body is a scroll (id 5) under its heading: in a 400 px window its content (900 px)
# scrolls inside, the heading stays.
law details_body_scrolls:
  {(h_of(find(tall.details(), 5)) < 400 : U32) == True{} : Bool}

# LAW: a reply's h4 keeps 1.33em above and below (the browser's own margins: ui.css has no rule).
law h4_margins:
  {(K.margin_top("h4"), K.margin_bottom("h4")) == (20, 20) : U32 & U32}

# LAW: a list's markers and the conversation's spacers take no focus: no id is focusable in them.
law markers_take_no_focus:
  {Layout.out.focus(Ev, Layout.layout(~U32, ~Ev, ~no_part, 0, host(K.list(Ev, False{}, [[plain("a")], [plain("b")]])), View.pen0(), Layout.env0(Face.law_fonts(), 600, 400), Layout.cache0(Ev))) == [] : List<&2, U32>}

# ---------- Custom rules: adding and editing; a closed question ----------

def rule_field() -> View.Node<Ev>:
  K.rule_input_on(Ev, Look.light{}, "rule", "", "Describe one action", "When UniiBot wants to:", typing{""}, go{})

def rule_field_html() -> Web.HTML<Ev>:
  Ui.input_with(Ev, [Ui.input_sm{}], "", [at("id", "rule"), at("value", ""), at("placeholder", "Describe one action"), at("aria-label", "When UniiBot wants to:"), Web.on{Web.input{typing{""}}}, Web.on{Web.key_down{go{}}}])

# LAW: a rule's field is a small input with its id, value, hint and name, sending typing and its keys.
law rule_input_markup:
  {draw(rule_field()) == rule_field_html() : Web.HTML<Ev>}

# LAW: the add-a-rule form: the field, "It should:" over a segmented of that name, the button at the end.
law rule_form_markup:
  {draw(K.rule_form_on(Ev, Look.light{}, rule_field(), "It should:", [Kit.choice(Ev, "Allow automatically", True{}, go{}), Kit.choice(Ev, "Ask first", False{}, more{})], K.ask_button(Ev, True{}, "Add Rule", go{})))
    == dv("outline__item", [rule_field_html(), node("div", [at("class", "field")], [Ui.field_label(Ev, "It should:"), Ui.segmented(Ev, [], "It should:", [Ui.choice(Ev, "Allow automatically", True{}, go{}), Ui.choice(Ev, "Ask first", False{}, more{})])]),
      dv("turn__actions", [Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_primary{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("Add Rule")])])]) : Web.HTML<Ev>}

# LAW: a rule's row: its title and command, then the edit and delete icon buttons with their names.
law rule_row_markup:
  {draw(K.rule_row_on(Ev, Look.light{}, 2, 4, "Run a command", "ls", "Edit", go{}, "Remove", more{}))
    == dv("outline__row", [dv("outline__item", [sp("item-title", "Run a command"), sp("detail mono", "ls")]), Ui.icon_button(Ev, [Ui.btn_sm{}, Ui.btn_ghost{}, Ui.btn_icon{}], "Edit", "pencil", go{}), Ui.icon_button(Ev, [Ui.btn_sm{}, Ui.btn_ghost{}, Ui.btn_icon{}], "Remove", "x", more{})]) : Web.HTML<Ev>}

# LAW: a rule being edited: one row, the field, then its buttons at its right.
law rule_edit_markup:
  {draw(K.rule_edit_on(Ev, Look.light{}, rule_field(), [K.ask_button(Ev, False{}, "Cancel", more{}), K.ask_button(Ev, True{}, "Save Rule", go{})]))
    == dv("outline__row", [rule_field_html(), dv("turn__actions", [Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_bordered{}], "", [at("type", "button"), Web.on{Web.click{more{}}}], [txt("Cancel")]), Ui.button_with(Ev, [Ui.btn_sm{}, Ui.btn_primary{}], "", [at("type", "button"), Web.on{Web.click{go{}}}], [txt("Save Rule")])])]) : Web.HTML<Ev>}

# LAW: a question that no longer waits (a closed card): the class `ask ask--closed` and the plain dot.
law ask_plain_dot:
  {draw(K.ask_with_on(Ev, Look.light{}, fs(), 6, False{}, "Run", [], [])) == node("div", [at("class", "ask ask--closed")], [dv("turn__row", [dv("turn__mark", [Ui.dot(Ev, [])]), dv("turn__main", [sp("ask__title", "Run"), dv("turn__actions", [])])])]) : Web.HTML<Ev>}

# LAW: a closed question's line: its label, set apart, then the sentence.
law closed_line_markup:
  {draw(K.closed_line_on(Ev, Look.light{}, "Expired", "Unii didn't do this.")) == dv("turn__line", [sp("item-title", "Expired"), sp("turn__note", "Unii didn't do this.")]) : Web.HTML<Ev>}

# LAW: a rule of several lines is edited in a textarea of that many rows.
law rule_text_markup:
  {draw(K.rule_text_on(Ev, Look.light{}, "rule-edit", "a\nb", "Edit", 2, typing{""}, go{}))
    == node("textarea", [at("class", "input input--sm"), at("id", "rule-edit"), at("rows", "2"), at("aria-label", "Edit"), Web.prop{"value", "a\nb"}, Web.on{Web.input{typing{""}}}, Web.on{Web.key_down{go{}}}], []) : Web.HTML<Ev>}


def h_of.ld(+n: View.Node<Ev>) -> U32:
  h_of(find(host(n), 7))

# LAW: a rule's field of three lines is taller than one of one line (it grows with its lines).
law rule_text_grows:
  {(h_of.ld(Kit.mark(Ev, 7, K.rule_text_on(Ev, Look.light{}, "e", "a\nb\nc", "Edit", 3, typing{""}, go{}))) > h_of.ld(Kit.mark(Ev, 7, K.rule_input_on(Ev, Look.light{}, "e", "a", "", "Edit", typing{""}, go{}))) : U32) == True{} : Bool}

# LAW: a switch: a button with role="switch" and aria-checked, its knob inside, sending its message.
law switch_markup:
  {(draw(K.switch_on(Ev, Look.light{}, 0, "Pause or resume Digest", True{}, go{})), draw(K.switch_on(Ev, Look.light{}, 0, "x", False{}, go{})))
    == (node("button", [at("class", "switch"), at("type", "button"), at("role", "switch"), at("aria-checked", "true"), at("aria-label", "Pause or resume Digest"), Web.on{Web.click{go{}}}], [node("span", [at("class", "switch__knob")], [])]),
        node("button", [at("class", "switch"), at("type", "button"), at("role", "switch"), at("aria-checked", "false"), at("aria-label", "x"), Web.on{Web.click{go{}}}], [node("span", [at("class", "switch__knob")], [])])) : Web.HTML<Ev> & Web.HTML<Ev>}

# LAW: the switch's look: a 32 by 18 pill, its knob at the end in the accent when on, at the start in
# border-strong when off; the knob 14 round.
law switch_look:
  {(LC.switch_w(), LC.switch_h(), (LC.switch_h() - 2 * LC.switch_pad() : U32)) == (32, 18, 14) : U32 & U32 & U32}

# LAW: a card's field: the label quiet (detail), the value kept as written (pre); the fields in a box
# that scrolls.
law card_field_markup:
  {(draw(K.card_field_on(Ev, Look.light{}, "Instructions", "line 1\n  line 2")), draw(K.says_pre_on(Ev, Look.light{}, "a\nb")))
    == (dv("card-field", [sp("detail", "Instructions"), node("p", [at("class", "pre")], [txt("line 1\n  line 2")])]), node("p", [at("class", "pre")], [txt("a\nb")])) : Web.HTML<Ev> & Web.HTML<Ev>}

# ---------- A Bot's picture ----------

def max_of(xs: List<&2, U32>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{+x, rest}:
      U32.max(x, max_of(rest))

def rows_ok(+shape: String) -> U32 & U32:
  (U32.from_nat(List.length(&2, U32, K.picture.rows(shape))), max_of(K.picture.rows(shape)))

# LAW: a triangle, a diamond and a hexagon are 20 rows one pixel tall, none wider than the 20 px
# picture; a circle and a square are one box (no rows).
law picture_rows:
  {(rows_ok("triangle"), rows_ok("diamond"), rows_ok("hexagon"), rows_ok("circle"), T.avatar_size())
    == ((20, 20), (20, 20), (20, 20), (0, 0), 20) : (U32 & U32) & (U32 & U32) & (U32 & U32) & (U32 & U32) & U32}

def bar.tagged(+tag: String) -> View.Node<Ev>:
  K.topbar_pic_tag_with_on(Ev, Look.light{}, 0, "Research", "circle", "accent", "Idle", tag, go{})

# LAW: a tag is <span class="tag">, tag_height tall; the top bar is as tall with a tag as without, and
# with no tag it is the top bar as it was.
law tag_markup_and_height:
  {(draw(K.tag_on(Ev, Look.light{}, "Opus 5.5")), h_of(find(host(Kit.mark(Ev, 7, K.tag_on(Ev, Look.light{}, "Opus 5.5"))), 7)), U32.is_eq(h_of(find(host(bar.tagged("Opus 5.5")), 1)), h_of(find(host(bar.tagged("")), 1))), draw(bar.tagged("")))
    == (sp("tag", "Opus 5.5"), 20, True{}, draw(K.topbar_pic_with_on(Ev, Look.light{}, 0, "Research", "circle", "accent", "Idle", go{}))) : Web.HTML<Ev> & U32 & Bool & Web.HTML<Ev>}

# syntax.js's Copy in a code block's head: after the name, a small plain button with the copy icon
# and its label, sending its message on a click.
law code_copy_in_the_head:
  {draw(K.code_block(Ev, 4, True{}, "Shell", [K.code_name(Ev, "Shell"), K.code_copy(Ev, go{})], code2(), None{}))
    == node("figure", [at("class", "code-block syntax")], [node("figcaption", [at("class", "code-block__head")], [sp("code-block__name", "Shell"),
        node("button", [at("type", "button"), at("class", "btn btn--plain btn--neutral btn--sm code-block__copy"), at("aria-label", "Copy the code"), Web.on{Web.click{go{}}}], [Ui.icon(Ev, "copy"), sp("btn__label", "Copy")])]),
      node("pre", [at("class", "code-block__pre"), at("tabindex", "0"), at("aria-label", "Code, Shell")], [node("code", [], [sp("code-block__line", "ls"), sp("code-block__line", " ")])])]) : Web.HTML<Ev>}
