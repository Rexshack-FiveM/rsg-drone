-- Shared state, the sound of drones nearby and the marks of wanted people. client/flight.lua flies, client/scan.lua scans.
D = { flight = nil } -- the own flight: { name, def, ent, net, ... }

function D.notify(key, kind) exports['rsg-core']:Notify({ description = L(key), type = kind or 'info', icon = 'info' }) end

function D.load(request, loaded, name, ms)
    request(name)
    local limit = GetGameTimer() + (ms or 5000)
    while not loaded(name) and GetGameTimer() < limit do Wait(0) end
    return loaded(name)
end

-- The key names follow the game's own drone script (fm_content_drone).
D.sounds = 'GTAO_Drone_Sounds'
D.scanSounds = 'DLC_24-2_Penthouse_Robbery_Sounds'
function D.beep(name, set)
    PlaySoundFrontend(-1, name, set or D.sounds, true)
end

---------------------------------------------------------------- the sound of every drone close by
local loops = {} -- [net id] = sound id

local function silence(net)
    local id = loops[net]
    loops[net] = nil
    if id then
        StopSound(id)
        ReleaseSoundId(id)
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local list, near = GlobalState.rsg_drones, {}
        if type(list) == 'table' then
            local eye = GetFinalRenderedCamCoord()
            for _, net in pairs(list) do
                if NetworkDoesNetworkIdExist(net) then
                    local ent = NetworkGetEntityFromNetworkId(net)
                    if ent ~= 0 and DoesEntityExist(ent) and #(GetEntityCoords(ent) - eye) <= Config.SoundDistance then
                        near[net] = true
                        if not loops[net] then
                            loops[net] = GetSoundId()
                            PlaySoundFromEntity(loops[net], 'Flight_Loop', ent, D.sounds, false, 0)
                        end
                    end
                end
            end
        end
        for net in pairs(loops) do if not near[net] then silence(net) end end
    end
end)

---------------------------------------------------------------- where another officer's drone saw somebody
local blips = {}
RegisterNetEvent('rsg-drone:client:wanted', function(place)
    if type(place) ~= 'vector3' then return end
    local b = AddBlipForCoord(place.x, place.y, place.z)
    SetBlipSprite(b, 161)
    SetBlipColour(b, 47)
    SetBlipScale(b, 1.0)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L('blip_wanted'))
    EndTextCommandSetBlipName(b)
    blips[b] = true
    SetTimeout(Config.Scan.alertSeconds * 1000, function()
        if blips[b] then blips[b] = nil RemoveBlip(b) end
    end)
end)

exports('IsFlying', function() return D.flight ~= nil end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for net in pairs(loops) do silence(net) end
    for b in pairs(blips) do RemoveBlip(b) end
    if D.cleanup then D.cleanup() end
end)
