-- Flying: the drone, its camera and the controls. The server is told when the flight starts and ends.
local C = Config.Controls
local TABLET = { dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', clip = 'base', model = 'prop_cs_tablet', bone = 60309,
    offset = vector3(0.03, 0.002, -0.02), rot = vector3(10.0, 160.0, 0.0) }

local function dir(yaw) local r = math.rad(yaw) return vector3(-math.sin(r), math.cos(r), 0.0) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

local function targeting(off)
    if GetResourceState('rsg-target') == 'started' then exports['rsg-target']:disableTargeting(off) end
end

-- Undoes everything a flight did, however it ended.
function D.cleanup()
    local f = D.flight
    if not f then return end
    D.flight = nil
    if f.cam then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(f.cam, false)
    end
    ClearFocus()
    SetNightvision(false)
    SetSeethrough(false)
    ClearTimecycleModifier()
    if f.alarm then StopSound(f.alarm) ReleaseSoundId(f.alarm) end
    if f.hum then StopSound(f.hum) ReleaseSoundId(f.hum) end
    if f.ent and DoesEntityExist(f.ent) then DeleteEntity(f.ent) end
    if f.tablet and DoesEntityExist(f.tablet) then DeleteEntity(f.tablet) end
    local ped = PlayerPedId()
    if f.frozen then FreezeEntityPosition(ped, false) end
    StopAnimTask(ped, TABLET.dict, TABLET.clip, 2.0)
    targeting(false)
    SendNUIMessage({ action = 'hide' })
end

RegisterNetEvent('rsg-drone:client:stop', function()
    if D.flight then D.beep('HUD_Disconnect') end
    D.cleanup()
end)

local function stop(reason)
    local f = D.flight
    if not f or f.ending then return end
    f.ending = true
    CreateThread(function()
        Callback.await('stop', reason)
        if D.flight == f then D.cleanup() end -- the server did not answer
    end)
end

---------------------------------------------------------------- start
local function model(def)
    for _, name in ipairs(def.models) do
        local hash = joaat(name)
        if IsModelInCdimage(hash) and D.load(RequestModel, HasModelLoaded, hash, 8000) then return hash end
    end
end

local function holdTablet(f, ped)
    if D.load(RequestAnimDict, HasAnimDictLoaded, TABLET.dict) then
        TaskPlayAnim(ped, TABLET.dict, TABLET.clip, 3.0, 3.0, -1, 49, 0.0, false, false, false)
        RemoveAnimDict(TABLET.dict)
    end
    local hash = joaat(TABLET.model)
    if D.flight ~= f or not D.load(RequestModel, HasModelLoaded, hash) or D.flight ~= f then return end
    local p, o, r = GetEntityCoords(ped), TABLET.offset, TABLET.rot
    f.tablet = CreateObject(hash, p.x, p.y, p.z, true, true, false)
    AttachEntityToEntity(f.tablet, ped, GetPedBoneIndex(ped, TABLET.bone), o.x, o.y, o.z, r.x, r.y, r.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
end

-- A free place in front of the player for the drone to start from.
local function startPlace(ped)
    local from = GetEntityCoords(ped)
    local to = GetOffsetFromEntityInWorldCoords(ped, 0.0, 1.5, 0.8)
    local up = to + vector3(0.0, 0.0, 4.0)
    for _, line in ipairs({ { from, to }, { to, up } }) do
        local a, b = line[1], line[2]
        local ray = StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 1 | 2 | 16, ped, 4)
        local _, hit = GetShapeTestResult(ray)
        if hit == 1 or hit == true then return end
    end
    return to
end

local function outside(ped)
    return GetInteriorFromEntity(ped) == 0 and not IsPedInAnyVehicle(ped, false) and not IsEntityInWater(ped) and not IsPedFalling(ped) and not IsPedRagdoll(ped)
end

local fly -- below

RegisterNetEvent('rsg-drone:client:launch', function(name, battery)
    local def = Config.Drones[name]
    if not def or D.flight then return end
    local f = { name = name, def = def, battery = battery }
    D.flight = f
    local function refuse(key)
        if D.flight ~= f then return end
        D.notify(key, 'warn')
        stop('back')
    end
    local ped = PlayerPedId()
    if not outside(ped) then return refuse('err_outside') end
    local hash = model(def)
    if D.flight ~= f then return end
    if not hash then return refuse('err_model') end
    local at = startPlace(ped)
    if not at then return refuse('err_space') end

    f.yaw, f.pitch = GetEntityHeading(ped), -10.0
    f.ent = CreateObjectNoOffset(hash, at.x, at.y, at.z, true, true, true)
    SetModelAsNoLongerNeeded(hash)
    if not f.ent or f.ent == 0 then f.ent = nil return refuse('err_model') end
    SetEntityAsMissionEntity(f.ent, true, true)
    SetEntityHasGravity(f.ent, false)
    SetEntityNoCollisionEntity(f.ent, ped, false)
    SetEntityLodDist(f.ent, 500)
    SetEntityHealth(f.ent, 1000)
    ActivatePhysics(f.ent)
    f.net = NetworkGetNetworkIdFromEntity(f.ent)
    SetNetworkIdExistsOnAllMachines(f.net, true)
    if not Callback.await('ready', f.net) or D.flight ~= f then
        if D.flight == f then stop('failed') end
        return
    end

    f.started, f.zoom, f.vision, f.vel = GetGameTimer(), 1, 0, vector3(0.0, 0.0, 0.0)
    f.pedHealth = GetEntityHealth(ped)
    FreezeEntityPosition(ped, true) -- the ground under the pilot can unload while the camera is far away
    f.frozen = true
    targeting(true)
    f.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', at.x, at.y, at.z, f.pitch, 0.0, f.yaw, Config.Fov, true, 2)
    SetCamNearClip(f.cam, 0.05)
    RenderScriptCams(true, false, 0, true, true)
    D.beep('HUD_Startup')
    f.hum = GetSoundId()
    PlaySoundFrontend(f.hum, 'HUD_Loop', D.sounds, true)
    SendNUIMessage({ action = 'show', labels = LocaleTable(), police = def.police == true, vision = def.night == true or def.thermal == true, zoom = #def.zoom > 1 })
    CreateThread(function() holdTablet(f, ped) end)
    fly(f)
end)

---------------------------------------------------------------- the flight
local function modes(def)
    local list = { 'normal' }
    if def.night then list[#list + 1] = 'night' end
    if def.thermal then list[#list + 1] = 'thermal' end
    return list
end

local function setVision(f)
    local mode = modes(f.def)[f.vision + 1]
    SetNightvision(mode == 'night')
    SetSeethrough(mode == 'thermal')
    f.mode = mode
end

local function pressed(control) return IsDisabledControlPressed(0, control) end
local function tapped(control) return IsDisabledControlJustPressed(0, control) end

-- Looking, zoom and the picture modes.
local function look(f)
    local def = f.def
    local slow = Config.Look / def.zoom[f.zoom]
    f.yaw = (f.yaw - GetDisabledControlNormal(0, 1) * slow) % 360.0
    f.pitch = clamp(f.pitch - GetDisabledControlNormal(0, 2) * slow, -89.0, 30.0)
    local zoom = clamp(f.zoom + (tapped(C.zoomIn) and 1 or 0) - (tapped(C.zoomOut) and 1 or 0), 1, #def.zoom)
    if zoom ~= f.zoom then
        f.zoom = zoom
        D.beep('HUD_Zoom_Change')
    end
    if tapped(C.vision) then
        f.vision = (f.vision + 1) % #modes(def)
        setVision(f)
    end
end

-- The speed the pilot asks for.
local function wish(f)
    local def = f.def
    local fast = pressed(C.boost) and def.boost or def.speed
    local move = dir(f.yaw) * -GetDisabledControlNormal(0, 31) + dir(f.yaw - 90.0) * GetDisabledControlNormal(0, 30)
    local len = #move
    if len > 1.0 then move = move / len end
    local up = (pressed(C.up) and 1.0 or 0.0) - (pressed(C.down) and 1.0 or 0.0)
    return vector3(move.x * fast, move.y * fast, up * def.climb)
end

local function broken(f)
    if not DoesEntityExist(f.ent) then return 'signal' end
    if Config.WaterBreaks and IsEntityInWater(f.ent) then return 'water' end
    if Config.CanBeShot and HasEntityBeenDamagedByWeapon(f.ent, 0, 2) then return 'shot' end -- 2: any weapon
end

local function alarm(f, on)
    if on and not f.alarm then
        f.alarm = GetSoundId()
        PlaySoundFrontend(f.alarm, 'Out_Of_Bounds_Alarm_Loop', D.sounds, true)
    elseif not on and f.alarm then
        StopSound(f.alarm)
        ReleaseSoundId(f.alarm)
        f.alarm = nil
    end
end

local function hud(f, d, high, signal)
    local def = f.def
    local used = (GetGameTimer() - f.started) / 10 / def.battery
    SendNUIMessage({ action = 'update', battery = math.max(0, math.floor(f.battery - used)), signal = signal, distance = math.floor(d), height = math.floor(high),
        speed = math.floor(#f.vel * 3.6 + 0.5), heading = math.floor((360.0 - f.yaw) % 360.0), zoom = def.zoom[f.zoom], mode = f.mode or 'normal',
        seconds = (GetGameTimer() - f.started) // 1000, lost = f.away and math.max(0, math.ceil(Config.SignalSeconds - (GetGameTimer() - f.away) / 1000)) or nil,
        hurt = f.hurtAt and GetGameTimer() - f.hurtAt < 4000 or false, scan = D.scanView and D.scanView() or nil })
end

fly = function(f)
    local nextHud, d, high, signal = 0, 0.0, 0.0, 100
    local def = f.def
    while D.flight == f do
        local ped, dt = PlayerPedId(), math.min(GetFrameTime(), 0.1)
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true) -- push to talk
        EnableControlAction(0, 199, true) -- pause menu
        EnableControlAction(0, 200, true)
        HideHudAndRadarThisFrame()

        if f.ending then
            if DoesEntityExist(f.ent) then SetEntityVelocity(f.ent, 0.0, 0.0, 0.0) end
        else
            local why = broken(f)
            if why then
                if why ~= 'signal' then D.beep('Destroyed') end
                stop(why)
            else
                local busy = IsNuiFocused() or IsPauseMenuActive() -- chat or another page is open: hover
                local target = vector3(0.0, 0.0, 0.0)
                if not busy then
                    look(f)
                    target = wish(f)
                    if tapped(C.exit) then stop('back') end
                end

                local at, home = GetEntityCoords(f.ent), GetEntityCoords(ped)
                d, high = #(at - home), GetEntityHeightAboveGround(f.ent)
                if high > def.height and target.z > 0.0 then target = vector3(target.x, target.y, 0.0) end
                -- Something stopped it: start again from the speed it really has, so it does not keep pushing.
                local real = GetEntityVelocity(f.ent)
                if #f.vel > 2.0 and #real < #f.vel * 0.4 then f.vel = real end
                f.vel = f.vel + (target - f.vel) * (1.0 - math.exp(-3.0 * dt))
                SetEntityVelocity(f.ent, f.vel.x, f.vel.y, f.vel.z)
                -- It leans into the way it flies. The nose of the model points backwards, as in the game's own scripts.
                local ahead, side = dir(f.yaw), dir(f.yaw - 90.0)
                local lean = 15.0 / def.boost
                SetEntityRotation(f.ent, (f.vel.x * ahead.x + f.vel.y * ahead.y) * lean, -(f.vel.x * side.x + f.vel.y * side.y) * lean, f.yaw + 180.0, 2, true)
                SetEntityLocallyInvisible(f.ent) -- the camera sits inside it

                SetCamCoord(f.cam, at.x, at.y, at.z - 0.05)
                SetCamRot(f.cam, f.pitch, 0.0, f.yaw, 2)
                f.fov = (f.fov or Config.Fov) + (Config.Fov / def.zoom[f.zoom] - (f.fov or Config.Fov)) * (1.0 - math.exp(-10.0 * dt))
                SetCamFov(f.cam, f.fov)
                SetFocusPosAndVel(at.x, at.y, at.z, 0.0, 0.0, 0.0)

                signal = math.floor(clamp((1.0 - d / def.range) * 125.0, 0.0, 100.0)) -- full bars for the first fifth of the way
                if d > def.range then
                    f.away = f.away or GetGameTimer()
                    if GetGameTimer() - f.away > Config.SignalSeconds * 1000 then stop('signal') end
                else
                    f.away = nil
                end
                alarm(f, signal < 15)

                local health = GetEntityHealth(ped)
                if health < f.pedHealth then f.hurtAt = GetGameTimer() end
                f.pedHealth = health
                if def.police and D.scanFrame then D.scanFrame(f, at, busy) end
            end
        end
        if GetGameTimer() >= nextHud and D.flight == f then
            nextHud = GetGameTimer() + 100
            hud(f, d, high, signal)
        end
        Wait(0)
    end
end
