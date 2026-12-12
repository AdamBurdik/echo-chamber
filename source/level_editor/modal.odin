package level_editor

import "../game"
import "core:fmt"
import "core:strings"
import rl "vendor:raylib"

ModalType :: enum {
	None,
	EntranceExit,
}

show_entrance_exit_modal :: proc(state: ^LevelEditorState) {
	state.modal = .EntranceExit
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
			state.entrances[state.tile_pos] = game.LevelEntrance {
				id        = fmt.aprintf("%d", len(state.entrances), context.allocator),
				coord     = state.tile_pos,
				direction = dir,
			}
			exit_dir := game.get_oposite_direction(dir)
            dir_vector := game.get_direction_vector(exit_dir)
			exit_pos := game.Coord{state.tile_pos.x + i32(dir_vector.x), state.tile_pos.y + i32(dir_vector.y)}

			state.exits[exit_pos] = game.LevelExit {
				id        = fmt.aprintf("%d", len(state.exits), context.allocator),
				coord     = exit_pos,
				direction = exit_dir,
			}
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
	}
}

update_modal :: proc(state: ^LevelEditorState) {

}
