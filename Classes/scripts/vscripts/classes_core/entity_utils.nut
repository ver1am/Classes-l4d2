// When player takes item, engine saves m_Glow.m_iGlowType for future weapon_*
HeldItems <- {}; // [userid] = handle канистры или пропа
function IsExplosiveProp(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    local model = ent.GetModelName().tolower();
    return (model.find("gascan") != null ||
            model.find("propane") != null ||
            model.find("oxygen") != null ||
            model.find("explosive_box") != null);
}

function GetPlayerHeldExplosive(player)
{
    local prop = NetProps.GetPropEntity(player, "m_hUseEntity");
    if (prop != null && prop.IsValid() && prop.GetClassname() == "prop_physics" && IsExplosiveProp(prop))
    {
        return prop;
    }

    local weapon = GetHoldingWeaponByName(player, "weapon_gascan");
    if (weapon != null)
        return weapon;

    return null;
}

function DroppedEntity()
{
    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (!player.IsSurvivor()) continue;

        local uid = player.GetPlayerUserId();
        local currentItem = GetPlayerHeldExplosive(player);
        local prevItem = (uid in HeldItems) ? HeldItems[uid] : null;

        if (prevItem != null && prevItem.IsValid() && currentItem != prevItem)
        {
            CleanupDroppedEntity(prevItem);
            RunClassEvent("OnExplosiveDropped", { player = player, item = prevItem});
        }

        HeldItems[uid] <- currentItem;
    }
}

function GetInfectedType(ent)
{
    if (ent == null || !ent.IsValid()) return null;

    local cls = ent.GetClassname();

    // Обычные зомби
    if (cls == "infected")
    {
        return NetProps.GetPropInt(ent, "m_lifeState") == 0 ? "common" : null;
    }

    // Ведьма
    if (cls == "witch")
    {
        return NetProps.GetPropInt(ent, "m_lifeState") == 0 ? "witch" : null;
    }

    // Особые заражённые и Танк
    if (cls == "player")
    {
        if (NetProps.GetPropInt(ent, "m_iTeamNum") == TEAM_INFECTED && NetProps.GetPropInt(ent, "m_lifeState") == 0)
        {
            local zClass = NetProps.GetPropInt(ent, "m_zombieClass");

            if (zClass == ZCLASS_TANK) return "tank";    // Танк
            if (zClass >= ZCLASS_SMOKER && zClass <= ZCLASS_CHARGER) return "special"; // Охотник, Курильщик, Толстяк, Плевальщица, Жокей, Громила
        }
    }

    return null;
}

function IsInfectedTarget(ent) {
    if (ent == null || !ent.IsValid()) return false;

    local cls = ent.GetClassname();
    local isZombie = (cls == "infected" || cls == "witch" || (cls == "player" && NetProps.GetPropInt(ent, "m_iTeamNum") == TEAM_INFECTED));

    if (!isZombie) return false;

    if (ent.GetHealth() <= 0) return false;
    if (NetProps.GetPropInt(ent, "m_lifeState") != 0) return false;

    return true;
}

function IsScavengeEntity(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    if (ent.GetClassname() == "weapon_scavenge_item_spawn")
        return true;

    if (NetProps.HasProp(ent, "m_nSkin") && NetProps.GetPropInt(ent, "m_nSkin") == 1)
    {
        local model = ent.GetModelName().tolower();
        if (model.find("gascan") != null || model.find("scavenge") != null)
            return true;
    }

    return false;
}

// Zombies Specials Witches Tanks
function CountZombiesAround(ent,radius) {
    if (ent == null || !ent.IsValid())
        return 0;

    local entPos = ent.GetOrigin();
    local count = 0;

    local zombie = null;
    while ((zombie = Entities.FindByClassnameWithin(zombie, "infected", entPos, radius)) != null)
    {
        if (zombie.IsValid() && zombie.GetHealth() > 0 && NetProps.GetPropInt(zombie, "m_lifeState") == 0)
        {
            count++;
        }
    }

    local si = null;
    while ((si = Entities.FindByClassnameWithin(si, "player", entPos, radius)) != null)
    {
        if (si.IsValid() && !si.IsSurvivor() && !si.IsDead() && !si.IsDying())
        {
            count++;
        }
    }

    local witch = null;
    while ((witch = Entities.FindByClassnameWithin(witch, "witch", entPos, radius)) != null)
    {
        if (witch.IsValid() && witch.GetHealth() > 0 && NetProps.GetPropInt(witch, "m_lifeState") == 0)
        {
            count++;
        }
    }

    return count;
}

function IsEntityOnFire(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    if (ent.IsPlayer())
        return ent.IsOnFire();

    return (NetProps.GetPropInt(ent, "m_fFlags") & FL_ONFIRE) != 0;
}

function IgniteEntity(target, duration, attacker = null)
{
    if (target == null || !target.IsValid())
        return;

    DoEntFire("!self", "IgniteLifetime", duration.tostring(), 0.0, attacker, target);
}

function IsPropPhysic(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    local cls = ent.GetClassname();
    if (cls != "prop_physics" && cls != "prop_physics_multiplayer" && cls != "prop_physics_override")
        return false;

    // Не трогаем именные объекты карты и прикреплённые предметы
    if (ent.GetName() != "" || ent.GetMoveParent() != null)
        return false;

    return true;
}

function GetDistanceBetweenEntities(ent1, ent2)
{
    if (!ent1 || !ent2 || !ent1.IsValid() || !ent2.IsValid())
        return -1.0;

    return (ent1.GetOrigin() - ent2.GetOrigin()).Length();
}

function ApplyFractionalDamage(ent, rawDmg)
{
    if (ent == null || !ent.IsValid())
        return 0.0;

    ent.ValidateScriptScope();
    local scope = ent.GetScriptScope();

    if (!("fracDmg" in scope))
        scope.fracDmg <- 0.0;

    local total = rawDmg + scope.fracDmg;
    local whole = floor(total);
    scope.fracDmg = total - whole;

    return whole;
}

function IsItemCarried(ent)
{
    if (ent == null || !ent.IsValid())
        return true;

    // Если предмет прикреплён к рукам игрока
    if (ent.GetMoveParent() != null)
        return true;

    // Для weapon_* проверяем состояние оружия (0 = лежит на земле, 1/2 = в инвентаре/руках)
    if (NetProps.HasProp(ent, "m_iState") && NetProps.GetPropInt(ent, "m_iState") != 0)
        return true;

    // m_hOwner (в отличие от m_hOwnerEntity / GetOwnerEntity) очищается при выбрасывании
    if (NetProps.HasProp(ent, "m_hOwner") && NetProps.GetPropEntity(ent, "m_hOwner") != null)
        return true;

    return false;
}

function SpawnParticle(effectName, pos, ang = QAngle(0, 0, 0), duration = 0.25)
{
    local fx = SpawnEntityFromTable("info_particle_system", {
        origin       = pos,
        angles       = ang.x + " " + ang.y + " " + ang.z,
        effect_name  = effectName,
        start_active = "1"
    });

    if (fx != null && fx.IsValid())
    {
        DoEntFire("!self", "Kill", "", duration, null, fx);
    }

    return fx;
}

// --- Изолированное хранилище в ScriptScope ---
// В defaults передавай только примитивы (числа/строки/bool/null), чтобы не делить ссылку на таблицу/массив.
function GetScopedState(ent, ns, defaults = null)
{
    if (ent == null || !ent.IsValid())
        return null;

    ent.ValidateScriptScope();
    local scope = ent.GetScriptScope();
    if (!(ns in scope) || typeof scope[ns] != "table")
        scope[ns] <- {};

    local state = scope[ns];
    if (defaults != null)
    {
        foreach (key, val in defaults)
        {
            if (!(key in state))
                state[key] <- val;
        }
    }

    return state;
}

// Чтение без вызова ValidateScriptScope() (не плодит скоупы на случайных зомби/дверях)
function GetExistingScopedState(ent, ns)
{
    if (ent == null || !ent.IsValid())
        return null;

    local scope = ent.GetScriptScope();
    if (scope == null || !(ns in scope) || typeof scope[ns] != "table")
        return null;

    return scope[ns];
}

// Пара для ApplyFractionalDamage (перенесено из bodyguard.nut)
function ResetFractionalDamage(ent)
{
    if (ent == null || !ent.IsValid())
        return;

    ent.ValidateScriptScope();
    local scope = ent.GetScriptScope();
    scope.fracDmg <- 0.0;
}

// --- Единая фабрика лучей / лазеров ---
function SpawnBeam(startPos, endPos, opts = null)
{
    if (opts == null) opts = {};

    local prefix   = ("prefix" in opts) ? opts.prefix : "beam_";
    local color    = ("color" in opts) ? opts.color : "255 0 0";
    local alpha    = ("alpha" in opts) ? opts.alpha.tostring() : "255";
    local width    = ("width" in opts) ? opts.width.tostring() : "2";
    local texture  = ("texture" in opts) ? opts.texture : LASER_BEAM_SPRITE;
    local scroll   = ("scroll" in opts) ? opts.scroll.tostring() : "0";
    local noise    = ("noise" in opts) ? opts.noise.tostring() : "0";
    local duration = ("duration" in opts) ? opts.duration : 0.0;
    local useLaser = ("useLaser" in opts) ? opts.useLaser : false;
    local sepStart = ("separateStart" in opts) ? opts.separateStart : false;

    local uid       = UniqueString(prefix);
    local startName = uid + "_s";
    local endName   = uid + "_e";
    local beamName  = (sepStart && !useLaser) ? (uid + "_b") : startName;

    local startTarget = null;
    if (!useLaser && sepStart)
    {
        startTarget = SpawnEntityFromTable("info_target", {
            targetname = startName,
            origin     = startPos
        });
    }

    local endTarget = SpawnEntityFromTable("info_target", {
        targetname = endName,
        origin     = endPos
    });

    local beam = null;
    if (useLaser)
    {
        beam = SpawnEntityFromTable("env_laser", {
            targetname     = beamName,
            origin         = startPos,
            LaserTarget    = endName,
            texture        = texture,
            rendercolor    = color,
            renderamt      = alpha,
            width          = width,
            NoiseAmplitude = noise,
            spawnflags     = "1"
        });
        if (beam != null && beam.IsValid())
            DoEntFire("!self", "TurnOn", "", 0.0, null, beam);
    }
    else
    {
        local kv = {
            targetname     = beamName,
            origin         = startPos,
            LightningStart = startName,
            LightningEnd   = endName,
            texture        = texture,
            rendercolor    = color,
            renderamt      = alpha,
            BoltWidth      = width,
            TextureScroll  = scroll,
            NoiseAmplitude = noise,
            life           = "0",
            spawnflags     = "1"
        };
        if ("endWidth" in opts)
            kv.EndWidth <- opts.endWidth.tostring();

        beam = SpawnEntityFromTable("env_beam", kv);
    }

    if (beam == null || !beam.IsValid() || endTarget == null || !endTarget.IsValid())
    {
        if (beam != null && beam.IsValid()) beam.Kill();
        if (endTarget != null && endTarget.IsValid()) endTarget.Kill();
        if (startTarget != null && startTarget.IsValid()) startTarget.Kill();
        return null;
    }

    if (duration > 0.0)
    {
        local delay = duration.tofloat();
        DoEntFire("!self", "Kill", "", delay, null, beam);
        DoEntFire("!self", "Kill", "", delay, null, endTarget);
        if (startTarget != null && startTarget.IsValid())
            DoEntFire("!self", "Kill", "", delay, null, startTarget);
    }

    return {
        beam        = beam,
        startTarget = startTarget,
        endTarget   = endTarget,
        lastColor   = color
    };
}

function IsBeamValid(beamObj)
{
    return (beamObj != null &&
            beamObj.beam != null && beamObj.beam.IsValid() &&
            beamObj.endTarget != null && beamObj.endTarget.IsValid());
}

function SetBeamColor(beamObj, colorStr)
{
    if (beamObj == null || beamObj.beam == null || !beamObj.beam.IsValid())
        return;

    if (beamObj.lastColor == colorStr)
        return;

    beamObj.lastColor = colorStr;
    DoEntFire("!self", "Color", colorStr, 0.0, null, beamObj.beam);
}

function SetBeamEnd(beamObj, endPos)
{
    if (beamObj != null && beamObj.endTarget != null && beamObj.endTarget.IsValid())
        beamObj.endTarget.SetOrigin(endPos);
}

function DestroyBeam(beamObj)
{
    if (beamObj == null) return;

    if (beamObj.beam != null && beamObj.beam.IsValid())
        beamObj.beam.Kill();
    if (beamObj.startTarget != null && beamObj.startTarget.IsValid())
        beamObj.startTarget.Kill();
    if (beamObj.endTarget != null && beamObj.endTarget.IsValid())
        beamObj.endTarget.Kill();

    beamObj.beam = null;
    beamObj.startTarget = null;
    beamObj.endTarget = null;
}