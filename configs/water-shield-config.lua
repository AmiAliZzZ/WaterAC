-- WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
WATERAC.AntiSpamVehicleShield = true
WATERAC.AntiSpamPedShield = true
WATERAC.AntiSpamObjectShield = true
WATERAC.AntiBlacklistEntityShield = true
WATERAC.AntiTriggerFlood = true
WATERAC.AntiExecutor = true
WATERAC.AntiParticleSpam = true
WATERAC.AntiProjectileSpam = true
WATERAC.AntiFireSpam = true
WATERAC.AntiDamageValue = true
WATERAC.AntiHeartbeatStop = true
WATERAC.AntiDamageModifier = true
WATERAC.AntiVehicleGodmode = false
WATERAC.AntiVehiclePower = true
WATERAC.AntiMenuTextures = true
WATERAC.AntiFastReconnect = true
WATERAC.AntiLongName = true
WATERAC.AntiNoSteam = false
WATERAC.AntiNoDiscord = false

WATERAC.AntiResourceStop = true
WATERAC.AntiModifiedExplosion = true
WATERAC.AntiChatLink = true
WATERAC.AntiLongMessage = true
WATERAC.AntiSuperRun = true
WATERAC.AntiVehicleSpeed = false

WATERAC.AntiRepeatMessage = true
WATERAC.AntiCapsSpam = true
WATERAC.AntiDuplicateLicense = true
WATERAC.AntiNameInjection = true
WATERAC.AntiRemoteExplosion = true
WATERAC.AntiParticleScale = true
WATERAC.AntiHighPing = false
WATERAC.AntiEntityProofs = true
WATERAC.AntiSuperSwim = true
WATERAC.AntiInvisibleVehicle = false
WATERAC.AntiDefenseModifier = true
WATERAC.AntiWeaponInSafeZone = false

WATERAC.Shield = {
    MaxRepeats = 3,
    RepeatWindow = 15,
    MinCapsLength = 12,
    MaxExplosionDistance = 600.0,
    RemoteExplosionPunishment = "WARN",
    MaxParticleScale = 5.0,
    ParticlePunishment = "KICK",
    MaxPing = 500,
    PingStrikes = 6,
    ProofsPunishment = "WARN",
    MaxSwimSpeed = 10.0,
    SwimPunishment = "WARN",
    InvisibleVehiclePunishment = "WARN",
    MinDefenseModifier = 0.5,
    DefensePunishment = "WARN",
    SafeZones = {
        { x = 298.0, y = -584.0, z = 43.0, radius = 60.0 },
    },
    MenuTexturePunishment = "WARN",
    ResourceStopPunishment = "WARN",
    ExplosionPunishment = "KICK",
    MaxExplosionScale = 1.0,
    ChatPunishment = "WARN",
    MaxMessageLength = 200,
    LinkPatterns = { "discord%.gg/", "https?://", "www%." },
    MaxRunSpeed = 12.0,
    SuperRunPunishment = "WARN",
    MaxVehicleSpeedKmh = 450.0,
    VehicleSpeedPunishment = "WARN",
    Vehicle = { Max = 5, Window = 10, Punishment = "KICK" },
    Ped = { Max = 6, Window = 10, Punishment = "KICK" },
    Object = { Max = 20, Window = 10, Punishment = "KICK" },
    Particle = { Max = 25, Window = 10, Punishment = "KICK" },
    Projectile = { Max = 20, Window = 10, Punishment = "KICK" },
    Fire = { Max = 15, Window = 10, Punishment = "KICK" },

    DefaultTrigger = { Max = 20, Window = 10, Punishment = "KICK" },
    Triggers = {
        ["esx_billing:sendBill"] = { Max = 4 },
        ["esx:giveInventoryItem"] = { Max = 8 },
    },

    HoneypotEvents = {
        "waterac:giveMoney",
        "anticheat:disable",
        "admin:giveAllMoney",
    },
    ExecutorPunishment = "BAN",

    MaxDamage = 500,
    DamagePunishment = "BAN",

    HeartbeatSeconds = 15,
    HeartbeatMisses = 6,
    HeartbeatPunishment = "KICK",

    MaxDamageModifier = 1.5,
    DamageModifierPunishment = "BAN",
    VehicleGodPunishment = "WARN",
    MaxVehiclePower = 60.0,
    VehiclePowerPunishment = "KICK",

    MenuTextures = { "HydroMenu", "rampage_tr_main", "MenyooExtras" },

    ReconnectSeconds = 10,
    MaxNameLength = 32,
}
