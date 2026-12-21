-- What the pockets' commands do, with one button; A held selects more, or drags sooner
local acnh = require("@acnh")
local ui = require("@acnh/ui")
local types = acnh.types
local settings = require("./settings")

-- Nothing that plants, buries or lets a creature go
local USE = { "Wear", "HoldHand", "Exclude", "Eat", "EatOne", "Drink", "TakeMedicine", "PutFtr", "EquipFence", "LearnRecipe" }
local DROP = { "PutUnitIcon" }
local STORE = { "ToStorage" }
local OPEN = { "OpenPresent", "CheckTreasure", "OpenBottle" }

local function pick(names)
    return function(commands)
        return commands:find(table.unpack(names))
    end
end

local function away(pocket)
    return if types.House.isPlayersOwn(pocket.player) then STORE else DROP
end

local function hint(setting, text)
    return function(pocket)
        return if settings[setting] and pocket.mode == "use" then text(pocket) else nil
    end
end

ui.pages.PocketMenuPage.onBuilt(function(page)
    page:key("zr", hint("quickUse", function()
        return "Use"
    end), function(pocket)
        if settings.quickUse then
            ui.useItem(pocket, pocket.focusedSlot, pick(USE))
        end
    end)
    page:key("zl", hint("quickDrop", function(pocket)
        return acnh.message("CmnSubWin", if away(pocket) == STORE then "0121" else "0110")
    end), function(pocket)
        if settings.quickDrop then
            ui.useItem(pocket, pocket.focusedSlot, pick(away(pocket)))
        end
    end)
end)

ui.onCommands("PocketMenuSeq", function(_, commands)
    return if settings.quickOpen and #commands == 1 then (pick(OPEN)(commands)) else nil
end)

local DRAG_FRAMES = 16 -- the game's

types.AppUniteBtnCtrl.onKey:replace(function(original, button, kind, event)
    local hold = kind == "hold" and button.dragStarts and button.keyHold
    local frames = hold and hold.frames
    if not frames or frames >= DRAG_FRAMES or frames < settings.dragFrames then
        return original(button, kind, event)
    end
    hold.frames = DRAG_FRAMES
    original(button, kind, event)
    hold.frames = frames
    return nil
end)

local from -- the slot A was pressed on
local select -- whether those A passes over get selected

types.PocketMenuSeq.updatePlay:before(function(pocket)
    local pad = settings.holdSelect and (pocket.mode == "select" or pocket.mode == "store") and types.Pad.active()
    if not pad or not pad.held.a or pocket.selectionLimit >= 0 and pocket.selectionLimit < 2 or pocket:hasRequest() then
        from = nil
        return
    end
    local slot = pocket.focusedSlot
    if not from then
        from, select = slot, nil
    elseif slot ~= from and pocket.events == 0 and slot < #pocket.selectedSlots then
        if select == nil then
            select = if from < #pocket.selectedSlots then pocket.selectedSlots[from] else true
        end
        from = slot
        if pocket.selectedSlots[slot] ~= select and not pocket.blockedSlots[slot] then
            pocket.commandSlot, pocket.opensCommands = slot, true
        end
    end
end)
