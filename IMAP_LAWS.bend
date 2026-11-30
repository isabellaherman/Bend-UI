# Laws of the map keyed by U32 (IMAP.bend). The first three hold for every map, key and value; the
# rest are the same facts on maps built the usual way, computed, so a change that breaks one shows here.
import Base
import ./IMAP.bend as IMap

# LAW: after setting a key, reading it gives what was set, whatever the map held before.
law get_after_set:
  for +m: IMap.IMap<&2, U32>
  for +k: U32
  for +v: U32
  for +d: U32
  {IMap.at(U32, d, IMap.set(&2, U32, m, k, v), k) == v : U32}

# LAW: setting a key leaves every other key as it was. Two keys are other when their bits differ
# (`IMap.path`, the 32 bits a key is read as); the checker cannot compute on a U32 it does not know, so
# the hypothesis is said on the bits.
law get_other_after_set:
  for +m: IMap.IMap<&2, U32>
  for +a: U32
  for +b: U32
  for +v: U32
  for +d: U32
  for ne: {IMap.path(a) != IMap.path(b) : List<&2, Bool>}
  {IMap.at(U32, d, IMap.set(&2, U32, m, a, v), b) == IMap.at(U32, d, m, b) : U32}

# LAW: after deleting a key, reading it gives the default.
law get_after_del:
  for +m: IMap.IMap<&2, U32>
  for +k: U32
  for +d: U32
  {IMap.at(U32, d, IMap.del(&2, U32, m, k), k) == d : U32}

# A map with three keys, two of them alike but for their highest bit.
def three() -> IMap.IMap<&2, U32>:
  IMap.set(&2, U32, IMap.set(&2, U32, IMap.set(&2, U32, IMap.new(&2, U32), 5, 50), 2147483653, 60), 9, 90)

# LAW: keys that differ only in their highest bit are two keys.
law high_bit_counts:
  {IMap.at(U32, 0, three(), 5) == 50 : U32}

law high_bit_counts_too:
  {IMap.at(U32, 0, three(), 2147483653) == 60 : U32}

# LAW: a key never set reads as the default, and `find` says it is not there.
law unset_is_default:
  {IMap.at(U32, 7, three(), 6) == 7 : U32}

law unset_is_not_found:
  {IMap.find(U32, three(), 6) == (three(), None{}) : IMap.IMap<&2, U32> & Maybe<&2, U32>}

# LAW: `get` hands the map back beside the value, as Base's Map.get does.
law get_hands_the_map_back:
  {IMap.get(U32, 0, three(), 9) == (three(), 90) : IMap.IMap<&2, U32> & U32}

# LAW: setting a key again replaces its value and does not add a key.
law set_again_replaces:
  {IMap.size(&2, U32, IMap.set(&2, U32, three(), 9, 91)) == (IMap.set(&2, U32, three(), 9, 91), 3) : IMap.IMap<&2, U32> & U32}

# LAW: the order keys are set in does not matter: the map is the same value.
law order_does_not_matter:
  {IMap.set(&2, U32, IMap.set(&2, U32, IMap.new(&2, U32), 9, 90), 5, 50) == IMap.set(&2, U32, IMap.set(&2, U32, IMap.new(&2, U32), 5, 50), 9, 90) : IMap.IMap<&2, U32>}

# LAW: deleting every key gives the empty map back (no empty branches are left).
law del_all_is_new:
  {IMap.del(&2, U32, IMap.del(&2, U32, IMap.set(&2, U32, IMap.set(&2, U32, IMap.new(&2, U32), 9, 90), 5, 50), 9), 5) == IMap.new(&2, U32) : IMap.IMap<&2, U32>}

# LAW: has says yes for a key set and no once it is deleted.
law has_after_set:
  {IMap.has(&2, U32, three(), 2147483653) == (three(), True{}) : IMap.IMap<&2, U32> & Bool}

law has_not_after_del:
  {IMap.has(&2, U32, IMap.del(&2, U32, three(), 5), 5) == (IMap.del(&2, U32, three(), 5), False{}) : IMap.IMap<&2, U32> & Bool}

# LAW: keys lists every key once, lowest bit first.
law keys_lists_each_key:
  {IMap.keys(U32, three()) == [9, 5, 2147483653] : List<&2, U32>}
