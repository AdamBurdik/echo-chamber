package level_editor

import "../game"
import "core:fmt"
import "core:strings"
import rl "vendor:raylib"
import "core:reflect"

ModalType :: enum {
	None,
	EntranceExit,
	Levels,
	SaveLevelAs,
	Triggers,
	TrigerList,
}

show_entrance_exit_modal :: proc(state: ^LevelEditorState) {
	state.modal = .EntranceExit
}

show_levels_modal :: proc(state: ^LevelEditorState) {
	state.modal = .Levels
	load_all_levels(state)
}

show_save_level_as_modal :: proc(state: ^LevelEditorState) {
	state.modal = .SaveLevelAs
}

show_triggers_modal :: proc(state: ^LevelEditorState) {
	state.modal = .Triggers
}

show_trigger_list_modal :: proc(state: ^LevelEditorState) {
	state.modal = .TrigerList
}

draw_entrance_exit_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 830
	height: f32 = 200
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, rl.GRAY)

	rl.DrawTextEx(
		rl.GetFontDefault(),
		"Pick which direction is the entrance facing",
		{x + 20, y + 20},
		40,
		2,
		rl.WHITE,
	)

	button_width: f32 = 150
	button_height: f32 = 70
	button_gap: f32 = 20

	for dir, i in game.CardinalDirection {
		if rl.GuiButton(
			{
				x + 20 + f32(i) * button_width + f32(i) * button_gap,
				y + height - button_height - button_gap,
				button_width,
				button_height,
			},
			strings.clone_to_cstring(fmt.tprintf("%v", dir), context.temp_allocator),
		) {
			state.modal = .None
			if old_entrance, exists := &state.exits[state.tile_pos]; exists {
				game.delete_level_exit(old_entrance)
			}
			state.entrances[state.tile_pos] = game.LevelEntrance {
				id        = fmt.aprintf("%d", len(state.entrances), context.allocator),
				coord     = state.tile_pos,
				direction = dir,
			}
			exit_dir := game.get_oposite_direction(dir)
			dir_vector := game.get_direction_vector(exit_dir)
			exit_pos := game.Coord {
				state.tile_pos.x + i32(dir_vector.x),
				state.tile_pos.y + i32(dir_vector.y),
			}
			if old_exit, exists := &state.exits[exit_pos]; exists {
				game.delete_level_exit(old_exit)
			}

			state.exits[exit_pos] = game.LevelExit {
				id        = fmt.aprintf("%d", len(state.exits), context.allocator),
				coord     = exit_pos,
				direction = exit_dir,
			}
		}
	}
}

draw_levels_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 790
	height: f32 = 600
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, game.COLOR_DEEP_NIGHT)

	for level, i in state.levels {
		rect := rl.Rectangle{15 + x, 15 + y + f32(i * 50), width - 40, 50}

		if level == state.current_level_id {
			rl.DrawRectangleRec(rect, game.COLOR_ECHO_FG)
		}

		if rl.CheckCollisionPointRec(rl.GetMousePosition(), rect) {
			rl.DrawRectangleLinesEx(rect, 3, game.COLOR_PEACH)
			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				close_modal(state)
				state.current_level_id = strings.clone(level)
				load_level(state)
				return
			}
		}

		rl.DrawTextEx(
			rl.GetFontDefault(),
			strings.clone_to_cstring(level, context.temp_allocator),
			{20 + x, 20 + y + f32(i * 50)},
			40,
			2,
			rl.WHITE,
		)
	}

	if rl.GuiButton({x + 20, y + height - 100, 170, 80}, "New") {
		clear_level(state)
		close_modal(state)
		state.current_level_id = ""
	}
	if len(state.current_level_id) < 1 {
		rl.GuiDisable()
	}
	if rl.GuiButton({x + 20 + 190, y + height - 100, 170, 80}, "Save") {
		save_level(state)
		close_modal(state)
	}
	rl.GuiEnable()
	if rl.GuiButton({x + 20 + 190 * 2, y + height - 100, 170, 80}, "Save as") {
		show_save_level_as_modal(state)
	}
	if rl.GuiButton({x + 20 + 190 * 3, y + height - 100, 170, 80}, "Close") {
		close_modal(state)
	}
}

draw_save_level_as_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 790
	height: f32 = 220
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, game.COLOR_DEEP_NIGHT)

	if rl.GuiTextBox(
		{x + 20, y + 80, width - 40, 50},
		cstring(&state.text_buf[0]),
		len(state.text_buf),
		state.edit_mode,
	) {
		state.edit_mode = !state.edit_mode
	}

	rl.GuiToggle(
		{x + 20, y + height - 70, width - 40, 50},
		strings.clone_to_cstring(
			fmt.tprintf("Can be generated: %v", state.can_level_be_generated),
			context.temp_allocator,
		),
		&state.can_level_be_generated,
	)

	if rl.IsKeyPressed(.ENTER) {
		state.current_level_id = strings.clone_from_cstring(
			cstring(&state.text_buf[0]),
			context.allocator,
		)
		save_level(state)
		close_modal(state)
	}
}

draw_triggers_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 790
	height: f32 = 120
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, game.COLOR_DEEP_NIGHT)

	if rl.GuiButton({x + 20, y + height - 100, 220, 80}, "Block Enemy") {
		state.is_placing_trigger = true
		state.placing_trigger.type = .BLOCK_ENEMY
		close_modal(state)
	}

	if rl.GuiButton({x + 260, y + height - 100, 240, 80}, "Enter Market") {
		state.is_placing_trigger = true
		state.placing_trigger.type = .ENTER_MARKET
		state.placing_trigger.market_instance_id = -1
		close_modal(state)
	}
}


draw_trigger_list_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 790
	height: f32 = 20 + f32(len(state.triggers)) * 80 + f32(len(state.triggers)) * 4
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, game.COLOR_DEEP_NIGHT)

	index_to_remove := -1
	visual_row: f32 = 0

	for trigger, idx in state.triggers {
		if trigger.coord != state.trigger_list_coord {
			continue
		}

		type_name := fmt.ctprintf("%v", trigger.type)

		trigger_x := x + 20
		trigger_y := y + 20 + visual_row * 80 + visual_row * 4

		rl.DrawRectangleRec({trigger_x, trigger_y, width - 40, 60}, game.COLOR_SHADOW)

		rl.DrawTextEx(
			rl.GetFontDefault(),
			type_name,
			{trigger_x + 15, trigger_y + 10},
			40,
			2,
			game.COLOR_CHARTREUSE,
		)

		if rl.GuiButton({trigger_x + width - 170, trigger_y + 5, 120, 50}, "Delete") {
			index_to_remove = idx
		}

		visual_row += 1
	}

	if index_to_remove != -1 {
		ordered_remove(&state.triggers, index_to_remove)
		if len(state.triggers) < 1 {
			close_modal(state)
		}
	}
}

draw_modal :: proc(state: ^LevelEditorState) {
	rl.DrawRectangleRec(
		{0, 0, f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())},
		{0, 0, 0, 150},
	)

	switch state.modal {
	case .None:
	case .EntranceExit:
		draw_entrance_exit_modal(state)
	case .Levels:
		draw_levels_modal(state)
	case .SaveLevelAs:
		draw_save_level_as_modal(state)
	case .Triggers:
		draw_triggers_modal(state)
	case .TrigerList:
		draw_trigger_list_modal(state)
	}
}

update_modal :: proc(state: ^LevelEditorState) {
	if rl.IsKeyPressed(rl.KeyboardKey.ESCAPE) {
		close_modal(state)
	}
}

close_modal :: proc(state: ^LevelEditorState) {
	state.modal = .None
}
