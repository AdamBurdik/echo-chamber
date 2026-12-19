package level_editor

import "../game"
import "core:encoding/json"
import "core:fmt"
import "core:log"
import "core:slice"
import "core:strings"
import rl "vendor:raylib"

load_all_levels :: proc(state: ^LevelEditorState) {
	for name in state.levels {
		delete(name)
	}
	clear(&state.levels)

	files := rl.LoadDirectoryFilesEx(
		strings.clone_to_cstring(state.working_dir, context.temp_allocator),
		".json",
		false,
	)
	defer rl.UnloadDirectoryFiles(files)
	for i in 0 ..< int(files.count) {
		name := rl.GetFileNameWithoutExt(files.paths[i])
		append(&state.levels, strings.clone_from_cstring(name, context.allocator))
	}
	slice.sort(state.levels[:])
}

clear_level :: proc(state: ^LevelEditorState) {
	clear(&state.tiles)
	clear(&state.walls)

	for _, &exit in state.exits {
		game.delete_level_exit(&exit)
	}

	for _, &entrance in state.entrances {
		game.delete_level_entrance(&entrance)
	}

	clear(&state.exits)
	clear(&state.entrances)
	clear(&state.spawns)
	clear(&state.triggers)
	clear(&state.lootable_spawns)

}

load_level :: proc(state: ^LevelEditorState) {
	filename := fmt.tprintf("%s/%s.json", state.working_dir, state.current_level_id)

	data_size: i32
	data := rl.LoadFileData(strings.clone_to_cstring(filename, context.temp_allocator), &data_size)
	defer rl.UnloadFileData(data)

	level: game.Level

	err := json.unmarshal(data[:data_size], &level, allocator = context.temp_allocator)
	if err != nil {
		log.panicf("Failed to parse level data: %s", err)
	}

	clear_level(state)

	// Tiles
	for tile in level.tiles {
		state.tiles[tile.coord] = {tile.type}
	}

	// Walls
	for wall in level.walls {
		state.walls[wall.coord] = {wall.type}
	}

	// Entrances
	for entrance in level.entrances {
		state.entrances[entrance.coord] = {
			strings.clone(entrance.id),
			entrance.coord,
			entrance.direction,
		}
	}

	// Exits
	for exit in level.exits {
		state.exits[exit.coord] = {
			id        = strings.clone(exit.id),
			coord     = exit.coord,
			direction = exit.direction,
		}
	}

	// Spawns
	for spawn in level.spawns {
		state.spawns[spawn.coord] = {spawn.coord}
	}

	// Triggers
	state.triggers = slice.clone_to_dynamic(level.triggers)

	// Entities
	for entity in level.entities {
		state.entities[entity.coord] = {
			type       = entity.type,
			coord      = entity.coord,
			direction  = entity.direction,
			health     = entity.health,
			max_health = entity.max_health,
		}
	}
	
	// Lootable spawns
	for spawn in level.lootable_spawns {
		state.lootable_spawns[spawn.coord] = {spawn.coord}
	}

	state.can_level_be_generated = level.can_be_generated
}

save_level :: proc(state: ^LevelEditorState) {
	if len(state.current_level_id) == 0 {
		log.warn("No level ID set, skipping save.")
		return
	}

	level: game.Level
	level.id = state.current_level_id

	// Tiles
	tiles := make([dynamic]game.LevelTile, 0, len(state.tiles), context.temp_allocator)
	for coord, tile in state.tiles {
		append(&tiles, game.LevelTile{coord = coord, type = tile.type})
	}
	level.tiles = tiles[:]

	// Walls
	walls := make([dynamic]game.LevelWall, 0, len(state.walls), context.temp_allocator)
	for coord, wall in state.walls {
		append(&walls, game.LevelWall{coord = coord, type = wall.type})
	}
	level.walls = walls[:]

	// Entrances
	entrances := make([dynamic]game.LevelEntrance, 0, len(state.entrances), context.temp_allocator)
	for _, entrance in state.entrances {
		append(
			&entrances,
			game.LevelEntrance {
				id = entrance.id,
				coord = entrance.coord,
				direction = entrance.direction,
			},
		)
	}
	level.entrances = entrances[:]

	// Exits
	exits := make([dynamic]game.LevelExit, 0, len(state.exits), context.temp_allocator)
	for _, exit in state.exits {
		append(
			&exits,
			game.LevelExit{id = exit.id, coord = exit.coord, direction = exit.direction},
		)
	}
	level.exits = exits[:]

	// Spawns
	spawns := make([dynamic]game.LevelSpawn, 0, len(state.spawns), context.temp_allocator)
	for coord, _ in state.spawns {
		append(&spawns, game.LevelSpawn{coord = coord})
	}
	level.spawns = spawns[:]

	level.can_be_generated = state.can_level_be_generated

	// Triggers
	level.triggers = state.triggers[:]

	// Entities
	entities := make([dynamic]game.LevelEntity, 0, len(state.entities), context.temp_allocator)
	for _, entity in state.entities {
		append(
			&entities,
			game.LevelEntity {
				type = entity.type,
				coord = entity.coord,
				direction = entity.direction,
				health = entity.health,
				max_health = entity.max_health,
			},
		)
	}
	level.entities = entities[:]

	// Lootable spawns
	lootable_spawns := make(
		[dynamic]game.LevelLootableSpawn,
		0,
		len(state.lootable_spawns),
		context.temp_allocator,
	)
	for _, spawn in state.lootable_spawns {
		append(&lootable_spawns, game.LevelLootableSpawn{coord = spawn.coord})
	}
	level.lootable_spawns = lootable_spawns[:]

	opts := json.Marshal_Options {
		pretty = true,
	}
	data, err := json.marshal(level, opts, allocator = context.temp_allocator)
	if err != nil {
		log.errorf("Failed to marshal level data: %s", err)
		return
	}

	filename := fmt.tprintf("%s/%s.json", state.working_dir, state.current_level_id)
	filename_raw := strings.clone_to_cstring(filename, context.temp_allocator)

	if !rl.SaveFileData(filename_raw, raw_data(data), i32(len(data))) {
		log.errorf("Failed to write level file: %s", filename)
		return
	}

	log.infof("Saved level to %s", filename)
}
