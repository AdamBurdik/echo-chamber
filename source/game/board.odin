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

Coord :: struct {
	x: i32,
	y: i32,
}

Tile :: struct {
	type: i32,
}

Wall :: struct {
	type: i32,
}

CachedLevel :: struct {
	tiles:       map[Coord]Tile,
	walls:       map[Coord]LevelWall,
	enemies:     [dynamic]Enemy,
	exits:       map[Coord]CachedLevelExit,
	entrances:   map[Coord]LevelEntrance,
	triggers:    []LevelTrigger,
	spawns:      map[Coord]LevelSpawn,
	traps:       map[Coord]LevelTrap,
	lootables:   map[Coord]CachedLootableType,
	is_explored: bool,
}

CachedLevelExit :: struct {
	id:           string,
	coord:        Coord,
	next_level:   string,
	entrance_id:  string,
	direction:    CardinalDirection,
	is_generated: bool,
}

CachedLootableType :: enum {
	CRYSTAL,
}

Board :: struct {
	current_level_id: string,
	cached_levels:    map[string]CachedLevel,
	// Using raylib vector for camera offset, to make it smoother and not jittery
	camera_offset:    rl.Vector2,
}

create_board :: proc(game_state: ^GameState) {
	game_state.board = {}
	game_state.board.current_level_id = "0"

	// Load first two static levels
	load_initial_level(game_state)
	spawn_level_to_board(game_state, "0", "0")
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

get_current_level :: proc(game_state: ^GameState) -> ^CachedLevel {
	level, exists := &game_state.board.cached_levels[game_state.board.current_level_id]
	if !exists {
		log.panicf("Current level is not cached: %s", game_state.board.current_level_id)
	}
	return level
}

get_tile :: proc(game_state: ^GameState, coord: Coord) -> (bool, Tile) {
	level := get_current_level(game_state)
	tile, exists := level.tiles[coord]
	if exists {
		return true, tile
	}

	return false, tile
}

draw_tile :: proc(game_state: ^GameState, coord: Coord, level: ^CachedLevel) {
	exists, tile := get_tile(game_state, coord)
	if !exists {
		return
	}

	grid_x := coord.x
	grid_y := coord.y

	x :=
		BOARD_ORIGIN.x +
		f32((grid_x - game_state.player.grid_pos.x) * TILE_SIZE) +
		game_state.board.camera_offset.x
	y :=
		BOARD_ORIGIN.y +
		f32((grid_y - game_state.player.grid_pos.y) * TILE_SIZE) +
		game_state.board.camera_offset.y

	draw_tile_texture(tile.type, {x, y})

	// Draw traps
	trap, trap_exists := level.traps[coord]
	if trap_exists {
		switch trap.type {
		case .SPIKES:
			rl.DrawTextureEx(spike_trap, {x, y}, 0, 1, rl.WHITE)
		}
	}
}

draw_wall :: proc(game_state: ^GameState, coord: Coord, level: ^CachedLevel) {
	wall, exists := level.walls[coord]
	if !exists {
		return
	}

	grid_x := coord.x
	grid_y := coord.y

	x :=
		BOARD_ORIGIN.x +
		f32((grid_x - game_state.player.grid_pos.x) * TILE_SIZE) +
		game_state.board.camera_offset.x
	y :=
		BOARD_ORIGIN.y +
		f32((grid_y - game_state.player.grid_pos.y) * TILE_SIZE) +
		game_state.board.camera_offset.y

	draw_wall_texture(wall.type, {x, y})
}

draw_lootables :: proc(game_state: ^GameState, coord: Coord, level: ^CachedLevel) {
	lootable, exists := level.lootables[coord]
	if !exists {
		return
	}

	grid_x := coord.x
	grid_y := coord.y

	x :=
		BOARD_ORIGIN.x +
		f32((grid_x - game_state.player.grid_pos.x) * TILE_SIZE) +
		game_state.board.camera_offset.x
	y :=
		BOARD_ORIGIN.y +
		f32((grid_y - game_state.player.grid_pos.y) * TILE_SIZE) +
		game_state.board.camera_offset.y

	// TODO: Add switch for more lootable things
	rl.DrawTextureEx(
		blue_crystal,
		{x, y - 6},
		0,
		1,
		rl.WHITE,
	)
}

draw_board :: proc(game_state: ^GameState) {
	surrounding := get_surrounding_coords(game_state.player.grid_pos, BOARD_RENDER_DISTANCE)
	level := get_current_level(game_state)

	for coord in surrounding {
		draw_tile(game_state, coord, level)
		draw_wall(game_state, coord, level)
		draw_lootables(game_state, coord, level)
	}
}

get_path_to_player :: proc(game_state: ^GameState, start: Coord) -> [dynamic]Coord {
	return search_path(game_state, start, game_state.player.grid_pos)
}

get_enemy_at :: proc(game_state: ^GameState, coord: Coord) -> (bool, ^Enemy) {
	level := get_current_level(game_state)
	for &enemy in level.enemies {
		if enemy.coord == coord {
			return true, &enemy
		}
	}
	return false, {}
}

is_tile_walkable :: proc(game_state: ^GameState, coord: Coord, is_player: bool = false) -> bool {
	exists, tile := get_tile(game_state, coord)
	if !exists {
		return false
	}

	enemy_exists, enemy := get_enemy_at(game_state, coord)
	if enemy_exists {
		return false
	}

	if !is_player {
		triggers := get_triggers_at(coord, game_state)
		for trigger in triggers {
			#partial switch trigger.type {
			case .BLOCK_ENEMY:
				return false
			}
		}

		// Kinda lazy to pass player instance, so just use it globally
		if coord == game_state.player.grid_pos {
			return false
		}
	}

	lootable, exist := get_current_level(game_state).lootables[coord]
	if exist && !is_player {
		return false
	}

	return true
}

place_spikes :: proc(game_state: ^GameState, coord: Coord) {
	exists, enemy := get_enemy_at(game_state, coord)
	if exists {
		// When enemy is on the target, dont place trap and immediately damage enemy
		damage_enemy(enemy, game_state, SPIKE_TRAP_DAMAGE)
		return
	}

	level := get_current_level(game_state)
	level.traps[coord] = {
		coord = coord,
		type  = .SPIKES,
	}
}

get_exit_in_level :: proc(
	level: ^CachedLevel,
	exit_id: string,
) -> (
	found: bool,
	exit: ^CachedLevelExit,
) {
	for _, &exit in level.exits {
		if exit.id == exit_id {
			return true, &exit
		}
	}
	return false, {}
}
