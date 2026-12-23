-- Run every test file with one command, from the project root:
--   lua5.1 test/all.lua
-- Each test file ends with os.exit, so each one runs in its own process.

local lua = (arg and arg[-1]) or "lua5.1"
local files = {
    "test/run_chess.lua",
    "test/run_cards.lua",
    "test/run_cards_more.lua",
    "test/run_cards_pack3.lua",
    "test/run_growth.lua",
    "test/run_core.lua",
    "test/run_input.lua",
    "test/smoke_ui.lua",
}

local failed = 0
for _, file in ipairs(files) do
    io.write("== " .. file .. "\n")
    io.flush()
    local status = os.execute(lua .. ' "' .. file .. '"')
    if status ~= 0 and status ~= true then failed = failed + 1 end
end
if failed > 0 then
    io.write(failed .. " test file(s) failed\n")
    os.exit(1)
end
io.write("all test files passed\n")
