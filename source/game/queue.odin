package game

import "core:log"
import math "core:math"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

ACTION_QUEUE_WIDTH :: 71
ACTION_QUEUE_HEIGHT :: 203
ACTION_QUEUE_ORIGIN := rl.Vector2{316, 38}
ACTION_QUEUE_GAP :: 1

STACK_QUEUE_CAPACITY :: 10
ECHO_CAPAPACITY :: 10

ECHO_QUEUE_ORIGIN := rl.Vector2{398, 38}
ECHO_QUEUE_WIDTH :: 71
ECHO_QUEUE_HEIGHT :: 203

CARD_WIDTH :: 69
CARD_HEIGHT :: 18
CARD_BOTTOM_MARGIN :: 1 // Offset from bottom of action queue (so its not touching its bottom)

DRAG_THRESHOLD :: 4
HANDLE_WIDTH :: 5

Queue :: struct {
	stack:    [dynamic]Card,
	selected: [dynamic]Card,
	echo:     [dynamic]Card,
}

get_card_rects :: proc(
	game_state: ^GameState,
	working: ^[dynamic]Card,
	ignore_selected: bool = false,
) -> []CardRect {
	queue := &game_state.queue

	has_selected_cards := len(queue.selected) > 0

	all := make([]CardRect, len(working), context.temp_allocator)

	selected_amount := len(queue.selected)

	offset_y := ACTION_QUEUE_HEIGHT + ACTION_QUEUE_ORIGIN.y - CARD_HEIGHT - CARD_BOTTOM_MARGIN
	if !ignore_selected {
		offset_y -= f32(selected_amount * CARD_HEIGHT + selected_amount * ACTION_QUEUE_GAP)
		if has_selected_cards {
			offset_y -= 12
		}
	}

	for &card, i in working {
		x := ACTION_QUEUE_ORIGIN.x + (ACTION_QUEUE_WIDTH - CARD_WIDTH) / 2
		y := offset_y

		all[i] = {{x, y, CARD_WIDTH, CARD_HEIGHT}, &card}

		offset_y -= CARD_HEIGHT + ACTION_QUEUE_GAP
	}

	return all
}

get_selected_card_rects :: proc(game_state: ^GameState) -> []CardRect {
	queue := &game_state.queue

	all := make([]CardRect, len(queue.selected), context.temp_allocator)

	offset_y := ACTION_QUEUE_HEIGHT + ACTION_QUEUE_ORIGIN.y - CARD_HEIGHT - CARD_BOTTOM_MARGIN

	for &card, i in queue.selected {
		x := ACTION_QUEUE_ORIGIN.x + (ACTION_QUEUE_WIDTH - CARD_WIDTH) / 2
		y := offset_y

		all[i] = {rl.Rectangle{x, y, CARD_WIDTH, CARD_HEIGHT}, &card}

		offset_y -= CARD_HEIGHT + ACTION_QUEUE_GAP
	}

	return all
}

draw_card :: proc(
	rect: rl.Rectangle,
	card: ^Card,
	game_state: ^GameState,
	index: i32,
	in_echo_queue: bool = false,
) {
	color := COLOR_DUST_PURPLE
	icon_color := COLOR_ROSE
	text_color := COLOR_CHARTREUSE
	if card.is_echo {
		color = COLOR_ECHO_BG
		icon_color = COLOR_ECHO_HIGHLIGHT
	}
	if card.is_curse {
		color = COLOR_CURSE_BG
		icon_color = COLOR_CURSE_HIGHLIGHT
		text_color = COLOR_CURSE_TEXT
	}

	icon_texture := get_icon_texture(card.icon)

	rl.DrawRectangleRec({rect.x, rect.y, rect.width, rect.height}, color)
	top_left := rl.Vector2{rect.x + 1, rect.y}
	top_right := rl.Vector2{rect.x + rect.width, rect.y}
	bottom_left := rl.Vector2{rect.x, rect.y + rect.height - 1}
	bottom_right := rl.Vector2{rect.x + rect.width, rect.y + rect.height - 1}

	if card.is_echo {
		// Draw echo borders
		// top line
		rl.DrawLineEx(top_left, top_right, 1, COLOR_ECHO_FG)

		// left line
		rl.DrawLineEx(top_left, bottom_left, 1, COLOR_ECHO_FG)

		// bottom line
		rl.DrawLineEx(bottom_left, bottom_right, 1, COLOR_ECHO_HIGHLIGHT)

		// right line
		rl.DrawLineEx(top_right, bottom_right, 1, COLOR_ECHO_HIGHLIGHT)
	}

	if card.is_curse {
		// Draw curse borders
		// top line
		rl.DrawLineEx(top_left, top_right, 1, COLOR_CURSE_FG)

		// left line
		rl.DrawLineEx(top_left, bottom_left, 1, COLOR_CURSE_FG)

		// bottom line
		rl.DrawLineEx(bottom_left, bottom_right, 1, COLOR_CURSE_HIGHLIGHT)

		// right line
		rl.DrawLineEx(top_right, bottom_right, 1, COLOR_CURSE_HIGHLIGHT)
	}

	// Echo cooldown
	if in_echo_queue && card.echo_cooldown > 0 {
		buf: [32]u8
		s := strconv.write_int(buf[:], i64(card.echo_cooldown), 10)
		buf[len(s)] = 0
		cstr := cstring(&buf[0])

		text_size := rl.MeasureTextEx(tiny5_font, cstr, 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			cstr,
			{bottom_right.x - text_size.x - 2, bottom_right.y - text_size.y},
			9,
			0,
			rl.WHITE,
		)
	}

	rl.DrawTextureEx(
		icon_texture,
		{
			rect.x + rect.width - f32(icon_texture.width) - 4,
			math.round(rect.y + (rect.height - f32(icon_texture.height)) / 2 - 1),
		},
		0,
		1,
		icon_color,
	)

	text_offset_y := f32(0)
	for line in card.lines {
		rl.DrawTextEx(
			tiny5_font,
			strings.clone_to_cstring(line, allocator = context.temp_allocator),
			{rect.x + 2, math.round(rect.y + text_offset_y)},
			9,
			0,
			text_color,
		)

		text_offset_y += 9
	}

	is_dragged :=
		game_state.gameplay_state.drag_axis == .Vertical &&
		game_state.gameplay_state.moved_card_index == index
	render_handle :=
		(card.is_hovered || is_dragged) &&
		!is_simulation_running &&
		!(game_state.gameplay_state.is_moving_card &&
				game_state.gameplay_state.moved_card_index != index)

	// Discard strip: shown on hover, and always on the card being dragged vertically
	if render_handle {
		move_offset := math.min(
			0,
			math.max(-rect.width + 5, game_state.gameplay_state.moved_distance),
		)

		handle_x := rect.x + rect.width - 5 + move_offset
		handle_y := rect.y

		rl.DrawRectangleRec({handle_x, handle_y, 5, rect.height}, COLOR_TERRACOTTA)

		rl.DrawLineEx(
			{handle_x + 2, handle_y + 6},
			{handle_x + 2, handle_y + 12},
			1,
			COLOR_CHARTREUSE,
		)
		rl.DrawLineEx(
			{handle_x + 4, handle_y + 6},
			{handle_x + 4, handle_y + 12},
			1,
			COLOR_CHARTREUSE,
		)

		rl.DrawRectangleRec(
			{rect.x + rect.width + move_offset, rect.y, -move_offset, rect.height},
			COLOR_RED,
		)

		rl.DrawTextureEx(
			bin_icon_texture,
			{handle_x + 7, handle_y + f32(bin_icon_texture.height) / 2},
			0,
			1,
			COLOR_DARK_RED,
		)
		rl.DrawTextEx(
			tiny5_font,
			"discard",
			{
				handle_x + 7 + f32(bin_icon_texture.width) + 4,
				handle_y + f32(bin_icon_texture.height) / 2,
			},
			9,
			0,
			COLOR_DARK_RED,
		)
	}

	if !in_echo_queue &&
	   index == game_state.controls.selected_card_index &&
	   game_state.controls.gameplay_focus == .QUEUE {
		rl.DrawRectangleLinesEx(
			{top_left.x - 1, top_left.y, CARD_WIDTH, CARD_HEIGHT},
			1,
			COLOR_PEACH,
		)
	}
}

// true if the card with this global index is currently being dragged up or down
is_dragged_vertically :: proc(game_state: ^GameState, index: i32) -> bool {
	return(
		game_state.gameplay_state.drag_axis == .Vertical &&
		game_state.gameplay_state.moved_card_index == index \
	)
}

// Rect of the vertically dragged card. follows the mouse, clamped to the queue
dragged_card_rect :: proc(rect: rl.Rectangle, game_state: ^GameState) -> rl.Rectangle {
	r := rect
	r.y = clamp(
		get_mouse_y() - game_state.gameplay_state.grab_offset_y,
		ACTION_QUEUE_ORIGIN.y,
		ACTION_QUEUE_ORIGIN.y + ACTION_QUEUE_HEIGHT - CARD_HEIGHT,
	)
	return r
}

draw_queue :: proc(game_state: ^GameState) {
	rl.DrawRectangleRec(
		{ACTION_QUEUE_ORIGIN.x, ACTION_QUEUE_ORIGIN.y, ACTION_QUEUE_WIDTH, ACTION_QUEUE_HEIGHT},
		COLOR_DEEP_NIGHT,
	)

	// Draw selected cards
	last_card_rect: rl.Rectangle
	has_selected_cards := false

	// Vertically dragged card is drawn last so its on top
	dragged_rect: rl.Rectangle
	dragged_card: ^Card
	dragged_index: i32
	has_dragged := false

	index := i32(0)

	for card_rect, i in get_selected_card_rects(game_state) {
		rect := card_rect.rect
		card := card_rect.card
		if is_dragged_vertically(game_state, index) {
			dragged_rect = dragged_card_rect(rect, game_state)
			dragged_card = card
			dragged_index = index
			has_dragged = true
		} else {
			draw_card(rect, card, game_state, index)
		}
		last_card_rect = rect // slot rect, so the label doesnt follow the drag
		has_selected_cards = true

		index += 1
	}

	if has_selected_cards {
		text_size := rl.MeasureTextEx(tiny5_font, "Selected cards", 9, 0)

		rl.DrawTextEx(
			tiny5_font,
			"Selected cards",
			// Rounding cause it sometimes causes wierd font
			{
				last_card_rect.x + math.round((CARD_WIDTH - text_size.x) / 2),
				last_card_rect.y - CARD_HEIGHT / 1.65,
			},
			9,
			0,
			COLOR_ROSE,
		)
	}

	// Draw not selected cards
	for card_rect in get_card_rects(game_state, &game_state.queue.stack) {
		rect := card_rect.rect
		card := card_rect.card
		if is_dragged_vertically(game_state, index) {
			dragged_rect = dragged_card_rect(rect, game_state)
			dragged_card = card
			dragged_index = index
			has_dragged = true
		} else {
			draw_card(rect, card, game_state, index)
		}

		index += 1
	}

	if has_dragged {
		draw_card(dragged_rect, dragged_card, game_state, dragged_index)
	}

	// Overlay rectangle when it should be blocked
	if is_simulation_running {
		rl.DrawRectangle(
			i32(ACTION_QUEUE_ORIGIN.x),
			i32(ACTION_QUEUE_ORIGIN.y),
			ACTION_QUEUE_WIDTH,
			ACTION_QUEUE_HEIGHT,
			COLOR_BLOCKED_OVERLAY,
		)
	}

	// Draw echo queue
	rl.DrawRectangleRec(
		{ECHO_QUEUE_ORIGIN.x, ECHO_QUEUE_ORIGIN.y, ECHO_QUEUE_WIDTH, ECHO_QUEUE_HEIGHT},
		COLOR_DEEP_NIGHT,
	)

	for card_rect, i in get_card_rects(game_state, &game_state.queue.echo, true) {
		rect := card_rect.rect
		rect.x += 82
		card := card_rect.card
		draw_card(rect, card, game_state, i32(i), true)
	}

	// Draw block for stack queue
	blocked_amount := calculate_stack_block_amount(game_state)
	if blocked_amount > 0 {
		rl.DrawTextureEx(
			blocked_overlay,
			{ACTION_QUEUE_ORIGIN.x, ACTION_QUEUE_ORIGIN.y + f32((blocked_amount - 1) * 19 + 2)},
			0,
			1.,
			rl.WHITE,
		)
	}

	// Draw block for echo queue
	blocked_amount = calculate_echo_block_amount(game_state)
	if blocked_amount > 0 {
		rl.DrawTextureEx(
			blocked_overlay,
			{ECHO_QUEUE_ORIGIN.x, ECHO_QUEUE_ORIGIN.y + f32((blocked_amount - 1) * 19 + 2)},
			0,
			1.,
			rl.WHITE,
		)
	}
}

handle_card_click :: proc(game_state: ^GameState, card: ^Card) {
	moved := card^
	moved.is_hovered = false

	if moved.is_selected {
		moved.is_selected = false
		for _, i in game_state.queue.selected {
			if &game_state.queue.selected[i] == card {
				ordered_remove(&game_state.queue.selected, i)
				break
			}
		}
		inject_at(&game_state.queue.stack, 0, moved)
	} else {
		if is_card_selectable(game_state, card) {
			moved.is_selected = true
			for _, i in game_state.queue.stack {
				if &game_state.queue.stack[i] == card {
					ordered_remove(&game_state.queue.stack, i)
					break
				}
			}
			append(&game_state.queue.selected, moved)

			if is_tutorial_active(game_state) && get_tutorial_state(game_state) == .SELECT_CARD {
				next_tutorial_state(game_state)
			}
		}
	}
}

reset_drag :: proc(gs: ^GameplayState) {
	gs.is_pressing = false
	gs.drag_axis = .None
	gs.moved_card_index = -1
	gs.moved_distance = 0
	gs.is_moving_card = false
}

begin_press :: proc(
	game_state: ^GameState,
	global_index: i32,
	rect: rl.Rectangle,
	mouse_x, mouse_y: f32,
) {
	gs := &game_state.gameplay_state
	gs.is_pressing = true
	gs.drag_axis = .None
	gs.moved_card_index = global_index
	gs.mouse_pos = {mouse_x, mouse_y}
	gs.grab_offset_y = mouse_y - rect.y
	gs.moved_distance = 0
	gs.press_on_handle = check_collision(
		{rect.x + rect.width - HANDLE_WIDTH, rect.y, HANDLE_WIDTH, rect.height},
		mouse_x,
		mouse_y,
	)
}

// Moves the dragged card to the nearest slot, switching between
// selected and stack when it is dragged past the edge of its own list
reorder_dragged_card :: proc(game_state: ^GameState, mouse_y: f32) {
	selected_count := len(game_state.queue.selected)
	idx := int(game_state.gameplay_state.moved_card_index)
	in_selected := idx < selected_count

	held_center := mouse_y - game_state.gameplay_state.grab_offset_y + CARD_HEIGHT / 2

	if in_selected {
		// Dragged above the top selected card: move to the stack
		if held_center < selected_slot_y(selected_count - 1) {
			moved := game_state.queue.selected[idx]
			ordered_remove(&game_state.queue.selected, idx)
			moved.is_selected = false
			new_selected := len(game_state.queue.selected)

			to := 0
			best := f32(1e9)
			for m in 0 ..= len(game_state.queue.stack) {
				d := abs(stack_slot_y(new_selected, m) + CARD_HEIGHT / 2 - held_center)
				if d < best {
					best = d
					to = m
				}
			}

			inject_at(&game_state.queue.stack, to, moved)
			game_state.gameplay_state.moved_card_index = i32(new_selected + to)
			return
		}

		// Reorder inside selected
		to := idx
		best := f32(1e9)
		for k in 0 ..< selected_count {
			d := abs(selected_slot_y(k) + CARD_HEIGHT / 2 - held_center)
			if d < best {
				best = d
				to = k
			}
		}

		if to != idx {
			moved := game_state.queue.selected[idx]
			if is_card_selectable(game_state, &moved) {
				ordered_remove(&game_state.queue.selected, idx)
				inject_at(&game_state.queue.selected, to, moved)
				game_state.gameplay_state.moved_card_index = i32(to)
			}
		}
	} else {
		from := idx - selected_count

		// Dragged below the bottom stack slot: move to selected
		if held_center > stack_slot_y(selected_count, 0) + CARD_HEIGHT {
			moved := game_state.queue.stack[from]
			if !is_card_selectable(game_state, &moved) {
				return
			}
			ordered_remove(&game_state.queue.stack, from)
			moved.is_selected = true

			to := 0
			best := f32(1e9)
			for k in 0 ..= selected_count {
				d := abs(selected_slot_y(k) + CARD_HEIGHT / 2 - held_center)
				if d < best {
					best = d
					to = k
				}
			}

			inject_at(&game_state.queue.selected, to, moved)
			game_state.gameplay_state.moved_card_index = i32(to)
			return
		}

		// Reorder inside stack
		to := from
		best := f32(1e9)
		for m in 0 ..< len(game_state.queue.stack) {
			d := abs(stack_slot_y(selected_count, m) + CARD_HEIGHT / 2 - held_center)
			if d < best {
				best = d
				to = m
			}
		}

		if to != from {
			moved := game_state.queue.stack[from]
			ordered_remove(&game_state.queue.stack, from)
			inject_at(&game_state.queue.stack, to, moved)
			game_state.gameplay_state.moved_card_index = i32(to + selected_count)
		}
	}
}

update_drag :: proc(game_state: ^GameState, mouse_x, mouse_y: f32) {
	gs := &game_state.gameplay_state
	dx := mouse_x - gs.mouse_pos.x
	dy := mouse_y - gs.mouse_pos.y
	selected_count := i32(len(game_state.queue.selected))
	in_selected := gs.moved_card_index < selected_count

	// Decide what kind of gesture this is
	if gs.drag_axis == .None && (abs(dx) >= DRAG_THRESHOLD || abs(dy) >= DRAG_THRESHOLD) {
		if gs.press_on_handle && abs(dx) > abs(dy) {
			gs.drag_axis = .Horizontal
		} else {
			gs.drag_axis = .Vertical
		}
	}

	if !rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
		switch gs.drag_axis {
		case .None:
			if in_selected {
				handle_card_click(game_state, &game_state.queue.selected[gs.moved_card_index])
			} else {
				handle_card_click(
					game_state,
					&game_state.queue.stack[gs.moved_card_index - selected_count],
				)
			}
		case .Horizontal:
			if gs.moved_distance < -50 {
				if in_selected {
					card := game_state.queue.selected[gs.moved_card_index]
					if action_type, ok := get_card_action_type(card); ok {
						push_discarded_card(gs, action_type)
					}
					ordered_remove(&game_state.queue.selected, int(gs.moved_card_index))
				} else {
					idx := int(gs.moved_card_index - selected_count)
					card := game_state.queue.stack[idx]
					if action_type, ok := get_card_action_type(card); ok {
						push_discarded_card(gs, action_type)
					}
					ordered_remove(&game_state.queue.stack, idx)
				}
			}
		case .Vertical:
		}
		reset_drag(gs)
		return
	}

	switch gs.drag_axis {
	case .None:
	case .Horizontal:
		gs.moved_distance = dx
		gs.is_moving_card = true
	case .Vertical:
		gs.is_moving_card = true
		reorder_dragged_card(game_state, mouse_y)
	}
}

update_queue :: proc(game_state: ^GameState) {
	mouse_x := get_mouse_x()
	mouse_y := get_mouse_y()

	if is_simulation_running {
		return
	}

	// A card is held down: keep handling that gesture
	if game_state.gameplay_state.is_pressing {
		update_drag(game_state, mouse_x, mouse_y)
		return
	}

	selected_count := i32(len(game_state.queue.selected))

	// Selected cards: press starts a gesture
	for card_rect, i in get_selected_card_rects(game_state) {
		card := card_rect.card
		card.is_hovered = check_collision(card_rect.rect, mouse_x, mouse_y)
		if card.is_hovered && rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			begin_press(game_state, i32(i), card_rect.rect, mouse_x, mouse_y)
			return
		}
	}

	// Stack cards: press starts a gesture (a click without movement selects the card)
	for card_rect, i in get_card_rects(game_state, &game_state.queue.stack) {
		card := card_rect.card
		card.is_hovered = check_collision(card_rect.rect, mouse_x, mouse_y)
		if card.is_hovered && rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			begin_press(game_state, selected_count + i32(i), card_rect.rect, mouse_x, mouse_y)
			return
		}
	}
}

add_card_to_action :: proc(queue: ^Queue, card: Card) {
	append(&queue.stack, card)
}

selected_slot_y :: proc(k: int) -> f32 {
	return(
		ACTION_QUEUE_HEIGHT +
		ACTION_QUEUE_ORIGIN.y -
		CARD_HEIGHT -
		CARD_BOTTOM_MARGIN -
		f32(k * (CARD_HEIGHT + ACTION_QUEUE_GAP)) \
	)
}

stack_slot_y :: proc(selected_count: int, k: int) -> f32 {
	y := selected_slot_y(selected_count)
	if selected_count > 0 {
		y -= 12
	}
	return y - f32(k * (CARD_HEIGHT + ACTION_QUEUE_GAP))
}

calculate_stack_block_amount :: proc(game_state: ^GameState) -> i32 {
	amount: i32 = 0

	for card in game_state.queue.echo {
		if card.is_curse {
			if card.curse == .RUST {
				amount += 1
			}
		}
	}

	return amount
}

calculate_echo_block_amount :: proc(game_state: ^GameState) -> i32 {
	amount: i32 = 0

	if has_trait(game_state, .SPECIALIST) {
		amount += 1
	}

	return amount
}

get_stack_capacity :: proc(game_state: ^GameState) -> i32 {
	return STACK_QUEUE_CAPACITY - calculate_stack_block_amount(game_state)
}

get_echo_capacity :: proc(game_state: ^GameState) -> i32 {
	return ECHO_CAPAPACITY - calculate_echo_block_amount(game_state)
}