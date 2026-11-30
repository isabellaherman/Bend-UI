# Proofs of TTF_LAWS.bend: each law is computed on its small hand-made table, so reflexivity proves it,
# but past_the_end_is_zero, which holds for every offset and is proven by its hypothesis.
import Base
import ./TTF.bend as TTF
import ./TTF_LAWS.bend as L

def L.past_the_end_is_zero(b, top, n, i, e):
  %Equal.sym(Bool, U32.is_lt(i, n), False{}, e) : {TTF.u8.at(_, b, top, i) == 0 : U32}
  {==}

def L.u16_is_big_endian(): {==}
def L.u32_crosses_words(): {==}
def L.past_the_end_in_padding(): {==}
def L.past_the_end_far(): {==}
def L.s16_negative(): {==}
def L.s16_positive(): {==}
def L.s8_negative(): {==}
def L.half_rounds_down(): {==}
def L.over14_rounds(): {==}
def L.over14_rounds_negative(): {==}
def L.table_found_first(): {==}
def L.table_found_last(): {==}
def L.table_missing_is_zero(): {==}
def L.cmap4_by_delta(): {==}
def L.cmap4_by_delta_last(): {==}
def L.cmap4_by_array(): {==}
def L.cmap4_by_array_last(): {==}
def L.cmap4_array_zero_is_unmapped(): {==}
def L.cmap4_gap_is_unmapped(): {==}
def L.cmap4_glyph_past_count_is_unmapped(): {==}
def L.cmap4_ffff_is_unmapped(): {==}
def L.cmap12_past_the_first_plane(): {==}
def L.cmap12_first_of_group(): {==}
def L.cmap12_outside_group(): {==}
def L.load_refuses_empty(): {==}
def L.load_refuses_one_byte(): {==}
def L.load_refuses_no_tables(): {==}
def L.load_accepts_tiny(): {==}
def L.load_refuses_wrong_magic(): {==}
def L.load_refuses_table_past_end(): {==}
def L.load_refuses_fvar(): {==}
def L.tiny_metrics(): {==}
def L.tiny_lookup(): {==}
def L.tiny_glyph_id(): {==}
def L.tiny_char_advance_space(): {==}
def L.tiny_has(): {==}
def L.tiny_missing(): {==}
def L.tiny_advance_past_metrics(): {==}
def L.tiny_simple(): {==}
def L.long_loca_same_as_short(): {==}
def L.long_loca_simple(): {==}
def L.composite_offset(): {==}
def L.composite_scaled(): {==}
def L.composite_two_by_two(): {==}
def L.composite_nested(): {==}
def L.composite_point_matched_at_origin(): {==}
def L.empty_glyph(): {==}
def L.glyph_past_count_is_empty(): {==}
def L.bbox_is_read(): {==}
def L.flags_repeat(): {==}
def L.flags_stop_after_repeat(): {==}
def L.points_bounded_by_bytes(): {==}
def L.all_control_points(): {==}
def L.starts_at_last_on_curve(): {==}
