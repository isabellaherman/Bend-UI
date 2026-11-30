# Icons: Bend-UI's 81 icons as Bend data, for the native drawer (ICON.bend paints them, PATH.bend turns
# a shape into strokes). The same icons, by the same ids, as icons.js's SVG sprite.
#
# These are Lucide icons (ISC License, Copyright (c) 2026 Lucide Icons and Contributors), some of them
# derived from Feather (MIT License, Copyright (c) 2013-present Cole Bemis): see ICONS-LICENSE, which
# already covers them. This file is Bend-UI's own data moved from one of its files to another.
#
# Generated from icons.js by a one-time conversion script kept outside the repo (the build folder of
# the package that brought it: `python3 -I gen_icons.py icons.js ICONS.bend`); edit icons.js and run it
# again rather than editing this file by hand.
#
# What is kept:
# - Each element of a symbol, in order, as what it is: a path's `d` string as written, and a circle,
#   rect, line, polyline or polygon by its attributes.
# - Numbers are whole thousandths of the 24-unit box (cx="7.5" is 7500, r=".5" is 500), so the data is
#   exact and laws can compare it. A rect's rx or ry is None when the attribute is absent (SVG then
#   takes the other one, or 0 when both are).
# - `fill` on a circle is True for fill="currentColor" (only the tag's dot has it).
# - icons.js has `i-tag` twice, with the same content; the first is kept (a browser's
#   <use href="#i-tag"> finds the first element with that id).
#
# Lookup: `shapes(id)` reads the id one character at a time down a tree of matches (the `find.*` defs,
# one per point where two ids part), so finding an icon costs about one comparison per character of
# its id plus the choice among the letters that can follow; nothing is built or hashed first.

import Base

type Shape is Data:
  path{d: String}
  circle{cx: U32, cy: U32, r: U32, fill: Bool}
  rect{x: U32, y: U32, width: U32, height: U32, rx: Maybe<&2, U32>, ry: Maybe<&2, U32>}
  line{x1: U32, y1: U32, x2: U32, y2: U32}
  polyline{points: List<&2, U32>}
  polygon{points: List<&2, U32>}

# ---------- The icons ----------

def i.plus() -> List<&2, Shape>:
  [path{"M5 12h14"},
    path{"M12 5v14"}]

def i.file_text() -> List<&2, Shape>:
  [path{"M6 22a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h8a2.4 2.4 0 0 1 1.704.706l3.588 3.588A2.4 2.4 0 0 1 20 8v12a2 2 0 0 1-2 2z"},
    path{"M14 2v5a1 1 0 0 0 1 1h5"},
    path{"M10 9H8"},
    path{"M16 13H8"},
    path{"M16 17H8"}]

def i.scale() -> List<&2, Shape>:
  [path{"M12 3v18"},
    path{"m19 8 3 8a5 5 0 0 1-6 0zV7"},
    path{"M3 7h1a17 17 0 0 0 8-2 17 17 0 0 0 8 2h1"},
    path{"m5 8 3 8a5 5 0 0 1-6 0zV7"},
    path{"M7 21h10"}]

def i.triangle_alert() -> List<&2, Shape>:
  [path{"m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"},
    path{"M12 9v4"},
    path{"M12 17h.01"}]

def i.circle_check() -> List<&2, Shape>:
  [circle{12000, 12000, 10000, False{}},
    path{"m16 9-5.5 5.5L8 12"}]

def i.x() -> List<&2, Shape>:
  [path{"M18 6 6 18"},
    path{"m6 6 12 12"}]

def i.chevron_down() -> List<&2, Shape>:
  [path{"m6 9 6 6 6-6"}]

def i.list() -> List<&2, Shape>:
  [path{"M3 5h.01"},
    path{"M3 12h.01"},
    path{"M3 19h.01"},
    path{"M8 5h13"},
    path{"M8 12h13"},
    path{"M8 19h13"}]

def i.code() -> List<&2, Shape>:
  [path{"m16 18 6-6-6-6"},
    path{"m8 6-6 6 6 6"}]

def i.wand_sparkles() -> List<&2, Shape>:
  [path{"m21.64 3.64-1.28-1.28a1.21 1.21 0 0 0-1.72 0L2.36 18.64a1.21 1.21 0 0 0 0 1.72l1.28 1.28a1.2 1.2 0 0 0 1.72 0L21.64 5.36a1.2 1.2 0 0 0 0-1.72"},
    path{"m14 7 3 3"},
    path{"M5 6v4"},
    path{"M19 14v4"},
    path{"M10 2v2"},
    path{"M7 8H3"},
    path{"M21 16h-4"},
    path{"M11 3H9"}]

def i.sun() -> List<&2, Shape>:
  [circle{12000, 12000, 4000, False{}},
    path{"M12 2v2"},
    path{"M12 20v2"},
    path{"m4.93 4.93 1.41 1.41"},
    path{"m17.66 17.66 1.41 1.41"},
    path{"M2 12h2"},
    path{"M20 12h2"},
    path{"m6.34 17.66-1.41 1.41"},
    path{"m19.07 4.93-1.41 1.41"}]

def i.moon() -> List<&2, Shape>:
  [path{"M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"}]

def i.search() -> List<&2, Shape>:
  [path{"m21 21-4.34-4.34"},
    circle{11000, 11000, 8000, False{}}]

def i.panel_left() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, None{}},
    path{"M9 3v18"}]

def i.book_open() -> List<&2, Shape>:
  [path{"M12 5v16"},
    path{"M20.001 19A2 2 0 0022 17V5a2 2 0 00-1.999-2L16 3.002A5 5 0 0012 5a5 5 0 00-4-2H4a2 2 0 00-2 2v12a2 2 0 001.999 2H8a5 5 0 014 2 5 5 0 014-2z"}]

def i.lock() -> List<&2, Shape>:
  [rect{3000, 11000, 18000, 11000, Some{2000}, Some{2000}},
    path{"M7 11V7a5 5 0 0 1 10 0v4"}]

def i.minimize_2() -> List<&2, Shape>:
  [path{"m14 10 7-7"},
    path{"M20 10h-6V4"},
    path{"m3 21 7-7"},
    path{"M4 14h6v6"}]

def i.maximize_2() -> List<&2, Shape>:
  [path{"M15 3h6v6"},
    path{"m21 3-7 7"},
    path{"m3 21 7-7"},
    path{"M9 21H3v-6"}]

def i.minimize() -> List<&2, Shape>:
  [path{"M8 3v3a2 2 0 0 1-2 2H3"},
    path{"M21 8h-3a2 2 0 0 1-2-2V3"},
    path{"M3 16h3a2 2 0 0 1 2 2v3"},
    path{"M16 21v-3a2 2 0 0 1 2-2h3"}]

def i.maximize() -> List<&2, Shape>:
  [path{"M8 3H5a2 2 0 0 0-2 2v3"},
    path{"M21 8V5a2 2 0 0 0-2-2h-3"},
    path{"M3 16v3a2 2 0 0 0 2 2h3"},
    path{"M16 21h3a2 2 0 0 0 2-2v-3"}]

def i.text() -> List<&2, Shape>:
  [path{"M21 5H3"},
    path{"M15 12H3"},
    path{"M17 19H3"}]

def i.rows_2() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, None{}},
    path{"M3 12h18"}]

def i.columns_2() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, None{}},
    path{"M12 3v18"}]

def i.heading_1() -> List<&2, Shape>:
  [path{"M4 12h8"},
    path{"M4 18V6"},
    path{"M12 18V6"},
    path{"m17 12 3-2v8"}]

def i.pilcrow() -> List<&2, Shape>:
  [path{"M13 4v16"},
    path{"M17 4v16"},
    path{"M19 4H9.5a4.5 4.5 0 0 0 0 9H13"}]

def i.check() -> List<&2, Shape>:
  [path{"M20 6 9 17l-5-5"}]

def i.arrow_up() -> List<&2, Shape>:
  [path{"m5 12 7-7 7 7"},
    path{"M12 19V5"}]

def i.shield() -> List<&2, Shape>:
  [path{"M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z"}]

def i.github() -> List<&2, Shape>:
  [path{"M15 22v-4a4.8 4.8 0 0 0-1-3.5c3 0 6-2 6-5.5.08-1.25-.27-2.48-1-3.5.28-1.15.28-2.35 0-3.5 0 0-1 0-3 1.5-2.64-.5-5.36-.5-8 0C6 2 5 2 5 2c-.3 1.15-.3 2.35 0 3.5A5.403 5.403 0 0 0 4 9c0 3.5 3 5.5 6 5.5-.39.49-.68 1.05-.85 1.65-.17.6-.22 1.23-.15 1.85v4"},
    path{"M9 18c-4.51 2-5-2-7-2"}]

def i.arrow_down() -> List<&2, Shape>:
  [path{"M12 5v14"},
    path{"m19 12-7 7-7-7"}]

def i.arrow_left() -> List<&2, Shape>:
  [path{"m12 19-7-7 7-7"},
    path{"M19 12H5"}]

def i.arrow_right() -> List<&2, Shape>:
  [path{"M5 12h14"},
    path{"m12 5 7 7-7 7"}]

def i.chevron_up() -> List<&2, Shape>:
  [path{"m18 15-6-6-6 6"}]

def i.chevron_left() -> List<&2, Shape>:
  [path{"m15 18-6-6 6-6"}]

def i.chevron_right() -> List<&2, Shape>:
  [path{"m9 18 6-6-6-6"}]

def i.chevrons_up_down() -> List<&2, Shape>:
  [path{"m7 15 5 5 5-5"},
    path{"m7 9 5-5 5 5"}]

def i.arrow_up_down() -> List<&2, Shape>:
  [path{"m21 16-4 4-4-4"},
    path{"M17 20V4"},
    path{"m3 8 4-4 4 4"},
    path{"M7 4v16"}]

def i.corner_down_left() -> List<&2, Shape>:
  [polyline{[9000, 10000, 4000, 15000, 9000, 20000]},
    path{"M20 4v7a4 4 0 0 1-4 4H4"}]

def i.ellipsis() -> List<&2, Shape>:
  [circle{12000, 12000, 1000, False{}},
    circle{19000, 12000, 1000, False{}},
    circle{5000, 12000, 1000, False{}}]

def i.ellipsis_vertical() -> List<&2, Shape>:
  [circle{12000, 12000, 1000, False{}},
    circle{12000, 5000, 1000, False{}},
    circle{12000, 19000, 1000, False{}}]

def i.trash_2() -> List<&2, Shape>:
  [path{"M3 6h18"},
    path{"M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"},
    path{"M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"},
    line{10000, 11000, 10000, 17000},
    line{14000, 11000, 14000, 17000}]

def i.pencil() -> List<&2, Shape>:
  [path{"M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z"},
    path{"m15 5 4 4"}]

def i.copy() -> List<&2, Shape>:
  [rect{8000, 8000, 14000, 14000, Some{2000}, Some{2000}},
    path{"M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2"}]

def i.external_link() -> List<&2, Shape>:
  [path{"M15 3h6v6"},
    path{"M10 14 21 3"},
    path{"M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"}]

def i.download() -> List<&2, Shape>:
  [path{"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"},
    polyline{[7000, 10000, 12000, 15000, 17000, 10000]},
    line{12000, 15000, 12000, 3000}]

def i.upload() -> List<&2, Shape>:
  [path{"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"},
    polyline{[17000, 8000, 12000, 3000, 7000, 8000]},
    line{12000, 3000, 12000, 15000}]

def i.refresh_cw() -> List<&2, Shape>:
  [path{"M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8"},
    path{"M21 3v5h-5"},
    path{"M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16"},
    path{"M8 16H3v5"}]

def i.undo_2() -> List<&2, Shape>:
  [path{"M9 14 4 9l5-5"},
    path{"M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5a5.5 5.5 0 0 1-5.5 5.5H11"}]

def i.redo_2() -> List<&2, Shape>:
  [path{"m15 14 5-5-5-5"},
    path{"M20 9H9.5A5.5 5.5 0 0 0 4 14.5A5.5 5.5 0 0 0 9.5 20H13"}]

def i.link() -> List<&2, Shape>:
  [path{"M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"},
    path{"M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"}]

def i.filter() -> List<&2, Shape>:
  [polygon{[22000, 3000, 2000, 3000, 10000, 12460, 10000, 19000, 14000, 21000, 14000, 12460, 22000, 3000]}]

def i.grip_vertical() -> List<&2, Shape>:
  [circle{9000, 12000, 1000, False{}},
    circle{9000, 5000, 1000, False{}},
    circle{9000, 19000, 1000, False{}},
    circle{15000, 12000, 1000, False{}},
    circle{15000, 5000, 1000, False{}},
    circle{15000, 19000, 1000, False{}}]

def i.settings() -> List<&2, Shape>:
  [path{"M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"},
    circle{12000, 12000, 3000, False{}}]

def i.lock_open() -> List<&2, Shape>:
  [rect{3000, 11000, 18000, 11000, Some{2000}, Some{2000}},
    path{"M7 11V7a5 5 0 0 1 9.9-1"}]

def i.eye() -> List<&2, Shape>:
  [path{"M2.062 12.348a1 1 0 0 1 0-.696 10.75 10.75 0 0 1 19.876 0 1 1 0 0 1 0 .696 10.75 10.75 0 0 1-19.876 0"},
    circle{12000, 12000, 3000, False{}}]

def i.eye_off() -> List<&2, Shape>:
  [path{"M10.733 5.076a10.744 10.744 0 0 1 11.205 6.575 1 1 0 0 1 0 .696 10.747 10.747 0 0 1-1.444 2.49"},
    path{"M14.084 14.158a3 3 0 0 1-4.242-4.242"},
    path{"M17.479 17.499a10.75 10.75 0 0 1-15.417-5.151 1 1 0 0 1 0-.696 10.75 10.75 0 0 1 4.446-5.143"},
    path{"m2 2 20 20"}]

def i.info() -> List<&2, Shape>:
  [circle{12000, 12000, 10000, False{}},
    path{"M12 16v-4"},
    path{"M12 8h.01"}]

def i.circle_alert() -> List<&2, Shape>:
  [circle{12000, 12000, 10000, False{}},
    line{12000, 8000, 12000, 12000},
    line{12000, 16000, 12010, 16000}]

def i.circle_x() -> List<&2, Shape>:
  [circle{12000, 12000, 10000, False{}},
    path{"m15 9-6 6"},
    path{"m9 9 6 6"}]

def i.star() -> List<&2, Shape>:
  [path{"M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 .294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 2.122 0 0 0-1.973 0L6.396 21.01a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z"}]

def i.bell() -> List<&2, Shape>:
  [path{"M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"},
    path{"M10.3 21a1.94 1.94 0 0 0 3.4 0"}]

def i.folder() -> List<&2, Shape>:
  [path{"M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"}]

def i.user() -> List<&2, Shape>:
  [path{"M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2"},
    circle{12000, 7000, 4000, False{}}]

def i.calendar() -> List<&2, Shape>:
  [path{"M8 2v4"},
    path{"M16 2v4"},
    rect{3000, 4000, 18000, 18000, Some{2000}, None{}},
    path{"M3 10h18"}]

def i.house() -> List<&2, Shape>:
  [path{"M15 21v-8a1 1 0 0 0-1-1h-4a1 1 0 0 0-1 1v8"},
    path{"M3 10a2 2 0 0 1 .709-1.528l7-5.999a2 2 0 0 1 2.582 0l7 5.999A2 2 0 0 1 21 10v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"}]

def i.image() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, Some{2000}},
    circle{9000, 9000, 2000, False{}},
    path{"m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"}]

def i.tag() -> List<&2, Shape>:
  [path{"M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z"},
    circle{7500, 7500, 500, True{}}]

def i.square_round_corner() -> List<&2, Shape>:
  [path{"M21 11a8 8 0 0 0-8-8"},
    path{"M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"}]

def i.ruler() -> List<&2, Shape>:
  [path{"M21.3 15.3a2.4 2.4 0 0 1 0 3.4l-2.6 2.6a2.4 2.4 0 0 1-3.4 0L2.7 8.7a2.41 2.41 0 0 1 0-3.4l2.6-2.6a2.41 2.41 0 0 1 3.4 0Z"},
    path{"m14.5 12.5 2-2"},
    path{"m11.5 9.5 2-2"},
    path{"m8.5 6.5 2-2"},
    path{"m17.5 15.5 2-2"}]

def i.move_horizontal() -> List<&2, Shape>:
  [path{"m18 8 4 4-4 4"},
    path{"M2 12h20"},
    path{"m6 8-4 4 4 4"}]

def i.toggle_right() -> List<&2, Shape>:
  [circle{15000, 12000, 3000, False{}},
    rect{2000, 5000, 20000, 14000, Some{7000}, None{}}]

def i.move() -> List<&2, Shape>:
  [path{"M12 2v20"},
    path{"m15 19-3 3-3-3"},
    path{"m19 9 3 3-3 3"},
    path{"M2 12h20"},
    path{"m5 9-3 3 3 3"},
    path{"m9 5 3-3 3 3"}]

def i.list_ordered() -> List<&2, Shape>:
  [path{"M11 5h10"},
    path{"M11 12h10"},
    path{"M11 19h10"},
    path{"M4 4h1v5"},
    path{"M4 9h2"},
    path{"M6.5 20H3.4c0-1 2.6-1.925 2.6-3.5a1.5 1.5 0 0 0-2.6-1.02"}]

def i.text_wrap() -> List<&2, Shape>:
  [path{"m16 16-3 3 3 3"},
    path{"M3 12h14.5a1 1 0 0 1 0 7H13"},
    path{"M3 19h6"},
    path{"M3 5h18"}]

def i.play() -> List<&2, Shape>:
  [path{"M5 5a2 2 0 0 1 3.008-1.728l11.997 6.998a2 2 0 0 1 .003 3.458l-12 7A2 2 0 0 1 5 19z"}]

def i.mouse_pointer_click() -> List<&2, Shape>:
  [path{"M14 4.1 12 6"},
    path{"m5.1 8-2.9-.8"},
    path{"m6 12-1.9 2"},
    path{"M7.2 2.2 8 5.1"},
    path{"M9.037 9.69a.498.498 0 0 1 .653-.653l11 4.5a.5.5 0 0 1-.074.949l-4.349 1.041a1 1 0 0 0-.74.739l-1.04 4.35a.5.5 0 0 1-.95.074z"}]

def i.chart_column() -> List<&2, Shape>:
  [path{"M3 3v16a2 2 0 0 0 2 2h16"},
    path{"M18 17V9"},
    path{"M13 17V5"},
    path{"M8 17v-3"}]

def i.terminal() -> List<&2, Shape>:
  [path{"M12 19h8"},
    path{"m4 17 6-6-6-6"}]

def i.panel_right() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, None{}},
    path{"M15 3v18"}]

def i.panel_bottom() -> List<&2, Shape>:
  [rect{3000, 3000, 18000, 18000, Some{2000}, None{}},
    path{"M3 15h18"}]

def i.monitor() -> List<&2, Shape>:
  [rect{2000, 3000, 20000, 14000, Some{2000}, None{}},
    path{"M8 21h8"},
    path{"M12 17v4"}]

# Every id, in icons.js's order.
def ids() -> List<&2, String>:
  ["plus",
    "file-text",
    "scale",
    "triangle-alert",
    "circle-check",
    "x",
    "chevron-down",
    "list",
    "code",
    "wand-sparkles",
    "sun",
    "moon",
    "search",
    "panel-left",
    "book-open",
    "lock",
    "minimize-2",
    "maximize-2",
    "minimize",
    "maximize",
    "text",
    "rows-2",
    "columns-2",
    "heading-1",
    "pilcrow",
    "check",
    "arrow-up",
    "shield",
    "github",
    "arrow-down",
    "arrow-left",
    "arrow-right",
    "chevron-up",
    "chevron-left",
    "chevron-right",
    "chevrons-up-down",
    "arrow-up-down",
    "corner-down-left",
    "ellipsis",
    "ellipsis-vertical",
    "trash-2",
    "pencil",
    "copy",
    "external-link",
    "download",
    "upload",
    "refresh-cw",
    "undo-2",
    "redo-2",
    "link",
    "filter",
    "grip-vertical",
    "settings",
    "lock-open",
    "eye",
    "eye-off",
    "info",
    "circle-alert",
    "circle-x",
    "star",
    "bell",
    "folder",
    "user",
    "calendar",
    "house",
    "image",
    "tag",
    "square-round-corner",
    "ruler",
    "move-horizontal",
    "toggle-right",
    "move",
    "list-ordered",
    "text-wrap",
    "play",
    "mouse-pointer-click",
    "chart-column",
    "terminal",
    "panel-right",
    "panel-bottom",
    "monitor"]

# ---------- Lookup ----------

# Ids after "arrow-up"
def find.n1(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.arrow_up()}
    case SCon{Chr{45}, SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SNil{}}}}}}:
      Some{i.arrow_up_down()}
    case _:
      None{}

# Ids after "arrow-"
def find.n2(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SNil{}}}}}:
      Some{i.arrow_down()}
    case SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{102}, SCon{Chr{116}, SNil{}}}}}:
      Some{i.arrow_left()}
    case SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{103}, SCon{Chr{104}, SCon{Chr{116}, SNil{}}}}}}:
      Some{i.arrow_right()}
    case SCon{Chr{117}, SCon{Chr{112}, rest}}:
      find.n1(rest)
    case _:
      None{}

# Ids after "b"
def find.n3(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{101}, SCon{Chr{108}, SCon{Chr{108}, SNil{}}}}:
      Some{i.bell()}
    case SCon{Chr{111}, SCon{Chr{111}, SCon{Chr{107}, SCon{Chr{45}, SCon{Chr{111}, SCon{Chr{112}, SCon{Chr{101}, SCon{Chr{110}, SNil{}}}}}}}}}:
      Some{i.book_open()}
    case _:
      None{}

# Ids after "chevron-"
def find.n4(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SNil{}}}}}:
      Some{i.chevron_down()}
    case SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{102}, SCon{Chr{116}, SNil{}}}}}:
      Some{i.chevron_left()}
    case SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{103}, SCon{Chr{104}, SCon{Chr{116}, SNil{}}}}}}:
      Some{i.chevron_right()}
    case SCon{Chr{117}, SCon{Chr{112}, SNil{}}}:
      Some{i.chevron_up()}
    case _:
      None{}

# Ids after "chevron"
def find.n5(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{45}, rest}:
      find.n4(rest)
    case SCon{Chr{115}, SCon{Chr{45}, SCon{Chr{117}, SCon{Chr{112}, SCon{Chr{45}, SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SNil{}}}}}}}}}}:
      Some{i.chevrons_up_down()}
    case _:
      None{}

# Ids after "che"
def find.n6(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{99}, SCon{Chr{107}, SNil{}}}:
      Some{i.check()}
    case SCon{Chr{118}, SCon{Chr{114}, SCon{Chr{111}, SCon{Chr{110}, rest}}}}:
      find.n5(rest)
    case _:
      None{}

# Ids after "ch"
def find.n7(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{114}, SCon{Chr{116}, SCon{Chr{45}, SCon{Chr{99}, SCon{Chr{111}, SCon{Chr{108}, SCon{Chr{117}, SCon{Chr{109}, SCon{Chr{110}, SNil{}}}}}}}}}}}:
      Some{i.chart_column()}
    case SCon{Chr{101}, rest}:
      find.n6(rest)
    case _:
      None{}

# Ids after "circle-"
def find.n8(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{116}, SNil{}}}}}}:
      Some{i.circle_alert()}
    case SCon{Chr{99}, SCon{Chr{104}, SCon{Chr{101}, SCon{Chr{99}, SCon{Chr{107}, SNil{}}}}}}:
      Some{i.circle_check()}
    case SCon{Chr{120}, SNil{}}:
      Some{i.circle_x()}
    case _:
      None{}

# Ids after "co"
def find.n9(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{100}, SCon{Chr{101}, SNil{}}}:
      Some{i.code()}
    case SCon{Chr{108}, SCon{Chr{117}, SCon{Chr{109}, SCon{Chr{110}, SCon{Chr{115}, SCon{Chr{45}, SCon{Chr{50}, SNil{}}}}}}}}:
      Some{i.columns_2()}
    case SCon{Chr{112}, SCon{Chr{121}, SNil{}}}:
      Some{i.copy()}
    case SCon{Chr{114}, SCon{Chr{110}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{45}, SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SCon{Chr{45}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{102}, SCon{Chr{116}, SNil{}}}}}}}}}}}}}}}:
      Some{i.corner_down_left()}
    case _:
      None{}

# Ids after "c"
def find.n10(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{110}, SCon{Chr{100}, SCon{Chr{97}, SCon{Chr{114}, SNil{}}}}}}}}:
      Some{i.calendar()}
    case SCon{Chr{104}, rest}:
      find.n7(rest)
    case SCon{Chr{105}, SCon{Chr{114}, SCon{Chr{99}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{45}, rest}}}}}}:
      find.n8(rest)
    case SCon{Chr{111}, rest}:
      find.n9(rest)
    case _:
      None{}

# Ids after "ellipsis"
def find.n11(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.ellipsis()}
    case SCon{Chr{45}, SCon{Chr{118}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{116}, SCon{Chr{105}, SCon{Chr{99}, SCon{Chr{97}, SCon{Chr{108}, SNil{}}}}}}}}}}:
      Some{i.ellipsis_vertical()}
    case _:
      None{}

# Ids after "eye"
def find.n12(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.eye()}
    case SCon{Chr{45}, SCon{Chr{111}, SCon{Chr{102}, SCon{Chr{102}, SNil{}}}}}:
      Some{i.eye_off()}
    case _:
      None{}

# Ids after "e"
def find.n13(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{108}, SCon{Chr{108}, SCon{Chr{105}, SCon{Chr{112}, SCon{Chr{115}, SCon{Chr{105}, SCon{Chr{115}, rest}}}}}}}:
      find.n11(rest)
    case SCon{Chr{120}, SCon{Chr{116}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{110}, SCon{Chr{97}, SCon{Chr{108}, SCon{Chr{45}, SCon{Chr{108}, SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{107}, SNil{}}}}}}}}}}}}}:
      Some{i.external_link()}
    case SCon{Chr{121}, SCon{Chr{101}, rest}}:
      find.n12(rest)
    case _:
      None{}

# Ids after "fil"
def find.n14(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{101}, SCon{Chr{45}, SCon{Chr{116}, SCon{Chr{101}, SCon{Chr{120}, SCon{Chr{116}, SNil{}}}}}}}:
      Some{i.file_text()}
    case SCon{Chr{116}, SCon{Chr{101}, SCon{Chr{114}, SNil{}}}}:
      Some{i.filter()}
    case _:
      None{}

# Ids after "f"
def find.n15(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{105}, SCon{Chr{108}, rest}}:
      find.n14(rest)
    case SCon{Chr{111}, SCon{Chr{108}, SCon{Chr{100}, SCon{Chr{101}, SCon{Chr{114}, SNil{}}}}}}:
      Some{i.folder()}
    case _:
      None{}

# Ids after "g"
def find.n16(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{105}, SCon{Chr{116}, SCon{Chr{104}, SCon{Chr{117}, SCon{Chr{98}, SNil{}}}}}}:
      Some{i.github()}
    case SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{112}, SCon{Chr{45}, SCon{Chr{118}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{116}, SCon{Chr{105}, SCon{Chr{99}, SCon{Chr{97}, SCon{Chr{108}, SNil{}}}}}}}}}}}}}:
      Some{i.grip_vertical()}
    case _:
      None{}

# Ids after "h"
def find.n17(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{101}, SCon{Chr{97}, SCon{Chr{100}, SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{103}, SCon{Chr{45}, SCon{Chr{49}, SNil{}}}}}}}}}:
      Some{i.heading_1()}
    case SCon{Chr{111}, SCon{Chr{117}, SCon{Chr{115}, SCon{Chr{101}, SNil{}}}}}:
      Some{i.house()}
    case _:
      None{}

# Ids after "i"
def find.n18(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{109}, SCon{Chr{97}, SCon{Chr{103}, SCon{Chr{101}, SNil{}}}}}:
      Some{i.image()}
    case SCon{Chr{110}, SCon{Chr{102}, SCon{Chr{111}, SNil{}}}}:
      Some{i.info()}
    case _:
      None{}

# Ids after "list"
def find.n19(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.list()}
    case SCon{Chr{45}, SCon{Chr{111}, SCon{Chr{114}, SCon{Chr{100}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{101}, SCon{Chr{100}, SNil{}}}}}}}}}:
      Some{i.list_ordered()}
    case _:
      None{}

# Ids after "li"
def find.n20(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{110}, SCon{Chr{107}, SNil{}}}:
      Some{i.link()}
    case SCon{Chr{115}, SCon{Chr{116}, rest}}:
      find.n19(rest)
    case _:
      None{}

# Ids after "lock"
def find.n21(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.lock()}
    case SCon{Chr{45}, SCon{Chr{111}, SCon{Chr{112}, SCon{Chr{101}, SCon{Chr{110}, SNil{}}}}}}:
      Some{i.lock_open()}
    case _:
      None{}

# Ids after "l"
def find.n22(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{105}, rest}:
      find.n20(rest)
    case SCon{Chr{111}, SCon{Chr{99}, SCon{Chr{107}, rest}}}:
      find.n21(rest)
    case _:
      None{}

# Ids after "maximize"
def find.n23(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.maximize()}
    case SCon{Chr{45}, SCon{Chr{50}, SNil{}}}:
      Some{i.maximize_2()}
    case _:
      None{}

# Ids after "minimize"
def find.n24(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.minimize()}
    case SCon{Chr{45}, SCon{Chr{50}, SNil{}}}:
      Some{i.minimize_2()}
    case _:
      None{}

# Ids after "move"
def find.n25(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.move()}
    case SCon{Chr{45}, SCon{Chr{104}, SCon{Chr{111}, SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{122}, SCon{Chr{111}, SCon{Chr{110}, SCon{Chr{116}, SCon{Chr{97}, SCon{Chr{108}, SNil{}}}}}}}}}}}}:
      Some{i.move_horizontal()}
    case _:
      None{}

# Ids after "mo"
def find.n26(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{110}, SCon{Chr{105}, SCon{Chr{116}, SCon{Chr{111}, SCon{Chr{114}, SNil{}}}}}}:
      Some{i.monitor()}
    case SCon{Chr{111}, SCon{Chr{110}, SNil{}}}:
      Some{i.moon()}
    case SCon{Chr{117}, SCon{Chr{115}, SCon{Chr{101}, SCon{Chr{45}, SCon{Chr{112}, SCon{Chr{111}, SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{116}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{45}, SCon{Chr{99}, SCon{Chr{108}, SCon{Chr{105}, SCon{Chr{99}, SCon{Chr{107}, SNil{}}}}}}}}}}}}}}}}}}:
      Some{i.mouse_pointer_click()}
    case SCon{Chr{118}, SCon{Chr{101}, rest}}:
      find.n25(rest)
    case _:
      None{}

# Ids after "m"
def find.n27(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{120}, SCon{Chr{105}, SCon{Chr{109}, SCon{Chr{105}, SCon{Chr{122}, SCon{Chr{101}, rest}}}}}}}:
      find.n23(rest)
    case SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{105}, SCon{Chr{109}, SCon{Chr{105}, SCon{Chr{122}, SCon{Chr{101}, rest}}}}}}}:
      find.n24(rest)
    case SCon{Chr{111}, rest}:
      find.n26(rest)
    case _:
      None{}

# Ids after "panel-"
def find.n28(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{98}, SCon{Chr{111}, SCon{Chr{116}, SCon{Chr{116}, SCon{Chr{111}, SCon{Chr{109}, SNil{}}}}}}}:
      Some{i.panel_bottom()}
    case SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{102}, SCon{Chr{116}, SNil{}}}}}:
      Some{i.panel_left()}
    case SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{103}, SCon{Chr{104}, SCon{Chr{116}, SNil{}}}}}}:
      Some{i.panel_right()}
    case _:
      None{}

# Ids after "pl"
def find.n29(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{121}, SNil{}}}:
      Some{i.play()}
    case SCon{Chr{117}, SCon{Chr{115}, SNil{}}}:
      Some{i.plus()}
    case _:
      None{}

# Ids after "p"
def find.n30(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{110}, SCon{Chr{101}, SCon{Chr{108}, SCon{Chr{45}, rest}}}}}:
      find.n28(rest)
    case SCon{Chr{101}, SCon{Chr{110}, SCon{Chr{99}, SCon{Chr{105}, SCon{Chr{108}, SNil{}}}}}}:
      Some{i.pencil()}
    case SCon{Chr{105}, SCon{Chr{108}, SCon{Chr{99}, SCon{Chr{114}, SCon{Chr{111}, SCon{Chr{119}, SNil{}}}}}}}:
      Some{i.pilcrow()}
    case SCon{Chr{108}, rest}:
      find.n29(rest)
    case _:
      None{}

# Ids after "re"
def find.n31(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{45}, SCon{Chr{50}, SNil{}}}}}:
      Some{i.redo_2()}
    case SCon{Chr{102}, SCon{Chr{114}, SCon{Chr{101}, SCon{Chr{115}, SCon{Chr{104}, SCon{Chr{45}, SCon{Chr{99}, SCon{Chr{119}, SNil{}}}}}}}}}:
      Some{i.refresh_cw()}
    case _:
      None{}

# Ids after "r"
def find.n32(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{101}, rest}:
      find.n31(rest)
    case SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{115}, SCon{Chr{45}, SCon{Chr{50}, SNil{}}}}}}:
      Some{i.rows_2()}
    case SCon{Chr{117}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{114}, SNil{}}}}}:
      Some{i.ruler()}
    case _:
      None{}

# Ids after "se"
def find.n33(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{114}, SCon{Chr{99}, SCon{Chr{104}, SNil{}}}}}:
      Some{i.search()}
    case SCon{Chr{116}, SCon{Chr{116}, SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{103}, SCon{Chr{115}, SNil{}}}}}}}:
      Some{i.settings()}
    case _:
      None{}

# Ids after "s"
def find.n34(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{99}, SCon{Chr{97}, SCon{Chr{108}, SCon{Chr{101}, SNil{}}}}}:
      Some{i.scale()}
    case SCon{Chr{101}, rest}:
      find.n33(rest)
    case SCon{Chr{104}, SCon{Chr{105}, SCon{Chr{101}, SCon{Chr{108}, SCon{Chr{100}, SNil{}}}}}}:
      Some{i.shield()}
    case SCon{Chr{113}, SCon{Chr{117}, SCon{Chr{97}, SCon{Chr{114}, SCon{Chr{101}, SCon{Chr{45}, SCon{Chr{114}, SCon{Chr{111}, SCon{Chr{117}, SCon{Chr{110}, SCon{Chr{100}, SCon{Chr{45}, SCon{Chr{99}, SCon{Chr{111}, SCon{Chr{114}, SCon{Chr{110}, SCon{Chr{101}, SCon{Chr{114}, SNil{}}}}}}}}}}}}}}}}}}}:
      Some{i.square_round_corner()}
    case SCon{Chr{116}, SCon{Chr{97}, SCon{Chr{114}, SNil{}}}}:
      Some{i.star()}
    case SCon{Chr{117}, SCon{Chr{110}, SNil{}}}:
      Some{i.sun()}
    case _:
      None{}

# Ids after "text"
def find.n35(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SNil{}:
      Some{i.text()}
    case SCon{Chr{45}, SCon{Chr{119}, SCon{Chr{114}, SCon{Chr{97}, SCon{Chr{112}, SNil{}}}}}}:
      Some{i.text_wrap()}
    case _:
      None{}

# Ids after "te"
def find.n36(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{114}, SCon{Chr{109}, SCon{Chr{105}, SCon{Chr{110}, SCon{Chr{97}, SCon{Chr{108}, SNil{}}}}}}}:
      Some{i.terminal()}
    case SCon{Chr{120}, SCon{Chr{116}, rest}}:
      find.n35(rest)
    case _:
      None{}

# Ids after "tr"
def find.n37(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{115}, SCon{Chr{104}, SCon{Chr{45}, SCon{Chr{50}, SNil{}}}}}}:
      Some{i.trash_2()}
    case SCon{Chr{105}, SCon{Chr{97}, SCon{Chr{110}, SCon{Chr{103}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{45}, SCon{Chr{97}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{114}, SCon{Chr{116}, SNil{}}}}}}}}}}}}}:
      Some{i.triangle_alert()}
    case _:
      None{}

# Ids after "t"
def find.n38(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{103}, SNil{}}}:
      Some{i.tag()}
    case SCon{Chr{101}, rest}:
      find.n36(rest)
    case SCon{Chr{111}, SCon{Chr{103}, SCon{Chr{103}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{45}, SCon{Chr{114}, SCon{Chr{105}, SCon{Chr{103}, SCon{Chr{104}, SCon{Chr{116}, SNil{}}}}}}}}}}}}:
      Some{i.toggle_right()}
    case SCon{Chr{114}, rest}:
      find.n37(rest)
    case _:
      None{}

# Ids after "u"
def find.n39(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{110}, SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{45}, SCon{Chr{50}, SNil{}}}}}}:
      Some{i.undo_2()}
    case SCon{Chr{112}, SCon{Chr{108}, SCon{Chr{111}, SCon{Chr{97}, SCon{Chr{100}, SNil{}}}}}}:
      Some{i.upload()}
    case SCon{Chr{115}, SCon{Chr{101}, SCon{Chr{114}, SNil{}}}}:
      Some{i.user()}
    case _:
      None{}

# Ids after nothing read yet
def find.n40(s: String) -> Maybe<&2, List<&2, Shape>>:
  match s:
    case SCon{Chr{97}, SCon{Chr{114}, SCon{Chr{114}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{45}, rest}}}}}}:
      find.n2(rest)
    case SCon{Chr{98}, rest}:
      find.n3(rest)
    case SCon{Chr{99}, rest}:
      find.n10(rest)
    case SCon{Chr{100}, SCon{Chr{111}, SCon{Chr{119}, SCon{Chr{110}, SCon{Chr{108}, SCon{Chr{111}, SCon{Chr{97}, SCon{Chr{100}, SNil{}}}}}}}}}:
      Some{i.download()}
    case SCon{Chr{101}, rest}:
      find.n13(rest)
    case SCon{Chr{102}, rest}:
      find.n15(rest)
    case SCon{Chr{103}, rest}:
      find.n16(rest)
    case SCon{Chr{104}, rest}:
      find.n17(rest)
    case SCon{Chr{105}, rest}:
      find.n18(rest)
    case SCon{Chr{108}, rest}:
      find.n22(rest)
    case SCon{Chr{109}, rest}:
      find.n27(rest)
    case SCon{Chr{112}, rest}:
      find.n30(rest)
    case SCon{Chr{114}, rest}:
      find.n32(rest)
    case SCon{Chr{115}, rest}:
      find.n34(rest)
    case SCon{Chr{116}, rest}:
      find.n38(rest)
    case SCon{Chr{117}, rest}:
      find.n39(rest)
    case SCon{Chr{119}, SCon{Chr{97}, SCon{Chr{110}, SCon{Chr{100}, SCon{Chr{45}, SCon{Chr{115}, SCon{Chr{112}, SCon{Chr{97}, SCon{Chr{114}, SCon{Chr{107}, SCon{Chr{108}, SCon{Chr{101}, SCon{Chr{115}, SNil{}}}}}}}}}}}}}}:
      Some{i.wand_sparkles()}
    case SCon{Chr{120}, SNil{}}:
      Some{i.x()}
    case _:
      None{}

# The shapes of the icon `id` ("plus", "arrow-up"), or None for an id Bend-UI does not have.
def shapes(s: String) -> Maybe<&2, List<&2, Shape>>:
  find.n40(s)
