-- Run every test file with one command, from the project root:
--   lua5.1 test/all.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

dofile("test/run_chess.lua")
dofile("test/run_cards.lua")
dofile("test/run_cards_more.lua")
dofile("test/run_growth.lua")
dofile("test/run_core.lua")
dofile("test/smoke_ui.lua")
