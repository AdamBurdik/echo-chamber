package game

import strings "core:strings"
import rl "vendor:raylib"

TUTORIAL_FRAME_WIDTH :: 78

TutorialState :: enum {
	SELECT_CARD,
	BEGIN_RUN,
	SELECT_MULTIPLE_CARDS,
	IDK_YET,
}

start_tutorial :: proc(game_state: ^GameState) {
	game_state.gameplay_state.tutorial_state = .SELECT_CARD
}

is_tutorial_active :: proc(game_state: ^GameState) -> bool {
	return true
}

should_show_tutorial :: proc(game_state: ^GameState) -> bool {
	return true
}

get_tutorial_state :: proc(game_state: ^GameState) -> TutorialState {
	return game_state.gameplay_state.tutorial_state
}

next_tutorial_state :: proc(game_state: ^GameState) {
	game_state.gameplay_state.tutorial_state = TutorialState(
		i32(game_state.gameplay_state.tutorial_state) + 1,
	)
}

draw_tutorial_frame :: proc(game_state: ^GameState, pos: rl.Vector2, lines: []string) {
	rl.DrawTextureEx(tutorial_frame_header, pos, 0, 1, rl.WHITE)

	text_ending_y := pos.y + 15 + f32(len(lines) * 8)

	rl.DrawRectangleRec(
		{pos.x + 5, pos.y + 14, TUTORIAL_FRAME_WIDTH, text_ending_y - pos.y - 14},
		COLOR_TWILIGHT,
	)
	rl.DrawLineEx({pos.x + 5, pos.y + 14}, {pos.x + 5, text_ending_y}, 1, COLOR_SHADOW)
	rl.DrawLineEx(
		{pos.x + TUTORIAL_FRAME_WIDTH + 5, pos.y + 14},
		{pos.x + TUTORIAL_FRAME_WIDTH + 6, text_ending_y},
		1,
		COLOR_SHADOW,
	)

	text_x: f32 = pos.x + 8
	text_y: f32 = pos.y + 15
	for line in lines {
		rl.DrawTextEx(
			tiny5_font,
			strings.clone_to_cstring(line, context.temp_allocator),
			{text_x, text_y},
			9,
			0,
			COLOR_CHARTREUSE,
		)
		text_y += 8
	}

	rl.DrawTextureEx(tutorial_frame_footer, {pos.x, text_y}, 0, 1, rl.WHITE)
}

draw_select_card_tutorial :: proc(game_state: ^GameState) {
	pos := rl.Vector2{205, 207}
	draw_tutorial_frame(game_state, pos, {"Click on a card", "to select it"})
	rl.DrawRectangleLinesEx({316, 221, CARD_WIDTH + 2, CARD_HEIGHT + 2}, 1, COLOR_ECHO_HIGHLIGHT)
	rl.DrawLineEx({pos.x + 84, pos.y + 24}, {316, pos.y + 24}, 1, COLOR_ECHO_HIGHLIGHT)
}

draw_begin_run_tutorial :: proc(game_state: ^GameState) {
	pos := rl.Vector2{200, 207}
	draw_tutorial_frame(
		game_state,
		pos,
		{"Click BEGIN RUN", "to play the selected", "cards in order"},
	)
	rl.DrawRectangleLinesEx(
		{323, 241, BEGIN_BUTTON_WIDTH + 2, BEGIN_BUTTON_HEIGHT + 2},
		1,
		COLOR_ECHO_HIGHLIGHT,
	)
	rl.DrawLineEx({pos.x + 84, pos.y + 34}, {328, pos.y + 34}, 1, COLOR_ECHO_HIGHLIGHT)
}

draw_select_multiplecards_tutorial :: proc(game_state: ^GameState) {
	pos := rl.Vector2{205, 207}
	draw_tutorial_frame(game_state, pos, {"Select multiple cards", "to play in 1 turn"})
	if len(game_state.queue.selected) > 0 {
		rl.DrawRectangleLinesEx(
			{316, 171, CARD_WIDTH + 2, CARD_HEIGHT * 3 + 4 + 13},
			1,
			COLOR_ECHO_HIGHLIGHT,
		)
	} else {
		rl.DrawRectangleLinesEx(
			{316, 183, CARD_WIDTH + 2, CARD_HEIGHT * 3 + 4},
			1,
			COLOR_ECHO_HIGHLIGHT,
		)

	}

	rl.DrawLineEx({pos.x + 84, pos.y + 24}, {316, pos.y + 24}, 1, COLOR_ECHO_HIGHLIGHT)
}

draw_tutorial :: proc(game_state: ^GameState) {
	switch game_state.gameplay_state.tutorial_state {
	case .SELECT_CARD:
		draw_select_card_tutorial(game_state)
	case .BEGIN_RUN:
		draw_begin_run_tutorial(game_state)
	case .SELECT_MULTIPLE_CARDS:
		draw_select_multiplecards_tutorial(game_state)
	case .IDK_YET:

	}
}
