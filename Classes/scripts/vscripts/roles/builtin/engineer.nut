local E_COLOR_TURRET_DEFAULT = PackColor(255, 255, 255);
local E_COLOR_TURRET_RELOAD  = PackColor(255, 170, 44);
local E_COLOR_TURRET_NAMMOS  = PackColor(255, 0, 0);

RegisterConfig("engineer.max_attackers",       3);
RegisterConfig("engineer.aggro_radius",        600.0);
RegisterBind("engineer.bind_place",            IN_DUCK | IN_USE);
RegisterBind("engineer.bind_swap",             IN_USE);
RegisterBind("engineer.bind_info",             IN_DUCK | IN_RELOAD);
RegisterConfig("engineer.max_turrets",         2);
RegisterConfig("engineer.turret_hp",           140);
RegisterConfig("engineer.zombie_dmg",          14);
RegisterConfig("engineer.interact_dist",       150.0);
RegisterConfig("engineer.place_dist",          300.0);
RegisterConfig("engineer.empty_despawn_time",  60.0);
RegisterConfig("engineer.keep_player_dist",    800.0);
RegisterConfig("engineer.max_shots_per_tick",  1);

function Engineer_GetDescription()
{
    return format(
        "%s Deploy/pickup turret (%d HP, max %d, uses primary weapon). %s Swap turret weapon. %s Check turret HP & ammo.",
        GetBindsText(GetCfg("engineer.bind_place")),
        GetCfg("engineer.turret_hp"),
        GetCfg("engineer.max_turrets"),
        GetBindsText(GetCfg("engineer.bind_swap")),
        GetBindsText(GetCfg("engineer.bind_info"))
    );
}

::EngineerTurrets <- [];
const TRENOGA_MODEL = "models/props_fairgrounds/mic_stand.mdl";
PrecacheModel(TRENOGA_MODEL);

function CreateTurretLaser(turret)
{
    DestroyTurretLaser(turret);

    if (!("upgradeBit" in turret.ammoData) || !(turret.ammoData.upgradeBit & UPG_LASER))
        return;

    local gun = turret.gun;
    local dir = gun.GetForwardVector();
    local att = gun.LookupAttachment("muzzle_flash");
    local muzzlePos = (att > 0)
        ? gun.GetAttachmentOrigin(att) - dir * 2.0
        : gun.GetOrigin() + dir * 22.0 + Vector(0, 0, 3);

    local tr = TraceLineFast(muzzlePos, muzzlePos + dir * 2000, gun, MASK_SOLID_ONLY);

    turret.laserObj = SpawnBeam(muzzlePos, tr.pos, {
        prefix = "turret_",
        color  = "255 0 0",
        alpha  = "180",
        width  = "0.1"
    });
}

function DestroyTurretLaser(turret)
{
    if ("laserObj" in turret)
        DestroyBeam(turret.laserObj);

    turret.laserObj <- null;
}

function DestroyTurret(turret, idx = -1)
{
    if (turret == null) return;

    DestroyTurretLaser(turret);

    if (turret.gun != null && turret.gun.IsValid())
    {
        ReleaseEntityGlow(turret.gun, "engineer");
        turret.gun.Kill();
    }

    if (turret.trenoga != null && turret.trenoga.IsValid())
    {
        ReleaseEntityGlow(turret.trenoga, "engineer");
        SpawnParticle("sparks_generic_random", turret.trenoga.GetOrigin() + Vector(0, 0, 40), QAngle(0, 0, 0), 0.6);
        turret.trenoga.Kill();
    }

    if (idx != -1 && idx < ::EngineerTurrets.len())
        ::EngineerTurrets.remove(idx);
}

function GetAimedTurretIndex(player)
{
    local dist = GetCfg("engineer.interact_dist");
    for (local i = ::EngineerTurrets.len() - 1; i >= 0; i--)
    {
        local turret = ::EngineerTurrets[i];

        if (turret.trenoga == null || !turret.trenoga.IsValid())
        {
            DestroyTurret(turret, i);
            continue;
        }

        local center = turret.trenoga.GetOrigin() + Vector(0, 0, 32);
        if (IsAimingAtPoint(player, center, dist, 28.0))
            return i;
    }
    return -1;
}

function TurretGlow(turret, color)
{
    RequestEntityGlow(turret.trenoga, "engineer", 1, 0, color);
    RequestEntityGlow(turret.gun, "engineer", 1, 0, color);
}

function PrintTurretAmmo(player, turret)
{
    if (!player || !player.IsValid()) return;

    local ammo = turret.ammoData;
    local isReloading = ("bReload" in ammo) && ammo.bReload;
    local status = isReloading ? "\x04[Reloading]" : (ammo.clip == 0 && ammo.reserve <= 0 ? "\x04[Empty]" : "");

    local upgradeStr = "";
    if ("upgradedAmmo" in ammo && ammo.upgradedAmmo > 0)
        upgradeStr = " \x05(Upgraded: " + ammo.upgradedAmmo + ")";

    local msg = format("\x04[Turret]\x01 HP: \x05%d/%d\x01 | Ammo: \x05%d/%d\x01 | Reserve: \x05%d/%d\x01%s %s",
        turret.health,
        GetCfg("engineer.turret_hp"),
        ammo.clip,
        ammo.maxClip,
        ammo.reserve,
        ammo.reservemax,
        upgradeStr,
        status
    );

    ClientPrint(player, 3, msg);
}

local TurretFirePoolState  = {};
local TurretAggroPoolState = {};

function Engineer_OnRoundStart(stub)
{
    for (local i = ::EngineerTurrets.len() - 1; i >= 0; i--)
        DestroyTurret(::EngineerTurrets[i], i);

    ::EngineerTurrets.clear();
    TurretFirePoolState.clear();
    TurretAggroPoolState.clear();
}

function ProcessSingleTurretAggro(turret, idx)
{
    if (turret == null || turret.trenoga == null || !turret.trenoga.IsValid())
    {
        DestroyTurret(turret);
        return null;
    }

    local maxAttackers = GetCfg("engineer.max_attackers");
    if (maxAttackers <= 0)
        return false;

    local aliveAttackers = 0;
    local toRemove = [];
    foreach (zIdx, z in turret.attackers)
    {
        if (IsInfectedTarget(z))
            aliveAttackers++;
        else
            toRemove.append(zIdx);
    }
    foreach (zIdx in toRemove)
        delete turret.attackers[zIdx];

    if (aliveAttackers >= maxAttackers)
        return false;

    local origin = turret.trenoga.GetOrigin();
    local zombie = null;
    while ((zombie = Entities.FindByClassnameWithin(zombie, "infected", origin, GetCfg("engineer.aggro_radius"))) != null)
    {
        if (!IsInfectedTarget(zombie)) continue;

        local zIdx = zombie.GetEntityIndex();
        if (zIdx in turret.attackers)
            continue;

        turret.attackers[zIdx] <- zombie;
        CommandABot({ cmd = 0, bot = zombie, target = turret.trenoga });

        aliveAttackers++;
        if (aliveAttackers >= maxAttackers)
            break;
    }

    return true;
}

function UpdateTurretZombieAggro(stub = null)
{
    ProcessPoolRoundRobin(::EngineerTurrets, TurretAggroPoolState, 1, ProcessSingleTurretAggro);
}

function Engineer_OnButtonPressed(params)
{
    local player = params.player;
    if (!IsPlayerSafe(player)) return;

    local cuse    = IsBindPressed(params.cur, params.pressed, GetCfg("engineer.bind_place"));
    local use     = IsBindPressed(params.cur, params.pressed, GetCfg("engineer.bind_swap"));
    local creload = IsBindPressed(params.cur, params.pressed, GetCfg("engineer.bind_info"));

    if (cuse)
    {
        local aimedIdx = GetAimedTurretIndex(player);

        if (aimedIdx != -1)
        {
            local turret = ::EngineerTurrets[aimedIdx];
            local slot0 = GetInventoryItemInSlot(player, 0);
            if (slot0 != null) player.DropItem(slot0.GetClassname());

            GiveWeaponWithAmmo(player, turret.ammoData);
            DestroyTurret(turret, aimedIdx);
        }
        else
        {
            local maxTurrets = GetCfg("engineer.max_turrets");
            if (maxTurrets == 0)
            {
                NotifyDeny(player, "Engineer", "Turret limit is set to 0.");
                return;
            }

            local weapon = GetInventoryItemInSlot(player, 0);
            if (weapon != null)
            {
                local cls = weapon.GetClassname();
                if (!(cls in ::WeaponModels)) return null;

                local hit = TraceLineAtAim(player, MASK_PHYSICS, GetCfg("engineer.place_dist"));
                if (!hit.hit) return null;

                local weaponmodel = ::WeaponModels[cls];
                local ammoData = GetWeaponAmmoData(player, weapon);

                if (ammoData.ammoType >= 0)
                    NetProps.SetPropIntArray(player, "m_iAmmo", 0, ammoData.ammoType);

                weapon.Kill();

                local yaw = player.EyeAngles().y;
                local spawnAng = "0 " + yaw + " 0";

                local mic = SpawnEntityFromTable("prop_dynamic", {
                    origin = hit.pos,
                    angles = spawnAng,
                    model  = TRENOGA_MODEL,
                    solid  = 6
                });
                NetProps.SetPropInt(mic, "m_CollisionGroup", 2);

                local gun = SpawnEntityFromTable("prop_dynamic_override", {
                    origin = hit.pos + Vector(0, 0, 54),
                    angles = spawnAng,
                    model  = weaponmodel,
                    solid  = 0
                });

                ammoData.bReload <- false;
                ammoData.nextFireTime <- 0.0;

                local newTurret = {
                    trenoga    = mic,
                    gun        = gun,
                    laserObj   = null,
                    wepClass   = cls,
                    ammoData   = ammoData,
                    owner      = player,
                    health     = GetCfg("engineer.turret_hp"),
                    attackers  = {},
                    emptySince = null
                };

                if (maxTurrets != -1)
                {
                    while (true)
                    {
                        local oldestIdx = -1;
                        local ownedCount = 0;
                        for (local i = 0; i < ::EngineerTurrets.len(); i++)
                        {
                            if (::EngineerTurrets[i].owner == player)
                            {
                                if (oldestIdx == -1) oldestIdx = i;
                                ownedCount++;
                            }
                        }
                        if (ownedCount < maxTurrets || oldestIdx == -1)
                            break;

                        local oldTurret = ::EngineerTurrets[oldestIdx];
                        if (GetInventoryItemInSlot(player, 0) == null && oldTurret.ammoData != null && (oldTurret.ammoData.clip + oldTurret.ammoData.reserve) > 0)
                        {
                            GiveWeaponWithAmmo(player, oldTurret.ammoData);
                            ClassSay(player, "Engineer", "Oldest turret replaced (weapon returned).");
                        }
                        else
                        {
                            ClassSay(player, "Engineer", "Oldest turret dismantled (limit reached).");
                        }

                        DestroyTurret(oldTurret, oldestIdx);
                    }
                }

                TurretGlow(newTurret, E_COLOR_TURRET_DEFAULT);
                CreateTurretLaser(newTurret);
                ::EngineerTurrets.append(newTurret);
            }
        }
    }
    else if (use)
    {
        local aimedIdx = GetAimedTurretIndex(player);

        if (aimedIdx != -1)
        {
            local turret = ::EngineerTurrets[aimedIdx];
            local weapon = GetInventoryItemInSlot(player, 0);

            if (weapon != null)
            {
                local cls = weapon.GetClassname();
                if (!(cls in ::WeaponModels)) return null;

                local weaponmodel = ::WeaponModels[cls];
                local data = GetWeaponAmmoData(player, weapon);

                if (data.ammoType >= 0)
                    NetProps.SetPropIntArray(player, "m_iAmmo", 0, data.ammoType);

                local curAng = (turret.gun != null && turret.gun.IsValid())
                    ? turret.gun.GetAngles()
                    : QAngle(0, player.EyeAngles().y, 0);

                DestroyTurretLaser(turret);
                if (turret.gun != null && turret.gun.IsValid()) turret.gun.Kill();

                turret.gun = SpawnEntityFromTable("prop_dynamic_override", {
                    origin = turret.trenoga.GetOrigin() + Vector(0, 0, 54),
                    angles = "0 " + curAng.y + " 0",
                    model  = weaponmodel,
                    solid  = 0
                });
                TurretGlow(turret, E_COLOR_TURRET_DEFAULT);

                weapon.Kill();

                GiveWeaponWithAmmo(player, turret.ammoData);
                data.bReload <- false;
                data.nextFireTime <- 0.0;
                turret.ammoData = data;
                turret.wepClass = cls;
                turret.emptySince = null;

                CreateTurretLaser(turret);
            }
            else
            {
                GiveWeaponWithAmmo(player, turret.ammoData);
                DestroyTurret(turret, aimedIdx);
            }
        }
    }
    else if (creload)
    {
        foreach (i, turret in ::EngineerTurrets)
        {
            if (turret.trenoga != null && turret.trenoga.IsValid() &&
                IsAimingAtPoint(player, turret.trenoga.GetOrigin() + Vector(0, 0, 32), 5000, 70))
            {
                PrintTurretAmmo(player, turret);
                break;
            }
        }
    }
}

function Turret_Allowtakedamage(damageTable)
{
    local victim = damageTable.Victim;
    if (victim == null || !victim.IsValid() || victim.GetClassname() != "prop_dynamic")
        return true;

    local attacker = damageTable.Attacker;

    for (local i = ::EngineerTurrets.len() - 1; i >= 0; i--)
    {
        local turret = ::EngineerTurrets[i];
        if (!("trenoga" in turret) || !turret.trenoga || !turret.trenoga.IsValid()) continue;

        if (victim == turret.trenoga)
        {
            local team = (attacker && attacker.IsValid() && NetProps.HasProp(attacker, "m_iTeamNum"))
                ? NetProps.GetPropInt(attacker, "m_iTeamNum")
                : 0;

            if (attacker && attacker.IsValid() && attacker.IsPlayer() && team == TEAM_SURVIVOR)
                return false;

            if (attacker && attacker.IsValid() && IsInfectedTarget(attacker))
            {
                turret.health -= GetCfg("engineer.zombie_dmg");

                if (turret.health <= 0)
                {
                    if ("owner" in turret && turret.owner != null && turret.owner.IsValid())
                        ClientPrint(turret.owner, 3, "\x04[Turret]\x01 Destroyed!");
                    DestroyTurret(turret, i);
                }
            }

            return false;
        }
    }

    return true;
}

function UpdateTurretAmmoGlow(turret)
{
    local ammo = turret.ammoData;
    local totalMax = (ammo.maxClip + ammo.reservemax).tofloat();
    local ratio = (totalMax > 0.0)
        ? ((ammo.clip + ammo.reserve).tofloat() / totalMax)
        : 0.0;

    local r = ((E_COLOR_TURRET_NAMMOS & 0xFF) + (((E_COLOR_TURRET_DEFAULT & 0xFF) - (E_COLOR_TURRET_NAMMOS & 0xFF)) * ratio)).tointeger();
    local g = (((E_COLOR_TURRET_NAMMOS >> 8) & 0xFF) + ((((E_COLOR_TURRET_DEFAULT >> 8) & 0xFF) - ((E_COLOR_TURRET_NAMMOS >> 8) & 0xFF)) * ratio)).tointeger();
    local b = (((E_COLOR_TURRET_NAMMOS >> 16) & 0xFF) + ((((E_COLOR_TURRET_DEFAULT >> 16) & 0xFF) - ((E_COLOR_TURRET_NAMMOS >> 16) & 0xFF)) * ratio)).tointeger();

    TurretGlow(turret, r + (g << 8) + (b << 16));
}

function ProcessSingleTurretFire(turret, idx)
{
    if (turret.gun == null || !turret.gun.IsValid() || turret.trenoga == null || !turret.trenoga.IsValid())
    {
        DestroyTurret(turret);
        return null;
    }

    local ammo = turret.ammoData;
    if (!("nextFireTime" in ammo)) ammo.nextFireTime <- 0.0;
    if (!("bReload" in ammo))      ammo.bReload <- false;

    if (ammo.clip <= 0 || ammo.bReload)
    {
        if (ammo.clip <= 0 && ammo.reserve <= 0)
        {
            local now = Time();
            if (!("emptySince" in turret) || turret.emptySince == null)
                turret.emptySince = now;

            TurretGlow(turret, E_COLOR_TURRET_NAMMOS);

            if ((now - turret.emptySince) >= GetCfg("engineer.empty_despawn_time") && CheckThrottle(turret, "_nextDespawnCheck", 1.0))
            {
                if (!IsAnySurvivorNear(turret.trenoga.GetOrigin(), GetCfg("engineer.keep_player_dist")))
                {
                    DestroyTurret(turret);
                    return null;
                }
            }

            return false;
        }

        turret.emptySince = null;
        ReloadWeaponModel(turret.gun, ammo);
        if (ammo.bReload)
            TurretGlow(turret, E_COLOR_TURRET_RELOAD);
        else
            UpdateTurretAmmoGlow(turret);
        return false;
    }

    turret.emptySince = null;

    if (Time() < ammo.nextFireTime)
        return false;

    if (ammo.upgradeBit & UPG_LASER)
    {
        if (!CheckThrottle(turret, "_nextLaserScan", 0.08))
            return false;

        local startPos = turret.gun.GetOrigin() + Vector(0, 0, 4);
        local endPos = ("laserObj" in turret && IsBeamValid(turret.laserObj))
            ? turret.laserObj.endTarget.GetOrigin() + ((turret.laserObj.endTarget.GetOrigin() - startPos) * 0.05)
            : startPos + (turret.gun.GetForwardVector() * 1500.0);

        local tr = TraceLineFast(startPos, endPos, turret.gun, MASK_SHOT);
        if (!("enthit" in tr && IsInfectedTarget(tr.enthit)))
            return false;
    }

    return Engineer_FireShot(turret);
}

function Engineer_prosloyka(stub)
{
    local maxShots = GetCfg("engineer.max_shots_per_tick");
    if (maxShots < 1) maxShots = 1;
    ProcessPoolRoundRobin(::EngineerTurrets, TurretFirePoolState, maxShots, ProcessSingleTurretFire);
}

function Engineer_FireShot(turret, aimAng = null)
{
    local ammo = turret.ammoData;
    local now = Time();
    if (ammo.clip <= 0 || (("bReload" in ammo) && ammo.bReload)) return false;
    if (("nextFireTime" in ammo) && now < ammo.nextFireTime) return false;

    local owner = ("owner" in turret) ? turret.owner : null;
    if (SimulateWeaponFire(turret.gun, ammo.wepClass, ammo, owner, aimAng))
    {
        ammo.nextFireTime = now + ::WeaponStats[ammo.wepClass].cd;
        if (ammo.clip <= 1 || (ammo.clip % 4) == 0)
            UpdateTurretAmmoGlow(turret);
        return true;
    }

    return false;
}

function HasSpareWeaponNearby(bot, radius = 250.0)
{
    local origin = bot.GetOrigin();
    local wep = null;
    while ((wep = Entities.FindByClassnameWithin(wep, "weapon_*", origin, radius)) != null)
    {
        if (!wep.IsValid() || IsItemCarried(wep))
            continue;

        local cls = wep.GetClassname();
        if (cls == "weapon_spawn")
            return true;

        local baseCls = (cls.find("_spawn") != null) ? cls.slice(0, cls.find("_spawn")) : cls;
        if (baseCls in ::WeaponModels)
            return true;
    }
    return false;
}

function GetBotTurretYaw(bot, floorPos)
{
    local gunPos = floorPos + Vector(0, 0, 54);
    local bestYaw = null;
    local bestDistSq = 900.0 * 900.0;

    foreach (cls in ["infected", "player", "witch"])
    {
        local ent = null;
        while ((ent = Entities.FindByClassnameWithin(ent, cls, floorPos, 900.0)) != null)
        {
            if (!IsInfectedTarget(ent))
                continue;

            local targetPos = ent.GetOrigin() + Vector(0, 0, 40);
            local distSq = (targetPos - gunPos).LengthSqr();
            if (distSq >= bestDistSq)
                continue;

            if (TraceLineFast(gunPos, targetPos, null, MASK_SOLID_ONLY).hit)
                continue;

            bestDistSq = distSq;
            local dir = targetPos - floorPos;
            bestYaw = atan2(dir.y, dir.x) * RAD_TO_DEG;
        }
    }

    local yaw = (bestYaw != null) ? bestYaw : bot.EyeAngles().y;
    local barrelDir = QAngle(0, yaw, 0).Forward();
    if (TraceLineFast(gunPos, gunPos + (barrelDir * 40.0), null, MASK_SOLID_ONLY).hit)
        return null;

    return yaw;
}

function GetBotTurretIndex(bot)
{
    for (local i = ::EngineerTurrets.len() - 1; i >= 0; i--)
    {
        local turret = ::EngineerTurrets[i];
        if (turret.trenoga == null || !turret.trenoga.IsValid())
        {
            DestroyTurret(turret, i);
            continue;
        }
        if (turret.owner == bot)
            return i;
    }
    return -1;
}

function FindBotTurretSpot(bot)
{
    local eyePos = bot.EyePosition();
    local aimEnd = eyePos + (bot.EyeAngles().Forward() * GetCfg("engineer.place_dist"));
    local aimTr  = TraceLineFast(eyePos, aimEnd, bot, MASK_PHYSICS);

    local basePos = aimTr.hit ? aimTr.pos : (bot.GetOrigin() + (bot.GetForwardVector() * 90.0));

    local flatDelta = basePos - bot.GetOrigin();
    flatDelta.z = 0.0;
    if (flatDelta.LengthSqr() < (42.0 * 42.0))
        return null;

    local floorTr = TraceLineFast(basePos + Vector(0, 0, 32), basePos - Vector(0, 0, 64), bot, MASK_PHYSICS);
    if (!floorTr.hit || ("startsolid" in floorTr && floorTr.startsolid))
        return null;

    local pos = floorTr.pos;
    local checkX = TraceLineFast(pos + Vector(12, 0, 16), pos + Vector(12, 0, -16), bot, MASK_PHYSICS);
    local checkY = TraceLineFast(pos + Vector(0, 12, 16), pos + Vector(0, 12, -16), bot, MASK_PHYSICS);

    if (!checkX.hit || !checkY.hit)
        return null;
    if (fabs(checkX.pos.z - pos.z) > 8.0 || fabs(checkY.pos.z - pos.z) > 8.0)
        return null;

    return pos;
}

function Engineer_BotLogic(bot)
{
    if (!IsPlayerSafe(bot)) return;

    bot.ValidateScriptScope();
    if (!CheckThrottle(bot.GetScriptScope(), "_nextBotThink", 0.5))
        return;

    local myIdx = GetBotTurretIndex(bot);

    if (myIdx != -1)
    {
        local turret = ::EngineerTurrets[myIdx];
        if ((bot.GetOrigin() - turret.trenoga.GetOrigin()).LengthSqr() > (850.0 * 850.0))
        {
            if (GetInventoryItemInSlot(bot, 0) == null && (turret.ammoData.clip + turret.ammoData.reserve) > 0)
                GiveWeaponWithAmmo(bot, turret.ammoData);

            DestroyTurret(turret, myIdx);
        }
        return;
    }

    if (GetCfg("engineer.max_turrets") == 0)
        return;

    local weapon = GetInventoryItemInSlot(bot, 0);
    if (weapon == null) return;

    local cls = weapon.GetClassname();
    if (!(cls in ::WeaponModels)) return;

    if (!HasSpareWeaponNearby(bot, 250.0))
        return;

    local spot = FindBotTurretSpot(bot);
    if (spot == null)
        return;

    local yaw = GetBotTurretYaw(bot, spot);
    if (yaw == null)
        return;

    local ammoData = GetWeaponAmmoData(bot, weapon);
    if (ammoData.ammoType >= 0)
        NetProps.SetPropIntArray(bot, "m_iAmmo", 0, ammoData.ammoType);

    weapon.Kill();

    local spawnAng = "0 " + yaw + " 0";

    local mic = SpawnEntityFromTable("prop_dynamic", {
        origin = spot,
        angles = spawnAng,
        model  = TRENOGA_MODEL,
        solid  = 6
    });
    NetProps.SetPropInt(mic, "m_CollisionGroup", 2);

    local gun = SpawnEntityFromTable("prop_dynamic_override", {
        origin = spot + Vector(0, 0, 54),
        angles = spawnAng,
        model  = ::WeaponModels[cls],
        solid  = 0
    });

    ammoData.bReload <- false;
    ammoData.nextFireTime <- 0.0;

    local newTurret = {
        trenoga    = mic,
        gun        = gun,
        laserObj   = null,
        wepClass   = cls,
        ammoData   = ammoData,
        owner      = bot,
        health     = GetCfg("engineer.turret_hp"),
        attackers  = {},
        emptySince = null
    };

    TurretGlow(newTurret, E_COLOR_TURRET_DEFAULT);
    CreateTurretLaser(newTurret);
    ::EngineerTurrets.append(newTurret);

    BotSayTeamAbility(bot, "Deploying a turret");
}