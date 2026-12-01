# Laws of the hybrid components: one value, two drawers.
# 1. The web: HTML.bend's drawer on a KIT.bend component gives exactly UI.bend's markup, for each
#    component law of WEB_LAWS.bend (same arguments) and for other modifiers.
# 2. The native side's measures: KIT.bend's components laid out by LAYOUT.bend are as big as ui.css
#    says, in tokens. The pen is Bend-UI's body (13 px); a label's width is what FACE.bend measures.
# 3. The looks: LOOK.bend's colors are the ones ui.css composes, from the tokens.
import Base
import ./Web.bend as Web
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./FACE.bend as Face
import ./TEXT.bend as Text
import ./VIEW.bend as View
import ./IMAP.bend as IMap
import ./LAYOUT.bend as Layout
import ./UI.bend as Ui
import ./LOOK.bend as Look
import ./KIT.bend as Kit
import ./HTML.bend as Html

# A page's messages, for the laws (WEB_LAWS.bend's).
type Ev is Data:
  go{}
  typing{value: String}
  set{value: String}

# ---------- 1. The web drawer gives UI.bend's markup ----------

law button_is_its_markup:
  {Html.draw(Ev, Kit.button(Ev, [Ui.btn_filled{}], "Save", go{})) == Ui.button(Ev, [Ui.btn_filled{}], "Save", go{}) : Web.HTML<Ev>}

law button_tinted_danger_lg:
  {Html.draw(Ev, Kit.button(Ev, [Ui.btn_tinted{}, Ui.btn_danger{}, Ui.btn_lg{}], "Delete", go{})) == Ui.button(Ev, [Ui.btn_tinted{}, Ui.btn_danger{}, Ui.btn_lg{}], "Delete", go{}) : Web.HTML<Ev>}

law button_modifiers_keep_their_order:
  {Html.draw(Ev, Kit.button(Ev, [Ui.btn_bordered{}, Ui.btn_neutral{}], "Cancel", go{})) == Ui.button(Ev, [Ui.btn_bordered{}, Ui.btn_neutral{}], "Cancel", go{}) : Web.HTML<Ev>}

law button_plain_neutral_sm_wide:
  {Html.draw(Ev, Kit.button(Ev, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}, Ui.btn_wide{}], "More", go{})) == Ui.button(Ev, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}, Ui.btn_wide{}], "More", go{}) : Web.HTML<Ev>}

law own_classes_come_last:
  {Html.draw(Ev, Kit.button_with(Ev, [Ui.btn_ghost{}, Ui.btn_toggle{}], "mine", [], [])) == Ui.button_with(Ev, [Ui.btn_ghost{}, Ui.btn_toggle{}], "mine", [], []) : Web.HTML<Ev>}

law own_classes_and_attributes:
  {Html.draw(Ev, Kit.button_with(Ev, [Ui.btn_link{}], "mine other", [Web.attr{"aria-current", "page"}, Web.on{Web.click{go{}}}], [View.text{"Docs"}])) == Ui.button_with(Ev, [Ui.btn_link{}], "mine other", [Web.attr{"aria-current", "page"}, Web.on{Web.click{go{}}}], [Web.text{"Docs"}]) : Web.HTML<Ev>}

law toggle_is_its_markup:
  {Html.draw(Ev, Kit.toggle(Ev, [Ui.btn_toggle{}, Ui.btn_bordered{}], "x", "Bold", True{}, go{})) == Ui.toggle(Ev, [Ui.btn_toggle{}, Ui.btn_bordered{}], "x", "Bold", True{}, go{}) : Web.HTML<Ev>}

law icon_is_its_markup:
  {Html.draw(Ev, Kit.icon(Ev, "plus")) == Ui.icon(Ev, "plus") : Web.HTML<Ev>}

law icon_with_is_its_markup:
  {Html.draw(Ev, Kit.icon_with(Ev, [Ui.icon_lg{}], "spin", [Web.attr{"aria-hidden", "true"}], "loader")) == Ui.icon_with(Ev, [Ui.icon_lg{}], "spin", [Web.attr{"aria-hidden", "true"}], "loader") : Web.HTML<Ev>}

law icon_button_has_a_name:
  {Html.draw(Ev, Kit.icon_button(Ev, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}, Ui.btn_icon{}], "Add", "plus", go{})) == Ui.icon_button(Ev, [Ui.btn_plain{}, Ui.btn_neutral{}, Ui.btn_sm{}, Ui.btn_icon{}], "Add", "plus", go{}) : Web.HTML<Ev>}

law icon_button_xl_round:
  {Html.draw(Ev, Kit.icon_button(Ev, [Ui.btn_filled{}, Ui.btn_xl{}, Ui.btn_icon{}, Ui.btn_round{}], "Send", "arrow-up", go{})) == Ui.icon_button(Ev, [Ui.btn_filled{}, Ui.btn_xl{}, Ui.btn_icon{}, Ui.btn_round{}], "Send", "arrow-up", go{}) : Web.HTML<Ev>}

law segmented_is_its_markup:
  {Html.draw(Ev, Kit.segmented_with(Ev, [], "", [], [Kit.choice(Ev, "One", True{}, go{}), Kit.choice(Ev, "Two", False{}, go{})])) == Ui.segmented_with(Ev, [], "", [], [Ui.choice(Ev, "One", True{}, go{}), Ui.choice(Ev, "Two", False{}, go{})]) : Web.HTML<Ev>}

law segmented_icons_is_its_markup:
  {Html.draw(Ev, Kit.segmented_with(Ev, [Ui.seg_icons{}], "tight", [Web.attr{"id", "views"}], [Kit.choice_with(Ev, True{}, [Web.attr{"aria-label", "List"}], [Kit.icon(Ev, "list")]), Kit.mark(Ev, 3, Kit.choice_with(Ev, False{}, [Web.attr{"aria-label", "Grid"}], [Kit.icon(Ev, "grid")]))])) == Ui.segmented_with(Ev, [Ui.seg_icons{}], "tight", [Web.attr{"id", "views"}], [Ui.choice_with(Ev, True{}, [Web.attr{"aria-label", "List"}], [Ui.icon(Ev, "list")]), Ui.choice_with(Ev, False{}, [Web.attr{"aria-label", "Grid"}], [Ui.icon(Ev, "grid")])]) : Web.HTML<Ev>}

law segmented_group_is_named:
  {Html.draw(Ev, Kit.segmented(Ev, [Ui.seg_slide{}], "Range", [])) == Ui.segmented(Ev, [Ui.seg_slide{}], "Range", []) : Web.HTML<Ev>}

law segmented_extend_group:
  {Html.draw(Ev, Kit.segmented(Ev, [Ui.seg_extend{}, Ui.seg_slide{}], "View", [Kit.choice(Ev, "Day", False{}, go{})])) == Ui.segmented(Ev, [Ui.seg_extend{}, Ui.seg_slide{}], "View", [Ui.choice(Ev, "Day", False{}, go{})]) : Web.HTML<Ev>}

law menu_starts_closed:
  {Html.draw(Ev, Kit.menu(Ev, [], [])) == Ui.menu(Ev, [], []) : Web.HTML<Ev>}

law menu_end_up_with_items:
  {Html.draw(Ev, Kit.menu(Ev, [Ui.menu_end{}, Ui.menu_up{}], [Kit.menu_item(Ev, "plus", "Add", go{}), Kit.separator(Ev), Kit.menu_item(Ev, "trash", "Delete", go{})])) == Ui.menu(Ev, [Ui.menu_end{}, Ui.menu_up{}], [Ui.menu_item(Ev, "plus", "Add", go{}), Ui.separator(Ev), Ui.menu_item(Ev, "trash", "Delete", go{})]) : Web.HTML<Ev>}

law trigger_says_it_has_a_menu:
  {Html.draw(Ev, Kit.trigger_with(Ev, [Ui.btn_ghost{}], "", [], [])) == Ui.trigger_with(Ev, [Ui.btn_ghost{}], "", [], []) : Web.HTML<Ev>}

law trigger_bordered_sm:
  {Html.draw(Ev, Kit.trigger_with(Ev, [Ui.btn_bordered{}, Ui.btn_sm{}], "x", [Web.attr{"aria-label", "Sort"}], [View.text{"Sort"}, Kit.icon_with(Ev, [Ui.icon_sm{}], "", [], "chevron-down")])) == Ui.trigger_with(Ev, [Ui.btn_bordered{}, Ui.btn_sm{}], "x", [Web.attr{"aria-label", "Sort"}], [Web.text{"Sort"}, Ui.icon_with(Ev, [Ui.icon_sm{}], "", [], "chevron-down")]) : Web.HTML<Ev>}

law dropdown_is_button_then_menu:
  {Html.draw(Ev, Kit.dropdown(Ev, View.text{"a"}, View.text{"b"})) == Ui.dropdown(Ev, Web.text{"a"}, Web.text{"b"}) : Web.HTML<Ev>}

# An open dropdown (natively) is the same markup: its mark and its layer draw nothing on the web.
law dropdown_open_is_the_same_markup:
  {Html.draw(Ev, Kit.dropdown_open(Ev, Kit.mark(Ev, 4, Kit.trigger_with(Ev, [], "", [], [View.text{"Sort"}])), Kit.menu(Ev, [Ui.menu_wide{}], [Kit.menu_radio(Ev, "heading-1", "Title", True{}, go{})]))) == Ui.dropdown(Ev, Ui.trigger_with(Ev, [], "", [], [Web.text{"Sort"}]), Ui.menu(Ev, [Ui.menu_wide{}], [Ui.menu_radio(Ev, "heading-1", "Title", True{}, go{})])) : Web.HTML<Ev>}

law menu_item_is_its_markup:
  {Html.draw(Ev, Kit.menu_item(Ev, "plus", "Add node below", go{})) == Ui.menu_item(Ev, "plus", "Add node below", go{}) : Web.HTML<Ev>}

law menu_item_other:
  {Html.draw(Ev, Kit.menu_item(Ev, "trash", "Delete", set{"x"})) == Ui.menu_item(Ev, "trash", "Delete", set{"x"}) : Web.HTML<Ev>}

law menu_radio_is_its_markup:
  {Html.draw(Ev, Kit.menu_radio(Ev, "heading-1", "Title", False{}, go{})) == Ui.menu_radio(Ev, "heading-1", "Title", False{}, go{}) : Web.HTML<Ev>}

law menu_radio_checked:
  {Html.draw(Ev, Kit.menu_radio(Ev, "text", "Body", True{}, go{})) == Ui.menu_radio(Ev, "text", "Body", True{}, go{}) : Web.HTML<Ev>}

law separator_is_its_markup:
  {Html.draw(Ev, Kit.separator(Ev)) == Ui.separator(Ev) : Web.HTML<Ev>}

law separator_in_a_panel_body:
  {Html.draw(Ev, Kit.panel_body_with(Ev, "", [], [View.text{"a"}, Kit.separator(Ev), View.text{"b"}])) == Ui.panel_body_with(Ev, "", [], [Web.text{"a"}, Ui.separator(Ev), Web.text{"b"}]) : Web.HTML<Ev>}

law field_ties_label_to_control:
  {Html.draw(Ev, Kit.field(Ev, "name", "Name", Kit.input_with(Ev, [], "", [Web.attr{"id", "name"}]))) == Ui.field(Ev, "name", "Name", Ui.input_with(Ev, [], "", [Web.attr{"id", "name"}])) : Web.HTML<Ev>}

law field_with_text_input:
  {Html.draw(Ev, Kit.field_with(Ev, "wide", [Web.attr{"for", "q"}], [Kit.field_label(Ev, "Query"), Kit.text_input(Ev, [Ui.input_lg{}], "q", "bend", typing{""}, set{""})])) == Ui.field_with(Ev, "wide", [Web.attr{"for", "q"}], [Ui.field_label(Ev, "Query"), Ui.text_input(Ev, [Ui.input_lg{}], "q", "bend", typing{""}, set{""})]) : Web.HTML<Ev>}

law number_input_listens:
  {Html.draw(Ev, Kit.number_input(Ev, [Ui.input_sm{}], "x", "1.00", "0.1", typing{""}, set{""})) == Ui.number_input(Ev, [Ui.input_sm{}], "x", "1.00", "0.1", typing{""}, set{""}) : Web.HTML<Ev>}

law text_input_mono_xl:
  {Html.draw(Ev, Kit.text_input(Ev, [Ui.input_mono{}, Ui.input_xl{}], "cmd", "", typing{""}, set{""})) == Ui.text_input(Ev, [Ui.input_mono{}, Ui.input_xl{}], "cmd", "", typing{""}, set{""}) : Web.HTML<Ev>}

law panel_is_its_markup:
  {Html.draw(Ev, Kit.panel(Ev, [View.text{"Header"}], [View.text{"Body"}])) == Ui.panel(Ev, [Web.text{"Header"}], [Web.text{"Body"}]) : Web.HTML<Ev>}

law panel_as_section:
  {Html.draw(Ev, Kit.panel_as(Ev, "section", "wide", [Web.attr{"aria-label", "Laws"}], [Kit.panel_header(Ev, [Kit.says(Ev, "h2", "group-title", "Laws"), Kit.dot(Ev, [Ui.dot_success{}])]), Kit.panel_body_with(Ev, "dense", [], [Kit.says(Ev, "p", "detail", "All hold")])])) == Ui.panel_as(Ev, "section", "wide", [Web.attr{"aria-label", "Laws"}], [Ui.panel_header(Ev, [Ui.says(Ev, "h2", "group-title", "Laws"), Ui.dot(Ev, [Ui.dot_success{}])]), Ui.panel_body_with(Ev, "dense", [], [Ui.says(Ev, "p", "detail", "All hold")])]) : Web.HTML<Ev>}

law disclosure_is_its_markup:
  {Html.draw(Ev, Kit.disclosure(Ev, "Laws", [])) == Ui.disclosure(Ev, "Laws", []) : Web.HTML<Ev>}

# A closed disclosure's content is hidden natively and still in place on the web.
law disclosure_closed_keeps_its_content:
  {Html.draw(Ev, Kit.disclosure(Ev, "Laws", [Kit.says(Ev, "p", "detail", "Five"), View.text{"more"}])) == Ui.disclosure(Ev, "Laws", [Ui.says(Ev, "p", "detail", "Five"), Web.text{"more"}]) : Web.HTML<Ev>}

law disclosure_with_open:
  {Html.draw(Ev, Kit.disclosure_with(Ev, "x", [Web.attr{"open", ""}], [Web.attr{"aria-hidden", "true"}], [Kit.disclosure_title(Ev, "Laws"), Kit.box(Ev, "span", "meta", [], [View.text{"5"}])], [View.text{"body"}])) == Ui.disclosure_with(Ev, "x", [Web.attr{"open", ""}], [Web.attr{"aria-hidden", "true"}], [Ui.disclosure_title(Ev, "Laws"), Ui.box(Ev, "span", "meta", [], [Web.text{"5"}])], [Web.text{"body"}]) : Web.HTML<Ev>}

law dot_is_its_markup:
  {Html.draw(Ev, Kit.dot(Ev, [Ui.dot_success{}])) == Ui.dot(Ev, [Ui.dot_success{}]) : Web.HTML<Ev>}

law dot_with_busy_danger:
  {Html.draw(Ev, Kit.dot_with(Ev, [Ui.dot_busy{}, Ui.dot_danger{}], [Web.attr{"title", "Failed"}])) == Ui.dot_with(Ev, [Ui.dot_busy{}, Ui.dot_danger{}], [Web.attr{"title", "Failed"}]) : Web.HTML<Ev>}

law says_is_its_markup:
  {Html.draw(Ev, Kit.says(Ev, "h1", "section-title", "Components")) == Ui.says(Ev, "h1", "section-title", "Components") : Web.HTML<Ev>}

law agent_is_its_slot:
  {Html.draw(Ev, Kit.agent(Ev, Ui.fairy{}, Ui.agent_lg{}, "idle", "happy", "Fairy")) == Ui.agent(Ev, Ui.fairy{}, Ui.agent_lg{}, "idle", "happy", "Fairy") : Web.HTML<Ev>}

# ---------- 2. Measures on the native side ----------

def no_part(+s: U32, +k: U32) -> View.Node<Ev>:
  View.text{""}

# The law fonts (FACE.bend's law_fonts): asked for once per measure, each call costs the checker time.
def F() -> Face.Fonts:
  Face.law_fonts()

def env() -> Layout.Env:
  Layout.env0(F(), 600, 400)

def lay(+n: View.Node<Ev>) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, Layout.layout(~U32, ~Ev, ~no_part, 0, n, View.pen0(), env(), Layout.cache0(Ev)))

def wh(+n: View.Node<Ev>) -> U32 & U32:
  +l = lay(n)
  (Layout.laid.w(Ev, l), Layout.laid.h(Ev, l))

def rect.of(+m: Maybe<&2, Layout.Abs<Ev>>) -> U32 & (U32 & (U32 & U32)):
  match m:
    case Some{Layout.Abs{x, y, w, h, what}}:
      (x, (y, (w, h)))
    case None{}:
      (0, (0, (0, 0)))

# Where the node with native id `id` is in a tree laid out: x, y, w, h.
def at(+n: View.Node<Ev>, +id: U32) -> U32 & (U32 & (U32 & U32)):
  rect.of(Layout.find(Ev, lay(n), id))

# A fixed box, to measure what holds it.
def fixed(+w: U32, +h: U32) -> View.Node<Ev>:
  View.el{"i", [], View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [], [], []), []}

def label_w(+px: U32, +s: String) -> U32:
  Text.px_up(Face.width64(F(), Face.medium(), px, s))

# LAW: a button is btn_height high and as wide as its label plus btn_padding_x and the border on each side.
law button_is_label_plus_padding_and_border:
  {wh(Kit.button(Ev, [], "Save", go{})) == ((label_w(T.text_md(), "Save") + 2 * (T.btn_padding_x() + T.border_width()) : U32), T.btn_height()) : U32 & U32}

law button_sm_measures:
  {wh(Kit.button(Ev, [Ui.btn_sm{}], "Save", go{})) == ((label_w(T.text_sm(), "Save") + 2 * (T.btn_padding_x_sm() + T.border_width()) : U32), T.control_sm()) : U32 & U32}

law button_lg_measures:
  {wh(Kit.button(Ev, [Ui.btn_lg{}], "Save", go{})) == ((label_w(T.text_md(), "Save") + 2 * (T.btn_padding_x_lg() + T.border_width()) : U32), T.control_lg()) : U32 & U32}

law button_xl_measures:
  {wh(Kit.button(Ev, [Ui.btn_xl{}], "Save", go{})) == ((label_w(T.text_lg(), "Save") + 2 * (T.btn_padding_x_xl() + T.border_width()) : U32), T.control_xl()) : U32 & U32}

law button_wide_measures:
  {wh(Kit.button(Ev, [Ui.btn_wide{}], "Save", go{})) == ((label_w(T.text_md(), "Save") + 2 * (T.btn_wide_padding_x() + T.border_width()) : U32), T.btn_height()) : U32 & U32}

# LAW: an icon button is square, a control of its size; its icon sits in the middle.
law icon_button_is_square:
  {(wh(Kit.icon_button(Ev, [Ui.btn_icon{}], "Add", "plus", go{})), wh(Kit.icon_button(Ev, [Ui.btn_sm{}, Ui.btn_icon{}], "Add", "plus", go{})), wh(Kit.icon_button(Ev, [Ui.btn_xl{}, Ui.btn_icon{}], "Add", "plus", go{}))) == ((T.control_md(), T.control_md()), ((T.control_sm(), T.control_sm()), (T.control_xl(), T.control_xl()))) : (U32 & U32) & ((U32 & U32) & (U32 & U32))}

# LAW: an input is control_md high (control_sm with --sm).
law input_is_a_control_high:
  {(Pair.snd(U32, U32, wh(Kit.text_input(Ev, [], "q", "Bend", go{}, go{}))), Pair.snd(U32, U32, wh(Kit.text_input(Ev, [Ui.input_sm{}], "q", "Bend", go{}, go{})))) == (T.control_md(), T.control_sm()) : U32 & U32}

# LAW: a field stacks its label (text_sm lines) and its control field_gap apart, the control as wide
# as the field.
law field_stacks_label_and_control:
  {at(Kit.field(Ev, "q", "Query", Kit.text_input(Ev, [], "q", "Bend", go{}, go{})), Kit.id_of("q")) == (0, ((Face.line_px(T.text_sm(), 140) + T.field_gap() : U32), (Layout.laid.w(Ev, lay(Kit.field(Ev, "q", "Query", Kit.text_input(Ev, [], "q", "Bend", go{}, go{})))), T.control_md()))) : U32 & (U32 & (U32 & U32))}

# LAW: a panel's header holds its content space_2 by space_4 in (and the border), its body
# panel_padding in, under the header's bottom border.
law panel_header_padding:
  {at(Kit.panel(Ev, [Kit.mark(Ev, 2, fixed(40, 10))], [Kit.mark(Ev, 3, fixed(40, 20))]), 2) == ((T.border_width() + T.space_4() : U32), ((T.border_width() + T.space_2() : U32), (40, 10))) : U32 & (U32 & (U32 & U32))}

law panel_body_padding:
  {at(Kit.panel(Ev, [Kit.mark(Ev, 2, fixed(40, 10))], [Kit.mark(Ev, 3, fixed(40, 20))]), 3) == ((T.border_width() + T.panel_padding() : U32), ((T.border_width() + T.space_2() + 10 + T.space_2() + T.border_width() + T.panel_padding() : U32), (40, 20))) : U32 & (U32 & (U32 & U32))}

# LAW: a segmented item is segmented_item high, segmented_padding and the border in, and the group is
# control_md high.
law segmented_item_and_padding:
  {(at(Kit.segmented(Ev, [], "Range", [Kit.mark(Ev, 5, Kit.choice(Ev, "Day", True{}, go{}))]), 5), Pair.snd(U32, U32, wh(Kit.segmented(Ev, [], "Range", [Kit.choice(Ev, "Day", True{}, go{})])))) == (((T.segmented_padding() + T.border_width() : U32), ((T.segmented_padding() + T.border_width() : U32), ((label_w(T.text_md(), "Day") + 2 * T.space_3() : U32), T.segmented_item()))), T.control_md()) : (U32 & (U32 & (U32 & U32))) & U32}

# LAW: a menu item is control_md high.
law menu_item_is_a_control_high:
  {Pair.snd(U32, U32, wh(Kit.menu_item(Ev, "plus", "Add", go{}))) == T.control_md() : U32}

# LAW: a dot is dot_size square.
law dot_is_dot_size:
  {wh(Kit.dot(Ev, [Ui.dot_success{}])) == (T.dot_size(), T.dot_size()) : U32 & U32}

# LAW: a separator is one border wide high and as wide as its parent.
law separator_is_a_hairline_across:
  {at(View.el{"div", [], View.look([View.width{View.fix{100}}], [], [], []), [fixed(100, 5), Kit.mark(Ev, 9, Kit.separator(Ev))]}, 9) == (0, (5, (100, T.border_width()))) : U32 & (U32 & (U32 & U32))}

# ---------- 3. Looks: the colors ui.css composes ----------

def hex(+s: String) -> U32:
  Paint.hex(s)

def light() -> Look.Theme:
  Look.light{}

def skin.of(+lk: View.Look) -> View.Skin:
  match lk:
    case View.Look.of{l, s, i, st}:
      s

def ink.of(+lk: View.Look) -> View.Ink:
  match lk:
    case View.Look.of{l, s, i, st}:
      i

def hover.of(+lk: View.Look) -> View.Over:
  match lk:
    case View.Look.of{l, s, i, View.States{h, p, f, d}}:
      h

def focus.of(+lk: View.Look) -> View.Over:
  match lk:
    case View.Look.of{l, s, i, View.States{h, p, f, d}}:
      f

def disabled.of(+lk: View.Look) -> View.Over:
  match lk:
    case View.Look.of{l, s, i, View.States{h, p, f, d}}:
      d

def over.skin(+o: View.Over) -> List<&2, View.SkinSet>:
  match o:
    case View.Over{s, i}:
      s

def over.ink(+o: View.Over) -> List<&2, View.InkSet>:
  match o:
    case View.Over{s, i}:
      i

# What a box shows: its background, its border and its text color.
def shown(+s: View.Skin, +i: View.Ink) -> View.Color & (View.Border & View.Inh<U32>):
  match s i:
    case View.Skin{bg, bd, r, op, rg, cl, sh} View.Ink{f, z, c, l, w, a}:
      (bg, (bd, c))

def rest(+lk: View.Look) -> View.Color & (View.Border & View.Inh<U32>):
  shown(skin.of(lk), ink.of(lk))

def hovered(+lk: View.Look) -> View.Color & (View.Border & View.Inh<U32>):
  shown(View.skin.all(over.skin(hover.of(lk)), skin.of(lk)), View.ink.all(over.ink(hover.of(lk)), ink.of(lk)))

def border(+w: U32, +c: U32) -> View.Border:
  View.Border{w, c, View.all_sides()}

def none() -> View.Border:
  View.Border{0, 0, View.all_sides()}

# LAW: a filled accent button is the accent with accent-fg text, in an accent border.
law filled_is_the_accent:
  {rest(Look.btn(light(), [Ui.btn_filled{}])) == (View.rgb{hex(T.color_accent())}, (border(T.border_width(), hex(T.color_accent())), View.own{hex(T.color_accent_fg())})) : View.Color & (View.Border & View.Inh<U32>)}

# LAW: --neutral turns the tone to the text color, with the surface as its foreground.
law filled_neutral_is_the_text:
  {rest(Look.btn(light(), [Ui.btn_filled{}, Ui.btn_neutral{}])) == (View.rgb{hex(T.color_text())}, (border(T.border_width(), hex(T.color_text())), View.own{hex(T.color_surface())})) : View.Color & (View.Border & View.Inh<U32>)}

# LAW: --danger is the danger tone with accent-fg text.
law filled_danger_is_danger:
  {rest(Look.btn(light(), [Ui.btn_danger{}, Ui.btn_filled{}])) == (View.rgb{hex(T.color_danger())}, (border(T.border_width(), hex(T.color_danger())), View.own{hex(T.color_accent_fg())})) : View.Color & (View.Border & View.Inh<U32>)}

# LAW: --tinted is the soft tone with words in the tone, and no border drawn.
law tinted_is_the_soft_tone:
  {(rest(Look.btn(light(), [Ui.btn_tinted{}])), rest(Look.btn(light(), [Ui.btn_tinted{}, Ui.btn_danger{}]))) == ((View.rgb{hex(T.color_accent_soft())}, (none(), View.own{hex(T.color_accent_text())})), (View.rgb{hex(T.color_danger_soft())}, (none(), View.own{hex(T.color_danger_text())}))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

# LAW: --plain is clear with words in the tone, and the soft tone on hover.
law plain_is_clear_then_soft:
  {(rest(Look.btn(light(), [Ui.btn_plain{}])), hovered(Look.btn(light(), [Ui.btn_plain{}]))) == ((View.clear{}, (none(), View.own{hex(T.color_accent_text())})), (View.rgb{hex(T.color_accent_soft())}, (none(), View.own{hex(T.color_accent_text())}))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

# LAW: --ghost (and --plain with --neutral) is clear in text-2, surface-2 and the text color on hover.
law ghost_is_text_2_then_surface_2:
  {(rest(Look.btn(light(), [Ui.btn_ghost{}])), hovered(Look.btn(light(), [Ui.btn_plain{}, Ui.btn_neutral{}]))) == ((View.clear{}, (none(), View.own{hex(T.color_text_2())})), (View.rgb{hex(T.color_surface_2())}, (none(), View.own{hex(T.color_text())}))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

# LAW: the plain .btn and --bordered sit on the surface in border-strong, surface-2 on hover.
law plain_btn_is_the_surface:
  {(rest(Look.btn(light(), [])), hovered(Look.btn(light(), [Ui.btn_bordered{}, Ui.btn_neutral{}]))) == ((View.rgb{hex(T.color_surface())}, (border(T.border_width(), hex(T.color_border_strong())), View.own{hex(T.color_text())})), (View.rgb{hex(T.color_surface_2())}, (border(T.border_width(), hex(T.color_border_strong())), View.own{hex(T.color_text())}))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

# LAW: a pressed toggle is the soft tone in a border of the tone, with words in the tone.
law pressed_toggle_is_tinted_with_its_border:
  {rest(Look.btn_as(light(), [Ui.btn_toggle{}], True{}, False{})) == (View.rgb{hex(T.color_accent_soft())}, (border(T.border_width(), hex(T.color_accent())), View.own{hex(T.color_accent_text())})) : View.Color & (View.Border & View.Inh<U32>)}

# LAW: brightness is whole numbers from the token: "1.08" is 108 hundredths, and the accent #3b5bdb
# brightens to #4062ed (59, 91, 219 times 1.08, rounded: 64, 98, 237); white stays white.
law brightness_from_the_token:
  {(Look.hundredths(T.btn_hover_brightness()), (Look.bright(hex(T.color_accent())), Look.bright(16777215))) == (108, (4219629, 16777215)) : U32 & (U32 & U32)}

# LAW: a filled button's hover brightens its background, border and text by the token.
law filled_hover_brightens:
  {hovered(Look.btn(light(), [Ui.btn_filled{}])) == (View.rgb{Look.bright(hex(T.color_accent()))}, (border(T.border_width(), Look.bright(hex(T.color_accent()))), View.own{Look.bright(hex(T.color_accent_fg()))})) : View.Color & (View.Border & View.Inh<U32>)}

# LAW: disabled is the box's alpha at disabled_opacity: 50 percent of 255 is 128.
law disabled_halves_the_alpha:
  {(over.skin(disabled.of(Look.btn(light(), []))), over.skin(disabled.of(Look.input(light(), [], False{})))) == ([View.opacity{128}], [View.opacity{((255 * T.disabled_opacity() + 50) / 100 : U32)}]) : List<&2, View.SkinSet> & List<&2, View.SkinSet>}

# LAW: a focused button has the accent outline focus_width wide, focus_offset off; a focused input
# an accent border and the accent-soft halo.
law focus_outline_and_halo:
  {(over.skin(focus.of(Look.btn(light(), [Ui.btn_filled{}]))), over.skin(focus.of(Look.input(light(), [], False{})))) == ([View.ring{T.focus_width(), hex(T.color_accent()), T.focus_offset()}], [View.border_col{hex(T.color_accent())}, View.ring{T.focus_halo(), hex(T.color_accent_soft()), 0}]) : List<&2, View.SkinSet> & List<&2, View.SkinSet>}

# ---------- 4. Block-level boxes take their parent's width ----------

# A column of `w` pixels, as the browser's block flow gives its children (a page's own <div>).
def host(+w: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [], View.look([View.width{View.fix{w}}], [], [], []), [n]}

def field_q() -> View.Node<Ev>:
  Kit.field(Ev, "q", "Query", Kit.text_input(Ev, [], "q", "Bend", go{}, go{}))

# LAW: a field (a label made flex) is as wide as its column, and its input as wide as the field, under
# its label (text_sm lines) and field_gap.
law field_input_is_as_wide_as_the_field:
  {(at(host(300, Kit.mark(Ev, 6, field_q())), 6), at(host(300, field_q()), Kit.id_of("q"))) == ((0, (0, (300, (Face.line_px(T.text_sm(), 140) + T.field_gap() + T.control_md() : U32)))), (0, ((Face.line_px(T.text_sm(), 140) + T.field_gap() : U32), (300, T.control_md())))) : (U32 & (U32 & (U32 & U32))) & (U32 & (U32 & (U32 & U32)))}

# LAW: a disclosure's summary is as wide as the disclosure (here its column), space_2 of padding round
# its title (text_lg lines at leading_tight); `Kit.mark` puts the mark on the summary.
law disclosure_summary_is_as_wide_as_the_disclosure:
  {at(host(300, Kit.mark(Ev, 5, Kit.disclosure(Ev, "Laws", [Kit.says(Ev, "p", "detail", "Five")]))), 5) == (0, (0, (300, (2 * T.space_2() + Face.line_px(T.text_lg(), 125) : U32)))) : U32 & (U32 & (U32 & U32))}

# LAW: a panel body's separator is the body's content width (its column less panel_padding each side).
law panel_body_separator_is_the_content_width:
  {at(host(300, Kit.panel_body_with(Ev, "", [], [View.text{"A"}, Kit.mark(Ev, 9, Kit.separator(Ev)), View.text{"B"}])), 9) == (T.panel_padding(), ((T.panel_padding() + Face.line_px(T.text_md(), 140) : U32), ((300 - 2 * T.panel_padding() : U32), T.border_width()))) : U32 & (U32 & (U32 & U32))}

# LAW: a text role on a block tag (h1) takes the column's width; on an inline tag (span) it hugs its text.
law text_roles_are_block_by_their_tag:
  {(at(host(300, Kit.mark(Ev, 4, Kit.says(Ev, "h1", "section-title", "Components"))), 4), at(host(300, Kit.mark(Ev, 4, Kit.says(Ev, "span", "item-title", "Origin"))), 4)) == ((0, (0, (300, Face.line_px(T.role_section(), 125)))), (0, (0, (label_w(T.role_item(), "Origin"), Face.line_px(T.role_item(), 140))))) : (U32 & (U32 & (U32 & U32))) & (U32 & (U32 & (U32 & U32)))}

# LAW: a panel on a div is block-level (as wide as its column); on a span it hugs its text and border.
law panel_is_block_on_a_block_tag:
  {(at(host(300, Kit.mark(Ev, 2, Kit.panel_as(Ev, "div", "", [], [View.text{"A"}]))), 2), at(host(300, Kit.mark(Ev, 2, Kit.panel_as(Ev, "span", "", [], [View.text{"A"}]))), 2)) == ((0, (0, (300, (Face.line_px(T.text_md(), 140) + 2 * T.border_width() : U32)))), (0, (0, ((Text.px_up(Face.width64(F(), Face.regular(), T.text_md(), "A")) + 2 * T.border_width() : U32), (Face.line_px(T.text_md(), 140) + 2 * T.border_width() : U32))))) : (U32 & (U32 & (U32 & U32))) & (U32 & (U32 & (U32 & U32)))}

# ---------- 5. Item 2: the trigger's trailing small icon is text-3 ----------

def look.of(+n: View.Node<Ev>) -> View.Look:
  match n:
    case View.el{t, a, lk, k}:
      lk
    case View.icon{a, lk, i}:
      lk
    case View.field{t, a, lk, i, v, h, l}:
      lk
    case View.mark{i, k}:
      look.of(k)
    case View.layer{z, a, k}:
      look.of(k)
    case _:
      View.look0()

def nth(+i: Nat, +ns: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  match i ns:
    case 0n Con{n, r}:
      n
    case 1n+j Con{n, r}:
      nth(j, r)
    case _ _:
      View.text{""}

def kids.of(+n: View.Node<Ev>) -> List<&2, View.Node<Ev>>:
  match n:
    case View.el{t, a, lk, k}:
      k
    case View.mark{i, k}:
      kids.of(k)
    case _:
      Nil{}

# The k-th child of the node, read through marks.
def kid(+n: View.Node<Ev>, +k: Nat) -> View.Node<Ev>:
  nth(k, kids.of(n))

def ink.color(+lk: View.Look) -> View.Inh<U32>:
  match lk:
    case View.Look.of{l, s, View.Ink{f, z, c, ln, w, a}, st}:
      c

def sort_menu() -> View.Node<Ev>:
  Kit.menu(Ev, [], [Kit.menu_item(Ev, "plus", "Add", go{})])

# LAW: in a dropdown, the trigger's last element when it is a small icon is text-3 (the text before it
# does not count, as CSS's :last-child skips text); an icon that is not small, or not last, keeps the
# button's color.
law trigger_trailing_icon_is_text_3:
  {(ink.color(look.of(kid(kid(Kit.dropdown(Ev, Kit.trigger_with(Ev, [Ui.btn_bordered{}], "", [], [View.text{"Sort"}, Kit.icon_with(Ev, [Ui.icon_sm{}], "", [], "chevron-down")]), sort_menu()), 0n), 1n))), (ink.color(look.of(kid(kid(Kit.dropdown(Ev, Kit.mark(Ev, 3, Kit.trigger_with(Ev, [], "", [], [Kit.icon_with(Ev, [Ui.icon_sm{}], "", [], "filter"), View.text{"Sort"}])), sort_menu()), 0n), 0n))), ink.color(look.of(kid(kid(Kit.dropdown(Ev, Kit.trigger_with(Ev, [], "", [], [View.text{"Sort"}, Kit.icon(Ev, "chevron-down")]), sort_menu()), 0n), 1n))))) == (View.own{hex(T.color_text_3())}, (View.own{hex(T.color_text_3())}, View.inherit{})) : View.Inh<U32> & (View.Inh<U32> & View.Inh<U32>)}

law dropdown_with_icon_trigger_is_its_markup:
  {Html.draw(Ev, Kit.dropdown(Ev, Kit.trigger_with(Ev, [Ui.btn_bordered{}], "", [], [View.text{"Sort"}, Kit.icon_with(Ev, [Ui.icon_sm{}], "", [], "chevron-down")]), sort_menu())) == Ui.dropdown(Ev, Ui.trigger_with(Ev, [Ui.btn_bordered{}], "", [], [Web.text{"Sort"}, Ui.icon_with(Ev, [Ui.icon_sm{}], "", [], "chevron-down")]), Ui.menu(Ev, [], [Ui.menu_item(Ev, "plus", "Add", go{})])) : Web.HTML<Ev>}

# ---------- 6. Item 3: number_input, another instance ----------

law number_input_lg_mono:
  {Html.draw(Ev, Kit.number_input(Ev, [Ui.input_lg{}, Ui.input_mono{}], "count", "42", "1", typing{"n"}, set{"n"})) == Ui.number_input(Ev, [Ui.input_lg{}, Ui.input_mono{}], "count", "42", "1", typing{"n"}, set{"n"}) : Web.HTML<Ev>}

# ---------- 7. Item 4: a disclosure's summary takes the mark ----------

def lay_in(+e: Layout.Env, +n: View.Node<Ev>) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, Layout.layout(~U32, ~Ev, ~no_part, 0, n, View.pen0(), e, Layout.cache0(Ev)))

def hover_env(+id: U32) -> Layout.Env:
  Layout.env.of(Text.fbox{F()}, id, 0, 0, 0, 0, False{}, 0, 0, IMap.new(&2, Layout.Scrolled), 600, 400, Layout.colors.light(), False{}, False{})

def focus_env(+id: U32) -> Layout.Env:
  Layout.env.of(Text.fbox{F()}, 0, 0, id, 0, 0, False{}, 0, 0, IMap.new(&2, Layout.Scrolled), 600, 400, Layout.colors.light(), False{}, False{})

# The colors of the fills and rings painted, in order, through offsets and clips.
def fills(items: List<&2, Paint.Item>) -> List<&2, U32>:
  match items:
    case Nil{}:
      Nil{}
    case Con{Paint.Fill{x, y, w, h, r, c, a}, rest}:
      c <> fills(rest)
    case Con{Paint.Ring{x, y, w, h, r, k, c, a}, rest}:
      c <> fills(rest)
    case Con{Paint.Offset{dx, dy, inner}, rest}:
      List.append(&2, U32, fills(inner), fills(rest))
    case Con{Paint.Clip{x, y, w, h, r, inner}, rest}:
      List.append(&2, U32, fills(inner), fills(rest))
    case Con{i, rest}:
      fills(rest)

def closed_laws() -> View.Node<Ev>:
  Kit.mark(Ev, 5, Kit.disclosure(Ev, "Laws", []))

# LAW: a marked disclosure's summary is surface-2 when hovered and has the accent-soft halo when
# focused (the colors painted, in order), and its markup is UI.bend's.
law disclosure_summary_hover_and_focus:
  {(fills(Layout.laid.items(Ev, lay_in(hover_env(5), closed_laws()))), (fills(Layout.laid.items(Ev, lay_in(focus_env(5), closed_laws()))), Html.draw(Ev, closed_laws()))) == ([hex(T.color_surface_2())], ([hex(T.color_accent_soft())], Ui.disclosure(Ev, "Laws", []))) : List<&2, U32> & (List<&2, U32> & Web.HTML<Ev>)}

# ---------- 8. Item 5: an unchecked radio draws no check and keeps its room ----------

def traced(+n: View.Node<Ev>) -> String:
  Layout.dump(Ev, Layout.out.laid(Ev, Layout.layout(~U32, ~Ev, ~no_part, 0, n, View.pen0(), Layout.env.of(Text.fbox{F()}, 0, 0, 0, 0, 0, False{}, 0, 0, IMap.new(&2, Layout.Scrolled), 600, 400, Layout.colors.light(), False{}, True{}), Layout.cache0(Ev))))

def radio(+on: Bool) -> View.Node<Ev>:
  Kit.menu_radio(Ev, "text", "Body", on, go{})

# LAW: checked or not, a radio item is as big; the check is drawn only when checked.
law unchecked_radio_draws_no_check:
  {(wh(radio(False{})), (String.contains(traced(radio(False{})), "icon check"), String.contains(traced(radio(True{})), "icon check"))) == (wh(radio(True{})), (False{}, True{})) : (U32 & U32) & (Bool & Bool)}

# LAW: and its label sits where a checked one's does.
law unchecked_radio_label_stays:
  {at(View.el{"div", [], View.look0(), [Kit.mark(Ev, 2, radio(False{}))]}, 2) == at(View.el{"div", [], View.look0(), [Kit.mark(Ev, 2, radio(True{}))]}, 2) : U32 & (U32 & (U32 & U32))}

# ---------- 9. Item 6: the dark theme, one instance per family ----------

def dark() -> Look.Theme:
  Look.dark{}

def own(+c: String) -> View.Inh<U32>:
  View.own{hex(c)}

law dark_buttons:
  {(rest(look.of(Kit.button_on(Ev, dark(), [], "Save", go{}))), rest(look.of(Kit.button_on(Ev, dark(), [Ui.btn_tinted{}], "Save", go{})))) == ((View.rgb{hex(T.dark_surface())}, (border(T.border_width(), hex(T.dark_border_strong())), own(T.dark_text()))), (View.rgb{hex(T.dark_accent_soft())}, (none(), own(T.dark_accent_text())))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

law dark_segmented:
  {(rest(look.of(Kit.segmented_on(Ev, dark(), [], "Range", []))), rest(look.of(Kit.choice_on(Ev, dark(), "Day", True{}, go{})))) == ((View.rgb{hex(T.dark_surface_2())}, (border(T.border_width(), hex(T.dark_border())), View.inherit{})), (View.rgb{hex(T.dark_surface())}, (none(), own(T.dark_text())))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

law dark_menu:
  {(rest(look.of(Kit.menu_on(Ev, dark(), [], []))), (rest(look.of(Kit.menu_item_on(Ev, dark(), "plus", "Add", go{}))), ink.color(look.of(kid(kid(Kit.dropdown_on(Ev, dark(), Kit.trigger_with_on(Ev, dark(), [], "", [], [View.text{"Sort"}, Kit.icon_with_on(Ev, dark(), [Ui.icon_sm{}], "", [], "chevron-down")]), Kit.menu_on(Ev, dark(), [], [])), 0n), 1n))))) == ((View.rgb{hex(T.dark_surface())}, (border(T.border_width(), hex(T.dark_border())), View.inherit{})), ((View.clear{}, (none(), own(T.dark_text_2()))), own(T.dark_text_3()))) : (View.Color & (View.Border & View.Inh<U32>)) & ((View.Color & (View.Border & View.Inh<U32>)) & View.Inh<U32>)}

law dark_separator:
  {rest(look.of(Kit.separator_on(Ev, dark()))) == (View.clear{}, (View.Border{T.border_width(), hex(T.dark_border()), View.Sides{True{}, False{}, False{}, False{}}}, View.inherit{})) : View.Color & (View.Border & View.Inh<U32>)}

law dark_input_and_field:
  {(rest(look.of(Kit.text_input_on(Ev, dark(), [], "q", "Bend", go{}, go{}))), rest(look.of(Kit.field_label_on(Ev, dark(), "Name")))) == ((View.rgb{hex(T.dark_surface())}, (border(T.border_width(), hex(T.dark_text_3())), own(T.dark_text()))), (View.clear{}, (none(), own(T.dark_text_2())))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Color & (View.Border & View.Inh<U32>))}

law dark_panel:
  {rest(look.of(Kit.panel_on(Ev, dark(), [], []))) == (View.rgb{hex(T.dark_surface())}, (border(T.border_width(), hex(T.dark_border())), View.inherit{})) : View.Color & (View.Border & View.Inh<U32>)}

law dark_disclosure:
  {(hovered(look.of(kid(Kit.disclosure_on(Ev, dark(), "Laws", []), 0n))), ink.color(look.of(kid(kid(Kit.disclosure_on(Ev, dark(), "Laws", []), 0n), 0n)))) == ((View.rgb{hex(T.dark_surface_2())}, (none(), View.inherit{})), own(T.dark_text_3())) : (View.Color & (View.Border & View.Inh<U32>)) & View.Inh<U32>}

law dark_dot_and_roles:
  {(rest(look.of(Kit.dot_on(Ev, dark(), []))), (ink.color(look.of(Kit.says_on(Ev, dark(), "p", "detail", "All hold"))), Layout.pen.color(Look.pen(dark())))) == ((View.clear{}, (border(T.border_width(), hex(T.dark_border_strong())), View.inherit{})), (own(T.dark_text_detail()), hex(T.dark_text()))) : (View.Color & (View.Border & View.Inh<U32>)) & (View.Inh<U32> & U32)}

# LAW: the theme never changes the markup.
law dark_markup_is_the_same:
  {(Html.draw(Ev, Kit.panel_on(Ev, dark(), [Kit.says_on(Ev, dark(), "h2", "group-title", "Laws")], [Kit.button_on(Ev, dark(), [Ui.btn_filled{}], "Save", go{})])), Html.draw(Ev, Kit.dropdown_open_on(Ev, dark(), Kit.mark(Ev, 4, Kit.trigger_with_on(Ev, dark(), [], "", [], [View.text{"Sort"}])), Kit.menu_on(Ev, dark(), [], [Kit.menu_radio_on(Ev, dark(), "text", "Body", False{}, go{})])))) == (Ui.panel(Ev, [Ui.says(Ev, "h2", "group-title", "Laws")], [Ui.button(Ev, [Ui.btn_filled{}], "Save", go{})]), Ui.dropdown(Ev, Ui.trigger_with(Ev, [], "", [], [Web.text{"Sort"}]), Ui.menu(Ev, [], [Ui.menu_radio(Ev, "text", "Body", False{}, go{})]))) : Web.HTML<Ev> & Web.HTML<Ev>}

# LAW: a theme's layout colors are its tokens: the dark backdrop, hint and selection are dark_bg,
# dark_text_2 and the accent at 64; the light ones are what LAYOUT.bend's colors.light() picks.
law theme_layout_colors:
  {(Look.colors(dark()), Look.colors(light())) == (Layout.Colors{hex(T.dark_bg()), hex(T.dark_text_2()), hex(T.color_accent()), 64}, Layout.colors.light()) : Layout.Colors & Layout.Colors}
