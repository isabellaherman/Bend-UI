# Proofs of STAGE_LAWS.bend: every law plays a fixed script on a fixed screen, so each proof is the
# checker playing it on both sides.
import Base
import ./STAGE_LAWS.bend as L

def L.click_needs_down_and_up_on_the_same_node(): {==}
def L.drag_off_cancels(): {==}
def L.a_layer_covers_what_is_behind_it(): {==}
def L.only_the_main_button_clicks(): {==}
def L.double_click_timing(): {==}
def L.hover_follows_the_pointer(): {==}
def L.tab_order_wraps(): {==}
def L.mouse_focus_is_not_shown(): {==}
def L.return_and_space_click(): {==}
def L.typed_text_gives_the_whole_value(): {==}
def L.one_line_return_commits(): {==}
def L.send_field_return_rules(): {==}
def L.plain_field_return_inserts(): {==}
def L.key_down_reaches_around(): {==}
def L.clicks_select_in_a_field(): {==}
def L.scroll_chains_at_an_end(): {==}
def L.stick_scroll_sticks_and_unsticks(): {==}
def L.modifiers_cleared_on_focus_loss(): {==}
def L.clicks_bubble_by_ancestry(): {==}
def L.tab_scrolls_the_focus_into_view(): {==}
def L.typing_reaches_a_field_out_of_view(): {==}
def L.home_and_end_are_exact(): {==}
def L.wheel_fractions_add_up(): {==}
def L.space_clicks_on_the_way_up(): {==}
def L.refused_edits_do_not_drift(): {==}
def L.the_caret_line_of_a_tall_field_shows(): {==}
def L.a_refused_edit_puts_the_caret_back(): {==}
def L.small_wheel_steps_add_up(): {==}
def L.cmd_return_does_not_click_a_button(): {==}
def L.to_end_sticks_until_scrolled_away(): {==}
def L.to_end_of_no_scroll_does_nothing(): {==}
def L.scaled_click_hits_the_same(): {==}
def L.scaled_hover_is_the_same(): {==}
def L.scaled_wheel_scrolls_points(): {==}
def L.scaled_wheel_keeps_the_remainder(): {==}
def L.scale_one_changes_no_event(): {==}
def L.scaled_hover_patch_is_ink_times_scale(): {==}
def L.tab_stays_in_a_full_window_layer(): {==}
def L.tab_skips_what_a_layer_covers(): {==}
def L.layers_closing_and_opening_move_the_focus(): {==}
def L.focus_on_a_field_that_just_appeared_takes_text(): {==}
def L.place_read_then_set_is_the_identity(): {==}
def L.place_on_changed_content_lands_on_the_same_row(): {==}
def L.place_for_no_scroll_is_dropped(): {==}
def L.control_click_is_a_secondary_click(): {==}
def L.paste_key_is_followed_by_the_clipboard(): {==}
def L.which_keys_paste(): {==}
def L.paste_inserts_in_the_focused_field(): {==}
def L.copy_and_cut_keep_the_selection(): {==}
def L.copy_and_cut_need_a_selection_and_cmd(): {==}
def L.app_copy_waits_for_the_clipboard(): {==}
