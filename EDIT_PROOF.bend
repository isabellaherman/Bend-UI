# Proofs of EDIT_LAWS.bend: every law is about fixed values, so each proof is the checker computing
# both sides.
import Base
import ./EDIT_LAWS.bend as L

def L.empty_text_stays_put(): {==}
def L.insert_into_empty(): {==}
def L.ends_change_nothing(): {==}
def L.insert_replaces_the_selection(): {==}
def L.erase_takes_the_selection(): {==}
def L.arrows_collapse_to_the_edge(): {==}
def L.shift_extends(): {==}
def L.select_all(): {==}
def L.accent_is_one_stop(): {==}
def L.alt_moves_by_word(): {==}
def L.alt_erase_by_word(): {==}
def L.double_click_selects_a_word(): {==}
def L.comma_joins_digits_only(): {==}
def L.triple_click_and_word_drag(): {==}
def L.line_ends_at_a_soft_break(): {==}
def L.erase_to_line_start(): {==}
def L.up_down_keep_the_goal(): {==}
def L.cmd_up_down_go_to_the_ends(): {==}
def L.one_line_refuses_a_newline(): {==}
def L.words_step_by_clusters(): {==}
def L.shift_click_keeps_the_far_end(): {==}
def L.every_op_lands_on_a_stop(): {==}
