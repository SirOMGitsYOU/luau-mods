-- All-time Shops: Nook's Cranny and the Able Sisters never close, at any hour.
--
-- The game keeps each facility's hours in one table of 16 entries, 3 bytes each: { always open, opens, closes }
-- (main+0x407fb5a, read inlined by the doors' IsDuringBusinessHours at main+0xfafca8 and some 15 other places: the
-- lights, the music, the shopkeepers). An entry whose first byte has bit 0 set skips the hours: the shop is open.
-- Nook's Cranny is entry 0 (8 to 22), the Able Sisters entry 5 (9 to 21); the rest are already always open.
-- The table is in main's read-only data, which mem.write refuses: the game's own memcpy (its PLT stub) writes it.
local TABLE = game.base + 0x407fb5a
local MEMCPY = game.base + 0x3f04470
local SHOPS = { 0, 5 } -- Nook's Cranny, the Able Sisters

assert(game.version == "3.0.3", "the shops' hours are only known for 3.0.3")

local function setFlag(shop, value)
    local from = mem.alloc(1)
    mem.write("u8", from, value)
    game.call(MEMCPY, "p(ppl)", TABLE + 3 * shop, from, 1)
    assert(mem.read("u8", TABLE + 3 * shop) == value, "the shops' hours did not change")
end

local was = {}
for _, shop in SHOPS do
    was[shop] = mem.read("u8", TABLE + 3 * shop)
    setFlag(shop, 1)
end

game.onUnload(function()
    for shop, flag in was do
        setFlag(shop, flag)
    end
end)
