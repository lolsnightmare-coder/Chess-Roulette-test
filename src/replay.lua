-- Replay of one game: moves, cards and draws in order.
-- It can write a PGN file, so a game can be read again later.
-- No love.* calls here, so the terminal tests can use this file.

local Chess = require("src.chess")

local Replay = {}

Replay.PIECE_LETTER = {p = "", n = "N", b = "B", r = "R", q = "Q", k = "K"}

function Replay.new(meta)
    return {
        entries = {},
        meta = meta or {
            white = "White", black = "Black",
            event = "Chess Roulette", result = "*",
            date = "????.??.??",
        },
    }
end

-- entry = {colour=, fullmove=, piece=, from=, to=, capture=, promo=}
function Replay.addMove(r, entry)
    r.entries[#r.entries + 1] = {
        kind = "move",
        colour = entry.colour,
        fullmove = entry.fullmove,
        piece = entry.piece,
        from = entry.from,
        to = entry.to,
        capture = entry.capture,
        promo = entry.promo,
    }
    return r
end

function Replay.addCard(r, colour, name)
    r.entries[#r.entries + 1] = {
        kind = "card", colour = colour, name = name,
    }
    return r
end

function Replay.addDraft(r, colour, id)
    r.entries[#r.entries + 1] = {
        kind = "draft", colour = colour, id = id,
    }
    return r
end

function Replay.countMoves(r)
    local n = 0
    for _, e in ipairs(r.entries) do
        if e.kind == "move" then n = n + 1 end
    end
    return n
end

function Replay.countCards(r)
    local n = 0
    for _, e in ipairs(r.entries) do
        if e.kind == "card" then n = n + 1 end
    end
    return n
end

-- A short name for the move, like Nf3, exd5 or O-O.
-- The piece can come as the type only ("r") or as a full code ("wr").
function Replay.san(entry)
    local kind = entry.piece or ""
    if #kind == 2 then kind = kind:sub(2) end
    if kind == "k" then
        local fromFile = Chess.fileOf(entry.from)
        local toFile = Chess.fileOf(entry.to)
        if math.abs(toFile - fromFile) == 2 then
            if toFile > fromFile then return "O-O" end
            return "O-O-O"
        end
    end
    local text = Replay.PIECE_LETTER[kind] or ""
    if kind == "p" and entry.capture then
        text = string.char(96 + Chess.fileOf(entry.from))
    end
    if entry.capture then text = text .. "x" end
    text = text .. Chess.squareName(entry.to)
    if entry.promo then text = text .. "=" .. string.upper(entry.promo) end
    return text
end

function Replay.resultString(r)
    return r.meta.result or "*"
end

-- Short summary line for the replay browser.
function Replay.summary(r)
    local meta = r.meta or {}
    return (meta.white or "White") .. " vs " .. (meta.black or "Black")
end

-- Build the PGN text. Cards become short comments. The headers carry the
-- mode, the bot ratings and the card clock, so a reader knows the rules.
function Replay.toPgn(r)
    local meta = r.meta or {}
    local lines = {}
    lines[#lines + 1] = '[Event "' .. (meta.event or "Chess Roulette") .. '"]'
    lines[#lines + 1] = '[Site "Cupid"]'
    lines[#lines + 1] = '[Date "' .. (meta.date or "????.??.??") .. '"]'
    lines[#lines + 1] = '[Round "' .. (meta.round or "1") .. '"]'
    lines[#lines + 1] = '[White "' .. (meta.white or "White") .. '"]'
    lines[#lines + 1] = '[Black "' .. (meta.black or "Black") .. '"]'
    lines[#lines + 1] = '[Result "' .. Replay.resultString(r) .. '"]'
    lines[#lines + 1] = '[WhiteElo "' .. tostring(meta.whiteElo or "-") .. '"]'
    lines[#lines + 1] = '[BlackElo "' .. tostring(meta.blackElo or "-") .. '"]'
    lines[#lines + 1] = '[TimeControl "' .. (meta.timeControl or "-") .. '"]'
    lines[#lines + 1] = '[Mode "' .. (meta.mode or "bot") .. '"]'
    lines[#lines + 1] = '[Variant "' .. (meta.variant or "Chess Roulette") .. '"]'
    if meta.seed then
        lines[#lines + 1] = '[Seed "' .. tostring(meta.seed) .. '"]'
    end
    lines[#lines + 1] = '[PlyCount "' .. Replay.countMoves(r) .. '"]'
    lines[#lines + 1] = ""

    local body = {}
    for _, e in ipairs(r.entries) do
        if e.kind == "move" then
            local text = Replay.san(e)
            if e.colour == "w" then
                body[#body + 1] = (e.fullmove or "?") .. ". " .. text
            else
                if #body == 0 then
                    body[#body + 1] = (e.fullmove or "?") .. "... " .. text
                else
                    body[#body + 1] = text
                end
            end
        elseif e.kind == "card" then
            body[#body + 1] = "{" .. (e.name or "card") .. "}"
        elseif e.kind == "draft" then
            body[#body + 1] = "{draw: " .. (e.id or "?") .. "}"
        end
    end
    body[#body + 1] = Replay.resultString(r)

    -- Wrap at about 78 characters, as PGN files do.
    local line = ""
    for _, part in ipairs(body) do
        if #line + #part + 1 > 78 then
            lines[#lines + 1] = line
            line = part
        else
            if line == "" then line = part else line = line .. " " .. part end
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return table.concat(lines, "\n") .. "\n"
end

return Replay
