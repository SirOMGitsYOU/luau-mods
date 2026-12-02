-- Save Editor: a NookPhone app that changes the save while you play: your money, pockets, storage, recipes, villagers'
-- friendship and the turnip prices. What it changes is there at once, and saved when the game saves.
local acnh = require("@acnh")
local phone = require("@acnh/phone")
local screen = require("@acnh/screen")
local tables = require("@acnh/tables")
local types = acnh.types

local PAPER, CARD, INK, SOFT = { 247, 241, 216 }, { 255, 252, 240 }, { 118, 105, 85 }, { 190, 180, 160 }
local COLOR = { 237, 154, 33 }
local NO_ITEM = 0xfffe
local SEARCH_PER_FRAME = 400 -- names asked a frame: all of them take a second

local function digits(n)
    local text = tostring(n)
    while true do
        local more, changes = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
        text = more
        if changes == 0 then
            return text
        end
    end
end

-- ---- items ---------------------------------------------------------------------------------------------------------

local names = {} -- by UniqueID

local function nameOf(id)
    local name = names[id]
    if not name then
        local item = acnh.item(id)
        name = item and item:name() or ""
        names[id] = name
    end
    return name
end

local function isThere(slot)
    return slot ~= nil and not slot:isEmpty()
end

local function put(slot, item)
    slot.UniqueID, slot.SystemParam, slot.AdditionalParam, slot.FreeParam =
        item.UniqueID, item.SystemParam, item.AdditionalParam, item.FreeParam
end

local function empty(slot)
    local none = types.SaveItemName.temp()
    none.UniqueID = NO_ITEM
    put(slot, none)
end

local function countOf(slot)
    local accessor = slot:accessor()
    return if accessor:isStackable() then accessor:quantity() else 1
end

local function setCount(slot, count)
    local accessor = slot:accessor()
    if accessor:isStackable() and accessor:setQuantity(math.clamp(count, 1, accessor:stackLimit())) then
        slot.FreeParam = accessor.item.FreeParam
    end
end

-- The items there are, to pick one of: those with a name, of all of ItemParam or of a search
local picker = { ids = {}, found = nil, search = nil, searched = 0, done = nil }

local function allIds()
    if #picker.ids == 0 then
        for i = 0, #tables.ItemParam - 1 do
            table.insert(picker.ids, tables.ItemParam[i].UniqueID)
        end
    end
    return picker.ids
end

local function shownIds()
    return picker.found or allIds()
end

local pick
pick = screen.new({
    color = COLOR,
    build = function(root)
        root:rect({ width = 1920, height = 1080, color = { 0, 0, 0 }, alpha = 0.5 })
        local panel = root:panel({ width = 1760, height = 1000, radius = 56, color = PAPER })
        local column = panel:column({ width = 1660, gap = 16 })
        column:text(function()
            if picker.search and picker.searched < #allIds() then
                return `Looking for "{picker.search}"... {picker.searched * 100 // #allIds()}%`
            end
            return if picker.search then `{#shownIds()} with "{picker.search}"` else "Pick an item"
        end, { size = 40, room = 64 })
        local list = column:list({
            width = 1660, height = 820, columns = 8, rowHeight = 190, gap = 14,
            count = function()
                return #shownIds()
            end,
            cell = function(cell, index)
                local function id()
                    return shownIds()[index()]
                end
                cell:panel({ width = 196, height = 190, radius = 28, color = CARD })
                cell:image({
                    y = 22, width = 110, height = 110,
                    texture = function()
                        local item = id() and acnh.item(id())
                        return item and item:icon()
                    end,
                })
                cell:text(function()
                    return id() and nameOf(id()) or ""
                end, { y = -60, width = 186, size = 22, color = INK, room = 48 })
            end,
            onPress = function(index)
                local id, done = shownIds()[index], picker.done
                picker.done = nil
                pick:close()
                if done and id then
                    done(id)
                end
            end,
        })
        pick:key("x", "Search", function()
            screen.prompt({ text = picker.search or "" }, function(typed)
                if typed == nil then
                    return
                end
                picker.search = if typed == "" then nil else string.lower(typed)
                picker.found, picker.searched = if picker.search then {} else nil, 0
                pick:focus(list, 1)
            end)
        end)
    end,
    onUpdate = function()
        if not picker.search then
            return
        end
        local ids = allIds()
        for _ = 1, SEARCH_PER_FRAME do
            if picker.searched >= #ids then
                return
            end
            picker.searched += 1
            local id = ids[picker.searched]
            if string.find(string.lower(nameOf(id)), picker.search, 1, true) then
                table.insert(picker.found, id)
            end
        end
    end,
})

local function pickItem(done)
    picker.done = done
    pick:open()
end

-- ---- the pages -----------------------------------------------------------------------------------------------------

local pages = {}

-- Asked once a frame: texts and pictures ask each frame
local frame = 0
game.onFrame(function()
    frame += 1
end)

local function perFrame(f)
    local at, value = -1, nil
    return function()
        if at ~= frame then
            at, value = frame, f()
        end
        return value
    end
end

local me = perFrame(acnh.me)

local function amount(body, text, get, add, letters)
    body:input(text, function()
        local player = me()
        return if player then digits(get(player)) else "-"
    end, function(typed)
        local wanted, player = tonumber((string.gsub(typed, "[^%d]", ""))), me()
        if wanted and player then
            add(player, wanted - get(player))
        end
    end, { letters = letters or 9 })
end

function pages.Player(body)
    body:text(function()
        local player = me()
        return if player then player.name else ""
    end, { size = 44, room = 24 })
    amount(body, "Bells in the pockets", function(p) return p:bells() end, function(p, by) p:addBells(by) end)
    amount(body, "Bells in the bank", function(p) return p:savings() end, function(p, by) p:addSavings(by) end)
    amount(body, "Nook Miles", function(p) return p:miles() end, function(p, by) p:addMiles(by) end, 7)
    amount(body, "Hotel tickets", function(p) return p:tickets() end, function(p, by) p:addTickets(by) end, 6)
    amount(body, "Poki", function() return acnh.poki() end, function(_, by) acnh.addPoki(by) end, 6)
end

-- A grid of slots: count() of them, slotAt(index) from 1
local function slotGrid(body, count, slotAt)
    local grid = body:list({
        width = 1600, height = 600, columns = 10, rowHeight = 140, gap = 14,
        count = count,
        cell = function(cell, index)
            cell:panel({ width = 146, height = 140, radius = 28, color = CARD })
            cell:image({
                width = 110, height = 110,
                texture = function()
                    local slot = slotAt(index())
                    return if isThere(slot) then slot:icon() else nil
                end,
            })
            cell:text(function()
                local slot = slotAt(index())
                local count = if isThere(slot) then countOf(slot) else 1
                return if count > 1 then tostring(count) else ""
            end, { x = 40, y = -44, size = 26, color = INK, room = 4 })
        end,
        onPress = function(index)
            local slot = slotAt(index)
            if not isThere(slot) then
                pickItem(function(id)
                    local item, now = acnh.item(id), slotAt(index)
                    if item and now then
                        put(now, item)
                    end
                end)
                return
            end
            screen.choose({ text = nameOf(slot.UniqueID), choices = { "Another item", "How many", "Take it away" } }, function(choice)
                slot = slotAt(index)
                if not slot then
                    return
                elseif choice == 1 then
                    pickItem(function(id)
                        local item, now = acnh.item(id), slotAt(index)
                        if item and now then
                            put(now, item)
                        end
                    end)
                elseif choice == 2 then
                    screen.prompt({ text = tostring(countOf(slot)), letters = 3 }, function(typed)
                        local count, now = typed and tonumber(typed), slotAt(index)
                        if count and isThere(now) then
                            setCount(now, count)
                        end
                    end)
                elseif choice == 3 then
                    empty(slot)
                end
            end)
        end,
    })
    body:text(function()
        local focused = grid.owner.focused
        local slot = focused and focused.of == grid and slotAt(focused.index)
        return if isThere(slot) then nameOf(slot.UniqueID) else ""
    end, { size = 36, color = INK, room = 48 })
end

function pages.Pockets(body)
    local pockets = perFrame(function()
        local player = me()
        return if player then player:pockets() else {}
    end)
    slotGrid(body, function()
        return #pockets()
    end, function(index)
        return pockets()[index]
    end)
end

function pages.Storage(body)
    local function holder()
        local player = me()
        return player and player.other.ItemChest.ItemHolder
    end
    slotGrid(body, function()
        local all = holder()
        return if all then all.CurrentUseSize else 0
    end, function(index)
        local all = holder()
        return if all and index <= all.CurrentUseSize then all.Item[index - 1] else nil
    end)
end

function pages.Recipes(body)
    local recipes = tables.RecipeCraftParam
    local function learned(index)
        local player = me()
        return player ~= nil and player.other:hasLearned(recipes[index - 1].UniqueID)
    end
    local function learn(index, on)
        local player = me()
        if player then
            player.other.CraftingRecipeCollect.RecipeCollectBit[recipes[index - 1].UniqueID] = on
        end
    end
    body:text(perFrame(function()
        local count = 0
        for i = 1, #recipes do
            if learned(i) then
                count += 1
            end
        end
        return `{count} of {#recipes} learned`
    end), { size = 36, color = INK, room = 32 })
    body:list({
        width = 1600, height = 560, columns = 2, rowHeight = 90, gap = 12, size = 30,
        count = #recipes,
        text = function(index)
            return nameOf(recipes[index - 1].Item)
        end,
        value = function(index)
            return if learned(index) then "Learned" else "-"
        end,
        onPress = function(index)
            learn(index, not learned(index))
        end,
    })
    body.owner:key("x", "Learn all", function()
        for i = 1, #recipes do
            learn(i, true)
        end
        screen.toast("All recipes learned")
    end)
end

function pages.Villagers(body)
    local villagers = acnh.villagers()
    if #villagers == 0 then
        body:text("Nobody lives here yet", { size = 36, color = INK })
        return
    end
    local list = body:scroll({ width = 1400, height = 640, gap = 14 })
    for _, villager in villagers do
        list:slider(villager.name or villager.id, function()
            local player = me()
            return if player then villager:friendship(player) else 0
        end, function(value)
            local player = me()
            if player then
                villager:addFriendship(player, value - villager:friendship(player))
            end
        end, { min = 0, max = 255 })
    end
end

local DAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
local SUNDAY = 2 -- ShopKabuka's first two are Sunday's, which has none

function pages.Island(body)
    local function turnips()
        local land = acnh.land()
        return land and land.Shop.ShopKabu
    end
    local function price(text, get, set)
        body:input(text, function()
            local kabu = turnips()
            return if kabu then `{get(kabu)} Bells` else "-"
        end, function(typed)
            local wanted, kabu = tonumber((string.gsub(typed, "[^%d]", ""))), turnips()
            if wanted and kabu then
                set(kabu, math.clamp(wanted, 1, 999))
            end
        end, { letters = 3 })
    end
    local grid = body:scroll({ width = 1400, height = 640, gap = 12 })
    body = grid
    price("Daisy Mae sells at", function(k) return k.KaburibaKabuka end, function(k, v) k.KaburibaKabuka = v end)
    for day, name in DAYS do
        for half, when in { "morning", "afternoon" } do
            local at = SUNDAY + (day - 1) * 2 + half - 1
            price(`{name} {when}`, function(k) return k.ShopKabuka[at] end, function(k, v) k.ShopKabuka[at] = v end)
        end
    end
end

-- ---- the app -------------------------------------------------------------------------------------------------------

local TABS = {
    { name = "Player", icon = "Layout_MenuIcon_MoneyBag069" },
    { name = "Pockets", icon = "Layout_MenuIcon_Bag" },
    { name = "Storage", icon = "Layout_MenuIcon_Cardboard" },
    { name = "Recipes", icon = "Layout_MenuIcon_DIYRecipeFtr" },
    { name = "Villagers", icon = "Layout_NpcIcon_Villager" },
    { name = "Island", icon = "Layout_MenuIcon_Kabu" },
}
local TABS_Y = 438 -- MenuRecipe's W_CategoryBase_00

local shown = "Player"
local body

local editor
editor = screen.new({
    color = COLOR,
    build = function(root)
        root:rect({ width = 1920, height = 1080, color = PAPER })
        local tabs = root:tabs(TABS, function()
            return shown
        end, function(name)
            shown = name
            editor:key("x", nil)
            body:clear()
            pages[name](body)
        end)
        tabs.props.y = TABS_Y
        local card = root:panel({ y = -70, width = 1760, height = 820, radius = 56, color = CARD })
        body = card:column({ width = 1660, gap = 16 })
        pages[shown](body)
    end,
})

phone.app({
    name = "Save Editor",
    icon = "Layout_SaveEditor",
    open = function(page)
        editor:open(page)
    end,
})
