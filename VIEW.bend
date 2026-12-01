# View: a Bend-UI screen as one neutral value, drawn by either of two drawers. The web drawer turns a
# `Node` into exactly the `Web.HTML` UI.bend writes today; the native drawer lays it out in whole
# pixels and paints it in a window Bend opens. This file is only the value: the types every other part
# of the native work imports, and small builders so a component stays short. It lays out and paints
# nothing.
#
#   import ./node_modules/bend-ui/VIEW.bend as View
#
# What a node carries, for each drawer:
# - The web: its tag and its attributes, in order (the component's class first, then the component's
#   attributes, then the page's). Events stay in the attributes as `Web.on{..}`, so a click sends the
#   same message on both targets, and one generic drawer rebuilds the HTML with no code per component.
# - The native side: its `Look`, the style already resolved to whole pixels. There are no selectors, no
#   classes and no cascade there: a component sets the look of each of its parts. Only the text's ink
#   is inherited, and only where a part says `inherit{}`.
#
# How the web drawer maps a node (HTML.bend, another package, writes it; this is the shape it takes):
#
#   def draw(fuel: Nat, +st: St, +n: View.Node<Ev>) -> Web.HTML<Ev>:      # fuel bounds the parts
#     match n:
#       case View.text{value}:                         Web.text{value}
#       case View.el{tag, attrs, look, kids}:          Web.node{tag, attrs, draw_all(fuel, st, kids)}
#       case View.flow{tag, attrs, look, spans}:       Web.node{tag, attrs, spans_html(spans)}
#       case View.icon{attrs, look, id}:               Web.node{"svg", attrs, [Web.node{"use", [Web.attr{"href", "#i-" ++ id}], []}]}
#       case View.field{tag, attrs, look, id, ..}:     Web.node{tag, attrs, []}
#       case View.scroll{tag, attrs, look, .., kids}:  Web.node{tag, attrs, draw_all(fuel, st, kids)}
#       case View.layer{z, at, kid}:                   draw(fuel, st, kid)     # in place: ui.css positions it
#       case View.mark{id, kid}:                       draw(fuel, st, kid)
#       case View.part{key, ver}:                      draw(fuel - 1, st, part(st, key))
#
# `look` is dropped there: on the web, ui.css draws the classes the attributes carry. A layer stays
# where it is in the tree (a menu inside its .dropdown), as the HTML has it; only the native side lifts
# it over the rest. `part` is the one call into the program, so a drawer that expands parts counts down
# a fuel (Bend's termination rule).
#
# Units: every length is whole pixels (U32), every color 0xRRGGBB (PAINT.bend's `hex` reads a token).
# Native ids (`field`, `scroll`, `mark`, `part`, anchors) are U32 the page chooses, unique on a screen,
# so the native side keeps their state in an IMap (IMAP.bend). They are not the web's `id` attribute:
# that one, if the web needs it, is among the attributes.

import Base
import ./Web.bend as Web
import ./FACE.bend as Face
import ./TOKENS.bend as T
import ./PAINT.bend as Paint

# ---------- Lay: what the layout reads ----------
#
# The layout reads `Lay` and nothing else: never `Skin`, never a state. A border is painted inside the
# box, over its padding, so a box with a 1px border puts that pixel in its padding (CSS's border-box:
# `.btn`'s padding 0 12 with its border is pad{0, 13, 0, 13} for the content). Then nothing a state
# changes can move a pixel.

# How a box places its children: in a row (left to right), a column (top to bottom) or a stack (each
# over the one before, all at the box's content corner, as CSS grid's one cell or `position: absolute`
# children do).
type Dir is Data:
  row{}
  col{}
  stack{}

# A width or a height: as small as the content (hug), a fixed number of pixels, or a share of the room
# left on the main axis (fill, like flex-grow; on the cross axis any fill takes the whole room).
type Size is Data:
  hug{}
  fix{px: U32}
  fill{weight: U32}

# Where children sit on the cross axis (CSS align-items), or one child's own place (align-self).
# Also how a layer lines up with the box it is anchored to.
type Align is Data:
  start{}
  center{}
  end{}
  stretch{}

# Where children sit on the main axis when they leave room (CSS justify-content).
type Justify is Data:
  pack_start{}
  pack_center{}
  pack_end{}
  between{}

type Pad is Data:
  Pad{top: U32, right: U32, bottom: U32, left: U32}

# min_w, max_w, min_h, max_h: 0 is no limit. self: None follows the parent's `align`. wrap: a row
# starts a new line when its children do not fit (flex-wrap); a column ignores it.
type Lay is Data:
  Lay{dir: Dir, gap: U32, pad: Pad, w: Size, h: Size, min_w: U32, max_w: U32, min_h: U32, max_h: U32, align: Align, justify: Justify, self: Maybe<&2, Align>, wrap: Bool}

# ---------- Skin: how a box is painted ----------

# A background: none, or a color.
type Color is Data:
  clear{}
  rgb{hex: U32}

# Which sides of a box its border is drawn on.
type Sides is Data:
  Sides{top: Bool, right: Bool, bottom: Bool, left: Bool}

# A border `width` pixels wide, inside the box, in a color, on some sides. Width 0 is no border.
type Border is Data:
  Border{width: U32, col: U32, sides: Sides}

# A ring around the outside of the box, `offset` pixels away from it: the focus outline (offset 1 on
# a button) or a field's halo (offset 0, width 3, a soft color). Width 0 is no ring. It takes no room.
type Ring is Data:
  Ring{width: U32, col: U32, offset: U32}

# radius: the corners. opacity: the whole box and its children, 0 to 255 (255 is opaque). clip: the
# children are painted only inside the box (overflow: hidden; a scroll always clips). shadow: the soft
# float shadow under menus and panels (TOKENS.bend's shadow_float); a painter may skip it for now.
type Skin is Data:
  Skin{bg: Color, border: Border, radius: U32, opacity: U32, ring: Ring, clip: Bool, shadow: Bool}

# ---------- Ink: how text is drawn, inherited ----------

# A part of the ink a box either takes from its parent (inherit) or sets (own).
type Inh<-A: Data> is Data:
  inherit{}
  own{value: A}

# A line's height: whole pixels, or a percent of the text size (CSS's unitless line-height: 140 is 1.4).
# A percent is worked out against the size in force where the text is, as CSS does, so a child that
# only changes the size keeps the leading.
type Leading is Data:
  lh_px{px: U32}
  lh_pct{pct: U32}

# How a text breaks into lines:
# - wrap: at spaces, and a word too long for the line stays whole (CSS normal).
# - nowrap: one line, cut by the box (white-space: nowrap).
# - ellipsis: one line, ending in "…" when it does not fit (text-overflow: ellipsis).
# - pre: line breaks kept, never wrapped (white-space: pre).
# - pre_wrap: line breaks kept, and wrapped at spaces (white-space: pre-wrap, `.msg--me`).
# - break_any: wrapped at spaces, and a word too long is broken anywhere (overflow-wrap: anywhere, `.msg`).
# - pre_wrap_any: line breaks and spaces kept, wrapped at spaces, and a word too long is broken anywhere
#   (white-space: pre-wrap with overflow-wrap: anywhere: ui.css's `.msg` bubble holding a person's text).
type Wrap is Data:
  wrap{}
  nowrap{}
  ellipsis{}
  pre{}
  pre_wrap{}
  break_any{}
  pre_wrap_any{}

type TextAlign is Data:
  text_start{}
  text_center{}
  text_end{}

# The ink a box asks for. Each part is inherited unless it says `own`.
type Ink is Data:
  Ink{face: Inh<Face.Face>, size: Inh<U32>, color: Inh<U32>, line: Inh<Leading>, wrap: Inh<Wrap>, align: Inh<TextAlign>}

# The ink in force at a place, every part known: what the layout measures with and the painter draws
# with. `leading` is kept as written so a child can work it out again; `line` is the line height in
# pixels it gives at this size.
type Pen is Data:
  Pen{face: Face.Face, size: U32, color: U32, leading: Leading, line: U32, wrap: Wrap, align: TextAlign}

# ---------- Edits: how a component writes a look ----------
#
# A look is written as lists of edits over the defaults (`lay`, `skin`, `ink` below), and a state is a
# list of skin and ink edits over the box's own: a state cannot hold a `Lay` edit, so hovering,
# pressing or focusing never moves anything.

type LaySet is Data:
  dir{d: Dir}
  gap{px: U32}
  pad{top: U32, right: U32, bottom: U32, left: U32}
  pad_all{px: U32}
  pad_xy{x: U32, y: U32}
  width{s: Size}
  height{s: Size}
  min_w{px: U32}
  max_w{px: U32}
  min_h{px: U32}
  max_h{px: U32}
  align{a: Align}
  justify{j: Justify}
  self{a: Align}
  wrap_rows{}

type SkinSet is Data:
  bg{col: U32}
  no_bg{}
  border{width: U32, col: U32}
  border_on{width: U32, col: U32, sides: Sides}
  border_col{col: U32}
  radius{px: U32}
  opacity{alpha: U32}
  ring{width: U32, col: U32, offset: U32}
  no_ring{}
  clip{}
  shadow{}

type InkSet is Data:
  face{f: Face.Face}
  size{px: U32}
  color{col: U32}
  line{l: Leading}
  wrapping{w: Wrap}
  talign{a: TextAlign}

# What a state changes: the box's skin and ink, as edits over its own.
type Over is Data:
  Over{skin: List<&2, SkinSet>, ink: List<&2, InkSet>}

# The four states the native side tracks for a box. When several hold they apply in this order, each
# over the one before: hover, press, focus, disabled.
type States is Data:
  States{hover: Over, press: Over, focus: Over, disabled: Over}

# One state's edits, as a component writes them.
type When is Data:
  on_hover{skin: List<&2, SkinSet>, ink: List<&2, InkSet>}
  on_press{skin: List<&2, SkinSet>, ink: List<&2, InkSet>}
  on_focus{skin: List<&2, SkinSet>, ink: List<&2, InkSet>}
  on_disabled{skin: List<&2, SkinSet>, ink: List<&2, InkSet>}

# ---------- Look ----------

# A box's whole native style: where it goes, how it is painted, the ink its text inherits, and what
# changes in each state.
type Look is Data:
  Look.of{lay: Lay, skin: Skin, ink: Ink, states: States}

# ---------- Anchor: where a layer sits ----------

# One edge of the window: left free, or `px` in from it.
type Edge is Data:
  free{}
  inset{px: U32}

# - window: placed against the window's edges, each free or inset. An axis with both edges set
#   stretches between them; with one, the layer sits against it; with none, it is centered (a toast
#   is window{free, free, inset{24}, free}; a panel sliding in from the right is
#   window{inset{0}, inset{0}, inset{0}, free} with a fixed width).
# - below / above: under or over the box of the node with that id (a `mark`, `field` or `scroll`),
#   `gap` pixels away, lined up with it: start (left edges), end (right edges), center, or stretch (as
#   wide as it). If no node on the screen has that id, the layer is not drawn.
type Anchor is Data:
  window{top: Edge, right: Edge, bottom: Edge, left: Edge}
  below{id: U32, align: Align, gap: U32}
  above{id: U32, align: Align, gap: U32}

# ---------- The tree ----------

# A paragraph's inline piece. `plain` is text in the paragraph's own ink. `span` is a piece with its
# web identity (tag and attributes: <strong>, <em>, <code>, <a href>, or a button with `Web.on`) and
# its native look: ink edits over the paragraph's, and a skin for a chip behind it (inline code's
# background and corners; `skin([])` for none). A span with a click among its attributes is a link
# the native side hit-tests like a button.
type Span<-Ev: Data> is Data:
  plain{text: String}
  span{tag: String, attrs: List<&2, Web.Attr<Ev>>, ink: List<&2, InkSet>, chip: Skin, text: String}

# Which way a scroll area moves.
type Axis is Data:
  vertical{}
  horizontal{}
  both{}

# A screen.
# - text: plain text in the ink it inherits.
# - el: a box of children.
# - flow: a paragraph: its spans wrap as one text.
# - icon: a Lucide icon by its id ("check", "arrow-up"), drawn in its ink's color, as big as its look's
#   width and height.
# - field: a text field. `id` is its native id (focus, caret), `value` what it holds, `hint` what it
#   shows when empty (the placeholder), `lines` 1 for one line, or how many lines it grows to before
#   it scrolls (a composer).
# - scroll: a viewport over its children, moving along `axis`. `id` keeps its offset between frames;
#   `stick` keeps it at the end while the content grows (a chat).
# - layer: `kid` drawn over the rest, above every layer with a smaller z (TOKENS.bend's layer_menu
#   and the others), placed by `at`. It takes no room where it is written.
# - part: a subtree the program gives on demand, `part(st, key)`. Same key and same ver is the same
#   subtree, so its layout and paint are reused: the page raises `ver` whenever what it shows changes.
# - mark: names the box of `kid` with a native id, so a layer can be anchored to it. It adds no box.
type Node<-Ev: Data> is Data:
  text{value: String}
  el{tag: String, attrs: List<&2, Web.Attr<Ev>>, look: Look, kids: List<&2, Node<Ev>>}
  flow{tag: String, attrs: List<&2, Web.Attr<Ev>>, look: Look, spans: List<&2, Span<Ev>>}
  icon{attrs: List<&2, Web.Attr<Ev>>, look: Look, id: String}
  field{tag: String, attrs: List<&2, Web.Attr<Ev>>, look: Look, id: U32, value: String, hint: String, lines: U32}
  scroll{tag: String, attrs: List<&2, Web.Attr<Ev>>, look: Look, id: U32, axis: Axis, stick: Bool, kids: List<&2, Node<Ev>>}
  layer{z: U32, at: Anchor, kid: Node<Ev>}
  part{key: U32, ver: U32}
  mark{id: U32, kid: Node<Ev>}

# ---------- Defaults ----------

def no_pad() -> Pad:
  Pad{0, 0, 0, 0}

def all_sides() -> Sides:
  Sides{True{}, True{}, True{}, True{}}

def no_sides() -> Sides:
  Sides{False{}, False{}, False{}, False{}}

# A column with no gap and no padding, as small as its content, children at the start.
def lay0() -> Lay:
  Lay{col{}, 0, no_pad(), hug{}, hug{}, 0, 0, 0, 0, start{}, pack_start{}, None{}, False{}}

# Nothing painted: no background, no border, square corners, opaque, no ring, no clip, no shadow.
def skin0() -> Skin:
  Skin{clear{}, Border{0, 0, all_sides()}, 0, 255, Ring{0, 0, 0}, False{}, False{}}

# Every part of the ink inherited.
def ink0() -> Ink:
  Ink{inherit{}, inherit{}, inherit{}, inherit{}, inherit{}, inherit{}}

def over0() -> Over:
  Over{[], []}

def states0() -> States:
  States{over0(), over0(), over0(), over0()}

def look0() -> Look:
  Look.of{lay0(), skin0(), ink0(), states0()}

# The ink at the root of a screen: Bend-UI's body text (sans 400, text_md, color_text, leading_ui).
def pen0() -> Pen:
  Pen{Face.regular(), T.text_md(), Paint.hex(T.color_text()), lh_pct{140}, Face.line_px(T.text_md(), 140), wrap{}, text_start{}}

# ---------- Applying edits ----------

def lay.set(l: Lay, +e: LaySet) -> Lay:
  match l:
    case Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}:
      match e:
        case dir{d}:
          Lay{d, g0, p0, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case gap{px}:
          Lay{d0, px, p0, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case pad{t, r, b, f}:
          Lay{d0, g0, Pad{t, r, b, f}, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case pad_all{+px}:
          Lay{d0, g0, Pad{px, px, px, px}, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case pad_xy{+x, +y}:
          Lay{d0, g0, Pad{y, x, y, x}, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case width{z}:
          Lay{d0, g0, p0, z, h0, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case height{z}:
          Lay{d0, g0, p0, w0, z, nw0, xw0, nh0, xh0, al0, j0, s0, r0}
        case min_w{px}:
          Lay{d0, g0, p0, w0, h0, px, xw0, nh0, xh0, al0, j0, s0, r0}
        case max_w{px}:
          Lay{d0, g0, p0, w0, h0, nw0, px, nh0, xh0, al0, j0, s0, r0}
        case min_h{px}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, px, xh0, al0, j0, s0, r0}
        case max_h{px}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, px, al0, j0, s0, r0}
        case align{v}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, xh0, v, j0, s0, r0}
        case justify{v}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, xh0, al0, v, s0, r0}
        case self{v}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, xh0, al0, j0, Some{v}, r0}
        case wrap_rows{}:
          Lay{d0, g0, p0, w0, h0, nw0, xw0, nh0, xh0, al0, j0, s0, True{}}

# The same border in another color: what a focused field does.
def recolor(b: Border, +c: U32) -> Border:
  match b:
    case Border{v, old, sides}:
      Border{v, c, sides}

def skin.set(s: Skin, +e: SkinSet) -> Skin:
  match s:
    case Skin{bg0, bd0, rd0, op0, rg0, cl0, sh0}:
      match e:
        case bg{c}:
          Skin{rgb{c}, bd0, rd0, op0, rg0, cl0, sh0}
        case no_bg{}:
          Skin{clear{}, bd0, rd0, op0, rg0, cl0, sh0}
        case border{v, c}:
          Skin{bg0, Border{v, c, all_sides()}, rd0, op0, rg0, cl0, sh0}
        case border_on{v, c, sides}:
          Skin{bg0, Border{v, c, sides}, rd0, op0, rg0, cl0, sh0}
        case border_col{c}:
          Skin{bg0, recolor(bd0, c), rd0, op0, rg0, cl0, sh0}
        case radius{px}:
          Skin{bg0, bd0, px, op0, rg0, cl0, sh0}
        case opacity{v}:
          Skin{bg0, bd0, rd0, v, rg0, cl0, sh0}
        case ring{v, c, o}:
          Skin{bg0, bd0, rd0, op0, Ring{v, c, o}, cl0, sh0}
        case no_ring{}:
          Skin{bg0, bd0, rd0, op0, Ring{0, 0, 0}, cl0, sh0}
        case clip{}:
          Skin{bg0, bd0, rd0, op0, rg0, True{}, sh0}
        case shadow{}:
          Skin{bg0, bd0, rd0, op0, rg0, cl0, True{}}

def ink.set(i: Ink, +e: InkSet) -> Ink:
  match i:
    case Ink{f0, z0, c0, l0, w0, a0}:
      match e:
        case face{f}:
          Ink{own{f}, z0, c0, l0, w0, a0}
        case size{px}:
          Ink{f0, own{px}, c0, l0, w0, a0}
        case color{c}:
          Ink{f0, z0, own{c}, l0, w0, a0}
        case line{v}:
          Ink{f0, z0, c0, own{v}, w0, a0}
        case wrapping{v}:
          Ink{f0, z0, c0, l0, own{v}, a0}
        case talign{v}:
          Ink{f0, z0, c0, l0, w0, own{v}}

def lay.all(+es: List<&2, LaySet>, l: Lay) -> Lay:
  match es:
    case Nil{}:
      l
    case Con{e, rest}:
      lay.all(rest, lay.set(l, e))

# A skin with edits applied in order, each over the one before: what a state does to a box's skin.
def skin.all(+es: List<&2, SkinSet>, s: Skin) -> Skin:
  match es:
    case Nil{}:
      s
    case Con{e, rest}:
      skin.all(rest, skin.set(s, e))

# An ink with edits applied in order: what a state does to a box's ink.
def ink.all(+es: List<&2, InkSet>, i: Ink) -> Ink:
  match es:
    case Nil{}:
      i
    case Con{e, rest}:
      ink.all(rest, ink.set(i, e))

# `lay0()` with edits: lay([dir{row{}}, gap{4}, align{center{}}]).
def lay(+es: List<&2, LaySet>) -> Lay:
  lay.all(es, lay0())

def skin(+es: List<&2, SkinSet>) -> Skin:
  skin.all(es, skin0())

def ink(+es: List<&2, InkSet>) -> Ink:
  ink.all(es, ink0())

def states.set(s: States, +w: When) -> States:
  match s:
    case States{hover, press, focus, disabled}:
      match w:
        case on_hover{sk, ik}:
          States{Over{sk, ik}, press, focus, disabled}
        case on_press{sk, ik}:
          States{hover, Over{sk, ik}, focus, disabled}
        case on_focus{sk, ik}:
          States{hover, press, Over{sk, ik}, disabled}
        case on_disabled{sk, ik}:
          States{hover, press, focus, Over{sk, ik}}

def states.all(+ws: List<&2, When>, s: States) -> States:
  match ws:
    case Nil{}:
      s
    case Con{w, rest}:
      states.all(rest, states.set(s, w))

# A whole look from its edits: look([gap{4}], [bg{c}], [size{12}], [on_hover{[bg{h}], []}]).
def look(+ls: List<&2, LaySet>, +ss: List<&2, SkinSet>, +ks: List<&2, InkSet>, +ws: List<&2, When>) -> Look:
  Look.of{lay(ls), skin(ss), ink(ks), states.all(ws, states0())}

# ---------- Resolving ink ----------

def inh(-A: Data, +i: Inh<A>, +up: A) -> A:
  match i:
    case inherit{}:
      up
    case own{v}:
      v

def leading_px(+l: Leading, +sz: U32) -> U32:
  match l:
    case lh_px{px}:
      px
    case lh_pct{pct}:
      Face.line_px(sz, pct)

# The pen inside a box: the parent's pen with the box's ink over it. An inherited leading in percent
# is worked out again against the size in force here, as CSS does with a unitless line-height.
def pen(+up: Pen, +i: Ink) -> Pen:
  Pen{uf, us, uc, ul, ulpx, uw, ua} = up
  Ink{f, s, c, l, w, a} = i
  +px = inh(U32, s, us)
  +lead = inh(Leading, l, ul)
  Pen{inh(Face.Face, f, uf), px, inh(U32, c, uc), lead, leading_px(lead, px), inh(Wrap, w, uw), inh(TextAlign, a, ua)}

# ---------- Small builders ----------

# A box: View.box(Ev, "div", [Web.attr{"class", "panel"}], look, kids).
def box(-Ev: Data, +tag: String, +attrs: List<&2, Web.Attr<Ev>>, +lk: Look, +kids: List<&2, Node<Ev>>) -> Node<Ev>:
  el{tag, attrs, lk, kids}

# A bold span (<strong>) at semibold.
def bold(-Ev: Data, +s: String) -> Span<Ev>:
  span{"strong", [], [face{Face.semibold()}], skin0(), s}

# The edits land where they say and leave the rest as the defaults.
def _assert_lay() -> {lay([dir{row{}}, gap{4}, pad_xy{12, 0}]) == Lay{row{}, 4, Pad{0, 12, 0, 12}, hug{}, hug{}, 0, 0, 0, 0, start{}, pack_start{}, None{}, False{}} : Lay}:
  {==}

# A focused field's state recolors its border and keeps its width and sides.
def _assert_state() -> {skin.all([border_col{255}], skin([border{1, 0}])) == Skin{clear{}, Border{1, 255, all_sides()}, 0, 255, Ring{0, 0, 0}, False{}, False{}} : Skin}:
  {==}

# A child that only changes the size keeps the parent's leading in percent: 140 of 15 is 21.
def _assert_pen() -> {pen(pen0(), ink([size{15}])) == Pen{Face.regular(), 15, Paint.hex(T.color_text()), lh_pct{140}, 21, wrap{}, text_start{}} : Pen}:
  {==}
