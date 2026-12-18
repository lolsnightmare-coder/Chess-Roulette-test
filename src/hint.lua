-- Hint: ask the bot search for one good move for the player.
-- This is a learning helper. It uses a strong level, not the game level.

local Match = require("src.match")
local Bot = require("src.bot")
local Chess = require("src.chess")

local Hint = {}

Hint.STRENGTH = 1800

function Hint.suggest(m, elo)
    if not m or m.pending then return nil end
    if m.chess.winner then return nil end
    local colour = m.chess.turn
    local moves = Match.legalMoves(m)
    if #moves == 0 then return nil end
    local move = Bot.chooseMove(m.chess, colour, moves, elo or Hint.STRENGTH,
        m.effects, m.hands)
    return move
end

function Hint.describe(move)
    if not move then return nil end
    return Chess.squareName(move.from) .. " to " .. Chess.squareName(move.to)
end

return Hint
