#!/bin/sh
# Make the two packages:
#   assets.love          the pictures, sounds and font
#   chess-roulette.love  the whole game
# Run it from the project folder: sh build.sh
# LÖVE opens a package with: love chess-roulette.love
set -e
cd "$(dirname "$0")"

# The art and the sound in one .love file. main.lua mounts it at start.
rm -f assets.love
zip -9 -r assets.love assets -x '*.DS_Store'

# The whole game in one .love file. The loose assets also stay inside, so the
# game still has its pictures if the mount does not work.
rm -f chess-roulette.love
zip -9 -r chess-roulette.love main.lua conf.lua src assets assets.love CREDITS.md \
    -x '*.DS_Store'

echo "Made assets.love and chess-roulette.love"
