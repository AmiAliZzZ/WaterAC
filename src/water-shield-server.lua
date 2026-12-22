-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | AGPL-3.0, see NOTICE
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

local function localProblem(src, name)
    local ids = table.concat(GetPlayerIdentifiers(src), " ")
    local license = ids:match("license:%w+") or name
    local byToken = WATERAC.Connection.TokenFallback and #WATERAC_TOKENS(src) > 0
    local problem
    if WATERAC.AntiFastReconnect and joins[license] and os.time() - joins[license] < S.ReconnectSeconds then
        problem = "Please wait a few seconds before reconnecting."
    elseif WATERAC.AntiLongName and #name > S.MaxNameLength then
        problem = "Your name is too long."
    elseif WATERAC.AntiNoSteam and not byToken and not ids:find("steam:") then
        problem = "Steam is required."
    elseif WATERAC.AntiNoDiscord and not byToken and not ids:find("discord:") then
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
    return problem
end

local function allowedToJoin(src)
    local ids, tokens = {}, WATERAC_TOKENS(src)
    for _, identifier in ipairs(GetPlayerIdentifiers(src)) do
        ids[#ids + 1] = identifier
        if identifier:sub(1, 8) == "discord:" then ids[#ids + 1] = identifier:sub(9) end
    end

    if #ids > 0 then
        local marks = ("?,"):rep(#ids):sub(1, -2)
        local row = MySQL.query.await(("SELECT id FROM waterac_access WHERE identifier IN (%s) LIMIT 1"):format(marks), ids)[1]
        if row then
            if #tokens > 0 then
                MySQL.query.await("UPDATE waterac_access SET tokens = ? WHERE id = ?", { json.encode(tokens), row.id })
            end
            return true
        end
    end

    for _, token in ipairs(tokens) do
        ids[#ids + 1] = "hwid:" .. token
        if MySQL.query.await("SELECT id FROM waterac_access WHERE tokens LIKE ? LIMIT 1", { '%"' .. token .. '"%' })[1] then
            return true
        end
    end

    if #ids == 0 then return false end
    local marks = ("?,"):rep(#ids):sub(1, -2)
    for _, name in ipairs({ "waterac_access", "waterac_whitelist", "waterac_admin" }) do
        if MySQL.query.await(("SELECT id FROM %s WHERE identifier IN (%s) LIMIT 1"):format(name, marks), ids)[1] then
            return true
        end
    end
    return false
end

local function usingVpn(src)
    local address = tostring(GetPlayerEndpoint(src) or "")
    if address == "" or address:find("^127%.") or address:find("^192%.168%.") or address:find("^10%.") then return false end
    local result, finished = promise.new(), false
    local function done(value)
        if finished then return end
        finished = true
        result:resolve(value)
    end
    PerformHttpRequest("http://ip-api.com/json/" .. address .. "?fields=status,proxy,hosting", function(status, data)
        local info = status == 200 and data and json.decode(data)
        done(info and (info.proxy == true or info.hosting == true) or false)
    end, "GET")
    SetTimeout(8000, function() done(false) end)
    return Citizen.Await(result)
end

local function rejection(src, name)
    local ok, ban = pcall(WATERAC_INBANLIST, src)
    if ok and ban and ban[1] then
        return ("[WaterAC] You are banned.\nReason: %s\nBan ID: #%s"):format(tostring(ban[1].REASON), tostring(ban[1].BANID))
    end
    local problem = localProblem(src, name)
    if problem then return "[WaterAC] " .. problem end
    if WATERAC.Connection.AntiBlackListName and type(Names) == "table" then
        for _, blocked in ipairs(Names) do
            if blocked ~= "" and name:lower():find(tostring(blocked):lower(), 1, true) then
                return "[WaterAC] Your name contains a blocked term."
            end
        end
    end
    if WATERAC.WhitelistMode then
        local checked, allowed = pcall(allowedToJoin, src)
        if not checked or not allowed then
            local message = WATERAC.Connection.WhitelistMessage
            local id = WATERAC_PRIMARY_ID(src)
            if WATERAC.Connection.ShowIdentifierOnReject and id then message = message .. "\nYour ID: " .. id end
            return message
        end
    end
    if WATERAC.Connection.AntiVPN and usingVpn(src) then
        return "[WaterAC] VPN and hosting connections are not allowed."
    end
end

AddEventHandler("playerConnecting", function(name, _, deferrals)
    local src = source
    local settings = WATERAC.Connection
    name = tostring(name or "Player")
    deferrals.defer()
    Wait(0)

    local finished, message = false, nil
    CreateThread(function()
        local ok, result = pcall(rejection, src, name)
        if ok then
            message = result
        else
            print("[WaterAC] Connection check failed: " .. tostring(result))
            if WATERAC.WhitelistMode then message = settings.WhitelistMessage end
        end
        finished = true
    end)

    local started, dots = GetGameTimer(), 0
    local duration = settings.UseDeferrals and (tonumber(settings.CheckingSeconds) or 0) * 1000 or 0
    local delay = math.max(100, tonumber(settings.DotDelayMs) or 500)
    while not finished or GetGameTimer() - started < duration do
        dots = dots % 3 + 1
        deferrals.update(settings.CheckingText .. ("."):rep(dots))
        Wait(delay)
    end

    Wait(0)
    if message then
        deferrals.done(message)
    else
        pcall(WATERAC_SENDLOG, src, WATERAC.Webhooks.Connect or "", "CONNECT")
        deferrals.done()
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

local function sendAccess(src)
    local rows = MySQL.query.await("SELECT id, identifier, player_name FROM waterac_access ORDER BY id DESC LIMIT 500")
    TriggerClientEvent("WATERAC:accessData", src, { enabled = WATERAC.WhitelistMode, rows = rows or {} })
end

local function addAccess(identifier, name, tokens)
    MySQL.query.await("INSERT INTO waterac_access (identifier, player_name, tokens) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE player_name = VALUES(player_name), tokens = COALESCE(VALUES(tokens), tokens)",
        { identifier, name, tokens and json.encode(tokens) or nil })
end

RegisterNetEvent("WATERAC:access", function(action, value)
    local src = source
    if not WATERAC_GETADMINS(src) then
        WATERAC_ACTION(src, WATERAC.AdminMenu.MenuPunishment, "Anti Change Protection", "Unauthorized whitelist request")
        return
    end
    if action == "mode" then
        WATERAC.WhitelistMode = value == true
        saved.WhitelistMode = WATERAC.WhitelistMode
        SaveResourceFile(GetCurrentResourceName(), STATE_FILE, json.encode(saved), -1)
    elseif action == "add" and type(value) == "string" then
        local identifier = value:gsub("%s", "")
        if #identifier <= 128 and identifier:match("^%w+:[%w:]+$") then addAccess(identifier, "Added manually") end
    elseif action == "addPlayer" then
        local target = tonumber(value)
        local identifier = target and GetPlayerName(target) and WATERAC_PRIMARY_ID(target)
        if identifier then addAccess(identifier, GetPlayerName(target):sub(1, 128), WATERAC_TOKENS(target)) end
    elseif action == "remove" and tonumber(value) then
        MySQL.query.await("DELETE FROM waterac_access WHERE id = ?", { tonumber(value) })
    end
    sendAccess(src)
end)
