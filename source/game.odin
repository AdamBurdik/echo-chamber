#+feature dynamic-literals

package game

import "core:c"
import "core:fmt"
import "core:log"
import "core:strings"
import rl "vendor:raylib"


// Global generic contants
DISPLAY_WIDTH :: 1920
DISPLAY_HEIGHT :: 1080

VIRTUAL_WIDTH :: 480
VIRTUAL_HEIGHT :: 270

TILE_SIZE :: i32(16)


// Later initialized stuff
virtual_texture: rl.RenderTexture
game_state: GameState

GameState :: struct {
	scene:                 Scene,
	gameplay_state:        GameplayState,
	level_editor_state:    LevelEditorState,
	market_state:          MarketState,
	trait_selection_state: TraitSelectionState,
	board:                 Board,
	queue:                 Queue,
	player:                Player,
	progress:              GameProgress,

	// Transition
	is_transitioning:      bool,
	transition_t:          f32,
	next_transition_scene: Scene,
	transition_run:        bool,

	// Traits
	trait_set:             bit_set[Trait],

	// Keyboard controls
	controls:              ControlsState,
}

init :: proc(
	level_editor_mode: bool = false,
	level_to_edit: string = "",
	editor_working_dir: string = "",
) {
	init_assets()
	load_level_data()

	game_state = {
		trait_set = {},
	}
	if level_editor_mode {
		switch_scene(&game_state, .LEVEL_EDITOR)
		game_state.level_editor_state.working_directory = editor_working_dir
		if len(level_to_edit) > 0 {
			open_level(&game_state.level_editor_state, level_to_edit)
		}
	} else {
		switch_scene(&game_state, .GAMEPLAY)
	}

	// Initialize systems and other stuff
	game_state.queue = Queue{}

	game_state.player = create_player()
	game_state.controls = {
		selected_card_index  = -1,
		market_element_index = -1,
		traits_element_index = -1,
	}

	game_state.progress = load_game_progress(&game_state)

	run = true
	when ODIN_OS == .JS {
		rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})
		rl.InitWindow(960, 540, "Game")
	} else {
		rl.SetConfigFlags({.FULLSCREEN_MODE, .WINDOW_RESIZABLE, .VSYNC_HINT})
		rl.InitWindow(DISPLAY_WIDTH, DISPLAY_HEIGHT, "Game")
	}
	rl.SetExitKey(.KEY_NULL)

	virtual_texture = rl.LoadRenderTexture(VIRTUAL_WIDTH, VIRTUAL_HEIGHT)
	rl.SetTextureFilter(virtual_texture.texture, .POINT)
	load_assets()

	create_board(&game_state)

	give_end_turn_cards(&game_state, 10)
}

update :: proc() {
	dt := rl.GetFrameTime()

	if game_state.is_transitioning {
		game_state.transition_t += dt / TRANSITION_DURATION
		if game_state.transition_t >= 1 {
			game_state.is_transitioning = false
			game_state.transition_t = 0
		}
		if game_state.transition_t >= 0.5 && !game_state.transition_run {
			switch_scene(&game_state, game_state.next_transition_scene)
			game_state.transition_run = true
		}
	}

	if rl.IsKeyPressed(rl.KeyboardKey.F4) {
		transition_to_market(&game_state)
	}
	if rl.IsKeyPressed(rl.KeyboardKey.F5) {
		transition_to_trait_selection(&game_state)
	}

	switch game_state.scene {
	case .MAIN_MENU:

	case .GAMEPLAY:
		update_gameplay_scene(dt, &game_state)
	case .DEATH_SCREEN:
		update_death_screen(&game_state)
	case .LEVEL_EDITOR:
		update_level_editor(&game_state.level_editor_state)
	case .MARKET:
		update_market(dt, &game_state)
	case .TRAIT_SELECTION:
		update_trait_selection(&game_state)
	}

	// -- Virtual Drawing --
	rl.BeginTextureMode(virtual_texture)
	{
		rl.ClearBackground(COLOR_VOID)
		switch game_state.scene {
		case .MAIN_MENU:

		case .GAMEPLAY:
			draw_gameplay_scene(&game_state)
		case .DEATH_SCREEN:
			draw_death_screen()
		case .LEVEL_EDITOR:
			draw_level_editor(&game_state)
		case .MARKET:
			draw_market(&game_state)
		case .TRAIT_SELECTION:
			draw_trait_selection(&game_state)
		}

		if game_state.is_transitioning {
			if game_state.transition_t < 0.5 {
				alpha := map_range(game_state.transition_t, 0, 0.5, 0, 255)

				rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
			} else {
				alpha := map_range(game_state.transition_t, 0.5, 1, 255, 0)

				rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
			}
		}
	}
	rl.EndTextureMode()

	// -- Actual Drawing --
	rl.BeginDrawing()
	{
		rl.ClearBackground(COLOR_VOID)

		scale, offset := view_transform()
		sourceRec := rl.Rectangle{0, 0, VIRTUAL_WIDTH, -VIRTUAL_HEIGHT}
		destRec := rl.Rectangle{offset.x, offset.y, VIRTUAL_WIDTH * scale, VIRTUAL_HEIGHT * scale}
		rl.DrawTexturePro(virtual_texture.texture, sourceRec, destRec, {0, 0}, 0, rl.WHITE)

		when ODIN_DEBUG {
			rl.DrawText(
				strings.clone_to_cstring(
					fmt.tprintf(
						"Player pos: %d; %d",
						game_state.player.grid_pos.x,
						game_state.player.grid_pos.y,
					),
					allocator = context.temp_allocator,
				),
				10,
				10,
				30,
				rl.GREEN,
			)
			rl.DrawText(
				strings.clone_to_cstring(
					fmt.tprintf("Level id: %s", game_state.board.current_level_id),
				),
				10,
				40,
				30,
				rl.GREEN,
			)
			rl.DrawText(
				strings.clone_to_cstring(
					fmt.tprintf("Cached levels: %d", len(game_state.board.cached_levels)),
				),
				10,
				70,
				30,
				rl.GREEN,
			)
			rl.DrawFPS(10, 100)
		}
	}

	rl.EndDrawing()

	// Anything allocated using temp allocator is invalid after this.
	free_all(context.temp_allocator)
}

// In a web build, this is called when browser changes size. Remove the
// `rl.SetWindowSize` call if you don't want a resizable game.
parent_window_size_changed :: proc(w, h: int) {
	rl.SetWindowSize(c.int(w), c.int(h))
}

shutdown :: proc() {
	rl.CloseWindow()
}

should_run :: proc() -> bool {
	when ODIN_OS != .JS {
		// Never run this proc in browser. It contains a 16 ms sleep on web!
		if rl.WindowShouldClose() {
			run = false
		}
	}

	return run
}
