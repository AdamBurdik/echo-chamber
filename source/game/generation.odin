package game

import "base:runtime"
import "core:fmt"
import "core:log"
import random "core:math/rand"
import "core:strings"

generate_level_id :: proc(level_id: string, allocator := context.allocator) -> string {
	num := random.int32_range(0, 70051) // This number was decided by my classmate, just fyi
	return fmt.aprintf("%s-%d", level_id, num, allocator = allocator)
}

// Finds all levels that can be generated
// Conditions:
//  - Has entrance facing specific direction
//  - Has atleast 2 exits (only if GameplayState#non_explored_branches < 2)
//        This ensures no dead ends
find_all_suitable_levels :: proc(
	game_state: ^GameState,
	direction: CardinalDirection,
	allocator: runtime.Allocator = context.temp_allocator,
) -> [dynamic]LevelEntrancePair {
	all := make([dynamic]LevelEntrancePair, allocator = allocator)

	for level_id, &level in level_map {
		if !level.can_be_generated {continue}

		if game_state.gameplay_state.non_explored_branches < 2 {
			if len(level.exits) < 2 {
				continue
			}
		}

		for &entrance in level.entrances {
			if entrance.direction == direction {
				append(&all, {&level, &entrance})
			}
		}
	}
	return all
}

generate_connected_level :: proc(
	game_state: ^GameState,
	entrance_direction: CardinalDirection,
	previous_level_id: string,
	previous_entrance_id: string,
) -> (
	level_id: string,
	entrance_id: string,
) {
	log.debugf("Generating next level for '%s'", previous_level_id)

	// List of all possible levels
	all := find_all_suitable_levels(game_state, entrance_direction)
	if len(all) < 1 {
		log.errorf("No level found with matching entrance facing: %v", entrance_direction)
		return
	}

	log.debugf("Found %d possible levels with entrances", len(all))

	shuffle_slice(all)
	pair := all[random.int_range(0, len(all))]
	level := pair.level
	entrance := pair.entrance


	new_level_id := generate_level_id(level.id)
	game_state.board.cached_levels[new_level_id] = cache_level(level)
	cached_level := &game_state.board.cached_levels[new_level_id]

	log.debugf("Next level will be from template %s with id %s", level.id, new_level_id)
	// Populate enemy spawns
	spawn_amount := i32(len(cached_level.spawns))
	remaining_threat_budget := game_state.gameplay_state.threat_budget

	log.debugf("Initial threat budget: %d", remaining_threat_budget)
	log.debugf("Spawn count in level %s: %d", new_level_id, len(cached_level.spawns))

	i: i32 = -1
	for coord, &spawn in cached_level.spawns {
		i += 1

		spawns_left := spawn_amount - i

		min_cost := i32(f32(remaining_threat_budget) / f32(spawns_left + 1))

		candidates: [8]EnemyType
		weights: [8]i32
		enemy_count: i32 = 0
		total_weight: i32 = 0

		best_fallback: EnemyType
		best_fallback_cost: i32 = 0

		for type in EnemyType {
			enemy_definition := ENEMY_DEFINITIONS[type]
			if enemy_definition.threat_cost > remaining_threat_budget {
				continue
			}

			if enemy_definition.threat_cost > best_fallback_cost {
				best_fallback = type
				best_fallback_cost = enemy_definition.threat_cost
			}

			if enemy_definition.threat_cost >= min_cost {
				candidates[enemy_count] = type
				weights[enemy_count] = enemy_definition.threat_cost * enemy_definition.threat_cost
				total_weight += weights[enemy_count]
				enemy_count += 1
			}
		}

		if best_fallback_cost == 0 {break}

		chosen := best_fallback
		if enemy_count > 0 {
			roll := random.int32_range(0, total_weight)
			acc: i32 = 0
			for i in 0 ..< enemy_count {
				acc += weights[i]
				if roll < acc {
					chosen = candidates[i]
					break
				}
			}
		}

		remaining_threat_budget -= ENEMY_DEFINITIONS[chosen].threat_cost
		spawn_enemy_at(game_state, chosen, cached_level, new_level_id, &spawn)
		log.debugf(
			"Spawn %v: chose %v (cost: %d, budget left: %d)",
			coord,
			chosen,
			ENEMY_DEFINITIONS[chosen].threat_cost,
			remaining_threat_budget,
		)
	}

	// Find exit that should go back to the previous level
	// For this we assume that entrance and exit that correspond to each other, have the same id.
	// If not, it breaks completely. Sooo dont create levels where this is not true.
	exit_found, exit_to_previous := get_exit_in_level(cached_level, entrance.id)
	if !exit_found {
		log.errorf(
			"Cannot find coresponding level exit with same id: %s as entrance in level %s",
			entrance.id,
			new_level_id,
		)
		return
	}

	for &trigger in cached_level.triggers {
		#partial switch trigger.type {
		case .ENTER_MARKET:
			trigger.market_instance_id = random.int32_range(0, 99999)
		}
	}

	// Lootable spawns
	// TODO: Make 1 per level, random etc.
	for spawn in level.lootable_spawns {
		cached_level.lootables[spawn.coord] = .CRYSTAL
	}

	exit_to_previous.next_level = strings.clone(previous_level_id)
	exit_to_previous.entrance_id = strings.clone(previous_entrance_id)
	exit_to_previous.is_generated = true

	// Decrement 1, cause 1 exit is always the one player came from
	game_state.gameplay_state.non_explored_branches += i32(len(cached_level.exits)) - 1

	return new_level_id, strings.clone(entrance.id)
}

spawn_enemy_at :: proc(
	game_state: ^GameState,
	enemy: EnemyType,
	level: ^CachedLevel,
	level_id: string,
	spawn: ^LevelSpawn,
) {
	enemy_definition := ENEMY_DEFINITIONS[enemy]

	append(
		&level.enemies,
		Enemy {
			type = enemy,
			coord = spawn.coord,
			level_id = level_id,
			health = enemy_definition.max_health,
			max_health = enemy_definition.max_health,
		},
	)
}
