# Web: a page as a Bend value. `render(state)` gives the whole screen as a tree of `HTML`, and the
# driver (web.js) puts it in the browser, sends each event back and draws the next screen.
#
# The vocabulary is Lorenzo Battistela's, from DungeonBend's port to the new Bend (branch
# port/bend-new, src/Web.bend): `HTML`, `Attr`, `Cmd`, `Update` and the first two events are his,
# unchanged. Bend-UI adds the events that carry something from the browser (typed text, a key, a
# pointer, a right click, something dropped) and the type `Input` that brings it. A page written
# for his file runs on this one as it is.
#
# Everything under HTML is `Data` on purpose: a view is a plain tree that can be copied, compared in a
# law and handed to JS as `{$: "node", ..}`. A `Data` tree can't hold a function, so an event holds
# only a message, and what the browser has to say arrives beside it: the program defines
#
#   def on_input(+msg: Ev, +got: Web.Input) -> Ev
#
# and the driver sends `on_input(msg, got)` to `on_event`, as it does with any click. The message in
# the view is the event with a placeholder in it (`Web.on{Web.input{name_typed{""}}}`); `on_input`
# returns it filled (`name_typed{"Ana"}`). Every change of state still goes through `on_event`.
#
# A program defines:
#   init()                    -> Web.Update<St, Ev>   the first state, and what to do first
#   render(+st: St)           -> Web.HTML<Ev>         the whole screen, from the state
#   on_event(+ev: Ev, +st: St) -> Web.Update<St, Ev>  one event: the next state, and what to do next
#   on_input(+msg: Ev, +got: Web.Input) -> Ev         only when the view uses an event that carries something
#   key_event(+st: St, +code: U32) -> Ev              only when the view has a key root (data-key-root)
#
# Limits now:
# - No canvas and no WebGL: a page that draws pixel by pixel keeps that part in JS.
# - No command for the network (Cmd has a delay and the browser's storage).
# - A drag carries one text, from a node of a Bend page to a node of a Bend page (or to whoever
#   reads web-driver.js's DRAG type from the browser's drop event). Files dragged in from outside
#   the page are not handed over.
# - A list is compared place by place, with no keys: when an item is put in the middle, what the
#   browser keeps on a node (focus, a running animation) stays with the place, not with the item.
# - One clock per interval on a node: two `every_ms` with the same `ms` on one node count as one.

import Base

type DomEvent<-Ev: Data> is Data:
  click{msg: Ev}
  double_click{msg: Ev}
  input{msg: Ev}          # each keystroke in a field: on_input gets typed{value}
  change{msg: Ev}         # the field was committed (Enter, or it was left): typed{value}
  key_down{msg: Ev}       # a key went down on this node or inside it: key{name, mods, code}
  pointer_down{msg: Ev}   # point{x, y, buttons, mods}, x and y from this node's top left corner
  pointer_move{msg: Ev}
  pointer_up{msg: Ev}
  edit{msg: Ev}           # each keystroke in a field, with where the caret is: edited{before, after}
  context_menu{msg: Ev}   # a right click (or a long press): spot{x, y, width, height}. The browser's
                          # own menu is not shown, and only the innermost node that asks is told
  drag{data: String}      # this node can be dragged, and carries `data`. It sends no message
  drop{msg: Ev}           # something a `drag` node carried was let go on this node: dropped{data, x, y}

# What the browser hands over with an event.
# key: `name` is the key in lower case ("a", "enter", "arrowup"); `mods` adds 1 for Mod (Cmd on a Mac,
# Ctrl elsewhere), 2 for Shift and 4 for Alt, as SPEC.bend's shortcuts do; `code` is the number
# `key_event` gets.
# edited: the field's text in two parts, before the caret and after it (no index to count).
# spot: where the pointer is in the window, and the window's size, to place a menu that fits.
# dropped: what the dragged node carried, and where it was let go, from this node's top left corner.
type Input is Data:
  typed{value: String}
  key{name: String, mods: U32, code: U32}
  point{x: F32, y: F32, buttons: U32, mods: U32}
  edited{before: String, after: String}
  spot{x: F32, y: F32, width: F32, height: F32}
  dropped{data: String, x: F32, y: F32}

type Attr<-Ev: Data> is Data:
  attr{name: String, value: String}
  prop{name: String, value: String}
  style{name: String, value: String}
  on{event: DomEvent<Ev>}
  every_ms{ms: U32, msg: Ev}

type HTML<-Ev: Data> is Data:
  text{value: String}
  node{tag: String, attrs: List<&2, Attr<Ev>>, kids: List<&2, HTML<Ev>>}

# App command. `store_get` and `post` keep their callbacks, so a Cmd (and an Update) is
# affine: it is built once by the update function and consumed by the runtime.
#
# post: sends `body` to `url` (HTTP POST; `kind` is the body's Content-Type). The answer's text
#   comes back through on_ok when the server said the request went well (a 2xx status), and
#   through on_fail when it said it did not; with no answer at all, on_fail gets what the
#   browser said went wrong. Exactly one of the two is called, once.
# address: the address bar shows `url` and the page stays as it is (no load, no new entry in
#   the history).
# load: the browser leaves this page for `url`. With `over`, the new page takes this one's place
#   in the history (Back does not return to it).
# A `url` may be relative to the page's own address ("?scene=Main").
type Cmd<-Ev: Data> is Type:
  none{}
  batch{cmds: List<&1, Cmd<Ev>>}
  delay{ms: U32, event: Ev}
  store_get{key: String, on_some: @+wire: String -> Ev, on_none: Ev}
  store_set{key: String, value: String, event: Ev}
  store_del{key: String, event: Ev}
  post{url: String, kind: String, body: String, on_ok: @+text: String -> Ev, on_fail: @+text: String -> Ev}
  address{url: String}
  load{url: String, over: Bool}

type Update<-St: Data, -Ev: Data> is Type:
  update{state: St, cmd: Cmd<Ev>}

def _assert_text() -> {text{"hello"} == text{"hello"} : HTML<Unit>}:
  {==}

def _assert_node() -> {node{"button", [attr{"id", "ok"}, on{click{Unit{}}}], [text{"go"}]} == node{"button", [attr{"id", "ok"}, on{click{Unit{}}}], [text{"go"}]} : HTML<Unit>}:
  {==}
