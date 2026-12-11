package level_editor

import game "../game"
import "core:log"
import rl "vendor:raylib"

SIDE_PANEL_WIDTH :: 500
SIDE_PANEL_MARGIN :: 25

TILE_COUNT :: 5
TILE_SIZE :: 16
TILE_SCALE :: 5
TILE_GRID_GAP :: 10

draw_tiles :: proc(state: ^LevelEditorState) {
	// Tile selection
	clicked_any := false
	for i: i32 = 0; i < TILE_COUNT; i += 1 {

		x: f32 = SIDE_PANEL_MARGIN + f32(i) * TILE_SIZE * TILE_SCALE + f32(i * TILE_GRID_GAP)
		y: f32 = SIDE_PANEL_MARGIN

		rl.DrawTextureEx(game.get_tile_texture(i), {x, y}, 0, TILE_SCALE, rl.WHITE)
		rec := rl.Rectangle{x, y, TILE_SIZE * TILE_SCALE, TILE_SIZE * TILE_SCALE}

		if state.placing_tile_id == i {
			rl.DrawRectangleLinesEx(rec, 5, rl.RED)
		}

		if rl.CheckCollisionPointRec(rl.GetMousePosition(), rec) {
			rl.DrawRectangleLinesEx(rec, 5, rl.ORANGE)

			if rl.IsMouseButtonPressed(rl.MouseButton.LEFT) {
				state.placing_tile_id = i
				clicked_any = true
			}
		}
	}

	// Idk
    rl.GuiSetStyle(.DEFAULT, i32(rl.GuiDefaultProperty.TEXT_SIZE), 32)
	result := rl.GuiDropdownBox(
		{SIDE_PANEL_MARGIN, 100, SIDE_PANEL_WIDTH - SIDE_PANEL_MARGIN * 2, 100},
		"Hello;Fricking;World;:O;Im;Tired",
		&state.spawns_selected,
		state.spawns_dropdown_active,
	)
	if result > 0 {
		state.spawns_dropdown_active = !state.spawns_dropdown_active
		log.infof("Clicked: %d", state.spawns_selected)
	}
}

draw_side_panel :: proc(state: ^LevelEditorState) {
	rl.DrawRectangleRec({0, 0, SIDE_PANEL_WIDTH, f32(rl.GetScreenHeight())}, rl.GRAY)
	draw_tiles(state)
}

update_side_panel :: proc(state: ^LevelEditorState) {

}
