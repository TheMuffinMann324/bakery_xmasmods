local T = Config.Text

local function closestVehicle()
    local me = GetEntityCoords(cache.ped)
    local best, bestDist
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if NetworkGetEntityIsNetworked(veh) then
            local lo, hi = GetModelDimensions(GetEntityModel(veh))
            -- distance to the bodywork, not to the middle of the car
            local p = Space.toLocal(veh, me)
            local q = vector3(math.max(lo.x, math.min(hi.x, p.x)), math.max(lo.y, math.min(hi.y, p.y)), math.max(lo.z, math.min(hi.z, p.z)))
            local d = #(p - q)
            if d < Config.Distance and (not bestDist or d < bestDist) then best, bestDist = veh, d end
        end
    end
    return best
end

local function open()
    if Editor.open or IsEntityDead(cache.ped) or IsPauseMenuActive() then return end
    if IsPedInAnyVehicle(cache.ped, true) then return Bridge.notify(T.getOut, 'error') end
    local veh = closestVehicle()
    if not veh then return Bridge.notify(T.noVehicle, 'error') end
    if Config.BlockedClasses[GetVehicleClass(veh)] then return Bridge.notify(T.blocked, 'error') end
    Editor.start(veh)
end

if Config.Command ~= '' then
    RegisterCommand(Config.Command, function() CreateThread(open) end, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Command, 'Decorate the closest vehicle for Christmas')
end

RegisterNetEvent('bakery_xmasmods:client:open', function()
    if source == 65535 then open() end
end)

exports('open', open)

if Config.Lights.command ~= '' then
    RegisterCommand(Config.Lights.command, function()
        if Editor.open or cache.seat ~= -1 or not cache.vehicle then return end
        if type(Entity(cache.vehicle).state.bxm) ~= 'table' then return end
        TriggerServerEvent('bakery_xmasmods:server:toggleLights')
    end, false)
    RegisterKeyMapping(Config.Lights.command, 'Toggle Christmas lights', 'keyboard', Config.Lights.key)
end
