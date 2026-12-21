-- Special game modes: seed runs, the daily game and the gauntlet.
-- No love.* calls here, so the terminal tests can use this file.

local Modes = {}

-- The gauntlet climbs through the bot levels from weak to strong.
Modes.GAUNTLET = {600, 900, 1200, 1600, 2000, 2400, 2800}

-- The daily seed comes from the date, so every player gets the same draws.
function Modes.dailySeed(dateText)
    local stamp = dateText or os.date("%Y%m%d")
    local n = tonumber(stamp)
    if not n or n <= 0 then return 20261221 end
    return n
end

-- A fresh seed for a seeded run. Each run counts up from 1000.
function Modes.nextSeed(p)
    p.seedRuns = (p.seedRuns or 0) + 1
    return 1000 + p.seedRuns
end

-- The bot level for a gauntlet step.
function Modes.gauntletElo(step)
    local elo = Modes.GAUNTLET[step or 1]
    return elo or Modes.GAUNTLET[#Modes.GAUNTLET]
end

-- Save and check the daily result. Returns true when this is the first
-- daily game for that date.
function Modes.finishDaily(p, seed, won, result)
    p.daily = p.daily or {}
    local first = p.daily.date ~= seed
    p.daily.date = seed
    p.daily.result = result
    p.daily.won = won == true
    p.flags = p.flags or {}
    p.flags.dailyDone = true
    return first
end

-- Take the result of one gauntlet game. The step goes up on a win and back
-- to one on a loss. Returns the new step and the best step reached.
function Modes.finishGauntlet(p, step, won)
    p.gauntlet = p.gauntlet or {best = 0}
    local nextStep = 1
    if won then nextStep = (step or 1) + 1 end
    local cleared = nextStep - 1
    if cleared > p.gauntlet.best then p.gauntlet.best = cleared end
    if cleared >= 5 then
        p.flags = p.flags or {}
        p.flags.gauntletFive = true
    end
    if nextStep > #Modes.GAUNTLET then nextStep = 1 end
    return nextStep, p.gauntlet.best
end

return Modes
