IncludeScript("ClassesCore", this);

const MEDIC_CLASS_ID = 1
const SOLDIER_CLASS_ID = 2
const COLLECTOR_CLASS_ID = 3
const LUMBERJACK_CLASS_ID = 4
const ASSASSIN_CLASS_ID = 5
const PYRO_CLASS_ID = 6
const OFFICER_CLASS_ID = 7

// const M_PROCENT_TOHEALER = 0.4
// const M_MOREHEALPROCENT = 0.1
const M_SPHERERADIUS = 45.0
const M_REVIVEDIST   = 300.0
const M_BOT_SELF_SAFE_RADIUS = 350.0

const S_AMMOFORHS = 1
const S_BOOSTRELOAD = 1.1 // 10%

const C_GASCAN_SPEED = 1.25;
const C_AURA_RADIUS = 300
const C_AURA_COLOR = 15773244 // R + (G * 256) + (B * 65536);
local C_auras = [
    "weapon_*",
    "prop_physics",
    "prop_health_cabinet",
    "upgrade_spawn"
];
/*
    weapon_*                weapon_smg              weapon_pumpshotgun      weapon_rifle        weapon_hunting_rifle
    weapon_shotgun_chrome                           weapon_shotgun_chrome   weapon_rifle_ak47   weapon_sniper_military
    weapon_pistol           weapon_smg_silenced     weapon_shotgun_spas     weapon_rifle_desert weapon_sniper_awp
    weapon_pistol_magnum    weapon_smg_mp5          weapon_autoshotgun      weapon_rifle_sg552  weapon_sniper_scout
                                                                            weapon_rifle_m60

    weapon_grenade_launcher weapon_first_aid_kit    weapon_adrenaline   weapon_vomitjar                 weapon_gascan        weapon_fireworkcrate
    weapon_melee            weapon_defibrillator    weapon_molotov      weapon_upgradepack_incendiary   weapon_propanetank   weapon_gnome
    weapon_chainsaw         weapon_pain_pills       weapon_pipe_bomb    weapon_upgradepack_explosive    weapon_oxygentank    weapon_cola_bottles

    weapon_spawn
    weapon_item_spawn
    weapon_ammo_spawn
    weapon_scavenge_item_spawn
    upgrade_spawn
    prop_health_cabinet
*/

const L_CHAINSAWSPEEDBOST       = 1.15 // 15%
const L_FIREAXEATTACKSPEED      = 1.50 // 50%

const A_CONFIDENCEPERKILL       = 1
const A_CONFIDENCEPERKILLMELEE  = 2
const A_CONFIDENCELOSTZOMBIEHIT = 20
const A_CONFIDENCELOSTGRAB      = 70
const A_CONFIDENCELOSTINCAP     = 100
// BUFFS
const A_MAXSPEEDBOOST           = 1.20 // 20%
const A_MAXCONFIDENCE           = 100

const P_IMMFIRE                 = 1 // 100%
const P_DETONATE_COS = 0.996; // ~7.2 градуса от центра прицела (0.996 = ~5°, 0.985 = ~10°)
const P_DETONATE_MAXDIST = 2500.0; // Максимальная дальность подрыва
const P_AURA_COLOR = 6923504 // R + (G * 256) + (B * 65536);
const P_RADIUSTAG  = 150
const P_BOTEXPLODERADIUS = 400
const P_BOTNEEDEDZOMBIESTOEXPLODE = 10

const O_LASERMAXLENGHTH          = 75 // units
const O_LASERAUREDTIME           = 15 // Secs

const O_AUREDCOLORZOMBIES        = 10395391
const O_AUREDCOLORSPECIALS       = 255
const O_AUREDCOLORWITCH          = 15875987
const O_AUREDCOLORTANK           = 16226757

const O_BOTRADIUSSETLASER        = 100.0
const O_BOTDISTANCEFROMLASTLASER = 500.0

// ::MenuItems <- [
//     { id = MEDIC_CLASS_ID, classname = "Medic", visible = true },
//     { id = SOLDIER_CLASS_ID, classname = "Soldier", visible = true },
//     { id = COLLECTOR_CLASS_ID, classname = "Collector", visible = true },
//     { id = LUMBERJACK_CLASS_ID, classname = "Lumberjack", visible = true },
//     { id = ASSASSIN_CLASS_ID, classname = "Assassin", visible = true },
//     { id = PYRO_CLASS_ID, classname = "Pyro", visible = true },
//     { id = 7, classname = "Commander", visible = true },
//     { id = 8, classname = "Technician", visible = true },
//     { id = 9, classname = "Mage", visible = true }
// ];

//TODO Пиро взрывать по клавише

PrecacheModel("sprites/laserbeam.spr");
function Officer_SpawnLaser(startPos, endPos)
{
    local uid = UniqueString();
    local targetName = "officer_laser_target_" + uid;
    local laserName = "officer_laser_" + uid;

    local target = SpawnEntityFromTable("info_target", {
        targetname = targetName,
        origin = endPos
    });

    local laser = SpawnEntityFromTable("env_laser", {
        targetname = laserName,
        origin = startPos,
        LaserTarget = targetName,
        texture = "sprites/laserbeam.spr",
        rendercolor = "255 0 0", // Цвет (R G B)
        renderamt = "255",       // Яркость (0-255)
        width = "2",             // Толщина
        NoiseAmplitude = "0",    // 0 — прямой луч
        spawnflags = 1           // Start On
    });

    DoEntFire(laserName, "TurnOn", "", 0.0, null, null);

    return { laser = laser, target = target, lname = laserName };
}

function Officer_RemoveLaser(p)
{
    if (p != null)
    {
        if (p.laser != null && p.laser.IsValid())
            p.laser.Kill();
        if (p.target != null && p.target.IsValid())
            p.target.Kill();

        p = null;
    }
}

::Officerdoors <- [];
function Officer_doorsparse(stub) {
    ::Officerdoors.clear();
    local ent = null;
    while ((ent = Entities.FindByClassname(ent, "prop_door_rotating")) != null) {
        local span = GetEntitySpan(ent, -10.0);
        if (span != null && span.length >= 25.0 && span.length <= O_LASERMAXLENGHTH) {
            span.ent <- ent;
            span.lastUsedTime <- -999.0;
            ::Officerdoors.append(span);
        }
    }
}

function Officer_BotLogic(bot) {
    local now = Time();
    local botPos = bot.GetOrigin();
    local bestDoor = null;
    local bestDist = O_BOTRADIUSSETLASER;

    foreach (i, door in ::Officerdoors) {
        local dist = (botPos - door.center).Length();

        if ((now - door.lastUsedTime) < 25.0) continue;

        if (door.ent != null && door.ent.IsValid()) {
            if (NetProps.GetPropInt(door.ent, "m_eDoorState") == 0) continue;
        }

        if (dist < bestDist) {
            bestDist = dist;
            bestDoor = door;
        }
    }

    if (bestDoor != null) {
        if (::OfficerActiveLaser != null && ::OfficerActiveLaser.laser != null && ::OfficerActiveLaser.laser.IsValid()) {
            local oldLaserDist = (botPos - ::OfficerActiveLaser.laser.GetOrigin()).Length();
            if (oldLaserDist < O_BOTDISTANCEFROMLASTLASER) {
                return;
            }
        }
        Officer_RemoveLaser(::OfficerActiveLaser);
        ::OfficerActiveLaser = Officer_SpawnLaser(bestDoor.p1, bestDoor.p2);
        bestDoor.lastUsedTime = now;
    }
}

function Officer_OnRoundStart(stub) {
    ::OfficerSettingLaser = false;
    Officer_RemoveLaser(::OfficerActiveLaser);
    Officer_RemoveLaser(::OfficerTempLaser);
    ::OfficerActiveLaser = null;
    ::OfficerTempLaser = null;
    Officer_doorsparse(stub);
}

::OfficerSettingLaser <- false;
::OfficerActiveLaser <- null;
::OfficerTempLaser <- null;

function Officer_Update(stub)
{
    local player = GetClassSurvivor(OFFICER_CLASS_ID);

    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying() || IsPlayerABot(player))
        return;

    local cuse = WasButtonJustPressed(player, IN_DUCK | IN_USE);
    local use  = WasButtonJustPressed(player, IN_USE);

    if (::OfficerSettingLaser)
    {
        if (cuse)
        {
            // Отмена установки
            ::OfficerSettingLaser = false;
            Officer_RemoveLaser(::OfficerTempLaser);
            ::OfficerTempLaser = null;
        }
        else if (use)
        {
            // Фиксация второй точки лазера
            local hitpos = TraceLineAtAim(player, 16395);
            if (hitpos != null)
            {
                local startPos = ::OfficerTempLaser.laser.GetOrigin();
                local distance = (hitpos - startPos).Length();
                if (distance <= O_LASERMAXLENGHTH)
                {
                    ::OfficerSettingLaser = false;
                    Officer_RemoveLaser(::OfficerActiveLaser);
                    ::OfficerActiveLaser = ::OfficerTempLaser;
                    DoEntFire(::OfficerActiveLaser.lname, "Color", "255 0 0", 0.0, null, null);
                    ::OfficerTempLaser = null;
                    ::OfficerActiveLaser.target.SetOrigin(hitpos);
                }
            }
        }
    }
    else if (cuse)
    {
        // Старт установки лазера
        local hitpos = TraceLineAtAim(player, 16395);
        if (hitpos != null)
        {
            local distance = (hitpos - player.EyePosition()).Length();
            if (distance <= O_LASERMAXLENGHTH * 2)
            {
                ::OfficerSettingLaser = true;
                ::OfficerTempLaser = Officer_SpawnLaser(hitpos, hitpos);
                DoEntFire(::OfficerTempLaser.lname, "Color", "0 0 255", 0.0, null, null);
            }
        }
    }

    if (::OfficerTempLaser)
    {
        local hitpos = TraceLineAtAim(player, 16395);
        if (hitpos != null)
        {
            local startPos = ::OfficerTempLaser.laser.GetOrigin();
            local distance = (hitpos - startPos).Length();
            if (distance <= O_LASERMAXLENGHTH)
                DoEntFire(::OfficerTempLaser.lname, "Color", "0 255 0", 0.0, null, null);
            else
                DoEntFire(::OfficerTempLaser.lname, "Color", "0 0 255", 0.0, null, null);

            ::OfficerTempLaser.target.SetOrigin(hitpos);
        }
    }
}

function Officer_handling(info) {
    local type = GetInfectedType(info.ent);
    if (type == null) return;
    if (type == "common") {
        RequestEntityGlow(info.ent, "officer", 1, 0, O_AUREDCOLORZOMBIES, O_LASERAUREDTIME);
    } else if (type == "witch") {
        RequestEntityGlow(info.ent, "officer", 1, 0, O_AUREDCOLORWITCH, O_LASERAUREDTIME);
    } else if (type == "special") {
        RequestEntityGlow(info.ent, "officer", 1, 0, O_AUREDCOLORSPECIALS, O_LASERAUREDTIME);
    } else if (type == "tank") {
        RequestEntityGlow(info.ent, "officer", 1, 0, O_AUREDCOLORTANK, O_LASERAUREDTIME);
    }
}

function Officer_Laserhitcheck(stub) {
    if (!::OfficerActiveLaser) return;

    TraceLinethrough({
        startPos = ::OfficerActiveLaser.laser.GetOrigin(),
        endPos = ::OfficerActiveLaser.target.GetOrigin(),
        maxSteps = 8,
        startignoredEnt = ::OfficerActiveLaser.laser,
        targetEnt = ::OfficerActiveLaser.target,
        mask = 33636363
    }, Officer_handling);
}

function Pyro_BotLogic(bot) {
    if (GetPlayerClass(bot) != PYRO_CLASS_ID) return;

    local toDetonate = [];
    foreach (idx, ent in ::Pyro_markedItems) {
        if (ent == null || !ent.IsValid())
            continue;

        if (CountZombiesAround(ent, P_BOTEXPLODERADIUS) >= P_BOTNEEDEDZOMBIESTOEXPLODE) {
            toDetonate.append(ent);
        }
    }

    foreach (ent in toDetonate) {
        Pyro_DetonateEntity(ent, bot);
    }
}

function Pyro_OnRoundStart(stub) {
    ::Pyro_markedItems.clear();
}

function Pyro_DetonateEntity(ent, player)
{
    if (ent == null || !ent.IsValid() || IsItemCarried(ent))
        return;

    local idx = ent.GetEntityIndex();
    if (idx in ::Pyro_markedItems)
        delete ::Pyro_markedItems[idx];

    ReleaseEntityGlow(idx, "pyro");

    // TakeDamage(100.0, 64, attacker); BOTS CANT EXPLODE if initiator is bot!! I wasted an hour trying to understand that.
	if (player.IsValid() && IsPlayerABot(player)) ent.TakeDamage(100.0, 64, null);
    else if (player.IsValid() && !IsPlayerABot(player)) ent.TakeDamage(100.0, 64, player);
}

::Pyro_markedItems <- {};
function Pyro_CheckUse(stub) {
	local player = GetClassSurvivor(PYRO_CLASS_ID);

	if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

	if (WasButtonJustPressed(player, IN_DUCK | IN_USE))
    {
		local eyePos = player.EyePosition();
		local eyeDir = player.EyeAngles().Forward();

		local bestEnt = null;
		local bestCos = P_DETONATE_COS;

		foreach (idx, ent in ::Pyro_markedItems)
		{
			if (ent == null || !ent.IsValid() || IsItemCarried(ent))
                continue;

			local toTarget = ent.GetCenter() - eyePos;
			local dist = toTarget.Length();

			if (dist > P_DETONATE_MAXDIST || dist < 1.0)
				continue;

			local dirToTarget = toTarget * (1.0 / dist);
			local dot = eyeDir.Dot(dirToTarget);

			if (dot >= bestCos)
			{
				bestCos = dot;
				bestEnt = ent;
			}
		}

		if (bestEnt != null)
        {
            Pyro_DetonateEntity(bestEnt, player);
        }
    }
}

function Pyro_UpdateMarkedItems(stub)
{
    local toRemove = [];
    foreach (idx, ent in ::Pyro_markedItems)
    {
        if (ent == null || !ent.IsValid() || IsItemCarried(ent))
        {
            ReleaseEntityGlow(idx, "pyro"); // такая ахуенная система бля
            toRemove.append(idx);
        }
    }

    foreach (idx in toRemove)
        delete ::Pyro_markedItems[idx];
}

function Pyro_Search(stub)
{
    local player = GetClassSurvivor(PYRO_CLASS_ID);
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

    local origin = player.GetOrigin();
    local classes = [
        "prop_physics",
        "weapon_gascan",
        "weapon_propanetank",
        "weapon_oxygentank",
        "weapon_fireworkcrate"
    ];

    foreach (cls in classes)
    {
        local ent = null;
        while ((ent = Entities.FindByClassnameWithin(ent, cls, origin, P_RADIUSTAG)) != null)
        {
            if (!ent.IsValid() || IsItemCarried(ent) || IsScavengeEntity(ent))
                continue;

            if (cls == "prop_physics")
            {
                local model = ent.GetModelName().tolower();
                if (model.find("gascan") == null &&
                    model.find("propane") == null &&
                    model.find("oxygen") == null &&
                    model.find("explosive_box") == null)
                    continue;
            }

            local idx = ent.GetEntityIndex();
            if (!(idx in ::Pyro_markedItems))
            {
                ::Pyro_markedItems[idx] <- ent;
                RequestEntityGlow(ent, "pyro", 100, P_DETONATE_MAXDIST, P_AURA_COLOR);
            }
        }
    }
}

function Pyro_immtofire(damageTable) {
    local victim = damageTable.Victim;
    local attacker = damageTable.Attacker;
    local damageType = damageTable.DamageType;

    if (damageType & 8 && victim.IsValid() && victim.GetClassname() == "player"
        && victim.IsSurvivor() && GetPlayerClass(victim) == PYRO_CLASS_ID)
    {
        if (P_IMMFIRE >= 1) return false;
        else damageTable.DamageDone = damageTable.DamageDone * (1.0 - P_IMMFIRE);
    }

    // // 2. КОНТРОЛЬ ВХОДЯЩЕГО УРОНА (кто получает урон)
    // if (victim != null && victim.IsValid() && victim.GetClassname() == "player" && victim.IsSurvivor()) {
    //     // Например: выжившие получают на 50% меньше любого урона
    //     damageTable.DamageDone = damageTable.DamageDone * 0.5;
    // }

    // // 3. КОНТРОЛЬ ИСХОДЯЩЕГО УРОНА (кто наносит урон)
    // if (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player" && attacker.IsSurvivor()) {
    //     // Например: выжившие наносят в 2 раза больше урона
    //     damageTable.DamageDone = damageTable.DamageDone * 2.0;
    // }

    return true;
}

function Assasin_incap(params) {
    local victim = GetPlayerFromUserID(params.userid);

    if (victim != null && victim.IsValid() && GetPlayerClass(victim) == ASSASSIN_CLASS_ID) {
        AssasinConfidenceChange(victim, -A_CONFIDENCELOSTINCAP);
    }
}

function Assassin_OnSurvivorGrabbed(params) {
    local victim = GetPlayerFromUserID(params.victim);

    if (victim != null && victim.IsValid() && GetPlayerClass(victim) == ASSASSIN_CLASS_ID) {
        AssasinConfidenceChange(victim, -A_CONFIDENCELOSTGRAB);
    }
}

function AssassinHittedByZombie(params) {
    local victim = GetPlayerFromUserID(params.userid);
    if (victim == null || !victim.IsValid() || !victim.IsSurvivor())
        return;

    local attackerEnt = null;
    if ("attackerentid" in params && params.attackerentid > 0)
        attackerEnt = EntIndexToHScript(params.attackerentid);

    local attackerPlayer = null;
    if ("attacker" in params && params.attacker > 0)
        attackerPlayer = GetPlayerFromUserID(params.attacker);

    local isZombieHit = false;

    if (attackerEnt != null && attackerEnt.IsValid())
    {
        local cls = attackerEnt.GetClassname();
        if (cls == "infected" || cls == "witch")
            isZombieHit = true;
    }

    if (attackerPlayer != null && attackerPlayer.IsValid() && !attackerPlayer.IsSurvivor())
    {
        isZombieHit = true;
    }

    if (isZombieHit)
    {
        if (GetPlayerClass(victim) == ASSASSIN_CLASS_ID)
        {
            AssasinConfidenceChange(victim,-A_CONFIDENCELOSTZOMBIEHIT);
        }
    }
}

function Assassin_buffs(stub) {
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors) || !("Confidence" in ::ClassesStatus.survivors[key]))
        return;

    local conf = ::ClassesStatus.survivors[key].Confidence;

    local targetSpeed = 1.0 + (conf.tofloat() / A_MAXCONFIDENCE) * (A_MAXSPEEDBOOST - 1.0);
    if (targetSpeed > 1.001)
        RequestPlayerSpeed(player, "assassin", targetSpeed);
    else
        ReleasePlayerSpeed(player, "assassin");

    local hp = player.GetHealth();
    local tempHp = player.GetHealthBuffer();
    local maxHp = player.GetMaxHealth();

    if ((hp + tempHp) < maxHp)
    {
        // TODO
        local regen = conf.tofloat() / 40.0;
        local newTemp = tempHp + regen;

        if ((hp + newTemp) > maxHp)
            newTemp = (maxHp - hp).tofloat();

        player.SetHealthBuffer(newTemp);
    }
}

function AssasinConfidenceStart(stub) {
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors)) return;
    if ("Confidence" in ::ClassesStatus.survivors[key]) return;
    ::ClassesStatus.survivors[key].Confidence <- 0;
}

function AssasinConfidencePrint(stub) {
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors) || !("Confidence" in ::ClassesStatus.survivors[key])) return;

    local item = GetMenuItemById(ASSASSIN_CLASS_ID);
    local clsName = (item != null) ? item.classname : "Assassin";
    ClientPrint(player, 3, "\x01[" + clsName + "] Confidence: " + ::ClassesStatus.survivors[key].Confidence + "%");
}

function AssasinConfidenceChange(victim,num) {
    local key = GetSurvivorKey(victim);

    if (!(key in ::ClassesStatus.survivors)) return;
    if (!("Confidence" in ::ClassesStatus.survivors[key]))
        ::ClassesStatus.survivors[key].Confidence <- 0;

    local oldConf = ::ClassesStatus.survivors[key].Confidence;
    local newConf = oldConf + num;

    if (newConf < 0) {
        newConf = 0;
    } else if (newConf > A_MAXCONFIDENCE) {
        newConf = A_MAXCONFIDENCE;
    }

    ::ClassesStatus.survivors[key].Confidence = newConf;

    if (newConf != oldConf) {
        AssasinConfidencePrint(0);
    }
}

function AssassinGetsConfidence(params) {
    local killer = null;
    if ("attacker" in params)
        killer = GetPlayerFromUserID(params.attacker);

    if (killer != null)
    {
        if (GetPlayerClass(killer) == ASSASSIN_CLASS_ID) {
            if (IsHoldingWeaponByName(killer, "weapon_melee")) {
                AssasinConfidenceChange(killer,A_CONFIDENCEPERKILLMELEE);
            } else {
                AssasinConfidenceChange(killer,A_CONFIDENCEPERKILL);
            }
        }
    }
}

function Lumberjack_Chainsawfunc(stub) {
    local player = GetClassSurvivor(LUMBERJACK_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    if (IsHoldingWeaponByName(player, "weapon_chainsaw"))
        RequestPlayerSpeed(player, "lumberjack", L_CHAINSAWSPEEDBOST);
    else
        ReleasePlayerSpeed(player, "lumberjack");
}

function Lumberjack_Fireaxefunc(params) {
    if (!("attacker" in params))
        return;

    local attacker = GetPlayerFromUserID(params.attacker);
    local lumberjack = GetClassSurvivor(LUMBERJACK_CLASS_ID);

    if (attacker == null || attacker != lumberjack)
        return;

    local weapon = GetHoldingWeaponByName(attacker, "fireaxe");
    if (weapon == null)
        return;

    local curTime = Time();
    local nextAttack = NetProps.GetPropFloat(weapon, "m_flNextPrimaryAttack");
    local remaining = nextAttack - curTime;

    if (remaining > 0.05)
    {
        local newNextAttack = curTime + (remaining / L_FIREAXEATTACKSPEED);
        NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", newNextAttack);
        NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", newNextAttack);
        NetProps.SetPropFloat(attacker, "m_flNextAttack", newNextAttack);
    }
}

function C_IsHoldingQuestGascan(player)
{
    if (player == null || !player.IsValid())
        return false;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return false;

    if (weapon.GetClassname() != "weapon_gascan")
        return false;

    local model = weapon.GetModelName().tolower();
    local skin = NetProps.GetPropInt(weapon, "m_nSkin");

    if (skin == 1 || model.find("scavenge") != null)
        return true;

    return false;
}

function Collector_UpdateGascan(stub) {
    local player = GetClassSurvivor(COLLECTOR_CLASS_ID);

    if (player == null || !player.IsValid()) return;

    if (C_IsHoldingQuestGascan(player))
        RequestPlayerSpeed(player, "collector", C_GASCAN_SPEED);
    else
        ReleasePlayerSpeed(player, "collector");
}

// TODO Подсвечивает prop_physics машины и конусы
local C_highlightedItems = {}; // [entIndex] = ent
function Collector_Aurafunc(stub)
{
    local survivor = GetClassSurvivor(COLLECTOR_CLASS_ID);
    local validSurvivor = (survivor != null && survivor.IsValid() && !survivor.IsDead() && !survivor.IsDying());
    local origin = validSurvivor ? survivor.GetOrigin() : Vector(0, 0, 0);

    local toRemove = [];
    foreach (idx, ent in C_highlightedItems)
    {
        if (!validSurvivor || ent == null || !ent.IsValid() || IsItemCarried(ent))
        {
            ReleaseEntityGlow(idx, "collector");
            toRemove.append(idx);
            continue;
        }

        if ((ent.GetOrigin() - origin).Length() > C_AURA_RADIUS)
        {
            ReleaseEntityGlow(idx, "collector");
            toRemove.append(idx);
        }
    }

    foreach (idx in toRemove)
        delete C_highlightedItems[idx];

    if (validSurvivor)
    {
        foreach (cls in C_auras)
        {
            local ent = null;
            while ((ent = Entities.FindByClassnameWithin(ent, cls, origin, C_AURA_RADIUS)) != null)
            {
                if (IsItemCarried(ent) || IsScavengeEntity(ent))
                    continue;

                if (cls == "prop_physics" && !IsExplosiveProp(ent)) continue;

                local idx = ent.GetEntityIndex();
                if (!(idx in C_highlightedItems))
                {
                    C_highlightedItems[idx] <- ent;
                    RequestEntityGlow(ent, "collector", 10, C_AURA_RADIUS, C_AURA_COLOR);
                }
            }
        }
    }
}

function Collector_OnRoundStart(stub) {
    C_highlightedItems.clear();
}

function Soldier_AmmosHS(params) {
    local killer = null;
    if ("attacker" in params)
        killer = GetPlayerFromUserID(params.attacker);

    if (killer != null)
    {
        if (GetPlayerClass(killer) == SOLDIER_CLASS_ID)
        {
            if (!("headshot" in params) || !params.headshot) return;

            local weapon = GetHoldingWeaponByName(killer,null);
            if (weapon == null) return;
            local maxClip = weapon.GetMaxClip1();
            local currentClip = weapon.Clip1();

            if (maxClip > 0 && currentClip < maxClip)
            {
                local newClip = currentClip + S_AMMOFORHS;
                if (newClip > maxClip)
                    newClip = maxClip;
                NetProps.SetPropInt(weapon, "m_iClip1", newClip);
            }
            return;
        }
    }
}

// function Medic_healed(params) {
//     local healer = GetPlayerFromUserID(params.userid);
//     local target = GetPlayerFromUserID(params.subject);
//     local restored = params.health_restored;

//     if (healer == null || target == null || restored <= 0) return;

//     if (GetPlayerClass(healer) == MEDIC_CLASS_ID)
//     {
//         local bonusHeal = (restored * M_MOREHEALPROCENT + 0.5).tointeger();
//         AddHealth(target, bonusHeal);

//         if (healer != target)
//         {
//             local returnHp = ((restored + bonusHeal) * M_PROCENT_TOHEALER + 0.5).tointeger();
//             AddHealth(healer, returnHp);
//         }
//     }
// }

function Medic_BotLogic(bot)
{
    if (bot == null || !bot.IsValid() || bot.IsDead() || IsSurvivorGrabbed(bot))
        return;

    local adrenalineEnt = GetInventoryItemByName(bot, "adrenaline");
    if (adrenalineEnt == null)
        return;

    local botPos = bot.GetOrigin();

    // 1. Бот сам лежит в ноке
    if (bot.IsIncapacitated())
    {
        local allyNearby = false;
        local ent = null;

        while ((ent = Entities.FindByClassnameWithin(ent, "player", botPos, M_BOT_SELF_SAFE_RADIUS)) != null)
        {
            if (ent.IsValid() && ent != bot && ent.IsSurvivor() && !ent.IsDead()
                && !ent.IsIncapacitated() && !IsSurvivorGrabbed(ent))
            {
                allyNearby = true;
                break;
            }
        }

        if (!allyNearby)
        {
            bot.ReviveFromIncap();
            GiveAdrenalineEffect(bot, 15.0);
            adrenalineEnt.Kill();
        }
        return;
    }

    // 2. Бот на ногах: ищем ближайшего упавшего союзника (не в захвате)
    local bestTarget = null;
    local bestDistSq = M_REVIVEDIST * M_REVIVEDIST;
    local botEye = bot.EyePosition();
    local target = null;

    while ((target = Entities.FindByClassnameWithin(target, "player", botPos, M_REVIVEDIST)) != null)
    {
        if (!target.IsValid() || target == bot || !target.IsSurvivor() || target.IsDead()
            || !target.IsIncapacitated() || IsSurvivorGrabbed(target))
            continue;

        local dSq = (target.GetOrigin() - botPos).LengthSqr();
        if (dSq < bestDistSq)
        {
            local los = TraceLineFast(botEye, target.EyePosition(), bot, 16395);
            if (!los.hit)
            {
                bestDistSq = dSq;
                bestTarget = target;
            }
        }
    }

    if (bestTarget != null)
    {
        bestTarget.ReviveFromIncap();
        GiveAdrenalineEffect(bestTarget, 15.0);
        adrenalineEnt.Kill();
    }
}

function Medic_check(stub)
{
    local player = GetClassSurvivor(MEDIC_CLASS_ID);
    if (player == null || !player.IsValid() || player.IsDead() || IsPlayerABot(player))
        return;

    if (WasButtonJustPressed(player, IN_DUCK | IN_RELOAD) && !IsSurvivorGrabbed(player))
    {
        local activeAdrenaline = GetHoldingWeaponByName(player, "weapon_adrenaline");
        local invAdrenaline = GetInventoryItemByName(player, "adrenaline");

        if (activeAdrenaline != null || invAdrenaline != null)
        {
            local adrenalineEnt = (activeAdrenaline != null) ? activeAdrenaline : invAdrenaline;
            local isInHand = (activeAdrenaline != null);

            // 1. Самоподнятие в ноке (Ctrl + R, работает и из кармана, и из рук)
            if (player.IsIncapacitated())
            {
                player.ReviveFromIncap();
                GiveAdrenalineEffect(player, 15.0);
                adrenalineEnt.Kill();
            }
            // 2. Поднятие союзника под прицелом (Ctrl + R стоя, со шприцом в руках)
            else if (isInHand)
            {
                local hitpos = TraceLineAtAim(player, 33636363, M_REVIVEDIST);
                if (hitpos != null)
                {
                    local target = null;
                    while ((target = Entities.FindByClassnameWithin(target, "player", hitpos, M_SPHERERADIUS)) != null)
                    {
                        if (target.IsValid() && target != player && target.IsSurvivor() && !target.IsDead()
                            && target.IsIncapacitated() && !IsSurvivorGrabbed(target))
                        {
                            target.ReviveFromIncap();
                            GiveAdrenalineEffect(target, 15.0);
                            adrenalineEnt.Kill();
                            break;
                        }
                    }
                }
            }
        }
    }
}

function InitClasses() {
    RegisterClass(MEDIC_CLASS_ID, "Medic", {
        EveryTick = Medic_check,
        BotLogic = Medic_BotLogic,
    });
    RegisterClass(SOLDIER_CLASS_ID, "Soldier", {
        OnGameEvent_infected_death = Soldier_AmmosHS,
    });
    RegisterClass(COLLECTOR_CLASS_ID, "Collector", {
        TimerOneFourth = function(p) { Collector_Aurafunc(p); Collector_UpdateGascan(p); },
        OnRoundStart = Collector_OnRoundStart
    });
    // RegisterClass(COLLECTOR_CLASS_ID, "Collector", {});
    RegisterClass(LUMBERJACK_CLASS_ID, "Lumberjack", {
        TimerOneFourth            = Lumberjack_Chainsawfunc,
        OnGameEvent_infected_hurt = Lumberjack_Fireaxefunc
    });
    RegisterClass(ASSASSIN_CLASS_ID, "Assassin", {
        InitClassAfterChoose          = AssasinConfidenceStart,
        EndHUDTimer                   = function(p) { AssasinConfidenceStart(p); AssasinConfidencePrint(p); },
        TimerOneSec                   = Assassin_buffs,
        OnGameEvent_infected_death    = AssassinGetsConfidence,
        OnGameEvent_player_hurt       = AssassinHittedByZombie,
        OnGameEvent_player_incapacitated = Assasin_incap,
        OnGameEvent_tongue_grab       = Assassin_OnSurvivorGrabbed,
        OnGameEvent_lunge_pounce      = Assassin_OnSurvivorGrabbed,
        OnGameEvent_jockey_ride       = Assassin_OnSurvivorGrabbed,
        OnGameEvent_charger_carry_start = Assassin_OnSurvivorGrabbed
    });
    RegisterClass(PYRO_CLASS_ID, "Pyro", {
        AllowTakeDamage = Pyro_immtofire,
		EveryTick = Pyro_CheckUse,
		TimerOneFourth = function(stub) { Pyro_UpdateMarkedItems(stub), Pyro_Search(stub) },
        BotLogic = Pyro_BotLogic,
        OnRoundStart = Pyro_OnRoundStart
    });
    RegisterClass(OFFICER_CLASS_ID, "Officer", {
        EveryTick = function(p) { Officer_Update(p), Officer_Laserhitcheck(p) },
        OnRoundStart = Officer_OnRoundStart,
        BotLogic = Officer_BotLogic
    });
}

InitClasses();