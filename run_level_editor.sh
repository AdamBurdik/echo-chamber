#!/usr/bin/env bash
set -eu

./build_desktop.sh
./build/desktop/echo_chamber --editor-working-dir ../../assets/levels --level-editor
