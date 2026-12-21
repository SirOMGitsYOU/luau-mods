-- A star after the name of what the player has not had, learned or donated
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

local CREATURES = { Fish = true, Insect = true, DiveFish = true }
local GENUINE, FORGED = { Picture = true, Sculpture = true }, { PictureFake = true, SculptureFake = true }
local REWARDS = { CliffMaker = true, GroundMaker = true, RiverMaker = true, LicenseItem = true, MilePlaneTicket = true, Money = true } -- never kept
local CARD = "DIYRecipe"

local looking = game.scope() -- what something is named for: { player, variants }, whether another variant is marked

local function star(item, other, variants)
    local kind = item:kind()
    if not kind or REWARDS[kind] then
        return nil
    elseif CREATURES[kind] or settings.artStars and GENUINE[kind] then
        local land = acnh.land()
        return if land and not land.Museum:isDonated(item) then "★" else nil
    elseif settings.artStars and FORGED[kind] then
        return "☆"
    end
    local recipe = if kind == CARD or settings.craftableStars then item:recipe() else nil
    if recipe then
        return if not other:hasLearned(recipe) then "★" else nil
    elseif kind == CARD or not item:inCatalog() then
        return nil
    elseif not other:hasCataloged(item) then
        return "★"
    end
    return if not variants or other:hasCataloged(item, true) then nil else "☆"
end

-- Marks the names that a method makes for the player f(...) returns
local function naming(method, withVariants, f)
    method:during(looking, function(...)
        local player = f(...)
        return player and { player = player, variants = withVariants }
    end)
end

naming(types.ItemBalloon.show, true, function(_, _, player)
    return settings.catalogStars and player and player.index
end)

-- Shops, the pockets, storage...: what the cursor is on
naming(types.NameWindow.show, true, function()
    local player = settings.menuStars and acnh.player()
    return player and player.index
end)

-- A catalog's rows are of the first variant
for _, bind in {
    types.CatalogSeq.bindRows,
    types.HotelCatalogSeq.bindRow,
    types.NatteeCatalogSeq.bindRow,
    types.ShopSonkatsuSeq.bindRow, -- Nook Miles
} do
    naming(bind, false, function(catalog)
        return settings.menuStars and catalog.player
    end)
end

for _, set in { types.TalkItemName.setOwn, types.TalkItemName.setResult, types.TalkItemName.setScript } do
    naming(set, true, function(words)
        local event = words.event
        return settings.talkStars and event and event.player
    end)
end

-- The name of a variant's colour is the first text its own catalog asks for
local color = game.scope() -- { player, item, done }

local function namingColor(catalog, shown)
    return settings.menuStars and not shown:isEmpty() and { player = catalog.player, item = shown, done = false }
end
types.CatalogSeq.showColor:during(color, namingColor)
types.NatteeCatalogSeq.showColor:during(color, function(catalog, item)
    local colors = catalog.page.colors
    local content, index = colors and colors.content, catalog.shownColor
    return namingColor(catalog, if content and index < content.count then content.items[index] else item)
end)

types.UIMgr.findMessage:after(function(text)
    local of = color:get()
    if not of or of.done then
        return
    end
    of.done = true
    local resident = acnh.resident(of.player)
    if resident and star(of.item, resident.other, true) == "☆" then
        text:append(" ☆")
    end
end)

types.ItemNameText.make:after(function(name, item)
    local of = looking:get()
    local resident = of and acnh.resident(of.player)
    local mark = resident and star(item, resident.other, of.variants)
    if mark then
        name.singular:append(" " .. mark)
        name.plural:append(" " .. mark)
    end
end)
