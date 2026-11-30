# Laws of the icons as data (ICONS.bend) and of the whole-number parts of drawing one (ICON.bend). The
# strokes themselves are F32, which the checker does not compute: they are checked by running them
# (the package's sheets and geometry checks).
import Base
import ./PAINT.bend as Paint
import ./ICONS.bend as Icons
import ./ICON.bend as Icon

# ---------- The data ----------

# LAW: there are 81 icons.
law eighty_one_ids:
  {List.length(&2, String, Icons.ids()) == 81n : Nat}

def found(+m: Maybe<&2, List<&2, Icons.Shape>>) -> Bool:
  Maybe.is_some(&2, List<&2, Icons.Shape>, m)

def all_found(ids: List<&2, String>) -> Bool:
  match ids:
    case Nil{}:
      True{}
    case Con{id, rest}:
      found(Icons.shapes(id)) && all_found(rest)

# LAW: every id is found by the lookup.
law every_id_found:
  {all_found(Icons.ids()) == True{} : Bool}

# LAW: an icon is its shapes, in order (plus is two paths).
law plus_shapes:
  {Icons.shapes("plus") == Some{[Icons.path{"M5 12h14"}, Icons.path{"M12 5v14"}]} : Maybe<&2, List<&2, Icons.Shape>>}

# LAW: other elements are kept as what they are (circle-alert: a circle and two lines).
law circle_alert_shapes:
  {Icons.shapes("circle-alert") == Some{[Icons.circle{12000, 12000, 10000, False{}}, Icons.line{12000, 8000, 12000, 12000}, Icons.line{12000, 16000, 12010, 16000}]} : Maybe<&2, List<&2, Icons.Shape>>}

# LAW: a rect keeps which corner radii were written (lock: rx and ry; panel-left: rx only).
law rect_radii_as_written:
  {Icons.shapes("panel-left") == Some{[Icons.rect{3000, 3000, 18000, 18000, Some{2000}, None{}}, Icons.path{"M9 3v18"}]} : Maybe<&2, List<&2, Icons.Shape>>}

# LAW: the tag's dot keeps its fill.
law tag_dot_filled:
  {Icons.shapes("tag") == Some{[Icons.path{"M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z"}, Icons.circle{7500, 7500, 500, True{}}]} : Maybe<&2, List<&2, Icons.Shape>>}

# LAW: an id that is the start of others is itself (arrow-up and arrow-up-down; lock and lock-open).
law prefix_ids_apart:
  {(found(Icons.shapes("arrow-up")), found(Icons.shapes("arrow-up-down")), found(Icons.shapes("lock")), found(Icons.shapes("lock-open"))) == (True{}, True{}, True{}, True{}) : Bool & Bool & Bool & Bool}

# LAW: a part of an id, an id with more after it, or another id finds nothing.
law unknown_ids:
  {(found(Icons.shapes("arrow-u")), found(Icons.shapes("plus-")), found(Icons.shapes("")), found(Icons.shapes("Plus"))) == (False{}, False{}, False{}, False{}) : Bool & Bool & Bool & Bool}

# ---------- Drawing ----------

# LAW: an id Bend-UI does not have adds nothing to the items.
law unknown_draws_nothing:
  {Icon.items("no-such-icon", 16, 16, 0, [Paint.Fill{0, 0, 4, 4, 0, 255, 255}]) == [Paint.Fill{0, 0, 4, 4, 0, 255, 255}] : List<&2, Paint.Item>}

def is_ink(xs: List<&2, Paint.Item>) -> Bool:
  match xs:
    case Con{Paint.Ink{ss}, Nil{}}:
      True{}
    case _:
      False{}

# LAW: a known icon adds one Ink item.
law known_draws_one_ink:
  {is_ink(Icon.items("check", 16, 16, 0, [])) == True{} : Bool}

# LAW: an icon in a box wider than tall is as big as the box is tall and centered across, on a whole
# pixel (a 16 px icon in a 24 by 16 box starts 4 px in; in a 23 by 16 box, 3 px).
law centered_whole_pixel:
  {(Icon.inset(24, 16), Icon.inset(23, 16), Icon.inset(16, 16)) == (4, 3, 0) : U32 & U32 & U32}

# LAW: a rect's radii resolve as SVG says: the other's when absent, 0 when both are, at most half the side.
law rect_radius_rules:
  {(Icon.radius(Some{2000}, None{}, 9000), Icon.radius(None{}, Some{2000}, 9000), Icon.radius(None{}, None{}, 9000), Icon.radius(Some{7000}, None{}, 5000)) == (2000, 2000, 0, 5000) : U32 & U32 & U32 & U32}
