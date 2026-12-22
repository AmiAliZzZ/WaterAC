-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | AGPL-3.0, see NOTICE
local S = WATERAC.Shield

RegisterNetEvent("WATERAC:syncProtection", function(key, value)
    WATERAC[key] = value
end)

RegisterNetEvent("WATERAC:protections", function(list)
    SendNUIMessage({ action = "protections", list = list })
end)

RegisterNUICallback("getProtections", function(_, cb)
    TriggerServerEvent("WATERAC:getProtections")
    cb("ok")
end)

RegisterNUICallback("setProtection", function(data, cb)
    TriggerServerEvent("WATERAC:setProtection", data.key, data.value)
    cb("ok")
end)

AddEventHandler("onClientResourceStop", function(resource)
    if resource ~= GetCurrentResourceName() then
        TriggerServerEvent("WATERAC:resourceStopped", resource)
    end
end)

CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(500) end
    TriggerServerEvent("WATERAC:requestSync")
    while true do
        TriggerServerEvent("WATERAC:heartbeat")
        Wait(S.HeartbeatSeconds * 1000)
    end
end)

CreateThread(function()
    while true do
        Wait(5000)
        local player, ped = PlayerId(), PlayerPedId()
        if WATERAC.AntiDamageModifier then
            local modifier = math.max(GetPlayerWeaponDamageModifier(player), GetPlayerMeleeWeaponDamageModifier(player))
            if modifier > S.MaxDamageModifier then
                WATERAC_ACTION(S.DamageModifierPunishment, "Anti Damage Modifier", "Modifier " .. modifier)
            end
        end
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
            if WATERAC.AntiVehicleGodmode and not GetEntityCanBeDamaged(vehicle) then
                WATERAC_ACTION(S.VehicleGodPunishment, "Anti Vehicle Godmode", "Vehicle cannot be damaged")
            end
            if WATERAC.AntiVehiclePower and GetVehicleCheatPowerIncrease(vehicle) > S.MaxVehiclePower then
                WATERAC_ACTION(S.VehiclePowerPunishment, "Anti Vehicle Power", "Power multiplier too high")
            end
        end
        if WATERAC.AntiSuperRun and vehicle == 0 and IsPedRunning(ped) and not IsPedFalling(ped)
            and not IsPedRagdoll(ped) and GetEntitySpeed(ped) > S.MaxRunSpeed then
            WATERAC_ACTION(S.SuperRunPunishment, "Anti Super Run", "Running too fast")
        end
        if WATERAC.AntiVehicleSpeed and vehicle ~= 0 and not IsPedInFlyingVehicle(ped)
            and GetEntitySpeed(vehicle) * 3.6 > S.MaxVehicleSpeedKmh then
            WATERAC_ACTION(S.VehicleSpeedPunishment, "Anti Vehicle Speed", "Vehicle too fast")
        end
        if WATERAC.AntiEntityProofs then
            local _, bullet, _, explosion = GetEntityProofs(ped)
            if (bullet == true or bullet == 1) and (explosion == true or explosion == 1) then
                WATERAC_ACTION(S.ProofsPunishment, "Anti Entity Proofs", "Bullet and explosion proof")
            end
        end
        if WATERAC.AntiSuperSwim and IsPedSwimming(ped) and GetEntitySpeed(ped) > S.MaxSwimSpeed then
            WATERAC_ACTION(S.SwimPunishment, "Anti Super Swim", "Swimming too fast")
        end
        if WATERAC.AntiInvisibleVehicle and vehicle ~= 0 and not IsEntityVisible(vehicle) then
            WATERAC_ACTION(S.InvisibleVehiclePunishment, "Anti Invisible Vehicle", "Vehicle is hidden")
        end
        if WATERAC.AntiDefenseModifier and GetPlayerWeaponDefenseModifier(player) < S.MinDefenseModifier then
            WATERAC_ACTION(S.DefensePunishment, "Anti Defense Modifier", "Defense modifier too low")
        end
        if WATERAC.AntiMenuTextures then
            for _, dictionary in ipairs(S.MenuTextures) do
                if HasStreamedTextureDictLoaded(dictionary) then
                    WATERAC_ACTION(S.MenuTexturePunishment, "Anti Menu Texture", "Menu texture " .. dictionary)
                end
            end
        end
    end
end)

RegisterNetEvent("WATERAC:version", function(info)
    SendNUIMessage({ action = "version", info = info })
end)

RegisterNUICallback("getVersion", function(_, cb)
    TriggerServerEvent("WATERAC:getVersion")
    cb("ok")
end)

CreateThread(function()
    while true do
        local sleep = 1000
        if WATERAC.AntiWeaponInSafeZone then
            local coords = GetEntityCoords(PlayerPedId())
            for _, zone in ipairs(S.SafeZones) do
                if #(coords - vector3(zone.x, zone.y, zone.z)) < zone.radius then
                    sleep = 0
                    DisablePlayerFiring(PlayerId(), true)
                    DisableControlAction(0, 140, true)
                end
            end
        end
        Wait(sleep)
    end
end)

RegisterNetEvent("WATERAC:accessData", function(data)
    SendNUIMessage({ action = "access", data = data })
end)

RegisterNUICallback("access", function(data, cb)
    TriggerServerEvent("WATERAC:access", data.type, data.value)
    cb("ok")
end)
