package level_editor

import game "../game"
import "core:log"
import "core:math"
import rl "vendor:raylib"

SIDE_PANEL_WIDTH :: 500
SIDE_PANEL_MARGIN :: 25

TILE_SIZE :: 16
TILE_SCALE :: 4
TILE_SIZE_SCALED :: TILE_SIZE * TILE_SCALE

TILE_GRID_COLUMNS :: 5
TILE_GRID_ROWS := i32(math.ceil(f32(game.TILE_AMOUNT) / f32(TILE_GRID_COLUMNS)))
TILE_GRID_GAP :: 5

WALL_GRID_COLUMNS :: 5
WALL_GRID_ROWS := i32(math.ceil(f32(game.WALL_AMOUNT) / f32(WALL_GRID_COLUMNS)))
WALL_GRID_GAP :: TILE_GRID_GAP

ELEMENT_GAP :: 20

SELECTED_OUTLINE_THICHKNESS :: 5

deselect_all_shit :: proc(state: ^LevelEditorState) {
	state.placing_tile_id = -1
	state.placing_wall_id = -1
	state.is_placing_entrance = false
	state.is_placing_spawn = false
	state.is_placing_lootable_spawn = false
}

draw_tiles :: proc(state: ^LevelEditorState) {
	// Tile selection
	tile_x: f32 = SIDE_PANEL_MARGIN
	tile_y: f32 = SIDE_PANEL_MARGIN
	for i: i32 = 0; i < game.TILE_AMOUNT; i += 1 {

		game.draw_tile_texture(i, {tile_x, tile_y}, TILE_SCALE)

		rec := rl.Rectangle{tile_x, tile_y, TILE_SIZE_SCALED, TILE_SIZE_SCALED}

		if state.placing_tile_id == i {
			rl.DrawRectangleLinesEx(rec, SELECTED_OUTLINE_THICHKNESS, rl.RED)
		}

		if rl.CheckCollisionPointRec(rl.GetMousePosition(), rec) {
			rl.DrawRectangleLinesEx(rec, SELECTED_OUTLINE_THICHKNESS, game.COLOR_PEACH)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				deselect_all_shit(state)
				state.placing_tile_id = i
			}
		}

		tile_x += TILE_SIZE_SCALED + TILE_GRID_GAP
		if tile_x + TILE_SIZE_SCALED >= SIDE_PANEL_WIDTH {
			tile_x = SIDE_PANEL_MARGIN
			tile_y += TILE_SIZE_SCALED + TILE_GRID_GAP
		}
	}

	// Idk
	// rl.GuiSetStyle(.DEFAULT, i32(rl.GuiDefaultProperty.TEXT_SIZE), 32)
	// result := rl.GuiDropdownBox(
	// 	{
	// 		SIDE_PANEL_MARGIN,
	// 		SIDE_PANEL_MARGIN +
	// 		f32(TILE_GRID_ROWS) * TILE_SIZE_SCALED +
	// 		f32(TILE_GRID_ROWS) * TILE_GRID_GAP +
	// 		ELEMENT_GAP,
	// 		(SIDE_PANEL_WIDTH - SIDE_PANEL_MARGIN * 2) / 2,
	// 		50,
	// 	},
	// 	"Hello;Fricking;World;:O;Im;Tired",
	// 	&state.spawns_selected,
	// 	state.spawns_dropdown_active,
	// )
	// if result > 0 {
	// 	state.spawns_dropdown_active = !state.spawns_dropdown_active
	// 	log.infof("Clicked: %d", state.spawns_selected)
	// }
}

draw_walls :: proc(state: ^LevelEditorState) {
	wall_x: f32 = SIDE_PANEL_MARGIN
	wall_y: f32 =
		SIDE_PANEL_MARGIN +
		f32(TILE_GRID_ROWS) * TILE_SIZE_SCALED +
		f32(TILE_GRID_ROWS) * TILE_GRID_GAP +
		ELEMENT_GAP * 2
	for i: i32 = 0; i < game.WALL_AMOUNT; i += 1 {

		game.draw_wall_texture(i, {wall_x, wall_y}, TILE_SCALE)

		rec := rl.Rectangle{wall_x, wall_y, TILE_SIZE_SCALED, TILE_SIZE_SCALED}

		if state.placing_wall_id == i {
			rl.DrawRectangleLinesEx(rec, SELECTED_OUTLINE_THICHKNESS, rl.RED)
		}

		if rl.CheckCollisionPointRec(rl.GetMousePosition(), rec) {
			rl.DrawRectangleLinesEx(rec, SELECTED_OUTLINE_THICHKNESS, game.COLOR_PEACH)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				deselect_all_shit(state)
				state.placing_wall_id = i
			}
		}

		wall_x += TILE_SIZE_SCALED + WALL_GRID_GAP
		if wall_x + TILE_SIZE_SCALED >= SIDE_PANEL_WIDTH {
			wall_x = SIDE_PANEL_MARGIN
			wall_y += TILE_SIZE_SCALED + WALL_GRID_GAP
		}
	}
}

active: i32
secret_view_active: bool

draw_buttons :: proc(state: ^LevelEditorState) {
	x: f32 = SIDE_PANEL_MARGIN
	y: f32 =
		SIDE_PANEL_MARGIN +
		f32(TILE_GRID_ROWS) * TILE_SIZE_SCALED +
		f32(TILE_GRID_ROWS) * TILE_GRID_GAP +
		ELEMENT_GAP * 2 +
		f32(WALL_GRID_ROWS) * TILE_SIZE_SCALED +
		f32(WALL_GRID_ROWS) * WALL_GRID_GAP +
		ELEMENT_GAP * 2

	if state.is_placing_entrance {
		rl.DrawRectangleRec(
			{
				x - SELECTED_OUTLINE_THICHKNESS,
				y - SELECTED_OUTLINE_THICHKNESS,
				200 + SELECTED_OUTLINE_THICHKNESS * 2,
				70 + SELECTED_OUTLINE_THICHKNESS * 2,
			},
			rl.RED,
		)
	}

	rl.GuiSetStyle(.DEFAULT, i32(rl.GuiDefaultProperty.TEXT_SIZE), 32)
	if rl.GuiButton({x, y, 200, 70}, "Enter/Exit") {
		previous := state.is_placing_entrance
		deselect_all_shit(state)
		state.is_placing_entrance = !previous
	}

	if state.is_placing_spawn {
		rl.DrawRectangleRec(
			{
				x - SELECTED_OUTLINE_THICHKNESS + 220,
				y - SELECTED_OUTLINE_THICHKNESS,
				200 + SELECTED_OUTLINE_THICHKNESS * 2,
				70 + SELECTED_OUTLINE_THICHKNESS * 2,
			},
			rl.RED,
		)
	}

	if rl.GuiButton({x + 220, y, 200, 70}, "Spawn") {
		previous := state.is_placing_spawn
		deselect_all_shit(state)
		state.is_placing_spawn = !previous
	}

	if rl.GuiButton({x, y + 90, 200, 70}, "Levels") {
		deselect_all_shit(state)
		show_levels_modal(state)
	}

	if rl.GuiButton({x + 220, y + 90, 200, 70}, "Triggers") {
		deselect_all_shit(state)
		show_triggers_modal(state)
	}

	if rl.GuiButton({x, y + 180, 200, 70}, "Entities") {
		deselect_all_shit(state)
		show_entity_list_modal(state)
	}

	if rl.GuiButton({x + 220, y + 180, 200, 70}, "Lootable") {
		deselect_all_shit(state)
		state.is_placing_lootable_spawn = true
	}
}

draw_side_panel :: proc(state: ^LevelEditorState) {
	rl.DrawRectangleRec({0, 0, SIDE_PANEL_WIDTH, f32(rl.GetScreenHeight())}, game.COLOR_VOID)
	draw_tiles(state)
	draw_walls(state)
	draw_buttons(state)

	// result := rl.GuiTextInputBox(
	// 	{100, 100, 200, 200},
	// 	"Hello",
	// 	"hello",
	// 	"idk",
	// 	10,
	// 	"test",
	// 	&active,
	// 	&secret_view_active,
	// )
}

update_side_panel :: proc(state: ^LevelEditorState) {

}
