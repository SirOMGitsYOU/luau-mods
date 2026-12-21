-- Fishing: a hooked fish is only caught once you keep it in the green bar long enough. Hold A to lift the bar.
local acnh = require("@acnh")
local screen = require("@acnh/screen")
local types = acnh.types

local settings = game.settings({
    { "difficulty", 1, min = 0.5, max = 2, step = 0.25, name = "Difficulty" },
})

local BAR, ZONE, FISH = 560, 160, 64 -- heights
local WATER, INSET = 100, 8 -- the water's width; the green bar keeps so far inside it
local LIFT, FALL, TOP, BOUNCE = 1300, 1000, 800, 0.4 -- of the green bar: a second, its top speed, what a fall keeps
local FILL, DRAIN = 0.35, 0.15 -- of the meter, a second
local SWIM = 100 -- the fish's top speed, a second, by its strength: never as fast as the green bar
local DART = 120 -- how far a move of the fish goes, by its strength
local REST, RESTLESS = 1, 1.5 -- seconds it keeps a spot: at least, and up to more
local NEVER = 1e9 -- reelFrames while it plays: captured goes on until the meter decides
local GRACE = 1 -- seconds at the start the fish keeps still and the meter waits

local fight -- the latest: { active, action, player, icon, strength, grace, zone, speed, fish, target, retarget, meter }
local hud

local function finish(caught)
    local action, player = fight.action, fight.player
    fight.active = false
    hud:close()
    if caught then
        action.reelFrames = 0 -- captured ends on its next frame and rodFight goes on to rodCatch, as the game's own
    else
        action:changeState("escape")
        if not player:requestAction("rodReturnFloat", types.PlayerRequest.temp()) then
            player:changeState("rodReturnFloat")
        end
    end
end

local function update(seconds)
    if not (fight and fight.active) then
        return
    end
    if fight.player:state() ~= "rodFight" or fight.action:state() ~= "captured" then
        fight.active = false -- something else took over: the game goes on as it would
        hud:close()
        return
    end
    local room = (BAR - ZONE) / 2 - INSET
    fight.speed = math.clamp(fight.speed + (if hud:held("a") then LIFT else -FALL) * seconds, -TOP, TOP)
    fight.zone += fight.speed * seconds
    if math.abs(fight.zone) > room then
        fight.speed = if fight.zone < 0 then -fight.speed * BOUNCE else 0
        fight.zone = math.clamp(fight.zone, -room, room)
    end

    if fight.grace > 0 then
        fight.grace -= seconds
        return
    end
    fight.retarget -= seconds
    if fight.retarget <= 0 then
        local reach, edge = DART * (1 + fight.strength), (BAR - FISH) / 2
        fight.target = math.clamp(fight.fish + (math.random() * 2 - 1) * reach, -edge, edge)
        fight.retarget = REST + math.random() * RESTLESS
    end
    local step = SWIM * (1 + fight.strength) * seconds
    fight.fish += math.clamp(fight.target - fight.fish, -step, step)

    local inside = math.abs(fight.fish - fight.zone) < ZONE / 2
    fight.meter = math.clamp(fight.meter + (if inside then FILL else -DRAIN * fight.strength) * seconds, 0, 1)
    if fight.meter >= 1 or fight.meter <= 0 then
        finish(fight.meter >= 1)
    end
end

local RED, YELLOW, GREEN = { 230, 70, 60 }, { 250, 200, 60 }, { 110, 200, 80 }

local function meterColor()
    local from, to, t = RED, YELLOW, fight.meter * 2
    if t > 1 then
        from, to, t = YELLOW, GREEN, t - 1
    end
    local function mix(i)
        return math.round(from[i] + (to[i] - from[i]) * t)
    end
    return { mix(1), mix(2), mix(3) }
end

hud = screen.new({
    hold = false, -- the player is in rodFight, which takes no other action: a menu's lock would not be given
    guides = false,
    sounds = false,
    onBack = function() end, -- only the bar ends it
    onUpdate = update,
    build = function(root)
        local box = root:panel({ x = 640, width = 200, height = BAR + 60, radius = 40, color = { 255, 250, 230 } })
        local water = box:panel({ x = -20, width = WATER, height = BAR, radius = WATER / 2, color = { 90, 150, 200 } })
        water:panel({
            width = WATER - INSET * 2, height = ZONE, radius = (WATER - INSET * 2) / 2, color = { 120, 210, 90 }, alpha = 0.85,
            y = function() return fight.zone end,
        })
        water:image({
            width = FISH, texture = function() return fight.icon end, visible = function() return fight.icon ~= nil end,
            y = function() return fight.fish end,
        })
        box:progress(function() return fight.meter end, {
            x = 60, width = 24, height = BAR, vertical = true, color = meterColor,
        })
    end,
})

types.FishActionFieldActor.enterCaptured:after(function(action)
    local player = acnh.player()
    local fish = action.fish
    if (fight and fight.active) or not player or not fish or player:state() ~= "rodFight" then
        return -- not the local player's: theirs is the game's
    end
    local item = acnh.item(fish.item)
    -- reelFrames is the game's own length of the fight, by the fish (hit's exec, 0x12b0df0)
    local strength = math.clamp(action.reelFrames / 60, 0.6, 1.6) * settings.difficulty
    print(`{item and item:name() or fish.item}: reelFrames {action.reelFrames}, strength {strength}`)
    fight = {
        active = true, action = action, player = player, icon = item and item:icon(), strength = strength, grace = GRACE,
        zone = 0, speed = 0, fish = 0, target = 0, retarget = 0, meter = 0.3,
    }
    action.reelFrames = NEVER
    hud:open()
end)

game.onUnload(function()
    if fight and fight.active then
        fight.action.reelFrames = 0 -- a fight the mod held ends as the game's
    end
end)
