-- Holding Y keeps picking up more of what the first one was
local acnh = require("@acnh")
local types = acnh.types
local tables = require("@acnh/tables")
local settings = require("./settings")

local Player = types.PlayerActor

local CATEGORIES = { "PltVgt", "PltWeedLight", "PltWeed" } -- crops, moss, weeds: how their labels start

local holds = acnh.store() -- by player: { first, category, repeating }
local picking = game.scope() -- the hold whose player looks for something now

local function categoryOf(item)
    local field = tables.FgMainParam:find("UniqueID", item:resolvedId())
    if not field then
        return if item:row() then "item" else nil
    end
    for _, category in CATEGORIES do
        if string.find(field.Label, category, 1, true) == 1 then
            return category
        end
    end
    return nil
end

types.PlayerInput.update:after(function(input)
    local player = input.player
    if not player or not player:isLocal() or player.index > 7 then
        return
    end
    if input.pressed.y and settings.holdToPickUp then
        holds[player] = { first = true }
    elseif not input.held.y then
        holds[player] = nil
    elseif holds[player] then
        holds[player].first = false
    end
end)

Player.chooseAction:replace(function(original, player)
    local hold, pressed = holds[player], player.pressedActions
    if not hold or not hold.category or hold.first or pressed.pickUp then
        return original(player)
    end
    pressed.pickUp, hold.repeating = true, true
    local did = original(player)
    pressed.pickUp, hold.repeating = false, false
    return did
end)

Player.tryPickUp:replace(function(original, player, probe, item, position, flags)
    local hold = holds[player]
    if probe ~= 0 or not hold or not (hold.first or hold.repeating) then
        return original(player, probe, item, position, flags)
    end
    if not hold.repeating then
        local did = picking:with(hold, original, player, probe, item, position, flags)
        hold.first = false
        return did
    end
    local seen = types.SaveItemName.temp()
    if picking:with(hold, original, player, 1, seen, vector.zero, 1) and categoryOf(seen) == hold.category then
        picking:with(hold, original, player, 0, nil, nil, 1)
    end
    return true -- what finds nothing more does not go on to furniture and errors
end)

-- What is really taken may be another than what was looked at
types.PickUpRequests.reserve:replace(function(original, requests, request, source, ...)
    local hold = picking:get()
    local category = if hold and source then categoryOf(source) else nil
    if hold and hold.repeating and category ~= hold.category then
        return false
    end
    local good = original(requests, request, source, ...)
    if hold and not hold.repeating and good then
        hold.category = category
    end
    return good
end)

Player.pickUpFurniture:replace(function(original, ...)
    local hold = picking:get()
    return not (hold and hold.repeating) and original(...)
end)
