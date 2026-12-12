-- Draws the board and turns mouse clicks into squares.

local Chess = require("src.chess")
local Theme = require("src.ui.theme")
local Assets = require("src.ui.assets")

local Board = {}

Board.ox = 0
Board.oy = 0
Board.size = 60

function Board.layout(w, h)
    local side = math.min(w * 0.60, h - 250)
    if side < 320 then side = 320 end
    Board.size = math.floor(side / 8)
    Board.ox = math.floor((w - Board.size * 8) / 2)
    Board.oy = 74
end

function Board.squareAt(x, y)
    local file = math.floor((x - Board.ox) / Board.size) + 1
    local rank = 8 - math.floor((y - Board.oy) / Board.size)
    if file < 1 or file > 8 or rank < 1 or rank > 8 then return nil end
    return (rank - 1) * 8 + file
end

local function squareXY(sq)
    local file = Chess.fileOf(sq)
    local rank = Chess.rankOf(sq)
    return Board.ox + (file - 1) * Board.size,
        Board.oy + (8 - rank) * Board.size
end

function Board.draw(chess, selected, marks)
    local w, h = love.graphics.getDimensions()
    Board.layout(w, h)
    marks = marks or {}

    for rank = 8, 1, -1 do
        for file = 1, 8 do
            local sq = (rank - 1) * 8 + file
            local x = Board.ox + (file - 1) * Board.size
            local y = Board.oy + (8 - rank) * Board.size
            local base = (file + rank) % 2 == 1 and Theme.dark or Theme.light
            love.graphics.setColor(base)
            love.graphics.rectangle("fill", x, y, Board.size, Board.size)
        end
    end

    for _, sq in ipairs(marks.cardTargets or {}) do
        local x, y = squareXY(sq)
        love.graphics.setColor(Theme.gold[1], Theme.gold[2], Theme.gold[3], 0.55)
        love.graphics.rectangle("fill", x + 3, y + 3,
            Board.size - 6, Board.size - 6, 5)
    end

    if selected then
        local x, y = squareXY(selected)
        love.graphics.setColor(Theme.select)
        love.graphics.setLineWidth(4)
        love.graphics.rectangle("line", x + 2, y + 2,
            Board.size - 4, Board.size - 4, 4)
        love.graphics.setLineWidth(1)
    end

    for _, sq in ipairs(marks.hints or {}) do
        local x, y = squareXY(sq)
        local cx, cy = x + Board.size / 2, y + Board.size / 2
        love.graphics.setColor(Theme.hint)
        love.graphics.circle("fill", cx, cy, Board.size * 0.13)
    end

    for sq = 1, 64 do
        local piece = chess.board[sq]
        if piece then
            local x, y = squareXY(sq)
            Assets.drawPiece(piece, x + 2, y + 2, Board.size - 4)
        end
    end
end

function Board.centre(sq)
    local x, y = squareXY(sq)
    return x + Board.size / 2, y + Board.size / 2
end

return Board
