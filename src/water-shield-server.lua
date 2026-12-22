-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
local S = WATERAC.Shield
local counters, beats, joins = {}, {}, {}
local STATE_FILE = "shield-state.json"

local saved = json.decode(LoadResourceFile(GetCurrentResourceName(), STATE_FILE) or "") or {}
for key, value in pairs(saved) do
    if type(WATERAC[key]) == "boolean" then WATERAC[key] = value == true end
end

local function protections()
    local list = {}
    for key, value in pairs(WATERAC) do
        if type(value) == "boolean" and key:sub(1, 4) == "Anti" then list[key] = value end
    end
    return list
end

local function over(src, bucket, rule)
    local key, now = src .. ":" .. bucket, os.time()
    local state = counters[key]
    if not state or now - state.at >= (rule.Window or 10) then
        state = { at = now, n = 0 }
        counters[key] = state
    end
    state.n = state.n + 1
    return state.n > (rule.Max or 10), state.n == (rule.Max or 10) + 1
end

local function guard(src, bucket, rule, reason)
    src = tonumber(src)
    if not src or src <= 0 or WATERAC_IS_TRUSTED(src) then return end
    local blocked, first = over(src, bucket, rule)
    if not blocked then return end
    CancelEvent()
    if first then
        WATERAC_ACTION(src, rule.Punishment or S.DefaultTrigger.Punishment, reason, bucket .. " limit exceeded")
    end
end

local kinds = {
    [1] = { "Ped", "AntiSpamPedShield", Peds, "AntiBlackListPed" },
    [2] = { "Vehicle", "AntiSpamVehicleShield", Vehicle, "AntiBlackListVehicle" },
    [3] = { "Object", "AntiSpamObjectShield", Objects, "AntiBlackListObject" },
}

AddEventHandler("entityCreating", function(entity)
    local kind = kinds[GetEntityType(entity)]
    if not kind then return end
    local population = GetEntityPopulationType(entity)
    if population ~= 0 and population ~= 7 then return end
    local owner = tonumber(NetworkGetFirstEntityOwner(entity))
    if not owner or owner <= 0 or WATERAC_IS_TRUSTED(owner) then return end

    if WATERAC.AntiBlacklistEntityShield and WATERAC[kind[4]] and type(kind[3]) == "table" then
        local model = GetEntityModel(entity)
        for _, name in ipairs(kind[3]) do
            if model == GetHashKey(name) then
                CancelEvent()
                WATERAC_ACTION(owner, WATERAC.EntityPunishment, "Anti Spawn " .. kind[1], "Blacklisted model " .. tostring(name))
                return
            end
        end
    end

    if WATERAC[kind[2]] then guard(owner, kind[1], S[kind[1]], "Anti Spam " .. kind[1]) end
end)

local function gameEvent(name, toggle, bucket)
    AddEventHandler(name, function(sender)
        if WATERAC[toggle] then guard(sender, bucket, S[bucket], "Anti Spam " .. bucket) end
    end)
end
gameEvent("ptFxEvent", "AntiParticleSpam", "Particle")
gameEvent("startProjectileEvent", "AntiProjectileSpam", "Projectile")
gameEvent("fireEvent", "AntiFireSpam", "Fire")

AddEventHandler("weaponDamageEvent", function(sender, data)
    local src = tonumber(sender)
    if not WATERAC.AntiDamageValue or not src or WATERAC_IS_TRUSTED(src) then return end
    if data.overrideDefaultDamage and (tonumber(data.weaponDamage) or 0) > S.MaxDamage then
        CancelEvent()
        WATERAC_ACTION(src, S.DamagePunishment, "Anti Damage Value", "Damage " .. tostring(data.weaponDamage))
    end
end)

for name, rule in pairs(S.Triggers) do
    setmetatable(rule, { __index = S.DefaultTrigger })
    RegisterNetEvent(name, function()
        if WATERAC.AntiTriggerFlood then guard(source, name, rule, "Anti Spam Trigger") end
    end)
end

for _, name in ipairs(S.HoneypotEvents) do
    RegisterNetEvent(name, function()
        local src = tonumber(source)
        if not WATERAC.AntiExecutor or not src or WATERAC_IS_TRUSTED(src) then return end
        CancelEvent()
        WATERAC_ACTION(src, S.ExecutorPunishment, "Anti Executor", "Honeypot event " .. name)
    end)
end

RegisterNetEvent("WATERAC:heartbeat", function()
    beats[tonumber(source)] = os.time()
end)

CreateThread(function()
    while true do
        Wait(S.HeartbeatSeconds * 1000)
        if WATERAC.AntiHeartbeatStop then
            for src, at in pairs(beats) do
                if os.time() - at > S.HeartbeatSeconds * S.HeartbeatMisses then
                    beats[src] = nil
                    WATERAC_ACTION(src, S.HeartbeatPunishment, "Anti Resource Stop", "Client heartbeat lost")
                end
            end
        end
    end
end)

AddEventHandler("playerConnecting", function(name, _, deferrals)
    local src = source
    local ids = table.concat(GetPlayerIdentifiers(src), " ")
    local license = ids:match("license:%w+") or name
    local problem
    if WATERAC.AntiFastReconnect and joins[license] and os.time() - joins[license] < S.ReconnectSeconds then
        problem = "Please wait a few seconds before reconnecting."
    elseif WATERAC.AntiLongName and #name > S.MaxNameLength then
        problem = "Your name is too long."
    elseif WATERAC.AntiNoSteam and not ids:find("steam:") then
        problem = "Steam is required."
    elseif WATERAC.AntiNoDiscord and not ids:find("discord:") then
        problem = "Discord is required."
    end
    if not problem and WATERAC.AntiNameInjection and (name:find("[<>]") or name:find("~%a~") or name:find("%^%d")) then
        problem = "Your name contains blocked characters."
    end
    if not problem and WATERAC.AntiDuplicateLicense and license ~= name then
        for _, other in ipairs(GetPlayers()) do
            if table.concat(GetPlayerIdentifiers(other), " "):find(license, 1, true) then
                problem = "This license is already connected."
            end
        end
    end
    joins[license] = os.time()
    if problem then
        deferrals.defer()
        Wait(0)
        deferrals.done("[WaterAC] " .. problem)
        CancelEvent()
    end
end)

AddEventHandler("playerDropped", function()
    local src = tonumber(source)
    beats[src] = nil
    local prefix = src .. ":"
    for key in pairs(counters) do
        if key:sub(1, #prefix) == prefix then counters[key] = nil end
    end
end)

RegisterNetEvent("WATERAC:getProtections", function()
    local src = source
    if WATERAC_GETADMINS(src) then TriggerClientEvent("WATERAC:protections", src, protections()) end
end)

RegisterNetEvent("WATERAC:setProtection", function(key, value)
    local src = source
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Change Protection", "Unauthorized protection change")
        return
    end
    if type(key) ~= "string" or key:sub(1, 4) ~= "Anti" or type(WATERAC[key]) ~= "boolean" then return end
    WATERAC[key] = value == true
    saved[key] = WATERAC[key]
    SaveResourceFile(GetCurrentResourceName(), STATE_FILE, json.encode(saved), -1)
    TriggerClientEvent("WATERAC:syncProtection", -1, key, WATERAC[key])
    TriggerClientEvent("WATERAC:protections", src, protections())
end)

RegisterNetEvent("WATERAC:requestSync", function()
    for key, value in pairs(saved) do
        TriggerClientEvent("WATERAC:syncProtection", source, key, value)
    end
end)

local restarted = {}
AddEventHandler("onResourceStart", function(resource)
    restarted[resource] = os.time()
end)

RegisterNetEvent("WATERAC:resourceStopped", function(resource)
    local src = tonumber(source)
    if not WATERAC.AntiResourceStop or not src or type(resource) ~= "string" then return end
    local asked = os.time()
    SetTimeout(5000, function()
        if GetResourceState(resource) ~= "started" or (restarted[resource] or 0) >= asked - 10 then return end
        if GetPlayerName(src) and not WATERAC_IS_TRUSTED(src) then
            WATERAC_ACTION(src, S.ResourceStopPunishment, "Anti Resource Stop", "Client stopped " .. resource:sub(1, 64))
        end
    end)
end)

AddEventHandler("explosionEvent", function(sender, data)
    local src = tonumber(sender)
    if not WATERAC.AntiModifiedExplosion or not src or WATERAC_IS_TRUSTED(src) then return end
    if data.isInvisible or (tonumber(data.damageScale) or 0) > S.MaxExplosionScale then
        CancelEvent()
        WATERAC_ACTION(src, S.ExplosionPunishment, "Anti Modified Explosion", "Hidden or boosted explosion")
    end
end)

AddEventHandler("chatMessage", function(sender, _, message)
    local src = tonumber(sender)
    if not src or src <= 0 or WATERAC_IS_TRUSTED(src) then return end
    local text = tostring(message or ""):lower()
    local reason
    if WATERAC.AntiLongMessage and #text > S.MaxMessageLength then reason = "Anti Long Message" end
    if WATERAC.AntiChatLink then
        for _, pattern in ipairs(S.LinkPatterns) do
            if text:find(pattern) then reason = "Anti Chat Link" end
        end
    end
    if reason then
        CancelEvent()
        WATERAC_ACTION(src, S.ChatPunishment, reason, "Blocked chat message")
    end
end)

local repeats, pings = {}, {}

AddEventHandler("chatMessage", function(sender, _, message)
    local src = tonumber(sender)
    if not src or src <= 0 or WATERAC_IS_TRUSTED(src) then return end
    local text = tostring(message or "")
    if WATERAC.AntiCapsSpam and #text >= S.MinCapsLength and text:find("%u") and not text:find("%l") then
        CancelEvent()
    end
    if not WATERAC.AntiRepeatMessage then return end
    local state, now = repeats[src], os.time()
    if not state or state.text ~= text or now - state.at > S.RepeatWindow then
        repeats[src] = { text = text, at = now, n = 1 }
        return
    end
    state.n = state.n + 1
    if state.n > S.MaxRepeats then CancelEvent() end
end)

AddEventHandler("explosionEvent", function(sender, data)
    local src = tonumber(sender)
    if not WATERAC.AntiRemoteExplosion or not src or WATERAC_IS_TRUSTED(src) or not data.posX then return end
    local distance = #(GetEntityCoords(GetPlayerPed(src)) - vector3(data.posX, data.posY, data.posZ))
    if distance > S.MaxExplosionDistance then
        CancelEvent()
        WATERAC_ACTION(src, S.RemoteExplosionPunishment, "Anti Remote Explosion", "Distance " .. math.floor(distance))
    end
end)

AddEventHandler("ptFxEvent", function(sender, data)
    local src = tonumber(sender)
    if not WATERAC.AntiParticleScale or not src or WATERAC_IS_TRUSTED(src) then return end
    if (tonumber(data.scale) or 0) > S.MaxParticleScale then
        CancelEvent()
        WATERAC_ACTION(src, S.ParticlePunishment, "Anti Particle Scale", "Scale " .. tostring(data.scale))
    end
end)

CreateThread(function()
    while true do
        Wait(10000)
        if WATERAC.AntiHighPing then
            for _, player in ipairs(GetPlayers()) do
                local src = tonumber(player)
                pings[src] = GetPlayerPing(src) > S.MaxPing and (pings[src] or 0) + 1 or 0
                if pings[src] >= S.PingStrikes and not WATERAC_IS_TRUSTED(src) then
                    pings[src] = 0
                    DropPlayer(src, "[WaterAC] Your ping is too high.")
                end
            end
        end
    end
end)

AddEventHandler("playerDropped", function()
    local src = tonumber(source)
    repeats[src], pings[src] = nil, nil
end)

local latest

function WATERAC_FETCH_VERSION(cb)
    PerformHttpRequest(WATERAC.VersionURL .. "?t=" .. os.time(), function(status, body)
        local version = status == 200 and body and body:match("^%s*v?(%d[%d%.]*)%s*$")
        if version then latest = version end
        if cb then cb(latest) end
    end, "GET")
end

CreateThread(function()
    while true do
        Wait(600000)
        WATERAC_FETCH_VERSION()
    end
end)

RegisterNetEvent("WATERAC:getVersion", function()
    local src = source
    if not WATERAC_GETADMINS(src) then return end
    WATERAC_FETCH_VERSION(function(version)
        TriggerClientEvent("WATERAC:version", src, { latest = version, installed = WATERAC.Version, repo = WATERAC.Repository })
    end)
end)
