-- Pushing the stick against a river, a cliff or a placed ladder crosses it, with the pole or ladder in the hands or pockets
local types = require("@acnh").types
local settings = require("./settings")

local Player = types.PlayerActor
local OWN = 1 -- the kind of parameters players have
local PUSHED = 0.5 -- of the stick's reach

local attempt = game.scope() -- what the game finds while it looks for a hop: { pushing, edge }
local trying = game.scope() -- the ladder: { refused }
local asking = game.scope() -- about a vault: { lands }
local borrowed = {} -- by player's index: { slot, back, pushing, crossed }: slots of the tool taken out and of what was held
local failed = {} -- by player's index: until the stick is let go

-- It only asks once the stick is pushed and the player does not get on
Player.touches:replace(function(original, player, request)
    local touching = original(player, request)
    local found = attempt:get()
    if found then
        found.pushing = true
        found.edge = found.edge or (touching and request.classes == "edge")
    end
    return touching
end)

-- A ladder where none can be put only says so
Player.showToolError:replace(function(original, player, message)
    local ladder = trying:get()
    if ladder then
        ladder.refused = true
    else
        original(player, message)
    end
end)

Player.prepareVault:replace(function(original, player, position, probe)
    local vault = asking:get()
    if not vault then
        return original(player, position, probe)
    end
    vault.lands = true
    return original(player, position, true)
end)

local function tryLadder(player, probe)
    local ladder = { refused = false }
    return trying:with(ladder, player.tryLadder, player, probe) and not ladder.refused
end

local function vaultLands(player)
    local vault = { lands = false }
    return asking:with(vault, player.tryVault, player, false) and vault.lands
end

-- The slot of the first item of the pockets that `wanted` is
local function findSlot(player, wanted)
    for slot = 0, types.Pockets.capacity(player.index) - 1 do
        local item = types.Pockets.item(player.index, slot)
        if item and not item:isEmpty() and wanted(item, slot) then
            return slot
        end
    end
    return nil
end

local function slotOf(player, kind)
    return findSlot(player, function(item)
        return item:accessor():toolKind() == kind
    end)
end

local function heldSlot(player)
    return findSlot(player, function(item, slot)
        return types.Pockets.isEquipped(player.index, item, slot)
    end)
end

-- Takes out the tool that crosses here
local function borrow(player, edge)
    if not settings.autoEquip or borrowed[player.index] or failed[player.index] or player.toolBlocked then
        return false
    end
    local tool = player:heldTool()
    local slot = settings.autoLadder and tool ~= "ladder" and slotOf(player, "ladder")
    if not slot or not tryLadder(player, true) then
        slot = settings.autoVault and tool ~= "pole" and edge and slotOf(player, "pole")
        if not slot or not vaultLands(player) then
            return false
        end
    end
    local back = heldSlot(player)
    if tool ~= 0 and not back then
        return false -- it was lent by an event
    end
    local took = player:hold(slot)
    if took then
        borrowed[player.index] = { slot = slot, back = back, pushing = true }
    end
    return took
end

local function cross(player, edge)
    if settings.autoLadder and player:tryPlacedLadder(false) then
        return true
    end
    local tool = player:heldTool()
    if player.toolBlocked and tool ~= "ladder" then
        return false
    elseif settings.autoLadder and tool == "ladder" then
        return tryLadder(player, false)
    end
    return settings.autoVault and tool == "pole" and edge and player:tryVault(false)
end

local function canCross(player, edge)
    local tool = player:heldTool()
    return settings.autoLadder or (settings.autoVault and edge and (tool == "pole" or settings.autoEquip))
end

Player.tryHop:replace(function(original, player, probe, pushing)
    if not pushing or not player:isLocal() or not (settings.autoVault or settings.autoLadder) then
        return original(player, probe, pushing)
    end
    local mine = { pushing = false, edge = false }
    local result = attempt:with(mine, original, player, probe, pushing)
    local tool = borrowed[player.index]
    if tool and not probe then
        tool.pushing = mine.pushing
    end
    if result ~= "none" or not mine.pushing or not canCross(player, mine.edge) then
        return result
    elseif string.find(tostring(player:state()), "^facePanel") then
        return result
    elseif player.hopFrames <= types.PlayerParameters.get(OWN).hopFrames:value()[0] then
        return "waiting" -- as before a hop
    elseif probe then
        return "ready"
    elseif cross(player, mine.edge) then
        if tool then
            tool.crossed = true
        end
        return "ready"
    end
    return if borrow(player, mine.edge) then "ready" else "none"
end)

-- Only asked while the player can act: not while the tool changes, nor across
Player.chooseAction:replace(function(original, player)
    local index, tool = player.index, player:isLocal() and borrowed[player.index]
    if vector.magnitude(player.stick) < PUSHED then
        failed[index] = nil
    end
    if tool and tool.crossed then
        borrowed[index] = nil
        if heldSlot(player) == tool.slot and player:hold(tool.back) then
            return true
        end
    end
    local result = original(player)
    tool = player:isLocal() and borrowed[index]
    if tool and not result and not tool.crossed and not tool.pushing then
        borrowed[index], failed[index] = nil, true
        return heldSlot(player) == tool.slot and player:hold(tool.back)
    end
    return result
end)
