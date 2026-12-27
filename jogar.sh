#!/usr/bin/env bash
# Roda o jogo. Importa os recursos na primeira vez e sempre que um git pull
# trouxer scripts ou assets novos (senão o Godot não conhece as classes novas).
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
CACHE=.godot/global_script_class_cache.cfg
if [ ! -f "$CACHE" ] || [ "$1" = "--reimportar" ] || [ -n "$(find scripts scenes assets tools -newer "$CACHE" -print -quit 2>/dev/null)" ]; then
	echo "Importando recursos (scripts ou assets novos)..."
	"$GODOT" --headless --path . --import
	touch "$CACHE"
fi
exec "$GODOT" --path .
