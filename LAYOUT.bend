# Layout: a View.Node (VIEW.bend) placed in whole pixels and painted as a display list (PAINT.bend's
# `Item`), with the boxes the input stage hit-tests. This is the native drawer's heart: the painter
# draws what it gives, the stage asks it again every time something changes.
#
#   out = Layout.layout(~St, ~Ev, ~App.part, st, root, pen, env, cache)
#   Layout.out.laid(Ev, out)      the screen: size, display list, spots, from the window's corner
#   Layout.out.cache(Ev, out)     what the next call takes back
#   Layout.out.misses(Ev, out)    how many parts were placed this call (out.placed: their keys)
#   Layout.out.scrolls(Ev, out)   each scroll, reused parts included: viewport, content, the offset
#                                 used and how far it moved from the one asked (ScrollOut)
#   Layout.out.shift_x/y(Ev, out) the focused field's text shift, to hand back in Env
#   Layout.out.focus(Ev, out)     the focusable ids in tab order (below)
#   Layout.out.again(Ev, out)     True when a virtual scroll hit its pass bound: call again
#
# ---------- Scale: layout in points, paint in pixels ----------
#
# `env.scale(e)` (1 unless `env.scaled(e, s)` sets it) is how many pixels a point is (2 on a Retina
# display). Everything is laid out in points: measuring, line breaking, sizes, spots, `at_point`,
# `find`, `locate`, `above`, `chain`, the focus order, scroll offsets and `ScrollOut`, the caret
# index, the parts' cache and the virtual list (its estimates too). Only what is painted is in
# pixels: at the end of `layout`, every item's geometry is multiplied by s (fills, rings and their
# widths, radii, borders, clips, offsets, the caret and selection, icons' strokes: an icon is drawn
# from its paths at s, never a stretched bitmap), and `Out.laid`'s size is w·s by h·s; a 1 px border
# is s pixels (a look cannot ask for one physical pixel). Text is drawn by `Face.run` at size × s
# with its pen at s × its point position (x64 × s, the baseline × s): real glyphs at the pixel size.
# - Rounding: a run is measured in points (each advance rounded to 1/64 px at the point size) and
#   drawn at s × size (each advance rounded to 1/64 px of a pixel at that size). Advances are linear
#   in the size, so a glyph's drawn advance differs from s × its measured one by at most 1/64 px (one
#   rounding each); a run starts again at the place the layout gives it at every fragment (a word, a
#   run of spaces), so the drift within a line is at most (characters in one fragment) / 64 px.
# - The glyph cache key holds the size, so 13 px and 26 px masks never collide; a mask at s = 2 is
#   four times the pixels, so the cache's limits (`Glyph.keeps`) hold fewer glyphs' worth of text.
# - A chip is a fill (scaled); its box follows the span's font box in points.
# - `ink` stays in points (rounded outward from the glyphs' pixels): the pixels to repaint are ink × s.
# - At s = 1 nothing of this runs: the display list is the one before this existed.
# - The scale is part of what an entry was placed with: changing it places every part again.

# ---------- Fonts and the ground ----------
#
# `Env.fonts` holds the loaded fonts (FACE.bend's `Fonts`, read once with `Face.read`, in a
# `Text.Fbox`: `env0(fonts, w, h)` boxes them). Every text is measured with them (TEXT.bend) and
# drawn with `Face.run`, whose glyph masks live in `Cache.glyphs` and come back in the Out's cache.
# The fonts also carry the ground text sits on (light by default, `Face.on_dark(fonts)` for dark): the
# caller chooses it once per screen, with the pen (`Look.pen(th)`) and the colors (`Look.colors(th)`);
# LAYOUT takes it as given and never guesses it from colors. A dark block inside a light screen is out
# of scope for now (its text is lifted as on the screen's ground).
# A text's baseline is its line box's top plus half the line's leading plus the face's ascent
# (`baseline`): Inter's ascent and descent are 1.21 em, not the size, so the leading is the line height
# less ascent + descent. A chip is drawn as CSS draws an inline background: on its span's own font box
# (the span face's ascent above the paragraph's baseline, its descent below) and across its side pads
# (below); the caret is a line tall.
# The ground is part of what a part's entry and a virtual row were placed with (with the spec, colors,
# backdrop and states): a screen that switches ground places them again.
# Emptying the cache (`cache0`) empties the glyph cache too; the masks already in a display list stay
# valid (they are values in the items, not references into the cache).
#
# ---------- The entry point ----------
#
# `layout` takes the program's state `st` and a template `~part` (`part(st, key)` gives the subtree of
# a `part{key, ver}`, as VIEW.bend's web drawer calls it). A template, not a closure: a closure is used
# once and can't be stored, a template may be called for every part and costs nothing at runtime. A
# template's type may only name types defined in the program, so `St` and `Ev` come in as `~St` and
# `~Ev`. It also takes the root's `Pen`, the environment (`Env`: the window's size is the one source
# of the root's width) and the cache the call before handed back (`cache0(Ev)` the first time).
#
# The cache (`Cache`): the call count, each part's entry by key, each virtual scroll's rows by its id,
# and the glyph cache. `cache0(Ev)` empties it, `cache.keep(Ev, c, keys, ids)` keeps
# only the given parts and virtual scrolls. Every 64th call the cache keeps only what this call's tree
# holds (`sweep`), so keys that left the tree are dropped.
#
# ---------- How it works: two walks ----------
#
# 1. Measure (`measure`): the View tree becomes an `M` tree. Every text is measured once (TEXT.bend:
#    each character's advance, words grouped), every box gets its ink (`Pen`) and its min-content and
#    max-content widths (`lo`, `hi`, the outer width with padding, after fix/min/max). A `part` is
#    expanded here unless the cache holds its key measured with the same `ver`, pen and mark id (the
#    id of a `mark` right around it), and, when it holds other parts outside any scroll, the same
#    inner parts (key, ver, mark id: the part is asked for again and its tree read, not measured): then
#    its measured tree comes from the cache. A scroll of parts (below) only compares its children's
#    keys, vers and marks with its rows.
# 2. Place (`place`): width goes in, height comes out. A box is given a width, lays out its children
#    in it, answers its height, and paints. A part that holds no part and no scroll of parts (a leaf)
#    and whose entry was placed with the same spec, colors, backdrop and state of every id it holds
#    (its mark's id included) is not placed again: its `Laid` is reused as it is (relative to its own
#    corner; the parent wraps it in an `Offset`). A part holding parts is placed again from its
#    measured tree each call, its inner parts reused one by one.
# Then the layers found anywhere in the tree are placed over the screen, by their anchors.
#
# What stays the program's duty (stale by design when it is broken):
# - a part's content changes only with its `ver` (the same key and ver with other content is shown as
#   it was cached);
# - a part that holds a scroll must raise its ver when anything in that scroll changes, its parts' vers
#   included: the scroll's children are not read on reuse (that would cost the whole list each call;
#   VIEW's owner may want to say this beside `part`). Inner parts outside scrolls are checked.
#
# ---------- Virtual scrolls ----------
#
# A scroll whose every child is a part, or a part right inside a mark, and that scrolls vertically, is
# virtual. Its children are rows kept in the cache by the scroll's id, in chunks of 256 with the sum of
# their measured heights and the count of rows not measured; finding "the row at y" or "where row i
# starts" walks the chunk sums, then one chunk.
# - Rows are matched by key. Measure compares the children with the rows chunk by chunk: a chunk with
#   the same keys, vers and marks is kept as it is; when keys moved (a row inserted or removed), the
#   old rows are looked up by key, so a row keeps its height and its entry wherever it moved, and a
#   row whose ver or mark changed keeps its old height as an estimate until placed again.
# - The anchor: each call remembers the row at the view's top (`ai`/`ak`, its index and key) and how
#   far into it the view starts (`ad`). The stage asks "the last used offset plus dy" (dy 0 when the
#   person did nothing). The next call finds the anchor row by key and puts the view at its new top +
#   ad + dy: rows above that grew, shrank, came or went never move what is in view. The offset used
#   comes back in `ScrollOut.oy`, and `ScrollOut.dy` is how far it differs from the offset asked, so
#   the stage keeps its own copy right. A far jump is the same rule with a large dy. A stuck scroll
#   stays at its end instead; the offset is clamped to 0..content - viewport (signed: -1 is 0).
# - Place finds the rows in view (with 64 px above and below), measures those not measured (asking
#   `part(st, key)`), places them (reusing a row's entry when it still fits) and paints and lists only
#   them. As measured heights change the range in view, it goes again until the range in view is one
#   it has placed, at most `passes()` (8) times. Each pass places every row of the new range, so a
#   pass that does not cover means the rows just measured were smaller than estimated by more than a
#   viewport; with estimates at the running average that takes rows at least 8 times smaller than the
#   average, so the bound is hardly ever reached. When it is, `out.again` is True: the stage calls
#   again (with dy 0) before showing the frame.
# - Every other row counts only by its height: real when placed at this width; the last known one
#   when the width changed (rows are placed again, at the new width, when they come into view); for a
#   row never measured, the estimate: the average of the rows measured so far in that scroll, updated
#   as rows are measured within the call (three lines of its pen before any). So the content height
#   (and the end a stuck scroll goes to) is exact only once every row was placed at this width;
#   `env.exact` places every row now (laws and the fuzz: then the result is the same as from an empty
#   cache).
# - A row out of view keeps only its key, ver, mark and height (no measured tree, no items).
# - A virtual scroll's intrinsic widths are its Lay's alone; a vertical scroll that hugs its width
#   fills it (it has no content width to hug).
# For a long chat at constant cost, the scroll goes inside a part (the list), whose ver the program
# raises when the list changes: then a hover, a caret move or a scroll does not read the list, and a
# list whose children did not change (same identity, the same ver) is not walked.
#
# ---------- The rules (this is the spec) ----------
#
# Sizes. Only `Lay` is read for sizes; skins, states and ink colors never move a pixel.
# - A box's outer width, given `w` by its parent: fix{px} -> px; fill -> w; hug -> min(hi, w), or w
#   when the parent stretches it ("exact"). Then min_w and max_w clamp it (0 is no limit).
# - Its height: when the parent gives one (stretch, a fill share, a layer between two edges) that;
#   else fix{px} -> px; else (hug or fill) its content's height plus its vertical padding. Then min_h
#   and max_h clamp it.
# - Its content box is the box less its padding. A border is painted inside the box, over the padding,
#   and takes no room: the component adds the border's width to its padding (VIEW.bend's rule).
# - Intrinsic widths (measure): a text's lo is its widest word (or what its mode says, TEXT.bend) and
#   hi its unwrapped width. A row's content: hi = sum of the children's hi + gaps, lo = sum of their lo
#   + gaps (a wrapping row: the largest lo). A column's or a stack's: the largest. A fixed box: px for
#   both. Then padding is added and min/max clamp. Layers count for nothing.
#
# Row (children left to right), in the content width W:
# 1. Wrap rows first split the children into lines: each takes its basis (fix: px; hug: min(hi, W);
#    fill: lo) and goes on the line while basis + gap fits, else starts the next line. A row that does
#    not wrap is one line. Each line is then solved alone, as below.
# 2. Fixed children take their px, hug children their hi (max-content). If that and the gaps pass W
#    by `over`, hug children shrink toward their lo: each by over * (hi - lo) / (sum of hi - lo),
#    rounded down, the pixels left going one each to the first ones; if the total room is less than
#    `over`, they all take their lo and the row overflows.
# 3. What is left, `free`, is split among fill children by weight: free * weight / total, rounded
#    down, the remainder one pixel each to the first fill children, so the shares add up to free.
#    (A fill child has no min-content floor: like CSS `flex: 1; min-width: 0`. min_w/max_w still
#    clamp it, and a clamped share is not given to the others.)
# 4. Heights: a line is as tall as its tallest child (a row that does not wrap and has a known height,
#    fixed or given, is that height). A child with `stretch` (its `self`, else the row's `align`) or a
#    fill height, and no fixed height, is placed again with the line's height when it differs.
# 5. x: the children follow each other with `gap` between them, the line starting by `justify`:
#    start at 0, center at rem / 2 (rounded down), end at rem, `between` at 0 with rem / (n - 1) more
#    in each gap (the remainder one pixel each to the first gaps), rem being W less the line's widths
#    and gaps (0 when they overflow). y: line tops follow each other with `gap` between lines; in its
#    line a child is at start 0, center (H - h) / 2 rounded toward 0, end H - h, stretch 0.
# Column (top to bottom), content width W:
# - Each child is given W: hug takes min(hi, W), or W when it stretches (align/self stretch); fill
#   (cross axis) W; fix its px.
#   So a fill or stretched child always takes the column's content width; when the column itself
#   hugs, that width is its widest child's hi (a fill child's hi is its own content's), capped by
#   what the column was given.
# - When the column's height is known (fixed or given), fill-height children share what the others
#   and the gaps leave, by weight, remainder to the first ones; else they take their natural height.
# - y as a row's x (justify, with the known height; a column of unknown height packs at the start).
#   x by align/self in W as a row's y.
# - Its content height is the sum of the heights and the gaps.
# Stack (each child over the one before, at the content box's corner):
# - Widths as a column's. Heights: natural, or the stack's known height for stretch / fill-height
#   children (when unknown: the tallest child's, placed again).
# - `align` (or `self`) places each child on both axes: start at the corner, center, end, stretch at
#   the corner with the whole size. `justify` is not read.
#
# Leaves:
# - text: a paragraph in the inherited pen, as wide as min(hi, given) (or the given width when
#   stretched), wrapped at that width; its height is its lines times the pen's line height. Each line
#   is placed by the pen's text align within that width (a line wider than it starts at the start, as
#   CSS does). Several texts in a row are separate children.
# - flow: a box (its Lay) whose content is one paragraph of all its spans. A span with a chip skin gets
#   rounded fill behind its text on each line it covers: on the span's own font box, and across a side
#   pad on each side that is room in the line (TEXT's `measure.padded`: the text before and after keeps
#   its space, and no line breaks between a pad and its span). The pad is `chip.pad64()`, ui.css's
#   `.prose code` (padding: 0 var(--space-1)): VIEW's span says its chip with a Skin only, which has no
#   padding, so a look cannot set it (that would need a pad in `View.span`, e.g. a Pad beside the chip
#   Skin; not made). A span with events gets a hit box per line it covers.
# - icon: a box of its Lay size, drawn by `icon_items` (ICON.bend's `items`; a translucent or disabled
#   icon is ICON.bend's `strokes` in one `InkA` at the alpha).
# - field: a box by its Lay. Inside the content box, the value (or the hint, in TOKENS.bend's
#   env.colors.hint (the light theme's is color_text_2, ui.css's placeholder color), when the value
#   is empty), kept as typed: one line that never wraps (a newline shows as a space) when `lines` is
#   1, else wrapped (a long word broken anywhere). A hug height is
#   `lines` of content clamped to 1..`lines` lines. One line sits centered in the content box. When
#   focused: the caret, a 1 px fill as tall as a line in the pen's color, before `env.caret` (kept
#   inside the box); the selection (from env.anchor to env.caret) as fills of env.colors.sel at its
#   alpha behind the text (empty fills left out); and the text shifted (env.shift_x/y moved only as
#   much as the caret needs).
# - scroll: its children laid out as a column (its own gap and align) in its content width (wider, up
#   to the widest child's hi, when it also scrolls sideways), at their natural height; its height by
#   its Lay (hug: the content's, clamped by max_h). The viewport is the content box (inside the
#   padding, so a border in the padding does not scroll). Painted as Clip(viewport, Offset(-offset,
#   content)). The offset comes from `env.scrolls` by id, read as signed and clamped to
#   0..content - viewport; a `stick`
#   scroll that the environment marks stuck is at content - viewport. A change of offset changes
#   only that Offset: the content's `Laid` is the same (see "costs").
# - layer: takes no room where it is written; collected with the ink in force there, placed after the
#   whole tree by its `Anchor`, in z order (equal z: tree order), painted over the main tree, spots in
#   front of it. window: an axis with both edges inset stretches between them, with one sits against
#   it, with none is centered; the width it is given is the window's. below/above: the box of the
#   mark/field/scroll with that id (where it is now, scrolls included), `gap` away, lined up by
#   start/center/end, or as wide as it (stretch); then kept inside the window's width 4 px from its
#   sides, and a `below` layer that does not fit under the box while there is more room above opens
#   above it, as ui.js's ddPlace and MENU.bend's opens_up do. An `above` layer stays above (ddPlace
#   never moves a menu--up down).
#   No such id, or the box does not show: the layer is not drawn.
# - mark: no box; it names its child's box (a `mark` spot) and gives the child its id (states below).
# - part: no box; the cache boundary.
#
# Paint, per box, in this order: the ring (outside the box by its offset, so it does not overlap the
# box; its corners follow the box's radius plus the distance), the background (Fill), the border (a
# Ring when on all sides, else one Fill per side), then the children (inside a Clip of the box less a
# border on all sides, with the radius less the border, when `clip`). Opacity is the alpha of the box's
# own fill, border and ring, and of the text and icons set directly in it (the run's alpha in its
# `Glyphs` item, an icon's `InkA`): it is not a group opacity, child boxes are painted as they are.
# `shadow` is not painted yet.
#
# ---------- States: which node is hovered, pressed, focused ----------
#
# A node is identified by a native id: a field's or a scroll's own id, or the id of a `mark` around it
# (the mark gives its child that id, a part's root included). A node with no id has no state: it is
# still hit-tested (its spot carries its events) but nothing hovers it. So a button that should show
# hover, press or focus is written inside a mark. Ids are U32 the page chooses, unique on a screen; 0
# is "no id".
# - env.hover / env.press / env.focus hold the id (0: none). Their edits apply in VIEW.bend's order:
#   hover, press, focus, disabled.
# - disabled is read from the node itself: a "disabled" attribute, or aria-disabled="true" (as the web
#   has it). A disabled node gets its disabled edits and no spot at all (a field is not focusable, a
#   flow's links are not hit).
# - A state's ink edits change only the color: a state cannot move a pixel (VIEW.bend's promise), and a
#   face or size change would.
# - Focus order (`out.focus`): the ids of fields and of marked nodes with a click or key event, not
#   disabled, in the order the tree is written; the front layer's first (layers by z, highest first),
#   then the main tree. Virtual rows out of view are not in it (they are not placed).
# - The focused field: env.caret, env.anchor (selection), env.back (affinity at a soft break) and
#   env.shift_x/y, the text shift the last call answered (`out.shift_x/y`): the shift moves only as much
#   as the caret needs to stay inside, so the text does not jump back when the caret moves left.
#
# ---------- Spots: hit boxes, marks, fields, scrolls ----------
#
# Laid.spots is a tree that mirrors the display list: `Shift{dx, dy, spots}` moves what is inside,
# `Cut{x, y, w, h, spots}` says what is inside shows (and can be hit) only within that rectangle from
# the current corner (a scroll's viewport, a clipped box less its border). A box's absolute rectangle
# is the sum of the Shifts around it; it shows where it is inside every Cut around it. Scroll offsets
# are already in the Shifts (as -x, -y), so the stage composes nothing: `at_point` lists what shows
# under a point, `find` gives a box by id only when it shows (a layer anchored to a box that does not
# show is not drawn), both from the root's Laid. Order: front to back (a child before its parent, a
# later sibling before an earlier one, layers before the tree, a higher z first).
# Laid also carries `nodes`, the spot nodes nested as the view tree nests them (a layer under the node
# it is written in, as the DOM has it), and `ink`, where all of a node's paint reaches (its own, its
# children's, what overflows its box: glyph ink from the masks' boxes), both kept with a cached part
# and computed bottom-up at place time. Which one the stage uses for what:
# - `at_point(laid, x, y)`: everything that can be hit under a point, front to back (hover, the wheel's
#   scroll, the cursor).
# - `chain(laid, x, y)`: at_point's front-most hit, mark, field or scroll, then its ancestors: the path
#   a click or a key bubbles along (as on the web: by ancestry, not by boxes holding the point).
# - `above(laid, id)`: a node's ancestors, innermost first, by the view tree, whether they show or not
#   (the scrolls to move to bring a focused node into view; "inside this node").
# - `find(laid, id)`: a node's box only when it shows (an anchor for a layer; a target on screen).
# - `locate(laid, id)`: a node's box and spot whether or not it shows (a focused field scrolled out of
#   view still takes keys; scrolling it into view).
# - `ink(laid, id)`: the rectangle to repaint when a node's state changes (`Paint.patch` over the
#   union of its ink before and after), cut by the clips around it; None when nothing of it can show.
#   `reach.at` stays for a bound without a layout.
# A node is named by its id; a mark and the box it names share one, and count as one node (the box's
# own spot, with its handlers, is the one kept). A virtual row out of view is not placed: none of
# these find it. These read `nodes` in one walk each (a few microseconds at 12,800 rows).
#
# A layer's box covers what is behind it, as its element takes the event on the web: each placed
# layer's spots end with a `cover` box at its root box (its laid w x h where its anchor put it), and
# `at_point` stops at the first cover under the point: it lists the spots of the front layer under the
# point (and those of higher layers, whose spots may lie outside their own box) and nothing of lower
# layers or of the main tree. The cover itself is not listed. A full-window layer blocks everything
# behind it (a scrim). `find` is unchanged (it never returns a cover); `dump` shows covers.
#
# Reach: the stage repaints a state change over the node's box grown by `reach.at(fonts, ext, pen,
# look)`, with `ext = reach.fonts(fonts)` computed once per loaded fonts (about 18 ms; `reach.at` then
# costs a few microseconds) and `pen` the pen the node inherits. It is a bound: the ring, and the text
# set in the node in any face at its pen's size (glyph ink past the line box and past the advance, and
# a chip's box), counted from the fonts' own glyph boxes; what it does not count is listed at
# `reach.at`. `reach(look)` alone counts only the ring and 2 px: it is no bound for text.
#
# ---------- Costs ----------
#
# Measure is O(nodes + characters) outside cached parts; a cached part costs one cache lookup (32
# steps) and a comparison of its ver, pen and mark id (and, if it holds parts outside scrolls, a read
# of its tree). Place is O(nodes + tokens) outside reused parts. A virtual scroll costs, per call,
# O(chunks + rows in view): the walk over chunk sums (n / 256, about 1 us per chunk per call), the
# anchor found by key, and the rows in view; a hover, a caret move or a scroll does not touch a row out
# of view. When its children are read (its list part's ver changed: a row added, removed or bumped),
# that walk is inherent: 50 to 110 ns per row (one walk comparing key, ver and mark per chunk, built
# again only where a chunk changed; an IMap by key only for chunks whose keys moved): 1.4 ms at 12,800
# rows, 5 ms at 100,000. The program's own cost of building that list is on top (a program that
# builds n row nodes for every list ver pays for them; one that keeps the list, as UniiBots' ROWS
# does, does not). A template must build only the branch it returns: `pick` evaluates both sides. Rows, the plans
# of a wrapping row (lines grouped once), a flow's spans (an IMap by tag) and the layers' order (a
# stable merge sort) are linear or n log n. Most of a first layout is rasterizing glyphs (once per
# glyph, size and quarter pixel, then from `Cache.glyphs`), then breaking lines, then measuring. A
# row with stretch children and an unknown height places those children twice.

# ---------- Limits now ----------
#
# - Depth: the tree is walked at most `depth()` (64) levels deep in both walks (a part, a mark, a
#   layer count as a level); a node deeper is dropped with its siblings at that depth, not the rest of
#   the tree. A cached part reused deeper obeys the same cap.
# - Layers: at most `layers.cap()` (256) are drawn in a call; the rest are dropped.
# - A virtual scroll places at most `passes()` (8) passes per call (`out.again` says when that was not
#   enough) and scrolls only vertically.
# - No baseline alignment; no shadow; no horizontal centering of a text in a column unless the column
#   centers it (a text hugs its lines).
# - fill{0} counts as fill{1}.

import Base
import ./Web.bend as Web
import ./FACE.bend as Face
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./VIEW.bend as View
import ./IMAP.bend as IMap
import ./TEXT.bend as Text
import ./GLYPH.bend as Glyph
import ./ICON.bend as Icon
import ./TTF.bend as TTF
import ./MASK.bend as Mask

# ---------- Types ----------

# A scroll area's state, kept by the stage: its offset, and whether it is stuck to the end.
type Scrolled is Data:
  Scrolled{x: U32, y: U32, stuck: Bool}

# The colors the layout itself picks (everything else comes from looks and pens): the backdrop at
# the root, a field's hint, and the selection's tint and its alpha. `colors.light()` reads the light
# tokens; a dark screen passes its own.
type Colors is Data:
  Colors{bg: U32, hint: U32, sel: U32, sel_alpha: U32}

# What the layout is told about the moment.
# - fonts: the loaded fonts in a box, `Text.fbox{fonts}` (FACE.bend's `read`; laws use
#   `Face.law_fonts()`, bound once).
# - hover, press, focus: the ids hovered, pressed and focused (0: none).
# - caret: the focused field's caret (an index into its value); anchor: the other end of its selection
#   (equal to the caret: no selection); back: at a soft line break, the caret is at the end of the line
#   before (True) or at the start of the next (False) (TEXT.bend's `back`, which `Text.index_back`
#   gives for a click).
# - shift_x, shift_y: how far the focused field's text is shifted (left, up) to keep the caret in
#   view, as the last call answered it (`out.shift_x/y`); the stage hands it back so the text does not
#   jump when the caret moves back. 0 when focus moves to another field.
# - scrolls: each scroll's state by id.
# - win_w, win_h: the window; the root is given win_w of width (the one source of the width).
# - colors: see `Colors`.
# - exact: a scroll of parts measures every part now (no estimated heights; see "Virtual scrolls").
# - trace: adds a spot for every box and every line of text (for `dump` and laws; off when running).
type Env is Data:
  Env{fonts: Text.Fbox, hover: U32, press: U32, focus: U32, caret: U32, anchor: U32, back: Bool, shift_x: U32, shift_y: U32, scrolls: IMap.IMap<&2, Scrolled>, win_w: U32, win_h: U32, colors: Colors, exact: Bool, trace: Bool, scale: U32}

# What a spot is.
# - hit: a node with events (`Web.on` in its attributes, or a span with them): its id (0: none) and
#   the events with their messages.
# - mark: a mark's box. field: a field's box, its events, its text as laid (Text.Para) and where that
#   text's top left is in the box (tx, ty, signed: it moves with the caret), for Text.index_at.
# - scroll: a scroll's viewport, its content size and the offset painted (clamped, or stuck).
# - node / line: only with env.trace: every box (its tag) and every line of text.
type What<-Ev: Data> is Data:
  hit{id: U32, on: List<&2, Web.DomEvent<Ev>>}
  mark{id: U32}
  field{id: U32, on: List<&2, Web.DomEvent<Ev>>, text: Text.Para, tx: U32, ty: U32}
  scroll{id: U32, cw: U32, ch: U32, ox: U32, oy: U32}
  node{label: String}
  line{text: String}
  cover{}

# Spots mirror the display list: Shift moves what is inside; Cut says what is inside can only be hit
# within the rectangle (x, y, w, h) from the current corner (a clip, a scroll's viewport).
type Spot<-Ev: Data> is Data:
  Box{x: U32, y: U32, w: U32, h: U32, what: What<Ev>}
  Shift{dx: U32, dy: U32, spots: List<&2, Spot<Ev>>}
  Cut{x: U32, y: U32, w: U32, h: U32, spots: List<&2, Spot<Ev>>}

# A layer found in the tree, waiting to be placed over it: its z, anchor, measured child, and the
# color and backdrop in force where it was written.
type Pend<-Ev: Data> is Data:
  Pend{z: U32, at: View.Anchor, kid: List<&2, M<Ev>>, col: U32, under: U32, n: U32}

# Where paint reaches: a rectangle (signed, x1 and y1 past the last pixel) or nothing. `Rmore` is never
# made: it makes the type recursive, so a value is one word wherever it is kept.
type Rk is Data:
  Rk0{}
  Rk{x0: U32, y0: U32, x1: U32, y1: U32}
  Rmore{r: Rk}

# The nodes that have a spot (a hit with handlers, a mark, a field, a scroll), nested as the view
# tree nests them: a node's `kids` are the spot nodes inside it. Coordinates as the spots': from the
# corner of the Laid that holds them, NShift and NCut as Shift and Cut. `ink` is all a node paints
# (its children included, cut by its own clip), in the same coordinates. NHole marks where a layer
# was written (numbered in tree order, as the Laid's `pend`); NLay is a placed layer (its number k,
# and `base`, the number its own first hole gets), at the root.
type Nd<-Ev: Data> is Data:
  Nd{x: U32, y: U32, w: U32, h: U32, what: What<Ev>, ink: Rk, kids: List<&2, Nd<Ev>>}
  NShift{dx: U32, dy: U32, kids: List<&2, Nd<Ev>>}
  NCut{x: U32, y: U32, w: U32, h: U32, kids: List<&2, Nd<Ev>>}
  NHole{}
  NLay{k: U32, base: U32, kids: List<&2, Nd<Ev>>}

# A node laid out: its size, its display list and its spots, both from its own top left corner, the
# layers found inside it, the scrolls in it (so a part reused whole still reports its scrolls), where
# all its paint reaches (`ink`, its children's included) and its spot nodes by ancestry (`nodes`).
type Laid<-Ev: Data> is Data:
  Laid{w: U32, h: U32, items: List<&2, Paint.Item>, spots: List<&2, Spot<Ev>>, pend: List<&2, Pend<Ev>>, scrolls: List<&2, ScrollOut>, ink: Rk, nodes: List<&2, Nd<Ev>>}

# The measured tree. Mt: a text. Mb: a box (el, flow, icon, field, scroll by its body), with its id
# (own, or its mark's), events, whether it is disabled, its look and pen, and its intrinsic widths.
# Ml: a layer. Mp: a part (the mark id given to it from outside, the cache entry it may reuse, and
# whether its entry goes to the cache: not for a virtual scroll's rows, which keep their own). Mm: a
# mark. One child is a list of one.
type M<-Ev: Data> is Data:
  Mt{meas: Text.Meas, pen: View.Pen}
  Mb{tag: String, id: U32, on: List<&2, Web.DomEvent<Ev>>, off: Bool, look: View.Look, pen: View.Pen, body: Body<Ev>, lo: U32, hi: U32}
  Ml{z: U32, at: View.Anchor, kid: List<&2, M<Ev>>}
  Mp{key: U32, ver: U32, pen: View.Pen, mid: U32, old: Maybe<&2, Entry<Ev>>, kid: List<&2, M<Ev>>, lo: U32, hi: U32, keep: Bool}
  Mm{id: U32, kid: List<&2, M<Ev>>, lo: U32, hi: U32}
  Mv{vr: VR<Ev>, laids: List<&2, Laid<Ev>>, go: Bool}

type Body<-Ev: Data> is Data:
  kids{ms: List<&2, M<Ev>>}
  para{meas: Text.Meas, spans: IMap.IMap<&2, SpanAt<Ev>>}
  glyph{name: String}
  input{value: Text.Meas, hint: Text.Meas, empty: Bool, lines: U32}
  pane{axis: View.Axis, stick: Bool, ms: List<&2, M<Ev>>}
  vpane{stick: Bool, vs: VS<Ev>}

# A flow's span, as painting and hit-testing need it: its ink edits (for its color), its chip and its
# events. Span k of a flow is TEXT.bend's tag k (from 1), kept in an IMap by k.
type SpanAt<-Ev: Data> is Data:
  SpanAt{ink: List<&2, View.InkSet>, chip: View.Skin, on: List<&2, Web.DomEvent<Ev>>}

# What a parent gives a child: a width (exact: take it whatever the child's hug says) and maybe a
# height. Skip: not placed in this pass. Reuse: a cached part's Laid, taken as it is.
type Spec<-Ev: Data> is Data:
  Spec{w: U32, exact: Bool, hh: Bool, h: U32}
  Skip{}
  Reuse{laid: Laid<Ev>}

# A part's cache entry. Measured with: ver, pen, the mark id given from outside (`mid`), and `inner`,
# the parts found in its tree outside any scroll (key, ver, mark id, ...), checked on reuse. Its
# measured tree, intrinsic widths, and whether it holds no part and no scroll (`leaf`: only a leaf's
# Laid is reused whole). Placed with: the spec, the state of every id in it (`sig`, `ids`, its mark
# id included), the color, opacity and backdrop around it. And the result.
type Entry<-Ev: Data> is Data:
  Entry{ver: U32, pen: View.Pen, mid: U32, inner: List<&2, U32>, kid: List<&2, M<Ev>>, lo: U32, hi: U32, leaf: Bool, w: U32, exact: Bool, hh: Bool, h: U32, sig: List<&2, U32>, ids: List<&2, U32>, col: U32, op: U32, under: U32, laid: Laid<Ev>}

# ---------- Virtual scrolls (types) ----------

# One row of a virtual scroll: a part (and the mark around it, 0: none) at a ver. `w` is 1 + the width
# its height was found at (0: never measured, then it counts as the scroll's estimate); its measured tree
# and its placement are kept only while it is in view.
type Row<-Ev: Data> is Data:
  Row{mid: U32, key: U32, ver: U32, h: U32, w: U32, m: List<&2, M<Ev>>, e: Maybe<&2, Entry<Ev>>}

# Rows in chunks of at most `chunk()`: the sum of the heights of their measured rows (`hs`) and how
# many are not measured (`nu`); a chunk is hs + nu * estimate tall.
type Chunk<-Ev: Data> is Data:
  Chunk{n: U32, hs: U32, nu: U32, rows: List<&2, Row<Ev>>}

# A virtual scroll's state: `gen` changes when its sequence of rows changes; its pen; its rows; the
# estimate for a row never measured and the sums it comes from; the rows placed last time [r0, r1);
# the width they were placed at; the anchor (row `ai`, key `ak`, valid when `aok`; `ad` from that
# row's top to the viewport's top) and the offset used last time (`oy`).
type VS<-Ev: Data> is Data:
  VS{gen: U32, pen: View.Pen, n: U32, chunks: List<&2, Chunk<Ev>>, est: U32, msum: U32, mcnt: U32, r0: U32, r1: U32, cw: U32, ai: U32, ak: U32, aok: Bool, ad: U32, oy: U32}

# One pass of a virtual scroll while it is placed (see `place`'s Mv step): the scroll's node and
# context, its state, the rows placed in this pass [i0, i1), the span of every row placed in this
# call or the last [u0, u1), the passes left and the height given.
type VR<-Ev: Data> is Data:
  VR{tag: String, id: U32, on: List<&2, Web.DomEvent<Ev>>, off: Bool, look: View.Look, stick: Bool, g: Geo, sk: View.Skin, col: U32, op: U32, under: U32, vs: VS<Ev>, i0: U32, i1: U32, u0: U32, u1: U32, k: U32}
  VR0{}

# The cache `layout` takes and hands back: the call count (`gen`), parts by key, virtual scrolls by
# scroll id, and the glyph cache (FACE.bend's masks; items already made keep their masks even when the
# glyph cache empties itself).
type Cache<-Ev: Data> is Data:
  Cache{gen: U32, parts: IMap.IMap<&2, Entry<Ev>>, panes: IMap.IMap<&2, VS<Ev>>, glyphs: Glyph.Cache}

# What measure may reuse for the first node of a list.
type Peek<-Ev: Data> is Data:
  nothing{}
  part_at{entry: Entry<Ev>}
  rows{n: U32}

# What a scroll was given and shows, for the stage: viewport, content, the offset used (the stage
# adopts it as its offset) and `dy`, how far that is from the offset the stage asked (signed: 0
# when nothing moved it).
type ScrollOut is Data:
  ScrollOut{id: U32, vw: U32, vh: U32, cw: U32, ch: U32, ox: U32, oy: U32, dy: U32}

type Acc<-Ev: Data> is Data:
  Acc{cache: Cache<Ev>, misses: U32, placed: List<&2, U32>, again: Bool, sx: U32, sy: U32}

type Placed<-Ev: Data> is Data:
  Placed{laids: List<&2, Laid<Ev>>, acc: Acc<Ev>}

# What `layout` answers: the screen, the cache to hand back next time, how many parts were placed (not
# taken whole from the cache) and their keys, every scroll on screen (parts reused whole included) with
# its sizes and offset, the focused field's text shift (to hand back in Env), the focusable ids in
# Tab order, and `again`: a virtual scroll ran out of passes before its view was covered (call again).
type Out<-Ev: Data> is Data:
  Out{laid: Laid<Ev>, cache: Cache<Ev>, misses: U32, placed: List<&2, U32>, scrolls: List<&2, ScrollOut>, shift_x: U32, shift_y: U32, focus: List<&2, U32>, again: Bool}

# A child as its parent's plan reads it: whether it takes room, its sizes, its own align, its
# intrinsic widths.
type KI is Data:
  KI{flow: Bool, w: View.Size, h: View.Size, self: Maybe<&2, View.Align>, lo: U32, hi: U32}

# A box's width and content width, and its height if known before its children are placed: `hh` and
# `h` as its parent gave them, `known` and `ih` for its content box.
type Geo is Data:
  Geo{w: U32, iw: U32, known: Bool, ih: U32, hh: Bool, h: U32}

# A rectangle in pixels (x, y signed).
type Rect is Data:
  Rect{x: U32, y: U32, w: U32, h: U32}

# A spot with its absolute rectangle, as the stage reads it.
type Abs<-Ev: Data> is Data:
  Abs{x: U32, y: U32, w: U32, h: U32, what: What<Ev>}

# ---------- Small numbers ----------

def depth() -> Nat:
  64n

def pick(-A: Data, c: Bool, +a: A, +b: A) -> A:
  match c:
    case True{}:
      a
    case False{}:
      b

# a - b, or 0 when b is larger.
def sub0(+a: U32, +b: U32) -> U32:
  pick(U32, (a > b : U32), (a - b : U32), 0)

# Half of a signed number, rounded toward 0.
def half(+d: U32) -> U32:
  pick(U32, Paint.is_neg(d), Paint.neg((Paint.neg(d) / 2 : U32)), (d / 2 : U32))

# v clamped by a minimum and a maximum, 0 meaning no limit.
def lim(+v: U32, +lo: U32, +hi: U32) -> U32:
  U32.max(pick(U32, U32.is_eq(hi, 0), v, U32.min(v, hi)), lo)

def gaps(+n: U32, +g: U32) -> U32:
  pick(U32, (n > 0 : U32), (g * (n - 1) : U32), 0)

def is_id(+mine: U32, +id: U32) -> Bool:
  U32.is_ne(id, 0) && U32.is_eq(mine, id)

def b2u(+b: Bool) -> U32:
  pick(U32, b, 1, 0)

def at.go(xs: List<&2, U32>, +i: U32) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{+x, rest}:
      pick(U32, U32.is_eq(i, 0), x, at.go(rest, (i - 1 : U32)))

# The i-th number of a short list (0 past its end).
def at(+xs: List<&2, U32>, +i: U32) -> U32:
  at.go(xs, i)

def u32s_eq(+a: List<&2, U32>, +b: List<&2, U32>) -> Bool:
  match a b:
    case Nil{} Nil{}:
      True{}
    case Con{x, s} Con{y, t}:
      U32.is_eq(x, y) && u32s_eq(s, t)
    case _ _:
      False{}

def cat(-A: Data, xs: List<&2, A>, +ys: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(A, rest, ys)

def is_nil(-A: Data, +xs: List<&2, A>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{x, rest}:
      False{}

# Color b over color a with alpha t (0..255), each channel rounded: an opacity against the backdrop.
def mix.ch(+a: U32, +b: U32, +t: U32) -> U32:
  ((a * (255 - t) + b * t + 127) / 255 : U32)

def mix(+a: U32, +b: U32, +t: U32) -> U32:
  +r = mix.ch((U32.shrn(a, 16n) .&. 255 : U32), (U32.shrn(b, 16n) .&. 255 : U32), t)
  +g = mix.ch((U32.shrn(a, 8n) .&. 255 : U32), (U32.shrn(b, 8n) .&. 255 : U32), t)
  +l = mix.ch((a .&. 255 : U32), (b .&. 255 : U32), t)
  (r * 65536 + g * 256 + l : U32)

# ---------- Reading a look ----------

def look.lay(+lk: View.Look) -> View.Lay:
  match lk:
    case View.Look.of{l, s, i, st}:
      l

def look.skin(+lk: View.Look) -> View.Skin:
  match lk:
    case View.Look.of{l, s, i, st}:
      s

def look.ink(+lk: View.Look) -> View.Ink:
  match lk:
    case View.Look.of{l, s, i, st}:
      i

def look.states(+lk: View.Look) -> View.States:
  match lk:
    case View.Look.of{l, s, i, st}:
      st

def lay.dir(+l: View.Lay) -> View.Dir:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      d

def lay.gap(+l: View.Lay) -> U32:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      g

def lay.pad(+l: View.Lay) -> View.Pad:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      p

def lay.w(+l: View.Lay) -> View.Size:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      w

def lay.h(+l: View.Lay) -> View.Size:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      h

def lay.min_w(+l: View.Lay) -> U32:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      nw

def lay.max_w(+l: View.Lay) -> U32:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      xw

def lay.min_h(+l: View.Lay) -> U32:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      nh

def lay.max_h(+l: View.Lay) -> U32:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      xh

def lay.align(+l: View.Lay) -> View.Align:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      al

def lay.justify(+l: View.Lay) -> View.Justify:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      j

def lay.self(+l: View.Lay) -> Maybe<&2, View.Align>:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      s

def lay.wrap(+l: View.Lay) -> Bool:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      r

# The same lay as a column that does not wrap: how a scroll lays out its children.
def lay.as_col(+l: View.Lay) -> View.Lay:
  match l:
    case View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}:
      View.Lay{View.col{}, g, p, w, h, nw, xw, nh, xh, al, j, s, False{}}

def pad.t(+p: View.Pad) -> U32:
  match p:
    case View.Pad{t, r, b, f}:
      t

def pad.l(+p: View.Pad) -> U32:
  match p:
    case View.Pad{t, r, b, f}:
      f

def pad.x(+p: View.Pad) -> U32:
  match p:
    case View.Pad{t, r, b, f}:
      (r + f : U32)

def pad.y(+p: View.Pad) -> U32:
  match p:
    case View.Pad{t, r, b, f}:
      (t + b : U32)

def lay.top(+l: View.Lay) -> U32:
  pad.t(lay.pad(l))

def lay.left(+l: View.Lay) -> U32:
  pad.l(lay.pad(l))

def lay.padx(+l: View.Lay) -> U32:
  pad.x(lay.pad(l))

def lay.pady(+l: View.Lay) -> U32:
  pad.y(lay.pad(l))

def size.is_fix(+s: View.Size) -> Bool:
  match s:
    case View.fix{px}:
      True{}
    case _:
      False{}

def size.is_fill(+s: View.Size) -> Bool:
  match s:
    case View.fill{k}:
      True{}
    case _:
      False{}

def size.is_hug(+s: View.Size) -> Bool:
  match s:
    case View.hug{}:
      True{}
    case _:
      False{}

# A vertical scroll whose width hugs takes the room it is given, as a scrolling block does in CSS
# (it has no content width to hug: its rows are not measured).
def look.vfill(+lk: View.Look) -> View.Look:
  match lk:
    case View.Look.of{View.Lay{d, g, p, w, h, nw, xw, nh, xh, al, j, s, r}, sk, ik, st}:
      View.Look.of{View.Lay{d, g, p, pick(View.Size, size.is_hug(w), View.fill{1}, w), h, nw, xw, nh, xh, al, j, s, r}, sk, ik, st}

def axis.vert(+a: View.Axis) -> Bool:
  match a:
    case View.vertical{}:
      True{}
    case _:
      False{}

def size.px(+s: View.Size) -> U32:
  match s:
    case View.fix{px}:
      px
    case _:
      0

# A fill's weight; fill{0} counts as fill{1} (a fill always takes a share).
def size.weight(+s: View.Size) -> U32:
  match s:
    case View.fill{+k}:
      U32.max(k, 1)
    case _:
      0

def align.code(+a: View.Align) -> U32:
  match a:
    case View.start{}:
      0
    case View.center{}:
      1
    case View.end{}:
      2
    case View.stretch{}:
      3

def eff(+self: Maybe<&2, View.Align>, +al: View.Align) -> View.Align:
  match self:
    case Some{a}:
      a
    case None{}:
      al

def is_dir_row(+d: View.Dir) -> Bool:
  match d:
    case View.row{}:
      True{}
    case _:
      False{}

def dir.code(+d: View.Dir) -> U32:
  match d:
    case View.row{}:
      0
    case View.col{}:
      1
    case View.stack{}:
      2

# Where a child of size s goes in a room of r: start, center, end, stretch (at 0).
def cross(+code: U32, +r: U32, +s: U32) -> U32:
  match code:
    case 1:
      half((r - s : U32))
    case 2:
      (r - s : U32)
    case _:
      0

def just.code(+j: View.Justify) -> U32:
  match j:
    case View.pack_start{}:
      0
    case View.pack_center{}:
      1
    case View.pack_end{}:
      2
    case View.between{}:
      3

# A line's first offset and, for `between`, the extra in each gap and how many gaps get one pixel more.
def just.x0(+code: U32, +rem: U32) -> U32:
  match code:
    case 1:
      (rem / 2 : U32)
    case 2:
      rem
    case _:
      0

def just.ex(+code: U32, +rem: U32, +n: U32) -> U32:
  pick(U32, U32.is_eq(code, 3) && (n > 1 : U32), (rem / U32.max((n - 1 : U32), 1) : U32), 0)

def just.rx(+code: U32, +rem: U32, +n: U32) -> U32:
  pick(U32, U32.is_eq(code, 3) && (n > 1 : U32), (rem % U32.max((n - 1 : U32), 1) : U32), 0)

def talign.by(+a: View.TextAlign, +room: U32, +w: U32) -> U32:
  match a:
    case View.text_start{}:
      0
    case View.text_center{}:
      ((room - w) / 2 : U32)
    case View.text_end{}:
      (room - w : U32)

# Where a line w wide starts in a room: by its align, at the start when it overflows (as CSS does).
def talign.off(+a: View.TextAlign, +room: U32, +w: U32) -> U32:
  pick(U32, (w > room : U32), 0, talign.by(a, room, w))

# ---------- Box sizes ----------

# A box's outer width for what its parent gives (the rules above).
def box_w(+l: View.Lay, +hi: U32, +w: U32, +exact: Bool) -> U32:
  +raw = pick(U32, size.is_fix(lay.w(l)), size.px(lay.w(l)), pick(U32, size.is_fill(lay.w(l)) || exact, w, U32.min(hi, w)))
  lim(raw, lay.min_w(l), lay.max_w(l))

# A box's outer height: given, fixed, or its content's plus its padding.
def box_h(+l: View.Lay, +ch: U32, +hh: Bool, +h: U32) -> U32:
  +raw = pick(U32, hh, h, pick(U32, size.is_fix(lay.h(l)), size.px(lay.h(l)), (ch + lay.pady(l) : U32)))
  lim(raw, lay.min_h(l), lay.max_h(l))

# Whether a box's height is known before its children are placed (given or fixed).
def known_h(+l: View.Lay, +hh: Bool) -> Bool:
  hh || size.is_fix(lay.h(l))

def geo(+l: View.Lay, +hi: U32, +w: U32, +exact: Bool, +hh: Bool, +h: U32) -> Geo:
  +bw = box_w(l, hi, w, exact)
  +known = known_h(l, hh)
  Geo{bw, sub0(bw, lay.padx(l)), known, pick(U32, known, sub0(box_h(l, 0, hh, h), lay.pady(l)), 0), hh, h}

def geo.w(+g: Geo) -> U32:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      w

def geo.iw(+g: Geo) -> U32:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      iw

def geo.known(+g: Geo) -> Bool:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      k

def geo.ih(+g: Geo) -> U32:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      ih

def geo.hh(+g: Geo) -> Bool:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      hh

def geo.h(+g: Geo) -> U32:
  match g:
    case Geo{w, iw, k, ih, hh, h}:
      h

# ---------- Environment ----------

def scroll0() -> Scrolled:
  Scrolled{0, 0, False{}}

# The light theme's colors (TOKENS.bend): color_bg, color_text_2 (ui.css's placeholder),
# color_accent at alpha 64.
def colors.light() -> Colors:
  Colors{Paint.hex(T.color_bg()), Paint.hex(T.color_text_2()), Paint.hex(T.color_accent()), 64}

# The fonts, nothing hovered, pressed or focused, no scroll moved, a window of w by h, light colors,
# estimated heights in virtual scrolls, no trace.
def env0(+ff: Face.Fonts, +w: U32, +h: U32) -> Env:
  Env{Text.fbox{ff}, 0, 0, 0, 0, 0, False{}, 0, 0, IMap.new(&2, Scrolled), w, h, colors.light(), False{}, False{}, 1}

# An Env from its fields in the order they had before `scale` (scale 1): callers that set every field
# build it with this, so a field added later does not change their code (`env.scaled` sets the scale).
def env.of(+ff: Text.Fbox, +hover: U32, +press: U32, +focus: U32, +caret: U32, +anchor: U32, +back: Bool, +sx: U32, +sy: U32, +scrolls: IMap.IMap<&2, Scrolled>, +w: U32, +h: U32, +co: Colors, +exact: Bool, +trace: Bool) -> Env:
  Env{ff, hover, press, focus, caret, anchor, back, sx, sy, scrolls, w, h, co, exact, trace, 1}

# The display's scale: how many pixels a point is (1: one pixel per point). Layout, spots, hit tests
# and scrolls are in points; what is painted is in pixels (see "Scale" in the header).
def env.scale(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      U32.max(sl, 1)

def env.scaled(+e: Env, +s: U32) -> Env:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, s}

def env.fonts(+e: Env) -> Text.Fbox:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      ff

def env.hover(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      hv

def env.press(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      pr

def env.focus(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      fc

def env.caret(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      ca

def env.anchor(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      an

def env.back(+e: Env) -> Bool:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      bk

def env.shift_x(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      sx

def env.shift_y(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      sy

def env.scroll(+e: Env, +id: U32) -> Scrolled:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      IMap.at(Scrolled, scroll0(), sc, id)

def env.win_w(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      ww

def env.win_h(+e: Env) -> U32:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      wh

def env.colors(+e: Env) -> Colors:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      co

def env.exact(+e: Env) -> Bool:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      ex

def env.trace(+e: Env) -> Bool:
  match e:
    case Env{ff, hv, pr, fc, ca, an, bk, sx, sy, sc, ww, wh, co, ex, tr, sl}:
      tr

def colors.bg(+c: Colors) -> U32:
  match c:
    case Colors{b, h, s, a}:
      b

def colors.hint(+c: Colors) -> U32:
  match c:
    case Colors{b, h, s, a}:
      h

def colors.sel(+c: Colors) -> U32:
  match c:
    case Colors{b, h, s, a}:
      s

def colors.sel_alpha(+c: Colors) -> U32:
  match c:
    case Colors{b, h, s, a}:
      a

def scroll.x(+s: Scrolled) -> U32:
  match s:
    case Scrolled{x, y, k}:
      x

def scroll.y(+s: Scrolled) -> U32:
  match s:
    case Scrolled{x, y, k}:
      y

def scroll.stuck(+s: Scrolled) -> Bool:
  match s:
    case Scrolled{x, y, k}:
      k

# The state of one id, as numbers: which of hover/press/focus it has, the caret, anchor, affinity and
# text shift when it is focused, its scroll state. A part's Laid is reused only when these are the same
# for every id in it.
def sig.one(+e: Env, +id: U32, acc: List<&2, U32>) -> List<&2, U32>:
  +fo = is_id(env.focus(e), id)
  +sc = env.scroll(e, id)
  id <> (b2u(is_id(env.hover(e), id)) + 2 * b2u(is_id(env.press(e), id)) + 4 * b2u(fo) + 8 * b2u(fo && env.back(e)) : U32) <> pick(U32, fo, env.caret(e), 0) <> pick(U32, fo, env.anchor(e), 0) <> pick(U32, fo, env.shift_x(e), 0) <> pick(U32, fo, env.shift_y(e), 0) <> scroll.x(sc) <> scroll.y(sc) <> b2u(scroll.stuck(sc)) <> acc

def sig.go(ids: List<&2, U32>, +e: Env, acc: List<&2, U32>) -> List<&2, U32>:
  match ids:
    case Nil{}:
      acc
    case Con{id, rest}:
      sig.go(rest, e, sig.one(e, id, acc))

# What an entry was placed with besides its spec and colors: the trace flag, the ground the fonts are
# marked for (a light or dark ground lifts glyph masks differently), and the state of every id in it.
def sig(+e: Env, +ids: List<&2, U32>) -> List<&2, U32>:
  sig.go(ids, e, [b2u(env.trace(e)), Face.ground_mode(Text.unbox(env.fonts(e))), env.scale(e)])

# ---------- Pens ----------

def face_eq(+a: Face.Face, +b: Face.Face) -> Bool:
  match a b:
    case Face.sans{x} Face.sans{y}:
      U32.is_eq(x, y)
    case Face.italic{x} Face.italic{y}:
      U32.is_eq(x, y)
    case Face.mono{} Face.mono{}:
      True{}
    case _ _:
      False{}

def lead_eq(+a: View.Leading, +b: View.Leading) -> Bool:
  match a b:
    case View.lh_px{x} View.lh_px{y}:
      U32.is_eq(x, y)
    case View.lh_pct{x} View.lh_pct{y}:
      U32.is_eq(x, y)
    case _ _:
      False{}

def wrap.code(+w: View.Wrap) -> U32:
  match w:
    case View.wrap{}:
      0
    case View.nowrap{}:
      1
    case View.ellipsis{}:
      2
    case View.pre{}:
      3
    case View.pre_wrap{}:
      4
    case View.break_any{}:
      5
    case View.pre_wrap_any{}:
      6

def ta.code(+a: View.TextAlign) -> U32:
  match a:
    case View.text_start{}:
      0
    case View.text_center{}:
      1
    case View.text_end{}:
      2

def pen_eq(+a: View.Pen, +b: View.Pen) -> Bool:
  match a b:
    case View.Pen{f1, s1, c1, l1, n1, w1, a1} View.Pen{f2, s2, c2, l2, n2, w2, a2}:
      face_eq(f1, f2) && U32.is_eq(s1, s2) && U32.is_eq(c1, c2) && lead_eq(l1, l2) && U32.is_eq(n1, n2) && U32.is_eq(wrap.code(w1), wrap.code(w2)) && U32.is_eq(ta.code(a1), ta.code(a2))

def pen.face(+p: View.Pen) -> Face.Face:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      f

def pen.size(+p: View.Pen) -> U32:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      s

def pen.color(+p: View.Pen) -> U32:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      c

def pen.line(+p: View.Pen) -> U32:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      n

def pen.wrap(+p: View.Pen) -> View.Wrap:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      w

def pen.align(+p: View.Pen) -> View.TextAlign:
  match p:
    case View.Pen{f, s, c, l, n, w, a}:
      a

def pen.style(+p: View.Pen, +tag: U32) -> Text.Style:
  Text.Style{tag, pen.face(p), pen.size(p)}

# Where the baseline sits in a line of height lh: the font's box (its own ascent and descent, which
# need not add up to the size) centered in the line, as CSS's half-leading does, the baseline `ascent`
# below its top.
def baseline(+ff: Text.Fbox, +face: Face.Face, +size: U32, +lh: U32) -> U32:
  ((lh + Face.ascent(Text.unbox(ff), face, size) - Face.descent(Text.unbox(ff), face, size)) / 2 : U32)

# ---------- States ----------

def over.skin(+o: View.Over) -> List<&2, View.SkinSet>:
  match o:
    case View.Over{s, i}:
      s

def over.ink(+o: View.Over) -> List<&2, View.InkSet>:
  match o:
    case View.Over{s, i}:
      i

def states.hover(+s: View.States) -> View.Over:
  match s:
    case View.States{h, p, f, d}:
      h

def states.press(+s: View.States) -> View.Over:
  match s:
    case View.States{h, p, f, d}:
      p

def states.focus(+s: View.States) -> View.Over:
  match s:
    case View.States{h, p, f, d}:
      f

def states.disabled(+s: View.States) -> View.Over:
  match s:
    case View.States{h, p, f, d}:
      d

def skin.when(+on: Bool, +o: View.Over, +s: View.Skin) -> View.Skin:
  pick(View.Skin, on, View.skin.all(over.skin(o), s), s)

# A box's skin with the edits of the states it is in, in VIEW.bend's order.
def skin.now(+lk: View.Look, +e: Env, +id: U32, +off: Bool) -> View.Skin:
  +st = look.states(lk)
  skin.when(off, states.disabled(st), skin.when(is_id(env.focus(e), id), states.focus(st), skin.when(is_id(env.press(e), id), states.press(st), skin.when(is_id(env.hover(e), id), states.hover(st), look.skin(lk)))))

# The color a list of ink edits leaves (the last color edit), or c.
def ink_col(es: List<&2, View.InkSet>, +c: U32) -> U32:
  match es:
    case Nil{}:
      c
    case Con{View.color{+k}, rest}:
      ink_col(rest, k)
    case Con{e, rest}:
      ink_col(rest, c)

def ink.own_col(+i: View.Ink, +up: U32) -> U32:
  match i:
    case View.Ink{f, z, c, l, w, a}:
      View.inh(U32, c, up)

def col.when(+on: Bool, +o: View.Over, +c: U32) -> U32:
  pick(U32, on, ink_col(over.ink(o), c), c)

# A box's text color: its own (or inherited) with the color edits of its states.
def col.now(+lk: View.Look, +e: Env, +id: U32, +off: Bool, +up: U32) -> U32:
  +st = look.states(lk)
  col.when(off, states.disabled(st), col.when(is_id(env.focus(e), id), states.focus(st), col.when(is_id(env.press(e), id), states.press(st), col.when(is_id(env.hover(e), id), states.hover(st), ink.own_col(look.ink(lk), up)))))

def skin.op(+s: View.Skin) -> U32:
  match s:
    case View.Skin{bg, bd, r, op, rg, cl, sh}:
      op

def skin.radius(+s: View.Skin) -> U32:
  match s:
    case View.Skin{bg, bd, r, op, rg, cl, sh}:
      r

def skin.clip(+s: View.Skin) -> Bool:
  match s:
    case View.Skin{bg, bd, r, op, rg, cl, sh}:
      cl

# The color behind what a box paints: its background, else what was behind it.
def skin.under(+s: View.Skin, +up: U32) -> U32:
  match s:
    case View.Skin{View.rgb{c}, bd, r, op, rg, cl, sh}:
      mix(up, c, op)
    case _:
      up

def sides.all(+s: View.Sides) -> Bool:
  match s:
    case View.Sides{t, r, b, l}:
      t && r && b && l

# How far in a box's children are clipped: its border's width when the border is on every side.
def skin.inset(+s: View.Skin) -> U32:
  match s:
    case View.Skin{bg, View.Border{w, c, sd}, r, op, rg, cl, sh}:
      pick(U32, sides.all(sd), w, 0)

# ---------- Painting a box ----------

def opt(-A: Data, +c: Bool, +x: A, +rest: List<&2, A>) -> List<&2, A>:
  pick(List<&2, A>, c, x <> rest, rest)

def ring.items(+rg: View.Ring, +r: U32, +op: U32, +w: U32, +h: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match rg:
    case View.Ring{+rw, +c, +off}:
      +d = (rw + off : U32)
      opt(Paint.Item, (rw > 0 : U32), Paint.Ring{Paint.neg(d), Paint.neg(d), (w + 2 * d : U32), (h + 2 * d : U32), pick(U32, (r > 0 : U32), (r + d : U32), 0), rw, c, op}, rest)

def bg.items(+bg: View.Color, +r: U32, +op: U32, +w: U32, +h: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match bg:
    case View.clear{}:
      rest
    case View.rgb{c}:
      Paint.Fill{0, 0, w, h, r, c, op} <> rest

def side.items(+sd: View.Sides, +bw: U32, +c: U32, +op: U32, +w: U32, +h: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match sd:
    case View.Sides{t, r, b, l}:
      opt(Paint.Item, t, Paint.Fill{0, 0, w, bw, 0, c, op}, opt(Paint.Item, r, Paint.Fill{(w - bw : U32), 0, bw, h, 0, c, op}, opt(Paint.Item, b, Paint.Fill{0, (h - bw : U32), w, bw, 0, c, op}, opt(Paint.Item, l, Paint.Fill{0, 0, bw, h, 0, c, op}, rest))))

def border.items(+bd: View.Border, +r: U32, +op: U32, +w: U32, +h: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match bd:
    case View.Border{+bw, +c, +sd}:
      pick(List<&2, Paint.Item>, U32.is_eq(bw, 0), rest, pick(List<&2, Paint.Item>, sides.all(sd), Paint.Ring{0, 0, w, h, r, bw, c, op} <> rest, side.items(sd, bw, c, op, w, h, rest)))

# The children's items, inside a Clip when the box clips.
def clip.items(+clip: Bool, +inset: U32, +r: U32, +w: U32, +h: U32, +inner: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  pick(List<&2, Paint.Item>, clip && Bool.not(is_nil(Paint.Item, inner)), [Paint.Clip{inset, inset, sub0(w, (2 * inset : U32)), sub0(h, (2 * inset : U32)), sub0(r, inset), inner}], inner)

# A box of w by h painted in its skin, the children's items (already placed) inside.
def box.items(+s: View.Skin, +w: U32, +h: U32, +inner: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match s:
    case View.Skin{bg, bd, +r, +op, rg, cl, sh}:
      ring.items(rg, r, op, w, h, bg.items(bg, r, op, w, h, border.items(bd, r, op, w, h, clip.items(cl, skin.inset(s), r, w, h, inner))))

# A box's skin without its clip (a scroll clips its own way).
def skin.noclip(+s: View.Skin) -> View.Skin:
  match s:
    case View.Skin{bg, bd, r, op, rg, cl, sh}:
      View.Skin{bg, bd, r, op, rg, False{}, sh}

# The one place where an icon is drawn (ICON.bend): `name` is the Lucide id, w by h the box, col the
# pen's color (with the box's states). Opaque: ICON's own items; translucent (a disabled button's
# icon): its strokes in one InkA at the alpha, placed as ICON places them (the box's shorter side,
# centered on whole pixels).
def icon.alpha(+go: Bool, +name: String, +w: U32, +h: U32, +col: U32, +alpha: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match go:
    case True{}:
      Icon.items(name, w, h, col, rest)
    case False{}:
      +size = U32.min(w, h)
      Paint.InkA{Icon.strokes(name, U32.to_f32(Icon.inset(w, size)), U32.to_f32(Icon.inset(h, size)), U32.to_f32(size), col, Nil{}), alpha} <> rest

def icon_items(+name: String, +w: U32, +h: U32, +col: U32, +alpha: U32, +rest: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  icon.alpha((alpha >= 255 : U32), name, w, h, col, alpha, rest)

# ---------- Spots ----------

def spot.own(-Ev: Data, +on: List<&2, Web.DomEvent<Ev>>, +id: U32, +off: Bool, +w: U32, +h: U32, +rest: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  opt(Spot<Ev>, Bool.not(off) && Bool.not(is_nil(Web.DomEvent<Ev>, on)), Box{0, 0, w, h, hit{id, on}}, rest)

def spot.trace(-Ev: Data, +tr: Bool, +label: String, +w: U32, +h: U32, +rest: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  opt(Spot<Ev>, tr, Box{0, 0, w, h, node{label}}, rest)

def shift(-Ev: Data, +x: U32, +y: U32, +ss: List<&2, Spot<Ev>>, +rest: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  pick(List<&2, Spot<Ev>>, is_nil(Spot<Ev>, ss), rest, Shift{x, y, ss} <> rest)

# ---------- Laid ----------

def laid0(-Ev: Data) -> Laid<Ev>:
  Laid{0, 0, Nil{}, Nil{}, Nil{}, Nil{}, Rk0{}, Nil{}}

def laid.ink(-Ev: Data, +l: Laid<Ev>) -> Rk:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      ik

def laid.nodes(-Ev: Data, +l: Laid<Ev>) -> List<&2, Nd<Ev>>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      nd

# ---------- Ink: where paint reaches ----------

def rk.lt(+a: U32, +b: U32) -> Bool:
  Paint.lt_signed(a, b)

def rk.min(+a: U32, +b: U32) -> U32:
  pick(U32, rk.lt(a, b), a, b)

def rk.max(+a: U32, +b: U32) -> U32:
  pick(U32, rk.lt(a, b), b, a)

def rk.mk(+x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Rk:
  pick(Rk, rk.lt(x0, x1) && rk.lt(y0, y1), Rk{x0, y0, x1, y1}, Rk0{})

def rk.box(+x: U32, +y: U32, +w: U32, +h: U32) -> Rk:
  rk.mk(x, y, (x + w : U32), (y + h : U32))

# Everything: the clip around a node that nothing clips.
def rk.all() -> Rk:
  Rk{2147483648, 2147483648, 2147483647, 2147483647}

def rk.union(+a: Rk, +b: Rk) -> Rk:
  match a b:
    case Rk{+a0, +a1, +a2, +a3} Rk{+b0, +b1, +b2, +b3}:
      Rk{rk.min(a0, b0), rk.min(a1, b1), rk.max(a2, b2), rk.max(a3, b3)}
    case Rk{+a0, +a1, +a2, +a3} _:
      Rk{a0, a1, a2, a3}
    case _ Rk{+b0, +b1, +b2, +b3}:
      Rk{b0, b1, b2, b3}
    case _ _:
      Rk0{}

def rk.shift(+a: Rk, +dx: U32, +dy: U32) -> Rk:
  match a:
    case Rk{+a0, +a1, +a2, +a3}:
      Rk{(a0 + dx : U32), (a1 + dy : U32), (a2 + dx : U32), (a3 + dy : U32)}
    case _:
      Rk0{}

# The part of a inside c.
def rk.meet(+a: Rk, +c: Rk) -> Rk:
  match a c:
    case Rk{+a0, +a1, +a2, +a3} Rk{+c0, +c1, +c2, +c3}:
      rk.mk(rk.max(a0, c0), rk.max(a1, c1), rk.min(a2, c2), rk.min(a3, c3))
    case _ _:
      Rk0{}

def rk.cut(+a: Rk, +x: U32, +y: U32, +w: U32, +h: U32) -> Rk:
  rk.meet(a, Rk{x, y, (x + w : U32), (y + h : U32)})

def marks.ink(ms: List<&2, Paint.Placed>, +dx: U32, +dy: U32) -> Rk:
  match ms:
    case Nil{}:
      Rk0{}
    case Con{Paint.Placed{+gx, +gy, Mask.Mask{+mx, +my, +mw, +mh, ss}}, rest}:
      rk.union(rk.box((dx + gx + mx : U32), (dy + gy + my : U32), mw, mh), marks.ink(rest, dx, dy))

# Where a display list's paint reaches (fills, rings, glyph masks, through offsets and clips; strokes
# are not read: an icon adds its own box). Used on a leaf's own items only (a text, a flow, a field, a
# box's own skin), never on its children's: those keep their own `ink`.
def items.ink(items: List<&2, Paint.Item>, +dx: U32, +dy: U32) -> Rk:
  match items:
    case Nil{}:
      Rk0{}
    case Con{Paint.Fill{+x, +y, +w, +h, r, c, a}, rest}:
      rk.union(rk.box((dx + x : U32), (dy + y : U32), w, h), items.ink(rest, dx, dy))
    case Con{Paint.Ring{+x, +y, +w, +h, r, wd, c, a}, rest}:
      rk.union(rk.box((dx + x : U32), (dy + y : U32), w, h), items.ink(rest, dx, dy))
    case Con{Paint.Glyphs{c, a, ms}, rest}:
      rk.union(marks.ink(ms, dx, dy), items.ink(rest, dx, dy))
    case Con{Paint.Offset{+x, +y, inner}, rest}:
      rk.union(items.ink(inner, (dx + x : U32), (dy + y : U32)), items.ink(rest, dx, dy))
    case Con{Paint.Clip{+x, +y, +w, +h, r, inner}, rest}:
      rk.union(rk.cut(items.ink(inner, dx, dy), (dx + x : U32), (dy + y : U32), w, h), items.ink(rest, dx, dy))
    case Con{i, rest}:
      items.ink(rest, dx, dy)

# Signed division by s rounding down and up (a glyph's pixels to the points that hold them).
def rk.fdiv(+a: U32, +s: U32) -> U32:
  pick(U32, Paint.is_neg(a), Paint.neg(((Paint.neg(a) + s - 1) / s : U32)), (a / s : U32))

def rk.cdiv(+a: U32, +s: U32) -> U32:
  pick(U32, Paint.is_neg(a), Paint.neg((Paint.neg(a) / s : U32)), ((a + s - 1) / s : U32))

# A glyph run's ink in points when it was drawn at scale s (its masks in pixels, from the same origin).
def marks.ink.s(ms: List<&2, Paint.Placed>, +dx: U32, +dy: U32, +s: U32) -> Rk:
  match ms:
    case Nil{}:
      Rk0{}
    case Con{Paint.Placed{+gx, +gy, Mask.Mask{+mx, +my, +mw, +mh, ss}}, rest}:
      +x0 = (gx + mx : U32)
      +y0 = (gy + my : U32)
      rk.union(rk.mk((dx + rk.fdiv(x0, s) : U32), (dy + rk.fdiv(y0, s) : U32), (dx + rk.cdiv((x0 + mw : U32), s) : U32), (dy + rk.cdiv((y0 + mh : U32), s) : U32)), marks.ink.s(rest, dx, dy, s))

# `items.ink` for a leaf laid out at scale s: everything in points but its glyph runs, in pixels.
def items.ink.s(items: List<&2, Paint.Item>, +dx: U32, +dy: U32, +s: U32) -> Rk:
  match items:
    case Nil{}:
      Rk0{}
    case Con{Paint.Fill{+x, +y, +w, +h, r, c, a}, rest}:
      rk.union(rk.box((dx + x : U32), (dy + y : U32), w, h), items.ink.s(rest, dx, dy, s))
    case Con{Paint.Ring{+x, +y, +w, +h, r, wd, c, a}, rest}:
      rk.union(rk.box((dx + x : U32), (dy + y : U32), w, h), items.ink.s(rest, dx, dy, s))
    case Con{Paint.Glyphs{c, a, ms}, rest}:
      rk.union(marks.ink.s(ms, dx, dy, s), items.ink.s(rest, dx, dy, s))
    case Con{Paint.Offset{+x, +y, inner}, rest}:
      rk.union(items.ink.s(inner, (dx + x : U32), (dy + y : U32), s), items.ink.s(rest, dx, dy, s))
    case Con{Paint.Clip{+x, +y, +w, +h, r, inner}, rest}:
      rk.union(rk.cut(items.ink.s(inner, dx, dy, s), (dx + x : U32), (dy + y : U32), w, h), items.ink.s(rest, dx, dy, s))
    case Con{i, rest}:
      items.ink.s(rest, dx, dy, s)

def nshift(-Ev: Data, +x: U32, +y: U32, +ns: List<&2, Nd<Ev>>, +rest: List<&2, Nd<Ev>>) -> List<&2, Nd<Ev>>:
  pick(List<&2, Nd<Ev>>, is_nil(Nd<Ev>, ns), rest, NShift{x, y, ns} <> rest)

# A node's own spot node (a hit with handlers, as `spot.own`) around its kids, or the kids alone.
def own.node(-Ev: Data, +on: List<&2, Web.DomEvent<Ev>>, +id: U32, +off: Bool, +w: U32, +h: U32, +ink: Rk, +kids: List<&2, Nd<Ev>>) -> List<&2, Nd<Ev>>:
  pick(List<&2, Nd<Ev>>, Bool.not(off) && Bool.not(is_nil(Web.DomEvent<Ev>, on)), [Nd{0, 0, w, h, hit{id, on}, ink, kids}], kids)

# Hit boxes (a flow's links) as leaf nodes.
def hits.nodes(-Ev: Data, ss: List<&2, Spot<Ev>>) -> List<&2, Nd<Ev>>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{Box{+x, +y, +w, +h, +what}, rest}:
      Nd{x, y, w, h, what, rk.box(x, y, w, h), Nil{}} <> hits.nodes(Ev, rest)
    case Con{sp, rest}:
      hits.nodes(Ev, rest)

def kids.ink(-Ev: Data, ls: List<&2, Laid<Ev>>, +xs: List<&2, U32>, +ys: List<&2, U32>, +dx: U32, +dy: U32) -> Rk:
  match ls xs ys:
    case Con{+l, rest} Con{+x, xr} Con{+y, yr}:
      rk.union(rk.shift(laid.ink(Ev, l), (x + dx : U32), (y + dy : U32)), kids.ink(Ev, rest, xr, yr, dx, dy))
    case _ _ _:
      Rk0{}

# Children's nodes, in tree order (the order of their layers in `pend`).
def kids.nodes(-Ev: Data, ls: List<&2, Laid<Ev>>, +xs: List<&2, U32>, +ys: List<&2, U32>, +dx: U32, +dy: U32) -> List<&2, Nd<Ev>>:
  match ls xs ys:
    case Con{+l, rest} Con{+x, xr} Con{+y, yr}:
      nshift(Ev, (x + dx : U32), (y + dy : U32), laid.nodes(Ev, l), kids.nodes(Ev, rest, xr, yr, dx, dy))
    case _ _ _:
      Nil{}

def laid.w(-Ev: Data, +l: Laid<Ev>) -> U32:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      w

def laid.h(-Ev: Data, +l: Laid<Ev>) -> U32:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      h

def laid.items(-Ev: Data, +l: Laid<Ev>) -> List<&2, Paint.Item>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      i

def laid.spots(-Ev: Data, +l: Laid<Ev>) -> List<&2, Spot<Ev>>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      s

def laid.pend(-Ev: Data, +l: Laid<Ev>) -> List<&2, Pend<Ev>>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      p

def laid.scrolls(-Ev: Data, +l: Laid<Ev>) -> List<&2, ScrollOut>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      so

def first(-Ev: Data, +ls: List<&2, Laid<Ev>>) -> Laid<Ev>:
  match ls:
    case Nil{}:
      laid0(Ev)
    case Con{l, rest}:
      l

def placed.laids(-Ev: Data, +p: Placed<Ev>) -> List<&2, Laid<Ev>>:
  match p:
    case Placed{ls, a}:
      ls

def placed.acc(-Ev: Data, +p: Placed<Ev>) -> Acc<Ev>:
  match p:
    case Placed{ls, a}:
      a

def laids.ws(-Ev: Data, ls: List<&2, Laid<Ev>>) -> List<&2, U32>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      laid.w(Ev, l) <> laids.ws(Ev, rest)

def laids.hs(-Ev: Data, ls: List<&2, Laid<Ev>>) -> List<&2, U32>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      laid.h(Ev, l) <> laids.hs(Ev, rest)

# Pass two's results over pass one's, where pass two placed the child.
def laids.merge(-Ev: Data, a: List<&2, Laid<Ev>>, b: List<&2, Laid<Ev>>, ss: List<&2, Spec<Ev>>) -> List<&2, Laid<Ev>>:
  match a b ss:
    case Con{x, r} Con{y, t} Con{Skip{}, u}:
      x <> laids.merge(Ev, r, t, u)
    case Con{x, r} Con{y, t} Con{s, u}:
      y <> laids.merge(Ev, r, t, u)
    case a _ _:
      a

# The children's display items, each in an Offset at its place (an empty one is left out).
def kids.items(-Ev: Data, ls: List<&2, Laid<Ev>>, +xs: List<&2, U32>, +ys: List<&2, U32>, +dx: U32, +dy: U32) -> List<&2, Paint.Item>:
  match ls xs ys:
    case Con{+l, rest} Con{+x, xr} Con{+y, yr}:
      opt(Paint.Item, Bool.not(is_nil(Paint.Item, laid.items(Ev, l))), Paint.Offset{(x + dx : U32), (y + dy : U32), laid.items(Ev, l)}, kids.items(Ev, rest, xr, yr, dx, dy))
    case _ _ _:
      Nil{}

# The children's spots, the last child first (it is in front).
def kids.spots(-Ev: Data, ls: List<&2, Laid<Ev>>, +xs: List<&2, U32>, +ys: List<&2, U32>, +dx: U32, +dy: U32, acc: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  match ls xs ys:
    case Con{+l, rest} Con{+x, xr} Con{+y, yr}:
      kids.spots(Ev, rest, xr, yr, dx, dy, shift(Ev, (x + dx : U32), (y + dy : U32), laid.spots(Ev, l), acc))
    case _ _ _:
      acc

def kids.pend(-Ev: Data, ls: List<&2, Laid<Ev>>) -> List<&2, Pend<Ev>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{+l, rest}:
      cat(Pend<Ev>, laid.pend(Ev, l), kids.pend(Ev, rest))

def kids.scrolls(-Ev: Data, ls: List<&2, Laid<Ev>>) -> List<&2, ScrollOut>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{+l, rest}:
      cat(ScrollOut, laid.scrolls(Ev, l), kids.scrolls(Ev, rest))

# ---------- Measure: the View tree as an M tree ----------

def events(-Ev: Data, as: List<&2, Web.Attr<Ev>>) -> List<&2, Web.DomEvent<Ev>>:
  match as:
    case Nil{}:
      Nil{}
    case Con{Web.on{e}, rest}:
      e <> events(Ev, rest)
    case Con{a, rest}:
      events(Ev, rest)

def attr.off(-Ev: Data, +a: Web.Attr<Ev>) -> Bool:
  match a:
    case Web.attr{n, v}:
      String.eq(n, "disabled") || (String.eq(n, "aria-disabled") && String.eq(v, "true"))
    case _:
      False{}

# Whether the attributes say the node is disabled.
def disabled(-Ev: Data, as: List<&2, Web.Attr<Ev>>) -> Bool:
  match as:
    case Nil{}:
      False{}
    case Con{a, rest}:
      attr.off(Ev, a) || disabled(Ev, rest)

def m.flow(-Ev: Data, +m: M<Ev>) -> Bool:
  match m:
    case Ml{z, at, kid}:
      False{}
    case _:
      True{}

def m.lo(-Ev: Data, +m: M<Ev>) -> U32:
  match m:
    case Mt{me, p}:
      Text.min_px(me)
    case Mb{t, i, o, f, lk, p, b, lo, hi}:
      lo
    case Ml{z, at, kid}:
      0
    case Mp{k, v, p, mi, o, kid, lo, hi, kp}:
      lo
    case Mm{i, kid, lo, hi}:
      lo
    case _:
      0

def m.hi(-Ev: Data, +m: M<Ev>) -> U32:
  match m:
    case Mt{me, p}:
      Text.max_px(me)
    case Mb{t, i, o, f, lk, p, b, lo, hi}:
      hi
    case Ml{z, at, kid}:
      0
    case Mp{k, v, p, mi, o, kid, lo, hi, kp}:
      hi
    case Mm{i, kid, lo, hi}:
      hi
    case _:
      0

def ms.count(-Ev: Data, ms: List<&2, M<Ev>>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{+m, rest}:
      (b2u(m.flow(Ev, m)) + ms.count(Ev, rest) : U32)

def ms.sum_lo(-Ev: Data, ms: List<&2, M<Ev>>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{+m, rest}:
      (m.lo(Ev, m) + ms.sum_lo(Ev, rest) : U32)

def ms.sum_hi(-Ev: Data, ms: List<&2, M<Ev>>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{+m, rest}:
      (m.hi(Ev, m) + ms.sum_hi(Ev, rest) : U32)

def ms.max_lo(-Ev: Data, ms: List<&2, M<Ev>>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{+m, rest}:
      U32.max(m.lo(Ev, m), ms.max_lo(Ev, rest))

def ms.max_hi(-Ev: Data, ms: List<&2, M<Ev>>) -> U32:
  match ms:
    case Nil{}:
      0
    case Con{+m, rest}:
      U32.max(m.hi(Ev, m), ms.max_hi(Ev, rest))

# A box's intrinsic widths from its content's: fixed, or content plus padding, then min/max.
def outer(+l: View.Lay, +c: U32) -> U32:
  lim(pick(U32, size.is_fix(lay.w(l)), size.px(lay.w(l)), (c + lay.padx(l) : U32)), lay.min_w(l), lay.max_w(l))

def content.lo(-Ev: Data, +l: View.Lay, +ms: List<&2, M<Ev>>) -> U32:
  pick(U32, is_dir_row(lay.dir(l)), pick(U32, lay.wrap(l), ms.max_lo(Ev, ms), (ms.sum_lo(Ev, ms) + gaps(ms.count(Ev, ms), lay.gap(l)) : U32)), ms.max_lo(Ev, ms))

def content.hi(-Ev: Data, +l: View.Lay, +ms: List<&2, M<Ev>>) -> U32:
  pick(U32, is_dir_row(lay.dir(l)), (ms.sum_hi(Ev, ms) + gaps(ms.count(Ev, ms), lay.gap(l)) : U32), ms.max_hi(Ev, ms))

def mk.el(-Ev: Data, +tag: String, +as: List<&2, Web.Attr<Ev>>, +lk: View.Look, +p: View.Pen, +ms: List<&2, M<Ev>>, +id: U32) -> M<Ev>:
  +l = look.lay(lk)
  Mb{tag, id, events(Ev, as), disabled(Ev, as), lk, p, kids{ms}, outer(l, content.lo(Ev, l, ms)), outer(l, content.hi(Ev, l, ms))}

def mk.pane(-Ev: Data, +tag: String, +as: List<&2, Web.Attr<Ev>>, +lk0: View.Look, +p: View.Pen, +id: U32, +ax: View.Axis, +stick: Bool, +ms: List<&2, M<Ev>>) -> M<Ev>:
  +lk = pick(View.Look, axis.vert(ax), look.vfill(lk0), lk0)
  +l = lay.as_col(look.lay(lk))
  Mb{tag, id, events(Ev, as), disabled(Ev, as), lk, p, pane{ax, stick, ms}, outer(l, content.lo(Ev, l, ms)), outer(l, content.hi(Ev, l, ms))}

def mk.text(-Ev: Data, +ff: Text.Fbox, +p: View.Pen, s: String) -> M<Ev>:
  Mt{Text.measure1(Text.unbox(ff), Text.mode(pen.wrap(p)), pen.style(p, 0), s), p}

def mk.icon(-Ev: Data, +as: List<&2, Web.Attr<Ev>>, +lk: View.Look, +p: View.Pen, +name: String, +id: U32) -> M<Ev>:
  +l = look.lay(lk)
  Mb{"icon", id, events(Ev, as), disabled(Ev, as), lk, p, glyph{name}, outer(l, 0), outer(l, 0)}

def mk.field(-Ev: Data, +ff: Text.Fbox, +tag: String, +as: List<&2, Web.Attr<Ev>>, +lk: View.Look, +p: View.Pen, +id: U32, +value: String, +hint: String, +lines: U32) -> M<Ev>:
  +l = look.lay(lk)
  +md = Text.field_mode((lines > 1 : U32))
  +vm = Text.measure1(Text.unbox(ff), md, pen.style(p, 0), value)
  +hm = Text.measure1(Text.unbox(ff), md, pen.style(p, 0), hint)
  Mb{tag, id, events(Ev, as), disabled(Ev, as), lk, p, input{vm, hm, String.is_empty(value), lines}, outer(l, 0), outer(l, (U32.max(Text.max_px(vm), Text.max_px(hm)) + 1 : U32))}

# Whether a span's chip skin paints anything (a fill or a border).
def skin.paints(+s: View.Skin) -> Bool:
  match s:
    case View.Skin{View.rgb{c}, bd, r, op, rg, cl, sh}:
      True{}
    case View.Skin{bg, View.Border{w, c, sd}, r, op, rg, cl, sh}:
      (w > 0 : U32)

# A chip's side padding, in 1/64 px: ui.css's `.prose code` (padding: 0 var(--space-1)). VIEW's span
# says its chip with a Skin only, which has no padding, so every chip gets this one.
def chip.pad64() -> U32:
  (T.space_1() * 64 : U32)

# Each span's side pad, in order: a chip's pad, else 0.
def spans.pads(-Ev: Data, ss: List<&2, View.Span<Ev>>) -> List<&2, U32>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{View.plain{t}, rest}:
      0 <> spans.pads(Ev, rest)
    case Con{View.span{tag, as, ink, +chip, t}, rest}:
      pick(U32, skin.paints(chip), chip.pad64(), 0) <> spans.pads(Ev, rest)

# A flow's spans as TEXT.bend's runs (span k tagged k) and as what painting needs (by k).
def spans.runs(-Ev: Data, ss: List<&2, View.Span<Ev>>, +p: View.Pen, +k: U32) -> List<&2, Text.Run>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{View.plain{t}, rest}:
      Text.Run{pen.style(p, 0), t} <> spans.runs(Ev, rest, p, (k + 1 : U32))
    case Con{View.span{tag, as, ink, chip, t}, rest}:
      Text.Run{pen.style(View.pen(p, View.ink(ink)), k), t} <> spans.runs(Ev, rest, p, (k + 1 : U32))

def spans.at(-Ev: Data, ss: List<&2, View.Span<Ev>>, +k: U32, m: IMap.IMap<&2, SpanAt<Ev>>) -> IMap.IMap<&2, SpanAt<Ev>>:
  match ss:
    case Nil{}:
      m
    case Con{View.plain{t}, rest}:
      spans.at(Ev, rest, (k + 1 : U32), m)
    case Con{View.span{tag, as, ink, chip, t}, rest}:
      spans.at(Ev, rest, (k + 1 : U32), IMap.set(&2, SpanAt<Ev>, m, k, SpanAt{ink, chip, events(Ev, as)}))

def mk.flow(-Ev: Data, +ff: Text.Fbox, +tag: String, +as: List<&2, Web.Attr<Ev>>, +lk: View.Look, +p: View.Pen, +ss: List<&2, View.Span<Ev>>, +id: U32) -> M<Ev>:
  +l = look.lay(lk)
  +me = Text.measure.padded(Text.unbox(ff), Text.mode(pen.wrap(p)), spans.runs(Ev, ss, p, 1), spans.pads(Ev, ss))
  Mb{tag, id, events(Ev, as), disabled(Ev, as), lk, p, para{me, spans.at(Ev, ss, 1, IMap.new(&2, SpanAt<Ev>))}, outer(l, Text.min_px(me)), outer(l, Text.max_px(me))}

def mk.mark(-Ev: Data, +id: U32, +ms: List<&2, M<Ev>>) -> M<Ev>:
  Mm{id, ms, ms.max_lo(Ev, ms), ms.max_hi(Ev, ms)}

def mk.miss(-Ev: Data, +key: U32, +ver: U32, +p: View.Pen, +mid: U32, +ms: List<&2, M<Ev>>) -> M<Ev>:
  Mp{key, ver, p, mid, None{}, ms, ms.max_lo(Ev, ms), ms.max_hi(Ev, ms), True{}}

def mk.hit(-Ev: Data, +key: U32, +ver: U32, +p: View.Pen, +mid: U32, +e: Entry<Ev>) -> M<Ev>:
  match e:
    case Entry{v, ep, em, inn, kid, +lo, +hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}:
      Mp{key, ver, p, mid, Some{e}, kid, lo, hi, True{}}

def entry.ver(-Ev: Data, +e: Entry<Ev>) -> U32:
  match e:
    case Entry{v, ep, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}:
      v

def entry.pen(-Ev: Data, +e: Entry<Ev>) -> View.Pen:
  match e:
    case Entry{v, ep, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}:
      ep

def entry.mid(-Ev: Data, +e: Entry<Ev>) -> U32:
  match e:
    case Entry{v, ep, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}:
      em

def entry.inner(-Ev: Data, +e: Entry<Ev>) -> List<&2, U32>:
  match e:
    case Entry{v, ep, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, op, u, l}:
      inn

def cache.parts(-Ev: Data, +c: Cache<Ev>) -> IMap.IMap<&2, Entry<Ev>>:
  match c:
    case Cache{g, pa, pn, gl}:
      pa

def cache.panes(-Ev: Data, +c: Cache<Ev>) -> IMap.IMap<&2, VS<Ev>>:
  match c:
    case Cache{g, pa, pn, gl}:
      pn

def cache.gen(-Ev: Data, +c: Cache<Ev>) -> U32:
  match c:
    case Cache{g, pa, pn, gl}:
      g

# ---------- What a part holds: ids, nested parts ----------

# Every id that can change how a part looks: its nodes' ids (own or given by a mark, with or without
# events), its marks', fields' and scrolls' ids, and those of the parts nested in it.
def m.ids(-Ev: Data, ms: List<&2, M<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match ms:
    case Nil{}:
      acc
    case Con{Mb{t, +id, o, f, lk, p, kids{ks}, lo, hi}, rest}:
      m.ids(Ev, rest, m.ids(Ev, ks, opt(U32, U32.is_ne(id, 0), id, acc)))
    case Con{Mb{t, +id, o, f, lk, p, pane{ax, sk, ks}, lo, hi}, rest}:
      m.ids(Ev, rest, m.ids(Ev, ks, opt(U32, U32.is_ne(id, 0), id, acc)))
    case Con{Mb{t, +id, o, f, lk, p, b, lo, hi}, rest}:
      m.ids(Ev, rest, opt(U32, U32.is_ne(id, 0), id, acc))
    case Con{Ml{z, at, kid}, rest}:
      m.ids(Ev, rest, m.ids(Ev, kid, acc))
    case Con{Mp{k, v, p, +mid, o, kid, lo, hi, kp}, rest}:
      m.ids(Ev, rest, m.ids(Ev, kid, opt(U32, U32.is_ne(mid, 0), mid, acc)))
    case Con{Mm{+id, kid, lo, hi}, rest}:
      m.ids(Ev, rest, m.ids(Ev, kid, id <> acc))
    case Con{m, rest}:
      m.ids(Ev, rest, acc)

# Whether a tree holds no part and no scroll of parts: only such a part's Laid is reused whole (a
# part holding others is placed again from its measured tree, its inner parts reused one by one).
def m.leaf(-Ev: Data, ms: List<&2, M<Ev>>) -> Bool:
  match ms:
    case Nil{}:
      True{}
    case Con{Mb{t, id, o, f, lk, p, kids{ks}, lo, hi}, rest}:
      m.leaf(Ev, ks) && m.leaf(Ev, rest)
    case Con{Mb{t, id, o, f, lk, p, pane{ax, sk, ks}, lo, hi}, rest}:
      m.leaf(Ev, ks) && m.leaf(Ev, rest)
    case Con{Mb{t, id, o, f, lk, p, vpane{sk, vs}, lo, hi}, rest}:
      False{}
    case Con{Ml{z, at, kid}, rest}:
      m.leaf(Ev, kid) && m.leaf(Ev, rest)
    case Con{Mp{k, v, p, mid, o, kid, lo, hi, kp}, rest}:
      False{}
    case Con{Mm{id, kid, lo, hi}, rest}:
      m.leaf(Ev, kid) && m.leaf(Ev, rest)
    case Con{m, rest}:
      m.leaf(Ev, rest)

# The parts nested in a tree outside any scroll, as key, ver, mark id, in tree order.
def m.inner(-Ev: Data, ms: List<&2, M<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match ms:
    case Nil{}:
      acc
    case Con{Mb{t, id, o, f, lk, p, kids{ks}, lo, hi}, rest}:
      m.inner(Ev, rest, m.inner(Ev, ks, acc))
    case Con{Ml{z, at, kid}, rest}:
      m.inner(Ev, rest, m.inner(Ev, kid, acc))
    case Con{Mp{+k, +v, p, +mid, o, kid, lo, hi, kp}, rest}:
      m.inner(Ev, rest, mid <> v <> k <> acc)
    case Con{Mm{id, kid, lo, hi}, rest}:
      m.inner(Ev, rest, m.inner(Ev, kid, acc))
    case Con{m, rest}:
      m.inner(Ev, rest, acc)

# The same, read from a View tree (the part as the program gives it now), in the same order.
def v.inner(-Ev: Data, +d: Nat, +ns: List<&2, View.Node<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match d ns:
    case 0n _:
      acc
    case _ Nil{}:
      acc
    case 1n+e Con{View.el{t, as, lk, ks}, rest}:
      v.inner(Ev, 1n+e, rest, v.inner(Ev, e, ks, acc))
    case 1n+e Con{View.layer{z, at, kid}, rest}:
      v.inner(Ev, 1n+e, rest, v.inner(Ev, e, {[kid] : List<&2, View.Node<Ev>>}, acc))
    case 1n+e Con{View.mark{+id, View.part{+k, +v}}, rest}:
      v.inner(Ev, 1n+e, rest, id <> v <> k <> acc)
    case 1n+e Con{View.mark{id, kid}, rest}:
      v.inner(Ev, 1n+e, rest, v.inner(Ev, e, {[kid] : List<&2, View.Node<Ev>>}, acc))
    case 1n+e Con{View.part{+k, +v}, rest}:
      v.inner(Ev, 1n+e, rest, 0 <> v <> k <> acc)
    case 1n+e Con{n, rest}:
      v.inner(Ev, 1n+e, rest, acc)

# ---------- Virtual scrolls: rows ----------

def chunk() -> U32:
  256

def row.key(-Ev: Data, +r: Row<Ev>) -> U32:
  match r:
    case Row{mid, k, v, h, w, m, e}:
      k

def row.h(-Ev: Data, +r: Row<Ev>) -> U32:
  match r:
    case Row{mid, k, v, h, w, m, e}:
      h

def row.w(-Ev: Data, +r: Row<Ev>) -> U32:
  match r:
    case Row{mid, k, v, h, w, m, e}:
      w

def row.same(-Ev: Data, +r: Row<Ev>, +mid: U32, +k: U32, +v: U32) -> Bool:
  match r:
    case Row{rm, rk, rv, h, w, m, e}:
      U32.is_eq(rm, mid) && U32.is_eq(rk, k) && U32.is_eq(rv, v)

# A scroll's children are rows when every one is a part or a mark right around a part, and it
# scrolls vertically.
# In the same walk, their number (acc starts at 1: 0 says they are not rows).
def vrows.n(-Ev: Data, ns: List<&2, View.Node<Ev>>, +acc: U32) -> U32:
  match ns:
    case Nil{}:
      acc
    case Con{View.part{k, v}, rest}:
      vrows.n(Ev, rest, (acc + 1 : U32))
    case Con{View.mark{i, View.part{k, v}}, rest}:
      vrows.n(Ev, rest, (acc + 1 : U32))
    case Con{n, rest}:
      0

# How a chunk's rows meet the next children, in one walk: 0 all the same (mark, key, ver), 1 the same
# keys in the same places (some ver or mark changed), 2 not (a row added, removed or moved).
# The same walk hands back the children after the chunk, for the next one (`bad`: a key differed).
type CR<-Ev: Data> is Data:
  CR{c: U32, rest: List<&2, View.Node<Ev>>}

def cls.go(-Ev: Data, rs: List<&2, Row<Ev>>, +ns: List<&2, View.Node<Ev>>, +same: Bool, +bad: Bool) -> CR<Ev>:
  match rs ns:
    case Nil{} _:
      CR{pick(U32, bad, 2, pick(U32, same, 0, 1)), ns}
    case Con{+r, rr} Con{View.part{+k, +v}, nr}:
      cls.go(Ev, rr, nr, same && row.same(Ev, r, 0, k, v), bad || U32.is_ne(row.key(Ev, r), k))
    case Con{+r, rr} Con{View.mark{+i, View.part{+k, +v}}, nr}:
      cls.go(Ev, rr, nr, same && row.same(Ev, r, i, k, v), bad || U32.is_ne(row.key(Ev, r), k))
    case Con{r, rr} Con{x, nr}:
      cls.go(Ev, rr, nr, same, True{})
    case _ Nil{}:
      CR{2, Nil{}}

def cr.c(-Ev: Data, +r: CR<Ev>) -> U32:
  match r:
    case CR{c, rest}:
      c

def cr.rest(-Ev: Data, +r: CR<Ev>) -> List<&2, View.Node<Ev>>:
  match r:
    case CR{c, rest}:
      rest

def drop.n(-Ev: Data, n: Nat, +ns: List<&2, View.Node<Ev>>) -> List<&2, View.Node<Ev>>:
  match n ns:
    case 0n _:
      ns
    case _ Nil{}:
      Nil{}
    case 1n+m Con{x, rest}:
      drop.n(Ev, m, rest)

# A child as a row, given the row with its key that was there: the same row when nothing changed; a
# new ver or mark keeps the old height (as an estimate: the row is placed again when it shows); a new
# key is not measured (it counts as the estimate).
def row.of(-Ev: Data, +mid: U32, +k: U32, +v: U32, +old: Maybe<&2, Row<Ev>>) -> Row<Ev>:
  match old:
    case Some{Row{om, ok, ov, +oh, +ow, m, e}}:
      pick(Row<Ev>, U32.is_eq(om, mid) && U32.is_eq(ok, k) && U32.is_eq(ov, v), Row{om, ok, ov, oh, ow, m, e}, Row{mid, k, v, pick(U32, U32.is_eq(ok, k), oh, 0), pick(U32, U32.is_eq(ok, k), ow, 0), Nil{}, None{}})
    case None{}:
      Row{mid, k, v, 0, 0, Nil{}, None{}}

def rows.head(-Ev: Data, +rs: List<&2, Row<Ev>>) -> Maybe<&2, Row<Ev>>:
  match rs:
    case Con{r, rest}:
      Some{r}
    case _:
      None{}

def rows.tail(-Ev: Data, +rs: List<&2, Row<Ev>>) -> List<&2, Row<Ev>>:
  match rs:
    case Con{r, rest}:
      rest
    case _:
      Nil{}

# Up to `n` children as rows, against the old rows at the same places.
def rows.build(-Ev: Data, n: Nat, +ns: List<&2, View.Node<Ev>>, +old: List<&2, Row<Ev>>) -> List<&2, Row<Ev>>:
  match n ns:
    case 0n _:
      Nil{}
    case _ Nil{}:
      Nil{}
    case 1n+m Con{View.mark{+i, View.part{+k, +v}}, rest}:
      row.of(Ev, i, k, v, rows.head(Ev, old)) <> rows.build(Ev, m, rest, rows.tail(Ev, old))
    case 1n+m Con{View.part{+k, +v}, rest}:
      row.of(Ev, 0, k, v, rows.head(Ev, old)) <> rows.build(Ev, m, rest, rows.tail(Ev, old))
    case 1n+m Con{x, rest}:
      rows.build(Ev, m, rest, rows.tail(Ev, old))

def rows.hs(-Ev: Data, rs: List<&2, Row<Ev>>) -> U32:
  match rs:
    case Nil{}:
      0
    case Con{+r, rest}:
      (pick(U32, U32.is_eq(row.w(Ev, r), 0), 0, row.h(Ev, r)) + rows.hs(Ev, rest) : U32)

def rows.nu(-Ev: Data, rs: List<&2, Row<Ev>>) -> U32:
  match rs:
    case Nil{}:
      0
    case Con{+r, rest}:
      (b2u(U32.is_eq(row.w(Ev, r), 0)) + rows.nu(Ev, rest) : U32)

def rows.len(-Ev: Data, rs: List<&2, Row<Ev>>) -> U32:
  match rs:
    case Nil{}:
      0
    case Con{r, rest}:
      (1 + rows.len(Ev, rest) : U32)

def chunk.of(-Ev: Data, +rs: List<&2, Row<Ev>>) -> Chunk<Ev>:
  Chunk{rows.len(Ev, rs), rows.hs(Ev, rs), rows.nu(Ev, rs), rs}

def chunk.rows(-Ev: Data, +c: Chunk<Ev>) -> List<&2, Row<Ev>>:
  match c:
    case Chunk{n, hs, nu, rs}:
      rs

def chunk.n(-Ev: Data, +c: Chunk<Ev>) -> U32:
  match c:
    case Chunk{n, hs, nu, rs}:
      n

# A chunk's height: its measured rows' heights and the estimate for each of the others.
def chunk.ht(-Ev: Data, +c: Chunk<Ev>, +est: U32) -> U32:
  match c:
    case Chunk{n, hs, nu, rs}:
      (hs + nu * est : U32)

def chunks.head(-Ev: Data, +cs: List<&2, Chunk<Ev>>) -> List<&2, Row<Ev>>:
  match cs:
    case Con{c, rest}:
      chunk.rows(Ev, c)
    case _:
      Nil{}

def chunks.tail(-Ev: Data, +cs: List<&2, Chunk<Ev>>) -> List<&2, Chunk<Ev>>:
  match cs:
    case Con{c, rest}:
      rest
    case _:
      Nil{}

def chunk.first(-Ev: Data, +cs: List<&2, Chunk<Ev>>) -> Chunk<Ev>:
  match cs:
    case Con{c, rest}:
      c
    case _:
      Chunk{0, 0, 0, Nil{}}

def chunks.n(-Ev: Data, +cs: List<&2, Chunk<Ev>>) -> U32:
  match cs:
    case Con{c, rest}:
      chunk.n(Ev, c)
    case _:
      0

# Every old row from here on, by key.
def map.rows(-Ev: Data, cs: List<&2, Chunk<Ev>>, rs: List<&2, Row<Ev>>, m: IMap.IMap<&2, Row<Ev>>) -> IMap.IMap<&2, Row<Ev>>:
  match cs rs:
    case Nil{} Nil{}:
      m
    case Con{c, crest} Nil{}:
      map.rows(Ev, crest, chunk.rows(Ev, c), m)
    case cs Con{+r, rr}:
      map.rows(Ev, cs, rr, IMap.set(&2, Row<Ev>, m, row.key(Ev, r), r))

# The rest of the children as rows found by key (the anchor's key found gives its new index).
type KR<-Ev: Data> is Data:
  KR{rows: List<&2, Row<Ev>>, ai: U32, ok: Bool}

def kr.add(-Ev: Data, +r: Row<Ev>, +hit: Bool, +i: U32, k: KR<Ev>) -> KR<Ev>:
  match k:
    case KR{rs, ai, ok}:
      KR{r <> rs, pick(U32, hit, i, ai), ok || hit}

def rows.bykey(-Ev: Data, ns: List<&2, View.Node<Ev>>, +m: IMap.IMap<&2, Row<Ev>>, +ak: U32, +i: U32, acc: KR<Ev>) -> KR<Ev>:
  match ns:
    case Nil{}:
      acc
    case Con{View.mark{+mi, View.part{+k, +v}}, rest}:
      rows.bykey(Ev, rest, m, ak, (i + 1 : U32), kr.add(Ev, row.of(Ev, mi, k, v, IMap.find.go(Row<Ev>, IMap.path(k), m)), U32.is_eq(k, ak), i, acc))
    case Con{View.part{+k, +v}, rest}:
      rows.bykey(Ev, rest, m, ak, (i + 1 : U32), kr.add(Ev, row.of(Ev, 0, k, v, IMap.find.go(Row<Ev>, IMap.path(k), m)), U32.is_eq(k, ak), i, acc))
    case Con{x, rest}:
      rows.bykey(Ev, rest, m, ak, i, acc)

def rows.take(-Ev: Data, n: Nat, +rs: List<&2, Row<Ev>>) -> List<&2, Row<Ev>>:
  match n rs:
    case 0n _:
      Nil{}
    case _ Nil{}:
      Nil{}
    case 1n+m Con{r, rest}:
      r <> rows.take(Ev, m, rest)

def rows.drop(-Ev: Data, n: Nat, +rs: List<&2, Row<Ev>>) -> List<&2, Row<Ev>>:
  match n rs:
    case 0n _:
      rs
    case _ Nil{}:
      Nil{}
    case 1n+m Con{r, rest}:
      rows.drop(Ev, m, rest)

# Rows cut in chunks.
def chunkify(-Ev: Data, fuel: Nat, +rs: List<&2, Row<Ev>>) -> List<&2, Chunk<Ev>>:
  match fuel rs:
    case 0n _:
      Nil{}
    case _ Nil{}:
      Nil{}
    case 1n+f Con{r, rest}:
      chunk.of(Ev, rows.take(Ev, U32.to_nat(chunk()), rs)) <> chunkify(Ev, f, rows.drop(Ev, U32.to_nat(chunk()), rs))

def kr.rows(-Ev: Data, +k: KR<Ev>) -> List<&2, Row<Ev>>:
  match k:
    case KR{rs, ai, ok}:
      rs

# The new children against the old chunks, chunk by chunk (`c` is how the next chunk meets them,
# `cls.go`): a chunk the same is kept as it is (nothing allocated, nothing measured lost); the same keys
# in the same places is built again in place; else, from there on, the rows are found by key, so a row
# inserted, removed or moved keeps every other row's height. `same` stays True while every chunk is
# kept. `ai`/`aok`: the anchor's index, moved when rows are found by key.
type Rec<-Ev: Data> is Data:
  Rec{chunks: List<&2, Chunk<Ev>>, same: Bool, ai: U32, aok: Bool}

def rec.cons(-Ev: Data, +c: Chunk<Ev>, +kept: Bool, r: Rec<Ev>) -> Rec<Ev>:
  match r:
    case Rec{cs, sm, ai, ok}:
      Rec{c <> cs, kept && sm, ai, ok}

def rec.key(-Ev: Data, +i: U32, +ai: U32, +aok: Bool, k: KR<Ev>) -> Rec<Ev>:
  match k:
    case KR{+rs, +kai, +kok}:
      +rws = List.reverse(&2, Row<Ev>, rs)
      Rec{chunkify(Ev, U32.to_nat((rows.len(Ev, rws) / chunk() + 2 : U32)), rws), False{}, pick(U32, kok, kai, ai), (aok && (ai < i : U32)) || kok}

def chunk.cls.if(-Ev: Data, full: Bool, +old: List<&2, Chunk<Ev>>, +ns: List<&2, View.Node<Ev>>) -> CR<Ev>:
  match full:
    case True{}:
      cls.go(Ev, chunks.head(Ev, old), ns, True{}, False{})
    case False{}:
      CR{2, drop.n(Ev, U32.to_nat(chunk()), ns)}

def chunk.cls(-Ev: Data, +old: List<&2, Chunk<Ev>>, +ns: List<&2, View.Node<Ev>>) -> CR<Ev>:
  chunk.cls.if(Ev, U32.is_eq(chunks.n(Ev, old), chunk()), old, ns)

# A chunk of rows: the old one when it is the same, else built from its children (only then).
def chunk.keep(-Ev: Data, same: Bool, +ns: List<&2, View.Node<Ev>>, +old: List<&2, Chunk<Ev>>) -> Chunk<Ev>:
  match same:
    case True{}:
      chunk.first(Ev, old)
    case False{}:
      chunk.of(Ev, rows.build(Ev, U32.to_nat(chunk()), ns, chunks.head(Ev, old)))

def vrec(-Ev: Data, fuel: Nat, +ns: List<&2, View.Node<Ev>>, +old: List<&2, Chunk<Ev>>, +c: U32, +rest: List<&2, View.Node<Ev>>, +i: U32, +ak: U32, +ai: U32, +aok: Bool) -> Rec<Ev>:
  match fuel ns c:
    case 0n _ _:
      Rec{Nil{}, False{}, ai, aok}
    case _ Nil{} _:
      Rec{Nil{}, is_nil(Chunk<Ev>, old), ai, aok && (ai < i : U32)}
    case 1n+f Con{x, xs} 2:
      rec.key(Ev, i, ai, aok, rows.bykey(Ev, ns, map.rows(Ev, old, Nil{}, IMap.new(&2, Row<Ev>)), ak, i, KR{Nil{}, ai, False{}}))
    case 1n+f Con{x, xs} _:
      +olds = chunks.tail(Ev, old)
      +cr = chunk.cls(Ev, olds, rest)
      rec.cons(Ev, chunk.keep(Ev, U32.is_eq(c, 0), ns, old), U32.is_eq(c, 0), vrec(Ev, f, rest, olds, cr.c(Ev, cr), cr.rest(Ev, cr), (i + chunk() : U32), ak, ai, aok))

def ns.len(-Ev: Data, ns: List<&2, View.Node<Ev>>) -> U32:
  match ns:
    case Nil{}:
      0
    case Con{x, rest}:
      (1 + ns.len(Ev, rest) : U32)

def rec.same(-Ev: Data, +r: Rec<Ev>) -> Bool:
  match r:
    case Rec{cs, sm, ai, ok}:
      sm

def rec.chunks(-Ev: Data, +r: Rec<Ev>) -> List<&2, Chunk<Ev>>:
  match r:
    case Rec{cs, sm, ai, ok}:
      cs

def rec.ai(-Ev: Data, +r: Rec<Ev>) -> U32:
  match r:
    case Rec{cs, sm, ai, ok}:
      ai

def rec.aok(-Ev: Data, +r: Rec<Ev>) -> Bool:
  match r:
    case Rec{cs, sm, ai, ok}:
      ok

def vs.rec.of(-Ev: Data, +old: Maybe<&2, VS<Ev>>, +ns: List<&2, View.Node<Ev>>, +p: View.Pen, +n: U32, +fuel: Nat) -> VS<Ev>:
  match old:
    case Some{VS{+g, +op, on, +ocs, +est, +msum, +mcnt, +r0, +r1, +cw, +ai, +ak, +aok, +ad, +oy}}:
      +ok = pen_eq(op, p)
      +cs = pick(List<&2, Chunk<Ev>>, ok, ocs, Nil{})
      +cr = chunk.cls(Ev, cs, ns)
      +r = vrec(Ev, fuel, ns, cs, cr.c(Ev, cr), cr.rest(Ev, cr), 0, ak, ai, aok && ok)
      VS{pick(U32, ok && rec.same(Ev, r) && U32.is_eq(on, n), g, (g + 1 : U32)), p, n, rec.chunks(Ev, r), pick(U32, ok, est, (3 * pen.line(p) : U32)), pick(U32, ok, msum, 0), pick(U32, ok, mcnt, 0), r0, r1, cw, rec.ai(Ev, r), ak, rec.aok(Ev, r), ad, oy}
    case None{}:
      VS{1, p, n, rec.chunks(Ev, vrec(Ev, fuel, ns, Nil{}, 2, Nil{}, 0, 0, 0, False{})), (3 * pen.line(p) : U32), 0, 0, 0, 0, 0, 0, 0, False{}, 0, 0}

def vs.rec.n(-Ev: Data, +old: Maybe<&2, VS<Ev>>, +ns: List<&2, View.Node<Ev>>, +p: View.Pen, +n: U32) -> VS<Ev>:
  vs.rec.of(Ev, old, ns, p, n, U32.to_nat((n / chunk() + 2 : U32)))

# A virtual scroll's rows for its children now, from its state last time (same pen) or from nothing.
# `gen` moves when the rows (keys, vers, marks) change.
def vs.reconcile(-Ev: Data, +old: Maybe<&2, VS<Ev>>, +ns: List<&2, View.Node<Ev>>, +p: View.Pen) -> VS<Ev>:
  vs.rec.n(Ev, old, ns, p, ns.len(Ev, ns))

def mk.vpane(-Ev: Data, +tag: String, +as: List<&2, Web.Attr<Ev>>, +lk: View.Look, +p: View.Pen, +id: U32, +stick: Bool, +vs: VS<Ev>) -> M<Ev>:
  +l = lay.as_col(look.lay(look.vfill(lk)))
  Mb{tag, id, events(Ev, as), disabled(Ev, as), look.vfill(lk), p, vpane{stick, vs}, outer(l, 0), outer(l, 0)}

# ---------- Measure walk ----------

# Whether a cached part's inner parts are still the ones the program gives: checked only when it has
# some outside scrolls (then the part is asked for again, `part(st, key)`, and its tree read, not
# measured).
def inner.ok(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +inn: List<&2, U32>, +key: U32, +st: St) -> Bool:
  match inn:
    case Nil{}:
      True{}
    case Con{i, rest}:
      u32s_eq(inn, v.inner(Ev, depth(), {[part(st, key)] : List<&2, View.Node<Ev>>}, Nil{}))

def peek.inner(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +ok: Bool, +e: Entry<Ev>, +key: U32, +st: St) -> Peek<Ev>:
  match ok:
    case False{}:
      nothing{}
    case True{}:
      pick(Peek<Ev>, inner.ok(~St, ~Ev, ~part, entry.inner(Ev, e), key, st), part_at{e}, nothing{})

def peek.ok(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +m: Maybe<&2, Entry<Ev>>, +key: U32, +ver: U32, +p: View.Pen, +mid: U32, +st: St) -> Peek<Ev>:
  match m:
    case None{}:
      nothing{}
    case Some{+e}:
      peek.inner(~St, ~Ev, ~part, U32.is_eq(entry.ver(Ev, e), ver) && pen_eq(entry.pen(Ev, e), p) && U32.is_eq(entry.mid(Ev, e), mid), e, key, st)

# What a list's first node can reuse in measure: a part measured at the same ver, pen and mark id
# (and inner parts); or `rows`, a scroll that is a virtual scroll.
def peek(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +ns: List<&2, View.Node<Ev>>, +cache: Cache<Ev>, +p: View.Pen, +mid: U32, +st: St) -> Peek<Ev>:
  match ns:
    case Con{View.part{+key, +ver}, rest}:
      peek.ok(~St, ~Ev, ~part, IMap.find.go(Entry<Ev>, IMap.path(key), cache.parts(Ev, cache)), key, ver, p, mid, st)
    case Con{View.scroll{tag, as, lk, id, +ax, stick, +ks}, rest}:
      +cnt = vrows.n(Ev, ks, 1)
      pick(Peek<Ev>, axis.vert(ax) && U32.is_ne(cnt, 0), rows{(cnt - 1 : U32)}, nothing{})
    case _:
      nothing{}

# The walk. `d` bounds the depth (a part counts as a level): a node deeper is dropped, its siblings
# at the same depth with it. `hit` is `peek` of the list's first node, `mid` the id a mark gives it.
def measure(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, +ns: List<&2, View.Node<Ev>>, +hit: Peek<Ev>, +st: St, +p: View.Pen, +cache: Cache<Ev>, +mid: U32, +ff: Text.Fbox) -> List<&2, M<Ev>>:
  match d ns hit:
    case 0n _ _:
      Nil{}
    case 1n+e Nil{} _:
      Nil{}
    case 1n+e Con{View.text{v}, rest} _:
      mk.text(Ev, ff, p, v) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.el{tag, as, +lk, ks}, rest} _:
      +q = View.pen(p, look.ink(lk))
      mk.el(Ev, tag, as, lk, q, measure(~St, ~Ev, ~part, e, ks, peek(~St, ~Ev, ~part, ks, cache, q, 0, st), st, q, cache, 0, ff), mid) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.flow{tag, as, +lk, ss}, rest} _:
      mk.flow(Ev, ff, tag, as, lk, View.pen(p, look.ink(lk)), ss, mid) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.icon{as, +lk, name}, rest} _:
      mk.icon(Ev, as, lk, View.pen(p, look.ink(lk)), name, mid) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.field{tag, as, +lk, id, value, hint, lines}, rest} _:
      mk.field(Ev, ff, tag, as, lk, View.pen(p, look.ink(lk)), id, value, hint, lines) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.scroll{tag, as, +lk, +id, ax, stick, +ks}, rest} rows{+cnt}:
      +q = View.pen(p, look.ink(lk))
      mk.vpane(Ev, tag, as, lk, q, id, stick, vs.rec.n(Ev, IMap.find.go(VS<Ev>, IMap.path(id), cache.panes(Ev, cache)), ks, q, cnt)) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.scroll{tag, as, +lk, id, ax, stick, ks}, rest} _:
      +q = View.pen(p, look.ink(lk))
      mk.pane(Ev, tag, as, lk, q, id, ax, stick, measure(~St, ~Ev, ~part, e, ks, peek(~St, ~Ev, ~part, ks, cache, q, 0, st), st, q, cache, 0, ff)) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.layer{z, at, kid}, rest} _:
      +kn = {[kid] : List<&2, View.Node<Ev>>}
      Ml{z, at, measure(~St, ~Ev, ~part, e, kn, peek(~St, ~Ev, ~part, kn, cache, p, 0, st), st, p, cache, 0, ff)} <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.mark{+id, kid}, rest} _:
      +kn = {[kid] : List<&2, View.Node<Ev>>}
      mk.mark(Ev, id, measure(~St, ~Ev, ~part, e, kn, peek(~St, ~Ev, ~part, kn, cache, p, id, st), st, p, cache, id, ff)) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.part{key, ver}, rest} part_at{en}:
      mk.hit(Ev, key, ver, p, mid, en) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)
    case 1n+e Con{View.part{+key, ver}, rest} _:
      +kn = {[part(st, key)] : List<&2, View.Node<Ev>>}
      mk.miss(Ev, key, ver, p, mid, measure(~St, ~Ev, ~part, e, kn, peek(~St, ~Ev, ~part, kn, cache, p, mid, st), st, p, cache, mid, ff)) <> measure(~St, ~Ev, ~part, 1n+e, rest, peek(~St, ~Ev, ~part, rest, cache, p, 0, st), st, p, cache, 0, ff)

# ---------- Place: children as their parent's plan reads them ----------

def ki.none() -> KI:
  KI{False{}, View.hug{}, View.hug{}, None{}, 0, 0}

def ki.head(+ks: List<&2, KI>) -> KI:
  match ks:
    case Nil{}:
      ki.none()
    case Con{k, rest}:
      k

def ki.of(-Ev: Data, +m: M<Ev>) -> KI:
  match m:
    case Mt{me, p}:
      KI{True{}, View.hug{}, View.hug{}, None{}, Text.min_px(me), Text.max_px(me)}
    case Mb{t, i, o, f, +lk, p, b, lo, hi}:
      KI{True{}, lay.w(look.lay(lk)), lay.h(look.lay(lk)), lay.self(look.lay(lk)), lo, hi}
    case _:
      ki.none()

# Each child's info; a part or a mark is read through to the node inside it.
def infos(-Ev: Data, ms: List<&2, M<Ev>>) -> List<&2, KI>:
  match ms:
    case Nil{}:
      Nil{}
    case Con{Mp{k, v, p, mi, o, kid, lo, hi, kp}, rest}:
      ki.head(infos(Ev, kid)) <> infos(Ev, rest)
    case Con{Mm{i, kid, lo, hi}, rest}:
      ki.head(infos(Ev, kid)) <> infos(Ev, rest)
    case Con{+m, rest}:
      ki.of(Ev, m) <> infos(Ev, rest)

def ki.flow(+k: KI) -> Bool:
  match k:
    case KI{f, w, h, s, lo, hi}:
      f

def ki.w(+k: KI) -> View.Size:
  match k:
    case KI{f, w, h, s, lo, hi}:
      w

def ki.h(+k: KI) -> View.Size:
  match k:
    case KI{f, w, h, s, lo, hi}:
      h

def ki.self(+k: KI) -> Maybe<&2, View.Align>:
  match k:
    case KI{f, w, h, s, lo, hi}:
      s

def ki.lo(+k: KI) -> U32:
  match k:
    case KI{f, w, h, s, lo, hi}:
      lo

def ki.hi(+k: KI) -> U32:
  match k:
    case KI{f, w, h, s, lo, hi}:
      hi

def ki.off(+k: KI) -> KI:
  match k:
    case KI{f, w, h, s, lo, hi}:
      KI{False{}, w, h, s, lo, hi}

def ki.hug(+k: KI) -> Bool:
  ki.flow(k) && size.is_hug(ki.w(k))

def ki.fill(+k: KI) -> Bool:
  ki.flow(k) && size.is_fill(ki.w(k))

def ki.wt(+k: KI) -> U32:
  pick(U32, ki.fill(k), size.weight(ki.w(k)), 0)

def ki.room(+k: KI) -> U32:
  pick(U32, ki.hug(k), sub0(ki.hi(k), ki.lo(k)), 0)

def ki.base(+k: KI) -> U32:
  pick(U32, ki.flow(k) && Bool.not(ki.fill(k)), ki.hi(k), 0)

def ki.al(+k: KI, +al: View.Align) -> U32:
  align.code(eff(ki.self(k), al))

# Whether the child takes the cross room: stretch or a fill height, and no fixed height.
def ki.stretchy(+k: KI, +al: View.Align) -> Bool:
  ki.flow(k) && Bool.not(size.is_fix(ki.h(k))) && (size.is_fill(ki.h(k)) || U32.is_eq(ki.al(k, al), 3))

def ki.fillh(+k: KI) -> Bool:
  ki.flow(k) && size.is_fill(ki.h(k))

def ki.wth(+k: KI) -> U32:
  pick(U32, ki.fillh(k), size.weight(ki.h(k)), 0)

# In a column or a stack: a hug width that stretches takes the whole width.
def ki.exact(+k: KI, +al: View.Align) -> Bool:
  ki.hug(k) && U32.is_eq(ki.al(k, al), 3)

def ks.count(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      (b2u(ki.flow(k)) + ks.count(rest) : U32)

def ks.base(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      (ki.base(k) + ks.base(rest) : U32)

def ks.room(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      (ki.room(k) + ks.room(rest) : U32)

def ks.wt(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      (ki.wt(k) + ks.wt(rest) : U32)

def ks.wth(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      (ki.wth(k) + ks.wth(rest) : U32)

# The sum of each hug child's shrink, rounded down: over * room / R.
def ks.shrink(ks: List<&2, KI>, +over: U32, +r: U32) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      ((over * ki.room(k)) / U32.max(r, 1) + ks.shrink(rest, over, r) : U32)

# The sum of each fill child's share, rounded down: free * weight / total.
def ks.share(ks: List<&2, KI>, +free: U32, +wt: U32) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      ((free * ki.wt(k)) / U32.max(wt, 1) + ks.share(rest, free, wt) : U32)

def ks.share_h(ks: List<&2, KI>, +free: U32, +wt: U32) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      ((free * ki.wth(k)) / U32.max(wt, 1) + ks.share_h(rest, free, wt) : U32)

# ---------- Row widths ----------

# One child's width in a row line (rules 2 and 3): `short` pixels of shrink and `rem` pixels of
# share are still to be given, one each, to the first children that take them.
def row.width(+k: KI, +over: U32, +r: U32, +short: U32, +free: U32, +wt: U32, +rem: U32) -> U32:
  +hug = pick(U32, U32.is_eq(over, 0), ki.hi(k), pick(U32, (r <= over : U32), ki.lo(k), (ki.hi(k) - (over * ki.room(k)) / U32.max(r, 1) - b2u((short > 0 : U32) && (ki.room(k) > 0 : U32)) : U32)))
  +fill = ((free * ki.wt(k)) / U32.max(wt, 1) + b2u((rem > 0 : U32)) : U32)
  pick(U32, ki.hug(k), hug, pick(U32, ki.fill(k), fill, pick(U32, ki.flow(k), ki.hi(k), 0)))

def row.short(+k: KI, +over: U32, +r: U32, +short: U32) -> U32:
  pick(U32, ki.hug(k) && (over > 0 : U32) && (r > over : U32) && (short > 0 : U32) && (ki.room(k) > 0 : U32), (short - 1 : U32), short)

def row.rem(+k: KI, +rem: U32) -> U32:
  pick(U32, ki.fill(k) && (rem > 0 : U32), (rem - 1 : U32), rem)

def row.widths(ks: List<&2, KI>, +over: U32, +r: U32, +short: U32, +free: U32, +wt: U32, +rem: U32) -> List<&2, U32>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      row.width(k, over, r, short, free, wt, rem) <> row.widths(rest, over, r, row.short(k, over, r, short), free, wt, row.rem(k, rem))

# The widths of one line of a row of content width iw (children not on it count for nothing).
def row.solve(+ks: List<&2, KI>, +iw: U32, +gap: U32) -> List<&2, U32>:
  +s = (ks.base(ks) + gaps(ks.count(ks), gap) : U32)
  +over = sub0(s, iw)
  +r = ks.room(ks)
  +prop = (over > 0 : U32) && (r > over : U32)
  +short = pick(U32, prop, (over - ks.shrink(ks, over, r) : U32), 0)
  +free = sub0(iw, (s - U32.min(over, r) : U32))
  +wt = ks.wt(ks)
  +rem = pick(U32, (wt > 0 : U32), (free - ks.share(ks, free, wt) : U32), 0)
  row.widths(ks, over, r, short, free, wt, rem)

# A wrapping row's lines: each child's line number (rule 1).
def ki.basis(+k: KI, +iw: U32) -> U32:
  pick(U32, ki.fill(k), ki.lo(k), U32.min(ki.hi(k), iw))

def wrap.ids(ks: List<&2, KI>, +iw: U32, +gap: U32, +ln: U32, +used: U32, +has: Bool) -> List<&2, U32>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      +b = ki.basis(k, iw)
      +fl = ki.flow(k)
      +nl = fl && has && (used + gap + b > iw : U32)
      +ln2 = pick(U32, nl, (ln + 1 : U32), ln)
      ln2 <> wrap.ids(rest, iw, gap, ln2, pick(U32, fl, pick(U32, nl || Bool.not(has), b, (used + gap + b : U32)), used), has || fl)

def zeros(ks: List<&2, KI>) -> List<&2, U32>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{k, rest}:
      0 <> zeros(rest)

# A list cut where its line number changes (the lines of a wrapping row are consecutive), in order.
def grp(-A: Data, xs: List<&2, A>, +ids: List<&2, U32>, +cur: U32, +line: List<&2, A>, +out: List<&2, List<&2, A>>) -> List<&2, List<&2, A>>:
  match xs ids:
    case Con{+x, xr} Con{+i, ir}:
      +fresh = U32.is_ne(i, cur)
      grp(A, xr, ir, i, pick(List<&2, A>, fresh, [x], x <> line), pick(List<&2, List<&2, A>>, fresh, List.reverse(&2, A, line) <> out, out))
    case _ _:
      List.reverse(&2, List<&2, A>, List.reverse(&2, A, line) <> out)

def group(-A: Data, +xs: List<&2, A>, +ids: List<&2, U32>) -> List<&2, List<&2, A>>:
  grp(A, xs, ids, 0, Nil{}, Nil{})

def flat(-A: Data, xss: List<&2, List<&2, A>>) -> List<&2, A>:
  match xss:
    case Nil{}:
      Nil{}
    case Con{xs, rest}:
      cat(A, xs, flat(A, rest))

def head.u(+xs: List<&2, U32>) -> U32:
  match xs:
    case Con{x, rest}:
      x
    case _:
      0

def tail.u(+xs: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Con{x, rest}:
      rest
    case _:
      Nil{}

# Each child given its line's value: `vals` holds one per line, in order.
def spread(ids: List<&2, U32>, +vals: List<&2, U32>, +cur: U32, +v: U32) -> List<&2, U32>:
  match ids:
    case Nil{}:
      Nil{}
    case Con{+i, rest}:
      +fresh = U32.is_ne(i, cur)
      +v2 = pick(U32, fresh, head.u(vals), v)
      v2 <> spread(rest, pick(List<&2, U32>, fresh, tail.u(vals), vals), i, v2)

def per_kid(+ids: List<&2, U32>, +vals: List<&2, U32>) -> List<&2, U32>:
  spread(ids, vals, 4294967295, 0)

def solve.all(ls: List<&2, List<&2, KI>>, +iw: U32, +gap: U32) -> List<&2, List<&2, U32>>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{l, rest}:
      row.solve(l, iw, gap) <> solve.all(rest, iw, gap)

# The line of each child (all 0 unless a row wraps) and, for a row, each child's width (each line
# solved alone).
def plan.ids(+l: View.Lay, +ks: List<&2, KI>, +iw: U32) -> List<&2, U32>:
  pick(List<&2, U32>, is_dir_row(lay.dir(l)) && lay.wrap(l), wrap.ids(ks, iw, lay.gap(l), 0, 0, False{}), zeros(ks))

def plan.ws(+l: View.Lay, +ks: List<&2, KI>, +ids: List<&2, U32>, +iw: U32) -> List<&2, U32>:
  pick(List<&2, U32>, is_dir_row(lay.dir(l)), flat(U32, solve.all(group(KI, ks, ids), iw, lay.gap(l))), zeros(ks))

# ---------- Plans: what each child is given, in two passes ----------

def spec0(-Ev: Data) -> Spec<Ev>:
  Spec{0, False{}, False{}, 0}

def specs.row(-Ev: Data, ks: List<&2, KI>, +ws: List<&2, U32>, +given: Bool, +ih: U32, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks ws:
    case Con{+k, rest} Con{+w, wr}:
      Spec{w, False{}, given && ki.stretchy(k, al), ih} <> specs.row(Ev, rest, wr, given, ih, al)
    case _ _:
      Nil{}

def specs.col(-Ev: Data, ks: List<&2, KI>, +iw: U32, +known: Bool, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      pick(Spec<Ev>, known && ki.fillh(k), Skip{}, Spec{iw, ki.exact(k, al), False{}, 0}) <> specs.col(Ev, rest, iw, known, al)

def specs.stack(-Ev: Data, ks: List<&2, KI>, +iw: U32, +known: Bool, +ih: U32, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      Spec{iw, ki.exact(k, al), known && ki.stretchy(k, al), ih} <> specs.stack(Ev, rest, iw, known, ih, al)

def plan1.by(-Ev: Data, +dc: U32, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ws: List<&2, U32>) -> List<&2, Spec<Ev>>:
  match dc:
    case 0:
      specs.row(Ev, ks, ws, geo.known(g) && Bool.not(lay.wrap(l)), geo.ih(g), lay.align(l))
    case 1:
      specs.col(Ev, ks, geo.iw(g), geo.known(g), lay.align(l))
    case _:
      specs.stack(Ev, ks, geo.iw(g), geo.known(g), geo.ih(g), lay.align(l))

# Pass one: rows give each child its width (and the row's height to stretch children when it is
# known); columns their width (fill-height children wait for pass two when the height is known);
# stacks their width (and the known height to stretch children).
def plan1(-Ev: Data, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ws: List<&2, U32>) -> List<&2, Spec<Ev>>:
  plan1.by(Ev, dir.code(lay.dir(l)), l, g, ks, ws)

# The tallest flow child on line ln.
def line.max(ks: List<&2, KI>, +ids: List<&2, U32>, +vs: List<&2, U32>, +ln: U32) -> U32:
  match ks ids vs:
    case Con{+k, kr} Con{+i, ir} Con{+v, vr}:
      U32.max(pick(U32, ki.flow(k) && U32.is_eq(i, ln), v, 0), line.max(kr, ir, vr, ln))
    case _ _ _:
      0

def line.sum(ks: List<&2, KI>, +ids: List<&2, U32>, +vs: List<&2, U32>, +ln: U32) -> U32:
  match ks ids vs:
    case Con{+k, kr} Con{+i, ir} Con{+v, vr}:
      (pick(U32, ki.flow(k) && U32.is_eq(i, ln), v, 0) + line.sum(kr, ir, vr, ln) : U32)
    case _ _ _:
      0

def line.cnt(ks: List<&2, KI>, +ids: List<&2, U32>, +ln: U32) -> U32:
  match ks ids:
    case Con{+k, kr} Con{+i, ir}:
      (b2u(ki.flow(k) && U32.is_eq(i, ln)) + line.cnt(kr, ir, ln) : U32)
    case _ _:
      0

# Per line of children (grouped): the tallest flow child, the sum of their widths, their count.
def g.max(ks: List<&2, KI>, +vs: List<&2, U32>) -> U32:
  match ks vs:
    case Con{+k, kr} Con{+v, vr}:
      U32.max(pick(U32, ki.flow(k), v, 0), g.max(kr, vr))
    case _ _:
      0

def g.sum(ks: List<&2, KI>, +vs: List<&2, U32>) -> U32:
  match ks vs:
    case Con{+k, kr} Con{+v, vr}:
      (pick(U32, ki.flow(k), v, 0) + g.sum(kr, vr) : U32)
    case _ _:
      0

def gs.max(kss: List<&2, List<&2, KI>>, +vss: List<&2, List<&2, U32>>) -> List<&2, U32>:
  match kss vss:
    case Con{ks, kr} Con{+vs, vr}:
      g.max(ks, vs) <> gs.max(kr, vr)
    case _ _:
      Nil{}

def gs.sum(kss: List<&2, List<&2, KI>>, +vss: List<&2, List<&2, U32>>) -> List<&2, U32>:
  match kss vss:
    case Con{ks, kr} Con{+vs, vr}:
      g.sum(ks, vs) <> gs.sum(kr, vr)
    case _ _:
      Nil{}

def gs.cnt(kss: List<&2, List<&2, KI>>) -> List<&2, U32>:
  match kss:
    case Con{ks, kr}:
      ks.count(ks) <> gs.cnt(kr)
    case _:
      Nil{}

# Each line's height: the known height for a row that does not wrap, else its tallest child.
def row.hls(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +hs: List<&2, U32>) -> List<&2, U32>:
  pick(List<&2, U32>, geo.known(g) && Bool.not(lay.wrap(l)), [geo.ih(g)], gs.max(group(KI, ks, ids), group(U32, hs, ids)))

def specs.row2(-Ev: Data, ks: List<&2, KI>, +ws: List<&2, U32>, +hk: List<&2, U32>, +hs: List<&2, U32>, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks ws hk hs:
    case Con{+k, kr} Con{+w, wr} Con{+hl, ir} Con{+h, hr}:
      pick(Spec<Ev>, ki.stretchy(k, al) && U32.is_ne(h, hl), Spec{w, False{}, True{}, hl}, Skip{}) <> specs.row2(Ev, kr, wr, ir, hr, al)
    case _ _ _ _:
      Nil{}

def specs.skip(-Ev: Data, ks: List<&2, KI>) -> List<&2, Spec<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{k, rest}:
      Skip{} <> specs.skip(Ev, rest)

def specs.col2(-Ev: Data, ks: List<&2, KI>, +iw: U32, +free: U32, +wt: U32, +rem: U32, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{+k, rest}:
      +share = ((free * ki.wth(k)) / U32.max(wt, 1) + b2u((rem > 0 : U32)) : U32)
      pick(Spec<Ev>, ki.fillh(k), Spec{iw, ki.exact(k, al), True{}, share}, Skip{}) <> specs.col2(Ev, rest, iw, free, wt, pick(U32, ki.fillh(k) && (rem > 0 : U32), (rem - 1 : U32), rem), al)

def col.free(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +hs: List<&2, U32>) -> U32:
  sub0(geo.ih(g), (line.sum(ks, zeros(ks), hs, 0) + gaps(ks.count(ks), lay.gap(l)) : U32))

def plan.col2(-Ev: Data, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +hs: List<&2, U32>) -> List<&2, Spec<Ev>>:
  +free = col.free(l, g, ks, hs)
  +wt = ks.wth(ks)
  +rem = pick(U32, (wt > 0 : U32), (free - ks.share_h(ks, free, wt) : U32), 0)
  pick(List<&2, Spec<Ev>>, geo.known(g), specs.col2(Ev, ks, geo.iw(g), free, wt, rem, lay.align(l)), specs.skip(Ev, ks))

def specs.stack2(-Ev: Data, ks: List<&2, KI>, +hs: List<&2, U32>, +iw: U32, +top: U32, +al: View.Align) -> List<&2, Spec<Ev>>:
  match ks hs:
    case Con{+k, kr} Con{+h, hr}:
      pick(Spec<Ev>, ki.stretchy(k, al) && U32.is_ne(h, top), Spec{iw, ki.exact(k, al), True{}, top}, Skip{}) <> specs.stack2(Ev, kr, hr, iw, top, al)
    case _ _:
      Nil{}

def plan2.by(-Ev: Data, +dc: U32, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> List<&2, Spec<Ev>>:
  match dc:
    case 0:
      pick(List<&2, Spec<Ev>>, geo.known(g) && Bool.not(lay.wrap(l)), specs.skip(Ev, ks), specs.row2(Ev, ks, ws, per_kid(ids, row.hls(l, g, ks, ids, hs)), hs, lay.align(l)))
    case 1:
      plan.col2(Ev, l, g, ks, hs)
    case _:
      pick(List<&2, Spec<Ev>>, geo.known(g), specs.skip(Ev, ks), specs.stack2(Ev, ks, hs, geo.iw(g), line.max(ks, zeros(ks), hs, 0), lay.align(l)))

# Pass two, from pass one's heights: rows place again the stretch children of lines whose height
# was not known; columns place the fill-height children with their shares; stacks place again the
# stretch children with the tallest height.
def plan2(-Ev: Data, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> List<&2, Spec<Ev>>:
  plan2.by(Ev, dir.code(lay.dir(l)), l, g, ks, ids, ws, hs)

# ---------- Positions ----------

type Pos is Data:
  Pos{xs: List<&2, U32>, ys: List<&2, U32>, ch: U32}

def pos.xs(+p: Pos) -> List<&2, U32>:
  match p:
    case Pos{xs, ys, ch}:
      xs

def pos.ys(+p: Pos) -> List<&2, U32>:
  match p:
    case Pos{xs, ys, ch}:
      ys

def pos.ch(+p: Pos) -> U32:
  match p:
    case Pos{xs, ys, ch}:
      ch

def map.rem(+room: U32, +gap: U32, sws: List<&2, U32>, +cnts: List<&2, U32>) -> List<&2, U32>:
  match sws cnts:
    case Con{+w, wr} Con{+n, nr}:
      sub0(room, (w + gaps(n, gap) : U32)) <> map.rem(room, gap, wr, nr)
    case _ _:
      Nil{}

def map.x0(+jc: U32, rems: List<&2, U32>) -> List<&2, U32>:
  match rems:
    case Nil{}:
      Nil{}
    case Con{+r, rest}:
      just.x0(jc, r) <> map.x0(jc, rest)

def map.ex(+jc: U32, rems: List<&2, U32>, +ns: List<&2, U32>) -> List<&2, U32>:
  match rems ns:
    case Con{+r, rest} Con{+n, nr}:
      just.ex(jc, r, n) <> map.ex(jc, rest, nr)
    case _ _:
      Nil{}

def map.rx(+jc: U32, rems: List<&2, U32>, +ns: List<&2, U32>) -> List<&2, U32>:
  match rems ns:
    case Con{+r, rest} Con{+n, nr}:
      just.rx(jc, r, n) <> map.rx(jc, rest, nr)
    case _ _:
      Nil{}

# Main-axis offsets: children follow each other, each line starting at its x0, with gap (+ the
# between extra, + one more pixel for the first rx gaps) after each. x0k, xek, rxk: each child's
# line's values.
def main.xs(ks: List<&2, KI>, +ids: List<&2, U32>, +vs: List<&2, U32>, +gap: U32, +x0k: List<&2, U32>, +xek: List<&2, U32>, +rxk: List<&2, U32>, +cur: U32, +x: U32, +gi: U32) -> List<&2, U32>:
  match ks ids vs x0k xek rxk:
    case Con{+k, kr} Con{+i, ir} Con{+v, vr} Con{+x0, x0r} Con{+ex, exr} Con{+rx, rxr}:
      +fresh = U32.is_ne(i, cur)
      +xx = pick(U32, fresh, x0, x)
      +g = pick(U32, fresh, 0, gi)
      +fl = ki.flow(k)
      +step = (v + gap + ex + b2u((g < rx : U32)) : U32)
      pick(U32, fl, xx, 0) <> main.xs(kr, ir, vr, gap, x0r, exr, rxr, i, pick(U32, fl, (xx + step : U32), xx), pick(U32, fl, (g + 1 : U32), g))
    case _ _ _ _ _ _:
      Nil{}

# Cross-axis offsets: each child in its line's room (top + place by align); per child values.
def cross.ys(ks: List<&2, KI>, +vs: List<&2, U32>, +rooms: List<&2, U32>, +tops: List<&2, U32>, +al: View.Align) -> List<&2, U32>:
  match ks vs rooms tops:
    case Con{+k, kr} Con{+v, vr} Con{+rm, rr} Con{+tp, tr}:
      pick(U32, ki.flow(k), (tp + cross(ki.al(k, al), rm, v) : U32), 0) <> cross.ys(kr, vr, rr, tr, al)
    case _ _ _ _:
      Nil{}

def tops(hls: List<&2, U32>, +gap: U32, +y: U32) -> List<&2, U32>:
  match hls:
    case Nil{}:
      Nil{}
    case Con{+h, rest}:
      y <> tops(rest, gap, (y + h + gap : U32))

def u32s.sum(xs: List<&2, U32>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{x, rest}:
      (x + u32s.sum(rest) : U32)

def u32s.len(xs: List<&2, U32>) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{x, rest}:
      (1 + u32s.len(rest) : U32)

def same.as(ks: List<&2, KI>, +v: U32) -> List<&2, U32>:
  match ks:
    case Nil{}:
      Nil{}
    case Con{k, rest}:
      v <> same.as(rest, v)

def pos.row(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> Pos:
  +kss = group(KI, ks, ids)
  +hls = row.hls(l, g, ks, ids, hs)
  +jc = just.code(lay.justify(l))
  +cnts = gs.cnt(kss)
  +rems = map.rem(geo.iw(g), lay.gap(l), gs.sum(kss, group(U32, ws, ids)), cnts)
  +ch = pick(U32, (ks.count(ks) > 0 : U32), (u32s.sum(hls) + gaps(u32s.len(hls), lay.gap(l)) : U32), 0)
  Pos{main.xs(ks, ids, ws, lay.gap(l), per_kid(ids, map.x0(jc, rems)), per_kid(ids, map.ex(jc, rems, cnts)), per_kid(ids, map.rx(jc, rems, cnts)), 4294967295, 0, 0), cross.ys(ks, hs, per_kid(ids, hls), per_kid(ids, tops(hls, lay.gap(l), 0)), lay.align(l)), ch}

def pos.col(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> Pos:
  +zs = zeros(ks)
  +used = (g.sum(ks, hs) + gaps(ks.count(ks), lay.gap(l)) : U32)
  +rem = pick(U32, geo.known(g), sub0(geo.ih(g), used), 0)
  +jc = just.code(lay.justify(l))
  +n = ks.count(ks)
  Pos{cross.ys(ks, ws, same.as(ks, geo.iw(g)), zs, lay.align(l)), main.xs(ks, zs, hs, lay.gap(l), same.as(ks, just.x0(jc, rem)), same.as(ks, just.ex(jc, rem, n)), same.as(ks, just.rx(jc, rem, n)), 4294967295, 0, 0), used}

def pos.stack(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> Pos:
  +zs = zeros(ks)
  +top = pick(U32, geo.known(g), geo.ih(g), g.max(ks, hs))
  Pos{cross.ys(ks, ws, same.as(ks, geo.iw(g)), zs, lay.align(l)), cross.ys(ks, hs, same.as(ks, top), zs, lay.align(l)), top}

def plan3.by(+dc: U32, +l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> Pos:
  match dc:
    case 0:
      pos.row(l, g, ks, ids, ws, hs)
    case 1:
      pos.col(l, g, ks, ws, hs)
    case _:
      pos.stack(l, g, ks, ws, hs)

# Where each child goes in the content box, from the final sizes, and the content's height.
def plan3(+l: View.Lay, +g: Geo, +ks: List<&2, KI>, +ids: List<&2, U32>, +ws: List<&2, U32>, +hs: List<&2, U32>) -> Pos:
  plan3.by(dir.code(lay.dir(l)), l, g, ks, ids, ws, hs)

# ---------- Text ----------

def para.lines(+p: Text.Para) -> List<&2, Text.Line>:
  match p:
    case Text.Para{ls, w, h, lh, n, f}:
      ls

def para.h(+p: Text.Para) -> U32:
  match p:
    case Text.Para{ls, w, h, lh, n, f}:
      h

def para.w(+p: Text.Para) -> U32:
  match p:
    case Text.Para{ls, w, h, lh, n, f}:
      w

def para.n(+p: Text.Para) -> U32:
  match p:
    case Text.Para{ls, w, h, lh, n, f}:
      n

# Items made with the glyph cache they leave (a run adds the masks it made).
type GI is Data:
  GI{items: List<&2, Paint.Item>, gc: Glyph.Cache}

def gi.items(+g: GI) -> List<&2, Paint.Item>:
  match g:
    case GI{i, c}:
      i

def gi.gc(+g: GI) -> Glyph.Cache:
  match g:
    case GI{i, c}:
      c

def gi.of(r: Glyph.Cache & List<&2, Paint.Item>) -> GI:
  match r:
    case (c, i):
      GI{i, c}

# The one place where text is painted: FACE.bend's `run`, with the loaded fonts and the glyph cache
# (`Cache.glyphs`, threaded through every call), at the alpha of the box the text is in.
def glyphs.run(+ff: Text.Fbox, gc: Glyph.Cache, +face: Face.Face, +size: U32, +col: U32, +alpha: U32, +x64: U32, +by: U32, +text: String, +tail: List<&2, Paint.Item>) -> GI:
  gi.of(Face.run(Text.unbox(ff), gc, face, size, col, alpha, x64, by, text, tail))

# A fragment of spaces or a tab paints nothing (a word's fragment never starts with either).
def blank(+s: String) -> Bool:
  match s:
    case SCon{Chr{32}, rest}:
      True{}
    case SCon{Chr{9}, rest}:
      True{}
    case SNil{}:
      True{}
    case _:
      False{}

def span0(-Ev: Data) -> SpanAt<Ev>:
  SpanAt{Nil{}, View.skin0(), Nil{}}

def span.get(-Ev: Data, +ss: IMap.IMap<&2, SpanAt<Ev>>, +k: U32) -> SpanAt<Ev>:
  IMap.at(SpanAt<Ev>, span0(Ev), ss, k)

def span.ink(-Ev: Data, +s: SpanAt<Ev>) -> List<&2, View.InkSet>:
  match s:
    case SpanAt{i, c, o}:
      i

def span.skin(-Ev: Data, +s: SpanAt<Ev>) -> View.Skin:
  match s:
    case SpanAt{i, c, o}:
      c

def span.on(-Ev: Data, +s: SpanAt<Ev>) -> List<&2, Web.DomEvent<Ev>>:
  match s:
    case SpanAt{i, c, o}:
      o

# How a paragraph's fragments are painted: tag 0 in `col`, span k in its own color edit over it, all
# at the alpha of the box the text is in (`op`), with the fonts.
type Tint<-Ev: Data> is Data:
  Tint{spans: IMap.IMap<&2, SpanAt<Ev>>, col: U32, op: U32, ff: Text.Fbox, s: U32}

def tint.by(-Ev: Data, +plain: Bool, +ss: IMap.IMap<&2, SpanAt<Ev>>, +tag: U32, +c: U32) -> U32:
  match plain:
    case True{}:
      c
    case False{}:
      ink_col(span.ink(Ev, span.get(Ev, ss, tag)), c)

def tint.col(-Ev: Data, +t: Tint<Ev>, +tag: U32) -> U32:
  match t:
    case Tint{ss, c, o, ff, sl}:
      tint.by(Ev, U32.is_eq(tag, 0), ss, tag, c)

def tint.op(-Ev: Data, +t: Tint<Ev>) -> U32:
  match t:
    case Tint{ss, c, o, ff, sl}:
      o

def tint.s(-Ev: Data, +t: Tint<Ev>) -> U32:
  match t:
    case Tint{ss, c, o, ff, sl}:
      sl

def tint.ff(-Ev: Data, +t: Tint<Ev>) -> Text.Fbox:
  match t:
    case Tint{ss, c, o, ff, sl}:
      ff

def frag.item(+b: Bool, +ff: Text.Fbox, +face: Face.Face, +size: U32, +col: U32, +alpha: U32, +x64: U32, +by: U32, +text: String, r: GI) -> GI:
  match b r:
    case True{} r:
      r
    case False{} GI{tail, gc}:
      glyphs.run(ff, gc, face, size, col, alpha, x64, by, text, tail)

def frags.items(-Ev: Data, fs: List<&2, Text.Frag>, +t: Tint<Ev>, +x64: U32, +by: U32, r: GI) -> GI:
  match fs:
    case Nil{}:
      r
    case Con{Text.Frag{Text.Style{+tag, +face, +size}, fa, n, +text, +fx, fw}, rest}:
      +k = tint.s(Ev, t)
      frag.item(blank(text), tint.ff(Ev, t), face, (size * k : U32), tint.col(Ev, t, tag), tint.op(Ev, t), ((x64 + fx) * k : U32), (by * k : U32), text, frags.items(Ev, rest, t, x64, by, r))

# A paragraph's runs: line by line from (x0, y), each line placed by `al` in `room` (at the start
# when it overflows), its baseline `base` below its top; in front of the items of `r`.
def para.items(-Ev: Data, ls: List<&2, Text.Line>, +t: Tint<Ev>, +room: U32, +al: View.TextAlign, +x0: U32, +y: U32, +lh: U32, +base: U32, r: GI) -> GI:
  match ls:
    case Nil{}:
      r
    case Con{Text.Line{fs, +w, x, at, end, sf}, rest}:
      +lx = (x0 + talign.off(al, room, Text.px_up(w)) : U32)
      frags.items(Ev, fs, t, (lx * 64 : U32), (y + base : U32), para.items(Ev, rest, t, room, al, x0, (y + lh : U32), lh, base, r))

def para.spots(-Ev: Data, ls: List<&2, Text.Line>, +room: U32, +al: View.TextAlign, +x0: U32, +y: U32, +lh: U32, +acc: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  match ls:
    case Nil{}:
      acc
    case Con{+l, rest}:
      +w = Text.px_up(Text.line.w(l))
      para.spots(Ev, rest, room, al, x0, (y + lh : U32), lh, Box{(x0 + talign.off(al, room, w) : U32), y, w, lh, line{Text.line.text(l)}} <> acc)

# A Laid with the glyph cache it leaves.
type LG<-Ev: Data> is Data:
  LG{laid: Laid<Ev>, gc: Glyph.Cache}

def lg.laid(-Ev: Data, +l: LG<Ev>) -> Laid<Ev>:
  match l:
    case LG{d, c}:
      d

def lg.gc(-Ev: Data, +l: LG<Ev>) -> Glyph.Cache:
  match l:
    case LG{d, c}:
      c

def text.laid(-Ev: Data, +ff: Text.Fbox, gc: Glyph.Cache, +me: Text.Meas, +p: View.Pen, +w: U32, +ex: Bool, +hh: Bool, +h: U32, +col: U32, +op: U32, +tr: Bool, +sc: U32) -> LG<Ev>:
  +bw = pick(U32, ex, w, U32.min(Text.max_px(me), w))
  +lh = pen.line(p)
  +pa = Text.lines(me, bw, lh)
  +bh = pick(U32, hh, h, para.h(pa))
  +gi = para.items(Ev, para.lines(pa), Tint{IMap.new(&2, SpanAt<Ev>), col, op, ff, sc}, bw, pen.align(p), 0, 0, lh, baseline(ff, pen.face(p), pen.size(p), lh), GI{Nil{}, gc})
  LG{Laid{bw, bh, gi.items(gi), pick(List<&2, Spot<Ev>>, tr, para.spots(Ev, para.lines(pa), bw, pen.align(p), 0, 0, lh, [Box{0, 0, bw, bh, node{"text"}}]), Nil{}), Nil{}, Nil{}, items.ink.s(gi.items(gi), 0, 0, sc), Nil{}}, gi.gc(gi)}

# ---------- Flow ----------

# A line's fragments grouped by tag: (tag, start, end) in 1/64 px, last first.
type Seg3 is Data:
  Seg3{tag: U32, x0: U32, x1: U32, face: Face.Face, size: U32}

def segs.go(fs: List<&2, Text.Frag>, +tag: U32, +x0: U32, +x1: U32, +f0: Face.Face, +z0: U32, +open: Bool, +acc: List<&2, Seg3>) -> List<&2, Seg3>:
  match fs:
    case Nil{}:
      opt(Seg3, open, Seg3{tag, x0, x1, f0, z0}, acc)
    case Con{Text.Frag{Text.Style{+t, +f, +z}, at, n, text, +fx, +fw}, rest}:
      +same = open && U32.is_eq(t, tag)
      segs.go(rest, t, pick(U32, same, x0, fx), (fx + fw : U32), pick(Face.Face, same, f0, f), pick(U32, same, z0, z), True{}, pick(List<&2, Seg3>, same, acc, opt(Seg3, open, Seg3{tag, x0, x1, f0, z0}, acc)))

def chip.has(+s: View.Skin) -> Bool:
  match s:
    case View.Skin{View.rgb{c}, bd, r, op, rg, cl, sh}:
      True{}
    case View.Skin{bg, View.Border{w, c, sd}, r, op, rg, cl, sh}:
      (w > 0 : U32)

def chip.item(+go: Bool, +chip: View.Skin, +x: U32, +y: U32, +w: U32, +h: U32, +tail: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match go:
    case False{}:
      tail
    case True{}:
      Paint.Offset{x, y, box.items(chip, w, h, Nil{})} <> tail

# Chips behind a line's spans, as CSS paints an inline background: across the span's text and its
# side pads (measured as room, `chip.pad64`), on the span's own font box (its face's ascent above the
# paragraph's baseline, its descent below; `by` is the baseline from the line's top).
def chips.line(-Ev: Data, +ff: Text.Fbox, sg: List<&2, Seg3>, +ss: IMap.IMap<&2, SpanAt<Ev>>, +lx: U32, +y: U32, +by: U32, +tail: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match sg:
    case Nil{}:
      tail
    case Con{Seg3{+t, +x0, +x1, +f, +z}, rest}:
      +chip = pick(View.Skin, U32.is_eq(t, 0), View.skin0(), span.skin(Ev, span.get(Ev, ss, t)))
      +x = (lx + x0 / 64 : U32)
      +asc = Face.ascent(Text.unbox(ff), f, z)
      +des = Face.descent(Text.unbox(ff), f, z)
      chips.line(Ev, ff, rest, ss, lx, y, by, chip.item((t > 0 : U32) && chip.has(chip), chip, x, (y + by - asc : U32), ((lx + Text.px_up(x1) : U32) - x : U32), (asc + des : U32), tail))

def hits.line(-Ev: Data, sg: List<&2, Seg3>, +ss: IMap.IMap<&2, SpanAt<Ev>>, +lx: U32, +y: U32, +lh: U32, +acc: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  match sg:
    case Nil{}:
      acc
    case Con{Seg3{+t, +x0, +x1, f, z}, rest}:
      +on = pick(List<&2, Web.DomEvent<Ev>>, U32.is_eq(t, 0), Nil{}, span.on(Ev, span.get(Ev, ss, t)))
      +x = (lx + x0 / 64 : U32)
      hits.line(Ev, rest, ss, lx, y, lh, opt(Spot<Ev>, Bool.not(is_nil(Web.DomEvent<Ev>, on)), Box{x, y, ((lx + Text.px_up(x1) : U32) - x : U32), lh, hit{0, on}}, acc))

def line.fs(+l: Text.Line) -> List<&2, Text.Frag>:
  match l:
    case Text.Line{fs, w, x, at, end, sf}:
      fs

def flow.chips(-Ev: Data, +ff: Text.Fbox, ls: List<&2, Text.Line>, +ss: IMap.IMap<&2, SpanAt<Ev>>, +room: U32, +al: View.TextAlign, +x0: U32, +y: U32, +lh: U32, +by: U32, +tail: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  match ls:
    case Nil{}:
      tail
    case Con{+l, rest}:
      +lx = (x0 + talign.off(al, room, Text.px_up(Text.line.w(l))) : U32)
      chips.line(Ev, ff, segs.go(line.fs(l), 0, 0, 0, Face.regular(), 0, False{}, Nil{}), ss, lx, y, by, flow.chips(Ev, ff, rest, ss, room, al, x0, (y + lh : U32), lh, by, tail))

def flow.hits(-Ev: Data, ls: List<&2, Text.Line>, +ss: IMap.IMap<&2, SpanAt<Ev>>, +room: U32, +al: View.TextAlign, +x0: U32, +y: U32, +lh: U32, +acc: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  match ls:
    case Nil{}:
      acc
    case Con{+l, rest}:
      +lx = (x0 + talign.off(al, room, Text.px_up(Text.line.w(l))) : U32)
      flow.hits(Ev, rest, ss, room, al, x0, (y + lh : U32), lh, hits.line(Ev, segs.go(line.fs(l), 0, 0, 0, Face.regular(), 0, False{}, Nil{}), ss, lx, y, lh, acc))

# A disabled flow has no hit spot, its links included.
def flow.laid(-Ev: Data, +ff: Text.Fbox, gc: Glyph.Cache, +tag: String, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +p: View.Pen, +me: Text.Meas, +ss: IMap.IMap<&2, SpanAt<Ev>>, +g: Geo, +sk: View.Skin, +col: U32, +tr: Bool, +sc: U32) -> LG<Ev>:
  +l = look.lay(lk)
  +lh = pen.line(p)
  +pa = Text.lines(me, geo.iw(g), lh)
  +bh = box_h(l, para.h(pa), geo.hh(g), geo.h(g))
  +bw = geo.w(g)
  +op = skin.op(sk)
  +al = pen.align(p)
  +dx = lay.left(l)
  +dy = lay.top(l)
  +texts = para.items(Ev, para.lines(pa), Tint{ss, col, op, ff, sc}, geo.iw(g), al, dx, dy, lh, baseline(ff, pen.face(p), pen.size(p), lh), GI{Nil{}, gc})
  +items = box.items(sk, bw, bh, flow.chips(Ev, ff, para.lines(pa), ss, geo.iw(g), al, dx, dy, lh, baseline(ff, pen.face(p), pen.size(p), lh), gi.items(texts)))
  +own = spot.own(Ev, on, id, off, bw, bh, spot.trace(Ev, tr, tag, bw, bh, Nil{}))
  +lines = pick(List<&2, Spot<Ev>>, tr, para.spots(Ev, para.lines(pa), geo.iw(g), al, dx, dy, lh, own), own)
  +ink = items.ink.s(items, 0, 0, sc)
  +links = pick(List<&2, Nd<Ev>>, off, Nil{}, hits.nodes(Ev, flow.hits(Ev, para.lines(pa), ss, geo.iw(g), al, dx, dy, lh, Nil{})))
  LG{Laid{bw, bh, items, pick(List<&2, Spot<Ev>>, off, lines, flow.hits(Ev, para.lines(pa), ss, geo.iw(g), al, dx, dy, lh, lines)), Nil{}, Nil{}, ink, own.node(Ev, on, id, off, bw, bh, ink, links)}, gi.gc(texts)}

# ---------- Field ----------

def pair.a(p: U32 & U32) -> U32:
  match p:
    case (a, b):
      a

def pair.b(p: U32 & U32) -> U32:
  match p:
    case (a, b):
      b

def caret.x(+pa: Text.Para, +i: U32, +back: Bool) -> U32:
  pair.a(Text.caret_at(pa, i, back))

def caret.y(+pa: Text.Para, +i: U32, +back: Bool) -> U32:
  pair.b(Text.caret_at(pa, i, back))

def fill.if(+w: U32, +x: U32, +y: U32, +h: U32, +c: U32, +a: U32, +tail: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  opt(Paint.Item, (w > 0 : U32) && (h > 0 : U32), Paint.Fill{x, y, w, h, 0, c, a}, tail)

# The selection from index a to b (a < b): from a (at the start of its line when it is at a soft
# break) to b (at the end of its line), one fill on one line, else the first line's end, the lines
# between and the last line's start, `right` wide at most; empty fills are left out.
def sel.items(+pa: Text.Para, +a: U32, +b: U32, +right: U32, +lh: U32, +co: Colors, +tail: List<&2, Paint.Item>) -> List<&2, Paint.Item>:
  +x1 = caret.x(pa, a, False{})
  +y1 = caret.y(pa, a, False{})
  +x2 = caret.x(pa, b, True{})
  +y2 = caret.y(pa, b, True{})
  +c = colors.sel(co)
  +al = colors.sel_alpha(co)
  +mid = (y1 + lh : U32)
  pick(List<&2, Paint.Item>, U32.is_eq(y1, y2), fill.if(sub0(x2, x1), x1, y1, lh, c, al, tail), fill.if(sub0(right, x1), x1, y1, lh, c, al, fill.if(right, 0, mid, sub0(y2, mid), c, al, fill.if(x2, 0, y2, lh, c, al, tail))))

# A field's text as laid, its height and its content height.
def field.para(+vm: Text.Meas, +hm: Text.Meas, +empty: Bool, +iw: U32, +lh: U32) -> Text.Para:
  Text.lines(pick(Text.Meas, empty, hm, vm), iw, lh)

def field.bh(+l: View.Lay, +pa: Text.Para, +lines: U32, +lh: U32, +g: Geo) -> U32:
  box_h(l, (U32.min(U32.max(para.n(pa), 1), U32.max(lines, 1)) * lh : U32), geo.hh(g), geo.h(g))

# How far the focused field's text is shifted: the stage's shift, moved only as much as the caret
# needs to stay inside (and no further than the text needs), so the text does not jump back.
def field.sx(+pa: Text.Para, +ci: U32, +back: Bool, +on: Bool, +iw: U32, +s0: U32) -> U32:
  +cx = caret.x(pa, ci, back)
  +lo = sub0((cx + 1 : U32), iw)
  pick(U32, on, U32.max(U32.min(U32.max(U32.min(s0, cx), lo), sub0((para.w(pa) + 1 : U32), iw)), lo), 0)

def field.sy(+pa: Text.Para, +ci: U32, +back: Bool, +on: Bool, +ih: U32, +lh: U32, +s0: U32) -> U32:
  +cy = caret.y(pa, ci, back)
  +lo = sub0((cy + lh : U32), ih)
  pick(U32, on, U32.max(U32.min(U32.max(U32.min(s0, cy), lo), sub0(para.h(pa), ih)), lo), 0)

def field.ci(+empty: Bool, +e: Env) -> U32:
  pick(U32, empty, 0, env.caret(e))

# A disabled field has no spot (the stage cannot focus it).
def field.laid(-Ev: Data, +ff: Text.Fbox, gc: Glyph.Cache, +tag: String, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +p: View.Pen, +pa: Text.Para, +empty: Bool, +lines: U32, +g: Geo, +sk: View.Skin, +col: U32, +e: Env, +sx: U32, +sy: U32, +tr: Bool) -> LG<Ev>:
  +l = look.lay(lk)
  +many = (lines > 1 : U32)
  +lh = pen.line(p)
  +iw = geo.iw(g)
  +bw = geo.w(g)
  +bh = field.bh(l, pa, lines, lh, g)
  +ih = sub0(bh, lay.pady(l))
  +fo = is_id(env.focus(e), id)
  +ci = field.ci(empty, e)
  +cx = U32.min(caret.x(pa, ci, env.back(e)), sub0((sx + iw : U32), 1))
  +cy = caret.y(pa, ci, env.back(e))
  +ty0 = pick(U32, many, lay.top(l), (lay.top(l) + half((ih - lh : U32)) : U32))
  +tx = (lay.left(l) - sx : U32)
  +ty = (ty0 - sy : U32)
  +op = skin.op(sk)
  +co = env.colors(e)
  +caret = opt(Paint.Item, fo, Paint.Fill{cx, cy, 1, lh, 0, col, 255}, Nil{})
  +gt = para.items(Ev, para.lines(pa), Tint{IMap.new(&2, SpanAt<Ev>), pick(U32, empty, colors.hint(co), col), op, ff, env.scale(e)}, iw, View.text_start{}, 0, 0, lh, baseline(ff, pen.face(p), pen.size(p), lh), GI{caret, gc})
  +texts = gi.items(gt)
  +a = U32.min(env.caret(e), env.anchor(e))
  +b = U32.max(env.caret(e), env.anchor(e))
  +inner = pick(List<&2, Paint.Item>, fo && Bool.not(empty) && (a < b : U32), sel.items(pa, a, b, U32.max(iw, para.w(pa)), lh, co, texts), texts)
  +items = box.items(skin.noclip(sk), bw, bh, [Paint.Clip{lay.left(l), lay.top(l), iw, ih, 0, [Paint.Offset{tx, ty, inner}]}])
  +own = opt(Spot<Ev>, Bool.not(off), Box{0, 0, bw, bh, field{id, on, pa, tx, ty}}, spot.trace(Ev, tr, tag, bw, bh, Nil{}))
  +ink = items.ink.s(items, 0, 0, env.scale(e))
  LG{Laid{bw, bh, items, pick(List<&2, Spot<Ev>>, tr, para.spots(Ev, para.lines(pa), iw, View.text_start{}, tx, ty, lh, own), own), Nil{}, Nil{}, ink, opt(Nd<Ev>, Bool.not(off), Nd{0, 0, bw, bh, field{id, on, pa, tx, ty}, ink, Nil{}}, Nil{})}, gi.gc(gt)}

# ---------- Icon, box, scroll, mark ----------

# An icon takes the opacity of the box it is directly in (as a text does) times its own.
def icon.laid(-Ev: Data, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +name: String, +g: Geo, +sk: View.Skin, +col: U32, +op: U32, +tr: Bool) -> Laid<Ev>:
  +bw = geo.w(g)
  +bh = box_h(look.lay(lk), 0, geo.hh(g), geo.h(g))
  +sz = U32.min(bw, bh)
  +ink = rk.union(items.ink(box.items(sk, bw, bh, Nil{}), 0, 0), pick(Rk, U32.is_eq(sz, 0), Rk0{}, rk.box(((bw - sz) / 2 - 1 : U32), ((bh - sz) / 2 - 1 : U32), (sz + 2 : U32), (sz + 2 : U32))))
  Laid{bw, bh, box.items(sk, bw, bh, icon_items(name, bw, bh, col, ((op * skin.op(sk) + 127) / 255 : U32), Nil{})), spot.own(Ev, on, id, off, bw, bh, spot.trace(Ev, tr, "icon " ++ name, bw, bh, Nil{})), Nil{}, Nil{}, ink, own.node(Ev, on, id, off, bw, bh, ink, Nil{})}

# A clipped box's children are hit only where they are painted: inside the box less its border.
def el.laid(-Ev: Data, +tag: String, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +sk: View.Skin, +g: Geo, +ps: Pos, +ls: List<&2, Laid<Ev>>, +tr: Bool) -> Laid<Ev>:
  +l = look.lay(lk)
  +bw = geo.w(g)
  +bh = box_h(l, pos.ch(ps), geo.hh(g), geo.h(g))
  +dx = lay.left(l)
  +dy = lay.top(l)
  +ks = kids.spots(Ev, ls, pos.xs(ps), pos.ys(ps), dx, dy, Nil{})
  +own = spot.own(Ev, on, id, off, bw, bh, spot.trace(Ev, tr, tag, bw, bh, Nil{}))
  +i = skin.inset(sk)
  +ss = pick(List<&2, Spot<Ev>>, skin.clip(sk) && Bool.not(is_nil(Spot<Ev>, ks)), Cut{i, i, sub0(bw, (2 * i : U32)), sub0(bh, (2 * i : U32)), ks} <> own, cat(Spot<Ev>, ks, own))
  +clip = skin.clip(sk)
  +kink = kids.ink(Ev, ls, pos.xs(ps), pos.ys(ps), dx, dy)
  +ink = rk.union(items.ink(box.items(skin.noclip(sk), bw, bh, Nil{}), 0, 0), pick(Rk, clip, rk.cut(kink, i, i, sub0(bw, (2 * i : U32)), sub0(bh, (2 * i : U32))), kink))
  +kn = kids.nodes(Ev, ls, pos.xs(ps), pos.ys(ps), dx, dy)
  +kn2 = pick(List<&2, Nd<Ev>>, clip && Bool.not(is_nil(Nd<Ev>, kn)), [NCut{i, i, sub0(bw, (2 * i : U32)), sub0(bh, (2 * i : U32)), kn}], kn)
  Laid{bw, bh, box.items(sk, bw, bh, kids.items(Ev, ls, pos.xs(ps), pos.ys(ps), dx, dy)), ss, kids.pend(Ev, ls), kids.scrolls(Ev, ls), ink, own.node(Ev, on, id, off, bw, bh, ink, kn2)}

def axis.v(+a: View.Axis) -> Bool:
  match a:
    case View.horizontal{}:
      False{}
    case _:
      True{}

def axis.h(+a: View.Axis) -> Bool:
  match a:
    case View.vertical{}:
      False{}
    case _:
      True{}

def ks.maxhi(ks: List<&2, KI>) -> U32:
  match ks:
    case Nil{}:
      0
    case Con{+k, rest}:
      U32.max(pick(U32, ki.flow(k), ki.hi(k), 0), ks.maxhi(rest))

# A scroll's content width: its viewport's, or wider for a scroll that also moves sideways.
def pane.cw(+ax: View.Axis, +vw: U32, +ks: List<&2, KI>) -> U32:
  pick(U32, axis.h(ax), U32.max(vw, ks.maxhi(ks)), vw)

# A scroll's content: its children at their places, as one Laid as wide and tall as the content.
def content.of(-Ev: Data, +ls: List<&2, Laid<Ev>>, +ps: Pos, +cw: U32) -> Laid<Ev>:
  Laid{cw, pos.ch(ps), kids.items(Ev, ls, pos.xs(ps), pos.ys(ps), 0, 0), kids.spots(Ev, ls, pos.xs(ps), pos.ys(ps), 0, 0, Nil{}), kids.pend(Ev, ls), kids.scrolls(Ev, ls), kids.ink(Ev, ls, pos.xs(ps), pos.ys(ps), 0, 0), kids.nodes(Ev, ls, pos.xs(ps), pos.ys(ps), 0, 0)}

# An offset the stage holds, read as signed and clamped to 0..max.
def sclamp(+v: U32, +max: U32) -> U32:
  pick(U32, Paint.is_neg(v), 0, U32.min(v, max))

def pane.oy(+on: Bool, +stick: Bool, +sc: Scrolled, +ch: U32, +vh: U32) -> U32:
  pick(U32, on, pick(U32, stick && scroll.stuck(sc), sub0(ch, vh), sclamp(scroll.y(sc), sub0(ch, vh))), 0)

def pane.ox(+on: Bool, +sc: Scrolled, +cw: U32, +vw: U32) -> U32:
  pick(U32, on, sclamp(scroll.x(sc), sub0(cw, vw)), 0)

# A scroll's box over its content, at the offset (ox, oy) it shows; its ScrollOut says the offset and
# how far it is from the one the stage asked (`dy`: clamped, or moved to keep a row in place).
def pane.laid.at(-Ev: Data, +tag: String, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +g: Geo, +cl: Laid<Ev>, +sk: View.Skin, +e: Env, +ox: U32, +oy: U32, +asked: U32) -> Laid<Ev>:
  +l = look.lay(lk)
  +bw = geo.w(g)
  +cw = laid.w(Ev, cl)
  +ch = laid.h(Ev, cl)
  +bh = box_h(l, ch, geo.hh(g), geo.h(g))
  +vw = sub0(bw, lay.padx(l))
  +vh = sub0(bh, lay.pady(l))
  +px = lay.left(l)
  +py = lay.top(l)
  +inner = {[Paint.Clip{px, py, vw, vh, 0, [Paint.Offset{(px - ox : U32), (py - oy : U32), laid.items(Ev, cl)}]}] : List<&2, Paint.Item>}
  +own = {Box{px, py, vw, vh, scroll{id, cw, ch, ox, oy}} <> spot.own(Ev, on, id, off, bw, bh, spot.trace(Ev, env.trace(e), tag, bw, bh, Nil{})) : List<&2, Spot<Ev>>}
  +ink = rk.union(items.ink(box.items(skin.noclip(sk), bw, bh, Nil{}), 0, 0), rk.cut(rk.shift(laid.ink(Ev, cl), (px - ox : U32), (py - oy : U32)), px, py, vw, vh))
  +sn = {Nd{px, py, vw, vh, scroll{id, cw, ch, ox, oy}, ink, [NShift{px, py, [NCut{0, 0, vw, vh, nshift(Ev, Paint.neg(ox), Paint.neg(oy), laid.nodes(Ev, cl), Nil{})}]}]} : Nd<Ev>}
  Laid{bw, bh, box.items(skin.noclip(sk), bw, bh, inner), shift(Ev, px, py, [Cut{0, 0, vw, vh, shift(Ev, Paint.neg(ox), Paint.neg(oy), laid.spots(Ev, cl), Nil{})}], own), laid.pend(Ev, cl), ScrollOut{id, vw, vh, cw, ch, ox, oy, (oy - scroll.y(env.scroll(e, id)) : U32)} <> laid.scrolls(Ev, cl), ink, own.node(Ev, on, id, off, bw, bh, ink, [sn])}

def pane.laid(-Ev: Data, +tag: String, +id: U32, +on: List<&2, Web.DomEvent<Ev>>, +off: Bool, +lk: View.Look, +vert: Bool, +horiz: Bool, +stick: Bool, +g: Geo, +cl: Laid<Ev>, +sk: View.Skin, +e: Env) -> Laid<Ev>:
  +l = look.lay(lk)
  +cw = laid.w(Ev, cl)
  +ch = laid.h(Ev, cl)
  +vw = sub0(geo.w(g), lay.padx(l))
  +vh = sub0(box_h(l, ch, geo.hh(g), geo.h(g)), lay.pady(l))
  +sc = env.scroll(e, id)
  pane.laid.at(Ev, tag, id, on, off, lk, g, cl, sk, e, pane.ox(horiz, sc, cw, vw), pane.oy(vert, stick, sc, ch, vh), scroll.y(sc))

def mark.laid(-Ev: Data, +id: U32, +l: Laid<Ev>) -> Laid<Ev>:
  match l:
    case Laid{+w, +h, i, s, p, so, +ik, nd}:
      Laid{w, h, i, cat(Spot<Ev>, s, [Box{0, 0, w, h, mark{id}}]), p, so, ik, [Nd{0, 0, w, h, mark{id}, ik, nd}]}

def pend.laid(-Ev: Data, +z: U32, +at: View.Anchor, +kid: List<&2, M<Ev>>, +col: U32, +under: U32) -> Laid<Ev>:
  Laid{0, 0, Nil{}, Nil{}, [Pend{z, at, kid, col, under, 0}], Nil{}, Rk0{}, [NHole{}]}

# ---------- The cache ----------

def bool_eq(+a: Bool, +b: Bool) -> Bool:
  (a && b) || (Bool.not(a) && Bool.not(b))

# Whether a part's entry can be reused as it is: a leaf (it holds no part and no scroll of parts),
# placed with the same spec, colors and backdrop, every id in it in the same state.
def entry.ok(-Ev: Data, +en: Entry<Ev>, +s: Spec<Ev>, +e: Env, +col: U32, +op: U32, +under: U32) -> Bool:
  match en s:
    case Entry{v, p, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, o, u, l} Spec{w2, ex2, hh2, h2}:
      lf && U32.is_eq(w, w2) && bool_eq(ex, ex2) && bool_eq(hh, hh2) && U32.is_eq(h, h2) && U32.is_eq(c, col) && U32.is_eq(o, op) && U32.is_eq(u, under) && u32s_eq(sg, sig(e, ids))
    case _ _:
      False{}

def entry.laid(-Ev: Data, +en: Entry<Ev>) -> Laid<Ev>:
  match en:
    case Entry{v, p, em, inn, kid, lo, hi, lf, w, ex, hh, h, sg, ids, c, o, u, l}:
      l

def mk.entry(-Ev: Data, +ver: U32, +p: View.Pen, +mid: U32, +kid: List<&2, M<Ev>>, +lo: U32, +hi: U32, +w: U32, +ex: Bool, +hh: Bool, +h: U32, +e: Env, +col: U32, +op: U32, +under: U32, +l: Laid<Ev>) -> Entry<Ev>:
  +ids = m.ids(Ev, kid, opt(U32, U32.is_ne(mid, 0), mid, Nil{}))
  Entry{ver, p, mid, m.inner(Ev, kid, Nil{}), kid, lo, hi, m.leaf(Ev, kid), w, ex, hh, h, sig(e, ids), ids, col, op, under, l}

def acc.add(-Ev: Data, +a: Acc<Ev>, +key: U32, +en: Entry<Ev>) -> Acc<Ev>:
  match a:
    case Acc{Cache{g, pa, pn, gl}, n, pk, ag, sx, sy}:
      Acc{Cache{g, IMap.set(&2, Entry<Ev>, pa, key, en), pn, gl}, (n + 1 : U32), key <> pk, ag, sx, sy}

def acc.miss(-Ev: Data, +a: Acc<Ev>, +key: U32) -> Acc<Ev>:
  match a:
    case Acc{c, n, pk, ag, sx, sy}:
      Acc{c, (n + 1 : U32), key <> pk, ag, sx, sy}

def acc.vs(-Ev: Data, +a: Acc<Ev>, +id: U32, +vs: VS<Ev>) -> Acc<Ev>:
  match a:
    case Acc{Cache{g, pa, pn, gl}, n, pk, ag, sx, sy}:
      Acc{Cache{g, pa, IMap.set(&2, VS<Ev>, pn, id, vs), gl}, n, pk, ag, sx, sy}

def acc.again(-Ev: Data, +a: Acc<Ev>, +more: Bool) -> Acc<Ev>:
  match a:
    case Acc{c, n, pk, ag, sx, sy}:
      Acc{c, n, pk, ag || more, sx, sy}

def acc.gc(-Ev: Data, +a: Acc<Ev>) -> Glyph.Cache:
  match a:
    case Acc{Cache{g, pa, pn, gl}, n, pk, ag, sx, sy}:
      gl

def acc.with_gc(-Ev: Data, +a: Acc<Ev>, +gc: Glyph.Cache) -> Acc<Ev>:
  match a:
    case Acc{Cache{g, pa, pn, gl}, n, pk, ag, sx, sy}:
      Acc{Cache{g, pa, pn, gc}, n, pk, ag, sx, sy}

def acc.shift(-Ev: Data, +a: Acc<Ev>, +on: Bool, +x: U32, +y: U32) -> Acc<Ev>:
  match a:
    case Acc{c, n, pk, ag, sx, sy}:
      Acc{c, n, pk, ag, pick(U32, on, x, sx), pick(U32, on, y, sy)}

def acc.cache(-Ev: Data, +a: Acc<Ev>) -> Cache<Ev>:
  match a:
    case Acc{c, n, pk, ag, sx, sy}:
      c

def acc.panes(-Ev: Data, +a: Acc<Ev>) -> IMap.IMap<&2, VS<Ev>>:
  match a:
    case Acc{Cache{g, pa, pn, gl}, n, pk, ag, sx, sy}:
      pn

# The specs with each reusable part's entry turned into Reuse (so `place` does not walk it).
def prep(-Ev: Data, +ms: List<&2, M<Ev>>, +ss: List<&2, Spec<Ev>>, +e: Env, +col: U32, +op: U32, +under: U32) -> List<&2, Spec<Ev>>:
  match ms ss:
    case Con{Mp{k, v, p, mi, Some{+en}, kid, lo, hi, kp}, rest} Con{+s, sr}:
      pick(Spec<Ev>, entry.ok(Ev, en, s, e, col, op, under), Reuse{entry.laid(Ev, en)}, s) <> prep(Ev, rest, sr, e, col, op, under)
    case Con{m, rest} Con{s, sr}:
      s <> prep(Ev, rest, sr, e, col, op, under)
    case _ _:
      Nil{}

# ---------- Virtual scrolls (placing) ----------
#
# A scroll whose children are all parts (each maybe right inside a mark) and that scrolls vertically
# is virtual: its children are rows (`Row`) kept in chunks of 256 by position and matched to the
# children by key, in the cache by the scroll's id (see the header). Placing it is done in passes
# (`Mv` steps of `place`): each finds the rows in view (with `over()` pixels above and below) from the
# chunk sums and the offset, measures the rows not measured (asking `part(st, key)`), places them
# (a row whose entry still fits is reused), and counts the others by their heights; passes go on
# until the rows in view were all placed in the last pass, at most `passes()` of them (then
# `out.again` says to call again).

def over() -> U32:
  64

def passes() -> U32:
  8

def vs.gen(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      g

def vs.chunks(-Ev: Data, +vs: VS<Ev>) -> List<&2, Chunk<Ev>>:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      cs

def vs.n(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      n

def vs.pen(-Ev: Data, +vs: VS<Ev>) -> View.Pen:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      p

def vs.est(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      est

def vs.r0(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      r0

def vs.r1(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      r1

def chunks.sum(-Ev: Data, cs: List<&2, Chunk<Ev>>, +est: U32) -> U32:
  match cs:
    case Nil{}:
      0
    case Con{+c, rest}:
      (chunk.ht(Ev, c, est) + chunks.sum(Ev, rest, est) : U32)

# The content height: every row's height (measured, or the estimate) and the gaps between them.
def vs.total(-Ev: Data, +vs: VS<Ev>, +gap: U32) -> U32:
  (chunks.sum(Ev, vs.chunks(Ev, vs), vs.est(Ev, vs)) + gaps(vs.n(Ev, vs), gap) : U32)

# The latest state of a virtual scroll: the one placed last (in the cache) when its rows are the same
# sequence, else the one measure made.
def vs.cur(-Ev: Data, +m: Maybe<&2, VS<Ev>>, +vs: VS<Ev>) -> VS<Ev>:
  match m:
    case None{}:
      vs
    case Some{+c}:
      pick(VS<Ev>, U32.is_eq(vs.gen(Ev, c), vs.gen(Ev, vs)) && pen_eq(vs.pen(Ev, c), vs.pen(Ev, vs)), c, vs)

def row.ht(-Ev: Data, +r: Row<Ev>, +est: U32) -> U32:
  pick(U32, U32.is_eq(row.w(Ev, r), 0), est, row.h(Ev, r))

# The rows in view: [i0, i1) and the top of row i0, for content rows between `top` and `bot`. Chunks
# entirely above are skipped by their sums; the walk stops after the first row below.
type Rg is Data:
  Rg{i0: U32, i1: U32, y0: U32}

def rg.go(-Ev: Data, cs: List<&2, Chunk<Ev>>, rs: List<&2, Row<Ev>>, +top: U32, +bot: U32, +gap: U32, +est: U32, +y: U32, +i: U32, +i0: U32, +y0: U32, +found: Bool, stop: Bool) -> Rg:
  match cs rs stop:
    case _ _ True{}:
      Rg{i0, i, y0}
    case Nil{} Nil{} False{}:
      Rg{pick(U32, found, i0, i), i, pick(U32, found, y0, y)}
    case Con{+c, crest} Nil{} False{}:
      +n = chunk.n(Ev, c)
      +span = (chunk.ht(Ev, c, est) + gap * n : U32)
      +skip = Bool.not(found) && (y + span <= top : U32)
      rg.go(Ev, crest, pick(List<&2, Row<Ev>>, skip, Nil{}, chunk.rows(Ev, c)), top, bot, gap, est, pick(U32, skip, (y + span : U32), y), pick(U32, skip, (i + n : U32), i), i0, y0, found, found && (y >= bot : U32))
    case cs Con{+r, rr} False{}:
      +h = row.ht(Ev, r, est)
      +vis = (y < bot : U32) && ((y + h > top : U32) || (U32.is_eq(h, 0) && (y >= top : U32)))
      +first = Bool.not(found) && vis
      +ny = (y + h + gap : U32)
      rg.go(Ev, cs, rr, top, bot, gap, est, ny, (i + 1 : U32), pick(U32, first, i, i0), pick(U32, first, y, y0), found || vis, (found || vis) && (ny >= bot : U32))

def rg.i0(+r: Rg) -> U32:
  match r:
    case Rg{a, b, y}:
      a

def rg.i1(+r: Rg) -> U32:
  match r:
    case Rg{a, b, y}:
      b

def rg.y0(+r: Rg) -> U32:
  match r:
    case Rg{a, b, y}:
      y

def vs.range(-Ev: Data, +vs: VS<Ev>, +top: U32, +bot: U32, +gap: U32) -> Rg:
  rg.go(Ev, vs.chunks(Ev, vs), Nil{}, top, bot, gap, vs.est(Ev, vs), 0, 0, 0, 0, False{}, False{})

# The rows i0..i1 (chunks before them skipped by their counts).
def sl.go(-Ev: Data, cs: List<&2, Chunk<Ev>>, rs: List<&2, Row<Ev>>, +i0: U32, +i1: U32, +i: U32, stop: Bool) -> List<&2, Row<Ev>>:
  match cs rs stop:
    case _ _ True{}:
      Nil{}
    case Nil{} Nil{} False{}:
      Nil{}
    case Con{+c, crest} Nil{} False{}:
      +n = chunk.n(Ev, c)
      +skip = (i + n <= i0 : U32)
      sl.go(Ev, crest, pick(List<&2, Row<Ev>>, skip, Nil{}, chunk.rows(Ev, c)), i0, i1, pick(U32, skip, (i + n : U32), i), (i >= i1 : U32))
    case cs Con{+r, rr} False{}:
      opt(Row<Ev>, (i >= i0 : U32), r, sl.go(Ev, cs, rr, i0, i1, (i + 1 : U32), (i + 1 >= i1 : U32)))

def vs.slice(-Ev: Data, +vs: VS<Ev>, +i0: U32, +i1: U32) -> List<&2, Row<Ev>>:
  sl.go(Ev, vs.chunks(Ev, vs), Nil{}, i0, i1, 0, (i0 >= i1 : U32))

# Where row i0 starts: the chunks before it by their sums, then its chunk's rows.
def top.go(-Ev: Data, cs: List<&2, Chunk<Ev>>, rs: List<&2, Row<Ev>>, +i0: U32, +gap: U32, +est: U32, +i: U32, +y: U32, stop: Bool) -> U32:
  match cs rs stop:
    case _ _ True{}:
      y
    case Nil{} Nil{} False{}:
      y
    case Con{+c, crest} Nil{} False{}:
      +n = chunk.n(Ev, c)
      +skip = (i + n <= i0 : U32)
      top.go(Ev, crest, pick(List<&2, Row<Ev>>, skip, Nil{}, chunk.rows(Ev, c)), i0, gap, est, pick(U32, skip, (i + n : U32), i), pick(U32, skip, (y + chunk.ht(Ev, c, est) + gap * n : U32), y), (i >= i0 : U32))
    case cs Con{+r, rr} False{}:
      top.go(Ev, cs, rr, i0, gap, est, (i + 1 : U32), (y + row.ht(Ev, r, est) + gap : U32), (i + 1 >= i0 : U32))

def rows.top(-Ev: Data, +vs: VS<Ev>, +i0: U32, +gap: U32) -> U32:
  top.go(Ev, vs.chunks(Ev, vs), Nil{}, i0, gap, vs.est(Ev, vs), 0, 0, U32.is_eq(i0, 0))

def row.hd(-Ev: Data, +rs: List<&2, Row<Ev>>, +d: Row<Ev>) -> Row<Ev>:
  match rs:
    case Con{r, rest}:
      r
    case _:
      d

# Rows idx.. of a chunk with those in [i0, i1) replaced by `news` (in order).
def rows.put(-Ev: Data, rs: List<&2, Row<Ev>>, +idx: U32, +i0: U32, +i1: U32, +news: List<&2, Row<Ev>>) -> List<&2, Row<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{+r, rr}:
      +in = (idx >= i0 : U32) && (idx < i1 : U32)
      pick(Row<Ev>, in, row.hd(Ev, news, r), r) <> rows.put(Ev, rr, (idx + 1 : U32), i0, i1, pick(List<&2, Row<Ev>>, in, rows.tail(Ev, news), news))

def chunk.put(-Ev: Data, +ov: Bool, +c: Chunk<Ev>, +ci: U32, +i0: U32, +i1: U32, +news: List<&2, Row<Ev>>) -> Chunk<Ev>:
  match ov:
    case False{}:
      c
    case True{}:
      chunk.of(Ev, rows.put(Ev, chunk.rows(Ev, c), ci, i0, i1, news))

def cs.put(-Ev: Data, cs: List<&2, Chunk<Ev>>, +ci: U32, +i0: U32, +i1: U32, +news: List<&2, Row<Ev>>) -> List<&2, Chunk<Ev>>:
  match cs:
    case Nil{}:
      Nil{}
    case Con{+c, rest}:
      +n = chunk.n(Ev, c)
      +ov = (ci < i1 : U32) && (ci + n > i0 : U32)
      +k = sub0(U32.min(i1, (ci + n : U32)), U32.max(i0, ci))
      chunk.put(Ev, ov, c, ci, i0, i1, news) <> cs.put(Ev, rest, (ci + n : U32), i0, i1, rows.drop(Ev, U32.to_nat(pick(U32, ov, k, 0)), news))

def vs.put(-Ev: Data, +vs: VS<Ev>, +i0: U32, +news: List<&2, Row<Ev>>) -> VS<Ev>:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      VS{g, p, n, cs.put(Ev, cs, 0, i0, (i0 + rows.len(Ev, news) : U32), news), est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}

# A row measured when it has no measured tree: its part asked for (inside its mark) and measured.
def row.measure(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, +r: Row<Ev>, +st: St, +p: View.Pen, +cache: Cache<Ev>, +ff: Text.Fbox) -> Row<Ev>:
  match r:
    case Row{+mid, +k, v, h, w, Nil{}, e}:
      +kn = {[part(st, k)] : List<&2, View.Node<Ev>>}
      Row{mid, k, v, h, w, measure(~St, ~Ev, ~part, d, kn, peek(~St, ~Ev, ~part, kn, cache, p, mid, st), st, p, cache, mid, ff), None{}}
    case r:
      r

def rows.measure(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, rs: List<&2, Row<Ev>>, +st: St, +p: View.Pen, +cache: Cache<Ev>, +ff: Text.Fbox) -> List<&2, Row<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      row.measure(~St, ~Ev, ~part, d, r, st, p, cache, ff) <> rows.measure(~St, ~Ev, ~part, d, rest, st, p, cache, ff)

# A row as the part `place` places (its entry not kept in the parts cache: the row keeps it).
def row.m(-Ev: Data, +p: View.Pen, +r: Row<Ev>) -> M<Ev>:
  match r:
    case Row{mid, k, v, h, w, m, e}:
      Mp{k, v, p, mid, e, m, ms.max_lo(Ev, m), ms.max_hi(Ev, m), False{}}

def rows.ms(-Ev: Data, +p: View.Pen, rs: List<&2, Row<Ev>>) -> List<&2, M<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      row.m(Ev, p, r) <> rows.ms(Ev, p, rest)

def row.spec(-Ev: Data, +cw: U32, +al: View.Align, +r: Row<Ev>) -> Spec<Ev>:
  match r:
    case Row{mid, k, v, h, w, m, e}:
      Spec{cw, ki.exact(ki.head(infos(Ev, m)), al), False{}, 0}

def rows.specs(-Ev: Data, +cw: U32, +al: View.Align, rs: List<&2, Row<Ev>>) -> List<&2, Spec<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      row.spec(Ev, cw, al, r) <> rows.specs(Ev, cw, al, rest)

# A placed row: its height and width now real, its entry kept.
def row.done(-Ev: Data, +r: Row<Ev>, +l: Laid<Ev>, +s: Spec<Ev>, +p: View.Pen, +e: Env, +col: U32, +op: U32, +under: U32) -> Row<Ev>:
  match r s:
    case Row{+mid, +k, +v, h, w, +m, oe} Spec{+sw, +ex, +hh, +sh}:
      Row{mid, k, v, laid.h(Ev, l), (sw + 1 : U32), m, Some{mk.entry(Ev, v, p, mid, m, ms.max_lo(Ev, m), ms.max_hi(Ev, m), sw, ex, hh, sh, e, col, op, under, l)}}
    case r _:
      r

def rows.done(-Ev: Data, rs: List<&2, Row<Ev>>, +ls: List<&2, Laid<Ev>>, +ss: List<&2, Spec<Ev>>, +p: View.Pen, +e: Env, +col: U32, +op: U32, +under: U32) -> List<&2, Row<Ev>>:
  match rs ls ss:
    case Con{r, rr} Con{+l, lr} Con{+s, sr}:
      row.done(Ev, r, l, s, p, e, col, op, under) <> rows.done(Ev, rr, lr, sr, p, e, col, op, under)
    case _ _ _:
      Nil{}

def rows.firsts.add(+first: Bool, +h: U32, r: U32 & U32) -> U32 & U32:
  match r:
    case (+s, +n):
      (pick(U32, first, (s + h : U32), s), pick(U32, first, (n + 1 : U32), n))

# The rows measured the first time (never measured before at any width) feed the estimate.
def rows.firsts(-Ev: Data, rs: List<&2, Row<Ev>>, +ls: List<&2, Laid<Ev>>) -> U32 & U32:
  match rs ls:
    case Con{Row{mid, k, v, h, +w, m, e}, rr} Con{+l, lr}:
      rows.firsts.add(U32.is_eq(w, 0), laid.h(Ev, l), rows.firsts(Ev, rr, lr))
    case _ _:
      (0, 0)

# The estimate, after rows were measured: the average height of every row measured so far in this
# scroll (it moves within a call, pass after pass), or three lines of its pen before any.
def vs.est.by(-Ev: Data, +vs: VS<Ev>, +s: U32, +k: U32) -> VS<Ev>:
  match vs:
    case VS{g, +p, n, cs, est, +ms, +mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      +ms2 = (ms + s : U32)
      +mc2 = (mc + k : U32)
      VS{g, p, n, cs, pick(U32, (mc2 > 0 : U32), (ms2 / U32.max(mc2, 1) : U32), est), ms2, mc2, r0, r1, cw, ai, ak, aok, ad, oy}

def vs.estimate(-Ev: Data, +vs: VS<Ev>, sn: U32 & U32) -> VS<Ev>:
  match sn:
    case (+s, +k):
      vs.est.by(Ev, vs, s, k)

# A row out of view keeps only its height.
def row.forget(-Ev: Data, +keep: Bool, +r: Row<Ev>) -> Row<Ev>:
  match keep r:
    case True{} r:
      r
    case False{} Row{mid, k, v, h, w, m, e}:
      Row{mid, k, v, h, w, Nil{}, None{}}

def rows.forget(-Ev: Data, rs: List<&2, Row<Ev>>, +idx: U32, +i0: U32, +i1: U32) -> List<&2, Row<Ev>>:
  match rs:
    case Nil{}:
      Nil{}
    case Con{r, rest}:
      row.forget(Ev, (idx >= i0 : U32) && (idx < i1 : U32), r) <> rows.forget(Ev, rest, (idx + 1 : U32), i0, i1)

def vs.mark(-Ev: Data, +vs: VS<Ev>, +i0: U32, +i1: U32, +cw: U32, +ai: U32, +ak: U32, +aok: Bool, +ad: U32, +oy: U32) -> VS<Ev>:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, w, a0, a1, a2, a3, a4}:
      VS{g, p, n, cs, est, ms, mc, i0, i1, cw, ai, ak, aok, ad, oy}

# The rows placed in this call or the last ([u0, u1)) but not in view now lose their trees and items.
def vs.forget(-Ev: Data, +vs: VS<Ev>, +u0: U32, +u1: U32, +i0: U32, +i1: U32) -> VS<Ev>:
  vs.put(Ev, vs, u0, rows.forget(Ev, vs.slice(Ev, vs, u0, u1), u0, i0, i1))

def rows.key0(-Ev: Data, +rs: List<&2, Row<Ev>>) -> U32:
  match rs:
    case Con{r, rest}:
      row.key(Ev, r)
    case _:
      0

def rows.key.at(-Ev: Data, +vs: VS<Ev>, +i: U32) -> U32:
  rows.key0(Ev, vs.slice(Ev, vs, i, (i + 1 : U32)))

# Whether the anchor of the last call is still its row (same key at its index, moved there by a
# reconcile when rows were inserted or removed above it).
def vs.anchored(-Ev: Data, +vs: VS<Ev>) -> Bool:
  match vs:
    case VS{g, p, +n, cs, est, ms, mc, r0, r1, cw, +ai, +ak, +aok, ad, oy}:
      aok && (ai < n : U32) && U32.is_eq(rows.key.at(Ev, vs, ai), ak)

def vs.ai(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      ai

def vs.ad(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      ad

def vs.oy(-Ev: Data, +vs: VS<Ev>) -> U32:
  match vs:
    case VS{g, p, n, cs, est, ms, mc, r0, r1, cw, ai, ak, aok, ad, oy}:
      oy

# The offset a virtual scroll shows. Stuck: at the end. Else, when its anchor row is still there, the
# anchor's top now (heights above it may have changed) plus where the viewport's top was in it, moved
# by what the person scrolled since (the stage asks the last offset used plus its dy): so a row in
# view stays where it was on the screen whatever gets measured above it, and a scroll of dy moves the
# rows by exactly dy. Without an anchor, the offset asked. Clamped (signed) to 0..content - viewport.
def vs.offset(-Ev: Data, +vs: VS<Ev>, +stuck: Bool, +asked: U32, +gap: U32, +t: U32, +vh: U32) -> U32:
  +mx = sub0(t, vh)
  pick(U32, stuck, mx, sclamp(pick(U32, vs.anchored(Ev, vs), (rows.top(Ev, vs, vs.ai(Ev, vs), gap) + vs.ad(Ev, vs) + asked - vs.oy(Ev, vs) : U32), asked), mx))

# The rows to place in a pass: those in view at the offset (with `over()` px around), or all rows in
# exact mode.
def vr.view(-Ev: Data, +vs: VS<Ev>, +l: View.Lay, +g: Geo, +stuck: Bool, +asked: U32, +exact: Bool) -> Rg:
  +gap = lay.gap(l)
  +t = vs.total(Ev, vs, gap)
  +oy = vs.offset(Ev, vs, stuck, asked, gap, t, sub0(box_h(l, t, geo.hh(g), geo.h(g)), lay.pady(l)))
  +vh = sub0(box_h(l, t, geo.hh(g), geo.h(g)), lay.pady(l))
  vs.range(Ev, vs, pick(U32, exact, 0, sub0(oy, over())), pick(U32, exact, 4294967295, (oy + vh + over() : U32)), gap)

# Where the rows in view go: their x by the scroll's align, their y one after another from y.
def rows.items(-Ev: Data, ls: List<&2, Laid<Ev>>, +cw: U32, +al: View.Align, +y: U32, +gap: U32) -> List<&2, Paint.Item>:
  match ls:
    case Nil{}:
      Nil{}
    case Con{+l, rest}:
      +x = cross(align.code(al), cw, laid.w(Ev, l))
      opt(Paint.Item, Bool.not(is_nil(Paint.Item, laid.items(Ev, l))), Paint.Offset{x, y, laid.items(Ev, l)}, rows.items(Ev, rest, cw, al, (y + laid.h(Ev, l) + gap : U32), gap))

def rows.spots(-Ev: Data, ls: List<&2, Laid<Ev>>, rs: List<&2, Row<Ev>>, +cw: U32, +al: View.Align, +y: U32, +gap: U32, +acc: List<&2, Spot<Ev>>) -> List<&2, Spot<Ev>>:
  match ls rs:
    case Con{+l, lr} Con{Row{+mid, k, v, h, w, m, e}, rr}:
      +x = cross(align.code(al), cw, laid.w(Ev, l))
      rows.spots(Ev, lr, rr, cw, al, (y + laid.h(Ev, l) + gap : U32), gap, shift(Ev, x, y, laid.spots(Ev, l), opt(Spot<Ev>, U32.is_ne(mid, 0), Box{x, y, laid.w(Ev, l), laid.h(Ev, l), mark{mid}}, acc)))
    case _ _:
      acc

def rows.ink(-Ev: Data, ls: List<&2, Laid<Ev>>, +cw: U32, +al: View.Align, +y: U32, +gap: U32) -> Rk:
  match ls:
    case Nil{}:
      Rk0{}
    case Con{+l, rest}:
      +x = cross(align.code(al), cw, laid.w(Ev, l))
      rk.union(rk.shift(laid.ink(Ev, l), x, y), rows.ink(Ev, rest, cw, al, (y + laid.h(Ev, l) + gap : U32), gap))

def rows.nodes(-Ev: Data, ls: List<&2, Laid<Ev>>, rs: List<&2, Row<Ev>>, +cw: U32, +al: View.Align, +y: U32, +gap: U32) -> List<&2, Nd<Ev>>:
  match ls rs:
    case Con{+l, lr} Con{Row{+mid, k, v, h, w, m, e}, rr}:
      +x = cross(align.code(al), cw, laid.w(Ev, l))
      +own = pick(List<&2, Nd<Ev>>, U32.is_ne(mid, 0), [Nd{0, 0, laid.w(Ev, l), laid.h(Ev, l), mark{mid}, laid.ink(Ev, l), laid.nodes(Ev, l)}], laid.nodes(Ev, l))
      nshift(Ev, x, y, own, rows.nodes(Ev, lr, rr, cw, al, (y + laid.h(Ev, l) + gap : U32), gap))
    case _ _:
      Nil{}

# The last pass: the content (rows in view at their places), the new anchor (the first row at the
# viewport's top, and how far into it the top is), the state kept (rows out of view forgotten).
def vr.done(-Ev: Data, +vs: VS<Ev>, +l: View.Lay, +g: Geo, +stuck: Bool, +asked: U32, +i0: U32, +i1: U32, +u0: U32, +u1: U32, +ls: List<&2, Laid<Ev>>) -> VD<Ev>:
  +gap = lay.gap(l)
  +cw = geo.iw(g)
  +al = lay.align(l)
  +t = vs.total(Ev, vs, gap)
  +vh = sub0(box_h(l, t, geo.hh(g), geo.h(g)), lay.pady(l))
  +oy = vs.offset(Ev, vs, stuck, asked, gap, t, vh)
  +top = rows.top(Ev, vs, i0, gap)
  +rs = vs.slice(Ev, vs, i0, i1)
  +a = rg.i0(vs.range(Ev, vs, oy, (oy + 1 : U32), gap))
  +ok = (a < vs.n(Ev, vs) : U32)
  +f0 = U32.min(u0, i0)
  +f1 = U32.max(u1, i1)
  VD{vs.mark(Ev, vs.forget(Ev, vs, f0, f1, i0, i1), i0, i1, cw, a, rows.key.at(Ev, vs, a), ok, (oy - rows.top(Ev, vs, a, gap) : U32), oy), Laid{cw, t, rows.items(Ev, ls, cw, al, top, gap), rows.spots(Ev, ls, rs, cw, al, top, gap, Nil{}), kids.pend(Ev, ls), kids.scrolls(Ev, ls), rows.ink(Ev, ls, cw, al, top, gap), rows.nodes(Ev, ls, rs, cw, al, top, gap)}, oy}

type VD<-Ev: Data> is Data:
  VD{vs: VS<Ev>, cl: Laid<Ev>, oy: U32}

def vd.vs(-Ev: Data, +r: VD<Ev>) -> VS<Ev>:
  match r:
    case VD{v, c, o}:
      v

def vd.cl(-Ev: Data, +r: VD<Ev>) -> Laid<Ev>:
  match r:
    case VD{v, c, o}:
      c

def vd.oy(-Ev: Data, +r: VD<Ev>) -> U32:
  match r:
    case VD{v, c, o}:
      o

# ---------- A virtual scroll's passes ----------

def vr.vs(-Ev: Data, +r: VR<Ev>) -> VS<Ev>:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      vs
    case VR0{}:
      VS{0, View.pen0(), 0, Nil{}, 0, 0, 0, 0, 0, 0, 0, 0, False{}, 0, 0}

def vr.pen(-Ev: Data, +r: VR<Ev>) -> View.Pen:
  vs.pen(Ev, vr.vs(Ev, r))

def vr.id(-Ev: Data, +r: VR<Ev>) -> U32:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      id
    case VR0{}:
      0

def vr.col(-Ev: Data, +r: VR<Ev>) -> U32:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      c
    case VR0{}:
      0

def vr.op(-Ev: Data, +r: VR<Ev>) -> U32:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      o
    case VR0{}:
      255

def vr.under(-Ev: Data, +r: VR<Ev>) -> U32:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      u
    case VR0{}:
      0

def vr.k(-Ev: Data, +r: VR<Ev>) -> U32:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      k
    case VR0{}:
      0

# The rows a pass places: those in view for the current heights.
def vr.range(-Ev: Data, +r: VR<Ev>, +e: Env) -> Rg:
  match r:
    case VR{tag, +id, on, off, +lk, +stick, +g, sk, c, o, u, +vs, i0, i1, u0, u1, k}:
      vr.view(Ev, vs, lay.as_col(look.lay(lk)), g, stick && scroll.stuck(env.scroll(e, id)), scroll.y(env.scroll(e, id)), env.exact(e))
    case VR0{}:
      Rg{0, 0, 0}

def vr.specs(-Ev: Data, +r: VR<Ev>, +rws: List<&2, Row<Ev>>) -> List<&2, Spec<Ev>>:
  match r:
    case VR{tag, id, on, off, +lk, stick, +g, sk, c, o, u, vs, i0, i1, u0, u1, k}:
      rows.specs(Ev, geo.iw(g), lay.align(look.lay(lk)), rws)
    case VR0{}:
      Nil{}

def vr.prep(-Ev: Data, +r: VR<Ev>, +rws: List<&2, Row<Ev>>, +sp: List<&2, Spec<Ev>>, +e: Env) -> List<&2, Spec<Ev>>:
  prep(Ev, rows.ms(Ev, vr.pen(Ev, r), rws), sp, e, vr.col(Ev, r), vr.op(Ev, r), vr.under(Ev, r))

# The state after a pass: the rows placed (heights real, entries kept), the estimate moved, the
# range placed and the span of every row placed so far, one pass less.
def vr.next(-Ev: Data, +r: VR<Ev>, +rg: Rg, +rws: List<&2, Row<Ev>>, +ls: List<&2, Laid<Ev>>, +sp: List<&2, Spec<Ev>>, +e: Env) -> VR<Ev>:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, +c, +o, +u, +vs, i0, i1, +u0, +u1, +k}:
      +a = rg.i0(rg)
      +b = rg.i1(rg)
      VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs.estimate(Ev, vs.put(Ev, vs, a, rows.done(Ev, rws, ls, sp, vs.pen(Ev, vs), e, c, o, u)), rows.firsts(Ev, rws, ls)), a, b, U32.min(u0, a), U32.max(u1, b), (k - 1 : U32)}
    case VR0{}:
      VR0{}

# Whether the rows in view now (heights as found) were all placed in the last pass.
def vr.covered(-Ev: Data, +r: VR<Ev>, +e: Env) -> Bool:
  match r:
    case VR{tag, id, on, off, lk, stick, g, sk, c, o, u, vs, +i0, +i1, u0, u1, k}:
      +rg = vr.range(Ev, r, e)
      (rg.i0(rg) >= i0 : U32) && (rg.i1(rg) <= i1 : U32)
    case VR0{}:
      True{}

# The scroll's box over its content as the last pass left it, and the state kept (one `vr.done`).
def vr.laid(-Ev: Data, +r: VR<Ev>, +ls: List<&2, Laid<Ev>>, +e: Env) -> VD<Ev>:
  match r:
    case VR{+tag, +id, +on, +off, +lk, +stick, +g, +sk, c, o, u, +vs, +i0, +i1, +u0, +u1, k}:
      +vd = vr.done(Ev, vs, lay.as_col(look.lay(lk)), g, stick && scroll.stuck(env.scroll(e, id)), scroll.y(env.scroll(e, id)), i0, i1, u0, u1, ls)
      VD{vd.vs(Ev, vd), pane.laid.at(Ev, tag, id, on, off, lk, g, vd.cl(Ev, vd), sk, e, 0, vd.oy(Ev, vd), scroll.y(env.scroll(e, id))), 0}
    case VR0{}:
      VD{vr.vs(Ev, r), laid0(Ev), 0}

# ---------- The place walk ----------

def placed.cons(-Ev: Data, +l: Laid<Ev>, +r: Placed<Ev>) -> Placed<Ev>:
  match r:
    case Placed{ls, a}:
      Placed{l <> ls, a}

def one(-Ev: Data, +s: Spec<Ev>) -> List<&2, Spec<Ev>>:
  [s]

# Each node of `ms` placed by its spec in `ss`. `d` bounds the depth as in measure (a part reused
# deeper obeys it too). `col` is the text color in force, `op` the opacity of the box the texts are
# directly in, `under` the backdrop; `acc` the cache, the parts placed, the scrolls, the field shift.
def place(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +d: Nat, +ms: List<&2, M<Ev>>, +ss: List<&2, Spec<Ev>>, +st: St, +e: Env, +col: U32, +op: U32, +under: U32, +acc: Acc<Ev>) -> Placed<Ev>:
  match d ms ss:
    case 0n _ _:
      Placed{Nil{}, acc}
    case 1n+f Con{m, rest} Con{Skip{}, sr}:
      placed.cons(Ev, laid0(Ev), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc))
    case 1n+f Con{m, rest} Con{Reuse{l}, sr}:
      placed.cons(Ev, l, place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc))
    case 1n+f Con{Mt{me, p}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +lg = text.laid(Ev, env.fonts(e), acc.gc(Ev, acc), me, p, w, ex, hh, h, col, op, env.trace(e), env.scale(e))
      placed.cons(Ev, lg.laid(Ev, lg), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc.with_gc(Ev, acc, lg.gc(Ev, lg))))
    case 1n+f Con{Ml{z, at, kid}, rest} Con{s, sr}:
      placed.cons(Ev, pend.laid(Ev, z, at, kid, col, under), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc))
    case 1n+f Con{Mm{id, kid, lo, hi}, rest} Con{s, sr}:
      +r = place(~St, ~Ev, ~part, f, kid, prep(Ev, kid, one(Ev, s), e, col, op, under), st, e, col, op, under, acc)
      placed.cons(Ev, mark.laid(Ev, id, first(Ev, placed.laids(Ev, r))), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, placed.acc(Ev, r)))
    case 1n+f Con{Mp{key, ver, p, mid, old, kid, lo, hi, True{}}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +r = place(~St, ~Ev, ~part, f, kid, prep(Ev, kid, one(Ev, Spec{w, ex, hh, h}), e, col, op, under), st, e, col, op, under, acc)
      +lk = first(Ev, placed.laids(Ev, r))
      +a2 = acc.add(Ev, placed.acc(Ev, r), key, mk.entry(Ev, ver, p, mid, kid, lo, hi, w, ex, hh, h, e, col, op, under, lk))
      placed.cons(Ev, lk, place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, a2))
    case 1n+f Con{Mp{key, ver, p, mid, old, kid, lo, hi, False{}}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +r = place(~St, ~Ev, ~part, f, kid, prep(Ev, kid, one(Ev, Spec{w, ex, hh, h}), e, col, op, under), st, e, col, op, under, acc)
      placed.cons(Ev, first(Ev, placed.laids(Ev, r)), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc.miss(Ev, placed.acc(Ev, r), key)))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, kids{ks}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +l = look.lay(lk)
      +g = geo(l, hi, w, ex, hh, h)
      +sk = skin.now(lk, e, id, off)
      +c2 = col.now(lk, e, id, off, col)
      +o2 = skin.op(sk)
      +u2 = skin.under(sk, under)
      +ki = infos(Ev, ks)
      +ids = plan.ids(l, ki, geo.iw(g))
      +ws = plan.ws(l, ki, ids, geo.iw(g))
      +s1 = plan1(Ev, l, g, ki, ws)
      +r1 = place(~St, ~Ev, ~part, f, ks, prep(Ev, ks, s1, e, c2, o2, u2), st, e, c2, o2, u2, acc)
      +s2 = plan2(Ev, l, g, ki, ids, ws, laids.hs(Ev, placed.laids(Ev, r1)))
      +r2 = place(~St, ~Ev, ~part, f, ks, prep(Ev, ks, s2, e, c2, o2, u2), st, e, c2, o2, u2, placed.acc(Ev, r1))
      +ls = laids.merge(Ev, placed.laids(Ev, r1), placed.laids(Ev, r2), s2)
      +ps = plan3(l, g, ki, ids, laids.ws(Ev, ls), laids.hs(Ev, ls))
      placed.cons(Ev, el.laid(Ev, tag, id, on, off, lk, sk, g, ps, ls, env.trace(e)), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, placed.acc(Ev, r2)))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, pane{ax, stick, ks}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +l = lay.as_col(look.lay(lk))
      +g0 = geo(l, hi, w, ex, hh, h)
      +sk = skin.now(lk, e, id, off)
      +c2 = col.now(lk, e, id, off, col)
      +o2 = skin.op(sk)
      +u2 = skin.under(sk, under)
      +ki = infos(Ev, ks)
      +cw = pane.cw(ax, geo.iw(g0), ki)
      +g = {Geo{geo.w(g0), cw, False{}, 0, False{}, 0} : Geo}
      +r1 = place(~St, ~Ev, ~part, f, ks, prep(Ev, ks, plan1(Ev, l, g, ki, zeros(ki)), e, c2, o2, u2), st, e, c2, o2, u2, acc)
      +ls = placed.laids(Ev, r1)
      +cl = content.of(Ev, ls, plan3(l, g, ki, zeros(ki), laids.ws(Ev, ls), laids.hs(Ev, ls)), cw)
      placed.cons(Ev, pane.laid(Ev, tag, id, on, off, lk, axis.v(ax), axis.h(ax), stick, g0, cl, sk, e), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, placed.acc(Ev, r1)))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, vpane{stick, vs0}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +g0 = geo(lay.as_col(look.lay(lk)), hi, w, ex, hh, h)
      +sk = skin.now(lk, e, id, off)
      +va = vs.cur(Ev, IMap.find.go(VS<Ev>, IMap.path(id), acc.panes(Ev, acc)), vs0)
      +vr = {VR{tag, id, on, off, lk, stick, g0, sk, col.now(lk, e, id, off, col), skin.op(sk), skin.under(sk, under), va, 0, 0, vs.r0(Ev, va), vs.r1(Ev, va), passes()} : VR<Ev>}
      +r = place(~St, ~Ev, ~part, f, [Mv{vr, Nil{}, True{}}], one(Ev, Spec{w, ex, hh, h}), st, e, col, op, under, acc)
      placed.cons(Ev, first(Ev, placed.laids(Ev, r)), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, placed.acc(Ev, r)))
    case 1n+f Con{Mv{+vr, ls0, True{}}, rest} Con{s, sr}:
      +rg = vr.range(Ev, vr, e)
      +rws = rows.measure(~St, ~Ev, ~part, f, vs.slice(Ev, vr.vs(Ev, vr), rg.i0(rg), rg.i1(rg)), st, vr.pen(Ev, vr), acc.cache(Ev, acc), env.fonts(e))
      +sp = vr.specs(Ev, vr, rws)
      +pr = place(~St, ~Ev, ~part, f, rows.ms(Ev, vr.pen(Ev, vr), rws), vr.prep(Ev, vr, rws, sp, e), st, e, vr.col(Ev, vr), vr.op(Ev, vr), vr.under(Ev, vr), acc)
      +vr2 = vr.next(Ev, vr, rg, rws, placed.laids(Ev, pr), sp, e)
      +covered = vr.covered(Ev, vr2, e)
      +r2 = place(~St, ~Ev, ~part, f, [Mv{vr2, placed.laids(Ev, pr), Bool.not(covered) && (vr.k(Ev, vr2) > 0 : U32)}], [s], st, e, col, op, under, acc.again(Ev, placed.acc(Ev, pr), Bool.not(covered) && U32.is_eq(vr.k(Ev, vr2), 0)))
      placed.cons(Ev, first(Ev, placed.laids(Ev, r2)), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, placed.acc(Ev, r2)))
    case 1n+f Con{Mv{+vr, ls, False{}}, rest} Con{s, sr}:
      +vd = vr.laid(Ev, vr, ls, e)
      placed.cons(Ev, vd.cl(Ev, vd), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc.vs(Ev, acc, vr.id(Ev, vr), vd.vs(Ev, vd))))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, para{me, sp}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +sk = skin.now(lk, e, id, off)
      +lf = flow.laid(Ev, env.fonts(e), acc.gc(Ev, acc), tag, id, on, off, lk, p, me, sp, geo(look.lay(lk), hi, w, ex, hh, h), sk, col.now(lk, e, id, off, col), env.trace(e), env.scale(e))
      placed.cons(Ev, lg.laid(Ev, lf), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc.with_gc(Ev, acc, lg.gc(Ev, lf))))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, glyph{name}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +li = icon.laid(Ev, id, on, off, lk, name, geo(look.lay(lk), hi, w, ex, hh, h), skin.now(lk, e, id, off), col.now(lk, e, id, off, col), op, env.trace(e))
      placed.cons(Ev, li, place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc))
    case 1n+f Con{Mb{tag, id, on, off, lk, p, input{vm, hm, empty, lines}, lo, hi}, rest} Con{Spec{w, ex, hh, h}, sr}:
      +l = look.lay(lk)
      +g = geo(l, hi, w, ex, hh, h)
      +lh = pen.line(p)
      +pa = field.para(vm, hm, empty, geo.iw(g), lh)
      +fo = is_id(env.focus(e), id)
      +many = (lines > 1 : U32)
      +ci = field.ci(empty, e)
      +sx = field.sx(pa, ci, env.back(e), fo && Bool.not(many), geo.iw(g), env.shift_x(e))
      +sy = field.sy(pa, ci, env.back(e), fo && many, sub0(field.bh(l, pa, lines, lh, g), lay.pady(l)), lh, env.shift_y(e))
      +lf = field.laid(Ev, env.fonts(e), acc.gc(Ev, acc), tag, id, on, off, lk, p, pa, empty, lines, g, skin.now(lk, e, id, off), col.now(lk, e, id, off, col), e, sx, sy, env.trace(e))
      placed.cons(Ev, lg.laid(Ev, lf), place(~St, ~Ev, ~part, 1n+f, rest, sr, st, e, col, op, under, acc.shift(Ev, acc.with_gc(Ev, acc, lg.gc(Ev, lf)), fo, sx, sy)))
    case _ _ _:
      Placed{Nil{}, acc}

# ---------- Reading spots back ----------

def slt(+a: U32, +b: U32) -> Bool:
  Paint.lt_signed(a, b)

def smax(+a: U32, +b: U32) -> U32:
  pick(U32, slt(a, b), b, a)

def smin(+a: U32, +b: U32) -> U32:
  pick(U32, slt(a, b), a, b)

def is_anchor(-Ev: Data, +w: What<Ev>, +id: U32) -> Bool:
  match w:
    case mark{i}:
      U32.is_eq(i, id)
    case field{i, on, t, x, y}:
      U32.is_eq(i, id)
    case scroll{i, cw, ch, ox, oy}:
      U32.is_eq(i, id)
    case _:
      False{}

# Whether the box (x0, y0)-(x1, y1) shows inside the region (c0, d0)-(c1, d1), all signed.
def meets(+x0: U32, +y0: U32, +x1: U32, +y1: U32, +c0: U32, +d0: U32, +c1: U32, +d1: U32) -> Bool:
  slt(smax(x0, c0), smin(x1, c1)) && slt(smax(y0, d0), smin(y1, d1))

def find.go(-Ev: Data, ss: List<&2, Spot<Ev>>, +id: U32, +dx: U32, +dy: U32, +c0: U32, +d0: U32, +c1: U32, +d1: U32) -> Maybe<&2, Abs<Ev>>:
  match ss:
    case Nil{}:
      None{}
    case Con{Box{+x, +y, +w, +h, +what}, rest}:
      +ax = (dx + x : U32)
      +ay = (dy + y : U32)
      Maybe.or(&2, Abs<Ev>, pick(Maybe<&2, Abs<Ev>>, is_anchor(Ev, what, id) && meets(ax, ay, (ax + w : U32), (ay + h : U32), c0, d0, c1, d1), Some{Abs{ax, ay, w, h, what}}, None{}), find.go(Ev, rest, id, dx, dy, c0, d0, c1, d1))
    case Con{Shift{+sx, +sy, inner}, rest}:
      Maybe.or(&2, Abs<Ev>, find.go(Ev, inner, id, (dx + sx : U32), (dy + sy : U32), c0, d0, c1, d1), find.go(Ev, rest, id, dx, dy, c0, d0, c1, d1))
    case Con{Cut{+x, +y, +w, +h, inner}, rest}:
      Maybe.or(&2, Abs<Ev>, find.go(Ev, inner, id, dx, dy, smax(c0, (dx + x : U32)), smax(d0, (dy + y : U32)), smin(c1, (dx + x + w : U32)), smin(d1, (dy + y + h : U32))), find.go(Ev, rest, id, dx, dy, c0, d0, c1, d1))

# The box of the mark, field or scroll with this id, in the coordinates of `l` (the window's, for the
# screen `layout` gives), scroll offsets included; None when there is none or it does not show (all
# of it outside a clip or a scroll's viewport around it, or a virtual scroll's row out of view).
def find(-Ev: Data, +l: Laid<Ev>, +id: U32) -> Maybe<&2, Abs<Ev>>:
  find.go(Ev, laid.spots(Ev, l), id, 0, 0, 2147483648, 2147483648, 2147483647, 2147483647)

def inside(+px: U32, +py: U32, +x0: U32, +y0: U32, +x1: U32, +y1: U32) -> Bool:
  Bool.not(slt(px, x0)) && slt(px, x1) && Bool.not(slt(py, y0)) && slt(py, y1)

def pt.go(-Ev: Data, ss: List<&2, Spot<Ev>>, +px: U32, +py: U32, +dx: U32, +dy: U32, +cx0: U32, +cy0: U32, +cx1: U32, +cy1: U32) -> List<&2, Abs<Ev>>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{Box{+x, +y, +w, +h, +what}, rest}:
      +ax = (dx + x : U32)
      +ay = (dy + y : U32)
      opt(Abs<Ev>, inside(px, py, cx0, cy0, cx1, cy1) && inside(px, py, ax, ay, (ax + w : U32), (ay + h : U32)), Abs{ax, ay, w, h, what}, pt.go(Ev, rest, px, py, dx, dy, cx0, cy0, cx1, cy1))
    case Con{Shift{+sx, +sy, inner}, rest}:
      cat(Abs<Ev>, pt.go(Ev, inner, px, py, (dx + sx : U32), (dy + sy : U32), cx0, cy0, cx1, cy1), pt.go(Ev, rest, px, py, dx, dy, cx0, cy0, cx1, cy1))
    case Con{Cut{+x, +y, +w, +h, inner}, rest}:
      cat(Abs<Ev>, pt.go(Ev, inner, px, py, dx, dy, smax(cx0, (dx + x : U32)), smax(cy0, (dy + y : U32)), smin(cx1, (dx + x + w : U32)), smin(cy1, (dy + y + h : U32))), pt.go(Ev, rest, px, py, dx, dy, cx0, cy0, cx1, cy1))

# Every spot under the point (x, y) where it shows (inside every clip around it), front to back, with
# its absolute box: the stage takes the first hit for a click or a hover, the first field for focus,
# the first scroll for the wheel. Disabled nodes have no spot.
# A layer's box covers: the list stops at the first `cover` under the point (the cover itself is not
# listed), so nothing behind a layer's box is listed.
def upto.cover(-Ev: Data, xs: List<&2, Abs<Ev>>) -> List<&2, Abs<Ev>>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{Abs{x, y, w, h, cover{}}, rest}:
      Nil{}
    case Con{a, rest}:
      a <> upto.cover(Ev, rest)

def at_point(-Ev: Data, +l: Laid<Ev>, +x: U32, +y: U32) -> List<&2, Abs<Ev>>:
  upto.cover(Ev, pt.go(Ev, laid.spots(Ev, l), x, y, 0, 0, 2147483648, 2147483648, 2147483647, 2147483647))

def ev.focusable(-Ev: Data, es: List<&2, Web.DomEvent<Ev>>) -> Bool:
  match es:
    case Nil{}:
      False{}
    case Con{Web.click{m}, rest}:
      True{}
    case Con{Web.key_down{m}, rest}:
      True{}
    case Con{x, rest}:
      ev.focusable(Ev, rest)

def what.focus(-Ev: Data, +w: What<Ev>, +acc: List<&2, U32>) -> List<&2, U32>:
  match w:
    case hit{+id, on}:
      opt(U32, U32.is_ne(id, 0) && ev.focusable(Ev, on), id, acc)
    case field{+id, on, t, x, y}:
      id <> acc
    case _:
      acc

# The focusable ids of spots in document order (spots are front to back; reading them pushing gives
# back to front, the order the tree is written in): fields, and nodes with an id and a click or a
# key event. Disabled nodes have no spot, and a virtual scroll's rows out of view have none.
def focus.go(-Ev: Data, ss: List<&2, Spot<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match ss:
    case Nil{}:
      acc
    case Con{Box{x, y, w, h, +what}, rest}:
      focus.go(Ev, rest, what.focus(Ev, what, acc))
    case Con{Shift{x, y, inner}, rest}:
      focus.go(Ev, rest, focus.go(Ev, inner, acc))
    case Con{Cut{x, y, w, h, inner}, rest}:
      focus.go(Ev, rest, focus.go(Ev, inner, acc))

def focus.of(-Ev: Data, +l: Laid<Ev>) -> List<&2, U32>:
  focus.go(Ev, laid.spots(Ev, l), Nil{})

# ---------- Layers ----------

def edge.on(+e: View.Edge) -> Bool:
  match e:
    case View.inset{px}:
      True{}
    case View.free{}:
      False{}

def edge.px(+e: View.Edge) -> U32:
  match e:
    case View.inset{px}:
      px
    case View.free{}:
      0

# Where an axis puts a box of size s between two edges of a room: against the first, the second, or
# centered.
def edge.place(+a: View.Edge, +b: View.Edge, +room: U32, +s: U32) -> U32:
  pick(U32, edge.on(a), edge.px(a), pick(U32, edge.on(b), (room - edge.px(b) - s : U32), half((room - s : U32))))

def abs.rect(-Ev: Data, +a: Abs<Ev>) -> Rect:
  match a:
    case Abs{x, y, w, h, what}:
      Rect{x, y, w, h}

def abs.rectm(-Ev: Data, +m: Maybe<&2, Abs<Ev>>) -> Maybe<&2, Rect>:
  match m:
    case None{}:
      None{}
    case Some{a}:
      Some{abs.rect(Ev, a)}

# The box a layer is anchored to: the window, or the box of its id where it shows (none: the layer
# is not drawn).
def anchor.rect(-Ev: Data, +at: View.Anchor, +e: Env, +base: Laid<Ev>) -> Maybe<&2, Rect>:
  match at:
    case View.window{t, r, b, l}:
      Some{Rect{0, 0, env.win_w(e), env.win_h(e)}}
    case View.below{id, al, gap}:
      abs.rectm(Ev, find(Ev, base, id))
    case View.above{id, al, gap}:
      abs.rectm(Ev, find(Ev, base, id))

def layer.spec(-Ev: Data, +at: View.Anchor, +r: Rect, +e: Env) -> Spec<Ev>:
  match at r:
    case View.window{t, rt, b, l} Rect{x, y, w, h}:
      +sx = edge.on(l) && edge.on(rt)
      +sy = edge.on(t) && edge.on(b)
      Spec{pick(U32, sx, (env.win_w(e) - edge.px(l) - edge.px(rt) : U32), env.win_w(e)), sx, sy, (env.win_h(e) - edge.px(t) - edge.px(b) : U32)}
    case View.below{id, al, gap} Rect{x, y, w, h}:
      +st = U32.is_eq(align.code(al), 3)
      Spec{pick(U32, st, w, env.win_w(e)), st, False{}, 0}
    case View.above{id, al, gap} Rect{x, y, w, h}:
      +st = U32.is_eq(align.code(al), 3)
      Spec{pick(U32, st, w, env.win_w(e)), st, False{}, 0}

# The margin a menu keeps from the window's sides (ui.js's ddPlace uses T.space_1).
def menu.margin() -> U32:
  T.space_1()

# A layer anchored to a box, as ui.js's ddPlace places a menu: x by its align, then kept inside the
# window's width with the margin (min(max(margin, x), win_w - w - margin), signed); y below the box
# `gap` away, unless it does not fit there and there is more room above (MENU.bend's `opens_up`, here
# in whole pixels), then above it. An `above` layer stays above (ui.js never flips a menu--up).
def menu.x(+al: View.Align, +rx: U32, +rw: U32, +w: U32, +ww: U32) -> U32:
  smin(smax(menu.margin(), (rx + pick(U32, U32.is_eq(align.code(al), 3), 0, cross(align.code(al), rw, w)) : U32)), (ww - w - menu.margin() : U32))

def opens_up(+below: U32, +above: U32, +h: U32) -> Bool:
  slt(below, h) && slt(below, above)

def layer.xy(+at: View.Anchor, +r: Rect, +w: U32, +h: U32, +e: Env) -> U32 & U32:
  match at r:
    case View.window{t, rt, b, l} Rect{rx, ry, rw, rh}:
      (edge.place(l, rt, env.win_w(e), w), edge.place(t, b, env.win_h(e), h))
    case View.below{id, +al, +gap} Rect{+rx, +ry, +rw, +rh}:
      +down = (ry + rh + gap : U32)
      +up = (ry - gap - h : U32)
      (menu.x(al, rx, rw, w, env.win_w(e)), pick(U32, opens_up((env.win_h(e) - down : U32), (ry - gap : U32), h), up, down))
    case View.above{id, +al, +gap} Rect{+rx, +ry, +rw, +rh}:
      +down = (ry + rh + gap : U32)
      +up = (ry - gap - h : U32)
      (menu.x(al, rx, rw, w, env.win_w(e)), up)

def add.at(-Ev: Data, +base: Laid<Ev>, +x: U32, +y: U32, +l: Laid<Ev>) -> Laid<Ev>:
  match base:
    case Laid{w, h, items, spots, pend, so, ik, nd}:
      Laid{w, h, cat(Paint.Item, items, opt(Paint.Item, Bool.not(is_nil(Paint.Item, laid.items(Ev, l))), Paint.Offset{x, y, laid.items(Ev, l)}, Nil{})), shift(Ev, x, y, laid.spots(Ev, l), spots), pend, cat(ScrollOut, so, laid.scrolls(Ev, l)), rk.union(ik, rk.shift(laid.ink(Ev, l), x, y)), cat(Nd<Ev>, nd, nshift(Ev, x, y, laid.nodes(Ev, l), Nil{}))}

# A layer's root box covers what is behind it: after its own spots, a `cover` box as big as it.
def laid.covered(-Ev: Data, +l: Laid<Ev>) -> Laid<Ev>:
  match l:
    case Laid{+w, +h, i, ss, p, so, ik, nd}:
      Laid{w, h, i, cat(Spot<Ev>, ss, [Box{0, 0, w, h, cover{}}]), p, so, ik, nd}

def add.layer(-Ev: Data, +base: Laid<Ev>, xy: U32 & U32, +l: Laid<Ev>) -> Laid<Ev>:
  match xy:
    case (+x, +y):
      add.at(Ev, base, x, y, laid.covered(Ev, l))

type Step<-Ev: Data> is Data:
  Step{laid: Laid<Ev>, acc: Acc<Ev>, more: List<&2, Pend<Ev>>, fo: List<&2, U32>}

def layer.one(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +r: Maybe<&2, Rect>, +p: Pend<Ev>, +st: St, +e: Env, +base: Laid<Ev>, +acc: Acc<Ev>) -> Step<Ev>:
  match r p:
    case None{} _:
      Step{base, acc, Nil{}, Nil{}}
    case Some{+rc} Pend{z, +at, +kid, +col, +under, pn}:
      +res = place(~St, ~Ev, ~part, depth(), kid, prep(Ev, kid, one(Ev, layer.spec(Ev, at, rc, e)), e, col, 255, under), st, e, col, 255, under, acc)
      +l = first(Ev, placed.laids(Ev, res))
      Step{add.layer(Ev, base, layer.xy(at, rc, laid.w(Ev, l), laid.h(Ev, l), e), l), placed.acc(Ev, res), laid.pend(Ev, l), focus.of(Ev, l)}

def pend.z(-Ev: Data, +p: Pend<Ev>) -> U32:
  match p:
    case Pend{z, at, kid, col, under, pn}:
      z

def pend.at(-Ev: Data, +p: Pend<Ev>) -> View.Anchor:
  match p:
    case Pend{z, at, kid, col, under, pn}:
      at

# Layers in z order, stably (equal z keep tree order): a merge sort, and merging a new batch in.
def pend.merge(-Ev: Data, n: Nat, +a: List<&2, Pend<Ev>>, +b: List<&2, Pend<Ev>>) -> List<&2, Pend<Ev>>:
  match n a b:
    case 0n _ _:
      cat(Pend<Ev>, a, b)
    case _ Nil{} _:
      b
    case _ _ Nil{}:
      a
    case 1n+m Con{+x, xs} Con{+y, ys}:
      +left = (pend.z(Ev, x) <= pend.z(Ev, y) : U32)
      pick(Pend<Ev>, left, x, y) <> pend.merge(Ev, m, pick(List<&2, Pend<Ev>>, left, xs, a), pick(List<&2, Pend<Ev>>, left, b, ys))

def pend.len(-Ev: Data, ps: List<&2, Pend<Ev>>) -> U32:
  match ps:
    case Nil{}:
      0
    case Con{p, rest}:
      (1 + pend.len(Ev, rest) : U32)

def pend.sort(-Ev: Data, +d: Nat, +ps: List<&2, Pend<Ev>>, small: Bool) -> List<&2, Pend<Ev>>:
  match d small:
    case _ True{}:
      ps
    case 0n _:
      ps
    case 1n+e False{}:
      +n = pend.len(Ev, ps)
      +k = (n / 2 : U32)
      pend.merge(Ev, U32.to_nat(n), pend.sort(Ev, e, List.take(&2, Pend<Ev>, ps, U32.to_nat(k)), (k < 2 : U32)), pend.sort(Ev, e, List.drop(&2, Pend<Ev>, ps, U32.to_nat(k)), (n - k < 2 : U32)))

def pend.in(-Ev: Data, +batch: List<&2, Pend<Ev>>, +q: List<&2, Pend<Ev>>) -> List<&2, Pend<Ev>>:
  pend.merge(Ev, U32.to_nat((pend.len(Ev, batch) + pend.len(Ev, q) : U32)), pend.sort(Ev, 20n, batch, (pend.len(Ev, batch) < 2 : U32)), q)

def step.laid(-Ev: Data, +s: Step<Ev>) -> Laid<Ev>:
  match s:
    case Step{l, a, m, f}:
      l

def step.acc(-Ev: Data, +s: Step<Ev>) -> Acc<Ev>:
  match s:
    case Step{l, a, m, f}:
      a

def step.more(-Ev: Data, +s: Step<Ev>) -> List<&2, Pend<Ev>>:
  match s:
    case Step{l, a, m, f}:
      m

def step.fo(-Ev: Data, +s: Step<Ev>) -> List<&2, U32>:
  match s:
    case Step{l, a, m, f}:
      f

def out.of(-Ev: Data, +l: Laid<Ev>, +a: Acc<Ev>, +fo: List<&2, U32>) -> Out<Ev>:
  match a:
    case Acc{c, n, pk, ag, sx, sy}:
      Out{l, c, n, pk, laid.scrolls(Ev, l), sx, sy, fo, ag}


def acc.with(-Ev: Data, +a: Acc<Ev>, +c: Cache<Ev>) -> Acc<Ev>:
  match a:
    case Acc{c0, n, pk, ag, sx, sy}:
      Acc{c, n, pk, ag, sx, sy}

def layers.cap() -> Nat:
  256n

# The layers in z order, each placed over what is there so far (a layer inside a layer joins the
# queue). At most `layers.cap()` layers are drawn. The focus order puts the front layer's ids first.
def layers.go(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, n: Nat, +q: List<&2, Pend<Ev>>, +st: St, +e: Env, +base: Laid<Ev>, +acc: Acc<Ev>, +fo: List<&2, U32>) -> Out<Ev>:
  match n q:
    case 0n _:
      out.of(Ev, base, acc, fo)
    case _ Nil{}:
      out.of(Ev, base, acc, fo)
    case 1n+m Con{+p, rest}:
      +s = layer.one(~St, ~Ev, ~part, anchor.rect(Ev, pend.at(Ev, p), e, base), p, st, e, base, acc)
      layers.go(~St, ~Ev, ~part, m, pend.in(Ev, step.more(Ev, s), rest), st, e, step.laid(Ev, s), step.acc(Ev, s), cat(U32, step.fo(Ev, s), fo))

def laid.nopend(-Ev: Data, +l: Laid<Ev>) -> Laid<Ev>:
  match l:
    case Laid{w, h, i, s, p, so, ik, nd}:
      Laid{w, h, i, s, Nil{}, so, ik, nd}

# ---------- The cache ----------

# An empty cache (nothing measured or placed is kept).
def cache0(-Ev: Data) -> Cache<Ev>:
  Cache{0, IMap.new(&2, Entry<Ev>), IMap.new(&2, VS<Ev>), Face.cache0()}

def keep.one(-V: Data, +m: Maybe<&2, V>, +k: U32, acc: IMap.IMap<&2, V>) -> IMap.IMap<&2, V>:
  match m:
    case None{}:
      acc
    case Some{v}:
      IMap.set(&2, V, acc, k, v)

def keep.go(-V: Data, ks: List<&2, U32>, +old: IMap.IMap<&2, V>, acc: IMap.IMap<&2, V>) -> IMap.IMap<&2, V>:
  match ks:
    case Nil{}:
      acc
    case Con{+k, rest}:
      keep.go(V, rest, old, keep.one(V, IMap.find.go(V, IMap.path(k), old), k, acc))

# The cache with only these parts (by key) and virtual scrolls (by id).
def cache.keep(-Ev: Data, +c: Cache<Ev>, +parts: List<&2, U32>, +panes: List<&2, U32>) -> Cache<Ev>:
  match c:
    case Cache{g, pa, pn, gl}:
      Cache{g, keep.go(Entry<Ev>, parts, pa, IMap.new(&2, Entry<Ev>)), keep.go(VS<Ev>, panes, pn, IMap.new(&2, VS<Ev>)), gl}

# The part keys and virtual scroll ids of a measured tree.
def m.pkeys(-Ev: Data, ms: List<&2, M<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match ms:
    case Nil{}:
      acc
    case Con{Mb{t, id, o, f, lk, p, kids{ks}, lo, hi}, rest}:
      m.pkeys(Ev, rest, m.pkeys(Ev, ks, acc))
    case Con{Mb{t, id, o, f, lk, p, pane{ax, sk, ks}, lo, hi}, rest}:
      m.pkeys(Ev, rest, m.pkeys(Ev, ks, acc))
    case Con{Ml{z, at, kid}, rest}:
      m.pkeys(Ev, rest, m.pkeys(Ev, kid, acc))
    case Con{Mp{+k, v, p, mid, o, kid, lo, hi, kp}, rest}:
      m.pkeys(Ev, rest, m.pkeys(Ev, kid, k <> acc))
    case Con{Mm{id, kid, lo, hi}, rest}:
      m.pkeys(Ev, rest, m.pkeys(Ev, kid, acc))
    case Con{m, rest}:
      m.pkeys(Ev, rest, acc)

def m.vkeys(-Ev: Data, ms: List<&2, M<Ev>>, acc: List<&2, U32>) -> List<&2, U32>:
  match ms:
    case Nil{}:
      acc
    case Con{Mb{t, id, o, f, lk, p, kids{ks}, lo, hi}, rest}:
      m.vkeys(Ev, rest, m.vkeys(Ev, ks, acc))
    case Con{Mb{t, id, o, f, lk, p, pane{ax, sk, ks}, lo, hi}, rest}:
      m.vkeys(Ev, rest, m.vkeys(Ev, ks, acc))
    case Con{Mb{t, +id, o, f, lk, p, vpane{sk, vs}, lo, hi}, rest}:
      m.vkeys(Ev, rest, id <> acc)
    case Con{Ml{z, at, kid}, rest}:
      m.vkeys(Ev, rest, m.vkeys(Ev, kid, acc))
    case Con{Mp{k, v, p, mid, o, kid, lo, hi, kp}, rest}:
      m.vkeys(Ev, rest, m.vkeys(Ev, kid, acc))
    case Con{Mm{id, kid, lo, hi}, rest}:
      m.vkeys(Ev, rest, m.vkeys(Ev, kid, acc))
    case Con{m, rest}:
      m.vkeys(Ev, rest, acc)

def sweep.every() -> U32:
  64

# Every `sweep.every()` calls the cache keeps only the parts and virtual scrolls of this call's tree
# (a part nested in a virtual scroll's row is dropped then, and measured again when its row shows).
def sweep(-Ev: Data, +go: Bool, +ms: List<&2, M<Ev>>, +c: Cache<Ev>) -> Cache<Ev>:
  match go:
    case False{}:
      c
    case True{}:
      cache.keep(Ev, c, m.pkeys(Ev, ms, Nil{}), m.vkeys(Ev, ms, Nil{}))

def cache.tick(-Ev: Data, +c: Cache<Ev>) -> Cache<Ev>:
  match c:
    case Cache{g, pa, pn, gl}:
      Cache{(g + 1 : U32), pa, pn, gl}

def out.laid(-Ev: Data, +o: Out<Ev>) -> Laid<Ev>:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      l

def out.cache(-Ev: Data, +o: Out<Ev>) -> Cache<Ev>:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      c

def out.misses(-Ev: Data, +o: Out<Ev>) -> U32:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      n

def out.placed(-Ev: Data, +o: Out<Ev>) -> List<&2, U32>:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      pk

def out.scrolls(-Ev: Data, +o: Out<Ev>) -> List<&2, ScrollOut>:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      sc

def out.shift_x(-Ev: Data, +o: Out<Ev>) -> U32:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      sx

def out.shift_y(-Ev: Data, +o: Out<Ev>) -> U32:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      sy

def out.focus(-Ev: Data, +o: Out<Ev>) -> List<&2, U32>:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      fo

def out.again(-Ev: Data, +o: Out<Ev>) -> Bool:
  match o:
    case Out{l, c, n, pk, sc, sx, sy, fo, ag}:
      ag

# ---------- The entry point ----------

# The screen: `root` given the window's width (env.win_w; its height is its own: a screen that fills
# the window says height fix{window height}), in the pen `p`, at the moment `e`, with the cache of the
# call before. The backdrop at the root is env.colors.bg.
# ---------- Layers with their place in the view tree ----------
#
# Each layer waiting to be placed gets a number in tree order (`Pend.n`): the root's layers 0..n-1, a
# placed layer's own layers the next numbers. The hole a layer leaves where it is written (NHole) is
# found again by that number, so a node in a layer has as ancestors the nodes the layer is written in.

def pends.num(-Ev: Data, ps: List<&2, Pend<Ev>>, +k: U32) -> List<&2, Pend<Ev>>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{Pend{z, at, kid, col, under, n}, rest}:
      Pend{z, at, kid, col, under, k} <> pends.num(Ev, rest, (k + 1 : U32))

def pend.n(-Ev: Data, +p: Pend<Ev>) -> U32:
  match p:
    case Pend{z, at, kid, col, under, n}:
      n

# A layer added over the base, as `add.layer`, with its nodes kept as an NLay (its number, and the
# number its own first layer gets).
def add.lay(-Ev: Data, xy: U32 & U32, +base: Laid<Ev>, +l: Laid<Ev>, +k: U32, +nb: U32) -> Laid<Ev>:
  match xy base:
    case (+x, +y) Laid{w, h, items, spots, pend, so, ik, nd}:
      +lc = laid.covered(Ev, l)
      Laid{w, h, cat(Paint.Item, items, opt(Paint.Item, Bool.not(is_nil(Paint.Item, laid.items(Ev, lc))), Paint.Offset{x, y, laid.items(Ev, lc)}, Nil{})), shift(Ev, x, y, laid.spots(Ev, lc), spots), pend, cat(ScrollOut, so, laid.scrolls(Ev, lc)), rk.union(ik, rk.shift(laid.ink(Ev, lc), x, y)), cat(Nd<Ev>, nd, [NLay{k, nb, nshift(Ev, x, y, laid.nodes(Ev, lc), Nil{})}])}

def layer.one.n(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +r: Maybe<&2, Rect>, +p: Pend<Ev>, +st: St, +e: Env, +base: Laid<Ev>, +acc: Acc<Ev>, +nb: U32) -> Step<Ev>:
  match r p:
    case None{} _:
      Step{base, acc, Nil{}, Nil{}}
    case Some{+rc} Pend{z, +at, +kid, +col, +under, +pn}:
      +res = place(~St, ~Ev, ~part, depth(), kid, prep(Ev, kid, one(Ev, layer.spec(Ev, at, rc, e)), e, col, 255, under), st, e, col, 255, under, acc)
      +l = first(Ev, placed.laids(Ev, res))
      Step{add.lay(Ev, layer.xy(at, rc, laid.w(Ev, l), laid.h(Ev, l), e), base, l, pn, nb), placed.acc(Ev, res), pends.num(Ev, laid.pend(Ev, l), nb), focus.of(Ev, l)}

# `layers.go` with the numbering: `next` is the number the next layer found gets.
def layers.n(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, n: Nat, +q: List<&2, Pend<Ev>>, +next: U32, +st: St, +e: Env, +base: Laid<Ev>, +acc: Acc<Ev>, +fo: List<&2, U32>) -> Out<Ev>:
  match n q:
    case 0n _:
      out.of(Ev, base, acc, fo)
    case _ Nil{}:
      out.of(Ev, base, acc, fo)
    case 1n+m Con{+p, rest}:
      +s = layer.one.n(~St, ~Ev, ~part, anchor.rect(Ev, pend.at(Ev, p), e, base), p, st, e, base, acc, next)
      +more = step.more(Ev, s)
      layers.n(~St, ~Ev, ~part, m, pend.in(Ev, more, rest), (next + pend.len(Ev, more) : U32), st, e, step.laid(Ev, s), step.acc(Ev, s), cat(U32, step.fo(Ev, s), fo))

# ---------- Scale: painting in pixels ----------

def f.k(+v: F32, +k: F32) -> F32:
  (v * k : F32)

def segs.scale(ss: List<&2, Paint.Seg>, +k: F32) -> List<&2, Paint.Seg>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{Paint.Seg{+ax, +ay, +bx, +by, +hw, +c}, rest}:
      Paint.Seg{f.k(ax, k), f.k(ay, k), f.k(bx, k), f.k(by, k), f.k(hw, k), c} <> segs.scale(rest, k)

# A display list in points made one in pixels: every geometry times s (fills, rings and their widths,
# radii, clips, offsets, strokes: an icon is drawn from its paths at s). Glyph runs are left as they
# are: they were drawn at s already (`frags.items`).
def items.scale(items: List<&2, Paint.Item>, +s: U32) -> List<&2, Paint.Item>:
  match items:
    case Nil{}:
      Nil{}
    case Con{Paint.Fill{+x, +y, +w, +h, +r, +c, +a}, rest}:
      Paint.Fill{(x * s : U32), (y * s : U32), (w * s : U32), (h * s : U32), (r * s : U32), c, a} <> items.scale(rest, s)
    case Con{Paint.Ring{+x, +y, +w, +h, +r, +wd, +c, +a}, rest}:
      Paint.Ring{(x * s : U32), (y * s : U32), (w * s : U32), (h * s : U32), (r * s : U32), (wd * s : U32), c, a} <> items.scale(rest, s)
    case Con{Paint.Ink{ss}, rest}:
      Paint.Ink{segs.scale(ss, U32.to_f32(s))} <> items.scale(rest, s)
    case Con{Paint.InkA{ss, +a}, rest}:
      Paint.InkA{segs.scale(ss, U32.to_f32(s)), a} <> items.scale(rest, s)
    case Con{Paint.Clip{+x, +y, +w, +h, +r, inner}, rest}:
      Paint.Clip{(x * s : U32), (y * s : U32), (w * s : U32), (h * s : U32), (r * s : U32), items.scale(inner, s)} <> items.scale(rest, s)
    case Con{Paint.Offset{+x, +y, inner}, rest}:
      Paint.Offset{(x * s : U32), (y * s : U32), items.scale(inner, s)} <> items.scale(rest, s)
    case Con{g, rest}:
      g <> items.scale(rest, s)

def out.scale.by(-Ev: Data, one: Bool, +s: U32, o: Out<Ev>) -> Out<Ev>:
  match one:
    case True{}:
      o
    case False{}:
      Out{Laid{+w, +h, items, sp, pe, so, ik, nd}, c, n, pk, sc, sx, sy, fo, ag} = o
      Out{Laid{(w * s : U32), (h * s : U32), items.scale(items, s), sp, pe, so, ik, nd}, c, n, pk, sc, sx, sy, fo, ag}

# At scale 1 the Out as it is; else its painted size and display list in pixels (all else in points).
def out.scale(-Ev: Data, +s: U32, o: Out<Ev>) -> Out<Ev>:
  out.scale.by(Ev, U32.is_eq(s, 1), s, o)

def layout(~St: Data, ~Ev: Data, ~part: @+s: St -> @+k: U32 -> View.Node<Ev>, +st: St, +root: View.Node<Ev>, +p: View.Pen, +e: Env, +cache: Cache<Ev>) -> Out<Ev>:
  +c1 = cache.tick(Ev, cache)
  +ns = {[root] : List<&2, View.Node<Ev>>}
  +ms = measure(~St, ~Ev, ~part, depth(), ns, peek(~St, ~Ev, ~part, ns, c1, p, 0, st), st, p, c1, 0, env.fonts(e))
  +under = colors.bg(env.colors(e))
  +r = place(~St, ~Ev, ~part, depth(), ms, prep(Ev, ms, one(Ev, Spec{env.win_w(e), False{}, False{}, 0}), e, pen.color(p), 255, under), st, e, pen.color(p), 255, under, Acc{c1, 0, Nil{}, False{}, env.shift_x(e), env.shift_y(e)})
  +l = first(Ev, placed.laids(Ev, r))
  +a = placed.acc(Ev, r)
  +a2 = acc.with(Ev, a, sweep(Ev, U32.is_eq((cache.gen(Ev, c1) % sweep.every() : U32), 0), ms, acc.cache(Ev, a)))
  +q = pends.num(Ev, laid.pend(Ev, l), 0)
  out.scale(Ev, env.scale(e), layers.n(~St, ~Ev, ~part, layers.cap(), pend.in(Ev, q, Nil{}), pend.len(Ev, q), st, e, laid.nopend(Ev, l), a2, focus.of(Ev, l)))

# ---------- Dump ----------

def sgn(+n: U32) -> String:
  pick(String, Paint.is_neg(n), "-" ++ U32.show(Paint.neg(n)), U32.show(n))

def ev.name(-Ev: Data, +e: Web.DomEvent<Ev>) -> String:
  match e:
    case Web.click{m}:
      "click"
    case Web.double_click{m}:
      "double_click"
    case Web.input{m}:
      "input"
    case Web.change{m}:
      "change"
    case Web.key_down{m}:
      "key_down"
    case Web.pointer_down{m}:
      "pointer_down"
    case Web.pointer_move{m}:
      "pointer_move"
    case Web.pointer_up{m}:
      "pointer_up"

def ev.names(-Ev: Data, es: List<&2, Web.DomEvent<Ev>>) -> String:
  match es:
    case Nil{}:
      ""
    case Con{+x, rest}:
      " " ++ ev.name(Ev, x) ++ ev.names(Ev, rest)

def id.label(+id: U32) -> String:
  pick(String, U32.is_eq(id, 0), "", " #" ++ U32.show(id))

def what.label(-Ev: Data, +w: What<Ev>) -> String:
  match w:
    case hit{id, on}:
      "hit" ++ id.label(id) ++ ev.names(Ev, on)
    case mark{id}:
      "mark #" ++ U32.show(id)
    case field{id, on, t, x, y}:
      "field #" ++ U32.show(id) ++ " text at " ++ sgn(x) ++ "," ++ sgn(y) ++ ev.names(Ev, on)
    case scroll{id, cw, ch, ox, oy}:
      "scroll #" ++ U32.show(id) ++ " content " ++ U32.show(cw) ++ "x" ++ U32.show(ch) ++ " at " ++ U32.show(ox) ++ "," ++ U32.show(oy)
    case node{s}:
      s
    case line{s}:
      "| " ++ s
    case cover{}:
      "cover"

def dump.go(-Ev: Data, ss: List<&2, Spot<Ev>>, +dx: U32, +dy: U32, acc: List<&2, String>) -> List<&2, String>:
  match ss:
    case Nil{}:
      acc
    case Con{Box{+x, +y, +w, +h, +what}, rest}:
      dump.go(Ev, rest, dx, dy, (sgn((dx + x : U32)) ++ " " ++ sgn((dy + y : U32)) ++ " " ++ U32.show(w) ++ " " ++ U32.show(h) ++ " " ++ what.label(Ev, what)) <> acc)
    case Con{Shift{+sx, +sy, inner}, rest}:
      dump.go(Ev, rest, dx, dy, dump.go(Ev, inner, (dx + sx : U32), (dy + sy : U32), acc))
    case Con{Cut{x, y, w, h, inner}, rest}:
      dump.go(Ev, rest, dx, dy, dump.go(Ev, inner, dx, dy, acc))

# A plain-text listing of a Laid: its size, then one line per spot, back to front (a box before what
# is in it), as `x y w h label` from the Laid's corner. With env.trace every box and line of text is
# listed; without it, only the hit boxes, marks, fields and scrolls.
def dump(-Ev: Data, +l: Laid<Ev>) -> String:
  String.join(("size " ++ U32.show(laid.w(Ev, l)) ++ "x" ++ U32.show(laid.h(Ev, l))) <> dump.go(Ev, laid.spots(Ev, l), 0, 0, Nil{}), "\n")

# ---------- Reach ----------

def ring.reach(+r: View.Ring) -> U32:
  match r:
    case View.Ring{w, c, o}:
      pick(U32, U32.is_eq(w, 0), 0, (w + o : U32))

def sets.reach(ss: List<&2, View.SkinSet>, +acc: U32) -> U32:
  match ss:
    case Nil{}:
      acc
    case Con{View.ring{+w, c, +o}, rest}:
      sets.reach(rest, U32.max(acc, (w + o : U32)))
    case Con{x, rest}:
      sets.reach(rest, acc)

def over.reach(+o: View.Over, +acc: U32) -> U32:
  match o:
    case View.Over{ss, ks}:
      sets.reach(ss, acc)

# How far paint can reach outside a node's own box, in any state: its ring (width plus offset, own or
# from a state's edits), and at least `glyph.reach()` for the ink of its text (a glyph's ink may pass
# its advance: an italic's overhang, a mark over an edge). A state change is repainted over the
# node's box grown by this. Not counted: text that overflows its box (a word wider than the box, a
# nowrap line), children placed outside it, and `shadow` (not painted yet).
def glyph.reach() -> U32:
  2

def skin.reach(+sk: View.Skin) -> U32:
  match sk:
    case View.Skin{bg, b, r, o, rg, c, sh}:
      ring.reach(rg)

def reach(+lk: View.Look) -> U32:
  match lk:
    case View.Look.of{l, +sk, k, View.States{+h, +p, +f, +d}}:
      U32.max(glyph.reach(), over.reach(h, over.reach(p, over.reach(f, over.reach(d, skin.reach(sk))))))

# ---------- Reach with the fonts: a bound for text ----------
#
# How far a font's ink can pass a glyph's pen box, in font units, over every glyph it has: sideways
# (ink right of the advance, ink left of the pen, or half a mark's ink: a mark with no precomposed
# letter is drawn centered over its base), up (the highest ink above the baseline) and down (the
# lowest below it).
type Ext is Data:
  Ext{side: U32, up: U32, down: U32}

type Acc5 is Data:
  Acc5{r: U32, l: U32, u: U32, d: U32, mw: U32}

# One glyph drawn for code point c: a mark (U+0300..036F: FACE centers it over its base) counts half
# its ink width; any other glyph its ink past its pen box (an advance of 0 included: drawn at the pen).
def ext.add(+mk: Bool, +bx: TTF.Box, +a: U32, +c: Acc5) -> Acc5:
  match bx c:
    case TTF.Box{+x0, +y0, +x1, +y1} Acc5{+r, +l, +u, +d, +mw}:
      Acc5{pick(U32, mk, r, smax(r, (x1 - a : U32))), pick(U32, mk, l, smax(l, (0 - x0 : U32))), smax(u, y1), smax(d, (0 - y0 : U32)), pick(U32, mk && Bool.not(slt(x1, x0)), U32.max(mw, (x1 - x0 : U32)), mw)}

def ext.done(+c: Acc5) -> Ext:
  match c:
    case Acc5{+r, +l, +u, +d, +mw}:
      Ext{smax(smax(r, l), (mw / 2 + 1 : U32)), u, d}

# Over the glyphs a character maps to (the cmap's trie, keys rebuilt bit by bit from 2^20 down), and
# the one drawn for a character it lacks; characters FACE draws as nothing are left out, and so are
# glyphs only a substitution reaches (ligatures, alternates: FACE has no GSUB).
def ext.one(skip: Bool, +f: TTF.Font, +k: U32, +v: U32, +c: Acc5) -> Acc5:
  match skip:
    case True{}:
      c
    case False{}:
      +g = (v .&. 65535 : U32)
      ext.add(Face.is_mark(k), TTF.bbox(f, g), TTF.advance(f, g), c)

def ext.tab(t: TTF.Tab, +f: TTF.Font, +k: U32, +m: U32, +c: Acc5) -> Acc5:
  match t:
    case TTF.TNone{}:
      c
    case TTF.TVal{+v}:
      ext.one(Face.no_room(k), f, k, v, c)
    case TTF.TBr{lo, hi}:
      ext.tab(hi, f, (k + m : U32), U32.shr(m), ext.tab(lo, f, k, U32.shr(m), c))

def ext.of(+f: TTF.Font) -> Ext:
  match f:
    case TTF.Font{d, u, a, de, ga, gs, me, ll, hm, lc, gl, gn, cm, +miss}:
      +g = (miss .&. 65535 : U32)
      ext.done(ext.tab(cm, f, 0, TTF.tab_top(), ext.add(False{}, TTF.bbox(f, g), TTF.advance(f, g), Acc5{0, 0, 0, 0, 0})))

# Font units to whole pixels at size s, rounded up, plus one pixel for a mask's spread (a glyph is
# placed at the whole pixel left of its pen, its mask made for the quarter pixel).
def ext.px(+u: U32, +s: U32, +upem: U32) -> U32:
  ((u * s + U32.max(upem, 1) - 1) / U32.max(upem, 1) + 1 : U32)

def face.of(+i: U32) -> Face.Face:
  pick(Face.Face, U32.is_eq(i, 3), Face.italic{400}, pick(Face.Face, U32.is_eq(i, 4), Face.mono{}, Face.sans{pick(U32, U32.is_eq(i, 0), 400, pick(U32, U32.is_eq(i, 1), 500, 600))}))

# The reach of text in face i (0 Regular, 1 Medium, 2 SemiBold, 3 Italic, 4 Mono) at size s in lines
# lh tall with the baseline `b` below each line's top: the sideways overhang; ink above a line's top
# or below its bottom; a chip's box (the face's ascent and descent around the baseline) past them.
def face.reach.of(+ff: Face.Fonts, +i: U32, +s: U32, +lh: U32, +b: U32, +upem: U32, +e: Ext) -> U32:
  match e:
    case Ext{+side, +up, +down}:
      +asc = Face.ascent(ff, face.of(i), s)
      +des = Face.descent(ff, face.of(i), s)
      U32.max(U32.max(ext.px(side, s, upem), U32.max(sub0(ext.px(up, s, upem), b), sub0((b + ext.px(down, s, upem) : U32), lh))), U32.max(sub0(asc, b), sub0((b + des : U32), lh)))

# The five fonts' extremes (Regular, Medium, SemiBold, Italic, Mono), each with its units per em: one
# walk of every glyph a character maps to (about 9,000 in Bend-UI's fonts, some 18 ms). They depend
# only on the fonts: a stage computes them once per loaded fonts and passes them to `reach.at`.
type FontExt is Data:
  FontExt{upem: U32, ext: Ext}

def font.ext(+ff: Face.Fonts, +i: U32) -> FontExt:
  +f = Face.font.at(i, ff)
  FontExt{TTF.units_per_em(f), ext.of(f)}

def reach.fonts(+fb: Text.Fbox) -> List<&2, FontExt>:
  +ff = Text.unbox(fb)
  [font.ext(ff, 0), font.ext(ff, 1), font.ext(ff, 2), font.ext(ff, 3), font.ext(ff, 4)]

def faces.reach(+ff: Face.Fonts, xs: List<&2, FontExt>, +i: U32, +s: U32, +lh: U32, +b: U32) -> U32:
  match xs:
    case Nil{}:
      0
    case Con{FontExt{+upem, +e}, rest}:
      U32.max(face.reach.of(ff, i, s, lh, b, upem, e), faces.reach(ff, rest, (i + 1 : U32), s, lh, b))

# How far paint can reach outside a node's box, with the fonts, their extremes (`reach.fonts`) and the
# pen the node inherits. This is the bound the stage uses; `reach(look)` alone counts the ring and
# 2 px, not text. It is the largest of: the ring (`reach`); and, for the text set in the node (its pen
# after the look's own ink edits: size, line height, the paragraph's baseline) in any of the five faces
# at that size, how far glyph ink passes the line box (above the first line, below the last, sideways
# past the advance; a mark of U+0300..036F by half its ink, as FACE centers it) and how far a chip's
# box (the face's ascent and descent around the baseline) passes the line box; ink is rounded up to
# whole pixels plus 1 px for a mask's spread. A state's edits change colors only, so one bound serves
# every state. Counted: every glyph a character maps to in the fonts (so any text a person can type),
# chips, rings. Not counted: text larger than the node's own pen (a span with a bigger size), text
# that overflows its box (a word wider than the box, a nowrap line, more lines than a fixed height
# holds, a zero-height box), children placed outside the box, and `shadow` (not painted yet). A
# border is inside the box. With Bend-UI's fonts the sideways term is about 1.1 em: Inter maps
# zero-advance combining characters outside U+0300..036F (U+0488, U+1DC0.., U+20D0..) whose ink lies up
# to 1.1 em left of the pen, and FACE draws them at the pen.
def reach.at(+ff: Text.Fbox, +xs: List<&2, FontExt>, +p: View.Pen, +lk: View.Look) -> U32:
  +q = View.pen(p, look.ink(lk))
  +s = pen.size(q)
  +lh = pen.line(q)
  U32.max(reach(lk), faces.reach(Text.unbox(ff), xs, 0, s, lh, baseline(ff, pen.face(q), s, lh)))

# `reach.at` with the extremes computed here (some 18 ms: keep `reach.fonts` instead when calling it
# often).
def reach.pen(+ff: Text.Fbox, +p: View.Pen, +lk: View.Look) -> U32:
  reach.at(ff, reach.fonts(ff), p, lk)

# ---------- By id and by ancestry: locate, above, chain, ink ----------
#
# These read the spot nodes (`Laid.nodes`), which nest as the view tree does, with each layer hung
# under the node it is written in. All answer in the coordinates of the Laid given (the window's for
# `layout`'s), scroll offsets applied.

# What a spot node is for matching: 1 hit, 2 mark, 3 field, 4 scroll (0: a trace box, a cover).
def what.kind(-Ev: Data, +w: What<Ev>) -> U32:
  match w:
    case hit{id, on}:
      1
    case mark{id}:
      2
    case field{id, on, t, x, y}:
      3
    case scroll{id, cw, ch, ox, oy}:
      4
    case _:
      0

def what.id(-Ev: Data, +w: What<Ev>) -> U32:
  match w:
    case hit{id, on}:
      id
    case mark{id}:
      id
    case field{id, on, t, x, y}:
      id
    case scroll{id, cw, ch, ox, oy}:
      id
    case _:
      0

# What is looked for: the node with an id, or the node of one spot (its kind, id and box).
type Key is Data:
  by_id{id: U32}
  by_box{x: U32, y: U32, w: U32, h: U32, kind: U32, id: U32}

def key.is(-Ev: Data, +k: Key, +w: What<Ev>, +ax: U32, +ay: U32, +bw: U32, +bh: U32) -> Bool:
  match k:
    case by_id{+id}:
      U32.is_ne(id, 0) && U32.is_eq(what.id(Ev, w), id) && U32.is_ne(what.kind(Ev, w), 0)
    case by_box{+x, +y, +ww, +hh, +kind, +id}:
      U32.is_eq(x, ax) && U32.is_eq(y, ay) && U32.is_eq(ww, bw) && U32.is_eq(hh, bh) && U32.is_eq(what.kind(Ev, w), kind) && U32.is_eq(what.id(Ev, w), id)

# A node found: its box and spot, its ancestors in its own region (innermost first), its ink cut by
# the clips around it, and the layer it is in (4294967295: the main tree).
type Fd<-Ev: Data> is Data:
  Fd{tgt: Abs<Ev>, anc: List<&2, Abs<Ev>>, ink: Rk, lay: U32}

def no_layer() -> U32:
  4294967295

def fd.or(-Ev: Data, +a: Maybe<&2, Fd<Ev>>, +b: Maybe<&2, Fd<Ev>>) -> Maybe<&2, Fd<Ev>>:
  match a:
    case Some{+f}:
      Some{f}
    case None{}:
      b

# The innermost node the key names (its kz are looked at before it).
def seek(-Ev: Data, ns: List<&2, Nd<Ev>>, +k: Key, +dx: U32, +dy: U32, +clip: Rk, +anc: List<&2, Abs<Ev>>, +lay: U32) -> Maybe<&2, Fd<Ev>>:
  match ns:
    case Nil{}:
      None{}
    case Con{Nd{+x, +y, +w, +h, +what, +ik, kz}, rest}:
      +me = {Abs{(dx + x : U32), (dy + y : U32), w, h, what} : Abs<Ev>}
      +self = pick(Maybe<&2, Fd<Ev>>, key.is(Ev, k, what, (dx + x : U32), (dy + y : U32), w, h), Some{Fd{me, anc, rk.meet(rk.shift(ik, dx, dy), clip), lay}}, None{})
      fd.or(Ev, seek(Ev, kz, k, dx, dy, clip, me <> anc, lay), fd.or(Ev, self, seek(Ev, rest, k, dx, dy, clip, anc, lay)))
    case Con{NShift{+sx, +sy, kz}, rest}:
      fd.or(Ev, seek(Ev, kz, k, (dx + sx : U32), (dy + sy : U32), clip, anc, lay), seek(Ev, rest, k, dx, dy, clip, anc, lay))
    case Con{NCut{+x, +y, +w, +h, kz}, rest}:
      fd.or(Ev, seek(Ev, kz, k, dx, dy, rk.cut(clip, (dx + x : U32), (dy + y : U32), w, h), anc, lay), seek(Ev, rest, k, dx, dy, clip, anc, lay))
    case Con{NHole{}, rest}:
      seek(Ev, rest, k, dx, dy, clip, anc, lay)
    case Con{NLay{+n, b, kz}, rest}:
      fd.or(Ev, seek(Ev, kz, k, dx, dy, rk.all(), Nil{}, n), seek(Ev, rest, k, dx, dy, clip, anc, lay))

def seek.in(-Ev: Data, +l: Laid<Ev>, +k: Key) -> Maybe<&2, Fd<Ev>>:
  seek(Ev, laid.nodes(Ev, l), k, 0, 0, rk.all(), Nil{}, no_layer())

# ---------- Where a layer is written ----------

# A walk's frame: the nodes still to see, the shift there and the ancestors there.
type Fr<-Ev: Data> is Data:
  Fr{ns: List<&2, Nd<Ev>>, dx: U32, dy: U32, anc: List<&2, Abs<Ev>>}

# The ancestors of hole number `t` in one region (the main tree, or one layer, whose holes are numbered
# from `ctr`), walking depth first in tree order with a stack of frames.
def holes.go(-Ev: Data, fuel: Nat, +res: Maybe<&2, List<&2, Abs<Ev>>>, st: List<&2, Fr<Ev>>, +t: U32, +ctr: U32) -> Maybe<&2, List<&2, Abs<Ev>>>:
  match fuel res st:
    case 0n _ _:
      res
    case _ Some{+a} _:
      Some{a}
    case _ None{} Nil{}:
      None{}
    case 1n+f None{} Con{Fr{Nil{}, dx, dy, anc}, rest}:
      holes.go(Ev, f, None{}, rest, t, ctr)
    case 1n+f None{} Con{Fr{Con{Nd{+x, +y, +w, +h, +what, ik, kz}, more}, +dx, +dy, +anc}, rest}:
      holes.go(Ev, f, None{}, Fr{kz, dx, dy, Abs{(dx + x : U32), (dy + y : U32), w, h, what} <> anc} <> Fr{more, dx, dy, anc} <> rest, t, ctr)
    case 1n+f None{} Con{Fr{Con{NShift{+sx, +sy, kz}, more}, +dx, +dy, +anc}, rest}:
      holes.go(Ev, f, None{}, Fr{kz, (dx + sx : U32), (dy + sy : U32), anc} <> Fr{more, dx, dy, anc} <> rest, t, ctr)
    case 1n+f None{} Con{Fr{Con{NCut{x, y, w, h, kz}, more}, +dx, +dy, +anc}, rest}:
      holes.go(Ev, f, None{}, Fr{kz, dx, dy, anc} <> Fr{more, dx, dy, anc} <> rest, t, ctr)
    case 1n+f None{} Con{Fr{Con{NHole{}, more}, +dx, +dy, +anc}, rest}:
      holes.go(Ev, f, pick(Maybe<&2, List<&2, Abs<Ev>>>, U32.is_eq(ctr, t), Some{anc}, None{}), Fr{more, dx, dy, anc} <> rest, t, (ctr + 1 : U32))
    case 1n+f None{} Con{Fr{Con{NLay{k, b, kz}, more}, +dx, +dy, +anc}, rest}:
      holes.go(Ev, f, None{}, Fr{more, dx, dy, anc} <> rest, t, ctr)

# A hole found: its ancestors and the layer they are in.
type Hf<-Ev: Data> is Data:
  Hf{anc: List<&2, Abs<Ev>>, lay: U32}

def hf.of(-Ev: Data, +m: Maybe<&2, List<&2, Abs<Ev>>>, +lay: U32) -> Maybe<&2, Hf<Ev>>:
  match m:
    case Some{+a}:
      Some{Hf{a, lay}}
    case None{}:
      None{}

def hf.or(-Ev: Data, +a: Maybe<&2, Hf<Ev>>, +b: Maybe<&2, Hf<Ev>>) -> Maybe<&2, Hf<Ev>>:
  match a:
    case Some{+h}:
      Some{h}
    case None{}:
      b

def walk.fuel() -> Nat:
  1000000n

# Hole t in the layers (NLay at the root): each layer's holes are numbered from its `base`.
def holes.lays(-Ev: Data, ns: List<&2, Nd<Ev>>, +t: U32) -> Maybe<&2, Hf<Ev>>:
  match ns:
    case Nil{}:
      None{}
    case Con{NLay{+k, +b, kz}, rest}:
      hf.or(Ev, pick(Maybe<&2, Hf<Ev>>, (b <= t : U32), hf.of(Ev, holes.go(Ev, walk.fuel(), None{}, [Fr{kz, 0, 0, Nil{}}], t, b), k), None{}), holes.lays(Ev, rest, t))
    case Con{n, rest}:
      holes.lays(Ev, rest, t)

# Where layer t is written: the ancestors of its hole (main tree first, then the layers).
def hole.find(-Ev: Data, +ns: List<&2, Nd<Ev>>, +t: U32) -> Maybe<&2, Hf<Ev>>:
  hf.or(Ev, hf.of(Ev, holes.go(Ev, walk.fuel(), None{}, [Fr{ns, 0, 0, Nil{}}], t, 0), no_layer()), holes.lays(Ev, ns, t))

def abs.id(-Ev: Data, +a: Abs<Ev>) -> U32:
  match a:
    case Abs{x, y, w, h, what}:
      what.id(Ev, what)

# Ancestors with each node once: a mark and the box it names share an id, and are one node (the first
# met, innermost, is kept: the box's own spot, with its handlers); the target's own id is left out.
def strip(-Ev: Data, as: List<&2, Abs<Ev>>, +id: U32) -> List<&2, Abs<Ev>>:
  match as:
    case Nil{}:
      Nil{}
    case Con{+a, rest}:
      +ai = abs.id(Ev, a)
      opt(Abs<Ev>, U32.is_eq(ai, 0) || U32.is_ne(ai, id), a, strip(Ev, rest, pick(U32, U32.is_eq(ai, 0), id, ai)))

# The ancestors past a layer: those of its hole, then past that one's layer, up to 64 layers deep.
def up.go(-Ev: Data, fuel: Nat, +ns: List<&2, Nd<Ev>>, +m: Maybe<&2, Hf<Ev>>) -> List<&2, Abs<Ev>>:
  match fuel m:
    case 0n _:
      Nil{}
    case _ None{}:
      Nil{}
    case 1n+f Some{Hf{+a, +lay}}:
      cat(Abs<Ev>, strip(Ev, a, 0), up.go(Ev, f, ns, hole.find(Ev, ns, lay)))

def fd.above(-Ev: Data, +ns: List<&2, Nd<Ev>>, +m: Maybe<&2, Fd<Ev>>) -> List<&2, Abs<Ev>>:
  match m:
    case None{}:
      Nil{}
    case Some{Fd{+t, +anc, ik, +lay}}:
      cat(Abs<Ev>, strip(Ev, anc, abs.id(Ev, t)), up.go(Ev, 64n, ns, hole.find(Ev, ns, lay)))

# The node with this id (a mark's id, a field's, a scroll's, a box's own with handlers), its box and
# spot, whether or not it shows: outside every clip, scrolled out of its scroll's view. A virtual row
# out of view is not placed, so it is not found. `find` is the one that answers only when it shows.
def fd.tgt(-Ev: Data, +m: Maybe<&2, Fd<Ev>>) -> Maybe<&2, Abs<Ev>>:
  match m:
    case Some{Fd{+t, a, i, y}}:
      Some{t}
    case None{}:
      None{}

def locate(-Ev: Data, +l: Laid<Ev>, +id: U32) -> Maybe<&2, Abs<Ev>>:
  fd.tgt(Ev, seek.in(Ev, l, by_id{id}))

# The ancestors of the node with this id, innermost first, by the view tree: every enclosing node that
# has a spot (a hit with handlers, a mark, a field, a scroll), whether or not it shows; a layer's
# ancestors continue with those of the node the layer is written in.
def above(-Ev: Data, +l: Laid<Ev>, +id: U32) -> List<&2, Abs<Ev>>:
  fd.above(Ev, laid.nodes(Ev, l), seek.in(Ev, l, by_id{id}))

def abs.what(-Ev: Data, +a: Abs<Ev>) -> What<Ev>:
  match a:
    case Abs{x, y, w, h, what}:
      what

def first.node(-Ev: Data, as: List<&2, Abs<Ev>>) -> Maybe<&2, Abs<Ev>>:
  match as:
    case Nil{}:
      None{}
    case Con{+a, rest}:
      pick(Maybe<&2, Abs<Ev>>, U32.is_ne(what.kind(Ev, abs.what(Ev, a)), 0), Some{a}, first.node(Ev, rest))

def chain.of(-Ev: Data, +l: Laid<Ev>, +m: Maybe<&2, Abs<Ev>>) -> List<&2, Abs<Ev>>:
  match m:
    case None{}:
      Nil{}
    case Some{Abs{+x, +y, +w, +h, +what}}:
      Abs{x, y, w, h, what} <> fd.above(Ev, laid.nodes(Ev, l), seek.in(Ev, l, by_box{x, y, w, h, what.kind(Ev, what), what.id(Ev, what)}))

# The front-most spot under (x, y) that a click can hit (at_point's first that is a hit, a mark, a
# field or a scroll), followed by its ancestors as `above` gives them: the path a click bubbles along.
def chain(-Ev: Data, +l: Laid<Ev>, +x: U32, +y: U32) -> List<&2, Abs<Ev>>:
  chain.of(Ev, l, first.node(Ev, at_point(Ev, l, x, y)))

# Everything painted for the node with this id (its ring, fill, border, text ink, children, what
# overflows its box), cut by the clips around it; None when none of it can show.
def fd.ink(-Ev: Data, +m: Maybe<&2, Fd<Ev>>) -> Maybe<&2, Rect>:
  match m:
    case Some{Fd{t, a, Rk{+x0, +y0, +x1, +y1}, y}}:
      Some{Rect{x0, y0, (x1 - x0 : U32), (y1 - y0 : U32)}}
    case _:
      None{}

def ink(-Ev: Data, +l: Laid<Ev>, +id: U32) -> Maybe<&2, Rect>:
  fd.ink(Ev, seek.in(Ev, l, by_id{id}))
