# Native: Bend-UI in a window Bend opens, with no browser. This is the native side's page of samples,
# as docs/ is the web side's. Today it shows text: one line at each text size of TOKENS.bend, in the
# token colors, with a rule under each line as wide as FONT.bend says the line is.
#
#   bend NATIVE.bend -o native && ./native            opens the window (Esc or the close button quits)
#   ./native shot.bmp                                 writes the same frame to a picture and quits
#
# The second form is how a frame is checked without a screen.

import Base
import ./TOKENS.bend as T
import ./PAINT.bend as Paint
import ./FONT.bend as Font

def frame_w() -> U32:
  760

def frame_h() -> U32:
  600

type Row is Data:
  Row{size: U32, label: String, sample: String}

def samples() -> List<Row>:
  [Row{T.text_xs(), "TEXT_XS 11", "The quick brown fox jumps over the lazy dog 0123456789"},
    Row{T.text_sm(), "TEXT_SM 12", "The quick brown fox jumps over the lazy dog 0123456789"},
    Row{T.text_md(), "TEXT_MD 13", "The quick brown fox jumps over the lazy dog 0123456789"},
    Row{T.text_lg(), "TEXT_LG 15", "The quick brown fox jumps over the lazy dog 0123456789"},
    Row{T.text_xl(), "TEXT_XL 18", "The quick brown fox jumps over the lazy dog"},
    Row{T.text_2xl(), "TEXT_2XL 24", "The quick brown fox 0123456789"},
    Row{T.text_display(), "TEXT_DISPLAY 56", "Bend-UI 1.1"},
    Row{T.text_lg(), "NOT IN THE FONT YET", "Can you read this? Yes: (mostly)! \"Quoted\"; 5 * 3 = 15"}]

# Where the row after one of this size starts.
def after(y: F32, sz: F32) -> F32:
  (y + U32.to_f32(T.text_sm()) * 1.5 + sz * 1.16 + 22.0 : F32)

# A row: its name, the sample at the row's size, and a rule as wide as the sample measures.
def row(+x: F32, +y: F32, +sz: F32, label: String, +sample: String, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  +top = (y + U32.to_f32(T.text_sm()) * 1.5 : F32)
  +rule = (top + sz * 1.16 : F32)
  named = Font.put(x, y, U32.to_f32(T.text_sm()), Paint.hex(T.color_text_3()), label, segs)
  shown = Font.put(x, top, sz, Paint.hex(T.color_text()), sample, named)
  Paint.Seg{x, rule, (x + Font.width(sample, sz) : F32), rule, 0.5, Paint.hex(T.color_accent())} <> shown

def rows(rs: List<Row>, +x: F32, +y: F32, segs: List<&2, Paint.Seg>) -> List<&2, Paint.Seg>:
  match rs:
    case Nil{}:
      segs
    case Con{Row{size, label, sample}, rest}:
      +sz = U32.to_f32(size)
      rows(rest, x, after(y, sz), row(x, y, sz, label, sample, segs))

def frame() -> Image:
  Paint.image(frame_w(), frame_h(), Paint.hex(T.color_bg()),
    rows(samples(), U32.to_f32(T.space_6()), U32.to_f32(T.space_6()), Nil{}))

# ---------- The window ----------

def view(s: U32) -> U32 & Image:
  (s, frame())

def event(e: Event, n: U32) -> Maybe<U32>:
  match e:
    case Key{27, True{}}:
      None{}
    case Close{}:
      None{}
    case _:
      Some{n}

def events(es: List<Event>, n: U32) -> Maybe<U32>:
  match es:
    case []:
      Some{n}
    case e <> rest:
      Maybe.bind(&1, U32, U32, event(e, n), m => events(rest, m))

def tick(es: List<Event>, n: U32) -> IO(Maybe<U32>):
  IO.pure(Maybe<U32>, events(es, n))

# ---------- The picture ----------

# The color of the pixel (x, y) of a square of an Image whose half side is `half`: `right` and `down`
# say which quarter holds it.
def at(img: Image, right: Bool, down: Bool, +half: U32, +x: U32, +y: U32) -> U32:
  match img right down:
    case Pix{c} _ _:
      c
    case Qua{tl, tr, bl, br} False{} False{}:
      at(tl, (x >= half / 2 : U32), (y >= half / 2 : U32), (half / 2 : U32), x, y)
    case Qua{tl, tr, bl, br} True{} False{}:
      at(tr, (x - half >= half / 2 : U32), (y >= half / 2 : U32), (half / 2 : U32), (x - half : U32), y)
    case Qua{tl, tr, bl, br} False{} True{}:
      at(bl, (x >= half / 2 : U32), (y - half >= half / 2 : U32), (half / 2 : U32), x, (y - half : U32))
    case Qua{tl, tr, bl, br} True{} True{}:
      at(br, (x - half >= half / 2 : U32), (y - half >= half / 2 : U32), (half / 2 : U32), (x - half : U32), (y - half : U32))

def le32(+n: U32) -> List<&2, U32>:
  [(n .&. 255 : U32), (U32.shrn(n, 8n) .&. 255 : U32), (U32.shrn(n, 16n) .&. 255 : U32), (U32.shrn(n, 24n) .&. 255 : U32)]

def cat(xs: List<&2, U32>, ys: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(rest, ys)

# The pixels as a BMP stores them: the bottom row first, blue, green, red. `p` counts the pixels
# still to write, from the last one of the file back to the first.
def pixels(fuel: Nat, +img: Image, +half: U32, +w: U32, +h: U32, p: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match fuel:
    case 0n:
      acc
    case 1n+f:
      +i = (p - 1 : U32)
      +x = (i % w : U32)
      +y = (h - 1 - i / w : U32)
      +c = at(img, (x >= half : U32), (y >= half : U32), half, x, y)
      pixels(f, img, half, w, h, i,
        (c .&. 255 : U32) <> (U32.shrn(c, 8n) .&. 255 : U32) <> (U32.shrn(c, 16n) .&. 255 : U32) <> acc)

# A 24-bit BMP of a w by h frame. The width must be a multiple of 4 (a BMP row is padded to that).
def bmp(+w: U32, +h: U32, img: Image) -> List<&2, U32>:
  +size = (w * h * 3 : U32)
  +half = U32.shln(8, Paint.doublings(16n, U32.max(w, h), 16))
  cat([66, 77], cat(le32((size + 54 : U32)), cat(le32(0), cat(le32(54), cat(le32(40), cat(le32(w), cat(le32(h),
    cat([1, 0, 24, 0], cat(le32(0), cat(le32(size), cat(le32(2835), cat(le32(2835), cat(le32(0), cat(le32(0),
      pixels(U32.to_nat((w * h : U32)), img, half, w, h, (w * h : U32), Nil{})))))))))))))))

def close(done: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  (file, res) = done
  File.close(file)

def shot(path: String) -> IO(Unit):
  do IO<Unit>:
    file : File <- IO.try(File, File.open(path, "w"))
    done : File & Result<&1, &1, U32 & String, Unit> <- File.write_bytes(file, bmp(frame_w(), frame_h(), frame()))
    close(done)

# ---------- Start ----------

def start.to(rest: List<String>) -> IO(Unit):
  match rest:
    case Nil{}:
      App.run(~U32, ~App{view, tick}, "Bend-UI native", frame_w(), frame_h(), 0)
    case Con{path, more}:
      shot(path)

def start(args: List<String>) -> IO(Unit):
  match args:
    case Nil{}:
      App.run(~U32, ~App{view, tick}, "Bend-UI native", frame_w(), frame_h(), 0)
    case Con{program, rest}:
      start.to(rest)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    start(args)
