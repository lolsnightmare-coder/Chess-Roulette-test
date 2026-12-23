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

-- entry = {colour=, fullmove=, piece=, from=, to=, capture=, promo=, fen=}
-- fen is the position before the move. The PGN writer uses it to bring the
-- reader back in line after a card or a lost turn (Skip).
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
        fen = entry.fen,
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
    local prev = nil
    for _, e in ipairs(r.entries) do
        if e.kind == "move" then
            -- A card can change the board or the turn, and Skip gives one
            -- side two moves in a row. In those cases the move carries the
            -- position before it, so the reader can restore the board.
            local needFen = e.fen and (not prev or prev.kind ~= "move"
                or prev.colour == e.colour)
            if needFen then
                body[#body + 1] = "{fen: " .. e.fen .. "}"
            end
            local text = Replay.san(e)
            if e.colour == "w" then
                body[#body + 1] = (e.fullmove or "?") .. ". " .. text
            else
                local prevMove = prev and prev.kind == "move"
                if #body == 0 or not prevMove then
                    body[#body + 1] = (e.fullmove or "?") .. "... " .. text
                else
                    body[#body + 1] = text
                end
            end
            prev = e
        elseif e.kind == "card" then
            body[#body + 1] = "{" .. (e.name or "card") .. "}"
            prev = e
        elseif e.kind == "draft" then
            body[#body + 1] = "{draw: " .. (e.id or "?") .. "}"
            prev = e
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

-- Counts for the replay viewer.
function Replay.stats(r)
    local st = {moves = 0, cards = 0, drafts = 0, captures = 0,
        byColour = {w = 0, b = 0}}
    for _, e in ipairs(r.entries) do
        if e.kind == "move" then
            st.moves = st.moves + 1
            if e.colour == "w" or e.colour == "b" then
                st.byColour[e.colour] = st.byColour[e.colour] + 1
            end
            if e.capture then st.captures = st.captures + 1 end
        elseif e.kind == "card" then
            st.cards = st.cards + 1
        elseif e.kind == "draft" then
            st.drafts = st.drafts + 1
        end
    end
    return st
end

-- The PGN text as a list of lines, for the PGN screen.
function Replay.pgnLines(r)
    local out = {}
    for line in (Replay.toPgn(r) .. "\n"):gmatch("(.-)\n") do
        out[#out + 1] = line
    end
    return out
end

-- The SAN text of one legal move, in the same form that Replay.san writes.
local function moveSan(move)
    return Replay.san({
        piece = Chess.typeOf(move.piece), from = move.from, to = move.to,
        capture = move.capture, promo = move.promo,
    })
end

local function parseHeaders(text)
    local meta = {}
    for key, value in text:gmatch('%[(%w+)%s+"([^"]*)"%]') do
        if key == "Event" then meta.event = value
        elseif key == "Date" then meta.date = value
        elseif key == "Round" then meta.round = value
        elseif key == "White" then meta.white = value
        elseif key == "Black" then meta.black = value
        elseif key == "Result" then meta.result = value
        elseif key == "WhiteElo" then
            meta.whiteElo = tonumber(value) or value
        elseif key == "BlackElo" then
            meta.blackElo = tonumber(value) or value
        elseif key == "TimeControl" then meta.timeControl = value
        elseif key == "Mode" then meta.mode = value
        elseif key == "Variant" then meta.variant = value
        elseif key == "Seed" then meta.seed = tonumber(value) or value
        end
    end
    return meta
end

-- Read a PGN text back into a replay. Moves, cards and draws come back in
-- order. Returns nil and a reason when the text has a move that is not legal.
function Replay.fromPgn(text)
    if type(text) ~= "string" then return nil, "There is no PGN text." end
    local body = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do
        if line:sub(1, 1) ~= "[" then body[#body + 1] = line end
    end
    body = table.concat(body, " ")

    local tokens = {}
    local i = 1
    while i <= #body do
        local ch = body:sub(i, i)
        if ch:match("%s") then
            i = i + 1
        elseif ch == "{" then
            local j = body:find("}", i, true) or (#body + 1)
            tokens[#tokens + 1] = {comment = body:sub(i + 1, j - 1)}
            i = j + 1
        else
            local j = i
            while j <= #body and not body:sub(j, j):match("[%s{}]") do
                j = j + 1
            end
            tokens[#tokens + 1] = {word = body:sub(i, j - 1)}
            i = j
        end
    end

    local meta = parseHeaders(text)
    meta.result = meta.result or "*"
    local r = Replay.new(meta)
    local chess = Chess.new()
    local moves = 0
    local ply = 0
    local pendingFen = nil
    for _, token in ipairs(tokens) do
        if token.comment then
            local fen = token.comment:match("^%s*fen:%s*(.-)%s*$")
            local draw = token.comment:match("^%s*draw:%s*(.-)%s*$")
            if fen then
                -- Restore the board and the turn from the writer.
                chess = Chess.fromFen(fen)
                pendingFen = fen
            elseif draw then
                Replay.addDraft(r, chess.turn, draw)
            else
                local name = token.comment:match("^%s*(.-)%s*$")
                if name ~= "" then Replay.addCard(r, chess.turn, name) end
            end
        elseif token.word then
            local word = token.word
            if word == "1-0" or word == "0-1" or word == "1/2-1/2"
                or word == "*" then
                -- The result token ends the move list.
            elseif word:match("^%d+%.*$") then
                -- A move number.
            else
                local found = nil
                for _, mv in ipairs(Chess.moves(chess)) do
                    if moveSan(mv) == word then found = mv break end
                end
                if not found then
                    return nil, "Bad move at ply " .. (ply + 1)
                        .. ": " .. word
                end
                ply = ply + 1
                Replay.addMove(r, {
                    colour = chess.turn, fullmove = chess.fullmove,
                    piece = Chess.typeOf(found.piece),
                    from = found.from, to = found.to,
                    capture = found.capture, promo = found.promo,
                    fen = pendingFen,
                })
                pendingFen = nil
                chess = Chess.applyMove(chess, found)
                moves = moves + 1
            end
        end
    end
    if moves == 0 then return nil, "No moves found in the PGN." end
    return r
end

return Replay
