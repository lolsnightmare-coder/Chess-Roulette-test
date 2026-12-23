-- special game modes: seed runs, daily game and gauntlet
-- no love calls here, so terminal tests can use this file

local Modes = {}

-- gauntlet climbs through bot levels from weak to strong
Modes.GAUNTLET = {600, 900, 1200, 1600, 2000, 2400, 2800}

-- daily seed comes from date, so every player gets same draws
function Modes.dailySeed(dateText)
    local stamp = dateText or os.date("%Y%m%d")
    local n = tonumber(stamp)
    if not n or n <= 0 then return 20261221 end
    return n
end

-- fresh seed for a seeded run, each run counts up from 1000
function Modes.nextSeed(p)
    p.seedRuns = (p.seedRuns or 0) + 1
    return 1000 + p.seedRuns
end

-- bot level for a gauntlet step
function Modes.gauntletElo(step)
    local elo = Modes.GAUNTLET[step or 1]
    return elo or Modes.GAUNTLET[#Modes.GAUNTLET]
end

-- save and check daily result, true when first
-- daily game for that date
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

-- take result of one gauntlet game, step up on win back
-- to one on loss, returns new step and best reached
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
