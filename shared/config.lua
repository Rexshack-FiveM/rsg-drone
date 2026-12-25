Config = {}

-- The drones. The key is the item name. Both items are added when they are missing; the shops are in rsg-inventory (Config.Shops).
-- models: the first one that loads is used. Speeds are metres per second (10 is 36 km/h). range: metres from the pilot; keep it under 400,
-- because the server stops sharing things that are further away from their owner.
Config.Drones = {
    drone = {
        item = { label = 'Camera drone', weight = 900, stack = 1, close = true, description = 'Use it outside to fly it and look through its camera. The battery charges in your pocket.' },
        models = { 'ba_prop_battle_drone_quad' },
        speed = 12.0, boost = 20.0, climb = 6.0,
        range = 250.0, height = 100.0, -- height: metres above the ground
        battery = 300,                 -- seconds in the air with a full battery
        zoom = { 1, 2, 4 },
        night = true,                  -- night vision
    },
    police_drone = {
        item = { label = 'Police drone', weight = 1400, stack = 1, close = true, description = 'For officers on duty. Its camera scans people for wanted suspects.' },
        models = { 'm24_2_prop_m42_drone_01a', 'ba_prop_battle_drone_quad' },
        speed = 15.0, boost = 26.0, climb = 8.0,
        range = 350.0, height = 120.0,
        battery = 480,
        zoom = { 1, 2, 4, 8 },
        night = true,
        thermal = true,                -- heat vision
        police = true,                 -- only for officers on duty, and it can scan
    },
}

Config.ChargeSeconds = 600   -- from empty to full. It charges by itself while it is not flying
Config.MinBattery = 10       -- percent needed to take off
Config.LaunchCooldown = 5    -- seconds between two flights
Config.SignalSeconds = 5     -- out of range for this long: the drone flies back by itself
Config.CanBeShot = true      -- a shot destroys the drone, and the item is gone
Config.WaterBreaks = true    -- so does landing in water
Config.Fov = 75.0            -- camera angle without zoom
Config.Look = 6.0            -- how fast the camera turns
Config.SoundDistance = 60.0  -- metres at which others hear a drone

-- Controls: https://docs.fivem.net/docs/game-references/controls/ The names shown on the screen are the key_ texts in the locales.
Config.Controls = { up = 22, down = 36, boost = 21, exit = 194, scan = 24, vision = 47, zoomIn = 241, zoomOut = 242 }

-- The scanner of the police drone (needs rsg-police 1.2.0).
Config.Scan = {
    range = 80.0,        -- metres from the drone to the person
    seconds = 2.0,       -- how long to keep somebody in the middle of the screen
    alertSeconds = 60,   -- how long the place stays on the map of the other officers, and the wait before the same person is reported again
}

-- Discord log (rsg-core webhook channel "drone").
Config.LogFlights = false -- every take-off
Config.LogLost = true     -- a drone was shot down or fell into the water
Config.LogWanted = true   -- a scan found somebody who is wanted
