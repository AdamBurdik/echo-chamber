package game

import "core:encoding/json"
import "core:log"

LEVEL_TRANSITION_DURATION :: 0.8

ASSETS_LEVELS := #load_directory("../assets/levels")

level_map: map[string]Level

is_level_transitioning := false
level_transition_t: f32 = 0
next_level_transtion: string

Level :: struct {
	id:           string,
	player_spawn: Coord,
	tiles:        []LevelTile,
	exits:        []LevelExit,
}

LevelTile :: struct {
	coord: Coord,
	type:  i32,
}

LevelExit :: struct {
	id:          string,
	coord:       Coord,
	next_level:  string,
	entrance_id: string,
}

LevelEntrance :: struct {
	id:    string,
	coord: Coord,
}

LevelEntity :: struct {
	coord:      Coord,
	type:       EnemyType,
	health:     i32,
	max_health: i32,
	direction:  CardinalDirection,
}

load_level_data :: proc() {
	for file in ASSETS_LEVELS {

		level: Level

		err := json.unmarshal(file.data, &level)
		if err != nil {
			log.panicf("Failed to parse level data: %s", err)
		}

		level_map[level.id] = level

		// level_data_map[file.name] = file.data
	}

	log.infof("Loaded %d levels", len(level_map))
}

get_level :: proc(id: string) -> (bool, Level) {
	level, exists := level_map[id]
	return exists, level
}

load_level_to_board :: proc(level: Level, board: ^Board, player: ^Player) {
	clear(&board.enemies)
	clear(&board.grid)
	player.grid_pos = level.player_spawn

	board.level = level

	for level_tile in level.tiles {
		coord: Coord = {level_tile.coord.x, level_tile.coord.y}

		board.grid[coord] = Tile{level_tile.type}
	}

	// TODO: Load enemies or smth idk
}

transition_to_level :: proc(board: ^Board, next_level: string) {
	is_level_transitioning = true
	level_transition_t = 0
	next_level_transtion = next_level
}

get_level_exit_at :: proc(coord: Coord, board: ^Board) -> (bool, LevelExit) {
	for exit in board.level.exits {
		if exit.coord == coord {
			return true, exit
		}
	}
	return false, {}
}
