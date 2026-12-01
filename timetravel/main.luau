-- Time Travel: a window to move the island's time while you play. "Next day" goes to 5 AM: the game shows its new day once
-- you are free, as when you are awake at 4:59. Nothing is kept: a game that starts again is back at the console's time.
local acnh = require("@acnh")
local types = require("./types")

local HOUR = 3600
local DAY = 24 * HOUR
local NEW_DAY = 5 * HOUR

local main = types.Main(game.base)

local function travel(clock, time)
    local date, request = os.date("!*t", time), clock.request
    request.year, request.month, request.day = date.year, date.month, date.day
    request.hour, request.minute, request.second = date.hour, date.min, date.sec
    clock.requested = true
end

game.onFrame(function()
    local clock = main.clock
    local sessions = main.sessions
    local session = sessions and sessions.session
    if not clock or not session or not acnh.land() then
        return
    end

    overlay.window("Time Travel", function()
        local now = clock.now
        overlay.text(string.format("%04d-%02d-%02d %02d:%02d:%02d", now.year, now.month, now.day, now.hour, now.minute, now.second))
        if session.players > 1 then
            overlay.text("Not with other players")
            return
        elseif clock.locked or clock.lockedDemo then
            overlay.text("The game holds the time")
            return
        end

        for _, hours in { 1, 6 } do
            if overlay.button(`Add {hours} hour{if hours > 1 then "s" else ""}`) then
                travel(clock, clock.time + hours * HOUR)
            end
        end
        if overlay.button("Next day (5 AM)") then
            travel(clock, ((clock.time - NEW_DAY) // DAY + 1) * DAY + NEW_DAY)
        end
        if overlay.button("Real time") then
            travel(clock, clock.deviceTime + clock.zone)
        end
        local stopped = clock.speed == "stopped"
        if overlay.checkbox("Stop the time", stopped) ~= stopped then
            clock.speed = if stopped then "normal" else "stopped"
        end
    end)
end)
