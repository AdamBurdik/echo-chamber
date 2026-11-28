#+feature dynamic-literals

package game

import "core:c"
import "core:fmt"
import "core:strings"
import rl "vendor:raylib"


// Global generic contants
DISPLAY_WIDTH :: 1920
DISPLAY_HEIGHT :: 1080

VIRTUAL_WIDTH :: 480
VIRTUAL_HEIGHT :: 270

TILE_SIZE :: i32(16)


// Later initialized stuff
board: Board
virtual_texture: rl.RenderTexture
queue: Queue
player: Player
game_state: GameState

GameState :: struct {
	scene:       Scene,
	scene_state: SceneState,
}

init :: proc() {
	init_assets()

	game_state = {}
	switch_scene(&game_state, Scene.GAMEPLAY)

	// Initialize systems and other stuff
	board = create_board()
	queue = Queue{}

	add_card_to_action(
		&queue,
		Card {
			icon = .ARROW,
			lines = [dynamic]string{"Move 1 tile", "forward"},
			actions = {ActionMove{distance = 1}},
			is_selected = false,
			is_echo = true,
			is_hovered = false,
		},
	)
	add_card_to_action(
		&queue,
		Card {
			icon = .HEART,
			lines = [dynamic]string{"Instant heal", "25HP"},
			actions = {ActionInstantHeal{amount = 25}},
			is_selected = false,
			is_echo = true,
			is_hovered = false,
		},
	)
	add_card_to_action(
		&queue,
		Card {
			icon = .CLOCKWISE,
			lines = [dynamic]string{"Rotate right"},
			actions = {ActionRotate{anti_clockwise = false}},
			is_selected = false,
			is_echo = false,
			is_hovered = false,
		},
	)
	for i := 0; i < 7; i += 1 {
		add_card_to_action(
			&queue,
			Card {
				icon = .CLOCKWISE,
				lines = [dynamic]string{"Rotate right"},
				actions = {ActionRotate{anti_clockwise = false}},
				is_selected = false,
				is_echo = false,
				is_hovered = false,
			},
		)
	}

	player = Player {
		grid_pos         = {0, 0},
		direction        = .DOWN,
		max_health       = 100,
		health           = 90,
		experience       = 50,
		required_xp      = 150,
		xp_level         = 2,
		level_multiplier = 1,
	}

	run = true
	rl.SetConfigFlags({.FULLSCREEN_MODE, .WINDOW_RESIZABLE, .VSYNC_HINT})
	rl.InitWindow(DISPLAY_WIDTH, DISPLAY_HEIGHT, "Hello! Odin + Raylib on the web __float__")

	virtual_texture = rl.LoadRenderTexture(VIRTUAL_WIDTH, VIRTUAL_HEIGHT)
	rl.SetTextureFilter(virtual_texture.texture, .POINT)
	load_assets()

	// Anything in `assets` folder is available to load.
	// texture = rl.LoadTexture("assets/round_cat.png")

	// A different way of loading a texture: using `read_entire_file` that works
	// both on desktop and web. Note: You can import `core:os` and use
	// `os.read_entire_file`. But that won't work on web. Emscripten has a way
	// to bundle files into the build, and we access those using this
	// special `read_entire_file`.
	// if long_cat_data, long_cat_ok := read_entire_file("assets/long_cat.png", context.temp_allocator); long_cat_ok {
	// 	long_cat_img := rl.LoadImageFromMemory(".png", raw_data(long_cat_data), c.int(len(long_cat_data)))
	// 	texture2 = rl.LoadTextureFromImage(long_cat_img)

	// 	rl.UnloadImage(long_cat_img)
	// }
}

update :: proc() {
	dt := rl.GetFrameTime()

	sourceRec := rl.Rectangle{0, 0, VIRTUAL_WIDTH, -VIRTUAL_HEIGHT}
	destRec := rl.Rectangle{0, 0, DISPLAY_WIDTH, DISPLAY_HEIGHT}
	origin := rl.Vector2{0, 0}

	switch &state in &game_state.scene_state {
	case GameplayState:
		update_gameplay_scene(dt, &queue, &player, &board, &state)
	}

	// -- Virtual Drawing --
	rl.BeginTextureMode(virtual_texture)
	{
		rl.ClearBackground({0, 0, 0, 255})

		switch &state in &game_state.scene_state {
		case GameplayState:
			draw_gameplay_scene(&queue, &player, &board, &state)
		}
	}
	rl.EndTextureMode()

	// -- Actual Drawing --
	rl.BeginDrawing()
	{
		rl.ClearBackground({0, 0, 0, 255})
		rl.DrawTexturePro(virtual_texture.texture, sourceRec, destRec, origin, 0, rl.WHITE)

		rl.DrawText(
			strings.clone_to_cstring(
				fmt.tprintf("Player pos: %d; %d", player.grid_pos.x, player.grid_pos.y),
			),
			10,
			10,
			30,
			rl.GREEN,
		)
		rl.DrawFPS(10, 50)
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
