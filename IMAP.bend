# IMap: a persistent map keyed by a U32, for what the native drawer looks up by number (a node's id, a
# part's key, a cached layout). Base's `Map` is keyed by strings only; this one follows its conventions:
# `new`, `set`, `del` give the new map; `get` takes a default and, like `has` and `size`, hands the map
# back beside its answer, so a map whose values are used once (`a` = &1) is never lost.
#
#   m0 = IMap.new(&2, String)
#   m1 = IMap.set(&2, String, m0, 7, "seven")
#   (m2, s) = IMap.get(String, "none", m1, 7)      # s is "seven"
#
# How it is stored: a bit trie. A key is read as its 32 bits, the lowest first (`path`); each bit picks
# the low or the high branch, and the value sits where the 32 bits end. So every key costs the same 32
# steps, two maps holding the same keys have the same shape whatever order they were set in, and a
# `set` copies only the 32 nodes on its key's path: the rest is shared with the map before it.
#
# Limits now:
# - `size` walks the whole map. `keys` gives them in bit order (lowest bit first), not by value.

import Base

type IMap<a, -V: Kind(a)> is Kind(a):
  Emp{}
  Val{val: V}
  Br{lo: IMap<a, V>, hi: IMap<a, V>}

# A key's 32 bits, the lowest first.
def path.go(n: Nat, +k: U32) -> List<&2, Bool>:
  match n:
    case 0n:
      Nil{}
    case 1n+p:
      U32.is_eq((k .&. 1 : U32), 1) <> path.go(p, U32.shrn(k, 1n))

def path(+k: U32) -> List<&2, Bool>:
  path.go(32n, k)

def new(a, -V: Kind(a)) -> IMap<a, V>:
  Emp{}

# ---------- Set ----------

# Where a branch was missing, a new one with the value at the end of the rest of the path.
def set.go(a, -V: Kind(a), p: List<&2, Bool>, m: IMap<a, V>, x: V) -> IMap<a, V>:
  match p:
    case Nil{}:
      Val{x}
    case Con{b, t}:
      match b m:
        case False{} Br{lo, hi}:
          Br{set.go(a, V, t, lo, x), hi}
        case True{} Br{lo, hi}:
          Br{lo, set.go(a, V, t, hi, x)}
        case False{} _:
          Br{set.go(a, V, t, Emp{}, x), Emp{}}
        case True{} _:
          Br{Emp{}, set.go(a, V, t, Emp{}, x)}

# The map with `key` bound to `x`, replacing what it held.
def set(a, -V: Kind(a), m: IMap<a, V>, +key: U32, x: V) -> IMap<a, V>:
  set.go(a, V, path(key), m, x)

# ---------- Read ----------

def at.go(-V: Data, p: List<&2, Bool>, +m: IMap<&2, V>, +d: V) -> V:
  match p:
    case Nil{}:
      match m:
        case Val{v}:
          v
        case _:
          d
    case Con{b, t}:
      match b m:
        case False{} Br{lo, hi}:
          at.go(V, t, lo, d)
        case True{} Br{lo, hi}:
          at.go(V, t, hi, d)
        case _ _:
          d

# The value of `key`, or `d` when the map has none. For a map that is reused (`+m`), this is `get`
# without handing the map back.
def at(-V: Data, +d: V, +m: IMap<&2, V>, +key: U32) -> V:
  at.go(V, path(key), m, d)

# The value of `key`, or `d`, beside the map (Base's `Map.get`).
def get(-V: Data, +d: V, +m: IMap<&2, V>, +key: U32) -> IMap<&2, V> & V:
  (m, at(V, d, m, key))

def find.go(-V: Data, p: List<&2, Bool>, +m: IMap<&2, V>) -> Maybe<&2, V>:
  match p:
    case Nil{}:
      match m:
        case Val{v}:
          Some{v}
        case _:
          None{}
    case Con{b, t}:
      match b m:
        case False{} Br{lo, hi}:
          find.go(V, t, lo)
        case True{} Br{lo, hi}:
          find.go(V, t, hi)
        case _ _:
          None{}

# The value of `key` if the map has one, beside the map: for values with no natural default.
def find(-V: Data, +m: IMap<&2, V>, +key: U32) -> IMap<&2, V> & Maybe<&2, V>:
  (m, find.go(V, path(key), m))

def has.end(a, -V: Kind(a), m: IMap<a, V>) -> IMap<a, V> & Bool:
  match m:
    case Val{v}:
      (Val{v}, True{})
    case Emp{}:
      (Emp{}, False{})
    case Br{lo, hi}:
      (Br{lo, hi}, False{})

def has.lo(a, -V: Kind(a), hi: IMap<a, V>, r: IMap<a, V> & Bool) -> IMap<a, V> & Bool:
  (lo, yes) = r
  (Br{lo, hi}, yes)

def has.hi(a, -V: Kind(a), lo: IMap<a, V>, r: IMap<a, V> & Bool) -> IMap<a, V> & Bool:
  (hi, yes) = r
  (Br{lo, hi}, yes)

def has.go(a, -V: Kind(a), p: List<&2, Bool>, m: IMap<a, V>) -> IMap<a, V> & Bool:
  match p:
    case Nil{}:
      has.end(a, V, m)
    case Con{b, t}:
      match b m:
        case False{} Br{lo, hi}:
          has.lo(a, V, hi, has.go(a, V, t, lo))
        case True{} Br{lo, hi}:
          has.hi(a, V, lo, has.go(a, V, t, hi))
        case _ Emp{}:
          (Emp{}, False{})
        case _ Val{v}:
          (Val{v}, False{})

# Whether the map holds `key`, beside the map.
def has(a, -V: Kind(a), m: IMap<a, V>, +key: U32) -> IMap<a, V> & Bool:
  has.go(a, V, path(key), m)

# ---------- Delete ----------

# A branch, or nothing when both its sides are empty, so a deleted key leaves no empty branches behind.
def br(a, -V: Kind(a), lo: IMap<a, V>, hi: IMap<a, V>) -> IMap<a, V>:
  match lo hi:
    case Emp{} Emp{}:
      Emp{}
    case lo hi:
      Br{lo, hi}

def del.go(a, -V: Kind(a), p: List<&2, Bool>, m: IMap<a, V>) -> IMap<a, V>:
  match p:
    case Nil{}:
      Emp{}
    case Con{b, t}:
      match b m:
        case False{} Br{lo, hi}:
          br(a, V, del.go(a, V, t, lo), hi)
        case True{} Br{lo, hi}:
          br(a, V, lo, del.go(a, V, t, hi))
        case _ m:
          m

# The map without `key`. A key it does not hold leaves it as it was.
def del(a, -V: Kind(a), m: IMap<a, V>, +key: U32) -> IMap<a, V>:
  del.go(a, V, path(key), m)

# ---------- Whole map ----------

def size.lo(a, -V: Kind(a), r: IMap<a, V> & U32, s: IMap<a, V> & U32) -> IMap<a, V> & U32:
  (lo, n) = r
  (hi, k) = s
  (Br{lo, hi}, (n + k : U32))

def size.go(a, -V: Kind(a), m: IMap<a, V>) -> IMap<a, V> & U32:
  match m:
    case Emp{}:
      (Emp{}, 0)
    case Val{v}:
      (Val{v}, 1)
    case Br{lo, hi}:
      size.lo(a, V, size.go(a, V, lo), size.go(a, V, hi))

# How many keys the map holds, beside the map. It walks every branch.
def size(a, -V: Kind(a), m: IMap<a, V>) -> IMap<a, V> & U32:
  size.go(a, V, m)

def keys.go(-V: Data, +m: IMap<&2, V>, +k: U32, +bit: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match m:
    case Emp{}:
      acc
    case Val{v}:
      k <> acc
    case Br{lo, hi}:
      keys.go(V, lo, k, (bit * 2 : U32), keys.go(V, hi, (k + bit : U32), (bit * 2 : U32), acc))

# Every key the map holds, in bit order (lowest bit first).
def keys(-V: Data, +m: IMap<&2, V>) -> List<&2, U32>:
  keys.go(V, m, 0, 1, Nil{})
