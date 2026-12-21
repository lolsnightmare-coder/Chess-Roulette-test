-- Title screen: the club entrance. Start a game on the left, read your
-- record on the right, reach the other screens from the row at the bottom.

local Theme = require("src.ui.theme")
local Widgets = require("src.ui.widgets")
local Profile = require("src.profile")
local Achievements = require("src.achievements")
local Puzzles = require("src.puzzles")
local Campaign = require("src.campaign")

local Menu = {}

local buttons = {}

local ELO = {600, 900, 1200, 1600, 2000, 2400, 2800}

local PLAY = {x = 72, y = 248, w = 336, h = 64}
local CAMPAIGN = {x = 72, y = 328, w = 162, h = 48}
local PUZZLES = {x = 246, y = 328, w = 162, h = 48}
local CARDS = {x = 72, y = 490, w = 162, h = 44}
local HINTS = {x = 246, y = 490, w = 162, h = 44}
local LINKS = {
    {"profile", "Profile"},
    {"achievements", "Achievements"},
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
    for i, elo in ipairs(ELO) do
        add("elo", elo, {x = 72 + (i - 1) * 48, y = 426, w = 44, h = 40})
    end
    add("cards", true, CARDS)
    add("hints", true, HINTS)
    for i, link in ipairs(LINKS) do
        add(link[1], true, {x = 72 + (i - 1) * 144, y = 714, w = 132, h = 42})
    end
end

function Menu.hit(x, y)
    for _, b in ipairs(buttons) do
        if Widgets.contains(b, x, y) then return b end
    end
    return nil
end

local function record(p)
    local panel = {x = 568, y = 248, w = 360, h = 286}
    Widgets.panel(panel, Theme.panel, Theme.line)

    local x = panel.x + 26
    Widgets.small("Rating", x, panel.y + 24, 200)
    Widgets.label(tostring(p.rating), x, panel.y + 44, 200, "left",
        Theme.huge, Theme.text)
    Widgets.small(Profile.title(p), x + 130, panel.y + 76, 200)

    Widgets.rule(x, panel.y + 118, panel.w - 52)

    Widgets.small(string.format("%d wins, %d losses, %d draws",
        p.wins, p.losses, p.draws), x, panel.y + 136, 300)

    Widgets.small("Achievements " .. Achievements.count(p) .. " of "
        .. Achievements.total(), x, panel.y + 172, 300)
    Widgets.small("Puzzles " .. Puzzles.solvedCount(p) .. " of "
        .. #Puzzles.list, x, panel.y + 198, 300)
    Widgets.small("Campaign " .. Campaign.best(p) .. " of "
        .. Campaign.count(), x, panel.y + 224, 300)
end

function Menu.draw(state)
    local w, h = love.graphics.getDimensions()
    build()

    Widgets.label("Chess Roulette", 68, 92, 460, "left", Theme.huge)
    Widgets.rule(72, 176, 336, Theme.brassDark)
    Widgets.small("Normal chess. Hidden cards. Take the king.",
        72, 192, 400, Theme.dim)

    Widgets.button(PLAY, "Play", false, "primary")
    Widgets.button(CAMPAIGN, "Campaign", false)
    Widgets.button(PUZZLES, "Puzzles", false)

    Widgets.small("Bot level", 72, 404, 200)
    for _, b in ipairs(buttons) do
        if b.kind == "elo" then
            Widgets.button(b, tostring(b.value), b.value == state.elo)
        end
    end

    Widgets.button(CARDS, state.cardsOn and "Cards: on" or "Cards: off",
        state.cardsOn)
    Widgets.button(HINTS, state.settings.showHints and "Hints: on" or "Hints: off",
        state.settings.showHints)

    Widgets.rule(72, 566, 336, Theme.line)
    Widgets.small("Win by taking the king.", 72, 582, 340)
    Widgets.small("A draw offers three cards every few moves.",
        72, 606, 340)
    Widgets.small("Your rating moves after each game.", 72, 630, 340)

    if state.profile then record(state.profile) end

    local first = #buttons - #LINKS + 1
    for i, link in ipairs(LINKS) do
        Widgets.button(buttons[first + i - 1], link[2], false)
    end
end

return Menu
