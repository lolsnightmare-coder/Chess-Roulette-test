-- Draws the board and turns mouse clicks into squares.

local Chess = require("src.chess")
local Theme = require("src.ui.theme")
local Assets = require("src.ui.assets")

local Board = {}

Board.ox = 0
Board.oy = 0
Board.size = 60

-- The play screen is two columns: the board on the left, the hand and the
-- status on the right. Both board.lua and hand.lua read this one frame, so
-- the board and the cards can never drift apart.
function Board.frame(w, h)
    local margin = 28
    local sideWidth = math.min(320, math.floor(w * 0.32))
    local side = w - margin * 2 - sideWidth - 24
    side = math.min(side, h - 190)
    if side < 320 then side = 320 end
    local size = math.max(1, math.floor(side / 8))
    local boardSide = size * 8
    local sideX = margin + boardSide + 24
    return {
        ox = margin,
        oy = 104,
        size = size,
        side = {x = sideX, y = 104, w = w - sideX - margin,
                h = h - 104 - 28},
    }
end

function Board.layout(w, h)
    local frame = Board.frame(w, h)
    Board.ox = frame.ox
    Board.oy = frame.oy
    Board.size = frame.size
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

function Board.draw(chess, selected, marks, themeIndex, showCoords, slide, style)
    local w, h = love.graphics.getDimensions()
    Board.layout(w, h)
    marks = marks or {}
    local palette = Theme.palette(themeIndex)

    for rank = 8, 1, -1 do
        for file = 1, 8 do
            local x = Board.ox + (file - 1) * Board.size
            local y = Board.oy + (8 - rank) * Board.size
            local darkSquare = (file + rank) % 2 == 1
            local base = darkSquare and palette.dark or palette.light
            love.graphics.setColor(base)
            love.graphics.rectangle("fill", x, y, Board.size, Board.size)
            -- The letters take the other colour of the palette, so they stay
            -- readable on a light square and on a dark square.
            local letter = darkSquare and palette.light or palette.dark
            if showCoords and rank == 1 then
                love.graphics.setColor(letter)
                love.graphics.setFont(Theme.tiny)
                love.graphics.print(string.char(96 + file),
                    x + 4, y + Board.size - 16)
            end
            if showCoords and file == 1 then
                love.graphics.setColor(letter)
                love.graphics.setFont(Theme.tiny)
                love.graphics.print(tostring(rank), x + 4, y + 4)
            end
        end
    end

    for _, sq in ipairs(marks.cardTargets or {}) do
        local x, y = squareXY(sq)
        love.graphics.setColor(Theme.gold[1], Theme.gold[2], Theme.gold[3], 0.55)
        love.graphics.rectangle("fill", x + 3, y + 3,
            Board.size - 6, Board.size - 6, 5)
    end

    if marks.lastMove then
        for _, sq in ipairs(marks.lastMove) do
            local x, y = squareXY(sq)
            love.graphics.setColor(Theme.gold[1], Theme.gold[2], Theme.gold[3], 0.30)
            love.graphics.rectangle("fill", x, y, Board.size, Board.size)
        end
    end

    if marks.hintSquares then
        for _, sq in ipairs(marks.hintSquares) do
            local x, y = squareXY(sq)
            love.graphics.setColor(Theme.blue)
            love.graphics.setLineWidth(4)
            love.graphics.rectangle("line", x + 2, y + 2,
                Board.size - 4, Board.size - 4, 4)
            love.graphics.setLineWidth(1)
        end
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

    -- The art keeps a margin inside its cell. Draw a little wider, so the
    -- piece fills the square and the board does not look empty.
    local over = math.floor(Board.size * 0.07)
    local moving = slide and slide.to
    for sq = 1, 64 do
        local piece = chess.board[sq]
        if piece and sq ~= moving then
            local x, y = squareXY(sq)
            Assets.drawPiece(piece, x - over, y - over,
                Board.size + over * 2, style)
        end
    end

    -- A moved piece slides to its new square. The eye follows the piece, so
    -- the player can see which one moved.
    if slide and slide.piece then
        local x1, y1 = squareXY(slide.from)
        local x2, y2 = squareXY(slide.to)
        local p = 1 - math.max(0, math.min(1, slide.t / slide.duration))
        p = 1 - (1 - p) * (1 - p)
        Assets.drawPiece(slide.piece,
            x1 + (x2 - x1) * p - over,
            y1 + (y2 - y1) * p - over,
            Board.size + over * 2, style)
    end
end

function Board.centre(sq)
    local x, y = squareXY(sq)
    return x + Board.size / 2, y + Board.size / 2
end

return Board
