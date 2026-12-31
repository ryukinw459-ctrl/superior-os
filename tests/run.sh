#!/bin/sh
# Uso: sh tests/run.sh   (precisa do binário `luau`: https://github.com/luau-lang/luau/releases)
# Executa o SuperiorOS.lua num Roblox SIMULADO. Não substitui o teste no Roblox Studio.
cd "$(dirname "$0")/.." || exit 1
dir=$(mktemp -d)
{ cat tests/mock.luau; echo "local function SCRIPT()"; cat SuperiorOS.lua; echo "end"; cat tests/tests.luau; } > "$dir/run.luau"
"${LUAU:-luau}" "$dir/run.luau"
rm -rf "$dir"
