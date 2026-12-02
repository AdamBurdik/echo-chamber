#+build !wasm32
#+build !wasm64p32

package game

import "core:os"

_read_entire_file :: proc(name: string, allocator := context.allocator, loc := #caller_location) -> (data: []byte, success: bool) {
	err: os.Error
	data, err = os.read_entire_file(name, allocator, loc)
	return data, err == nil
}

_write_entire_file :: proc(name: string, data: []byte, truncate := true) -> (success: bool) {
	return os.write_entire_file(name, data, truncate = truncate) == nil
}

_read_persistent_file :: proc(name: string, allocator := context.allocator) -> (bool, []byte) {
    data, error := os.read_entire_file_from_path(name, allocator)
    if error != nil {
        return false, nil
    }
    return true, data
}

_write_persistent_file :: proc(name: string, data: []byte) -> bool {
    err := os.write_entire_file(name, data)
    return err == nil
}