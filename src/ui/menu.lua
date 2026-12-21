-- Title screen: the club entrance. Start a game on the left, read your
-- record on the right, reach the other screens from the two rows at the
-- bottom.

local Theme = require("src.ui.theme")
local Widgets = require("src.ui.widgets")
local Profile = require("src.profile")
local Achievements = require("src.achievements")
local Puzzles = require("src.puzzles")
local Campaign = require("src.campaign")
local Cards = require("src.cards")

local Menu = {}

local buttons = {}

local ELO = {600, 900, 1200, 1600, 2000, 2400, 2800}

local PLAY = {x = 72, y = 248, w = 336, h = 64}
local CAMPAIGN = {x = 72, y = 328, w = 162, h = 48}
local PUZZLES = {x = 246, y = 328, w = 162, h = 48}
local DAILY = {x = 72, y = 384, w = 162, h = 36}
local GAUNTLET = {x = 246, y = 384, w = 162, h = 36}
local CARDS = {x = 72, y = 490, w = 162, h = 44}
local HINTS = {x = 246, y = 490, w = 162, h = 44}
local MODES = {
    {"stats", "Stats"},
    {"collection", "Collection"},
    {"replays", "Replays"},
    {"seed", "Seed run"},
}
local LINKS = {
    {"profile", "Profile"},
    {"achievements", "Goals"},
    {"codex", "Card codex"},
    {"settings", "Settings"},
    {"tutorial", "How to play"},
    {"load", "Load game"},
}

local function add(kind, value, rect)
    buttons[#buttons + 1] = {
        kind = kind, value = value,
        x = rect.x, y = rect.y, w = rect.w, h = rect.h,
    }
end

local function build()
    buttons = {}
    add("play", true, PLAY)
    add("campaign", true, CAMPAIGN)
    add("puzzles", true, PUZZLES)
    add("daily", true, DAILY)
    add("gauntlet", true, GAUNTLET)
    for i, elo in ipairs(ELO) do
        add("elo", elo, {x = 72 + (i - 1) * 48, y = 434, w = 44, h = 36})
    end
    add("cards", true, CARDS)
    add("hints", true, HINTS)
    for i, item in ipairs(MODES) do
        add(item[1], true, {x = 60 + (i - 1) * 158, y = 660, w = 150, h = 42})
    end
    for i, link in ipairs(LINKS) do
        add(link[1], true, {x = 60 + (i - 1) * 116, y = 714, w = 110, h = 42})
    end
end

function Menu.hit(x, y)
    for _, b in ipairs(buttons) do
        if Widgets.contains(b, x, y) then return b end
    end
    return nil
end

local function record(p)
    local panel = {x = 568, y = 248, w = 360, h = 300}
    Widgets.panel(panel, Theme.panel, Theme.line)

    local x = panel.x + 26
    Widgets.small("Rating", x, panel.y + 20, 200)
    Widgets.label(tostring(p.rating), x, panel.y + 38, 200, "left",
        Theme.huge, Theme.text)
    Widgets.small(Profile.title(p), x + 130, panel.y + 68, 200)

    Widgets.rule(x, panel.y + 106, panel.w - 52)

    Widgets.small(string.format("%d wins, %d losses, %d draws",
        p.wins, p.losses, p.draws), x, panel.y + 120, 300)
    Widgets.small("Best win streak: " .. tostring(p.bestStreak),
        x, panel.y + 146, 300)

    Widgets.small("Achievements " .. Achievements.count(p) .. " of "
        .. Achievements.total(), x, panel.y + 180, 300)
    Widgets.small("Puzzles " .. Puzzles.solvedCount(p) .. " of "
        .. #Puzzles.list, x, panel.y + 204, 300)
    Widgets.small("Campaign " .. Campaign.best(p) .. " of "
        .. Campaign.count(), x, panel.y + 228, 300)
    local seen = 0
    for _, card in ipairs(Cards.all) do
        if Profile.collected(p, card.id) then seen = seen + 1 end
    end
    Widgets.small("Cards seen " .. seen .. " of " .. #Cards.all,
        x, panel.y + 252, 300)
end

function Menu.draw(state)
    local w, h = love.graphics.getDimensions()
    build()

    Widgets.label("Chess Roulette", 68, 84, 460, "left", Theme.huge)
    Widgets.rule(72, 162, 336, Theme.brassDark)
    Widgets.small("Normal chess. Hidden cards. Take the king.",
        72, 176, 400, Theme.dim)

    Widgets.button(PLAY, "Play", false, "primary")
    Widgets.button(CAMPAIGN, "Campaign", false)
    Widgets.button(PUZZLES, "Puzzles", false)
    Widgets.button(DAILY, "Daily", false)
    Widgets.button(GAUNTLET, "Gauntlet", false)

    Widgets.small("Bot level", 72, 408, 200)
    for _, b in ipairs(buttons) do
        if b.kind == "elo" then
            Widgets.button(b, tostring(b.value), b.value == state.elo)
        end
    end

    Widgets.button(CARDS, state.cardsOn and "Cards: on" or "Cards: off",
        state.cardsOn)
    Widgets.button(HINTS, state.settings.showHints and "Hints: on" or "Hints: off",
        state.settings.showHints)

    Widgets.rule(72, 548, 336, Theme.line)
    Widgets.small("Win by taking the king.", 72, 560, 340)
    Widgets.small("A draw offers three cards every few moves.",
        72, 582, 340)
    Widgets.small("Your rating moves after each game.", 72, 604, 340)

    if state.profile then record(state.profile) end

    for _, b in ipairs(buttons) do
        if b.kind == "daily" or b.kind == "gauntlet" then
            Widgets.button(b, b.kind == "daily" and "Daily" or "Gauntlet",
                false)
        end
    end
    local firstMode = #buttons - #LINKS - #MODES + 1
    for i, item in ipairs(MODES) do
        Widgets.button(buttons[firstMode + i - 1], item[2], false)
    end
    local firstLink = #buttons - #LINKS + 1
    for i, link in ipairs(LINKS) do
        Widgets.button(buttons[firstLink + i - 1], link[2], false)
    end
end

return Menu
