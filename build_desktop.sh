#!/usr/bin/env bash
set -eu

if [[ "$(uname -s)" == "Linux" ]] && [ ! -f "$HOME/.local/lib/libraygui.a" ]; then
	mkdir -p "$HOME/.local/lib"
	ODIN_ROOT=$(odin root)
	clang -c "$ODIN_ROOT/vendor/raylib/raygui/raygui.c" -I"$ODIN_ROOT/vendor/raylib" -o /tmp/raygui.o
	ar rcs "$HOME/.local/lib/libraygui.a" /tmp/raygui.o
	rm -f /tmp/raygui.o
fi

OUT_DIR="build/desktop"
mkdir -p $OUT_DIR
odin build source/main_desktop \
	-strict-style \
	-out:$OUT_DIR/echo_chamber \
	-extra-linker-flags:"-L$HOME/.local/lib" \
	-debug

cp -R ./assets/ ./$OUT_DIR/
echo "Desktop build created in ${OUT_DIR}"
