-- Loads the CC0 pictures and sounds. See CREDITS.md for the sources.

local Assets = {}

local PIECE_ORDER = {"p", "r", "n", "b", "q", "k"}
-- Each cell is 64 by 64 with the 52 pixel piece centred in it.
local CELL = 64

function Assets.load()
    Assets.pieces = {
        w = love.graphics.newImage("assets/pieces/w.png"),
        b = love.graphics.newImage("assets/pieces/b.png"),
    }
    for _, image in pairs(Assets.pieces) do
        image:setFilter("linear", "linear")
    end

    Assets.quads = {}
    for index, key in ipairs(PIECE_ORDER) do
        Assets.quads[key] = love.graphics.newQuad(
            (index - 1) * CELL, 0, CELL, CELL, CELL * #PIECE_ORDER, CELL)
    end

    Assets.sounds = {
        move = love.audio.newSource("assets/sounds/move.wav", "static"),
        capture = love.audio.newSource("assets/sounds/capture.wav", "static"),
        click = love.audio.newSource("assets/sounds/click.wav", "static"),
        card = love.audio.newSource("assets/sounds/card.ogg", "static"),
        shuffle = love.audio.newSource("assets/sounds/shuffle.ogg", "static"),
    }
end

function Assets.setVolume(volume)
    if not Assets.sounds then return end
    for _, sound in pairs(Assets.sounds) do
        sound:setVolume(volume or 0.7)
    end
end

function Assets.play(name, volume)
    local sound = Assets.sounds and Assets.sounds[name]
    if not sound then return end
    sound:stop()
    sound:setVolume(volume or 0.7)
    sound:play()
end

function Assets.drawPiece(piece, x, y, size)
    local colour = piece:sub(1, 1)
    local kind = piece:sub(2, 2)
    local image = Assets.pieces and Assets.pieces[colour]
    local quad = Assets.quads and Assets.quads[kind]
    if not image or not quad then return end
    local scale = size / CELL
    -- Start from full white, or the last box colour tints the picture.
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(image, quad, x, y, 0, scale, scale)
end

return Assets
