-- Purchases from the bank, as with a card
local acnh = require("@acnh")
local types = acnh.types
local settings = require("./settings")

local MARKETS = { IdrMarket01 = true, IdrMarket02 = true }
local SHOPS = { IdrMarket01 = true, IdrMarket02 = true, IdrTailor = true }

local paying = game.scope() -- what asks for the bells or takes them is a purchase

local function purchase(f, anywhere)
    f:during(paying, function()
        return settings.shoppingCard and (anywhere or SHOPS[acnh.stage()])
    end)
end

purchase(acnh.queries.ShopHasBellCount.ask)
purchase(acnh.actions.ShopBuyDone.run)
purchase(acnh.actions.AlpRemakePayment.run)
purchase(acnh.actions.BoaBuyDone.run)
purchase(acnh.actions.CmlBuyDone.run)
purchase(types.AlpRemakeSeq.enterAppear)
purchase(types.AlpRemakeSeq.updatePlay)
purchase(types.AlpRemakeSeq.exitFabricCommonList)
purchase(types.AlpRemakeSeq.exitMyDesignList)
purchase(types.ShopBuyTailorSeq.enterAppear)
purchase(types.ShopBuyTailorSeq.checkOut)
purchase(types.CatalogSeq.updateItemList, true)
purchase(types.CatalogSeq.order, true)

types.Wallet.total:replace(function(original, player)
    return original(player) + (if paying:get() then types.Savings.total(player) else 0)
end)

types.Wallet.pay:replace(function(original, player, bells)
    local saved = if paying:get() then math.min(bells, types.Savings.total(player)) else 0
    if saved > 0 then
        types.Savings.withdraw(player, saved)
    end
    if bells > saved then
        original(player, bells - saved)
    end
end)

-- Only purchases ask: bags of bells that stay free no slots
types.Wallet.slotsAfterPaying:replace(function(original, player, bells, tickets)
    local card = settings.shoppingCard and SHOPS[acnh.stage()]
    return original(player, if card then 0 else bells, tickets)
end)

-- What the pockets don't take goes to the bank
local selling = game.scope()
acnh.actions.ShopSellDone.run:during(selling, function()
    return settings.salesToSavings and MARKETS[acnh.stage()]
end)
types.Wallet.capacity:replace(function(original, ...)
    return if selling:get() then 0 else original(...)
end)
