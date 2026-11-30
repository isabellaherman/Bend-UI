# Shot: a frame as a picture file, to check a native frame without a screen. `bmp` gives the bytes of
# a 24-bit BMP of a w by h frame (the Image a Bend window shows, as PAINT.bend makes it); `save` writes
# them to a file. `sips -s format png shot.bmp --out shot.png` turns it into a PNG.
#
# Limits: it reads every pixel through the quadtree and builds the whole file as a list in memory, so
# it is for checks and samples, not for every frame.

import Base
import ./PAINT.bend as Paint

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

# Half the side of the square `Paint.frame` and `Paint.image` paint for a w by h frame.
def half_of(+w: U32, +h: U32) -> U32:
  U32.shln(8, Paint.doublings(16n, U32.max(w, h), 16))

# The color of the pixel (x, y) of a w by h frame.
def pixel(+img: Image, +w: U32, +h: U32, +x: U32, +y: U32) -> U32:
  +half = half_of(w, h)
  at(img, (x >= half : U32), (y >= half : U32), half, x, y)

def le32(+n: U32) -> List<&2, U32>:
  [(n .&. 255 : U32), (U32.shrn(n, 8n) .&. 255 : U32), (U32.shrn(n, 16n) .&. 255 : U32), (U32.shrn(n, 24n) .&. 255 : U32)]

def cat(xs: List<&2, U32>, ys: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}:
      ys
    case Con{x, rest}:
      x <> cat(rest, ys)

def zeros(n: Nat, acc: List<&2, U32>) -> List<&2, U32>:
  match n:
    case 0n:
      acc
    case 1n+m:
      zeros(m, 0 <> acc)

# One row as a BMP stores it (blue, green, red per pixel), in front of acc. `x` counts the pixels still
# to write, from the row's last one back to its first.
def row(fuel: Nat, +img: Image, +half: U32, +y: U32, x: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match fuel:
    case 0n:
      acc
    case 1n+f:
      +i = (x - 1 : U32)
      +c = at(img, (i >= half : U32), (y >= half : U32), half, i, y)
      row(f, img, half, y, i, (c .&. 255 : U32) <> (U32.shrn(c, 8n) .&. 255 : U32) <> (U32.shrn(c, 16n) .&. 255 : U32) <> acc)

# The rows from y up, each padded to a multiple of 4 bytes, the top row last (a BMP starts with the
# bottom row).
def rows(fuel: Nat, +img: Image, +half: U32, +w: U32, +pad: Nat, +y: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match fuel:
    case 0n:
      acc
    case 1n+f:
      rows(f, img, half, w, pad, (y + 1 : U32), row(U32.to_nat(w), img, half, y, w, zeros(pad, acc)))

# A 24-bit BMP of a w by h frame, any width.
def bmp(+w: U32, +h: U32, img: Image) -> List<&2, U32>:
  +pad = ((4 - ((w * 3) .&. 3)) .&. 3 : U32)
  +size = ((w * 3 + pad) * h : U32)
  cat([66, 77], cat(le32((size + 54 : U32)), cat(le32(0), cat(le32(54), cat(le32(40), cat(le32(w), cat(le32(h),
    cat([1, 0, 24, 0], cat(le32(0), cat(le32(size), cat(le32(2835), cat(le32(2835), cat(le32(0), cat(le32(0),
      rows(U32.to_nat(h), img, half_of(w, h), w, U32.to_nat(pad), 0, Nil{})))))))))))))))

def close(done: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  (file, res) = done
  File.close(file)

# Writes the frame to path as a BMP.
def save(path: String, +w: U32, +h: U32, img: Image) -> IO(Unit):
  do IO<Unit>:
    file : File <- IO.try(File, File.open(path, "w"))
    done : File & Result<&1, &1, U32 & String, Unit> <- File.write_bytes(file, bmp(w, h, img))
    close(done)
