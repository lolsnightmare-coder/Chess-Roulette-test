-- opening book for chess roulette
-- lines use coordinate moves e2e4, book picks legal move by board
-- position, so it works when card changes move count
-- no love calls, terminal tests can run it

local Chess = require("src.chess")

local Openings = {}

-- each line starts with white, shared prefixes add weight so common
-- reply gets picked more often than rare one
local LINES = {
    -- 1.e4 e5, classic
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5a4", "g8f6",
     "e1g1", "f8e7", "f1e1", "b7b5", "a4b3", "d7d6", "c2c3", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "g8f6", "e1g1", "f6e4",
     "d2d4", "e4d6", "b5c6", "d7c6", "d4e5", "d6f5"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "c2c3", "g8f6",
     "d2d4", "e5d4", "c3d4", "c5b4", "b1c3", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "d2d3", "d7d6",
     "e1g1", "g8f6", "b1c3", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "d2d4", "e5d4", "f3d4", "g8f6",
     "d4c6", "b7c6", "b1c3", "d7d5", "e4e5", "f6e4"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "b1c3", "g8f6", "f1b5", "f8b4",
     "e1g1", "e8g8", "d2d3", "d7d6"},
    {"e2e4", "e7e5", "g1f3", "g8f6", "f3e5", "d7d6", "e5f3", "f6e4",
     "d2d4", "d6d5", "f1d3", "b8c6", "e1g1", "f8e7"},
    {"e2e4", "e7e5", "g1f3", "d7d6", "d2d4", "b8d7", "f1c4", "c7c6",
     "e1g1", "f8e7"},
    {"e2e4", "e7e5", "f2f4", "e5f4", "g1f3", "g8f6", "b1c3", "d7d6",
     "f1c4", "f8e7", "e1g1", "e8g8"},
    -- 1.e4 c5, sicilian-ish
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6",
     "b1c3", "a7a6", "c1e3", "e7e5", "d4b3", "c8e6"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6",
     "b1c3", "g7g6", "c1e3", "f8g7", "f2f3", "e8g8"},
    {"e2e4", "c7c5", "g1f3", "b8c6", "d2d4", "c5d4", "f3d4", "g8f6",
     "b1c3", "d7d6", "f1e2", "g7g6", "e1g1", "f8g7"},
    {"e2e4", "c7c5", "g1f3", "e7e6", "d2d4", "c5d4", "f3d4", "b8c6",
     "b1c3", "d8c7", "c1e3", "a7a6", "f1e2", "g8f6"},
    {"e2e4", "c7c5", "b1c3", "b8c6", "g2g3", "g7g6", "f1g2", "f8g7",
     "d2d3", "d7d6", "f2f4", "e7e6"},
    -- 1.e4 e6, frenchy
    {"e2e4", "e7e6", "d2d4", "d7d5", "b1c3", "g8f6", "e4e5", "f6d7",
     "f2f4", "c7c5", "g1f3", "b8c6", "f1e2", "f8e7"},
    {"e2e4", "e7e6", "d2d4", "d7d5", "b1c3", "f8b4", "e4e5", "c7c5",
     "a2a3", "b4c3", "b2c3", "g8e7", "g1f3", "b8c6"},
    {"e2e4", "e7e6", "d2d4", "d7d5", "e4e5", "c7c5", "c2c3", "b8c6",
     "g1f3", "d8b6", "f1d3", "c5d4", "c3d4", "f8d6"},
    {"e2e4", "e7e6", "d2d4", "d7d5", "e4d5", "e6d5", "g1f3", "g8f6",
     "f1d3", "f8d6", "e1g1", "e8g8"},
    -- 1.e4 c6, caro-kann
    {"e2e4", "c7c6", "d2d4", "d7d5", "b1c3", "d5e4", "c3e4", "c8f5",
     "e4g3", "f5g6", "h2h4", "h7h6", "g1f3", "b8d7"},
    {"e2e4", "c7c6", "d2d4", "d7d5", "e4e5", "c8f5", "g1f3", "e7e6",
     "f1e2", "c6c5", "c2c3", "b8c6"},
    {"e2e4", "c7c6", "d2d4", "d7d5", "e4d5", "c6d5", "c2c4", "g8f6",
     "b1c3", "e7e6", "g1f3", "f8e7"},
    -- 1.e4 d6 and 1.e4 Nf6, pirc and alekhine
    {"e2e4", "d7d6", "d2d4", "g8f6", "b1c3", "g7g6", "g1f3", "f8g7",
     "f1e2", "e8g8", "e1g1", "c7c6"},
    {"e2e4", "g8f6", "e4e5", "f6d5", "d2d4", "d7d6", "g1f3", "c8g4",
     "f1e2", "e7e6", "e1g1", "f8e7"},
    -- 1.d4 d5, queens gambit
    {"d2d4", "d7d5", "c2c4", "e7e6", "b1c3", "g8f6", "c1g5", "f8e7",
     "e2e3", "e8g8", "g1f3", "h7h6", "f1d3", "b7b6"},
    {"d2d4", "d7d5", "c2c4", "c7c6", "g1f3", "g8f6", "b1c3", "d5c4",
     "a2a4", "c8f5", "e2e3", "e7e6", "f1c4", "f8b4"},
    {"d2d4", "d7d5", "c2c4", "d5c4", "g1f3", "g8f6", "e2e3", "e7e6",
     "f1c4", "c7c5", "e1g1", "a7a6", "a2a4", "b8c6"},
    {"d2d4", "d7d5", "g1f3", "g8f6", "c1f4", "c8f5", "e2e3", "e7e6",
     "c2c4", "c7c6", "b1c3", "f8d6", "f4d6", "d8d6"},
    {"d2d4", "d7d5", "g1f3", "g8f6", "c2c4", "e7e6", "b1c3", "f8e7",
     "c1f4", "e8g8", "e2e3", "c7c6", "f1d3", "b7b6"},
    {"d2d4", "d7d5", "b1c3", "g8f6", "c1f4", "c8f5", "e2e3", "e7e6",
     "g1f3", "f8b4", "f1d3", "b4c3", "b2c3", "e8g8"},
    -- 1.d4 Nf6, indian stuff
    {"d2d4", "g8f6", "c2c4", "e7e6", "b1c3", "f8b4", "e2e3", "e8g8",
     "f1d3", "d7d5", "g1f3", "c7c5", "e1g1", "b8c6"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "g1f3", "b7b6", "g2g3", "c8b7",
     "f1g2", "f8e7", "e1g1", "e8g8", "b1c3", "d7d5"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "g1f3", "d7d5", "b1c3", "f8e7",
     "c1f4", "e8g8", "e2e3", "c7c5"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7", "e2e4", "d7d6",
     "g1f3", "e8g8", "f1e2", "e7e5", "e1g1", "b8c6"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "d7d5", "c4d5", "f6d5",
     "e2e4", "d5c3", "b2c3", "f8g7", "f1c4", "c7c5"},
    {"d2d4", "g8f6", "g1f3", "d7d5", "c1f4", "c8f5", "e2e3", "e7e6",
     "c2c4", "c7c6", "b1c3", "b8d7"},
    -- 1.Nf3, 1.c4, 1.g3 and 1.b3, flanky
    {"g1f3", "d7d5", "c2c4", "e7e6", "g2g3", "g8f6", "f1g2", "f8e7",
     "e1g1", "e8g8", "b2b3", "c7c5", "c1b2", "b8c6"},
    {"g1f3", "g8f6", "c2c4", "e7e6", "b1c3", "d7d5", "d2d4", "f8e7",
     "c1f4", "e8g8", "e2e3", "c7c5"},
    {"g1f3", "g8f6", "g2g3", "g7g6", "f1g2", "f8g7", "e1g1", "e8g8",
     "d2d3", "d7d6", "e2e4", "e7e5", "b1c3", "b8c6"},
    {"c2c4", "e7e5", "b1c3", "g8f6", "g1f3", "b8c6", "g2g3", "d7d5",
     "c4d5", "f6d5", "f1g2", "d5b6", "e1g1", "f8e7"},
    {"c2c4", "g8f6", "b1c3", "e7e6", "g1f3", "d7d5", "d2d4", "f8e7",
     "c1g5", "e8g8", "e2e3", "h7h6"},
    {"c2c4", "c7c5", "g1f3", "g8f6", "b1c3", "b8c6", "g2g3", "d7d5",
     "c4d5", "f6d5", "f1g2", "d5c7"},
    {"g2g3", "d7d5", "f1g2", "g8f6", "g1f3", "e7e6", "e1g1", "f8e7",
     "d2d3", "e8g8", "b1d2", "c7c5"},
    {"b2b3", "e7e5", "c1b2", "b8c6", "e2e3", "g8f6", "f1b5", "f8d6",
     "g1f3", "d8e7"},
    -- more 1.e4 e5 lines, dont lose them
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5c6", "d7c6",
     "e1g1", "f8d6", "d2d4", "e5d4", "d1d4", "f7f6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "f8c5", "e1g1", "g8f6",
     "c2c3", "e8g8", "d2d4", "c5b6", "d4d5", "b6d4"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "d2d4", "e5d4", "f3d4", "f8c5",
     "d4b3", "c5b6", "d1e2", "g8f6", "b1c3", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "d2d4", "e5d4", "f3d4", "d8f6",
     "d4b5", "f8b4", "c2c3", "b4e7", "f1c4", "d7d6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "b1c3", "f8c5", "f1c4", "g8f6",
     "d2d3", "d7d6", "c1e3", "c5b6", "e1g1", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "g8f6", "d2d3", "f8c5",
     "c2c3", "d7d6", "e1g1", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "g8f6", "f3e5", "d7d6", "e5f3", "f6e4",
     "d2d4", "f8e7", "f1d3", "d6d5", "e1g1", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "g8f6", "b1c3", "f8b4", "f1c4", "e8g8"},
    {"e2e4", "e7e5", "f2f4", "e5f4", "g1f3", "g7g5", "h2h4", "g5g4",
     "f3e5", "g8f6", "d2d4", "d7d6", "e5d3", "f6e4"},
    {"e2e4", "e7e5", "d2d4", "e5d4", "d1d4", "b8c6", "d4a4", "g8f6",
     "b1c3", "f8c5", "c1g5", "h7h6"},
    {"e2e4", "e7e5", "b1c3", "g8f6", "f2f4", "d7d5", "f4e5", "f6e4",
     "g1f3", "f8e7", "f1e2", "e8g8"},
    {"e2e4", "e7e5", "f1c4", "g8f6", "d2d3", "c7c6", "g1f3", "d7d5",
     "c4b5", "f8d6", "b1c3", "d5e4"},
    -- more 1.e4 c5 lines, dont lose them
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6",
     "f1d3", "g7g6", "e1g1", "f8g7", "c2c4", "e8g8"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "c2c3", "g8f6", "f1d3", "b8c6",
     "e1g1", "e7e6", "b1a3", "f8e7"},
    {"e2e4", "c7c5", "g1f3", "b8c6", "f1b5", "g7g6", "e1g1", "f8g7",
     "c2c3", "g8f6", "d2d4", "c5d4", "c3d4", "d7d5"},
    {"e2e4", "c7c5", "g1f3", "e7e6", "d2d4", "c5d4", "f3d4", "a7a6",
     "b1c3", "d8c7", "f1d3", "g8f6", "e1g1", "f8e7"},
    {"e2e4", "c7c5", "b1c3", "b8c6", "g2g3", "g7g6", "f1g2", "f8g7",
     "d2d3", "e7e6", "c1e3", "d7d6", "d1d2", "g8e7"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "f1b5", "c8d7", "b5d7", "d8d7",
     "e1g1", "g8f6", "d2d3", "b8c6"},
    {"e2e4", "c7c5", "c2c3", "d7d5", "e4d5", "d8d5", "d2d4", "g8f6",
     "g1f3", "c8g4", "f1e2", "e7e6"},
    -- more 1.d4 lines, dont lose them
    {"d2d4", "d7d5", "c2c4", "c7c6", "g1f3", "d5c4", "a2a4", "c8f5",
     "b1c3", "e7e6", "e2e3", "f8b4", "f1c4", "g8f6"},
    {"d2d4", "d7d5", "c2c4", "e7e6", "g1f3", "g8f6", "b1c3", "c7c6",
     "c1g5", "h7h6", "g5f6", "d8f6", "e2e3", "b8d7"},
    {"d2d4", "d7d5", "c2c4", "e7e6", "g1f3", "g8f6", "c1g5", "f8e7",
     "b1c3", "e8g8", "e2e3", "b8d7", "a1c1", "c7c6"},
    {"d2d4", "d7d5", "g1f3", "g8f6", "e2e3", "c8f5", "c2c4", "e7e6",
     "b1c3", "c7c6", "f1d3", "f5d3", "d1d3", "f8b4"},
    {"d2d4", "d7d5", "c2c4", "d5c4", "g1f3", "g8f6", "e2e3", "c8g4",
     "f1c4", "e7e6", "d1b3", "g4f3", "g2f3", "d8d7"},
    {"d2d4", "d7d5", "g1f3", "g8f6", "c1f4", "e7e6", "e2e3", "c7c5",
     "c2c3", "b8c6", "b1d2", "f8d6", "f4d6", "d8d6"},
    -- more 1.d4 Nf6 lines, dont lose them
    {"d2d4", "g8f6", "c2c4", "e7e6", "b1c3", "f8b4", "d1c2", "e8g8",
     "a2a3", "b4c3", "c2c3", "b7b6", "c1g5", "c8b7"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7", "e2e4", "d7d6",
     "f2f3", "e8g8", "c1e3", "e7e5", "d4d5", "c7c6"},
    {"d2d4", "g8f6", "g1f3", "g7g6", "c2c4", "f8g7", "b1c3", "e8g8",
     "e2e4", "d7d6", "f1e2", "e7e5", "e1g1", "b8c6"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "g2g3", "d7d5", "f1g2", "f8e7",
     "g1f3", "e8g8", "e1g1", "d5c4", "d1c2", "a7a6"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "b1c3", "d7d5", "c1g5", "f8e7",
     "e2e3", "e8g8", "g1f3", "h7h6", "g5h4", "b7b6"},
    -- more main lines: open, semi-open and closed games
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5c6", "d7c6", "d2d4",
     "e5d4", "d1d4", "d8d4"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "g8f6", "e1g1", "f6e4", "d2d4",
     "e4d6", "b5c6", "d7c6", "d4e5", "d6f5"},
    {"e2e4", "c7c5", "g1f3", "b8c6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3",
     "e7e5", "d4b5", "d7d6"},
    {"e2e4", "e7e6", "d2d4", "d7d5", "b1c3", "f8b4", "e4e5", "c7c5", "a2a3",
     "b4c3", "b2c3", "g8e7"},
    {"e2e4", "c7c6", "d2d4", "d7d5", "e4e5", "c8f5", "g1f3", "e7e6", "f1e2",
     "c6c5"},
    {"d2d4", "d7d5", "c2c4", "d5c4", "g1f3", "g8f6", "e2e3", "e7e6", "f1c4",
     "c7c5", "e1g1", "a7a6"},
    {"d2d4", "d7d5", "c2c4", "c7c6", "g1f3", "g8f6", "b1c3", "d5c4", "a2a4",
     "c8f5", "e2e3", "e7e6", "f1c4", "f8b4"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "f8g7", "e2e4", "d7d6", "g1f3",
     "e8g8", "f1e2", "e7e5", "e1g1", "b8c6"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "b1c3", "f8b4", "e2e3", "e8g8", "f1d3",
     "d7d5", "g1f3", "c7c5", "e1g1", "b8c6"},
    {"c2c4", "e7e5", "b1c3", "g8f6", "g1f3", "b8c6", "g2g3", "d7d5", "c4d5",
     "f6d5", "f1g2", "d5b6"},
    {"g1f3", "d7d5", "c2c4", "e7e6", "g2g3", "g8f6", "f1g2", "f8e7", "e1g1",
     "e8g8", "b2b3", "c7c5", "c1b2", "b8c6"},
    {"d2d4", "g8f6", "g1f3", "e7e6", "c1f4", "d7d5", "e2e3", "f8d6", "f4d6",
     "d8d6", "c2c4", "c7c6"},
    {"d2d4", "g8f6", "c1g5", "e7e6", "e2e4", "h7h6", "g5f4", "d7d5", "e4e5",
     "f6d7"},
    {"e2e4", "d7d5", "e4d5", "d8d5", "b1c3", "d5a5", "d2d4", "g8f6", "g1f3",
     "c8f5", "f1c4", "e7e6"},
    {"e2e4", "g8f6", "e4e5", "f6d5", "d2d4", "d7d6", "g1f3", "c8g4", "f1e2",
     "e7e6"},
    {"e2e4", "d7d6", "d2d4", "g8f6", "b1c3", "g7g6", "g1f3", "f8g7", "f1e2",
     "e8g8", "e1g1", "c7c6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "b1c3", "g8f6", "f1b5", "f8b4", "e1g1",
     "e8g8", "d2d3", "d7d6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "d2d4", "e5d4", "f3d4", "f8c5", "d4b3",
     "c5b6", "d1e2", "d8e7"},
    {"e2e4", "e7e5", "b1c3", "g8f6", "f2f4", "d7d5", "f4e5", "f6e4", "g1f3",
     "f8e7", "f1e2", "e8g8"},
    {"e2e4", "e7e5", "g1f3", "g8f6", "f3e5", "d7d6", "e5f3", "f6e4", "d2d4",
     "d6d5", "f1d3", "b8c6"},
    {"e2e4", "e7e5", "g1f3", "d7d6", "d2d4", "b8d7", "f1c4", "c7c6", "b1c3",
     "f8e7", "d4d5"},
    {"d2d4", "g8f6", "c2c4", "g7g6", "b1c3", "d7d5", "c4d5", "f6d5", "e2e4",
     "d5c3", "b2c3", "f8g7", "g1f3", "e8g8"},
    {"d2d4", "g8f6", "c2c4", "c7c5", "d4d5", "e7e6", "b1c3", "e6d5", "c4d5",
     "d7d6", "e2e4", "g7g6"},
    {"d2d4", "g8f6", "c2c4", "c7c5", "d4d5", "b7b5", "c4b5", "a7a6", "b5a6",
     "c8a6"},
    {"d2d4", "f7f5", "g2g3", "g8f6", "f1g2", "e7e6", "g1f3", "f8e7", "e1g1",
     "e8g8", "c2c4", "d7d6"},
    {"d2d4", "g8f6", "c2c4", "e7e5", "d4e5", "f6g4", "c1f4", "b8c6", "g1f3",
     "f8b4", "b1c3", "g4e5"},
    {"c2c4", "c7c5", "g1f3", "g8f6", "b1c3", "b8c6", "g2g3", "g7g6", "f1g2",
     "f8g7", "e1g1", "e8g8"},
    {"c2c4", "e7e5", "b1c3", "b8c6", "g1f3", "g8f6", "g2g3", "d7d5", "c4d5",
     "f6d5", "f1g2", "d5b6"},
    {"e2e4", "c7c5", "g1f3", "d7d6", "d2d4", "c5d4", "f3d4", "g8f6", "b1c3",
     "g7g6", "c1e3", "f8g7", "f2f3", "e8g8", "d1d2", "b8c6"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "c2c3", "g8f6", "d2d3",
     "d7d6", "b1d2", "e8g8"},
    {"d2d4", "d7d5", "c2c4", "e7e6", "b1c3", "g8f6", "c1g5", "f8e7", "e2e3",
     "e8g8", "g1f3", "h7h6", "g5h4", "b7b6"},
    {"d2d4", "g8f6", "c2c4", "e7e6", "g2g3", "d7d5", "f1g2", "f8e7", "g1f3",
     "e8g8", "e1g1", "d5c4"},
    {"e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "g8f6", "d2d4", "e5d4", "e1g1"},
    {"d2d4", "d7d5", "c2c4", "c7c6", "g1f3", "g8f6", "b1c3", "e7e6", "e2e3",
     "b8d7", "f1d3", "d5c4", "d3c4", "b7b5"},
    {"d2d4", "d7d5", "c2c4", "e7e6", "b1c3", "g8f6", "c1g5", "f8e7", "e2e3",
     "e8g8", "g1f3", "b8d7", "a1c1", "c7c6"},

}

local BOOK = {}

local function positionKey(chess)
    local cells = {}
    for sq = 1, 64 do
        cells[sq] = chess.board[sq] or "."
    end
    local c = chess.castling or {}
    return table.concat(cells, "") .. "|" .. (chess.turn or "w")
        .. "|" .. (c.wk and "K" or "") .. (c.wq and "Q" or "")
        .. (c.bk and "k" or "") .. (c.bq and "q" or "")
end

local function squareName(sq)
    return ("abcdefgh"):sub(Chess.fileOf(sq), Chess.fileOf(sq))
        .. Chess.rankOf(sq)
end

local function build()
    for _, line in ipairs(LINES) do
        local s = Chess.new()
        local ok = true
        for _, text in ipairs(line) do
            local from = Chess.parseSquare(text:sub(1, 2))
            local to = Chess.parseSquare(text:sub(3, 4))
            local promo = #text > 4 and text:sub(5, 5) or nil
            local move = from and to and Chess.findMove(s, from, to, promo)
            if not move then
                ok = false
                break
            end
            local key = positionKey(s)
            local entry = BOOK[key]
            if not entry then
                entry = {}
                BOOK[key] = entry
            end
            entry[text] = (entry[text] or 0) + 1
            s = Chess.applyMove(s, move)
        end
        -- bad line skipped here, test train_bot checks every line
        if not ok then
            BOOK = BOOK
        end
    end
end

build()

-- pick a book move for this position, legalMoves from Match so frozen
-- pieces and curses still apply, nil when position not in
-- book or no book move legal now
function Openings.pick(chess, legalMoves)
    if not chess or not legalMoves or #legalMoves == 0 then return nil end
    if chess.fullmove and chess.fullmove > 12 then return nil end
    local entry = BOOK[positionKey(chess)]
    if not entry then return nil end
    local total = 0
    local matched = {}
    for _, move in ipairs(legalMoves) do
        local name = squareName(move.from) .. squareName(move.to)
            .. (move.promo or "")
        local weight = entry[name]
        if weight then
            total = total + weight
            matched[#matched + 1] = {move = move, weight = weight}
        end
    end
    if total == 0 then return nil end
    local roll = math.random() * total
    for _, item in ipairs(matched) do
        roll = roll - item.weight
        if roll <= 0 then return item.move end
    end
    return matched[#matched].move
end

-- for tests: check every line legal and count book positions
function Openings.validate()
    local bad = {}
    for i, line in ipairs(LINES) do
        local s = Chess.new()
        for _, text in ipairs(line) do
            local from = Chess.parseSquare(text:sub(1, 2))
            local to = Chess.parseSquare(text:sub(3, 4))
            local move = from and to and Chess.findMove(s, from, to,
                #text > 4 and text:sub(5, 5) or nil)
            if not move then
                bad[#bad + 1] = i .. ":" .. text
                break
            end
            s = Chess.applyMove(s, move)
        end
    end
    return #bad == 0, bad
end

function Openings.lineCount()
    return #LINES
end

function Openings.size()
    local n = 0
    for _ in pairs(BOOK) do n = n + 1 end
    return n
end

return Openings
