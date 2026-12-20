package game

import "base:runtime"
import "core:encoding/json"
import "core:log"
import random "core:math/rand"
import "core:slice"
import "core:strings"

TRANSITION_DURATION :: 0.5

ASSETS_LEVELS := #load_directory("../../assets/levels")

level_map: map[string]Level

Level :: struct {
	id:               string,
	can_be_generated: bool,
	tiles:            []LevelTile,
	walls:            []LevelWall,
	exits:            []LevelExit,
	entrances:        []LevelEntrance,
	entities:         []LevelEntity,
	triggers:         []LevelTrigger,
	spawns:           []LevelSpawn,
	lootable_spawns:  []LevelLootableSpawn,
}

LevelTile :: struct {
	coord: Coord,
	type:  i32,
}

LevelWall :: struct {
	coord: Coord,
	type:  i32,
}

LevelExit :: struct {
	id:          string,
	coord:       Coord,
	next_level:  string,
	entrance_id: string,
	direction:   CardinalDirection,
}

LevelEntrance :: struct {
	id:        string,
	coord:     Coord,
	direction: CardinalDirection,
}

LevelEntity :: struct {
	coord:      Coord,
	type:       EnemyType,
	health:     i32,
	max_health: i32,
	direction:  CardinalDirection,
}

BlockEnemyTrigger :: struct {}
EnterMarketTrigger :: struct {
	market_instance_id: i32,
}

LevelTriggerType :: enum {
	BLOCK_ENEMY,
	ENTER_MARKET,
}

LevelTrigger :: struct {
	type:               LevelTriggerType,
	coord:              Coord,
	market_instance_id: i32,
}

LevelSpawn :: struct {
	coord: Coord,
}

LevelLootableSpawn :: struct {
	coord: Coord,
}

TrapType :: enum {
	SPIKES,
}

LevelTrap :: struct {
	coord:  Coord,
	type:   TrapType,
	health: i32,
}

LevelEntrancePair :: struct {
	level:    ^Level,
	entrance: ^LevelEntrance,
}

cache_level :: proc(level: ^Level) -> CachedLevel {
	tiles: map[Coord]Tile
	for tile in level.tiles {
		tiles[tile.coord] = Tile {
			type = tile.type,
		}
	}

	walls: map[Coord]LevelWall
	for wall in level.walls {
		walls[wall.coord] = LevelWall {
			type = wall.type,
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

	exits: map[Coord]CachedLevelExit
	for exit in level.exits {
		exits[exit.coord] = CachedLevelExit {
			id           = exit.id,
			coord        = exit.coord,
			next_level   = exit.next_level,
			entrance_id  = exit.entrance_id,
			direction    = exit.direction,
			is_generated = false,
		}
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
		walls = walls,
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

load_initial_level :: proc(game_state: ^GameState) {
	// Hardcoded initial level ids
	level_id := "0"
	entrance_id := "0"

	player := &game_state.player
	board := &game_state.board

	exists, level := get_level(level_id)
	if !exists {
		log.panicf("No level found: %s", level_id)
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
	generate_level_exits(game_state, level.id)

	// for level_tile in level.tiles {
	// 	coord: Coord = {level_tile.coord.x, level_tile.coord.y}


	// 	cached_level.tiles[coord] = Tile{level_tile.type}
	// }
}

generate_level_exits :: proc(game_state: ^GameState, level_id: string) {
	board := &game_state.board
	cached, is_cached := &board.cached_levels[level_id]
	if !is_cached {
		return
	}

	exit_coords := make([dynamic]Coord, context.temp_allocator)
	for coord in cached.exits {
		append(&exit_coords, coord)
	}

	for coord in exit_coords {
		exit := &board.cached_levels[level_id].exits[coord]
		if !exit.is_generated {
			// Again... we assume that entrance and exit will have same ids
			found, entrance := get_exit_in_level(&board.cached_levels[level_id], exit.id)
			if !found {
				log.errorf(
					"Cannot find coresponding entrance with id: %s to exit at level %s",
					exit.id,
					level_id,
				)
				continue
			}

			next_level_id, next_entrance_id := generate_connected_level(
				game_state,
				exit.direction,
				level_id,
				entrance.id,
			)
			log.infof(
				"Generated exit on %s at %v (dir: %v) -> next_level: '%s', entrance: '%s'",
				level_id,
				coord,
				exit.direction,
				next_level_id,
				next_entrance_id,
			)

			exit = &board.cached_levels[level_id].exits[coord]
			exit.is_generated = true
			exit.next_level = next_level_id
			exit.entrance_id = next_entrance_id
			game_state.gameplay_state.non_explored_branches -= 1
		}
	}

	for &trigger in cached.triggers {
		#partial switch trigger.type {
		case .ENTER_MARKET:
			trigger.market_instance_id = random.int32_range(0, 99999)
		}
	}
}

// Gets cached level and loads it to screen.
spawn_level_to_board :: proc(game_state: ^GameState, level_id: string, entrance_id: string) {
	board := &game_state.board
	player := &game_state.player

	cached, is_cached := &board.cached_levels[level_id]
	if !is_cached {
		log.panicf(
			"Trying to spawn level that is not cached: %s (entrance_id: %s)",
			level_id,
			entrance_id,
		)
	}

	board.current_level_id = level_id
	for coord, entrance in cached.entrances {
		if entrance.id == entrance_id {
			player.grid_pos = entrance.coord
			break
		}
	}

	// Collect exit coordinates so we don't hold pointers across map insertions
	exit_coords := make([dynamic]Coord, context.temp_allocator)
	for coord in cached.exits {
		append(&exit_coords, coord)
	}

	for coord in exit_coords {
		// Always look up fresh from board.cached_levels in case a previous iteration resized the map
		exit := &board.cached_levels[level_id].exits[coord]
		if !exit.is_generated {
			// Again... we assume that entrance and exit will have same ids
			found, entrance := get_exit_in_level(&board.cached_levels[level_id], exit.id)
			if !found {
				log.errorf(
					"Cannot find coresponding entrance with id: %s to exit at level %s",
					exit.id,
					level_id,
				)
				continue
			}

			next_level_id, next_entrance_id := generate_connected_level(
				game_state,
				exit.direction,
				level_id,
				entrance.id,
			)

			// Re-fetch &exit AFTER generate_connected_level, because inserting into
			// board.cached_levels may have reallocated and moved the CachedLevel struct!
			exit = &board.cached_levels[level_id].exits[coord]
			exit.is_generated = true
			exit.next_level = next_level_id
			exit.entrance_id = next_entrance_id
			game_state.gameplay_state.non_explored_branches -= 1
		}
	}

	// Give XP and echo shards when entering new level
	// Does not include initial level with id "0"
	if !cached.is_explored && level_id != "0" {
		cached.is_explored = true

		give_echo_shards(game_state, ECHO_SHARDS_ON_LEVEL_DISCOVERY)
		give_xp(game_state, XP_ON_LEVEL_DISCOVERY)
		if has_unlockable(game_state, .FIRST_AID) {
			heal_player(game_state, UNLOCKABLE_FIRST_AID_HEAL_AMOUNT)
		}
	}
}

transition_to_level :: proc(game_state: ^GameState, next_level: string, entrance_id: string) {
	gameplay_state := &game_state.gameplay_state
	gameplay_state.is_level_transitioning = true
	gameplay_state.level_transition_next_level = next_level
	gameplay_state.level_transition_level_entrance = entrance_id
	gameplay_state.level_transition_t = 0
}

get_level_exit_at :: proc(coord: Coord, game_state: ^GameState) -> (bool, CachedLevelExit) {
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

get_trap_at :: proc(game_state: ^GameState, coord: Coord) -> (bool, ^LevelTrap) {
	level := get_current_level(game_state)
	trap, exists := &level.traps[coord]
	return exists, trap
}

get_lootable_at :: proc(game_state: ^GameState, coord: Coord) -> (bool, CachedLootableType) {
	level := get_current_level(game_state)
	lootable, exists := level.lootables[coord]
	return exists, lootable
}

attemp_to_delete_trap :: proc(game_state: ^GameState, coord: Coord) {
	level := get_current_level(game_state)
	trap_exists, trap := get_trap_at(game_state, coord)
	if !trap_exists {
		return
	}
	trap.health -= 1
	if trap.health <= 0 {
		delete_key(&level.traps, coord)
	}
}

clone_level :: proc(src: ^Level, allocator := context.allocator) -> Level {
	if src == nil {
		return {}
	}

	return Level {
		id = strings.clone(src.id, allocator),
		tiles = slice.clone(src.tiles, allocator),
		exits = slice.clone(src.exits, allocator),
		entrances = slice.clone(src.entrances, allocator),
		entities = slice.clone(src.entities, allocator),
		triggers = slice.clone(src.triggers, allocator),
		spawns = slice.clone(src.spawns, allocator),
	}
}

delete_level :: proc(level: ^Level, allocator := context.allocator) {
	if level == nil do return

	delete(level.id, allocator)
	delete(level.tiles, allocator)
	delete(level.walls, allocator)

	for exit in level.exits {
		delete(exit.id, allocator)
		delete(exit.next_level, allocator)
		delete(exit.entrance_id, allocator)
	}
	delete(level.exits, allocator)

	for entrance in level.entrances {
		delete(entrance.id, allocator)
	}
	delete(level.entrances, allocator)

	delete(level.entities, allocator)
	delete(level.triggers, allocator)
	delete(level.spawns, allocator)
}

delete_level_exit :: proc(exit: ^LevelExit, allocator := context.allocator) {
	delete(exit.id, allocator)
	delete(exit.next_level, allocator)
	delete(exit.entrance_id, allocator)
}

delete_level_entrance :: proc(entrance: ^LevelEntrance, allocator := context.allocator) {
	delete(entrance.id, allocator)
}
