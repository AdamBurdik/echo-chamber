package main_desktop

import game "../game"
import level_editor "../level_editor"
import "core:log"
import "core:os"
import "core:path/filepath"

main :: proc() {
	// Set working dir to dir of executable.
	exe_path := os.args[0]
	exe_dir := filepath.dir(string(exe_path))
	os.set_working_directory(exe_dir)

	context.logger = log.create_console_logger()

	to_level_editor := false
	level_working_dir := ""

	if len(os.args) > 1 {
		for i := 0; i < len(os.args); i += 1 {
			arg := os.args[i]

			if arg == "--level-editor" {
				to_level_editor = true
			} else if arg == "--editor-working-dir" {
				level_working_dir = os.args[i + 1]
				i += 1
			}
		}
	}

	if to_level_editor {
		level_editor.init(level_working_dir)
		level_editor.run()
		level_editor.shutdown()
	} else {
		game.init()

		for game.should_run() {
			game.update()
		}

		game.shutdown()
	}
}
