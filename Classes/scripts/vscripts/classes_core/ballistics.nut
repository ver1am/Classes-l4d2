::BulletImpactDecals <- [
    "decals/concrete/shot1",
    "decals/concrete/shot2",
    "decals/concrete/shot3",
    "decals/concrete/shot4",
    "decals/concrete/shot5"
];

function PrecacheBallisticsFX()
{
    PrecacheModel(LASER_BEAM_SPRITE_SPR);
    PrecacheModel(LASER_BEAM_SPRITE);

    local particles = [
        "weapon_muzzle_flash_assaultrifle",
        "weapon_muzzle_flash_smg",
        "weapon_muzzle_flash_shotgun",
        "weapon_muzzle_flash_huntingrifle",
        "weapon_muzzle_smoke",
        "weapon_shell_casing_rifle",
        "weapon_shell_casing_9mm",
        "weapon_shell_casing_shotgun",
        "blood_impact_red_01",
        "impact_concrete",
        "impact_metal",
        "impact_wood",
        "impact_glass"
    ];

    foreach (fx in particles)
        PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx });
}

PrecacheBallisticsFX();

// Call every tick and function play sounds of reload and updates nextFireTime and ammoData byself
function ReloadWeaponModel(gun, ammoData)
{
    local tab = ::WeaponStats[ammoData.wepClass];
    local now = Time();

    if (!("nextFireTime" in ammoData)) ammoData.nextFireTime <- 0.0;
    if (!("bReload" in ammoData))      ammoData.bReload <- false;
    if (!("reloadStart" in ammoData))  ammoData.reloadStart <- 0.0;
    if (!("reloadSndIdx" in ammoData)) ammoData.reloadSndIdx <- 0;

    if (ammoData.clip >= ammoData.maxClip || ammoData.reserve <= 0) {
        ammoData.bReload = false;
        return;
    }

    // 1. Дробовики (по одному патрону)
    if (tab.isShotgun) {
		if (now < ammoData.nextFireTime) return;
        ammoData.clip++;
        ammoData.reserve--;
        ammoData.bReload = true;

        local baseSnd = ("snd" in tab && tab.snd != null) ? tab.snd : "";
        local dotIdx = baseSnd.find(".");
        local namesnd = (dotIdx != null) ? baseSnd.slice(0, dotIdx) : baseSnd;

        if (namesnd != "")
            EmitSoundOn(namesnd + ".LoadShell", gun);

        if (ammoData.clip >= ammoData.maxClip || ammoData.reserve <= 0) {
            ammoData.bReload = false;
            if (namesnd != "")
                EmitSoundOn(namesnd + ".Pump", gun);
        }

        ammoData.nextFireTime = now + tab.reload;
        return;
    }

    // 2. Магазинное оружие
    if (!ammoData.bReload) {
		if (now < ammoData.nextFireTime) return;
        ammoData.bReload = true;
        ammoData.reloadStart = now;
        ammoData.reloadSndIdx = 0;
        ammoData.nextFireTime = now + tab.reload;
    }

    if (ammoData.wepClass in ::WeaponReloadSounds) {
        local sndList = ::WeaponReloadSounds[ammoData.wepClass];
        local elapsed = now - ammoData.reloadStart;

        while (ammoData.reloadSndIdx < sndList.len() && elapsed >= sndList[ammoData.reloadSndIdx].time) {
            EmitSoundOn(sndList[ammoData.reloadSndIdx].snd, gun);
            ammoData.reloadSndIdx++;
        }
    }

    if (now >= ammoData.nextFireTime) {
        local needed = ammoData.maxClip - ammoData.clip;
        local toLoad = (ammoData.reserve < needed) ? ammoData.reserve : needed;

        ammoData.clip += toLoad;
        ammoData.reserve -= toLoad;
        ammoData.bReload = false;
    }
}

function GetWeaponBallisticsVisuals(wepClass, stats)
{
    if (stats.isShotgun || stats.pellets > 1)
    {
        return {
            flash = "weapon_muzzle_flash_shotgun",
            shell = "weapon_shell_casing_shotgun"
        };
    }

    if (wepClass.find("smg") != null)
    {
        return {
            flash = "weapon_muzzle_flash_smg",
            shell = "weapon_shell_casing_9mm"
        };
    }

    if (stats.dmg >= 80.0)
    {
        return {
            flash = "weapon_muzzle_flash_huntingrifle",
            shell = "weapon_shell_casing_rifle"
        };
    }

    return {
        flash = "weapon_muzzle_flash_assaultrifle",
        shell = "weapon_shell_casing_rifle"
    };
}

function GetSurfaceImpactFX(cls, isExplosive = false)
{
    if (isExplosive)
        return "impact_metal";

    if (cls == "func_breakable_surf")
        return "impact_glass";

    if (cls == "prop_door_rotating" || cls == "func_breakable")
        return "impact_wood";

    if (cls == "prop_car_alarm" || cls == "prop_vehicle_driveable")
        return "impact_metal";

    return "impact_concrete";
}

// Один фактический выстрел (одна пуля или залп дроби)
function DrawBulletTracer(startPos, endPos, upgradeBit = 0, isHeavy = false)
{
    local delta = endPos - startPos;
    local dist = delta.Length();
    if (dist < 80.0)
        return;

    local dir = delta * (1.0 / dist);
    local tracerStart = startPos + (dir * RandomFloat(35.0, 75.0));
    if ((endPos - tracerStart).Dot(dir) <= 20.0)
        return;

    local color = "255 230 160";
    if (upgradeBit & UPG_INCENDIARY)
        color = "255 95 15";
    else if (upgradeBit & UPG_EXPLOSIVE)
        color = "140 215 255";

    SpawnBeam(tracerStart, endPos, {
        prefix   = "tr_",
        color    = color,
        alpha    = "220",
        width    = "0.2",
        endWidth = isHeavy ? "3.2" : "2.0",
        scroll   = "35",
        duration = 0.06
    });
}

function FireSingleShot(gun, stats, ammoData, owner, aimAng, wepClass = "")
{
    if (gun == null || !gun.IsValid())
        return false;

    if (ammoData != null && ammoData.clip <= 0)
        return false;

    gun.ValidateScriptScope();
    local scope = gun.GetScriptScope();
    local now = Time();

    local ang = (aimAng != null) ? aimAng : gun.GetAngles();
    local fwd = ang.Forward();

    local muzzleAtt = gun.LookupAttachment("muzzle_flash");
    local muzzlePos = (muzzleAtt > 0) ? gun.GetAttachmentOrigin(muzzleAtt) : (gun.GetOrigin() + fwd * 24.0);

    // Звук и вспышка выстрела
    local visuals = GetWeaponBallisticsVisuals(wepClass, stats);
    EmitSoundOn(stats.snd, gun);
    SpawnParticle(visuals.flash, muzzlePos, ang, 0.12);

    // Дымок из ствола не чаще раза в 0.25 сек
    if (!("_lastSmokeTime" in scope) || (now - scope._lastSmokeTime) >= 0.25)
    {
        scope._lastSmokeTime <- now;
        SpawnParticle("weapon_muzzle_smoke", muzzlePos, ang, 0.85);
    }

    // Троттлинг эффектов попадания (не чаще раза в 0.1 сек на ствол)
    local canImpact = (!("_nextImpact" in scope) || now >= scope._nextImpact);
    if (canImpact)
        scope._nextImpact <- now + 0.1;

    local shotIndex = ("_shotIndex" in scope) ? (scope._shotIndex + 1) : 1;
    scope._shotIndex <- shotIndex;

    local isFire = (ammoData != null && ammoData.upgradedAmmo > 0 && (ammoData.upgradeBit & UPG_INCENDIARY));
    local isExpl = (ammoData != null && ammoData.upgradedAmmo > 0 && (ammoData.upgradeBit & UPG_EXPLOSIVE));
    local lowAmmoTracer = (ammoData != null && ammoData.clip <= 4);
    local drawTracerThisShot = (stats.pellets > 1) || (stats.dmg >= 80.0) || isFire || isExpl || lowAmmoTracer || (shotIndex % 4 == 0);

    local attacker = (owner != null && owner.IsValid()) ? owner : gun;
    local dmgType  = (stats.pellets > 1) ? DMG_BUCKSHOT : DMG_BULLET;
    local upgBit   = (ammoData != null && ammoData.upgradedAmmo > 0) ? ammoData.upgradeBit : 0;

    for (local i = 0; i < stats.pellets; i++)
    {
        local spreadAng = QAngle(
            ang.x + RandomFloat(-stats.spread, stats.spread),
            ang.y + RandomFloat(-stats.spread, stats.spread),
            0
        );
        local endPos = muzzlePos + (spreadAng.Forward() * 2000.0);

        local trace = {
            start  = muzzlePos,
            end    = endPos,
            ignore = gun,
            mask   = MASK_SHOT
        };
        TraceLine(trace);

        local hitPos = ("pos" in trace) ? trace.pos : endPos;

        if (i == 0 && drawTracerThisShot)
            DrawBulletTracer(muzzlePos, hitPos, upgBit, stats.dmg >= 80.0);

        if ("enthit" in trace && trace.enthit != null && trace.enthit.IsValid())
        {
            local target = trace.enthit;
            local cls = target.GetClassname();

            if (cls == "player" && target.IsSurvivor())
                continue;

            if (IsInfectedTarget(target))
            {
                if (canImpact && i == 0)
                    SpawnParticle("blood_impact_red_01", hitPos, spreadAng, 0.25);

                target.TakeDamage(stats.dmg, dmgType, attacker);

                if (isFire)
                    target.TakeDamage(5.0, DMG_FIRE, attacker);
                if (isExpl)
                    target.TakeDamage(15.0, DMG_BLAST, attacker);
            }
            else
            {
                if (canImpact && i == 0)
                {
                    local impactFx = GetSurfaceImpactFX(cls, isExpl);
                    SpawnParticle(impactFx, hitPos, spreadAng, 0.25);
                }

                if (cls.find("prop_physics") == 0 || cls.find("func_breakable") == 0)
                    target.TakeDamage(stats.dmg, dmgType, attacker);
            }
        }
    }

    if (ammoData != null)
    {
        ammoData.clip--;
        if (ammoData.upgradedAmmo > 0)
        {
            ammoData.upgradedAmmo--;
            if (ammoData.upgradedAmmo == 0)
                ammoData.upgradeBit = ammoData.upgradeBit & ~UPG_AMMO_MASK;
        }
    }

    return true;
}

::SimulateWeaponBurstStep <- function(gun)
{
    if (gun == null || !gun.IsValid())
        return;

    gun.ValidateScriptScope();
    local scope = gun.GetScriptScope();
    if (!("_burstData" in scope) || scope._burstData == null)
        return;

    local data = scope._burstData;
    local fired = ::ClassesScope.FireSingleShot(gun, data.stats, data.ammoData, data.owner, data.aimAng, data.wepClass);
    data.rem--;

    if (fired && data.rem > 0 && (data.ammoData == null || data.ammoData.clip > 0))
    {
        DoEntFire("!self", "RunScriptCode", "SimulateWeaponBurstStep(self)", data.delay, null, gun);
    }
    else
    {
        scope._burstActive <- false;
        scope._burstData <- null;
    }
}

// Основная функция выстрела
function SimulateWeaponFire(gun, wepClass, ammoData = null, owner = null, aimAng = null)
{
    if (gun == null || !gun.IsValid() || !(wepClass in ::WeaponStats))
        return false;

    if (ammoData != null && ammoData.clip <= 0)
        return false;

    local stats = ::WeaponStats[wepClass];
    local burstCount = ("burst" in stats) ? stats.burst : 1;
    local burstDelay = ("burstDelay" in stats) ? stats.burstDelay : 0.075;

    if (burstCount > 1)
    {
        gun.ValidateScriptScope();
        local scope = gun.GetScriptScope();

        if ("_burstActive" in scope && scope._burstActive)
            return false;

        local savedAng = (aimAng != null) ? QAngle(aimAng.x, aimAng.y, aimAng.z) : null;

        if (!FireSingleShot(gun, stats, ammoData, owner, savedAng, wepClass))
            return false;

        local remShots = burstCount - 1;
        if (remShots > 0 && (ammoData == null || ammoData.clip > 0))
        {
            scope._burstActive <- true;
            scope._burstData <- {
                wepClass = wepClass,
                stats    = stats,
                ammoData = ammoData,
                owner    = owner,
                aimAng   = savedAng,
                rem      = remShots,
                delay    = burstDelay
            };
            DoEntFire("!self", "RunScriptCode", "SimulateWeaponBurstStep(self)", burstDelay, null, gun);
        }

        return true;
    }

    return FireSingleShot(gun, stats, ammoData, owner, aimAng, wepClass);
}