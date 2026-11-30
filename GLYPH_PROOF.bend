# Proofs of GLYPH_LAWS.bend: each law is computed on its small shapes, so reflexivity proves it.
import Base
import ./GLYPH.bend as Glyph
import ./GLYPH_LAWS.bend as L

def L.full_and_empty(): {==}
def L.half_across(): {==}
def L.half_down(): {==}
def L.quarter(): {==}
def L.diagonal_half(): {==}
def L.overlap_counts_once(): {==}
def L.overlap_partial_counts_once(): {==}
def L.overlap_union(): {==}
def L.hole_takes_away(): {==}
def L.flat_counts(): {==}
def L.masks_keep_the_contract(): {==}
def L.fill_refuses_past_limits(): {==}
def L.keep_refuses_non_keys(): {==}
def L.row_packing(): {==}
def L.mask_whole_pixel(): {==}
def L.mask_half_pixel(): {==}
def L.mask_empty(): {==}
def L.key_layout(): {==}
def L.keeps_limits(): {==}
def L.keep_then_find(): {==}
def L.full_cache_empties(): {==}
def L.get_twice(): {==}
