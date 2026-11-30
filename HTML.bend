# Html: the web drawer. It turns a neutral screen (VIEW.bend's `Node`) into the `Web.HTML` the web
# driver shows, with no code per component: a node already holds its tag and its attributes in order,
# so drawing is rebuilding the tree and dropping the native looks (ui.css draws the classes instead).
# KIT.bend's components drawn here give exactly UI.bend's markup (HYBRID_LAWS.bend).
#
#   Html.draw(Ev, Kit.button(Ev, [Ui.btn_filled{}], "Save", saved{}))
#   # Web.node{"button", [class "btn btn--filled", click saved{}], [Web.text{"Save"}]}
#
# How each node is drawn:
# - text: the text. el, scroll: their tag, attributes and children. field: its tag and attributes,
#   empty (the value is among the attributes). icon: the sprite's <svg …><use href="#i-ID"/></svg>.
# - flow: its tag, its spans in order: a plain piece as text, a span as its own tag around its text.
# - mark: its child (a native id only). layer: its child where it is written; ui.css places it.
# - part: the program's subtree, `part(st, key)`, drawn in turn (`draw_parts`); `draw` has no program
#   to ask and draws a part as nothing (an empty text). KIT.bend never makes a part.
#
# Limits now: a tree deeper than `depth()` levels (64) is cut there, as LAYOUT.bend's walk is; a part
# counts as a level.

import Base
import ./Web.bend as Web
import ./VIEW.bend as View

def depth() -> Nat:
  64n

def span(-Ev: Data, +s: View.Span<Ev>) -> Web.HTML<Ev>:
  match s:
    case View.plain{t}:
      Web.text{t}
    case View.span{tag, as, ink, chip, t}:
      Web.node{tag, as, [Web.text{t}]}

def spans(-Ev: Data, ss: List<&2, View.Span<Ev>>) -> List<&2, Web.HTML<Ev>>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{s, rest}:
      span(Ev, s) <> spans(Ev, rest)

def glyph(-Ev: Data, +as: List<&2, Web.Attr<Ev>>, +id: String) -> Web.HTML<Ev>:
  Web.node{"svg", as, [Web.node{"use", [Web.attr{"href", "#i-" ++ id}], []}]}

# A list of nodes, `d` levels at most. Mark and layer draw their child in their own place, as one more
# level; a part asks the program for its subtree.
def draws(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, +ns: List<&2, View.Node<Ev>>, +st: St) -> List<&2, Web.HTML<Ev>>:
  match d ns:
    case 0n _:
      Nil{}
    case 1n+e Nil{}:
      Nil{}
    case 1n+e Con{View.text{v}, rest}:
      Web.text{v} <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.el{tag, as, lk, ks}, rest}:
      Web.node{tag, as, draws(~St, ~Ev, ~part, e, ks, st)} <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.flow{tag, as, lk, ss}, rest}:
      Web.node{tag, as, spans(Ev, ss)} <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.icon{as, lk, id}, rest}:
      glyph(Ev, as, id) <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.field{tag, as, lk, id, v, h, n}, rest}:
      Web.node{tag, as, []} <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.scroll{tag, as, lk, id, ax, stick, ks}, rest}:
      Web.node{tag, as, draws(~St, ~Ev, ~part, e, ks, st)} <> draws(~St, ~Ev, ~part, 1n+e, rest, st)
    case 1n+e Con{View.layer{z, at, kid}, rest}:
      List.append(&2, Web.HTML<Ev>, draws(~St, ~Ev, ~part, e, [kid], st), draws(~St, ~Ev, ~part, 1n+e, rest, st))
    case 1n+e Con{View.mark{id, kid}, rest}:
      List.append(&2, Web.HTML<Ev>, draws(~St, ~Ev, ~part, e, [kid], st), draws(~St, ~Ev, ~part, 1n+e, rest, st))
    case 1n+e Con{View.part{key, ver}, rest}:
      List.append(&2, Web.HTML<Ev>, draws(~St, ~Ev, ~part, e, [part(st, key)], st), draws(~St, ~Ev, ~part, 1n+e, rest, st))

def first(-Ev: Data, +hs: List<&2, Web.HTML<Ev>>) -> Web.HTML<Ev>:
  match hs:
    case Con{h, rest}:
      h
    case Nil{}:
      Web.text{""}

# A screen with parts: `part(st, key)` gives each part's subtree, as LAYOUT.bend's `layout` asks it.
def draw_parts(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +st: St, +n: View.Node<Ev>) -> Web.HTML<Ev>:
  first(Ev, draws(~St, ~Ev, ~part, depth(), [n], st))

# A list of nodes with no program behind them: a part is nothing.
def walk(-Ev: Data, +d: Nat, +ns: List<&2, View.Node<Ev>>) -> List<&2, Web.HTML<Ev>>:
  match d ns:
    case 0n _:
      Nil{}
    case 1n+e Nil{}:
      Nil{}
    case 1n+e Con{View.text{v}, rest}:
      Web.text{v} <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.el{tag, as, lk, ks}, rest}:
      Web.node{tag, as, walk(Ev, e, ks)} <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.flow{tag, as, lk, ss}, rest}:
      Web.node{tag, as, spans(Ev, ss)} <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.icon{as, lk, id}, rest}:
      glyph(Ev, as, id) <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.field{tag, as, lk, id, v, h, n}, rest}:
      Web.node{tag, as, []} <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.scroll{tag, as, lk, id, ax, stick, ks}, rest}:
      Web.node{tag, as, walk(Ev, e, ks)} <> walk(Ev, 1n+e, rest)
    case 1n+e Con{View.layer{z, at, kid}, rest}:
      List.append(&2, Web.HTML<Ev>, walk(Ev, e, [kid]), walk(Ev, 1n+e, rest))
    case 1n+e Con{View.mark{id, kid}, rest}:
      List.append(&2, Web.HTML<Ev>, walk(Ev, e, [kid]), walk(Ev, 1n+e, rest))
    case 1n+e Con{View.part{key, ver}, rest}:
      Web.text{""} <> walk(Ev, 1n+e, rest)

# The web drawer: one node as the HTML UI.bend would write for it.
def draw(-Ev: Data, +n: View.Node<Ev>) -> Web.HTML<Ev>:
  first(Ev, walk(Ev, depth(), [n]))

def draw_all(-Ev: Data, +ns: List<&2, View.Node<Ev>>) -> List<&2, Web.HTML<Ev>>:
  walk(Ev, depth(), ns)
