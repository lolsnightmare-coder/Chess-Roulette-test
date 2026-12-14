#!/bin/sh
# Make chess-roulette.love: a zip of the game files.
# Run it from the project folder: sh build.sh
# LÖVE opens the file with: love chess-roulette.love
set -e
cd "$(dirname "$0")"
rm -f chess-roulette.love
zip -9 -r chess-roulette.love main.lua conf.lua src assets CREDITS.md \
    -x '*.DS_Store'
echo "Made chess-roulette.love"
