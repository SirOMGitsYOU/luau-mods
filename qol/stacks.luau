-- Fishing trash and manila clams stack as shells do; 5 or 10 are taken from a stack
local acnh = require("@acnh")
local ui = require("@acnh/ui")
local types = acnh.types
local tables = require("@acnh/tables")
local settings = require("./settings")

local CLAM = "ShellFish" -- the only one
local SETTINGS = { Trash = "stackTrash", ShellFish = "stackClams" } -- of the kinds
local on = {} -- by kind
local unstacked = {} -- the game's
local naming = game.scope() -- what its name is made for

game.onFrame(function()
    for kind, setting in SETTINGS do
        local kinds = settings[setting] ~= (on[kind] or false) and tables.ItemKind
        if kinds then
            on[kind] = settings[setting]
            local row = kinds:find("Label", kind)
            unstacked[kind] = unstacked[kind] or { MultiHoldMaxNum = row.MultiHoldMaxNum, CanPut = row.CanPut }
            local from = if on[kind] then kinds:find("Label", "ShellDrift") else unstacked[kind]
            row.MultiHoldMaxNum, row.CanPut = from.MultiHoldMaxNum, from.CanPut
        end
    end
end)

local takes = {} -- how many, by the command

local function addTakes(commands, count)
    local split, at = commands:find("Split")
    for _, amount in if split then { 10, 5 } else {} do
        if count > amount then
            local take = ui.command(split, `Grab {amount}`)
            takes[take] = amount
            table.insert(commands, at + 1, take)
        end
    end
end

ui.onCommands("PocketMenuSeq", function(menu, commands)
    local item = types.Pockets.item(menu.player, menu.latchedSlot)
    if not item or item:isEmpty() then
        return nil
    end
    if on[CLAM] and item:kind() == CLAM then
        commands:remove("Release", "ReleaseNpcGarden") -- it would let one go
    end
    if settings.takeSome then
        addTakes(commands, item:accessor():quantity())
    end
    return nil
end)

-- The game sets what it leaves, one less, and then what it takes, one
local taking = game.scope() -- { amount, left }
types.PocketMenuSeq.split:during(taking, function(pocket)
    local chosen = ui.chosenCommand(pocket.commandSelect)
    local amount = chosen and takes[chosen]
    return amount and { amount = amount, left = false }
end)
types.ItemAccessor.setQuantity:replace(function(original, accessor, quantity)
    local take = taking:get()
    if take then
        quantity = if take.left then take.amount else quantity - (take.amount - 1)
        take.left = true
    end
    return original(accessor, quantity)
end)

-- What stacks has a plural name, which these do not
types.ItemNameText.build:during(naming, function(_, accessor)
    return next(on) and on[accessor.item:kind()] and accessor
end)
types.ItemAccessor.isStackable:after(function(accessor)
    return if accessor == naming:get() then false else nil
end)
