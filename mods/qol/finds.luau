-- What is found often takes less time
local acnh = require("@acnh")
local tables = require("@acnh/tables")
local ui = require("@acnh/ui")
local types = acnh.types
local settings = require("./settings")

local CLAM, BAIT = "ShellFish", acnh.hash("FishBait") -- the kinds of only one each
local CREATURES = { Fish = true, Insect = true, DiveFish = true }

-- Nothing is kept from a dream, and full pockets ask
local function isKept(player, item)
    return types.Dream.isAwake() and not types.Pockets.isFullFor(player, item, 1)
end

-- A catch known already, with room for it
local function isKnown(player, item)
    local resident = CREATURES[item:kind()] and acnh.resident(player)
    return resident and resident.other:hasCataloged(item) and isKept(player, item)
end

-- The player only holds it up: what that starts with, and goes on with
local HELD_UP = {
    CommonRodGetDemo = { "CommonRodGetDemoKeep" },
    CommonRodGetDemoSideways = { "CommonRodGetDemoSidewaysKeep", large = true },
    PlayerNetGetDemo = { "PlayerNetGetDemo", "PlayerNetGetDemoKeep" }, -- from where the net's icon shows
}
local LAYER = 6 -- as the game plays those

local short = {} -- by player: { next: animation?, shown: when }
local entering, updating = game.scope(), game.scope()

for _, state in { "RodGetDemo", "NetGetDemo" } do
    types.PlayerActor["enter" .. state]:during(entering, function(player)
        short[player.index] = nil
        return settings.quickCatches and player:isLocal() and isKnown(player.index, player.caughtItem) and player
    end)
    types.PlayerActor["update" .. state]:during(updating, function(player)
        return player
    end)
end

types.HumanActorLook.playAnim:replace(function(original, look, name, ...)
    local player = entering:get()
    local held = player and player.look == look and HELD_UP[name:text()]
    if not held or player.inTournament or held.large and settings.largeFishDemo then
        return original(look, name, ...)
    end
    short[player.index] = { next = held[2] }
    return original(look, held[1], ...)
end)

-- What it holds it up with has no event for the message
types.PlayerActor.isCatchMessageReady:replace(function(original, player)
    local catch = updating:get() == player and short[player.index]
    if not catch or player.messageStarted or catch.next and not player.netIconShown then
        return original(player)
    end
    if catch.next then
        player.look:playAnim(catch.next, LAYER, 1, 0)
        catch.next = nil
    end
    if not catch.shown then
        catch.shown = os.clock()
        if settings.catchBubble then
            ui.bubble(player.index, player.caughtItem:name())
        end
    end
    player.messageStarted = os.clock() - catch.shown >= settings.holdUpSeconds
    return player.messageStarted
end)

for _, kind in { "fish", "insect", "dive" } do
    types.CatchMessage[kind]:replace(function(original, message)
        local player = message.event and message.event.player
        if player and (settings.quietCatches or kind ~= "dive" and short[player]) and isKnown(player, types.Pockets.caught(player)) then
            return false
        end
        return original(message)
    end)
end

local function knowsBait(other)
    local recipe = acnh.item(tables.ItemParam:find("ItemKind", BAIT).UniqueID):recipe()
    return recipe and other:hasLearned(recipe)
end

types.PlayerActor.showDug:replace(function(original, player, request)
    local isClam = settings.quickClams and player:isLocal() and request.item:kind() == CLAM
    local resident = isClam and acnh.resident(player.index)
    if not resident or not isKept(player.index, request.item) or not knowsBait(resident.other) then
        return original(player, request)
    end
    types.Achievements.add(player.index, "DigShell", 1) -- the message's event would
    player:pocketDug(request)
    return nil
end)
