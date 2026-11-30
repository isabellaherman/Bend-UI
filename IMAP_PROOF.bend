import Base
import ./IMAP.bend as IMap
import ./IMAP_LAWS.bend as L

# ---------- Lemmas on bit paths ----------

# Whether two paths are as long as each other.
def same_len(p: List<&2, Bool>, q: List<&2, Bool>) -> Bool:
  match p q:
    case Nil{} Nil{}:
      True{}
    case Con{b, +t} Con{c, u}:
      same_len(t, u)
    case _ _:
      False{}

# Empty at True, Unit at False: refutes {False == True}.
law truth:
  for +b: Bool
  Type

def truth(b):
  match b:
    case True{}:
      Empty
    case False{}:
      Unit

law false_not_true:
  for e: {False{} == True{} : Bool}
  Empty

def false_not_true(e):
  %e : truth(_)
  Unit{}

# Anything about reading after a set follows from Empty.
law absurd:
  for +p: List<&2, Bool>
  for +q: List<&2, Bool>
  for +m: IMap.IMap<&2, U32>
  for +v: U32
  for +d: U32
  for e: Empty
  {IMap.at.go(U32, q, IMap.set.go(&2, U32, p, m, v), d) == IMap.at.go(U32, q, m, d) : U32}

def absurd(p, q, m, v, d, e):
  match e:

# Two keys' paths are always as long as each other.
law paths_same_len:
  for +n: Nat
  for +a: U32
  for +b: U32
  {same_len(IMap.path.go(n, a), IMap.path.go(n, b)) == True{} : Bool}

def paths_same_len(n, a, b):
  match n:
    case 0n:
      {==}
    case 1n+k:
      paths_same_len(k, U32.shrn(a, 1n), U32.shrn(b, 1n))

# Reading anything in an empty map gives the default.
law at_emp:
  for +p: List<&2, Bool>
  for +d: U32
  {IMap.at.go(U32, p, IMap.Emp{}, d) == d : U32}

def at_emp(p, d):
  match p:
    case Nil{}:
      {==}
    case Con{b, +t}:
      match b:
        case False{}:
          {==}
        case True{}:
          {==}

# ---------- get after set ----------

law at_set:
  for +p: List<&2, Bool>
  for +m: IMap.IMap<&2, U32>
  for +v: U32
  for +d: U32
  {IMap.at.go(U32, p, IMap.set.go(&2, U32, p, m, v), d) == v : U32}

def at_set(p, m, v, d):
  match p:
    case Nil{}:
      {==}
    case Con{b, +t}:
      match b m:
        case False{} IMap.Br{+lo, +hi}:
          at_set(t, lo, v, d)
        case True{} IMap.Br{+lo, +hi}:
          at_set(t, hi, v, d)
        case False{} IMap.Emp{}:
          at_set(t, IMap.Emp{}, v, d)
        case True{} IMap.Emp{}:
          at_set(t, IMap.Emp{}, v, d)
        case False{} IMap.Val{x}:
          at_set(t, IMap.Emp{}, v, d)
        case True{} IMap.Val{x}:
          at_set(t, IMap.Emp{}, v, d)

def L.get_after_set(m, k, v, d):
  at_set(IMap.path(k), m, v, d)

# ---------- get other after set ----------

# A path different from another is different after the same first bit.
law tail_ne:
  for +c: Bool
  for +t: List<&2, Bool>
  for u: List<&2, Bool>
  for ne: {Con{c, t} != Con{c, u} : List<&2, Bool>}
  {t != u : List<&2, Bool>}

def tail_ne(c, t, u, ne):
  e => ne(Equal.cong(List<&2, Bool>, List<&2, Bool>, x => Con{c, x}, t, u, e))

law at_other:
  for +p: List<&2, Bool>
  for +q: List<&2, Bool>
  for +m: IMap.IMap<&2, U32>
  for +v: U32
  for +d: U32
  for ne: {p != q : List<&2, Bool>}
  for same: {same_len(p, q) == True{} : Bool}
  {IMap.at.go(U32, q, IMap.set.go(&2, U32, p, m, v), d) == IMap.at.go(U32, q, m, d) : U32}

def at_other(p, q, m, v, d, ne, same):
  match p:
    case Nil{}:
      match q:
        case Nil{}:
          absurd(Nil{}, Nil{}, m, v, d, ne({==}))
        case Con{c, +u}:
          absurd(Nil{}, Con{c, u}, m, v, d, false_not_true(same))
    case Con{b, +t}:
      match b:
        case False{}:
          match q:
            case Nil{}:
              absurd(Con{False{}, t}, Nil{}, m, v, d, false_not_true(same))
            case Con{c, +u}:
              match c m:
                case True{} IMap.Br{+lo, +hi}:
                  {==}
                case True{} IMap.Emp{}:
                  at_emp(u, d)
                case True{} IMap.Val{x}:
                  at_emp(u, d)
                case False{} IMap.Br{+lo, +hi}:
                  at_other(t, u, lo, v, d, tail_ne(False{}, t, u, ne), same)
                case False{} IMap.Emp{}:
                  Equal.trans(U32, IMap.at.go(U32, u, IMap.set.go(&2, U32, t, IMap.Emp{}, v), d), IMap.at.go(U32, u, IMap.Emp{}, d), d, at_other(t, u, IMap.Emp{}, v, d, tail_ne(False{}, t, u, ne), same), at_emp(u, d))
                case False{} IMap.Val{x}:
                  Equal.trans(U32, IMap.at.go(U32, u, IMap.set.go(&2, U32, t, IMap.Emp{}, v), d), IMap.at.go(U32, u, IMap.Emp{}, d), d, at_other(t, u, IMap.Emp{}, v, d, tail_ne(False{}, t, u, ne), same), at_emp(u, d))
        case True{}:
          match q:
            case Nil{}:
              absurd(Con{True{}, t}, Nil{}, m, v, d, false_not_true(same))
            case Con{c, +u}:
              match c m:
                case False{} IMap.Br{+lo, +hi}:
                  {==}
                case False{} IMap.Emp{}:
                  at_emp(u, d)
                case False{} IMap.Val{x}:
                  at_emp(u, d)
                case True{} IMap.Br{+lo, +hi}:
                  at_other(t, u, hi, v, d, tail_ne(True{}, t, u, ne), same)
                case True{} IMap.Emp{}:
                  Equal.trans(U32, IMap.at.go(U32, u, IMap.set.go(&2, U32, t, IMap.Emp{}, v), d), IMap.at.go(U32, u, IMap.Emp{}, d), d, at_other(t, u, IMap.Emp{}, v, d, tail_ne(True{}, t, u, ne), same), at_emp(u, d))
                case True{} IMap.Val{x}:
                  Equal.trans(U32, IMap.at.go(U32, u, IMap.set.go(&2, U32, t, IMap.Emp{}, v), d), IMap.at.go(U32, u, IMap.Emp{}, d), d, at_other(t, u, IMap.Emp{}, v, d, tail_ne(True{}, t, u, ne), same), at_emp(u, d))

def L.get_other_after_set(m, a, b, v, d, ne):
  at_other(IMap.path(a), IMap.path(b), m, v, d, ne, paths_same_len(32n, a, b))

# ---------- get after del ----------

# Reading through `br` is reading through the branch it stands for.
law at_br:
  for +b: Bool
  for +t: List<&2, Bool>
  for +x: IMap.IMap<&2, U32>
  for +y: IMap.IMap<&2, U32>
  for +d: U32
  {IMap.at.go(U32, Con{b, t}, IMap.br(&2, U32, x, y), d) == IMap.at.go(U32, Con{b, t}, IMap.Br{x, y}, d) : U32}

def at_br(b, t, x, y, d):
  match b x y:
    case False{} IMap.Emp{} IMap.Emp{}:
      Equal.sym(U32, IMap.at.go(U32, t, IMap.Emp{}, d), d, at_emp(t, d))
    case True{} IMap.Emp{} IMap.Emp{}:
      Equal.sym(U32, IMap.at.go(U32, t, IMap.Emp{}, d), d, at_emp(t, d))
    case False{} IMap.Emp{} IMap.Val{v}:
      {==}
    case True{} IMap.Emp{} IMap.Val{v}:
      {==}
    case False{} IMap.Emp{} IMap.Br{l, h}:
      {==}
    case True{} IMap.Emp{} IMap.Br{l, h}:
      {==}
    case False{} IMap.Val{v} y:
      {==}
    case True{} IMap.Val{v} y:
      {==}
    case False{} IMap.Br{l, h} y:
      {==}
    case True{} IMap.Br{l, h} y:
      {==}

law at_del:
  for +p: List<&2, Bool>
  for +m: IMap.IMap<&2, U32>
  for +d: U32
  {IMap.at.go(U32, p, IMap.del.go(&2, U32, p, m), d) == d : U32}

def at_del(p, m, d):
  match p:
    case Nil{}:
      {==}
    case Con{b, +t}:
      match b m:
        case False{} IMap.Br{+lo, +hi}:
          Equal.trans(U32, IMap.at.go(U32, Con{False{}, t}, IMap.br(&2, U32, IMap.del.go(&2, U32, t, lo), hi), d), IMap.at.go(U32, t, IMap.del.go(&2, U32, t, lo), d), d, at_br(False{}, t, IMap.del.go(&2, U32, t, lo), hi, d), at_del(t, lo, d))
        case True{} IMap.Br{+lo, +hi}:
          Equal.trans(U32, IMap.at.go(U32, Con{True{}, t}, IMap.br(&2, U32, lo, IMap.del.go(&2, U32, t, hi)), d), IMap.at.go(U32, t, IMap.del.go(&2, U32, t, hi), d), d, at_br(True{}, t, lo, IMap.del.go(&2, U32, t, hi), d), at_del(t, hi, d))
        case False{} IMap.Emp{}:
          {==}
        case True{} IMap.Emp{}:
          {==}
        case False{} IMap.Val{x}:
          {==}
        case True{} IMap.Val{x}:
          {==}

def L.get_after_del(m, k, d):
  at_del(IMap.path(k), m, d)

# ---------- Computed ----------

def L.high_bit_counts(): {==}
def L.high_bit_counts_too(): {==}
def L.unset_is_default(): {==}
def L.unset_is_not_found(): {==}
def L.get_hands_the_map_back(): {==}
def L.set_again_replaces(): {==}
def L.order_does_not_matter(): {==}
def L.del_all_is_new(): {==}
def L.has_after_set(): {==}
def L.has_not_after_del(): {==}
def L.keys_lists_each_key(): {==}
