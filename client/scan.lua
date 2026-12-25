-- The scanner of the police drone: hold the button with somebody in the middle of the screen. The server decides who is wanted.
local S = Config.Scan
local aim, since, asking, result, loop = nil, 0, false, nil, nil
local seen = {} -- [ped] = true (wanted) or false (checked), for this flight
local flight
local ray, inView -- the running search for somebody in the middle of the screen, and what the last one found
local FLAGS = 1 | 2 | 4 | 8 | 16 | 256 -- world, vehicles, people, objects and plants

local function quiet()
    if loop then
        StopSound(loop)
        ReleaseSoundId(loop)
        loop = nil
    end
end

local function reset()
    aim, since, ray, inView = nil, 0, nil, nil
    quiet()
end

local function forward(f)
    local p, y = math.rad(f.pitch), math.rad(f.yaw)
    return vector3(-math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p))
end

-- The person in the middle of the screen, or nil. The game may need a frame or two for each search.
local function person(f, from)
    if ray then
        local status, hit, _, _, ent = GetShapeTestResult(ray)
        if status == 1 then return inView end -- still searching
        ray, inView = nil, nil
        if status == 2 and (hit == 1 or hit == true) and ent and ent ~= 0 and IsEntityAPed(ent) and IsPedHuman(ent) then inView = ent end
    end
    local to = from + forward(f) * S.range
    ray = StartShapeTestSweptSphere(from.x, from.y, from.z, to.x, to.y, to.z, 0.35, FLAGS, f.ent, 7)
    return inView
end

local function ask(f, ped)
    asking = true
    CreateThread(function()
        local res = NetworkGetEntityIsNetworked(ped) and Callback.await('scan', NetworkGetNetworkIdFromEntity(ped)) or nil
        asking = false
        if D.flight ~= f then return end
        if not res then
            result = { state = 'error', till = GetGameTimer() + 2500 }
            return
        end
        seen[ped] = res.wanted == true
        result = { state = res.wanted and 'wanted' or 'clear', name = res.name, reason = res.reason, till = GetGameTimer() + (res.wanted and 8000 or 3000) }
        D.beep(res.wanted and 'Drone_Scan_Right_Ped' or 'Drone_Scan_Wrong_Ped', D.scanSounds)
    end)
end

-- Called every frame of a police flight. busy: a page is open.
function D.scanFrame(f, at, busy)
    if flight ~= f then
        flight, seen, result = f, {}, nil
        reset()
    end
    local now = GetGameTimer()
    if result and now > result.till then result = nil end

    -- Wanted people keep a mark above their head until the flight ends.
    for ped, wanted in pairs(seen) do
        if not DoesEntityExist(ped) then
            seen[ped] = nil
        elseif wanted then
            local p = GetEntityCoords(ped)
            DrawMarker(2, p.x, p.y, p.z + 1.5, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.5, 0.5, 0.5, 251, 146, 60, 220, true, true, 2, false, nil, nil, false)
        end
    end

    if busy or asking or not IsDisabledControlPressed(0, Config.Controls.scan) then return reset() end
    local ped = person(f, at)
    if ped ~= aim then
        if aim and since > 0 and not ped and now - (f.sawAt or 0) < 400 then return end -- lost for a moment, for example behind a lamp post
        quiet()
        aim, since = ped, now
    end
    if not ped then return end
    f.sawAt = now
    if seen[ped] ~= nil and result then -- the answer is still on the screen
        since = now
        return
    end
    if not loop then
        loop = GetSoundId()
        PlaySoundFrontend(loop, 'Drone_Scan_Loop', D.scanSounds, true)
    end
    if now - since >= S.seconds * 1000 then
        reset()
        ask(f, ped)
    end
end

-- For the screen.
function D.scanView()
    if result then return { state = result.state, name = result.name, reason = result.reason } end
    if asking then return { state = 'busy', progress = 100 } end
    if aim then return { state = 'busy', progress = math.min(100, math.floor((GetGameTimer() - since) / S.seconds / 10)) } end
end

AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then quiet() end end)
RegisterNetEvent('rsg-drone:client:stop', reset)
