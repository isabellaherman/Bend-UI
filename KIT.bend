# Kit: Bend-UI's components as neutral values (VIEW.bend's `Node`), for both drawers. Each def has the
# name and the parameters of its UI.bend twin; its children and its result are `View.Node<Ev>` instead
# of `Web.HTML<Ev>`. A node carries the web identity UI.bend builds (the same tag and the same
# attributes in the same order, the class names written by UI.bend's own functions) and the native look
# LOOK.bend writes for it. So HTML.bend's `draw` gives exactly UI.bend's markup (HYBRID_LAWS.bend holds
# each component to it), and the native layout lays the same value out in a window.
#
#   import ./node_modules/bend-ui/KIT.bend as Kit
#
#   Kit.button(Ev, [Ui.btn_filled{}], "Save", saved{})
#   # Html.draw: <button class="btn btn--filled">Save</button>; natively a 32 px filled button
#
# Themes: every def X has a twin X_on that takes the theme right after `Ev`:
#   Kit.button_on(Ev, Look.dark{}, [Ui.btn_filled{}], "Save", saved{})
# X is X_on in `theme()` (light). A screen in dark calls the _on defs with the theme it chose once
# (one `th` in its state, handed down), and gives LAYOUT.bend the pen `Look.pen(th)`. The markup does
# not depend on the theme: on the web, ui.js's data-theme switches the CSS variables.
#
# Native ids (VIEW.bend: what hover, focus and anchors go by):
# - A box gets an id from a mark the page puts around it: `Kit.mark(Ev, 7, Kit.button(...))`. The kit's
#   defs take no id, so every call stays UI.bend's call; a component with no mark is drawn and hit (its
#   click still arrives) but shows no hover or focus. The mark draws nothing on the web.
# - `Kit.mark` around a disclosure puts the mark on its <summary>, the part ui.css gives hover and
#   focus. Several disclosures on a screen take several numbers, as several buttons do.
# - A field's id is its web `id` attribute turned into a number (`id_of`): a web field needs that
#   attribute anyway (a label's `for`), so it costs the page nothing. `Kit.id_of("name")` is the number
#   the page sets focus to. A field with no web id has none (0).
# - A menu is a layer anchored to its button's mark: `dropdown_open` anchors it (the page holds whether
#   the menu is open natively; on the web ui.js does). Unanchored, it waits on `nowhere()`.
# - `nowhere()` (4294967294) is the one id the kit reserves: an id `id_of` never gives (it is even) and
#   a page must not use for a mark or a scroll.
#
# Limits now:
# - The native side has no "not shown" node: a closed disclosure's content, a closed menu and an
#   unchecked radio's check are layers anchored to `nowhere()` (`hide`). On the web they are in place,
#   as UI.bend writes them. The unchecked check keeps its room as the label's right padding.
# - The agent (the face) is a box of its size with nothing drawn in it.

import Base
import ./Web.bend as Web
import ./TOKENS.bend as T
import ./VIEW.bend as View
import ./UI.bend as Ui
import ./LOOK.bend as Look

# ---------- Shared ----------

# The theme of the short defs.
def theme() -> Look.Theme:
  Look.light{}

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def id.go(s: String, +h: U32) -> U32:
  match s:
    case SNil{}:
      h
    case SCon{Chr{+c}, rest}:
      id.go(rest, ((h .^. c) * 16777619 : U32))

# A web id as a native id: its 32-bit FNV-1a hash with the low bit set (never 0, never `nowhere()`);
# "" is 0, no id.
def id_of(+s: String) -> U32:
  pick(U32, String.is_empty(s), 0, (id.go(s, 2166136261) .|. 1 : U32))

# The id no node carries: what a layer not to be drawn is anchored to.
def nowhere() -> U32:
  4294967294

# The value of an attribute, or "" when the node has none.
def attr.get(-Ev: Data, as: List<&2, Web.Attr<Ev>>, +name: String) -> String:
  match as:
    case Nil{}:
      ""
    case Con{Web.attr{n, v}, rest}:
      pick(String, String.eq(n, name), v, attr.get(Ev, rest, name))
    case Con{a, rest}:
      attr.get(Ev, rest, name)

# Whether the node has the attribute at all (`open`, `hidden`).
def attr.has(-Ev: Data, as: List<&2, Web.Attr<Ev>>, +name: String) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{Web.attr{n, v}, rest}:
      String.eq(n, name) || attr.has(Ev, rest, name)
    case Con{a, rest}:
      attr.has(Ev, rest, name)

def attr.is(-Ev: Data, +as: List<&2, Web.Attr<Ev>>, +name: String, +value: String) -> Bool:
  String.eq(attr.get(Ev, as, name), value)

# Whether a class attribute holds the class `c` among its words.
def has_class(+cls: String, +c: String) -> Bool:
  String.eq(cls, c) || String.starts_with(cls, c ++ " ") || String.ends_with(cls, " " ++ c) || String.contains(cls, " " ++ c ++ " ")

# A node named by a native id, for hover, press, focus and anchors. Nothing on the web. Around a
# disclosure (<details> with its <summary> first), the mark goes on the summary.
def mark(-Ev: Data, +id: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{tag, as, lk, Con{View.el{st, sas, slk, sks}, rest}}:
      pick(View.Node<Ev>, String.eq(tag, "details") && String.eq(st, "summary"), View.el{tag, as, lk, View.mark{id, View.el{st, sas, slk, sks}} <> rest}, View.mark{id, n})
    case _:
      View.mark{id, n}

# The native id a node carries as a mark around it (0: none).
def mark_id(-Ev: Data, +n: View.Node<Ev>) -> U32:
  match n:
    case View.mark{id, k}:
      id
    case _:
      0

# A layer anchored to the node with id `id`.
def aim.at(+at: View.Anchor, +id: U32) -> View.Anchor:
  match at:
    case View.below{old, al, g}:
      View.below{id, al, g}
    case View.above{old, al, g}:
      View.above{id, al, g}
    case _:
      at

def aim(-Ev: Data, +n: View.Node<Ev>, +id: U32) -> View.Node<Ev>:
  match n:
    case View.layer{z, at, kid}:
      View.layer{z, aim.at(at, id), kid}
    case _:
      n

# Drawn on the web, in place; not drawn natively and taking no room (a layer anchored to `nowhere()`).
def hide(-Ev: Data, +n: View.Node<Ev>) -> View.Node<Ev>:
  View.layer{0, View.below{nowhere(), View.start{}, 0}, n}

def hide.all(-Ev: Data, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{n, rest}:
      hide(Ev, n) <> hide.all(Ev, rest)

# A box's layout with more edits over it (an item restyled by its group, as a CSS descendant rule does).
def relook(+es: List<&2, View.LaySet>, +lk: View.Look) -> View.Look:
  Look.with_lay(es, lk)

def relay(-Ev: Data, +es: List<&2, View.LaySet>, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.el{tag, as, lk, ks}:
      View.el{tag, as, relook(es, lk), ks}
    case View.mark{id, k}:
      View.mark{id, relay(Ev, es, k)}
    case _:
      n

def relay.all(-Ev: Data, +es: List<&2, View.LaySet>, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{n, rest}:
      relay(Ev, es, n) <> relay.all(Ev, es, rest)

# An icon in another color (a descendant rule of ui.css over an icon).
def tint(-Ev: Data, +c: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.icon{as, View.Look.of{l, sk, ik, st}, id}:
      View.icon{as, View.Look.of{l, sk, View.ink.all([View.color{c}], ik), st}, id}
    case _:
      n

# Whether a node is an element on the web (text is not: CSS's :last-child skips it).
def is_element(-Ev: Data, +n: View.Node<Ev>) -> Bool:
  match n:
    case View.text{v}:
      False{}
    case _:
      True{}

def any_element(-Ev: Data, ns: List<&2, View.Node<Ev>>) -> Bool:
  match ns:
    case Nil{}:
      False{}
    case Con{n, rest}:
      is_element(Ev, n) || any_element(Ev, rest)

def small_icon(-Ev: Data, +n: View.Node<Ev>) -> Bool:
  match n:
    case View.icon{as, lk, id}:
      has_class(attr.get(Ev, as, "class"), "icon--sm")
    case _:
      False{}

# The last element child tinted when it is a small icon (`.icon--sm:last-child`).
def tint.last(-Ev: Data, +c: U32, ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match ns:
    case Nil{}:
      Nil{}
    case Con{+n, +rest}:
      pick(View.Node<Ev>, Bool.not(any_element(Ev, rest)) && small_icon(Ev, n), tint(Ev, c, n), n) <> tint.last(Ev, c, rest)

# `.dropdown > .btn .icon--sm:last-child { color: text-3 }`: the trigger's trailing small icon.
def tint.trigger(-Ev: Data, +c: U32, +n: View.Node<Ev>) -> View.Node<Ev>:
  match n:
    case View.mark{id, k}:
      View.mark{id, tint.trigger(Ev, c, k)}
    case View.el{tag, as, lk, ks}:
      pick(View.Node<Ev>, has_class(attr.get(Ev, as, "class"), "btn"), View.el{tag, as, lk, tint.last(Ev, c, ks)}, View.el{tag, as, lk, ks})
    case _:
      n

# ---------- Box and text roles ----------

# An element with a class: the plain way to write a node whose class is the page's own. Its look is
# the class's text role when it is one (LOOK.bend's `role`), else none; block-level by its tag.
def box_on(-Ev: Data, +th: Look.Theme, +tag: String, +class: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{tag, Web.attr{"class", class} <> attrs, Look.by_tag(tag, Look.role(th, class)), kids}

def box(-Ev: Data, +tag: String, +class: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  box_on(Ev, theme(), tag, class, attrs, kids)

# A text in one of the type roles: says(Ev, "span", "item-title", "Origin").
def says_on(-Ev: Data, +th: Look.Theme, +tag: String, +class: String, +text: String) -> View.Node<Ev>:
  View.el{tag, [Web.attr{"class", class}], Look.by_tag(tag, Look.role(th, class)), [View.text{text}]}

def says(-Ev: Data, +tag: String, +class: String, +text: String) -> View.Node<Ev>:
  says_on(Ev, theme(), tag, class, text)

# ---------- Icon ----------

def icon.of(-Ev: Data, +ms: List<&2, Ui.Icon>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +id: String, +lk: View.Look) -> View.Node<Ev>:
  View.icon{Web.attr{"class", Ui.with_more("icon" ++ Ui.icon_classes(ms), more)} <> attrs, lk, id}

# <svg class="icon"><use href="#i-plus"/></svg>. An icon has no color of its own (the text's), so its
# theme changes nothing; the _on twins are there to keep the calls uniform.
def icon_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Icon>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +id: String) -> View.Node<Ev>:
  icon.of(Ev, ms, more, attrs, id, Look.icon(ms))

def icon_with(-Ev: Data, +ms: List<&2, Ui.Icon>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +id: String) -> View.Node<Ev>:
  icon_with_on(Ev, theme(), ms, more, attrs, id)

def icon_on(-Ev: Data, +th: Look.Theme, +id: String) -> View.Node<Ev>:
  icon_with_on(Ev, th, [], "", [], id)

def icon(-Ev: Data, +id: String) -> View.Node<Ev>:
  icon_on(Ev, theme(), id)

# ---------- Button ----------

# The look reads what ui.css reads from the attributes: aria-pressed and aria-current.
def button_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Btn>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"button", Web.attr{"class", Ui.with_more("btn" ++ Ui.btn_classes(ms), more)} <> attrs, Look.btn_as(th, ms, attr.is(Ev, attrs, "aria-pressed", "true"), attr.is(Ev, attrs, "aria-current", "page")), kids}

def button_with(-Ev: Data, +ms: List<&2, Ui.Btn>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  button_with_on(Ev, theme(), ms, more, attrs, kids)

# <button class="btn btn--filled">Save</button>
def button_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Btn>, +label: String, +msg: Ev) -> View.Node<Ev>:
  button_with_on(Ev, th, ms, "", [Web.on{Web.click{msg}}], [View.text{label}])

def button(-Ev: Data, +ms: List<&2, Ui.Btn>, +label: String, +msg: Ev) -> View.Node<Ev>:
  button_on(Ev, theme(), ms, label, msg)

# The icon is icon_md, or icon_xl in `.btn--xl.btn--icon`.
def icon_button_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Btn>, +name: String, +id: String, +msg: Ev) -> View.Node<Ev>:
  button_with_on(Ev, th, ms, "", [Web.attr{"aria-label", name}, Web.on{Web.click{msg}}], [icon.of(Ev, [], "", [], id, Look.btn_glyph(ms))])

def icon_button(-Ev: Data, +ms: List<&2, Ui.Btn>, +name: String, +id: String, +msg: Ev) -> View.Node<Ev>:
  icon_button_on(Ev, theme(), ms, name, id, msg)

def toggle_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Btn>, +more: String, +label: String, on: Bool, +msg: Ev) -> View.Node<Ev>:
  button_with_on(Ev, th, ms, more, [Web.attr{"type", "button"}, Web.attr{"aria-pressed", Ui.bool_text(on)}, Web.on{Web.click{msg}}], [View.text{label}])

def toggle(-Ev: Data, +ms: List<&2, Ui.Btn>, +more: String, +label: String, on: Bool, +msg: Ev) -> View.Node<Ev>:
  toggle_on(Ev, theme(), ms, more, label, on, msg)

# ---------- Segmented ----------

def choice_with_on(-Ev: Data, +th: Look.Theme, +on: Bool, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"button", Web.attr{"aria-pressed", Ui.bool_text(on)} <> attrs, Look.choice(th, on), kids}

def choice_with(-Ev: Data, +on: Bool, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  choice_with_on(Ev, theme(), on, attrs, kids)

def choice_on(-Ev: Data, +th: Look.Theme, +label: String, on: Bool, +msg: Ev) -> View.Node<Ev>:
  choice_with_on(Ev, th, on, [Web.on{Web.click{msg}}], [View.text{label}])

def choice(-Ev: Data, +label: String, on: Bool, +msg: Ev) -> View.Node<Ev>:
  choice_on(Ev, theme(), label, on, msg)

# The group restyles its items as `.segmented--icons button` and `.segmented--extend > button` do.
def segmented_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Seg>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", Web.attr{"class", Ui.with_more("segmented" ++ Ui.seg_classes(ms), more)} <> Web.attr{"data-manual", ""} <> attrs, Look.segmented(th, ms), relay.all(Ev, Look.seg_item(ms), kids)}

def segmented_with(-Ev: Data, +ms: List<&2, Ui.Seg>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  segmented_with_on(Ev, theme(), ms, more, attrs, kids)

def segmented_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Seg>, +name: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  segmented_with_on(Ev, th, ms, "", [Web.attr{"role", "group"}, Web.attr{"aria-label", name}], kids)

def segmented(-Ev: Data, +ms: List<&2, Ui.Seg>, +name: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  segmented_on(Ev, theme(), ms, name, kids)

# ---------- Dropdown and menu ----------

# <div class="dropdown">trigger menu</div>. Natively the menu stays closed (see dropdown_open). The
# trigger's trailing small icon is text-3, as `.dropdown > .btn .icon--sm:last-child` makes it.
def dropdown_on(-Ev: Data, +th: Look.Theme, +trigger: View.Node<Ev>, +menu: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "dropdown"}], Look.dropdown(), [tint.trigger(Ev, Look.col(th, Look.c_text_3{}), trigger), menu]}

def dropdown(-Ev: Data, +trigger: View.Node<Ev>, +menu: View.Node<Ev>) -> View.Node<Ev>:
  dropdown_on(Ev, theme(), trigger, menu)

# The same markup, with the menu open natively: anchored to the trigger's mark (a trigger with no mark
# has nowhere to anchor it, and the menu is not drawn).
def dropdown_open_on(-Ev: Data, +th: Look.Theme, +trigger: View.Node<Ev>, +menu: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "dropdown"}], Look.dropdown(), [tint.trigger(Ev, Look.col(th, Look.c_text_3{}), trigger), aim(Ev, menu, pick(U32, U32.is_eq(mark_id(Ev, trigger), 0), nowhere(), mark_id(Ev, trigger)))]}

def dropdown_open(-Ev: Data, +trigger: View.Node<Ev>, +menu: View.Node<Ev>) -> View.Node<Ev>:
  dropdown_open_on(Ev, theme(), trigger, menu)

def trigger_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Btn>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  button_with_on(Ev, th, ms, more, Web.attr{"aria-haspopup", "menu"} <> Web.attr{"aria-expanded", "false"} <> attrs, kids)

def trigger_with(-Ev: Data, +ms: List<&2, Ui.Btn>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  trigger_with_on(Ev, theme(), ms, more, attrs, kids)

# <div class="menu" hidden>…</div>, as a layer over the screen at z layer_menu, placed under (or over)
# its button by its modifiers; anchored to `nowhere()` until a dropdown_open anchors it.
def menu_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Menu>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.layer{T.layer_menu(), Look.menu_at(ms, nowhere()), View.el{"div", Web.attr{"class", Ui.with_more("menu" ++ Ui.menu_classes(ms), more)} <> List.append(&2, Web.Attr<Ev>, attrs, [Web.attr{"hidden", ""}]), Look.menu(th, ms), kids}}

def menu_with(-Ev: Data, +ms: List<&2, Ui.Menu>, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  menu_with_on(Ev, theme(), ms, more, attrs, kids)

def menu_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Menu>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  menu_with_on(Ev, th, ms, "", [Web.attr{"role", "menu"}], kids)

def menu(-Ev: Data, +ms: List<&2, Ui.Menu>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  menu_on(Ev, theme(), ms, kids)

def menu_label(-Ev: Data, +label: String, +lk: View.Look) -> View.Node<Ev>:
  View.el{"span", [], lk, [View.text{label}]}

def menu_item_on(-Ev: Data, +th: Look.Theme, +id: String, +label: String, +msg: Ev) -> View.Node<Ev>:
  View.el{"button", [Web.attr{"class", "menu__item"}, Web.attr{"role", "menuitem"}, Web.on{Web.click{msg}}], Look.menu_item(th, False{}), [icon_with_on(Ev, th, [Ui.icon_sm{}], "", [], id), menu_label(Ev, label, Look.menu_label())]}

def menu_item(-Ev: Data, +id: String, +label: String, +msg: Ev) -> View.Node<Ev>:
  menu_item_on(Ev, theme(), id, label, msg)

# The check is `visibility: hidden` when not checked: it keeps its room and is not drawn. Natively it
# is hidden (a layer that is not drawn), and its room (icon_sm and the gap before it) goes to the
# label's right padding, so the label and the item measure the same either way.
def menu_radio_on(-Ev: Data, +th: Look.Theme, +id: String, +label: String, +checked: Bool, +msg: Ev) -> View.Node<Ev>:
  +check = icon.of(Ev, [Ui.icon_sm{}], "menu__check", [], "check", Look.menu_check(th))
  View.el{"button", [Web.attr{"class", "menu__item"}, Web.attr{"role", "menuitemradio"}, Web.attr{"aria-checked", Ui.bool_text(checked)}, Web.on{Web.click{msg}}], Look.menu_item(th, checked),
    [icon_on(Ev, th, id), menu_label(Ev, label, pick(View.Look, checked, Look.menu_label(), Look.with_lay([View.pad{0, (T.icon_sm() + T.space_2() : U32), 0, 0}], Look.menu_label()))), pick(View.Node<Ev>, checked, check, hide(Ev, check))]}

def menu_radio(-Ev: Data, +id: String, +label: String, +checked: Bool, +msg: Ev) -> View.Node<Ev>:
  menu_radio_on(Ev, theme(), id, label, checked, msg)

def separator_on(-Ev: Data, +th: Look.Theme) -> View.Node<Ev>:
  View.el{"hr", [Web.attr{"class", "separator"}], Look.separator(th), []}

def separator(-Ev: Data) -> View.Node<Ev>:
  separator_on(Ev, theme())

# ---------- Input and field ----------

# <input class="input" …> as a one-line field: its native id from its web id, its value from `value`,
# its hint from `placeholder`, an error look from aria-invalid="true".
def input_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Inp>, +more: String, +attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  View.field{"input", Web.attr{"class", Ui.with_more("input" ++ Ui.input_classes(ms), more)} <> attrs, Look.input(th, ms, attr.is(Ev, attrs, "aria-invalid", "true")), id_of(attr.get(Ev, attrs, "id")), attr.get(Ev, attrs, "value"), attr.get(Ev, attrs, "placeholder"), 1}

def input_with(-Ev: Data, +ms: List<&2, Ui.Inp>, +more: String, +attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  input_with_on(Ev, theme(), ms, more, attrs)

def text_input_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Inp>, +id: String, +value: String, +typing: Ev, +commit: Ev) -> View.Node<Ev>:
  input_with_on(Ev, th, ms, "", [Web.attr{"id", id}, Web.attr{"value", value}, Web.on{Web.input{typing}}, Web.on{Web.change{commit}}])

def text_input(-Ev: Data, +ms: List<&2, Ui.Inp>, +id: String, +value: String, +typing: Ev, +commit: Ev) -> View.Node<Ev>:
  text_input_on(Ev, theme(), ms, id, value, typing, commit)

def number_input_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Inp>, +id: String, +value: String, +step: String, +typing: Ev, +commit: Ev) -> View.Node<Ev>:
  input_with_on(Ev, th, ms, "", [Web.attr{"id", id}, Web.attr{"type", "number"}, Web.attr{"step", step}, Web.attr{"value", value}, Web.on{Web.input{typing}}, Web.on{Web.change{commit}}])

def number_input(-Ev: Data, +ms: List<&2, Ui.Inp>, +id: String, +value: String, +step: String, +typing: Ev, +commit: Ev) -> View.Node<Ev>:
  number_input_on(Ev, theme(), ms, id, value, step, typing, commit)

def field_label_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  View.el{"span", [Web.attr{"class", "field__label"}], Look.field_label(th), [View.text{text}]}

def field_label(-Ev: Data, +text: String) -> View.Node<Ev>:
  field_label_on(Ev, theme(), text)

def field_with_on(-Ev: Data, +th: Look.Theme, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"label", Web.attr{"class", Ui.with_more("field", more)} <> attrs, Look.field(), kids}

def field_with(-Ev: Data, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  field_with_on(Ev, theme(), more, attrs, kids)

def field_on(-Ev: Data, +th: Look.Theme, +id: String, +label: String, +control: View.Node<Ev>) -> View.Node<Ev>:
  field_with_on(Ev, th, "", [Web.attr{"for", id}], [field_label_on(Ev, th, label), control])

def field(-Ev: Data, +id: String, +label: String, +control: View.Node<Ev>) -> View.Node<Ev>:
  field_on(Ev, theme(), id, label, control)

# ---------- Panel ----------

# Block-level on a block tag (div, section), as the browser makes it.
def panel_as_on(-Ev: Data, +th: Look.Theme, +tag: String, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{tag, Web.attr{"class", Ui.with_more("panel", more)} <> attrs, Look.by_tag(tag, Look.panel(th)), kids}

def panel_as(-Ev: Data, +tag: String, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  panel_as_on(Ev, theme(), tag, more, attrs, kids)

def panel_header_on(-Ev: Data, +th: Look.Theme, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", [Web.attr{"class", "panel__header"}], Look.panel_header(th), kids}

def panel_header(-Ev: Data, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  panel_header_on(Ev, theme(), kids)

def panel_body_with_on(-Ev: Data, +th: Look.Theme, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", Web.attr{"class", Ui.with_more("panel__body", more)} <> attrs, Look.panel_body(), kids}

def panel_body_with(-Ev: Data, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  panel_body_with_on(Ev, theme(), more, attrs, kids)

def panel_on(-Ev: Data, +th: Look.Theme, +header: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  panel_as_on(Ev, th, "div", "", [], [panel_header_on(Ev, th, header), panel_body_with_on(Ev, th, "", [], body)])

def panel(-Ev: Data, +header: List<&2, View.Node<Ev>>, +body: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  panel_on(Ev, theme(), header, body)

# ---------- Disclosure ----------

def disclosure_title_on(-Ev: Data, +th: Look.Theme, +text: String) -> View.Node<Ev>:
  View.el{"span", [Web.attr{"class", "disclosure__title"}], Look.disclosure_title(), [View.text{text}]}

def disclosure_title(-Ev: Data, +text: String) -> View.Node<Ev>:
  disclosure_title_on(Ev, theme(), text)

# Its content is shown natively only when the details is open (an `open` attribute among `attrs`).
# Its summary takes a page's mark (`Kit.mark`), for its hover and focus looks.
def disclosure_with_on(-Ev: Data, +th: Look.Theme, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +chevron: List<&2, Web.Attr<Ev>>, +summary: List<&2, View.Node<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"details", Web.attr{"class", Ui.with_more("disclosure", more)} <> attrs, Look.disclosure(),
    View.el{"summary", [], Look.disclosure_summary(th), icon.of(Ev, [Ui.icon_sm{}], "disclosure__chevron", chevron, "chevron-down", Look.disclosure_chevron(th)) <> summary}
      <> pick(List<&2, View.Node<Ev>>, attr.has(Ev, attrs, "open"), kids, hide.all(Ev, kids))}

def disclosure_with(-Ev: Data, +more: String, +attrs: List<&2, Web.Attr<Ev>>, +chevron: List<&2, Web.Attr<Ev>>, +summary: List<&2, View.Node<Ev>>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  disclosure_with_on(Ev, theme(), more, attrs, chevron, summary, kids)

def disclosure_on(-Ev: Data, +th: Look.Theme, +title: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  disclosure_with_on(Ev, th, "", [], [], [disclosure_title_on(Ev, th, title)], kids)

def disclosure(-Ev: Data, +title: String, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  disclosure_on(Ev, theme(), title, kids)

# ---------- Dot ----------

def dot_with_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Dot>, +attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  View.el{"span", Web.attr{"class", "dot" ++ Ui.dot_classes(ms)} <> attrs, Look.dot(th, ms), []}

def dot_with(-Ev: Data, +ms: List<&2, Ui.Dot>, +attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  dot_with_on(Ev, theme(), ms, attrs)

def dot_on(-Ev: Data, +th: Look.Theme, +ms: List<&2, Ui.Dot>) -> View.Node<Ev>:
  dot_with_on(Ev, th, ms, [])

def dot(-Ev: Data, +ms: List<&2, Ui.Dot>) -> View.Node<Ev>:
  dot_on(Ev, theme(), ms)

# ---------- Agent ----------

# The face's slot: on the web web.js mounts the face in it; natively it is an empty box of its size.
def agent_with_on(-Ev: Data, +th: Look.Theme, avatar: Ui.AgentAvatar, +size: Ui.AgentSize, state: String, mood: String, label: String, attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  View.el{"div", Web.attr{"data-ui-agent", Ui.agent_avatar(avatar)} <> Web.attr{"data-size", Ui.agent_size(size)} <> Web.attr{"data-state", state} <> Web.attr{"data-mood", mood} <> Web.attr{"role", "img"} <> Web.attr{"aria-label", label} <> attrs, Look.agent(size), []}

def agent_with(-Ev: Data, avatar: Ui.AgentAvatar, +size: Ui.AgentSize, state: String, mood: String, label: String, attrs: List<&2, Web.Attr<Ev>>) -> View.Node<Ev>:
  agent_with_on(Ev, theme(), avatar, size, state, mood, label, attrs)

def agent_on(-Ev: Data, +th: Look.Theme, avatar: Ui.AgentAvatar, +size: Ui.AgentSize, state: String, mood: String, label: String) -> View.Node<Ev>:
  agent_with_on(Ev, th, avatar, size, state, mood, label, [])

def agent(-Ev: Data, avatar: Ui.AgentAvatar, +size: Ui.AgentSize, state: String, mood: String, label: String) -> View.Node<Ev>:
  agent_on(Ev, theme(), avatar, size, state, mood, label)
