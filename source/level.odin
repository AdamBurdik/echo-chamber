package game

import "base:runtime"
import "core:encoding/json"
import "core:log"
import random "core:math/rand"

LEVEL_TRANSITION_DURATION :: 0.8

ASSETS_LEVELS := #load_directory("../assets/levels")

level_map: map[string]Level

is_level_transitioning := false
level_transition_t: f32 = 0
next_level_transtion: string
next_level_entrance: string

Level :: struct {
	id:        string,
	tiles:     []LevelTile,
	exits:     []LevelExit,
	entrances: []LevelEntrance,
	entities:  []LevelEntity,
	triggers:  []LevelTrigger,
	spawns:    []LevelSpawn,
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

BlockEnemyInstance :: struct {}

LevelTriggerInstance :: union {
	BlockEnemyInstance,
}

LevelTrigger :: struct {
	coord:    Coord,
	instance: LevelTriggerInstance,
}

LevelSpawn :: struct {
	coord:         Coord,
	possibilities: []EnemyType,
	chance:        f32,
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

load_level_to_board :: proc(level: Level, board: ^Board, player: ^Player, entrance_id: string) {
	clear(&board.enemies)
	clear(&board.grid)
	for entrance in level.entrances {
		if entrance.id == entrance_id {
			player.grid_pos = entrance.coord
			break
		}
	}

	board.level = level

	for level_tile in level.tiles {
		coord: Coord = {level_tile.coord.x, level_tile.coord.y}

		board.grid[coord] = Tile{level_tile.type}
	}

	for entity in level.entities {
		append(
			&board.enemies,
			Enemy {
				coord = entity.coord,
				type = entity.type,
				health = entity.health,
				max_health = entity.max_health,
				direction = entity.direction,
			},
		)
	}

	for spawn in level.spawns {
		chance_pct := i32(spawn.chance * 100)

		if chance_pct >= random.int32_range(0, 100) {
			random_index := random.int_range(0, len(spawn.possibilities))
			enemy_type := spawn.possibilities[random_index]
			append(
				&board.enemies,
				Enemy {
					coord = spawn.coord,
					type = enemy_type,
					health = 100, // TODO: define health, max_health and direction
					max_health = 100,
					direction = .DOWN,
				},
			)
		}
	}
}

transition_to_level :: proc(board: ^Board, next_level: string, entrance_id: string) {
	is_level_transitioning = true
	level_transition_t = 0
	next_level_transtion = next_level
	next_level_entrance = entrance_id

}

get_level_exit_at :: proc(coord: Coord, board: ^Board) -> (bool, LevelExit) {
	for exit in board.level.exits {
		if exit.coord == coord {
			return true, exit
		}
	}
	return false, {}
}

get_triggers_at :: proc(
	coord: Coord,
	level: ^Level,
	allocator: runtime.Allocator = context.temp_allocator,
) -> [dynamic]LevelTrigger {
	all := make([dynamic]LevelTrigger, allocator)

	for trigger in level.triggers {
		append(&all, trigger)
	}

	return all
}
