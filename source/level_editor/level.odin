package level_editor

import game "../game"
import "core:log"
import "core:math"
import rl "vendor:raylib"

MIN_ZOOM_LEVEL :: 0.1
MAX_ZOOM_LEVEL :: 5

draw_centered_arrow :: proc(
	center: rl.Vector2,
	dir: game.CardinalDirection,
	length: f32 = 40.0,
	thickness: f32 = 4.0,
	head_size: f32 = 12.0,
	color: rl.Color = rl.RED,
) {
	half_len := length * 0.5
	// Ensure the head doesn't exceed total length
	actual_head := min(head_size, length * 0.8)

	// Unit direction vector and perpendicular vector
	fwd: rl.Vector2
	perp: rl.Vector2

	switch dir {
	case .UP:
		fwd = {0, -1}
		perp = {1, 0}
	case .DOWN:
		fwd = {0, 1}
		perp = {-1, 0}
	case .LEFT:
		fwd = {-1, 0}
		perp = {0, -1}
	case .RIGHT:
		fwd = {1, 0}
		perp = {0, 1}
	}

	// Calculate key points along the forward axis relative to `center`
	tail := center - fwd * half_len
	tip := center + fwd * half_len
	neck := tip - fwd * actual_head

	// 1. Draw the shaft from tail to neck
	rl.DrawLineEx(tail, neck, thickness, color)

	// 2. Calculate triangle vertices for the arrowhead
	// (Raylib requires counter-clockwise winding order for DrawTriangle)
	head_half_width := actual_head * 0.65
	left_corner := neck - perp * head_half_width
	right_corner := neck + perp * head_half_width

	// Because screen Y increases downwards, winding order flips compared to standard math coords:
	// tip -> left_corner -> right_corner is counter-clockwise in screen space.
	rl.DrawTriangle(tip, left_corner, right_corner, color)
}

draw_level :: proc(state: ^LevelEditorState) {
	for coord, tile in state.tiles {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		game.draw_tile_texture(tile.type, {x, y}, TILE_SCALE * state.zoom_level)
	}

	for coord, wall in state.walls {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		game.draw_wall_texture(wall.type, {x, y}, TILE_SCALE * state.zoom_level)
	}

	for coord, entrance in state.entrances {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		draw_centered_arrow(
			{
				x + (TILE_SIZE * TILE_SCALE * state.zoom_level) / 2,
				y + (TILE_SIZE * TILE_SCALE * state.zoom_level) / 2,
			},
			entrance.direction,
			color = rl.GREEN,
			thickness = 4 * state.zoom_level,
		)
	}

	for coord, exit in state.exits {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		draw_centered_arrow(
			{
				x + (TILE_SIZE * TILE_SCALE * state.zoom_level) / 2,
				y + (TILE_SIZE * TILE_SCALE * state.zoom_level) / 2,
			},
			exit.direction,
			color = rl.RED,
			thickness = 4 * state.zoom_level,
		)
	}

	for coord, spawn in state.spawns {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		rl.DrawRectangleRec(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			{255, 255, 0, 50},
		)
		rl.DrawRectangleLinesEx(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			SELECTED_OUTLINE_THICHKNESS,
			{255, 255, 0, 100},
		)
	}
	for trigger in state.triggers {
		coord := trigger.coord

		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		rl.DrawRectangleRec(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			{0, 255, 255, 50},
		)
		rl.DrawRectangleLinesEx(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			SELECTED_OUTLINE_THICHKNESS,
			{0, 255, 255, 100},
		)
	}
	for coord, &enemy in state.entities {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		texture := game.get_enemy_texture(&enemy)

		rl.DrawTextureEx(texture, {x, y}, 0, TILE_SCALE * state.zoom_level, rl.WHITE)
	}

	for coord, spawn in state.lootable_spawns {
		x := f32(coord.x * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.x
		y := f32(coord.y * TILE_SIZE * TILE_SCALE) * state.zoom_level + state.camera_offset.y

		rl.DrawRectangleRec(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			{255, 0, 255, 50},
		)
		rl.DrawRectangleLinesEx(
			{x, y, TILE_SIZE_SCALED * state.zoom_level, TILE_SIZE_SCALED * state.zoom_level},
			SELECTED_OUTLINE_THICHKNESS,
			{255, 0, 255, 100},
		)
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


	grid_x := i32(
		math.floor(
			(mouse_pos.x - state.camera_offset.x) / f32(TILE_SIZE * TILE_SCALE * state.zoom_level),
		),
	)
	grid_y := i32(
		math.floor(
			(mouse_pos.y - state.camera_offset.y) / f32(TILE_SIZE * TILE_SCALE * state.zoom_level),
		),
	)

	if state.placing_tile_id != -1 {
		// Tile placing
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.tiles[{grid_x, grid_y}] = {state.placing_tile_id}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.tiles, {grid_x, grid_y})
		}
	}
	if state.placing_wall_id != -1 {
		// Wall placing
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.walls[{grid_x, grid_y}] = {state.placing_wall_id}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.walls, {grid_x, grid_y})
		}
	}
	if state.is_placing_entrance {
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			show_entrance_exit_modal(state)
			state.tile_pos = {grid_x, grid_y}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.entrances, {grid_x, grid_y})
			delete_key(&state.exits, {grid_x, grid_y})
		}
	}
	if state.is_placing_spawn {
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.spawns[{grid_x, grid_y}] = game.LevelSpawn {
				coord = {grid_x, grid_y},
			}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.spawns, {grid_x, grid_y})
		}
	}

	if state.is_placing_trigger {
		if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
			state.placing_trigger.coord = {grid_x, grid_y}
			append(&state.triggers, state.placing_trigger)
		} else if rl.IsMouseButtonReleased(rl.MouseButton.RIGHT) {
			state.trigger_list_coord = {grid_x, grid_y}
			show_trigger_list_modal(state)
		}
	}
	if state.is_placing_entity {
		// Entity placing
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.entities[{grid_x, grid_y}] = {
				coord      = {grid_x, grid_y},
				type       = state.placing_entity_type,
				direction  = state.direction,
				health     = 999999,
				max_health = 999999,
			}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.entities, {grid_x, grid_y})
		}
	}
	if state.is_placing_lootable_spawn {
		// Lootable spawn placing
		if rl.IsMouseButtonDown(rl.MouseButton.LEFT) {
			state.lootable_spawns[{grid_x, grid_y}] = {
				coord = {grid_x, grid_y},
			}
		} else if rl.IsMouseButtonDown(rl.MouseButton.RIGHT) {
			delete_key(&state.lootable_spawns, {grid_x, grid_y})
		}
	}


	state.zoom_level += rl.GetMouseWheelMove() * 0.05
	if state.zoom_level < MIN_ZOOM_LEVEL {
		state.zoom_level = MIN_ZOOM_LEVEL
	} else if state.zoom_level > MAX_ZOOM_LEVEL {
		state.zoom_level = MAX_ZOOM_LEVEL
	}
}
