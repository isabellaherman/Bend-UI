# Proofs of FACE_LAWS.bend: each law is computed on the law fonts, so reflexivity proves it.
import Base
import ./FACE.bend as Face
import ./FACE_LAWS.bend as L

def L.faces_by_weight(): {==}
def L.advance_rounds_down(): {==}
def L.advance_rounds_up(): {==}
def L.width_sums(): {==}
def L.ascent_descent(): {==}
def L.line_px_rounds(): {==}
def L.has_maps(): {==}
def L.no_room(): {==}
def L.tab_is_a_space(): {==}
def L.spaces(): {==}
def L.replacement_fffd(): {==}
def L.replacement_box(): {==}
def L.pens_of_a_run(): {==}
def L.pens_left_of_zero(): {==}
def L.pens_with_space(): {==}
def L.lift_by_color(): {==}
def L.run_is_one_item(): {==}
def L.run_fills_the_cache(): {==}
def L.controls_no_room(): {==}
def L.ground_lift(): {==}
def L.emoji_skin_tone(): {==}
def L.emoji_zwj_family(): {==}
def L.emoji_flag(): {==}
def L.emoji_keycap(): {==}
def L.joins_rules(): {==}
def L.composed_e_acute(): {==}
def L.composed_is_glyph_5(): {==}
def L.mark_centered(): {==}
def L.compose_table(): {==}
def L.warm_at_quarter(): {==}
def L.warm_past_limits(): {==}
def L.a_missing_character_measures_as_the_mono_glyph(): {==}
def L.a_missing_character_draws_the_mono_glyph(): {==}
def L.a_character_in_neither_font_is_the_box(): {==}
def L.covered_text_is_unchanged_by_the_fallback(): {==}
