package game

import "core:math"
import "core:strings"
import rl "vendor:raylib"

CONTROLS_ORIGIN :: rl.Vector2{1, VIRTUAL_HEIGHT - 14}
ENTER_HOLD_INITIAL_DELAY :: 0.35
ENTER_HOLD_REPEAT_DELAY :: 0.08

ControlsState :: struct {
	selected_card_index:  i32,
	enter_repeat_timer:   f32,
	gameplay_focus:       ControlGameplayFocus,
	market_element_index: i32,
	traits_element_index: i32,
}

ControlGameplayFocus :: enum {
	QUEUE,
	BEGIN_BUTTON,
}

ControlLine :: struct {
	icon: ^rl.Texture,
	text: string,
}

/*
	-----------------------------------
		    GAMEPLAY Controls
	-----------------------------------
*/

draw_gameplay_controls :: proc(game_state: ^GameState) {
	is_card_selected :=
		game_state.controls.selected_card_index > -1 &&
		game_state.controls.selected_card_index < i32(len(game_state.queue.selected))

	lines: [5]ControlLine = {
		{&delete_icon_texture, "discard card"},
		{&shift_icon_texture, "move card"},
		{&space_icon_texture, "change focus"},
		{&up_down_icon_texture, "cycle cards"},
		{&enter_icon_texture, "unselect card" if is_card_selected else "select card"},
	}

	for line, i in lines {
		rl.DrawTextureEx(
			line.icon^,
			{CONTROLS_ORIGIN.x, CONTROLS_ORIGIN.y - f32(13 * i)},
			0,
			1,
			COLOR_PEACH,
		)

		raw_text := strings.clone_to_cstring(line.text, context.temp_allocator)
		text_size := rl.MeasureTextEx(tiny5_font, raw_text, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw_text,
			{
				math.round(CONTROLS_ORIGIN.x + 15), // + 47 - text_size.x,
				CONTROLS_ORIGIN.y - f32(13 * i) + 2,
			},
			9,
			0,
			COLOR_CHARTREUSE,
		)
	}

	if game_state.controls.gameplay_focus == .BEGIN_BUTTON {
		begin_button_x := ACTION_QUEUE_ORIGIN.x + 8
		begin_button_y := ACTION_QUEUE_ORIGIN.y + ACTION_QUEUE_HEIGHT + 1

		rl.DrawRectangleLinesEx(
			{begin_button_x, begin_button_y, BEGIN_BUTTON_WIDTH, BEGIN_BUTTON_HEIGHT},
			1,
			COLOR_PEACH,
		)
	}
}

update_gameplay_queue_controls :: proc(game_state: ^GameState, dt: f32) {
	controls := &game_state.controls
	stack := &game_state.queue.stack
	selected := &game_state.queue.selected

	if rl.IsKeyReleased(rl.KeyboardKey.ENTER) {
		controls.enter_repeat_timer = 0
	}

	total_len := len(stack^) + len(selected^)
	if total_len == 0 {
		controls.selected_card_index = -1
		return
	}

	max_index := i32(total_len - 1)
	if controls.selected_card_index < -1 || controls.selected_card_index > max_index {
		controls.selected_card_index = -1
	}

	shift_held :=
		rl.IsKeyDown(rl.KeyboardKey.LEFT_SHIFT) || rl.IsKeyDown(rl.KeyboardKey.RIGHT_SHIFT)

	if rl.IsKeyPressed(rl.KeyboardKey.DOWN) {
		if controls.selected_card_index == -1 {
			controls.selected_card_index = max_index
			return
		}

		if shift_held {
			move_card_in_queue(controls, selected, stack, -1)
		} else {
			controls.selected_card_index = math.max(controls.selected_card_index - 1, 0)
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.UP) {
		if controls.selected_card_index == -1 {
			controls.selected_card_index = 0
			return
		}

		if shift_held {
			move_card_in_queue(controls, selected, stack, 1)
		} else {
			controls.selected_card_index = math.min(controls.selected_card_index + 1, max_index)
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.DELETE) && controls.selected_card_index != -1 {
		discard_highlighted_card(controls, selected, stack)
		total_len = len(stack^) + len(selected^)
		if total_len == 0 {
			controls.selected_card_index = -1
			return
		}
	}

	trigger_enter := false
	if rl.IsKeyPressed(rl.KeyboardKey.ENTER) {
		trigger_enter = true
		controls.enter_repeat_timer = ENTER_HOLD_INITIAL_DELAY
	} else if rl.IsKeyDown(rl.KeyboardKey.ENTER) {
		controls.enter_repeat_timer -= dt
		if controls.enter_repeat_timer <= 0 {
			trigger_enter = true
			controls.enter_repeat_timer = ENTER_HOLD_REPEAT_DELAY
		}
	}

	if trigger_enter && controls.selected_card_index != -1 {
		selected_count := i32(len(selected^))
		is_card_selected :=
			controls.selected_card_index > -1 && controls.selected_card_index < selected_count

		if is_card_selected {
			idx := int(controls.selected_card_index)
			card := selected^[idx]
			ordered_remove(selected, idx)
			card.is_selected = false
			inject_at(stack, 0, card)

			if len(stack^) + len(selected^) == 0 {
				controls.selected_card_index = -1
			} else if controls.selected_card_index == i32(len(selected^)) {
				controls.selected_card_index = math.max(controls.selected_card_index - 1, 0)
			}
		} else {
			selected_index := int(controls.selected_card_index) - len(selected^)
			if selected_index >= 0 && selected_index < len(stack^) {
				card := stack^[selected_index]
				if is_card_selectable(game_state, &card) {
					ordered_remove(stack, selected_index)
					card.is_selected = true
					append(selected, card)

					new_max := i32(len(stack^) + len(selected^) - 1)
					if controls.selected_card_index == i32(len(selected^) - 1) {
						controls.selected_card_index = math.min(
							controls.selected_card_index + 1,
							new_max,
						)
					}
				}
			}
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.SPACE) {
		game_state.controls.gameplay_focus = .BEGIN_BUTTON
	}
}

move_card_in_queue :: proc(
	controls: ^ControlsState,
	selected: ^[dynamic]Card,
	stack: ^[dynamic]Card,
	delta: int, // +1 toward higher index / UP, -1 toward lower index / DOWN
) {
	idx := int(controls.selected_card_index)
	selected_len := len(selected^)
	stack_len := len(stack^)

	if idx >= 0 && idx < selected_len {
		target := idx + delta
		if target >= 0 && target < selected_len {
			card := selected^[idx]
			ordered_remove(selected, idx)
			inject_at(selected, target, card)
			controls.selected_card_index = i32(target)
		} else if delta > 0 && idx == selected_len - 1 && stack_len > 0 {
			card := selected^[idx]
			ordered_remove(selected, idx)
			card.is_selected = false
			inject_at(stack, 0, card)
		}
	} else {
		stack_idx := idx - selected_len
		if stack_idx >= 0 && stack_idx < stack_len {
			target_stack_idx := stack_idx + delta
			if target_stack_idx >= 0 && target_stack_idx < stack_len {
				card := stack^[stack_idx]
				ordered_remove(stack, stack_idx)
				inject_at(stack, target_stack_idx, card)
				controls.selected_card_index = i32(selected_len + target_stack_idx)
			} else if delta < 0 && stack_idx == 0 {
				card := stack^[stack_idx]
				ordered_remove(stack, stack_idx)
				card.is_selected = true
				append(selected, card)
				// Unified index remains the same (now len(selected^) - 1)
			}
		}
	}
}

discard_highlighted_card :: proc(
	controls: ^ControlsState,
	selected: ^[dynamic]Card,
	stack: ^[dynamic]Card,
) {
	idx := int(controls.selected_card_index)
	selected_len := len(selected^)
	stack_len := len(stack^)

	if idx >= 0 && idx < selected_len {
		ordered_remove(selected, idx)
	} else {
		stack_idx := idx - selected_len
		if stack_idx >= 0 && stack_idx < stack_len {
			ordered_remove(stack, stack_idx)
		}
	}

	new_total := len(selected^) + len(stack^)
	if new_total == 0 {
		controls.selected_card_index = -1
	} else {
		controls.selected_card_index = math.clamp(
			controls.selected_card_index,
			0,
			i32(new_total - 1),
		)
	}
}

update_gameplay_begin_controls :: proc(game_state: ^GameState, dt: f32) {
	if rl.IsKeyPressed(rl.KeyboardKey.SPACE) {
		game_state.controls.gameplay_focus = .QUEUE
	}

	if !is_simulation_running {
		if rl.IsKeyPressed(rl.KeyboardKey.ENTER) {
			run_simulation(game_state)
		}
	}
}

update_gameplay_controls :: proc(game_state: ^GameState, dt: f32) {
	if game_state.controls.gameplay_focus == .QUEUE {
		update_gameplay_queue_controls(game_state, dt)
	} else {
		update_gameplay_begin_controls(game_state, dt)
	}
}

/*
	-----------------------------------
		    MARKET Controls
	-----------------------------------
*/

draw_market_controls :: proc(game_state: ^GameState) {
	lines: [3]ControlLine = {
		{&cancel_icon_texture, "close"},
		{&left_right_icon_texture, "cycle"},
		{&enter_icon_texture, "purchase"},
	}

	for line, i in lines {
		rl.DrawTextureEx(
			line.icon^,
			{CONTROLS_ORIGIN.x, CONTROLS_ORIGIN.y - f32(13 * i)},
			0,
			1,
			COLOR_PEACH,
		)

		raw_text := strings.clone_to_cstring(line.text, context.temp_allocator)
		text_size := rl.MeasureTextEx(tiny5_font, raw_text, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			raw_text,
			{
				math.round(CONTROLS_ORIGIN.x + 15), // + 47 - text_size.x,
				CONTROLS_ORIGIN.y - f32(13 * i) + 2,
			},
			9,
			0,
			COLOR_CHARTREUSE,
		)
	}
}

update_market_controls :: proc(game_state: ^GameState, dt: f32) {
	controls := &game_state.controls
	market := &game_state.market_state

	if rl.IsKeyPressed(rl.KeyboardKey.RIGHT) {
		if controls.market_element_index == -1 {
			controls.market_element_index = 0
			return
		}

		controls.market_element_index = math.min(
			controls.market_element_index + 1,
			get_market_element_count(game_state) - 1,
		)
	}

	elements := &game_state.instances[market.current_instance_id]

	if rl.IsKeyPressed(rl.KeyboardKey.LEFT) {
		if controls.market_element_index == -1 {
			controls.market_element_index = len(elements) - 1
			return
		}

		controls.market_element_index = math.max(0, controls.market_element_index - 1)
	}

	if rl.IsKeyPressed(rl.KeyboardKey.ENTER) && controls.market_element_index != -1 {
		unlockable := elements[controls.market_element_index]
		buy_purchasable(game_state, unlockable)
	}

	if rl.IsKeyPressed(rl.KeyboardKey.X) {
		transition_out_of_market(game_state)
	}
}

/*
	-----------------------------------
		    TRAITS Controls
	-----------------------------------
*/

update_traits_controls :: proc(game_state: ^GameState) {
	controls := &game_state.controls
	market := &game_state.market_state

	if rl.IsKeyPressed(rl.KeyboardKey.RIGHT) {
		if controls.traits_element_index == -1 {
			controls.traits_element_index = 0
			return
		}

		controls.traits_element_index = math.min(
			controls.traits_element_index + 1,
			get_trait_element_count(game_state) - 1,
		)
	}

	if rl.IsKeyPressed(rl.KeyboardKey.LEFT) {
		if controls.traits_element_index == -1 {
			controls.traits_element_index = get_trait_element_count(game_state) - 1
			return
		}

		controls.traits_element_index = math.max(0, controls.traits_element_index - 1)
	}

	if rl.IsKeyPressed(rl.KeyboardKey.ENTER) && controls.traits_element_index != -1 {
		trait := game_state.trait_selection_state.traits[controls.traits_element_index]
		give_trait(game_state, trait)
		transition_out_of_trait_selection(game_state)
	}
}
