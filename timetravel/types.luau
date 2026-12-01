-- The game's clock (3.0.3)
return require("@acnh").define({
    Main = { fields = { clock = "0x4ca6480 GameClock*", sessions = "0x527d558 SessionMgr*" } },
    GameClock = {
        fields = {
            deviceTime = "0x10 s64", -- seconds, UTC
            time = "0x18 s64", -- the island's
            zone = "0x38 s32", -- seconds from UTC
            now = "0x4060 CalendarTime",
            locked = "0x4084 bool", -- by an event
            lockedDemo = "0x4085 bool",
            request = "0x408a CalendarTime", -- what `requested` sets
            speed = "0x4094 ClockSpeed",
            requested = "0x4098 bool",
        },
    },
    ClockSpeed = { enum = "s32", values = { stopped = 0, normal = 1 } },
    CalendarTime = {
        size = 8,
        fields = {
            year = "0x0 u16", month = "0x2 u8", day = "0x3 u8", hour = "0x4 u8", minute = "0x5 u8", second = "0x6 u8",
        },
    },
    SessionMgr = { fields = { session = "0x0 Session*" } },
    Session = { fields = { players = "0x476 u8" } }, -- with more than one the game has no new day either
})
