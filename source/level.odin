package game

import "base:runtime"
import "core:encoding/json"
import "core:log"
import random "core:math/rand"

TRANSITION_DURATION :: 0.5

ASSETS_LEVELS := #load_directory("../assets/levels")

level_map: map[string]Level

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

LevelTriggerType :: enum {
	BLOCK_ENEMY,
	ENTER_BASIC_MARKET,
}

LevelTrigger :: struct {
	coord: Coord,
	type:  LevelTriggerType,
}

LevelSpawn :: struct {
	coord:         Coord,
	possibilities: []EnemyType,
	chance:        f32,
}

TrapType :: enum {
	SPIKES,
}

LevelTrap :: struct {
	coord: Coord,
	type:  TrapType,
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
	game_state: ^GameState,
	entrance_id: string,
	award_discovery: bool = true,
) {
	board := &game_state.board
	player := &game_state.player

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

	if award_discovery {
		give_echo_shards(game_state, ECHO_SHARDS_ON_LEVEL_DISCOVERY)
	}
}

transition_to_level :: proc(game_state: ^GameState, next_level: string, entrance_id: string) {
	gameplay_state := &game_state.gameplay_state
	gameplay_state.is_level_transitioning = true
	gameplay_state.level_transition_next_level = next_level
	gameplay_state.level_transition_level_entrance = entrance_id
	gameplay_state.level_transition_t = 0
}

get_level_exit_at :: proc(coord: Coord, game_state: ^GameState) -> (bool, LevelExit) {
	exit, exists := get_current_level(game_state).exits[coord]
	return exists, exit
}

get_triggers_at :: proc(
	coord: Coord,
	game_state: ^GameState,
	allocator: runtime.Allocator = context.temp_allocator,
) -> [dynamic]LevelTrigger {
	all := make([dynamic]LevelTrigger, allocator)

	for trigger in get_current_level(game_state).triggers {
		if trigger.coord == coord {
			append(&all, trigger)
		}
	}

	return all
}

get_trap_at :: proc(game_state: ^GameState, coord: Coord) -> (bool, LevelTrap) {
	level := get_current_level(game_state)
	trap, exists := level.traps[coord]
	return exists, trap
}

delete_trap :: proc(game_state: ^GameState, coord: Coord) {
	level := get_current_level(game_state)
	delete_key(&level.traps, coord)
}