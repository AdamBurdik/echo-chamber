package game

give_echo_card :: proc(game_state: ^GameState, card: Card) {
    if i32(len(game_state.queue.echo)) >= get_echo_capacity(game_state) {
        // TODO: Explode echo
		return
	}
    append(&game_state.queue.echo, card)    
}