package game

import "core:fmt"
import "core:log"
import random "core:math/rand"
import "core:strings"

generate_level_id :: proc(level_id: string, allocator := context.allocator) -> string {
	num := random.int32_range(0, 70051) // This number was decided by my classmate, just fyi
	return fmt.aprintf("%s-%d", level_id, num, allocator = allocator)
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
	all := find_all_levels_with_entrance(game_state, entrance_direction)
	if len(all) < 1 {
		log.errorf("No level found with matching entrance facing: %v", entrance_direction)
		return
	}

	log.debugf("Found %d possible levels with entrances", len(all))

	pair := all[random.int_range(0, len(all))]
	level := pair.level
	entrance := pair.entrance

	new_level_id := generate_level_id(level.id)
	game_state.board.cached_levels[new_level_id] = cache_level(level)
	cached_level := &game_state.board.cached_levels[new_level_id]

	// Find exit that should go back to the previous level
	// For this we assume that entrance and exit that corespond to each other, have the same id.
	// If not, it breaks completly. Sooo dont create levels where this is not true.
	exit_found, exit_to_previous := get_exit_in_level(cached_level, entrance.id)
	if !exit_found {
		log.errorf(
			"Cannot find coresponding level exit with same id: %s as entrance in level %s",
			entrance.id,
			new_level_id,
		)
		return
	}

	exit_to_previous.next_level = strings.clone(previous_level_id)
	exit_to_previous.entrance_id = strings.clone(previous_entrance_id)
	exit_to_previous.is_generated = true

	// TODO: Spawn enemies based on threat budget.
	// Idea is to first generate enemy list and then find level in `all` array which would work.
	// Each enemy should have threat cost or smth like that.

	return new_level_id, strings.clone(entrance.id)
}
