-- User settings. Small values, checked before they are saved.

local Settings = {}

Settings.THEMES = {"Classic", "Forest", "Ocean", "Midnight", "Candy",
    "Sand", "Moss", "Steel", "Plum", "Ember", "Ice", "Coffee", "Lemon",
    "Berry", "Night", "Clay"}

-- Piece styles tint the piece pictures. index 1 is the plain art.
Settings.STYLES = {"Classic", "Ivory", "Jade", "Rose", "Steel", "Gold"}

-- Animation speed. Each one gives a time factor for moves and draws.
Settings.SPEEDS = {"Slow", "Normal", "Fast", "Instant"}
local SPEED_FACTOR = {2, 1, 0.5, 0}

Settings.defaults = {
    volume = 0.7,
    music = 0.4,
    theme = 1,          -- index into Settings.THEMES
    style = 1,          -- index into Settings.STYLES
    speed = 2,          -- index into Settings.SPEEDS
    animations = true,
    showHints = true,
    showCoords = true,
    autoSave = true,
    fastBot = false,
    soundOn = true,
    clickSounds = true,
}

function Settings.new()
    local s = {}
    for key, value in pairs(Settings.defaults) do s[key] = value end
    return s
end

local function isNumber(value)
    return type(value) == "number" and value == value  -- rejects NaN
end

-- Set one value. Returns true, or false and a reason.
function Settings.set(s, key, value)
    if Settings.defaults[key] == nil then
        return false, "There is no setting called " .. tostring(key) .. "."
    end
    if key == "volume" or key == "music" then
        if not isNumber(value) then return false, "The volume must be a number." end
        if value < 0 or value > 1 then return false, "The volume must be 0 to 1." end
    elseif key == "theme" then
        if not isNumber(value) then return false, "The theme must be a number." end
        if value < 1 or value > #Settings.THEMES then
            return false, "There is no theme " .. tostring(value) .. "."
        end
    elseif key == "style" then
        if not isNumber(value) then return false, "The style must be a number." end
        if value < 1 or value > #Settings.STYLES then
            return false, "There is no piece style " .. tostring(value) .. "."
        end
    elseif key == "speed" then
        if not isNumber(value) then return false, "The speed must be a number." end
        if value < 1 or value > #Settings.SPEEDS then
            return false, "There is no speed " .. tostring(value) .. "."
        end
    elseif key == "animations" or key == "showHints" or key == "showCoords"
        or key == "autoSave" or key == "fastBot" or key == "soundOn"
        or key == "clickSounds" then
        if type(value) ~= "boolean" then
            return false, "This setting must be true or false."
        end
    end
    s[key] = value
    return true
end

function Settings.toggle(s, key)
    if type(s[key]) == "boolean" then
        s[key] = not s[key]
    end
    return s[key]
end

function Settings.cycleTheme(s, step)
    step = step or 1
    local n = #Settings.THEMES
    s.theme = ((s.theme - 1 + step) % n) + 1
    return s.theme
end

function Settings.cycleStyle(s, step)
    step = step or 1
    local n = #Settings.STYLES
    s.style = ((s.style - 1 + step) % n) + 1
    return s.style
end

function Settings.styleName(s)
    return Settings.STYLES[s.style] or Settings.STYLES[1]
end

function Settings.cycleSpeed(s, step)
    step = step or 1
    local n = #Settings.SPEEDS
    s.speed = ((s.speed - 1 + step) % n) + 1
    return s.speed
end

function Settings.speedName(s)
    return Settings.SPEEDS[s.speed] or Settings.SPEEDS[2]
end

-- Time factor for moves and draws. Instant is zero.
function Settings.speedFactor(s)
    return SPEED_FACTOR[s.speed] or 1
end

function Settings.themeName(s)
    return Settings.THEMES[s.theme] or Settings.THEMES[1]
end

function Settings.toData(s)
    local data = {}
    for key in pairs(Settings.defaults) do data[key] = s[key] end
    return data
end

function Settings.fromData(data)
    local s = Settings.new()
    if type(data) ~= "table" then return s end
    for key, value in pairs(data) do
        Settings.set(s, key, value)  -- bad old values are ignored
    end
    return s
end

return Settings
