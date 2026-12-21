-- Colours, board palettes and fonts for every screen.
--
-- The look is a private chess club: green baize, brass and cream. Brass is
-- the only bright colour, so it marks the one action that matters on a
-- screen. Everything else stays quiet.

local Theme = {}

local function hex(value)
    return {
        tonumber(value:sub(1, 2), 16) / 255,
        tonumber(value:sub(3, 4), 16) / 255,
        tonumber(value:sub(5, 6), 16) / 255,
    }
end

Theme.ink = hex("0d1210")
Theme.background = hex("111814")
Theme.panel = hex("19221c")
Theme.panelLight = hex("243029")
Theme.line = hex("35443a")
Theme.text = hex("f1eadb")
Theme.dim = hex("a9a495")
Theme.faint = hex("6f7568")

Theme.brass = hex("c99a4b")
Theme.brassDark = hex("8f6b2f")
Theme.brassLight = hex("dcb266")
Theme.ability = hex("4f9c6c")
Theme.curse = hex("a8544c")
Theme.blue = hex("6a90b8")
Theme.purple = hex("8a76b8")

-- Kept for the old callers: the first board, and the mark colours.
Theme.select = Theme.brass
Theme.hint = {0.10, 0.09, 0.06, 0.34}
Theme.gold = Theme.brass

Theme.boards = {
    {
        name = "Walnut",
        light = hex("e7d7b6"),
        dark = hex("8d6142"),
    },
    {
        name = "Sage",
        light = hex("d3dcc4"),
        dark = hex("5b7154"),
    },
    {
        name = "Slate",
        light = hex("ccd5da"),
        dark = hex("546a7b"),
    },
    {
        name = "Midnight",
        light = hex("6a7085"),
        dark = hex("343a4c"),
    },
    {
        name = "Rose",
        light = hex("e8cfd2"),
        dark = hex("9b6470"),
    },
    {
        name = "Sand",
        light = hex("efe0bd"),
        dark = hex("b08a54"),
    },
    {
        name = "Moss",
        light = hex("c9d6b2"),
        dark = hex("455f3c"),
    },
    {
        name = "Steel",
        light = hex("d3dde3"),
        dark = hex("4a6070"),
    },
    {
        name = "Plum",
        light = hex("e0cfe2"),
        dark = hex("6c4a78"),
    },
    {
        name = "Ember",
        light = hex("ecd2b4"),
        dark = hex("93452f"),
    },
    {
        name = "Ice",
        light = hex("dbe9f2"),
        dark = hex("5c7c94"),
    },
    {
        name = "Coffee",
        light = hex("e6d8c3"),
        dark = hex("6f4e37"),
    },
    {
        name = "Lemon",
        light = hex("f3e8b8"),
        dark = hex("b39b3e"),
    },
    {
        name = "Berry",
        light = hex("e6d2e8"),
        dark = hex("7a4f8a"),
    },
    {
        name = "Night",
        light = hex("5e6472"),
        dark = hex("22252e"),
    },
    {
        name = "Clay",
        light = hex("e8cbb8"),
        dark = hex("a35d3f"),
    },
}

-- The old names point at the first palette.
Theme.light = Theme.boards[1].light
Theme.dark = Theme.boards[1].dark

function Theme.palette(index)
    return Theme.boards[index] or Theme.boards[1]
end

local function font(size, path)
    if path then
        local ok, loaded = pcall(love.graphics.newFont, path, size)
        if ok then return loaded end
    end
    return love.graphics.newFont(size)
end

function Theme.load()
    local serif = "assets/fonts/PlayfairDisplay.ttf"
    Theme.tiny = font(12)
    Theme.small = font(15)
    Theme.font = font(19)
    Theme.mid = font(26, serif)
    Theme.big = font(36, serif)
    Theme.huge = font(52, serif)
    Theme.serifSmall = font(18, serif)
end

function Theme.cardColour(card)
    return card.type == "ability" and Theme.ability or Theme.curse
end

return Theme
