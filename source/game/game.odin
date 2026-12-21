#+feature dynamic-literals

package game

import "core:c"
import "core:fmt"
import "core:log"
import random "core:math/rand"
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
	scene:                  Scene,
	market_state:           MarketState,
	gameplay_state:         GameplayState,
	trait_selection_state:  TraitSelectionState,
	main_menu_state:        MainMenuState,
	board:                  Board,
	queue:                  Queue,
	player:                 Player,
	progress:               GameProgress,

	// Transition
	is_transitioning:       bool,
	transition_t:           f32,
	next_transition_scene:  Scene,
	transition_run:         bool,

	// Traits
	trait_set:              bit_set[Trait],

	// Keyboard controls
	controls:               ControlsState,

	// Market instances
	instances:              map[i32][6]Unlockable,

	// Screen shaking
	screen_shake_t:         f32,
	screen_shake_duration:  f32,
	screen_shake_intensity: f32,
}

init :: proc() {
	init_assets()
	load_level_data()

	game_state.progress = load_game_progress(&game_state)

	run = true
	when ODIN_OS == .JS {
		rl.SetConfigFlags({.WINDOW_RESIZABLE, .VSYNC_HINT})
		rl.InitWindow(960, 540, "Echo Chamber")
	} else {
		rl.SetConfigFlags({.FULLSCREEN_MODE, .WINDOW_RESIZABLE, .VSYNC_HINT})
		rl.InitWindow(DISPLAY_WIDTH, DISPLAY_HEIGHT, "Echo Chamber")
	}
	rl.SetExitKey(.KEY_NULL)

	virtual_texture = rl.LoadRenderTexture(VIRTUAL_WIDTH, VIRTUAL_HEIGHT)
	rl.SetTextureFilter(virtual_texture.texture, .POINT)
	load_assets()

	rl.SetWindowIcon(icon)
	defer rl.UnloadImage(icon)

	switch_scene(&game_state, .MAIN_MENU)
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

	update_effects(dt, &game_state)

	switch game_state.scene {
	case .MAIN_MENU:
		update_main_menu(dt, &game_state)
	case .GAMEPLAY:
		update_gameplay_scene(dt, &game_state)
	case .DEATH_SCREEN:
		update_death_screen(&game_state)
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
			draw_main_menu(&game_state)
		case .GAMEPLAY:
			draw_gameplay_scene(&game_state)
		case .DEATH_SCREEN:
			draw_death_screen()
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
		if game_state.screen_shake_t > 0 {
			destRec.x += game_state.screen_shake_intensity * f32(random.int32_range(-1, 1))
			destRec.y += game_state.screen_shake_intensity * f32(random.int32_range(-1, 1))
		}

		if game_state.screen_shake_t > 0 {
			rl.BeginShaderMode(echo_explosion_shader)
			rl.DrawTexturePro(virtual_texture.texture, sourceRec, destRec, {0, 0}, 0, rl.WHITE)
			rl.EndShaderMode()
		} else {
			rl.DrawTexturePro(virtual_texture.texture, sourceRec, destRec, {0, 0}, 0, rl.WHITE)
		}

		when ODIN_DEBUG {
			debug_lines := [?]cstring {
				fmt.ctprintf(
					"Player pos: %d; %d",
					game_state.player.grid_pos.x,
					game_state.player.grid_pos.y,
				),
				fmt.ctprintf("Level id: %s", game_state.board.current_level_id),
				fmt.ctprintf("Cached levels: %d", len(game_state.board.cached_levels)),
				fmt.ctprintf(
					"Non Explored Branches: %d",
					game_state.gameplay_state.non_explored_branches,
				),
				fmt.ctprintf("Stack capacity: %d", get_stack_capacity(&game_state)),
				fmt.ctprintf("Echo capacity: %d", get_echo_capacity(&game_state)),
				fmt.ctprintf("FPS: %d", rl.GetFPS()),
				fmt.ctprintf("Threat level: %d", game_state.gameplay_state.threat_budget),
			}

			y: i32 = 10
			line_height: i32 = 25

			for line in debug_lines {
				rl.DrawText(line, 10, y, 20, rl.GREEN)
				y += line_height
			}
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
