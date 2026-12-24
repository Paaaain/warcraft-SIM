# Bundled existing Lua 5.3 runtime

`bin/lua53.exe` and `bin/lua53.dll` are the existing Lua 5.3.5 Windows runtime from this
repository's main branch (originally from LuaBinaries). They are bundled here for one
purpose: the Rust `jass-vm lua-check` command passes map Lua file paths to this runtime and
uses Lua's own `loadfile` to compile chunks for syntax checks.

- Lua source and binary: https://www.lua.org/ / https://luabinaries.sourceforge.net/
- License: MIT (see `LICENSE` in this directory)
- Version: Lua 5.3.5

The Rust VM does not embed or link this DLL; it starts `lua53.exe` as a child process.
The rest of the former Lua SIM runtime (map Lua host modules, LNI data, runners) is not
included in this branch.
