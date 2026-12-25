-- The scanner of the police drone. rsg-police knows who is wanted; here is only checked that the drone can really see the person.
local scannedAt = {}  -- [src] = GetGameTimer() of the last scan
local reported = {}   -- [person key] = os.time() of the last alert to the other officers

function D.scanGone(src) scannedAt[src] = nil end

local function alert(src, res, place)
    local now = os.time()
    for k, at in pairs(reported) do if now - at >= Config.Scan.alertSeconds then reported[k] = nil end end
    if reported[res.key] then return end
    reported[res.key] = now
    for _, id in ipairs(exports['rsg-police']:GetOfficers() or {}) do
        if id ~= src then
            D.notify(id, 'alert_wanted', 'warn', res.name)
            TriggerClientEvent('rsg-drone:client:wanted', id, place)
        end
    end
    D.log(Config.LogWanted, 'wanted', { src = src, title = 'Police drone found a wanted person', level = 'info', fields = {
        { name = 'Person', value = res.name }, { name = 'Reason', value = res.reason } } })
end

-- Returns { wanted, name, reason }. Somebody who is not wanted stays anonymous.
Callback.register('scan', function(src, net)
    local f, now = D.flights[src], GetGameTimer()
    if not f or not f.net or not f.def.police or not D.onDuty(src) then return false end
    if math.type(net) ~= 'integer' or net <= 0 or not DoesEntityExist(f.ent) then return false end
    if scannedAt[src] and now - scannedAt[src] < Config.Scan.seconds * 1000 - 500 then return false end
    scannedAt[src] = now
    local ped = NetworkGetEntityFromNetworkId(net)
    if not ped or ped == 0 or not DoesEntityExist(ped) or GetEntityType(ped) ~= 1 then return false end
    if GetEntityRoutingBucket(ped) ~= GetEntityRoutingBucket(f.ent) then return false end
    local place = GetEntityCoords(ped)
    if #(place - GetEntityCoords(f.ent)) > Config.Scan.range + 10.0 then return false end
    local ok, res = pcall(function() return exports['rsg-police']:CheckPerson(ped) end)
    if not ok or type(res) ~= 'table' then return { wanted = false } end
    alert(src, res, place)
    return { wanted = true, name = res.name, reason = res.reason }
end)
