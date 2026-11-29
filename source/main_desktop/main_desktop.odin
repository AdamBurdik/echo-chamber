package main_desktop

import "core:log"
import "core:os"
import "core:path/filepath"
import game ".."

main :: proc() {
	// Set working dir to dir of executable.
	exe_path := os.args[0]
	exe_dir := filepath.dir(string(exe_path))
	os.set_working_directory(exe_dir)

	context.logger = log.create_console_logger()
	
	level_editor := false
	level_to_edit := ""

	if len(os.args) > 1 {
		for i := 0; i < len(os.args); i += 1 {
			arg := os.args[i]

			if arg == "--level-editor" {
				level_editor = true
			} else if arg == "--edit-level" {
				level_to_edit = os.args[i + 1]
				i += 1
			}
		}
	}

	log.infof("Editor: %v", level_editor)
	log.infof("Level: %s", level_to_edit)

	game.init(level_editor, level_to_edit)

	for game.should_run() {
		game.update()
	}

	game.shutdown()
}