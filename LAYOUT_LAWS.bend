# Laws of the native layout (LAYOUT.bend) on small trees. Most lay a tree out with `trace` on and
# compare its dump: one line per box, `x y w h label`, back to front (a box before what is in it),
# from the root's corner. Boxes are `div` (the tree's boxes), `i` and `b` (fixed leaves), `text` and
# `| ...` (a text and its lines). The pen is Bend-UI's body (13 px, lines of 18 px); in the stroke font
# "Save" is 26 px wide and "AAA BBB CCC" 85.
import Base
import ./Web.bend as Web
import ./FACE.bend as Face
import ./PAINT.bend as Paint
import ./VIEW.bend as View
import ./TEXT.bend as Text
import ./IMAP.bend as IMap
import ./LAYOUT.bend as Layout
import ./GLYPH.bend as Glyph

type Ev is Data:
  go{}

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

def hoverable() -> View.Node<Ev>:
  View.el{"card", [], View.look([View.width{View.fix{50}}, View.height{View.fix{20}}], [View.bg{1}], [], [View.on_hover{[View.bg{2}], []}]), []}

# A column: mark #3 (100 by 30), a wide button (100 by 20, a click), then what comes after it (a
# layer below mark #3 covers the button's left part).
def covered(+after: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"col", [], View.look([], [], [], []), [View.mark{3, View.el{"m", [], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), []}}, View.el{"button", [Web.on{Web.click{go{}}}], View.look([View.width{View.fix{100}}, View.height{View.fix{20}}], [], [], []), []}, after]}

def parts.by(+k: U32, +s: U32) -> View.Node<Ev>:
  match k:
    case 7:
      hoverable()
    case 8:
      View.el{"div", [], View.look([View.pad_all{1}], [], [], []), [View.part{9, s}]}
    case 9:
      View.el{"i", [], View.look([View.width{View.fix{(s + 10 : U32)}}, View.height{View.fix{10}}], [], [], []), []}
    case 50:
      View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 7, View.vertical{}, False{}, [View.el{"i", [], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), []}, View.el{"i", [], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), []}]}
    case 60:
      View.el{"r", [], View.look([View.width{View.fix{100}}, View.height{View.fix{s}}], [], [], []), []}
    case 70:
      covered(View.layer{1, View.below{3, View.start{}, 0}, View.el{"i", [], View.look([View.width{View.fix{60}}, View.height{View.fix{40}}], [], [], []), []}})
    case _:
      pick(View.Node<Ev>, (k >= 20 : U32), View.el{"r", [], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), []}, View.el{"p", [], View.look([View.width{View.fix{(k * 10 : U32)}}, View.height{View.fix{s}}], [], [], []), []})

# The parts of these trees: part k is a box 10 k wide and `s` tall (the state is a height); part 7 a
# box with a hover background and no events; part 8 holds part 9 (at ver s), a box s + 10 wide;
# parts 20 and up are rows 100 by 30; part 50 a scroll #7 over two boxes; part 60 a row s tall;
# part 70 a button under a layer (below).
def parts(+s: U32, +k: U32) -> View.Node<Ev>:
  parts.by(k, s)

# The law fonts (FACE.bend: a printable character 499/64 px at 13 px, a space 208/64; ascent 800 and
# descent 200 per 1000: 10 and 3 px at 13 px). Each call costs the checker about a second: an Env
# asks for them once.
def F() -> Face.Fonts:
  Face.law_fonts()

def env.full(+hover: U32, +focus: U32, +caret: U32, +shift: U32, +scrolls: IMap.IMap<&2, Layout.Scrolled>, +exact: Bool) -> Layout.Env:
  Layout.env.of(Text.fbox{F()}, hover, 0, focus, caret, caret, False{}, shift, 0, scrolls, 400, 300, Layout.colors.light(), exact, True{})

def env.with(+hover: U32, +scrolls: IMap.IMap<&2, Layout.Scrolled>) -> Layout.Env:
  env.full(hover, 0, 0, 0, scrolls, False{})

def env() -> Layout.Env:
  env.with(0, IMap.new(&2, Layout.Scrolled))

def run.st(+st: U32, +n: View.Node<Ev>, +e: Layout.Env, +c: Layout.Cache<Ev>) -> Layout.Out<Ev>:
  Layout.layout(~U32, ~Ev, ~parts, st, n, View.pen0(), e, c)

def run(+n: View.Node<Ev>, +e: Layout.Env, +c: Layout.Cache<Ev>) -> Layout.Out<Ev>:
  run.st(5, n, e, c)

def lay(+n: View.Node<Ev>) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, run(n, env(), Layout.cache0(Ev)))

def dump(+n: View.Node<Ev>) -> String:
  Layout.dump(Ev, lay(n))

def wh(+l: Layout.Laid<Ev>) -> U32 & U32:
  (Layout.laid.w(Ev, l), Layout.laid.h(Ev, l))

def box(+ls: List<&2, View.LaySet>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.el{"div", [], View.look(ls, [], [], []), kids}

def fixed(+w: U32, +h: U32) -> View.Node<Ev>:
  View.el{"i", [], View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [], [], []), []}

def filled(+k: U32) -> View.Node<Ev>:
  View.el{"i", [], View.look([View.width{View.fill{k}}, View.height{View.fix{10}}], [], [], []), []}

# A button as ui.css's .btn: a row 32 tall, 12 + 1 (border) of padding on each side, its label
# centered; a hover background.
def button() -> View.Node<Ev>:
  View.mark{1, View.el{"button", [Web.on{Web.click{go{}}}],
    View.look([View.dir{View.row{}}, View.height{View.fix{32}}, View.pad_xy{13, 0}, View.align{View.center{}}],
      [View.bg{16777215}, View.border{1, 0}, View.radius{6}], [], [View.on_hover{[View.bg{255}], []}]),
    [View.text{"Save"}]}}

# The color of the first run of text anywhere in a display list (0: none).
def first_ink(items: List<&2, Paint.Item>) -> U32:
  match items:
    case Nil{}:
      0
    case Con{Paint.Glyphs{c, a, ms}, rest}:
      c
    case Con{Paint.Clip{x, y, w, h, r, inner}, rest}:
      U32.max(first_ink(inner), first_ink(rest))
    case Con{Paint.Offset{x, y, inner}, rest}:
      U32.max(first_ink(inner), first_ink(rest))
    case Con{i, rest}:
      first_ink(rest)

def first_fill(items: List<&2, Paint.Item>) -> U32:
  match items:
    case Con{Paint.Fill{x, y, w, h, r, c, a}, rest}:
      c
    case Con{i, rest}:
      first_fill(rest)
    case Nil{}:
      0

def labels(xs: List<&2, Layout.Abs<Ev>>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{Layout.Abs{x, y, w, h, what}, rest}:
      Layout.what.label(Ev, what) <> labels(rest)

def scrolled() -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 7, View.vertical{}, True{}, [fixed(100, 30), fixed(100, 30), fixed(100, 30)]}

def stuck() -> IMap.IMap<&2, Layout.Scrolled>:
  IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 7, Layout.Scrolled{0, 0, True{}})

def moved() -> IMap.IMap<&2, Layout.Scrolled>:
  IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 7, Layout.Scrolled{0, 25, False{}})

def parted(+v: U32) -> View.Node<Ev>:
  box([View.gap{2}], [View.part{3, v}, View.part{4, 1}])

def warm() -> Layout.Cache<Ev>:
  Layout.out.cache(Ev, run(parted(1), env(), Layout.cache0(Ev)))

def misses(+n: View.Node<Ev>, +c: Layout.Cache<Ev>) -> U32:
  Layout.out.misses(Ev, run(n, env(), c))

# A cache whose entry for part 3 holds a Laid no layout makes: what comes out is what the cache held.
def fake() -> Layout.Laid<Ev>:
  Layout.Laid{30, 5, Nil{}, [Layout.Box{0, 0, 30, 5, Layout.node{"from the cache"}}], Nil{}, Nil{}, Layout.Rk0{}, Nil{}}

def plant.entry(+m: Maybe<&2, Layout.Entry<Ev>>, +pa: IMap.IMap<&2, Layout.Entry<Ev>>) -> IMap.IMap<&2, Layout.Entry<Ev>>:
  match m:
    case Some{Layout.Entry{v, p, mid, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}}:
      IMap.set(&2, Layout.Entry<Ev>, pa, 3, Layout.Entry{v, p, mid, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, fake()})
    case None{}:
      pa

def planted(+c: Layout.Cache<Ev>) -> Layout.Cache<Ev>:
  match c:
    case Layout.Cache{g, +pa, pn, gl}:
      Layout.Cache{g, plant.entry(IMap.find.go(Layout.Entry<Ev>, IMap.path(3), pa), pa), pn, gl}

# ---------- Boxes ----------

# LAW: a button like .btn is 32 high and as wide as its label plus 26 (12 + 1 on each side).
law button_is_label_plus_26:
  {wh(lay(button())) == ((Text.px_up(Face.width64(F(), Face.regular(), 13, "Save")) + 26 : U32), 32) : U32 & U32}

# LAW: a row of [fix 100, fill 1, fill 2] in 400 gives 100, 100, 200.
law row_fix_and_fills:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{400}}], [fixed(100, 10), filled(1), filled(2)])) == "size 400x10\n0 0 400 10 div\n0 0 100 10 i\n100 0 100 10 i\n200 0 200 10 i" : String}

# LAW: shares round down and the pixel left goes to the first fill: 301 by 1:2 is 101 and 200.
law remainder_goes_to_the_first_fill:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{301}}], [filled(1), filled(2)])) == "size 301x10\n0 0 301 10 div\n0 0 101 10 i\n101 0 200 10 i" : String}

# LAW: a column is as tall as its children, its gaps and its padding: 10 + 20 + 30 + 2 * 8 + 2 * 5.
law column_height_is_the_sum:
  {dump(box([View.gap{8}, View.pad_all{5}], [fixed(50, 10), fixed(50, 20), fixed(50, 30)])) == "size 60x86\n0 0 60 86 div\n5 5 50 10 i\n5 23 50 20 i\n5 51 50 30 i" : String}

# LAW: align center and end place a child on the cross axis.
law align_center:
  {dump(box([View.width{View.fix{100}}, View.align{View.center{}}], [fixed(20, 10)])) == "size 100x10\n0 0 100 10 div\n40 0 20 10 i" : String}

law align_end:
  {dump(box([View.width{View.fix{100}}, View.align{View.end{}}], [fixed(20, 10)])) == "size 100x10\n0 0 100 10 div\n80 0 20 10 i" : String}

# LAW: justify center, end and between place children on the main axis (gap 10, 20 + 20 in 100).
law justify_center:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{100}}, View.gap{10}, View.justify{View.pack_center{}}], [fixed(20, 10), fixed(20, 10)])) == "size 100x10\n0 0 100 10 div\n25 0 20 10 i\n55 0 20 10 i" : String}

law justify_end:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{100}}, View.gap{10}, View.justify{View.pack_end{}}], [fixed(20, 10), fixed(20, 10)])) == "size 100x10\n0 0 100 10 div\n50 0 20 10 i\n80 0 20 10 i" : String}

law justify_between:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{100}}, View.gap{10}, View.justify{View.between{}}], [fixed(20, 10), fixed(20, 10)])) == "size 100x10\n0 0 100 10 div\n0 0 20 10 i\n80 0 20 10 i" : String}

# LAW: a column of known height justifies on y.
law column_justify_end:
  {dump(box([View.height{View.fix{100}}, View.justify{View.pack_end{}}], [fixed(10, 10)])) == "size 10x100\n0 0 10 100 div\n0 90 10 10 i" : String}

# LAW: `self` overrides the parent's align for one child.
law self_overrides_align:
  {dump(box([View.width{View.fix{100}}], [fixed(20, 10), View.el{"b", [], View.look([View.width{View.fix{20}}, View.height{View.fix{10}}, View.self{View.end{}}], [], [], []), []}])) == "size 100x20\n0 0 100 20 div\n0 0 20 10 i\n80 10 20 10 b" : String}

# LAW: max_w clamps a fill (150 of 400), min_w and min_h raise a fixed box (50 to 120, 5 to 12).
law min_and_max_clamp:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{400}}], [View.el{"i", [], View.look([View.width{View.fill{1}}, View.max_w{150}, View.height{View.fix{10}}], [], [], []), []}, View.el{"b", [], View.look([View.width{View.fix{50}}, View.min_w{120}, View.height{View.fix{5}}, View.min_h{12}], [], [], []), []}])) == "size 400x12\n0 0 400 12 div\n0 0 150 10 i\n150 0 120 12 b" : String}

# LAW: a hug text is as wide as its line when it fits (85 + 2 * 4).
law hug_text_fits:
  {dump(box([View.pad_all{4}], [View.text{"AAA BBB CCC"}])) == "size 85x26\n0 0 85 26 div\n4 4 77 18 text\n4 4 77 18 | AAA BBB CCC" : String}

# LAW: in less room it wraps at the room's width and its box grows by whole lines (one line of 18).
law hug_text_wraps_by_whole_lines:
  {dump(box([View.width{View.fix{70}}, View.pad_all{4}], [View.text{"AAA BBB CCC"}])) == "size 70x44\n0 0 70 44 div\n4 4 62 36 text\n4 4 51 18 | AAA BBB \n4 22 24 18 | CCC" : String}

# LAW: a wrapping row starts a new line when the next child does not fit, the gap between lines too.
law wrapping_row_breaks:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{100}}, View.gap{10}, View.wrap_rows{}], [fixed(40, 10), fixed(40, 10), fixed(40, 10)])) == "size 100x30\n0 0 100 30 div\n0 0 40 10 i\n50 0 40 10 i\n0 20 40 10 i" : String}

# LAW: a stack lays its children over each other, as big as the biggest.
law stack_overlays:
  {dump(box([View.dir{View.stack{}}], [fixed(50, 20), fixed(30, 40)])) == "size 50x40\n0 0 50 40 div\n0 0 50 20 i\n0 0 30 40 i" : String}

law stack_centers_on_both_axes:
  {dump(box([View.dir{View.stack{}}, View.align{View.center{}}], [fixed(50, 20), fixed(30, 40)])) == "size 50x40\n0 0 50 40 div\n0 10 50 20 i\n10 0 30 40 i" : String}

# ---------- Scroll ----------

# LAW: a scroll is as tall as its Lay says (50) and its content as tall as its children (90).
law scroll_content_and_viewport:
  {dump(scrolled()) == "size 100x50\n0 0 100 50 div\n0 0 100 50 scroll #7 content 100x90 at 0,0\n0 0 100 30 i\n0 30 100 30 i\n0 60 100 30 i" : String}

# LAW: an offset moves the content up by it.
law scroll_offset_moves_the_content:
  {Layout.dump(Ev, Layout.out.laid(Ev, run(scrolled(), env.with(0, moved()), Layout.cache0(Ev)))) == "size 100x50\n0 0 100 50 div\n0 0 100 50 scroll #7 content 100x90 at 0,25\n0 -25 100 30 i\n0 5 100 30 i\n0 35 100 30 i" : String}

# LAW: a stuck scroll that sticks is at the end: content - viewport = 40.
law stuck_scroll_is_at_the_end:
  {Layout.dump(Ev, Layout.out.laid(Ev, run(scrolled(), env.with(0, stuck()), Layout.cache0(Ev)))) == "size 100x50\n0 0 100 50 div\n0 0 100 50 scroll #7 content 100x90 at 0,40\n0 -40 100 30 i\n0 -10 100 30 i\n0 20 100 30 i" : String}

# ---------- Layers, states, hits ----------

# LAW: a layer below a mark, lined up at its end, `gap` under it: x = 10 + 100 - 60, y = 10 + 30 + 4.
law layer_below_a_mark_at_its_end:
  {dump(box([View.pad_all{10}], [View.mark{1, fixed(100, 30)}, View.layer{1, View.below{1, View.end{}, 4}, fixed(60, 20)}])) == "size 120x50\n0 0 120 50 div\n10 10 100 30 mark #1\n10 10 100 30 i\n50 44 60 20 cover\n50 44 60 20 i" : String}

# LAW: a hovered node (by its mark's id) is painted with its hover edits, and is not moved.
law hover_paints_and_does_not_move:
  {(first_fill(Layout.laid.items(Ev, Layout.out.laid(Ev, run(button(), env.with(1, IMap.new(&2, Layout.Scrolled)), Layout.cache0(Ev))))), wh(Layout.out.laid(Ev, run(button(), env.with(1, IMap.new(&2, Layout.Scrolled)), Layout.cache0(Ev))))) == (255, wh(lay(button()))) : U32 & (U32 & U32)}

# LAW: what is under a point, front to back: the text's line, the text, the button's hit, the
# button, its mark.
law at_point_lists_front_to_back:
  {labels(Layout.at_point(Ev, lay(button()), 20, 16)) == ["| Save", "text", "hit #1 click", "button", "mark #1"] : List<&2, String>}

# ---------- The cache ----------

# LAW: the first layout places both parts.
law first_layout_places_the_parts:
  {misses(parted(1), Layout.cache0(Ev)) == 2 : U32}

# LAW: with the cache it handed back, the same keys, vers and widths place nothing.
law same_key_ver_width_comes_from_the_cache:
  {misses(parted(1), warm()) == 0 : U32}

# LAW: a part whose ver changed is placed again, the other is not.
law a_new_ver_is_placed_again:
  {misses(parted(2), warm()) == 1 : U32}

# LAW: what a reused part shows is exactly the Laid the cache holds (here one no layout makes).
law the_cached_laid_is_used_as_it_is:
  {Layout.dump(Ev, Layout.out.laid(Ev, run(parted(1), env(), planted(warm())))) == "size 40x12\n0 0 40 12 div\n0 0 30 5 from the cache\n0 7 40 5 p" : String}

# LAW: given another width, a part is placed again.
law a_new_width_is_placed_again:
  {misses(box([View.width{View.fix{300}}, View.align{View.stretch{}}], [View.part{3, 1}]), Layout.out.cache(Ev, run(box([View.width{View.fix{200}}, View.align{View.stretch{}}], [View.part{3, 1}]), env(), Layout.cache0(Ev)))) == 1 : U32}

# A scroll 20 tall over six parts 5 tall (60 wide down to 10): its content is 30 tall.
def pscroll() -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{20}}], [], [], []), 7, View.vertical{}, False{}, [View.part{1, 1}, View.part{2, 1}, View.part{3, 1}, View.part{4, 1}, View.part{5, 1}, View.part{6, 1}]}

def scrolled_warm() -> Layout.Out<Ev>:
  run(pscroll(), env.with(0, moved()), Layout.out.cache(Ev, run(pscroll(), env(), Layout.cache0(Ev))))

# LAW: when only the offset changes, no part is placed again and the content moves, the offset
# clamped to content - viewport (25 asked, 10 at most).
law offset_only_places_nothing_and_moves:
  {(Layout.out.misses(Ev, scrolled_warm()), Layout.dump(Ev, Layout.out.laid(Ev, scrolled_warm()))) == (0, "size 100x20\n0 0 100 20 div\n0 0 100 20 scroll #7 content 100x30 at 0,10\n0 -10 10 5 p\n0 -5 20 5 p\n0 0 30 5 p\n0 5 40 5 p\n0 10 50 5 p\n0 15 60 5 p") : U32 & String}

# ---------- A: what a cached part depends on ----------

def hov(+id: U32) -> Layout.Env:
  env.with(id, IMap.new(&2, Layout.Scrolled))

def fill.of(+o: Layout.Out<Ev>) -> U32:
  first_fill(Layout.laid.items(Ev, Layout.out.laid(Ev, o)))

# LAW: a part right inside a mark takes the mark's id: hovering the mark repaints the cached part.
law mark_around_a_part_hovers:
  {fill.of(run(View.mark{5, View.part{7, 1}}, hov(5), Layout.out.cache(Ev, run(View.mark{5, View.part{7, 1}}, hov(0), Layout.cache0(Ev))))) == 2 : U32}

# LAW: the mark's id around a cached part is part of what it was measured with: a new id is seen.
law a_new_mark_id_around_a_part_is_seen:
  {fill.of(run(View.mark{6, View.part{7, 1}}, hov(6), Layout.out.cache(Ev, run(View.mark{5, View.part{7, 1}}, hov(0), Layout.cache0(Ev))))) == 2 : U32}

# LAW: a part holding a part checks the inner part's ver when it is reused: the inner one changed
# (ver 1 -> 30, 11 -> 40 wide) under an outer part whose ver did not.
law inner_part_versions_are_checked:
  {Layout.dump(Ev, Layout.out.laid(Ev, run.st(30, box([], [View.part{8, 1}]), env(), Layout.out.cache(Ev, run.st(1, box([], [View.part{8, 1}]), env(), Layout.cache0(Ev)))))) == "size 42x12\n0 0 42 12 div\n0 0 42 12 div\n1 1 40 10 i" : String}

def rowscroll(+g: U32, +a: View.Align) -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{120}}, View.height{View.fix{50}}, View.gap{g}, View.align{a}], [], [], []), 7, View.vertical{}, False{}, [View.part{20, 1}, View.part{21, 1}]}

# LAW: a scroll of parts reads its own look every time: a new gap and align with the rows cached.
law a_restyled_scroll_of_parts_is_seen:
  {Layout.dump(Ev, Layout.out.laid(Ev, run(rowscroll(10, View.end{}), env(), Layout.out.cache(Ev, run(rowscroll(0, View.start{}), env(), Layout.cache0(Ev)))))) == "size 120x50\n0 0 120 50 div\n0 0 120 50 scroll #7 content 120x70 at 0,0\n20 0 100 30 r\n20 40 100 30 r" : String}

# ---------- C: hits and limits ----------

def labels.at(+n: View.Node<Ev>, +x: U32, +y: U32) -> List<&2, String>:
  labels(Layout.at_point(Ev, lay(n), x, y))

# LAW: a disabled field has no spot (only its trace box shows here); a disabled flow's link neither.
law disabled_field_is_not_hit:
  {labels.at(View.field{"input", [Web.attr{"disabled", ""}, Web.on{Web.input{go{}}}], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), 3, "abc", "", 1}, 50, 15) == ["input"] : List<&2, String>}

law disabled_flow_link_is_not_hit:
  {labels.at(View.flow{"p", [Web.attr{"aria-disabled", "true"}], View.look([], [], [], []), [View.plain{"see "}, View.span{"a", [Web.on{Web.click{go{}}}], [], View.skin0(), "LINK"}]}, 40, 9) == ["| see LINK", "p"] : List<&2, String>}

# LAW: a negative offset (a wrapped U32) clamps to 0, not to the end.
law negative_offset_clamps_to_zero:
  {Layout.dump(Ev, Layout.out.laid(Ev, run(scrolled(), env.with(0, IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 7, Layout.Scrolled{0, Paint.neg(5), False{}})), Layout.cache0(Ev)))) == "size 100x50\n0 0 100 50 div\n0 0 100 50 scroll #7 content 100x90 at 0,0\n0 0 100 30 i\n0 30 100 30 i\n0 60 100 30 i" : String}

def clipper() -> View.Node<Ev>:
  View.el{"clipper", [], View.look([View.width{View.fix{50}}, View.height{View.fix{20}}], [View.clip{}, View.border{2, 0}], [], []), [View.el{"wide", [Web.on{Web.click{go{}}}], View.look([View.width{View.fix{200}}, View.height{View.fix{20}}], [], [], []), []}]}

# LAW: a clipped box's children are hit where they are painted: inside the box less its border.
law clipped_hits_stop_at_the_border:
  {(labels.at(clipper(), 10, 10), labels.at(clipper(), 1, 10)) == (["hit click", "wide", "clipper"], ["clipper"]) : List<&2, String> & List<&2, String>}

# LAW: a centered or end-aligned line wider than its box starts at the box's start.
law an_overflowing_line_starts_at_the_start:
  {dump(View.el{"div", [], View.look([View.width{View.fix{20}}], [], [View.talign{View.text_end{}}], []), [View.text{"AAAAAA"}]}) == "size 20x18\n0 0 20 18 div\n0 0 20 18 text\n0 0 47 18 | AAAAAA" : String}

# LAW: fill{0} takes a share like fill{1}.
law fill_zero_is_fill_one:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{300}}], [filled(0), filled(1)])) == "size 300x10\n0 0 300 10 div\n0 0 150 10 i\n150 0 150 10 i" : String}

# ---------- D: menus, colors, filling ----------

# LAW: a menu below a box near the window's bottom opens above it (the window is 300 tall: 16 px under
# the box, 246 above), and keeps the 4 px margin from the window's left side.
law menu_opens_up_when_there_is_no_room_below:
  {dump(box([], [fixed(10, 250), View.mark{1, fixed(100, 30)}, View.layer{1, View.below{1, View.start{}, 4}, fixed(60, 40)}])) == "size 100x280\n0 0 100 280 div\n0 0 10 250 i\n0 250 100 30 mark #1\n0 250 100 30 i\n4 206 60 40 cover\n4 206 60 40 i" : String}

# LAW: a menu that would pass the window's right side is moved left, 4 px from it: 400 - 160 - 4.
law menu_stays_inside_the_window:
  {dump(box([View.dir{View.row{}}, View.width{View.fix{400}}, View.justify{View.pack_end{}}], [View.mark{1, fixed(100, 30)}, View.layer{1, View.below{1, View.start{}, 4}, fixed(160, 20)}])) == "size 400x30\n0 0 400 30 div\n300 0 100 30 mark #1\n300 0 100 30 i\n236 34 160 20 cover\n236 34 160 20 i" : String}

# LAW: a layer anchored to a mark scrolled out of its scroll is not drawn (`find` says it does not show).
law a_layer_on_a_scrolled_out_mark_is_not_drawn:
  {dump(box([], [View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 7, View.vertical{}, False{}, [fixed(100, 80), View.mark{9, fixed(100, 20)}]}, View.layer{1, View.below{9, View.start{}, 0}, fixed(60, 20)}])) == "size 100x50\n0 0 100 50 div\n0 0 100 50 div\n0 0 100 50 scroll #7 content 100x100 at 0,0\n0 0 100 80 i\n0 80 100 20 mark #9\n0 80 100 20 i" : String}

# LAW: a field's hint is set in the hint color the caller gives (here 123, a dark theme's, say).
law hint_color_comes_from_the_caller:
  {first_ink(Layout.laid.items(Ev, Layout.out.laid(Ev, run(View.field{"input", [], View.look([View.width{View.fix{100}}, View.height{View.fix{30}}], [], [], []), 3, "", "HINT", 1}, Layout.env.of(Text.fbox{F()}, 0, 0, 0, 0, 0, False{}, 0, 0, IMap.new(&2, Layout.Scrolled), 400, 300, Layout.Colors{0, 123, 0, 64}, False{}, False{}), Layout.cache0(Ev))))) == 123 : U32}

# LAW: a column child with a fill width, or a hug width that stretches, takes the column's content
# width; a column that hugs is as wide as its widest child, so they take that (60).
law fill_and_stretch_take_the_content_width:
  {(dump(box([], [fixed(60, 10), filled(1)])), dump(box([View.align{View.stretch{}}], [fixed(60, 10), box([], [fixed(20, 10)])]))) == ("size 60x20\n0 0 60 20 div\n0 0 60 10 i\n0 10 60 10 i", "size 60x20\n0 0 60 20 div\n0 0 60 10 i\n0 10 60 10 div\n0 10 20 10 i") : String & String}

# ---------- F: what the stage reads ----------

def so.list(xs: List<&2, Layout.ScrollOut>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{Layout.ScrollOut{id, vw, vh, cw, ch, ox, oy, dy}, rest}:
      [id, vw, vh, cw, ch, ox, oy, dy]

# LAW: Out says, per scroll, its viewport, its content and the offset used (clamped).
law out_reports_each_scroll:
  {so.list(Layout.out.scrolls(Ev, run(scrolled(), env.with(0, moved()), Layout.cache0(Ev)))) == [7, 100, 50, 100, 90, 0, 25, 0] : List<&2, U32>}

def longfield() -> View.Node<Ev>:
  View.field{"input", [], View.look([View.width{View.fix{40}}], [], [], []), 2, "AAAAAAAAAA", "", 1}

def shift.at(+caret: U32, +shift: U32) -> U32:
  Layout.out.shift_x(Ev, run(longfield(), env.full(0, 2, caret, shift, IMap.new(&2, Layout.Scrolled), False{}), Layout.cache0(Ev)))

# LAW: a one-line field shifts its text just enough for the caret at its end (after 10 characters the
# caret is at 78 px; a 1 px caret in 40: 79 - 40 = 39); moving the caret back one keeps that shift
# (the stage hands it back), and a caret before the shift pulls it back to the caret (16).
law field_shift_is_kept:
  {(shift.at(10, 0), shift.at(9, 39), shift.at(2, 39)) == (39, 39, 16) : U32 & (U32 & U32)}

# ---------- Virtual scrolls ----------

def vrows(+exact: Bool) -> Layout.Out<Ev>:
  run(View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 7, View.vertical{}, False{}, [View.part{20, 1}, View.part{21, 1}, View.part{22, 1}, View.part{23, 1}, View.part{24, 1}, View.part{25, 1}, View.part{26, 1}, View.part{27, 1}]}, env.full(0, 0, 0, 0, IMap.new(&2, Layout.Scrolled), exact), Layout.cache0(Ev))

# LAW: a scroll of parts places only the rows in view (and 64 px beyond): 4 of 8 here; the others
# count by the estimate, the average of the rows measured so far (30, found in the same call), so the
# content is 8 * 30 tall, as with `exact`, where every row is placed.
law virtual_scroll_places_the_rows_in_view:
  {(Layout.out.misses(Ev, vrows(False{})), so.list(Layout.out.scrolls(Ev, vrows(False{}))), so.list(Layout.out.scrolls(Ev, vrows(True{})))) == (4, [7, 100, 50, 100, 240, 0, 0, 0], [7, 100, 50, 100, 240, 0, 0, 0]) : U32 & (List<&2, U32> & List<&2, U32>)}

# ---------- What a part reused whole reports, anchoring, rows by key ----------

def so.ids(xs: List<&2, Layout.ScrollOut>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{Layout.ScrollOut{id, vw, vh, cw, ch, ox, oy, dy}, rest}:
      id <> so.ids(rest)

# LAW: a part reused whole (nothing placed) still reports the scroll inside it.
law a_reused_part_reports_its_scrolls:
  {(Layout.out.misses(Ev, run(View.part{50, 1}, env(), Layout.out.cache(Ev, run(View.part{50, 1}, env(), Layout.cache0(Ev))))), so.ids(Layout.out.scrolls(Ev, run(View.part{50, 1}, env(), Layout.out.cache(Ev, run(View.part{50, 1}, env(), Layout.cache0(Ev))))))) == (0, [7]) : U32 & List<&2, U32>}

# Rows, part 60 at ver v (its height is the state), the others at ver 1.
def rows.of(+v: U32, +ks: List<&2, U32>) -> List<&2, View.Node<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      View.part{k, pick(U32, U32.is_eq(k, 60), v, 1)} <> rows.of(v, rest)

# A scroll #8 50 tall over rows: part 60 (as tall as the state, at ver v) then rows 30 tall.
def vanch(+v: U32, +ks: List<&2, U32>) -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 8, View.vertical{}, False{}, rows.of(v, ks)}

def at8(+y: U32) -> Layout.Env:
  env.full(0, 0, 0, 0, IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 8, Layout.Scrolled{0, y, False{}}), True{})

def first.out(+st: U32, +ks: List<&2, U32>) -> Layout.Out<Ev>:
  run.st(st, vanch(1, ks), at8(100), Layout.cache0(Ev))

# LAW: a row above the view grows (part 60, 30 -> 60 tall) while the person does nothing (the stage
# asks the offset used last, 100): the row at the view's top stays where it was on screen, so the
# offset moves by the growth (130; dy 30 says it moved).
law anchoring_keeps_the_row_in_view:
  {so.list(Layout.out.scrolls(Ev, run.st(60, vanch(2, [60, 20, 21, 22, 23, 24, 25, 26, 27]), at8(100), Layout.out.cache(Ev, first.out(30, [60, 20, 21, 22, 23, 24, 25, 26, 27]))))) == [8, 100, 50, 100, 300, 0, 130, 30] : List<&2, U32>}

# LAW: rows are found by key: a row inserted at the start is the only one placed, and the rows in view
# stay where they were (the offset moves by its 30 px).
law rows_are_matched_by_key:
  {(Layout.out.misses(Ev, run.st(30, vanch(1, [28, 20, 21, 22, 23, 24, 25, 26, 27]), at8(100), Layout.out.cache(Ev, first.out(30, [20, 21, 22, 23, 24, 25, 26, 27])))), so.list(Layout.out.scrolls(Ev, run.st(30, vanch(1, [28, 20, 21, 22, 23, 24, 25, 26, 27]), at8(100), Layout.out.cache(Ev, first.out(30, [20, 21, 22, 23, 24, 25, 26, 27])))))) == (1, [8, 100, 50, 100, 270, 0, 130, 30]) : U32 & List<&2, U32>}

# ---------- Menus above, hug scrolls, focus, alpha ----------

# LAW: a layer `above` a box stays above even without room there (as ui.js keeps a menu--up up).
law above_does_not_flip:
  {dump(box([], [View.mark{1, fixed(100, 30)}, View.layer{1, View.above{1, View.start{}, 4}, fixed(60, 40)}])) == "size 100x30\n0 0 100 30 div\n0 0 100 30 mark #1\n0 0 100 30 i\n4 -44 60 40 cover\n4 -44 60 40 i" : String}

# LAW: a vertical scroll whose width hugs takes the room it is given (it has no content width).
law a_hug_scroll_fills:
  {wh(lay(box([View.width{View.fix{200}}], [View.scroll{"div", [], View.look([View.height{View.fix{20}}], [], [], []), 9, View.vertical{}, False{}, [fixed(50, 10)]}]))) == (200, 20) : U32 & U32}

def btn(+id: U32, +off: Bool) -> View.Node<Ev>:
  View.mark{id, View.el{"button", pick(List<&2, Web.Attr<Ev>>, off, [Web.attr{"disabled", ""}, Web.on{Web.click{go{}}}], [Web.on{Web.click{go{}}}]), View.look([View.width{View.fix{20}}, View.height{View.fix{20}}], [], [], []), []}}

# LAW: the focus order: the front layer's ids first, then the tree's in the order it is written
# (field 2, then button 1); a disabled button (3) is not in it.
law focus_order:
  {Layout.out.focus(Ev, run(box([], [View.field{"input", [Web.on{Web.input{go{}}}], View.look([View.width{View.fix{50}}, View.height{View.fix{20}}], [], [], []), 2, "", "", 1}, btn(1, False{}), btn(3, True{}), View.layer{1, View.window{View.inset{0}, View.free{}, View.free{}, View.inset{0}}, btn(5, False{})}]), env(), Layout.cache0(Ev))) == [5, 2, 1] : List<&2, U32>}

def first.alpha(items: List<&2, Paint.Item>) -> U32:
  match items:
    case Nil{}:
      0
    case Con{Paint.Glyphs{c, a, ms}, rest}:
      a
    case Con{Paint.InkA{ss, a}, rest}:
      a
    case Con{Paint.Clip{x, y, w, h, r, inner}, rest}:
      U32.max(first.alpha(inner), first.alpha(rest))
    case Con{Paint.Offset{x, y, inner}, rest}:
      U32.max(first.alpha(inner), first.alpha(rest))
    case Con{i, rest}:
      first.alpha(rest)

def faded(+kid: View.Node<Ev>) -> View.Node<Ev>:
  View.el{"div", [], View.look([], [View.opacity{128}], [], []), [kid]}

# LAW: a translucent box sets its text, and the icon in it, at its alpha (the run's alpha, not a
# mixed color).
law text_and_icon_take_the_alpha:
  {(first.alpha(Layout.laid.items(Ev, lay(faded(View.text{"A"})))), first.alpha(Layout.laid.items(Ev, lay(faded(View.icon{[], View.look([View.width{View.fix{16}}, View.height{View.fix{16}}], [], [], []), "check"}))))) == (128, 128) : U32 & U32}

# ---------- A layer covers what is behind it; how far paint reaches ----------

# LAW: a button behind a layer's box is not listed at a point inside the box (only the layer's own
# box is), and is listed just outside it (the layer is 60 wide, from x 0, at y 30).
law a_layer_covers_what_is_behind:
  {(labels.at(covered(View.layer{1, View.below{3, View.start{}, 0}, fixed(60, 40)}), 5, 35), labels.at(covered(View.layer{1, View.below{3, View.start{}, 0}, fixed(60, 40)}), 70, 35)) == (["i"], ["hit click", "button", "col"]) : List<&2, String> & List<&2, String>}

# LAW: two layers: inside both, the higher z is listed and the lower one is not; inside only the lower
# one, it is listed and nothing behind it.
law layers_cover_by_z:
  {(labels.at(covered(box([], [View.layer{1, View.below{3, View.start{}, 0}, fixed(60, 40)}, View.layer{2, View.below{3, View.start{}, 0}, View.el{"top", [], View.look([View.width{View.fix{30}}, View.height{View.fix{10}}], [], [], []), []}}])), 5, 32), labels.at(covered(box([], [View.layer{1, View.below{3, View.start{}, 0}, fixed(60, 40)}, View.layer{2, View.below{3, View.start{}, 0}, View.el{"top", [], View.look([View.width{View.fix{30}}, View.height{View.fix{10}}], [], [], []), []}}])), 40, 35)) == (["top"], ["i"]) : List<&2, String> & List<&2, String>}

# LAW: a layer written in a part inside a scroll covers what is behind it too (its box is placed over
# the window, not clipped by the scroll).
law a_layer_in_a_scrolled_part_covers:
  {labels.at(View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{60}}], [], [], []), 7, View.vertical{}, False{}, [View.part{70, 1}]}, 5, 35) == ["i"] : List<&2, String>}

# LAW: paint reaches outside a node's box by its ring (width + offset, own or in a state) and at
# least 2 px for glyph ink.
law reach_of_a_look:
  {(Layout.reach(View.look([], [View.ring{2, 0, 1}], [], [View.on_focus{[View.ring{3, 0, 2}], []}])), Layout.reach(View.look([], [], [], []))) == (5, 2) : U32 & U32}

# ---------- The ground, chips, reach with the fonts ----------

def env.dark() -> Layout.Env:
  Layout.env.of(Text.fbox{Face.on_dark(F())}, 0, 0, 0, 0, 0, False{}, 0, 0, IMap.new(&2, Layout.Scrolled), 400, 300, Layout.colors.light(), False{}, True{})

# LAW: the ground is part of what an entry was placed with: a part laid with the fonts on a light
# ground, then with the same fonts on a dark one (the cache carried), is placed again.
law a_new_ground_places_a_part_again:
  {Layout.out.misses(Ev, run(box([], [View.part{20, 1}]), env.dark(), Layout.out.cache(Ev, run(box([], [View.part{20, 1}]), env(), Layout.cache0(Ev))))) == 1 : U32}

type R4 is Data:
  R4{x: U32, y: U32, w: U32, h: U32}

def rect.or(+a: R4, +b: R4) -> R4:
  match a:
    case R4{+x, +y, +w, +h}:
      pick(R4, U32.is_eq(w, 0), b, R4{x, y, w, h})

def r4.t(+r: R4) -> U32 & (U32 & (U32 & U32)):
  match r:
    case R4{x, y, w, h}:
      (x, (y, (w, h)))

# The first fill drawn inside an Offset, anywhere in a display list: its corner (the offsets added),
# width and height.
def chip.rect(items: List<&2, Paint.Item>, +dx: U32, +dy: U32) -> R4:
  match items:
    case Nil{}:
      R4{0, 0, 0, 0}
    case Con{Paint.Offset{+x, +y, Con{Paint.Fill{fx, fy, +w, +h, r, c, a}, ir}}, rest}:
      R4{(dx + x : U32), (dy + y : U32), w, h}
    case Con{Paint.Offset{+x, +y, inner}, rest}:
      rect.or(chip.rect(inner, (dx + x : U32), (dy + y : U32)), chip.rect(rest, dx, dy))
    case Con{i, rest}:
      chip.rect(rest, dx, dy)

def chipped() -> View.Node<Ev>:
  View.flow{"p", [], View.look([], [], [], []), [View.plain{"A "}, View.span{"code", [], [View.size{12}], View.skin([View.bg{5}]), "B"}, View.plain{" C"}]}

# LAW: a chip is drawn as CSS draws an inline background: across its span's text and the span's side
# pads (4 px each, room the text around it keeps: after "A " at 707/64 px, the chip is 4 + 461/64 + 4
# px wide; the flow is 2387/64 px), on the span's own font box (12 px: ascent 10 above the paragraph's
# baseline at 12, descent 2 below).
law a_chip_is_its_span_font_box_and_pads:
  {(r4.t(chip.rect(Layout.laid.items(Ev, lay(chipped())), 0, 0)), wh(lay(chipped()))) == ((11, (2, (16, 12))), (38, 18)) : (U32 & (U32 & (U32 & U32))) & (U32 & U32)}

# LAW: reach with the fonts (the law font: every glyph a 600-unit box at most 800 above the baseline
# and 200 below, per 1000): 13 px text in 18 px lines reaches 2 px outside its box; a ring's width and
# offset count when larger.
law reach_with_the_fonts:
  {(Layout.reach.pen(Text.fbox{F()}, View.pen0(), View.look([], [], [], [])), Layout.reach.pen(Text.fbox{F()}, View.pen0(), View.look([], [View.ring{3, 0, 4}], [], []))) == (2, 7) : U32 & U32}

# ---------- By ancestry: chain, above, locate, ink ----------

def ids(xs: List<&2, Layout.Abs<Ev>>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{Layout.Abs{x, y, w, h, what}, rest}:
      Layout.what.id(Ev, what) <> ids(rest)

def rect.l(+m: Maybe<&2, Layout.Rect>) -> List<&2, U32>:
  match m:
    case Some{Layout.Rect{x, y, w, h}}:
      [x, y, w, h]
    case None{}:
      Nil{}

def abs.l(+m: Maybe<&2, Layout.Abs<Ev>>) -> List<&2, U32>:
  match m:
    case Some{Layout.Abs{x, y, w, h, what}}:
      [x, y, w, h, Layout.what.id(Ev, what)]
    case None{}:
      Nil{}

# A clickable box w by h with id `id` (a mark around a div with a click), a focus ring 2 px wide 1 px
# off its edge.
def bx(+id: U32, +w: U32, +h: U32, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.mark{id, View.el{"div", [Web.on{Web.click{go{}}}], View.look([View.width{View.fix{w}}, View.height{View.fix{h}}], [View.bg{1}], [], [View.on_focus{[View.ring{2, 5, 1}], []}]), kids}}

def clickable(+id: U32, +ls: List<&2, View.LaySet>, +kids: List<&2, View.Node<Ev>>) -> View.Node<Ev>:
  View.mark{id, View.el{"div", [Web.on{Web.click{go{}}}], View.look(ls, [], [], []), kids}}

def at6(+y: U32) -> Layout.Env:
  env.full(0, 0, 0, 0, IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 6, Layout.Scrolled{0, y, False{}}), False{})

def chain.at(+n: View.Node<Ev>, +e: Layout.Env, +x: U32, +y: U32) -> List<&2, U32>:
  ids(Layout.chain(Ev, Layout.out.laid(Ev, run(n, e, Layout.cache0(Ev))), x, y))

# LAW: in a stack, a small box over a big sibling: a click on the small one bubbles to the stack, not
# to the sibling under it (the web's chain: 2, then 3).
law chain_in_a_stack_skips_the_sibling_below:
  {chain.at(clickable(3, [View.dir{View.stack{}}], [bx(1, 200, 100, []), bx(2, 80, 40, [])]), env(), 10, 10) == [2, 3] : List<&2, U32>}

# LAW: a child wider than its parent: a click on its part outside the parent still bubbles to the parent.
law chain_of_a_child_wider_than_its_parent:
  {chain.at(bx(4, 100, 40, [bx(5, 160, 20, [])]), env(), 130, 5) == [5, 4] : List<&2, U32>}

def clipped.row() -> View.Node<Ev>:
  clickable(9, [], [View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{60}}], [], [], []), 6, View.vertical{}, False{}, [clickable(7, [View.width{View.fix{100}}, View.height{View.fix{40}}, View.pad{20, 0, 0, 0}], [bx(8, 60, 20, [])]), fixed(100, 80)]}])

# LAW: a button half clipped by its scroll (scrolled 30 px: it shows from -10 to 10): a click on what
# shows bubbles through the row and the scroll to the container outside the scroll.
law chain_out_of_a_scroll:
  {chain.at(clipped.row(), at6(30), 5, 5) == [8, 7, 6, 9] : List<&2, U32>}

def dropdown(+open: Bool) -> View.Node<Ev>:
  clickable(12, [], pick(List<&2, View.Node<Ev>>, open, [bx(10, 100, 24, []), View.layer{1, View.below{10, View.start{}, 0}, bx(11, 120, 30, [])}], [bx(10, 100, 24, [])]))

# LAW: a menu item in a layer written inside a dropdown bubbles to the dropdown (the layer's parent is
# where it is written), not to the opener it is anchored to (10).
law chain_from_a_layer_to_where_it_is_written:
  {chain.at(dropdown(True{}), env(), 5, 29) == [11, 12] : List<&2, U32>}

# LAW: a layer written inside a button: the button is its item's ancestor (`above`), though the layer
# is placed over the screen.
law a_layer_in_a_button_has_the_button_above:
  {ids(Layout.above(Ev, lay(clickable(20, [View.width{View.fix{80}}, View.height{View.fix{20}}], [View.layer{1, View.below{20, View.start{}, 0}, bx(21, 60, 30, [])}])), 21)) == [20] : List<&2, U32>}

# A virtual scroll #8 of rows in marks 50 and 51 (parts 20 and 21: boxes 100 by 30).
def vmarked() -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 8, View.vertical{}, False{}, [View.mark{50, View.part{20, 1}}, View.mark{51, View.part{21, 1}}]}

# LAW: a virtual row's ancestor is its scroll; a click on it bubbles from its mark to the scroll.
law a_virtual_row_is_inside_its_scroll:
  {(ids(Layout.above(Ev, lay(vmarked()), 51)), chain.at(vmarked(), env(), 5, 35)) == ([8], [51, 8]) : List<&2, U32> & List<&2, U32>}

def in.box(+y: U32) -> View.Node<Ev>:
  bx(70, 100, 50, [View.part{50, 1}])

def at7(+y: U32) -> Layout.Env:
  env.full(0, 0, 0, 0, IMap.set(&2, Layout.Scrolled, IMap.new(&2, Layout.Scrolled), 7, Layout.Scrolled{0, y, False{}}), False{})

def reused(+y: U32) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, run(in.box(y), at7(y), Layout.out.cache(Ev, run(in.box(0), at7(0), Layout.cache0(Ev)))))

# LAW: a part reused from the cache keeps its ancestry and its ink, and after a scroll offset change
# too: scroll #7 (part 50) is inside box 70, whose ink is its fill (100 by 50); the scroll paints
# nothing of its own (its boxes have no fill), so its ink is None.
law ancestry_and_ink_after_reuse:
  {(ids(Layout.above(Ev, reused(0), 7)), rect.l(Layout.ink(Ev, reused(0), 70)), rect.l(Layout.ink(Ev, reused(0), 7)), ids(Layout.above(Ev, reused(25), 7)), rect.l(Layout.ink(Ev, reused(25), 70))) == ([70], [0, 0, 100, 50], [], [70], [0, 0, 100, 50]) : List<&2, U32> & (List<&2, U32> & (List<&2, U32> & (List<&2, U32> & List<&2, U32>)))}

# Three nodes whose ink passes their box (law font: a glyph is a box 600 units wide, 800 above the
# baseline): nowrap text wider than a fixed 40 px box; 28 px italic in 12 px lines; a 20 px text with
# a combining mark the font lacks.
def over.n(+id: U32, +ls: List<&2, View.LaySet>, +ks: List<&2, View.InkSet>, +t: String) -> View.Node<Ev>:
  box([View.pad{0, 0, 0, 20}], [View.mark{id, View.el{"span", [Web.on{Web.click{go{}}}], View.look(ls, [], ks, []), [View.text{t}]}}])

# LAW: `ink` holds the glyphs' own ink (their masks' boxes), past the box when the text passes it: the
# nowrap text 70 px wide from a box of 40 at x 20; the italic 28 px glyphs and the 20 px "x" with its
# mark where the law font's ink is (the real fonts' tall glyphs passing their lines are checked with
# the real fonts, in the report's scan).
law ink_of_text_that_overflows_its_box:
  {(rect.l(Layout.ink(Ev, lay(over.n(81, [View.width{View.fix{40}}], [View.wrapping{View.nowrap{}}], "Wwwwwwww")), 81)), rect.l(Layout.ink(Ev, lay(over.n(82, [], [View.face{Face.italic()}, View.size{28}, View.line{View.lh_px{12}}], "fjg")), 82)), rect.l(Layout.ink(Ev, lay(over.n(83, [], [View.size{20}], String.concat(["x", SCon{Chr{8400}, SNil{}}]))), 83))) == ([20, 9, 70, 3], [20, 8, 49, 6], [20, 16, 28, 4]) : List<&2, U32> & (List<&2, U32> & List<&2, U32>)}

def far.field() -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 6, View.vertical{}, False{}, [fixed(100, 200), View.field{"input", [Web.on{Web.input{go{}}}], View.look([View.width{View.fix{100}}, View.height{View.fix{20}}], [], [], []), 40, "A", "", 1}]}

# LAW: a field scrolled out of view is not found (it does not show) but is located: its box at y 200,
# with its field spot.
law locate_a_field_scrolled_out_of_view:
  {(abs.l(Layout.find(Ev, lay(far.field()), 40)), abs.l(Layout.locate(Ev, lay(far.field()), 40))) == ([], [0, 200, 100, 20, 40]) : List<&2, U32> & List<&2, U32>}

def ring.below() -> View.Node<Ev>:
  View.scroll{"div", [], View.look([View.width{View.fix{100}}, View.height{View.fix{50}}], [], [], []), 6, View.vertical{}, False{}, [fixed(100, 50), bx(41, 100, 20, [])]}

def ring.laid() -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, run(ring.below(), env.full(0, 41, 0, 0, IMap.new(&2, Layout.Scrolled), False{}), Layout.cache0(Ev)))

# LAW: a focused button whose box is just below its scroll's viewport: `find` says it does not show, but
# 3 px of its ring do (1 px off, 2 px wide: from y 47), and `ink` says so.
law ink_of_a_ring_just_outside_its_clip:
  {(abs.l(Layout.find(Ev, ring.laid(), 41)), rect.l(Layout.ink(Ev, ring.laid(), 41))) == ([], [0, 47, 100, 3]) : List<&2, U32> & List<&2, U32>}

# ---------- Scale: layout in points, paint in pixels ----------

def at.s(+s: U32, +n: View.Node<Ev>) -> Layout.Laid<Ev>:
  Layout.out.laid(Ev, run(n, Layout.env.scaled(env(), s), Layout.cache0(Ev)))

# A tree without text: a filled box with a 1 px border, radius 4 and a focus ring, holding a clipped
# box and an icon, and a scroll scrolled by 5.
def boxes() -> View.Node<Ev>:
  View.el{"div", [], View.look([View.width{View.fix{120}}, View.height{View.fix{60}}, View.pad_all{3}, View.gap{4}], [View.bg{7}, View.border{1, 8}, View.radius{4}, View.ring{2, 9, 1}], [], []),
    [View.el{"c", [], View.look([View.width{View.fix{40}}, View.height{View.fix{20}}], [View.bg{3}, View.clip{}, View.radius{6}], [], []), [fixed(60, 30)]},
     View.icon{[], View.look([View.width{View.fix{16}}, View.height{View.fix{16}}], [], [], []), "check"},
     View.scroll{"div", [], View.look([View.width{View.fix{50}}, View.height{View.fix{10}}], [View.bg{4}], [], []), 6, View.vertical{}, False{}, [View.el{"r", [], View.look([View.width{View.fix{50}}, View.height{View.fix{30}}], [View.bg{5}], [], []), []}]}]}

# LAW: at scale 2 every painted item is the scale-1 one with its geometry doubled (rectangles, radii,
# ring widths, clips, offsets, icon strokes).
law scale_two_doubles_every_item:
  {Layout.laid.items(Ev, at.s(2, boxes())) == Layout.items.scale(Layout.laid.items(Ev, at.s(1, boxes())), 2) : List<&2, Paint.Item>}

# LAW: the painted size is doubled.
law scale_two_doubles_the_painted_size:
  {(wh(at.s(2, boxes())), wh(at.s(1, boxes()))) == ((240, 120), (120, 60)) : (U32 & U32) & (U32 & U32)}

# LAW: spots are in points: the same at scale 1 and 2.
law scale_keeps_the_spots:
  {Layout.laid.spots(Ev, at.s(2, bx(41, 30, 20, [View.text{"AB"}]))) == Layout.laid.spots(Ev, at.s(1, bx(41, 30, 20, [View.text{"AB"}]))) : List<&2, Layout.Spot<Ev>>}

# LAW: what is under a point and `ink` are in points (pixels to repaint: ink times the scale).
law scale_keeps_hits_and_ink_in_points:
  {(labels(Layout.at_point(Ev, at.s(2, bx(41, 30, 20, [])), 5, 5)), rect.l(Layout.ink(Ev, at.s(2, bx(41, 30, 20, [])), 41))) == (["hit #41 click", "div", "mark #41"], [0, 0, 30, 20]) : List<&2, String> & List<&2, U32>}

def cat.items(+a: List<&2, Paint.Item>, +b: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match a:
    case Nil{}:
      b
    case _:
      a

def glyphs.first(items: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match items:
    case Nil{}:
      Nil{}
    case Con{Paint.Glyphs{c, a, ms}, rest}:
      [Paint.Glyphs{c, a, ms}]
    case Con{Paint.Offset{x, y, inner}, rest}:
      cat.items(glyphs.first(inner), glyphs.first(rest))
    case Con{i, rest}:
      glyphs.first(rest)

def run.items(r: Glyph.Cache & List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match r:
    case (c, its):
      its

# LAW: at scale 2 a text is drawn by `Face.run` at twice its size (26 px) with its pen at twice its
# place (the baseline 12 * 2): real glyphs, not stretched ones.
law scale_two_draws_text_at_twice_the_size:
  {glyphs.first(Layout.laid.items(Ev, at.s(2, View.text{"AB"}))) == run.items(Face.run(F(), Face.cache0(), Face.regular(), 26, Layout.pen.color(View.pen0()), 255, 0, 24, "AB", Nil{})) : List<&2, Paint.Item>}
