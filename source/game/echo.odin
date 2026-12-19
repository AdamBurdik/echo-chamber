package game

ECHO_EXPLOSION_ANIMATIONS_SPEED :: 1.5
ECHO_EXPLOSION_DAMAGE :: 150

EchoExplosionState :: enum {
	INACTIVE,
	ANIMATION,
	EXECUTION,
}

give_echo_card :: proc(game_state: ^GameState, card: Card) {
	append(&game_state.queue.echo, card)
}

start_echo_explosion :: proc(game_state: ^GameState) {
	game_state.gameplay_state.echo_explosion_state = .ANIMATION
	game_state.gameplay_state.echo_explosion_animation_t = 1
	game_state.gameplay_state.simulation_speed /= 1.5
}

stop_echo_explosion :: proc(game_state: ^GameState) {
	game_state.gameplay_state.echo_explosion_state = .INACTIVE
	game_state.gameplay_state.simulation_speed = 1
	game_state.gameplay_state.echo_explosion_scheduled = false
	stop_screen_shake(game_state)
}