package level_editor

import "../game"
import "core:fmt"
import "core:log"
import "core:strings"
import rl "vendor:raylib"

ModalType :: enum {
	NONE,
	ENTRANCE_EXIT,
	LEVELS,
	SAVE_LEVEL_AS,
	TRIGGERS,
	TRIGGER_LIST,
	ENTITY_LIST,
}

show_entrance_exit_modal :: proc(state: ^LevelEditorState) {
	state.modal = .ENTRANCE_EXIT
}

show_levels_modal :: proc(state: ^LevelEditorState) {
	state.modal = .LEVELS
	load_all_levels(state)
}

show_save_level_as_modal :: proc(state: ^LevelEditorState) {
	state.modal = .SAVE_LEVEL_AS
}

show_triggers_modal :: proc(state: ^LevelEditorState) {
	state.modal = .TRIGGERS
}

show_trigger_list_modal :: proc(state: ^LevelEditorState) {
	state.modal = .TRIGGER_LIST
}

show_entity_list_modal :: proc(state: ^LevelEditorState) {
	state.modal = .ENTITY_LIST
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
			state.modal = .NONE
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
		scrolled_index := i32(i) - state.scroll_index
		if scrolled_index < 0 || scrolled_index > 8 {
			continue
		}

		rect := rl.Rectangle{15 + x, 15 + y + f32(scrolled_index * 50), width - 40, 50}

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
			{20 + x, 20 + y + f32(scrolled_index * 50)},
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

draw_entity_list_modal :: proc(state: ^LevelEditorState) {
	width: f32 = 790
	height: f32 = 240
	x: f32 = (f32(rl.GetScreenWidth()) - width) / 2
	y: f32 = (f32(rl.GetScreenHeight()) - height) / 2

	rl.DrawRectangleRec({x, y, width, height}, game.COLOR_DEEP_NIGHT)

	entity_x: f32 = x + 20
	entity_y: f32 = y + 20

	for type, i in game.EnemyType {
		texture := game.get_enemy_type_texture(type)
		texture_width := f32(texture.width * 4)
		texture_height := f32(texture.height * 4)

		rl.DrawTextureEx(texture, {entity_x, entity_y}, 0, 4, rl.WHITE)

		rec := rl.Rectangle{entity_x - 5, entity_y - 5, texture_width + 10, texture_height + 10}

		if rl.CheckCollisionPointRec(rl.GetMousePosition(), rec) {
			rl.DrawRectangleLinesEx(rec, 4, rl.ORANGE)
			if rl.IsMouseButtonPressed(.LEFT) {
				state.selected_entity_index = i32(i)
			}
		}
		if state.selected_entity_index == i32(i) {
			rl.DrawRectangleLinesEx(rec, 4, rl.RED)
		}

		entity_x += texture_width + 20
	}

	if rl.GuiButton({x + 20, y + 140, 150, 80}, "Left") {
		state.placing_entity_type = game.EnemyType(state.selected_entity_index)
		state.is_placing_entity = true
		state.direction = .LEFT
		close_modal(state)
	}
	if rl.GuiButton({x + 190, y + 140, 150, 80}, "Right") {
		state.placing_entity_type = game.EnemyType(state.selected_entity_index)
		state.is_placing_entity = true
		state.direction = .RIGHT
		close_modal(state)
	}
	if rl.GuiButton({x + 190 * 2, y + 140, 150, 80}, "Up") {
		state.placing_entity_type = game.EnemyType(state.selected_entity_index)
		state.is_placing_entity = true
		state.direction = .UP
		close_modal(state)
	}
	if rl.GuiButton({x + 190 * 3, y + 140, 150, 80}, "Down") {
		state.placing_entity_type = game.EnemyType(state.selected_entity_index)
		state.is_placing_entity = true
		state.direction = .DOWN
		close_modal(state)
	}
}

draw_modal :: proc(state: ^LevelEditorState) {
	rl.DrawRectangleRec(
		{0, 0, f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())},
		{0, 0, 0, 150},
	)

	switch state.modal {
	case .NONE:
	case .ENTRANCE_EXIT:
		draw_entrance_exit_modal(state)
	case .LEVELS:
		draw_levels_modal(state)
	case .SAVE_LEVEL_AS:
		draw_save_level_as_modal(state)
	case .TRIGGERS:
		draw_triggers_modal(state)
	case .TRIGGER_LIST:
		draw_trigger_list_modal(state)
	case .ENTITY_LIST:
		draw_entity_list_modal(state)
	}
}

update_modal :: proc(state: ^LevelEditorState) {
	if rl.IsKeyPressed(rl.KeyboardKey.ESCAPE) {
		close_modal(state)
	}

	if state.modal == .LEVELS {
		scroll := rl.GetMouseWheelMoveV().y
		state.scroll_index -= i32(scroll)
		if state.scroll_index < 0 {
			state.scroll_index = 0
		}

		// if i32(len(state.levels)) - state.scroll_index < 8 {
		// 	state.scroll_index += 1
		// }
	}
}

close_modal :: proc(state: ^LevelEditorState) {
	state.modal = .NONE
}
