-- Who flies which drone. The item stays in the pilot's inventory during the flight, locked in place, and is only taken when the drone is
-- destroyed, so nothing gets lost when somebody disconnects. The pilot's game makes and moves the drone; the server checks it.
D = {
    core = exports['rsg-core'],
    flights = {}, -- [src] = { name, def, serial, started, battery, ent, net }
}
local core, flights = D.core, D.flights
local lastFlight = {} -- [src] = os.time() of the last take-off
local inv = exports['rsg-inventory']

function D.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'info' }) end
local notify = D.notify
function D.log(on, event, data) if on then core:Log('drone', event, data) end end

local function pos(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end

function D.onDuty(src)
    return GetResourceState('rsg-police') == 'started' and exports['rsg-police']:IsOnDuty(src) == true
end

local function cuffed(src) return Player(src).state.rsg_cuffed == true end

-- Everybody's game plays the sound of the drones around it.
local function share()
    local list = {}
    for _, f in pairs(flights) do if f.net then list[#list + 1] = f.net end end
    GlobalState:set('rsg_drones', list, true)
end

---------------------------------------------------------------- battery
-- Percent now: what was left after the last flight plus what was charged since.
local function charge(meta)
    local left, at = tonumber(meta.battery), tonumber(meta.batteryAt)
    if not left or not at then return 100 end
    return math.max(0, math.min(100, math.floor(left + (os.time() - at) * 100 / Config.ChargeSeconds)))
end

-- The slot of the drone with this serial number: it may have been sorted into another one.
local function find(src, name, serial)
    for _, slot in ipairs(inv:GetSlotsWithItem(src, name) or {}) do
        local it = inv:GetSlot(src, slot)
        if it and it.metadata and it.metadata.serial == serial then return slot, it.metadata end
    end
end

---------------------------------------------------------------- flights
local ENDS = { back = 'info', battery = 'warn', signal = 'warn', down = 'warn', duty = 'warn', failed = 'error', shot = 'error', water = 'error' }

-- reason: a key of ENDS, or nil when the player is gone. 'shot' and 'water' cost the drone.
function D.finish(src, reason)
    local f = flights[src]
    if not f then return end
    flights[src] = nil
    if f.ent and DoesEntityExist(f.ent) then DeleteEntity(f.ent) end
    share()
    local lost = reason == 'shot' or reason == 'water'
    local ok, err = pcall(function()
        local slot, meta = find(src, f.name, f.serial)
        if not slot then return end
        if lost then
            inv:RemoveItem(src, f.name, 1, nil, slot)
        else
            local used = f.net and (os.time() - f.started) * 100 / f.def.battery or 0
            meta.battery, meta.batteryAt = math.max(0, math.floor(f.battery - used)), os.time()
            inv:SetMetadata(src, slot, meta)
        end
    end)
    if not ok then print(('^1[rsg-drone] %s^0'):format(err)) end
    if not reason then return end
    TriggerClientEvent('rsg-drone:client:stop', src)
    if reason ~= 'back' or f.net then notify(src, 'end_' .. reason, ENDS[reason]) end -- one that never took off was already explained
    if lost then
        D.log(Config.LogLost, 'lost', { src = src, title = 'Drone destroyed', level = 'warn', fields = { { name = 'Drone', value = f.name }, { name = 'Cause', value = reason } } })
    end
end
local finish = D.finish

local function launch(src, name, slot)
    local def = Config.Drones[name]
    if flights[src] then return notify(src, 'err_flying', 'warn') end
    if core:IsDead(src) ~= false or cuffed(src) then return end
    if def.police and not D.onDuty(src) then return notify(src, 'err_duty', 'error') end
    local _, ped = pos(src)
    if not ped or GetVehiclePedIsIn(ped, false) ~= 0 then return notify(src, 'err_vehicle', 'warn') end
    local now = os.time()
    if lastFlight[src] and now - lastFlight[src] < Config.LaunchCooldown then return notify(src, 'err_wait', 'warn') end
    local it = inv:GetSlot(src, slot)
    if not it or it.name ~= name then return end
    local meta = type(it.metadata) == 'table' and it.metadata or {}
    local battery = charge(meta)
    if battery < Config.MinBattery then return notify(src, 'err_battery', 'warn', battery) end
    if not meta.serial then
        meta.serial = ('DR%06d%04d'):format(now % 1000000, math.random(0, 9999))
        meta.battery, meta.batteryAt = 100, now
        if not inv:SetMetadata(src, slot, meta) then return end
    end
    lastFlight[src] = now
    flights[src] = { name = name, def = def, serial = meta.serial, started = now, battery = battery }
    inv:CloseInventory(src)
    TriggerClientEvent('rsg-drone:client:launch', src, name, battery)
end

-- The pilot's game made the drone.
Callback.register('ready', function(src, net)
    local f = flights[src]
    if not f or f.net or math.type(net) ~= 'integer' or net <= 0 then return false end
    local ent, tries = 0, 0
    while tries < 40 do -- a new entity needs a moment to reach the server
        ent = NetworkGetEntityFromNetworkId(net)
        if ent and ent ~= 0 and DoesEntityExist(ent) then break end
        Wait(50)
        tries = tries + 1
    end
    if flights[src] ~= f then return false end
    local good = false
    if ent and ent ~= 0 and DoesEntityExist(ent) and GetEntityType(ent) == 3 and NetworkGetEntityOwner(ent) == src then
        for _, m in ipairs(f.def.models) do
            if (GetEntityModel(ent) & 0xFFFFFFFF) == (joaat(m) & 0xFFFFFFFF) then good = true end
        end
        local p = pos(src)
        good = good and p ~= nil and #(GetEntityCoords(ent) - p) < 15.0
    end
    if not good then finish(src, 'failed') return false end
    f.ent, f.net, f.started = ent, net, os.time()
    share()
    D.log(Config.LogFlights, 'flight', { src = src, title = 'Drone in the air', level = 'info', fields = { { name = 'Drone', value = f.name } } })
    return true
end)

-- What the pilot's game may report. Anything else counts as flying back.
Callback.register('stop', function(src, reason)
    if not flights[src] then return false end
    if reason == 'shot' and not Config.CanBeShot or reason == 'water' and not Config.WaterBreaks then reason = 'back' end
    finish(src, type(reason) == 'string' and ENDS[reason] and reason or 'back')
    return true
end)

local function tick(src, f, now)
    if core:IsDead(src) ~= false or cuffed(src) then return finish(src, 'down') end
    if f.def.police and not D.onDuty(src) then return finish(src, 'duty') end
    if not f.net then
        if now - f.started > 20 then finish(src, 'failed') end
        return
    end
    local p, ped = pos(src)
    if not p or GetVehiclePedIsIn(ped, false) ~= 0 then return finish(src, 'back') end
    if not DoesEntityExist(f.ent) then return finish(src, 'signal') end
    if (now - f.started) * 100 / f.def.battery >= f.battery then return finish(src, 'battery') end
    if #(GetEntityCoords(f.ent) - p) > f.def.range + 100.0 then return finish(src, 'signal') end
end

CreateThread(function()
    share()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for src in pairs(flights) do list[#list + 1] = src end
        for _, src in ipairs(list) do
            if flights[src] then
                local ok, err = pcall(tick, src, flights[src], now)
                if not ok then print(('^1[rsg-drone] %s^0'):format(err)) end
            end
        end
    end
end)

-- Somebody else shot at a drone. The pilot's own game reports the other cases.
AddEventHandler('weaponDamageEvent', function(_, data)
    if not Config.CanBeShot or type(data) ~= 'table' or not next(flights) then return end
    local hit = {}
    for _, id in ipairs(type(data.hitGlobalIds) == 'table' and data.hitGlobalIds or {}) do hit[id] = true end
    if data.hitGlobalId then hit[data.hitGlobalId] = true end
    for src, f in pairs(flights) do
        if f.net and hit[f.net] then finish(src, 'shot') end
    end
end)

---------------------------------------------------------------- items
local ITEMS = {}
for name in pairs(Config.Drones) do ITEMS[name] = true end

local function flying(item)
    local serial = type(item) == 'table' and type(item.metadata) == 'table' and item.metadata.serial
    if not serial then return false end
    for _, f in pairs(flights) do if f.serial == serial then return true end end
    return false
end

local function setup()
    for _ = 1, 60 do
        if GetResourceState('rsg-inventory') == 'started' then
            local ok, items = pcall(function() return inv:Items() end)
            if ok and type(items) == 'table' and next(items) then
                for name, def in pairs(Config.Drones) do
                    if not items[name] then
                        local added, err = inv:AddItemDefinition(name, def.item)
                        if not added then print(('^1[rsg-drone] item %s was not added: %s^0'):format(name, tostring(err))) end
                    end
                    inv:CreateUsableItem(name, function(src, snap) launch(src, name, snap.slot) end)
                end
                -- A drone in the air cannot be given away, dropped or stored.
                inv:RegisterHook('swapItems', function(d) if d and flying(d.item) then return false end end, { itemFilter = ITEMS })
                -- The pilot has both hands on the tablet.
                inv:RegisterHook('usingItem', function(d) if d and flights[d.source] then return false end end)
                return
            end
        end
        Wait(1000)
    end
end
AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() or res == 'rsg-inventory' then CreateThread(setup) end
end)

---------------------------------------------------------------- events
local function gone(src)
    finish(src)
    lastFlight[src] = nil
    if D.scanGone then D.scanGone(src) end
end
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local list = {}
    for src in pairs(flights) do list[#list + 1] = src end
    for _, src in ipairs(list) do finish(src) end
end)

exports('IsFlying', function(src) return flights[tonumber(src)] ~= nil end)
