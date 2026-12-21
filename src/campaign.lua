-- Campaign: twenty-four games against stronger bots. Win one to open the next.

local Campaign = {}

Campaign.STAGES = {
    {
        index = 1, name = "The Pawn", elo = 600, cards = false, xp = 60,
        text = "A friendly game. No cards. Learn how the pieces move.",
    },
    {
        index = 2, name = "The Student", elo = 900, cards = false, xp = 80,
        text = "The student likes cheap tricks. Watch your queen.",
    },
    {
        index = 3, name = "The Clerk", elo = 1200, cards = true, xp = 100,
        text = "Cards are on now. Draw early and keep one card safe.",
    },
    {
        index = 4, name = "The Duelist", elo = 1400, cards = true, xp = 120,
        text = "The duelist trades pieces fast. Do not lose your king.",
    },
    {
        index = 5, name = "The Wall", elo = 1600, cards = true, xp = 150,
        text = "The wall defends well. Break it with a plan, not a rush.",
    },
    {
        index = 6, name = "The Hunter", elo = 1800, cards = true, xp = 180,
        text = "The hunter looks for your king from move one.",
    },
    {
        index = 7, name = "The Master", elo = 2000, cards = true, xp = 220,
        text = "The master sees three moves ahead. Take your time.",
    },
    {
        index = 8, name = "The King", elo = 2200, cards = true, xp = 300,
        text = "The king of the old club. Take the crown from him.",
    },
    {
        index = 9, name = "The Spymaster", elo = 2400, cards = true, xp = 340,
        text = "She reads every drawn hand. Keep a free card ready.",
    },
    {
        index = 10, name = "The Iron Wall", elo = 2400, cards = true, xp = 360,
        text = "Slow moves and hard defense. Break the wall.",
    },
    {
        index = 11, name = "The Trickster", elo = 2400, cards = true, xp = 380,
        text = "Curses come fast. Cleanse or play around them.",
    },
    {
        index = 12, name = "The Executioner", elo = 2400, cards = true, xp = 400,
        text = "One slip and your king is gone. Check every square.",
    },
    {
        index = 13, name = "The Grandmaster", elo = 2800, cards = true, xp = 450,
        text = "Deep search and sharp cards. Take your time.",
    },
    {
        index = 14, name = "The Oracle", elo = 2800, cards = true, xp = 500,
        text = "She knows your hand before she draws. Hide your plans.",
    },
    {
        index = 15, name = "The Shadow", elo = 2800, cards = true, xp = 550,
        text = "The board turns dark. Trust your own ideas.",
    },
    {
        index = 16, name = "The Nightmare", elo = 2800, cards = true, xp = 700,
        text = "The last stage. Beat the nightmare and keep the crown.",
    },
    {
        index = 17, name = "The Card Sharp", elo = 2800, cards = true, xp = 620,
        text = "She counts every card you hold. Vary your draws.",
    },
    {
        index = 18, name = "The Archivist", elo = 2800, cards = true, xp = 660,
        text = "He knows your old games. Play a new plan.",
    },
    {
        index = 19, name = "The Red Queen", elo = 2800, cards = true, xp = 700,
        text = "Her queen leads every attack. Guard your king.",
    },
    {
        index = 20, name = "The Clockmaker", elo = 2800, cards = true, xp = 740,
        text = "Each draw comes at the worst time. Keep a free card.",
    },
    {
        index = 21, name = "The Blind Monk", elo = 2800, cards = true, xp = 780,
        text = "He hides his hand and reads yours. Keep your plans quiet.",
    },
    {
        index = 22, name = "The Iron Duke", elo = 2800, cards = true, xp = 820,
        text = "Hard defense and long games. Break his wall with cards.",
    },
    {
        index = 23, name = "The Storm", elo = 2800, cards = true, xp = 860,
        text = "Curses fall on every turn. Cleanse and move on.",
    },
    {
        index = 24, name = "The Last King", elo = 2800, cards = true, xp = 900,
        text = "The final test. Take the king and keep the crown.",
    },
}

function Campaign.stage(index)
    return Campaign.STAGES[index]
end

function Campaign.count()
    return #Campaign.STAGES
end

-- The most stages won in a row from the start.
function Campaign.best(p)
    return (p.flags and p.flags.campaignBest) or 0
end

-- The next stage that can be played.
function Campaign.unlocked(p)
    local best = Campaign.best(p)
    if best >= #Campaign.STAGES then return #Campaign.STAGES end
    return best + 1
end

function Campaign.status(p, index)
    local best = Campaign.best(p)
    if index <= best then return "won" end
    if index == best + 1 then return "open" end
    return "locked"
end

-- Mark a stage. Returns the XP reward the first time, else 0.
function Campaign.complete(p, index, won)
    if not won then return 0 end
    p.flags = p.flags or {}
    p.flags.campaignWins = p.flags.campaignWins or {}
    local firstTime = not p.flags.campaignWins[index]
    p.flags.campaignWins[index] = true
    local best = Campaign.best(p)
    if index == best + 1 then
        p.flags.campaignBest = index
    end
    if firstTime then
        local stage = Campaign.stage(index)
        return stage and stage.xp or 0
    end
    return 0
end

return Campaign
