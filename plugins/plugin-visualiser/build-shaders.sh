#!/bin/sh
# Rebuilds shaders/*.qsb from the GLSL sources. Needs Qt's qsb (qt6-shadertools).
set -e
cd "$(dirname "$0")/shaders"
QSB=${QSB:-/usr/lib/qt6/bin/qsb}
for f in visualiser.vert visualiser_*.frag; do
    "$QSB" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.qsb" "$f"
done
