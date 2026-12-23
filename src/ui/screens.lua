-- Extra screens: profile, settings, achievements, card codex, campaign,
-- puzzles, tutorial and the replay of the last game.

local Theme = require("src.ui.theme")
local Widgets = require("src.ui.widgets")
local Cards = require("src.cards")
local Profile = require("src.profile")
local Achievements = require("src.achievements")
local Campaign = require("src.campaign")
local Puzzles = require("src.puzzles")
local Replay = require("src.replay")
local Settings = require("src.settings")

local Screens = {}

local buttons = {}

local function begin()
    buttons = {}
end

local function add(kind, value, x, y, w, h, label, active, style)
    local rect = {x = x, y = y, w = w, h = h}
    buttons[#buttons + 1] = {
        kind = kind, value = value,
        x = x, y = y, w = w, h = h,
    }
    if label then
        Widgets.button(rect, label, active, style)
    end
    return rect
end

local function backButton()
    add("back", nil, 24, 724, 120, 44, "BACK")
end

function Screens.hit(x, y)
    for _, b in ipairs(buttons) do
        if Widgets.contains(b, x, y) then return b end
    end
    return nil
end

local function header(title, subtitle)
    local w = love.graphics.getWidth()
    Widgets.label(title, 0, 24, w, "center", Theme.big)
    if subtitle then
        Widgets.small(subtitle, 0, 66, w, Theme.dim, "center")
    end
end

-- Profile ---------------------------------------------------------------
function Screens.profile(p)
    begin()
    local w = love.graphics.getWidth()
    header("PROFILE", "Your record, rating and level.")

    Widgets.panel({x = 60, y = 110, w = 380, h = 190})
    Widgets.small("RATING", 84, 128)
    Widgets.label(tostring(p.rating), 84, 150, 200, "left", Theme.huge,
        Theme.gold)
    Widgets.small("Best: " .. tostring(p.best), 84, 210, 300)
    Widgets.small("Title: " .. Profile.title(p), 84, 238, 300, Theme.text)
    Widgets.small("Level " .. tostring(p.level), 84, 262, 300)

    Widgets.panel({x = 470, y = 110, w = 470, h = 190})
    Widgets.small("GAMES", 494, 128, 120)
    Widgets.label(tostring(p.games), 494, 148, 100, "left", Theme.big)
    Widgets.small("WINS", 630, 128, 100)
    Widgets.label(tostring(p.wins), 630, 148, 100, "left", Theme.big,
        Theme.ability)
    Widgets.small("LOSSES", 766, 128, 100)
    Widgets.label(tostring(p.losses), 766, 148, 100, "left", Theme.big,
        Theme.curse)
    Widgets.small("DRAWS", 880, 128, 80)
    Widgets.label(tostring(p.draws), 880, 148, 80, "left", Theme.big)

    local rate = math.floor(Profile.winRate(p) * 100 + 0.5)
    Widgets.small("Win rate: " .. rate .. "%", 494, 214, 200)
    Widgets.small("Win streak now: " .. p.streak, 494, 240, 200)
    Widgets.small("Best win streak: " .. p.bestStreak, 494, 266, 200)

    -- XP bar to the next title.
    local cur = Profile.levelFor(p.xp)
    local nxt = Profile.TITLES[cur + 1]
    local frac = 0
    if nxt then
        local base = Profile.TITLES[cur].xp
        frac = (p.xp - base) / (nxt.xp - base)
    else
        frac = 1
    end
    Widgets.small("XP " .. p.xp .. (nxt and (" / " .. nxt.xp) or ""),
        60, 330, 400)
    Widgets.bar({x = 60, y = 356, w = 880, h = 16}, frac, Theme.blue)

    Widgets.panel({x = 60, y = 400, w = 280, h = 130})
    Widgets.small("ACHIEVEMENTS", 84, 418)
    Widgets.label(Achievements.count(p) .. " / " .. Achievements.total(),
        84, 440, 220, "left", Theme.mid)

    Widgets.panel({x = 360, y = 400, w = 280, h = 130})
    Widgets.small("PUZZLES", 384, 418)
    Widgets.label(Puzzles.solvedCount(p) .. " / " .. #Puzzles.list,
        384, 440, 220, "left", Theme.mid)

    Widgets.panel({x = 660, y = 400, w = 280, h = 130})
    Widgets.small("CAMPAIGN", 684, 418)
    Widgets.label(Campaign.best(p) .. " / " .. Campaign.count(),
        684, 440, 220, "left", Theme.mid)

    Widgets.panel({x = 60, y = 560, w = 880, h = 120})
    Widgets.small("Totals", 84, 578)
    Widgets.small("Chess moves: " .. p.movesPlayed, 84, 604, 380)
    Widgets.small("Cards used: " .. p.cardsUsed, 84, 630, 380)
    Widgets.small("Kings taken: " .. p.kingsTaken, 84, 656, 380)
    Widgets.small("Next title: " .. (nxt and nxt.name or "none"),
        500, 604, 380)
    Widgets.small("XP to next: " .. Profile.xpToNext(p), 500, 630, 380)
    Widgets.small("Longest game: " .. (p.longestGame or 0) .. " moves",
        500, 656, 380)

    backButton()
end

-- Settings --------------------------------------------------------------
local function settingsRow(key, label, y, valueText, active)
    Widgets.small(label, 80, y + 9, 420)
    add("setting", key, 620, y, 300, 38, valueText, active)
end

local function pickerRow(key, label, y, valueText)
    Widgets.small(label .. ": " .. valueText, 80, y + 9, 520)
    add(key, -1, 620, y, 60, 38, "<")
    add(key, 1, 740, y, 60, 38, ">")
end

function Screens.settings(s)
    begin()
    local w = love.graphics.getWidth()
    header("SETTINGS", "Sound, look and play options.")

    Widgets.panel({x = 60, y = 105, w = 880, h = 580})
    local y = 118
    local step = 44
    settingsRow("volume", "Sound volume", y,
        string.format("%d%%", math.floor(s.volume * 100 + 0.5)))
    y = y + step
    settingsRow("soundOn", "All sounds", y,
        s.soundOn and "ON" or "OFF", s.soundOn)
    y = y + step
    settingsRow("clickSounds", "Button clicks", y,
        s.clickSounds and "ON" or "OFF", s.clickSounds)
    y = y + step
    settingsRow("animations", "Card animations", y,
        s.animations and "ON" or "OFF", s.animations)
    y = y + step
    settingsRow("showHints", "Show move dots", y,
        s.showHints and "ON" or "OFF", s.showHints)
    y = y + step
    settingsRow("showCoords", "Show board letters", y,
        s.showCoords and "ON" or "OFF", s.showCoords)
    y = y + step
    settingsRow("fastBot", "Fast bot moves", y,
        s.fastBot and "ON" or "OFF", s.fastBot)
    y = y + step
    pickerRow("speed", "Animation speed", y, Settings.speedName(s))
    y = y + step
    pickerRow("style", "Piece style", y, Settings.styleName(s))
    y = y + step
    pickerRow("theme", "Board theme", y, Settings.themeName(s))
    y = y + step

    Widgets.small("Click a row to change it. Changes save at once.",
        80, y + 4, 700, Theme.faint)

    backButton()
end

-- Achievements ----------------------------------------------------------
local ACH_PER_PAGE = 24

function Screens.achievements(p, page)
    begin()
    page = page or 1
    local total = Achievements.total()
    local maxPage = math.max(1, math.ceil(total / ACH_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end
    header("ACHIEVEMENTS",
        Achievements.count(p) .. " of " .. total .. " done.")
    local colW = 430
    local first = (page - 1) * ACH_PER_PAGE + 1
    local last = math.min(total, first + ACH_PER_PAGE - 1)
    for i = first, last do
        local def = Achievements.list[i]
        local n = i - first
        local col = n % 2
        local row = math.floor(n / 2)
        local x = 60 + col * (colW + 20)
        local y = 102 + row * 46
        local done = p.achievements[def.id]
        love.graphics.setColor(done and Theme.ability or Theme.panel)
        love.graphics.rectangle("fill", x, y, colW, 40, 6)
        love.graphics.setColor(done and Theme.text or Theme.dim)
        love.graphics.setFont(Theme.small)
        love.graphics.print((done and "[x] " or "[ ] ") .. def.name,
            x + 10, y + 4)
        Widgets.tiny(def.desc, x + 10, y + 21, colW - 20,
            done and Theme.dim or Theme.faint)
    end
    add("achpage", -1, 340, 724, 120, 44, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 480, 736, 100,
        Theme.dim, "center")
    add("achpage", 1, 600, 724, 120, 44, ">", false)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Card codex ------------------------------------------------------------
local CODEX_PER_PAGE = 21

-- Each room is a filter for the codex list.
Screens.CODEX_ROOMS = {
    {name = "All", test = function() return true end},
    {name = "Abilities", test = function(c) return c.type == "ability" end},
    {name = "Curses", test = function(c) return c.type == "curse" end},
    {name = "Free", test = function(c) return c.free == true end},
    {name = "Tier 3", test = function(c) return c.tier == 3 end},
}

function Screens.codex(page, room)
    begin()
    page = page or 1
    room = room or 1
    if room < 1 or room > #Screens.CODEX_ROOMS then room = 1 end
    local filter = Screens.CODEX_ROOMS[room].test
    local list = {}
    for _, card in ipairs(Cards.all) do
        if filter(card) then list[#list + 1] = card end
    end
    local total = #list
    local maxPage = math.max(1, math.ceil(total / CODEX_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end

    header("CARD CODEX",
        #Cards.all .. " cards. " .. Screens.CODEX_ROOMS[room].name .. ": "
        .. total .. ". Tier 1 from move 1, tier 2 at 20, tier 3 at 32.")

    local first = (page - 1) * CODEX_PER_PAGE + 1
    local last = math.min(total, first + CODEX_PER_PAGE - 1)
    local idx = 0
    for i = first, last do
        local card = list[i]
        local col = idx % 3
        local row = math.floor(idx / 3)
        local x = 30 + col * 318
        local y = 108 + row * 76
        idx = idx + 1
        love.graphics.setColor(Theme.panel)
        love.graphics.rectangle("fill", x, y, 306, 68, 8)
        love.graphics.setColor(Theme.cardColour(card))
        love.graphics.rectangle("fill", x, y, 6, 68, 3)
        Widgets.small(card.name, x + 14, y + 5, 200, Theme.text)
        Widgets.tiny("tier " .. card.tier .. " - " .. card.type,
            x + 180, y + 7, 116, Theme.faint)
        Widgets.tiny(card.desc, x + 14, y + 24, 286, Theme.dim)
        if card.free then
            Widgets.tiny("free", x + 252, y + 48, 44, Theme.gold)
        end
    end

    for i, roomDef in ipairs(Screens.CODEX_ROOMS) do
        add("coderoom", i, 150 + (i - 1) * 124, 676, 116, 36,
            roomDef.name, i == room)
    end
    add("codepage", -1, 340, 724, 120, 44, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 480, 736, 100,
        Theme.dim, "center")
    add("codepage", 1, 600, 724, 120, 44, ">", false)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Campaign --------------------------------------------------------------
local function stagesWon(p)
    local n = 0
    for i = 1, Campaign.count() do
        if Campaign.status(p, i) == "won" then n = n + 1 end
    end
    return n
end

local function stateWord(status)
    if status == "won" then return "WON", Theme.ability end
    if status == "open" then return "OPEN", Theme.brass end
    return "LOCKED", Theme.faint
end

local CAMP_PER_PAGE = 8

function Screens.campaign(p, page)
    begin()
    page = page or 1
    local total = Campaign.count()
    local maxPage = math.max(1, math.ceil(total / CAMP_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end
    header("CAMPAIGN", stagesWon(p) .. " of " .. total
        .. " stages won. Cards start at stage 3.")

    local first = (page - 1) * CAMP_PER_PAGE + 1
    local last = math.min(total, first + CAMP_PER_PAGE - 1)
    for i = first, last do
        local stage = Campaign.STAGES[i]
        local row = i - first
        local y = 104 + row * 70
        local status = Campaign.status(p, i)
        local colour = Theme.panel
        if status == "won" then colour = {0.15, 0.30, 0.18}
        elseif status == "open" then colour = {0.18, 0.24, 0.34} end
        love.graphics.setColor(colour)
        love.graphics.rectangle("fill", 50, y, 900, 60, 8)

        -- The open stage gets a brass edge, so it is the first row you see.
        if status == "open" then
            love.graphics.setColor(Theme.brass)
            love.graphics.rectangle("fill", 50, y + 8, 4, 44, 2)
        end

        Widgets.label(tostring(stage.index), 68, y + 11, 40, "left",
            Theme.mid, status == "locked" and Theme.faint or Theme.gold)
        Widgets.small(stage.name, 116, y + 7, 300,
            status == "locked" and Theme.faint or Theme.text)
        Widgets.tiny(stage.text, 116, y + 30, 500, Theme.dim)
        Widgets.tiny("Elo " .. stage.elo, 640, y + 9, 100, Theme.dim)
        Widgets.tiny(stage.cards and "cards" or "no cards", 640, y + 29,
            100, Theme.faint)

        local word, wordColour = stateWord(status)
        Widgets.tiny(word, 744, y + 23, 84, wordColour, "right")

        local label = "PLAY"
        if status == "won" then label = "REPLAY"
        elseif status == "locked" then label = "LOCKED" end
        add("stage", i, 840, y + 9, 96, 42, label, status == "open",
            status == "open" and "primary" or nil)
    end
    add("campage", -1, 340, 724, 120, 44, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 480, 736, 100,
        Theme.dim, "center")
    add("campage", 1, 600, 724, 120, 44, ">", false)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Puzzles ---------------------------------------------------------------
local PUZZLES_PER_PAGE = 7

function Screens.puzzles(p, page)
    begin()
    page = page or 1
    local total = #Puzzles.list
    local maxPage = math.max(1, math.ceil(total / PUZZLES_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end
    header("PUZZLES", Puzzles.solvedCount(p) .. " of " .. total
        .. " solved. Take the enemy king in one move.")
    local first = (page - 1) * PUZZLES_PER_PAGE + 1
    local last = math.min(total, first + PUZZLES_PER_PAGE - 1)
    for i = first, last do
        local puzzle = Puzzles.list[i]
        local row = i - first
        local y = 110 + row * 82
        local solved = Puzzles.solved(p, puzzle.id)
        love.graphics.setColor(solved and {0.15, 0.30, 0.18} or Theme.panel)
        love.graphics.rectangle("fill", 60, y, 880, 68, 8)
        Widgets.small((solved and "[x] " or "[ ] ") .. puzzle.name,
            84, y + 6, 300, solved and Theme.ability or Theme.text)
        Widgets.tiny(puzzle.piece .. " - " .. puzzle.hint,
            84, y + 28, 640, Theme.dim)
        add("puzzle", puzzle.id, 820, y + 13, 100, 42,
            solved and "AGAIN" or "PLAY", solved)
    end
    add("puzpage", -1, 340, 724, 120, 44, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 480, 736, 100,
        Theme.dim, "center")
    add("puzpage", 1, 600, 724, 120, 44, ">", false)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Tutorial --------------------------------------------------------------
Screens.TUTORIAL_PAGES = {
    {
        title = "The goal",
        lines = {
            "This is chess, but the game ends in one way:",
            "take the enemy king.",
            "",
            "There is no check and no checkmate. If a piece",
            "can take the king, the game is over.",
            "",
            "Normal chess rules still apply for moves,",
            "castling, en passant and promotion.",
        },
    },
    {
        title = "The cards",
        lines = {
            "Each player has a hand of up to three cards.",
            "A card is an ability or a curse.",
            "",
            "Both players get a free draw at the start.",
            "After that you draw every five full moves.",
            "A draw shows three cards, and you keep one.",
            "",
            "A card costs your turn, unless it says free.",
        },
    },
    {
        title = "The clock",
        lines = {
            "The clock is the move number.",
            "",
            "Move 1: tier 1 cards can appear.",
            "Move 20: tier 2 cards can appear.",
            "Move 32: tier 3 cards can appear.",
            "",
            "The game is a draw at move 200.",
        },
    },
    {
        title = "How to play",
        lines = {
            "Click a piece, then click a marked square.",
            "Click a card to use it. Some cards ask for",
            "one or two squares.",
            "",
            "R restarts, Esc goes back.",
            "S saves, L loads.",
            "P writes the PGN of the last game.",
        },
    },
    {
        title = "Abilities",
        lines = {
            "An ability helps you. A green card is an ability.",
            "",
            "A card costs your turn, unless it says free.",
            "A free card lets you move in the same turn.",
            "",
            "Some cards need a square or two. The board",
            "marks every square that fits the card.",
        },
    },
    {
        title = "Curses",
        lines = {
            "A curse hurts you. A red card is a curse.",
            "",
            "You may still pick one if the other cards",
            "are worse. The bot never picks a curse when",
            "a good ability is in the same draw.",
            "",
            "Hand curses only last for the listed moves.",
        },
    },
    {
        title = "Modes",
        lines = {
            "Bot game: pick a level from 600 to 2800.",
            "Campaign: twenty-four stages, each one harder.",
            "Puzzles: take the king in one move.",
            "Daily: the same seed for every player today.",
            "Gauntlet: beat every bot level in one run.",
            "",
            "A loss in the gauntlet sends you back to stage one.",
        },
    },
    {
        title = "More rooms",
        lines = {
            "STATS shows your card use and game history.",
            "CARD COLLECTION shows every card you have",
            "seen in a draw or picked for your hand.",
            "REPLAYS keeps your last ten games.",
            "",
            "The codex has every card, with its tier",
            "and its full text.",
        },
    },
    {
        title = "Card locks and guards",
        lines = {
            "Some cards lock a piece type for a few turns.",
            "A locked rook, bishop, knight or queen cannot move.",
            "A frozen king stays on its square.",
            "",
            "A guard card saves one piece type from capture.",
            "A guarded queen cannot be taken by a move.",
            "",
            "Cleanse clears every lock and every move curse.",
        },
    },
    {
        title = "The third card pack",
        lines = {
            "Slide moves a bishop. Tower moves a rook.",
            "Turncoat turns one enemy pawn into your pawn.",
            "Sunbeam puts a pawn on a light square. Shade puts",
            "a knight on a dark square.",
            "",
            "Guard Small saves knights and bishops. Royal Guard",
            "saves the queen and the rooks. Levy adds two pawns.",
            "",
            "Beware Red Mist and Hunger: your next move must",
            "take a piece.",
        },
    },
    {
        title = "Settings and piece styles",
        lines = {
            "SETTINGS has sixteen board themes.",
            "Piece style tints the pieces: Classic, Ivory, Jade,",
            "Rose, Steel and Gold.",
            "",
            "Animation speed sets how fast moves and draws play.",
            "Instant moves the pieces with no slide.",
            "",
            "All sounds and Button clicks have their own switch.",
        },
    },
    {
        title = "Puzzles and packs",
        lines = {
            "The puzzle list has 6830 positions in 34 packs.",
            "Each one is checked: one move takes the enemy king.",
            "The side to move can be White or Black.",
            "",
            "Read the hint under the puzzle name.",
            "A solved puzzle turns green and stays solved.",
            "Each first solve gives 20 XP.",
        },
    },
    {
        title = "Replay and PGN tools",
        lines = {
            "Every finished game is kept in REPLAYS.",
            "The replay screen shows the moves, the cards and",
            "the draws.",
            "",
            "Press P to save the last game as last_game.pgn.",
            "The PGN screen shows the full PGN text.",
            "SAVE writes replay.pgn. COPY puts the text on the",
            "clipboard when the system has one.",
        },
    },
    {
        title = "Goals and profile",
        lines = {
            "There are 65 goals. Each one gives 25 XP.",
            "Goals watch wins, streaks, rating, cards, puzzles,",
            "campaign stages, gauntlet runs and every mode.",
            "",
            "STATS shows card tiers, wins by colour, the longest",
            "game and the fastest win.",
            "",
            "Titles go from Beginner to Grandmaster at 2800 XP.",
        },
    },
}

function Screens.tutorial(page)
    begin()
    page = page or 1
    if page < 1 then page = 1 end
    if page > #Screens.TUTORIAL_PAGES then page = #Screens.TUTORIAL_PAGES end
    local sheet = Screens.TUTORIAL_PAGES[page]

    header("HOW TO PLAY", "Page " .. page .. " of " .. #Screens.TUTORIAL_PAGES)
    Widgets.panel({x = 120, y = 120, w = 760, h = 520})
    Widgets.label(sheet.title, 160, 150, 680, "center", Theme.mid,
        Theme.gold)
    for i, line in ipairs(sheet.lines) do
        Widgets.small(line, 160, 210 + (i - 1) * 30, 680,
            line == "" and Theme.faint or Theme.text)
    end

    -- One mark per page, so the reader can see how much is left.
    local pages = #Screens.TUTORIAL_PAGES
    local startX = 500 - (pages - 1) * 11
    for i = 1, pages do
        love.graphics.setColor(i == page and Theme.brass or Theme.line)
        love.graphics.circle("fill", startX + (i - 1) * 22, 678, 5)
    end

    add("tutorial", -1, 320, 724, 140, 44, "PREV")
    add("tutorial", 1, 540, 724, 140, 44, "NEXT")
    add("back", nil, 24, 724, 120, 44, "BACK")
end

-- Replay ----------------------------------------------------------------
local function count(n, word)
    if n == 1 then return n .. " " .. word end
    return n .. " " .. word .. "s"
end

local REPLAY_ROWS = 22
local REPLAY_PER_PAGE = REPLAY_ROWS * 2

function Screens.replay(r, page)
    begin()
    page = page or 1
    local st = Replay.stats(r)
    header("REPLAY", Replay.summary(r) .. " - Result "
        .. Replay.resultString(r) .. " - "
        .. count(st.moves, "move") .. ", " .. count(st.cards, "card")
        .. ", " .. count(st.captures, "capture") .. ".")
    Widgets.panel({x = 60, y = 105, w = 880, h = 560})

    local moves = {}
    for _, entry in ipairs(r.entries) do
        if entry.kind == "move" then
            local prefix = ""
            if entry.colour == "w" then
                prefix = (entry.fullmove or "?") .. ". "
            end
            local text = prefix .. Replay.san(entry)
            if entry.capture then text = text .. "  x" end
            moves[#moves + 1] = text
        elseif entry.kind == "card" then
            moves[#moves + 1] = "{" .. (entry.name or "card") .. "}"
        elseif entry.kind == "draft" then
            moves[#moves + 1] = "{draw: " .. (entry.id or "?") .. "}"
        end
    end

    local maxPage = math.max(1, math.ceil(#moves / REPLAY_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end

    if #moves == 0 then
        Widgets.small("No moves yet. Play a game, then press V.",
            84, 125, 700, Theme.dim)
    end

    local first = (page - 1) * REPLAY_PER_PAGE + 1
    local last = math.min(#moves, first + REPLAY_PER_PAGE - 1)
    for i = first, last do
        local n = i - first
        local col = n >= REPLAY_ROWS and 1 or 0
        local row = n % REPLAY_ROWS
        local x = 84 + col * 430
        local y = 125 + row * 22
        Widgets.tiny(moves[i], x, y, 400, Theme.text)
    end

    Widgets.small("White: " .. (st.byColour.w or 0) .. " moves, Black: "
        .. (st.byColour.b or 0) .. " moves. Draws: " .. st.drafts,
        84, 610, 500, Theme.dim)
    Widgets.small("Press P to save the PGN. V shows this screen.",
        84, 632, 500, Theme.faint)
    add("replaypage", -1, 470, 626, 60, 36, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 535, 636, 110,
        Theme.dim, "center")
    add("replaypage", 1, 650, 626, 60, 36, ">", false)
    add("viewpgn", nil, 760, 626, 150, 40, "VIEW PGN", true)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- PGN viewer -------------------------------------------------------------
local PGN_LINES_PER_PAGE = 20

function Screens.pgn(r, page)
    begin()
    page = page or 1
    local lines = Replay.pgnLines(r)
    local total = #lines
    local maxPage = math.max(1, math.ceil(total / PGN_LINES_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end
    header("PGN", "The game as a PGN file. " .. total .. " lines.")
    Widgets.panel({x = 60, y = 104, w = 880, h = 508})
    local first = (page - 1) * PGN_LINES_PER_PAGE + 1
    for i = first, math.min(total, first + PGN_LINES_PER_PAGE - 1) do
        Widgets.tiny(lines[i], 84, 122 + (i - first) * 24, 840, Theme.text)
    end
    if total == 0 then
        Widgets.small("No PGN text. Play a game first.", 84, 140, 700,
            Theme.dim)
    end
    add("savepgn", nil, 56, 624, 170, 40, "SAVE PGN", true, "primary")
    add("copypgn", nil, 246, 624, 170, 40, "COPY PGN")
    add("pgnpage", -1, 480, 624, 100, 40, "<")
    Widgets.small("Page " .. page .. " of " .. maxPage, 590, 636, 120,
        Theme.dim, "center")
    add("pgnpage", 1, 720, 624, 100, 40, ">")
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Stats -----------------------------------------------------------------
function Screens.stats(p)
    begin()
    local w = love.graphics.getWidth()
    header("STATS", "Your play record from every game mode.")

    Widgets.panel({x = 60, y = 104, w = 420, h = 250})
    Widgets.small("CARDS BY TYPE", 84, 122)
    local byType = p.cardsByType or {}
    Widgets.label("Abilities: " .. (byType.ability or 0), 84, 152,
        360, "left", Theme.mid, Theme.ability)
    Widgets.label("Curses: " .. (byType.curse or 0), 84, 192,
        360, "left", Theme.mid, Theme.curse)
    Widgets.small("Cards used: " .. p.cardsUsed, 84, 236, 360)
    Widgets.small("Moves played: " .. p.movesPlayed, 84, 258, 360)
    Widgets.small("Kings taken: " .. p.kingsTaken, 84, 280, 360)
    local tiers = p.cardTiers or {}
    Widgets.small("Tier cards: " .. (tiers[1] or 0) .. " / "
        .. (tiers[2] or 0) .. " / " .. (tiers[3] or 0), 84, 302, 360)
    local byColour = p.winsByColour or {}
    Widgets.small("Wins as White: " .. (byColour.w or 0)
        .. ", as Black: " .. (byColour.b or 0), 84, 324, 360)
    local fastest = p.fastestWin or 0
    Widgets.small("Fastest win: " .. (fastest > 0 and (fastest .. " moves")
        or "none"), 84, 346, 360)

    Widgets.panel({x = 500, y = 104, w = 440, h = 250})
    Widgets.small("GAMES BY MODE", 524, 122)
    local order = {"bot", "campaign", "puzzle", "daily", "seed", "gauntlet"}
    local y = 152
    for _, mode in ipairs(order) do
        local n = (p.gamesByMode and p.gamesByMode[mode]) or 0
        Widgets.small(string.upper(mode:sub(1, 1)) .. mode:sub(2)
            .. ": " .. n, 524, y, 200)
        y = y + 26
    end
    local best = (p.gauntlet and p.gauntlet.best) or 0
    Widgets.small("Gauntlet best: " .. best .. " wins in a row",
        700, 282, 230, Theme.gold)

    Widgets.panel({x = 60, y = 368, w = 880, h = 336})
    Widgets.small("RECENT GAMES", 84, 386)
    local history = p.history or {}
    if #history == 0 then
        Widgets.small("No games yet. Play one and come back.",
            84, 420, 700, Theme.dim)
    end
    local first = math.max(1, #history - 9)
    local row = 0
    for i = #history, first, -1 do
        local h = history[i]
        local word = "Loss"
        if h.result == "draw" then word = "Draw"
        elseif h.result == h.colour then word = "Win" end
        local line = string.format("%s  %s  vs %s  %d moves  %d cards",
            tostring(h.date or "--"), word, tostring(h.elo or "-"),
            h.moves or 0, h.cards or 0)
        Widgets.tiny(line, 84, 416 + row * 26, 820, Theme.text)
        row = row + 1
    end

    backButton()
end

-- Card collection --------------------------------------------------------
local COLLECTION_PER_PAGE = 21

function Screens.collection(p, page, ownedOnly)
    begin()
    page = page or 1
    local list = {}
    for _, card in ipairs(Cards.all) do
        if not ownedOnly or (p.cardsOwned and p.cardsOwned[card.id]) then
            list[#list + 1] = card
        end
    end
    local total = #list
    local maxPage = math.max(1, math.ceil(total / COLLECTION_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end

    local seen = 0
    for _, card in ipairs(Cards.all) do
        if Profile.collected(p, card.id) then seen = seen + 1 end
    end
    local owned = 0
    for _ in pairs(p.cardsOwned or {}) do owned = owned + 1 end
    header("CARD COLLECTION", seen .. " of " .. #Cards.all
        .. " seen. " .. owned .. " picked for your hand.")

    if total == 0 then
        Widgets.small("No cards here yet. Pick a card in a draw.",
            84, 140, 700, Theme.dim)
    end
    local first = (page - 1) * COLLECTION_PER_PAGE + 1
    local last = math.min(total, first + COLLECTION_PER_PAGE - 1)
    local idx = 0
    for i = first, last do
        local card = list[i]
        local col = idx % 3
        local row = math.floor(idx / 3)
        local x = 30 + col * 318
        local y = 108 + row * 78
        idx = idx + 1
        local got = Profile.collected(p, card.id)
        local has = p.cardsOwned and p.cardsOwned[card.id]
        love.graphics.setColor(Theme.panel)
        love.graphics.rectangle("fill", x, y, 306, 70, 8)
        love.graphics.setColor(got and Theme.cardColour(card) or Theme.faint)
        love.graphics.rectangle("fill", x, y, 6, 70, 3)
        Widgets.small(got and card.name or "???", x + 14, y + 5, 190,
            got and Theme.text or Theme.faint)
        Widgets.tiny(has and "owned" or (got and "seen" or "new"),
            x + 200, y + 7, 96, has and Theme.gold or Theme.faint, "right")
        Widgets.tiny(got and card.desc or "Pick this card to learn it.",
            x + 14, y + 25, 286, got and Theme.dim or Theme.faint)
    end

    add("colpage", -1, 280, 724, 110, 44, "<", false)
    add("colpage", 1, 510, 724, 110, 44, ">", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 400, 736, 100,
        Theme.dim, "center")
    add("colfilter", not ownedOnly, 640, 724, 150, 44,
        ownedOnly and "OWNED" or "ALL", ownedOnly)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

-- Replay browser ---------------------------------------------------------
local REPLAYS_PER_PAGE = 6

function Screens.replays(p, page)
    begin()
    page = page or 1
    local list = p.replays or {}
    local total = #list
    local maxPage = math.max(1, math.ceil(total / REPLAYS_PER_PAGE))
    if page > maxPage then page = maxPage end
    if page < 1 then page = 1 end
    header("REPLAYS", total .. " saved games. The list keeps the last ten.")

    if total == 0 then
        Widgets.small("No saved games yet. Finish a game to fill this list.",
            84, 140, 700, Theme.dim)
    end
    -- Newest game first.
    for slot = 1, REPLAYS_PER_PAGE do
        local index = total - (page - 1) * REPLAYS_PER_PAGE - slot + 1
        local r = list[index]
        if r then
            local y = 108 + (slot - 1) * 84
            love.graphics.setColor(Theme.panel)
            love.graphics.rectangle("fill", 60, y, 880, 70, 8)
            Widgets.small(Replay.summary(r), 84, y + 8, 500, Theme.text)
            local meta = r.meta or {}
            Widgets.tiny("Result " .. Replay.resultString(r) .. " - "
                .. (meta.date or "--"), 84, y + 32, 400, Theme.dim)
            Widgets.tiny(Replay.countMoves(r) .. " moves, "
                .. Replay.countCards(r) .. " cards", 84, y + 48, 400,
                Theme.faint)
            add("viewreplay", index, 820, y + 14, 100, 42, "VIEW", true)
        end
    end
    add("repage", -1, 340, 724, 120, 44, "<", false)
    Widgets.small("Page " .. page .. " of " .. maxPage, 480, 736, 100,
        Theme.dim, "center")
    add("repage", 1, 600, 724, 120, 44, ">", false)
    add("back", nil, 24, 724, 120, 44, "BACK")
    return maxPage
end

return Screens
