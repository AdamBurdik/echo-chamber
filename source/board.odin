package game

import "core:container/queue"
import "core:fmt"
import "core:log"
import random "core:math/rand"
import "core:strings"
import rl "vendor:raylib"

BOARD_GRID_WIDTH :: 21
BOARD_GRID_HEIGHT :: 21
BOARD_RENDER_DISTANCE :: 10
BOARD_WIDTH :: BOARD_GRID_WIDTH * TILE_SIZE
BOARD_HEIGHT :: BOARD_GRID_HEIGHT * TILE_SIZE
BOARD_ORIGIN :: rl.Vector2 {
	// (VIRTUAL_WIDTH - BOARD_GRID_WIDTH) / 2.5,
	// (VIRTUAL_HEIGHT - BOARD_GRID_HEIGHT) / 2,
	180,
	138,
}

// TODO: Remove this
cultist_spawned := false

Coord :: struct {
	x: i32,
	y: i32,
}

Tile :: struct {
	tile_id: i32,
}

Board :: struct {
	grid:          map[Coord]Tile,
	enemies:       [dynamic]Enemy,

	// Using raylib vector for camera offset, to make it smoother and not jittery
	camera_offset: rl.Vector2,
	level:         Level,
}

create_board :: proc() -> Board {
	board := Board{}
	board.grid = make(map[Coord]Tile)

	return board
}

get_surrounding_coords :: proc(center: Coord, radius: i32) -> []Coord {
	width := radius * 2 + 1
	// Using temp allocation cause this function is expected to be just for rendering tiles
	array := make([]Coord, width * width, context.temp_allocator)

	i := 0
	for y := center.y - radius; y <= center.y + radius; y += 1 {
		for x := center.x - radius; x <= center.x + radius; x += 1 {
			array[i] = {x, y}
			i += 1
		}
	}

	return array
}

get_tile :: proc(board: ^Board, coord: Coord) -> (bool, Tile) {
	tile, exists := board.grid[coord]
	if exists {
		return true, tile
	}

	// // TODO: Do some random generation or smth idk
	// tile = Tile{0}
	// board.grid[coord] = tile

	// random := random.int32_range(0, 100)
	// type := EnemyType.GOBLIN

	// if random <= 1 {
	// 	type = .CULTIST
	// } else if (random <= 8) {
	// 	type = .SLIME_FULL
	// } else if (random <= 16) {
	// 	type = .GOBLIN
	// 	cultist_spawned = true
	// }

	// if (random <= 3) {
	// 	append(&board.enemies, Enemy{coord = coord, type = type, health = 100, direction = .DOWN, hit_overlay_t = 0})
	// }


	return false, tile
}

draw_board :: proc(board: ^Board, player: ^Player) {
	surrounding := get_surrounding_coords(player.grid_pos, BOARD_RENDER_DISTANCE)

	for coord in surrounding {
		exists, tile := get_tile(board, coord)
		if !exists {
			continue
		}

		grid_x := coord.x
		grid_y := coord.y

		x := BOARD_ORIGIN.x + f32((grid_x - player.grid_pos.x) * TILE_SIZE) + board.camera_offset.x
		y := BOARD_ORIGIN.y + f32((grid_y - player.grid_pos.y) * TILE_SIZE) + board.camera_offset.y

		rl.DrawTextureEx(get_tile_texture(tile.tile_id), {x, y}, 0, 1, rl.WHITE)
	}

	if is_level_transitioning {
		if level_transition_t < 0.5 {
			alpha := map_range(level_transition_t, 0, 0.5, 0, 255)

			rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
		} else {
			alpha := map_range(level_transition_t, 0.5, 1, 255, 0)

			rl.DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, rl.Color{0, 0, 0, u8(alpha)})
		}
	}
}

get_path_to_player :: proc(board: ^Board, start: Coord, player: ^Player) -> [dynamic]Coord {
	return search_path(board, start, player.grid_pos)
}

get_enemy_at :: proc(board: ^Board, coord: Coord) -> (bool, ^Enemy) {
	for &enemy in board.enemies {
		if enemy.coord == coord {
			return true, &enemy
		}
	}
	return false, {}
}
