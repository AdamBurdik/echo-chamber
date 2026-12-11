package level_editor

import game "../game"
import "core:math"
import rl "vendor:raylib"

draw_level :: proc(state: ^LevelEditorState) {
	for coord, tile in state.tiles {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) + state.camera_offset.y

		rl.DrawTextureEx(game.get_tile_texture(tile.tile_id), {x, y}, 0, TILE_SCALE, rl.WHITE)
	}
}

update_level :: proc(state: ^LevelEditorState) {
	if is_mouse_in_sidepanel() {
		return
	}
	mouse_pos := rl.GetMousePosition()

	// Camera movement
	if rl.IsMouseButtonPressed(rl.MouseButton.MIDDLE) {
		state.moving_mouse_pos = mouse_pos
		state.is_moving_camera = true
	}
	if rl.IsMouseButtonReleased(rl.MouseButton.MIDDLE) {
		state.is_moving_camera = false
	}

	if state.is_moving_camera {
		delta_x := mouse_pos.x - state.moving_mouse_pos.x
		delta_y := mouse_pos.y - state.moving_mouse_pos.y
		state.camera_offset.x += delta_x
		state.camera_offset.y += delta_y
		state.moving_mouse_pos = mouse_pos
	}


	grid_x := i32(math.floor((mouse_pos.x - state.camera_offset.x) / f32(TILE_SIZE * TILE_SCALE)))
	grid_y := i32(math.floor((mouse_pos.y - state.camera_offset.y) / f32(TILE_SIZE * TILE_SCALE)))

	if state.placing_tile_id != -1 {
		// Tile placing
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.tiles[{grid_x, grid_y}] = {state.placing_tile_id}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
            delete_key(&state.tiles, {grid_x, grid_y})
		}

	}


}
