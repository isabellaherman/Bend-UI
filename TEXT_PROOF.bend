# Proofs of TEXT_LAWS.bend. Every law is about concrete texts, so each proof is the checker
# computing both sides.
import Base
import ./TEXT_LAWS.bend as L

def L.save_measures_32(): {==}
def L.min_and_max_content(): {==}
def L.wrap_breaks_at_spaces(): {==}
def L.hanging_spaces_take_no_room(): {==}
def L.wrap_keeps_a_long_word(): {==}
def L.break_any_splits_a_long_word(): {==}
def L.wrap_collapses_spaces_and_newlines(): {==}
def L.tab_folds_to_a_space(): {==}
def L.pre_keeps_spaces(): {==}
def L.pre_wrap_keeps_spaces_and_wraps(): {==}
def L.nowrap_is_one_line(): {==}
def L.pre_wrap_breaks_after_kept_spaces(): {==}
def L.tab_moves_to_the_next_stop(): {==}
def L.one_line_field_shows_a_newline_as_a_space(): {==}
def L.pre_wrap_drops_a_last_empty_line(): {==}
def L.a_field_keeps_a_last_empty_line(): {==}
def L.white_space_alone_has_no_line(): {==}
def L.pre_counts_trailing_spaces(): {==}
def L.pre_wrap_tab_stops_from_the_line_box(): {==}
def L.empty_text_has_no_height(): {==}
def L.ellipsis_cuts_and_appends(): {==}
def L.ellipsis_leaves_what_fits(): {==}
def L.ellipsis_is_one_line(): {==}
def L.ellipsis_after_a_leading_newline(): {==}
def L.click_on_the_ellipsis(): {==}
def L.height_is_whole_lines(): {==}
def L.caret_on_second_line(): {==}
def L.click_on_second_line(): {==}
def L.caret_affinity_at_a_soft_break(): {==}
def L.click_past_line_end_leans_back(): {==}
def L.click_past_line_end(): {==}
def L.click_below_the_text(): {==}
def L.click_rounds_to_nearest(): {==}
def L.joined_characters_take_no_room(): {==}
def L.no_break_inside_a_cluster(): {==}
def L.ellipsis_keeps_a_cluster_whole(): {==}
def L.the_caret_steps_over_a_cluster(): {==}
def L.no_room_is_not_a_break(): {==}
def L.a_zwj_sequence_is_one_step(): {==}
def L.a_variation_selector_sticks_to_its_base(): {==}
def L.a_pad_is_room_around_its_run(): {==}
def L.a_pad_breaks_with_its_run(): {==}
def L.pre_wrap_any_keeps_lines_and_spaces(): {==}
def L.pre_wrap_any_breaks_a_long_word(): {==}
def L.pre_wrap_any_keeps_clusters(): {==}
def L.pre_wrap_any_min_and_max_content(): {==}
