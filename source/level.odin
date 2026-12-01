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

cache_level :: proc(level: ^Level) -> CachedLevel {
	tiles: map[Coord]Tile
	for tile in level.tiles {
		tiles[tile.coord] = Tile {
			tile_id = tile.type,
		}
	}

	enemies: [dynamic]Enemy
	for entity, i in level.entities {
		append(
			&enemies,
			Enemy {
				coord = entity.coord,
				health = entity.health,
				max_health = entity.max_health,
				type = entity.type,
				direction = entity.direction,
			},
		)
	}

	exits: map[Coord]LevelExit
	for exit in level.exits {
		exits[exit.coord] = exit
	}

	entrances: map[Coord]LevelEntrance
	for entrance in level.entrances {
		entrances[entrance.coord] = entrance
	}

	spawns: map[Coord]LevelSpawn
	for spawn in level.spawns {
		spawns[spawn.coord] = spawn
	}

	return CachedLevel {
		tiles = tiles,
		enemies = enemies,
		exits = exits,
		entrances = entrances,
		triggers = level.triggers,
		spawns = spawns,
	}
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

load_level_to_board :: proc(
	level_id: string,
	board: ^Board,
	player: ^Player,
	entrance_id: string,
) {
	cached, is_cached := board.cached_levels[level_id]
	if is_cached {
		board.current_level_id = level_id
		for coord, entrance in cached.entrances {
			if entrance.id == entrance_id {
				player.grid_pos = entrance.coord
				break
			}
		}
		return
	}

	exists, level := get_level(level_id)
	if !exists {
		log.panicf("No levelf found: %s", level_id)
	}

	log.info("Loading level to board")
	for entrance in level.entrances {
		if entrance.id == entrance_id {
			player.grid_pos = entrance.coord
			break
		}
	}

	board.cached_levels[level.id] = cache_level(&level)
	cached_level := &board.cached_levels[level.id]
	board.current_level_id = level.id

	for level_tile in level.tiles {
		coord: Coord = {level_tile.coord.x, level_tile.coord.y}


		cached_level.tiles[coord] = Tile{level_tile.type}
	}

	log.info("Spawning entities")
	for entity in level.entities {
		append(
			&cached_level.enemies,
			Enemy {
				coord = entity.coord,
				type = entity.type,
				health = entity.health,
				max_health = entity.max_health,
			},
		)
	}

	log.info("Spawning entities in spawns")
	for spawn in level.spawns {
		log.infof("Attempt to spawn enemy")
		chance_pct := i32(spawn.chance * 100)

		if chance_pct >= random.int32_range(0, 100) {
			random_index := random.int_range(0, len(spawn.possibilities))
			enemy_type := spawn.possibilities[random_index]
			log.infof("Actually spawningd enemy")
			append(
				&cached_level.enemies,
				Enemy {
					coord      = spawn.coord,
					type       = enemy_type,
					health     = 100, // TODO: define health, max_health and direction
					max_health = 100,
					direction  = .DOWN,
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
	exit, exists := get_current_level(board).exits[coord]
	return exists, exit
}

get_triggers_at :: proc(
	coord: Coord,
	board: ^Board,
	allocator: runtime.Allocator = context.temp_allocator,
) -> [dynamic]LevelTrigger {
	all := make([dynamic]LevelTrigger, allocator)

	for trigger in get_current_level(board).triggers {
		append(&all, trigger)
	}

	return all
}
