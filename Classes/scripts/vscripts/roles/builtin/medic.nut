RegisterConfig("medic.revive_aim_radius",   25.0);
RegisterConfig("medic.revive_dist",         300.0);
RegisterConfig("medic.bot_safe_radius",     350.0);
RegisterConfig("medic.adrenaline_duration", 15.0);
RegisterConfig("medic.revive_hp",           25.0);
RegisterBind("medic.bind_revive",           IN_DUCK | IN_RELOAD);

function Medic_GetDescription()
{
    return format(
        "%s with Adrenaline - self-revive when incapped or revive an ally in crosshair (%du, %ss adren, +%d HP).",
        GetBindsText(GetCfg("medic.bind_revive")),
        GetCfg("medic.revive_dist").tointeger(),
        GetCfg("medic.adrenaline_duration").tostring(),
        GetCfg("medic.revive_hp").tointeger()
    );
}

local M_BOT_TEAMMATE_REVIVE_PHRASES = [
    "Injecting adrenaline into {target}!",
    "Adrenaline revive on {target}!",
    "Sticking {target} with adrenaline!",
    "Used adrenaline to revive {target}!"
];

local M_BOT_SELF_REVIVE_PHRASES = [
    "Injecting adrenaline into myself!",
    "Using adrenaline self-revive!",
    "Sticking myself with adrenaline!",
    "Used adrenaline to revive myself!"
];

function Medic_BotLogic(bot)
{
    if (bot == null || !bot.IsValid() || bot.IsDead() || bot.IsDying()) return;
    if (IsSurvivorGrabbed(bot) || IsHangingFromLedge(bot) || IsStaggered(bot)) return;

    local botPos = bot.GetOrigin();
    local reviveDist = GetCfg("medic.revive_dist");
    local adrenDur = GetCfg("medic.adrenaline_duration");
    local reviveHp = GetCfg("medic.revive_hp");

    if (bot.IsIncapacitated())
    {
        local adrenalineEnt = GetInventoryItemByName(bot, "adrenaline");
        if (adrenalineEnt == null)
            return;

        if (!IsAnySurvivorNear(botPos, GetCfg("medic.bot_safe_radius"), bot))
        {
            bot.ReviveFromIncap();
            GiveAdrenalineEffect(bot, adrenDur, reviveHp);
            adrenalineEnt.Kill();
            BotSayTeamAbility(bot, M_BOT_SELF_REVIVE_PHRASES);
        }
        return;
    }

    local bestTarget = null;
    local bestDistSq = reviveDist * reviveDist;
    local botEye = bot.EyePosition();
    local target = null;

    while ((target = Entities.FindByClassnameWithin(target, "player", botPos, reviveDist)) != null)
    {
        if (!target.IsValid() || target == bot || !target.IsSurvivor() || target.IsDead()
            || !target.IsIncapacitated() || IsSurvivorGrabbed(target))
            continue;

        local dSq = (target.GetOrigin() - botPos).LengthSqr();
        if (dSq < bestDistSq)
        {
            local los = TraceLineFast(botEye, target.EyePosition(), bot, MASK_PHYSICS);
            if (!los.hit)
            {
                bestDistSq = dSq;
                bestTarget = target;
            }
        }
    }

    if (bestTarget != null)
    {
        local adrenalineEnt = GetInventoryItemByName(bot, "adrenaline");
        if (adrenalineEnt != null)
        {
            bestTarget.ReviveFromIncap();
            GiveAdrenalineEffect(bestTarget, adrenDur, reviveHp);
            adrenalineEnt.Kill();
            BotSayTeamAbility(bot, M_BOT_TEAMMATE_REVIVE_PHRASES, {
                target = bestTarget.GetPlayerName()
            });
        }
    }
}

function Medic_check(params)
{
    local player = GetClassSurvivor(MEDIC_CLASS_ID);
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying()) return;
    if (IsSurvivorGrabbed(player) || IsHangingFromLedge(player) || IsStaggered(player)) return;

    if (IsBindPressed(params.cur, params.pressed, GetCfg("medic.bind_revive")))
    {
        local activeAdrenaline = GetHoldingWeaponByName(player, "weapon_adrenaline");
        local invAdrenaline = GetInventoryItemByName(player, "adrenaline");

        if (activeAdrenaline != null || invAdrenaline != null)
        {
            local adrenalineEnt = (activeAdrenaline != null) ? activeAdrenaline : invAdrenaline;
            local isInHand = (activeAdrenaline != null);
            local adrenDur = GetCfg("medic.adrenaline_duration");
            local reviveHp = GetCfg("medic.revive_hp");

            if (player.IsIncapacitated())
            {
                player.ReviveFromIncap();
                GiveAdrenalineEffect(player, adrenDur, reviveHp);
                adrenalineEnt.Kill();
            }
            else if (isInHand)
            {
                local hitpos = TraceLineAtAim(player, MASK_PLAYERSOLID, GetCfg("medic.revive_dist")).pos;
                if (hitpos != null)
                {
                    local target = null;
                    while ((target = Entities.FindByClassnameWithin(target, "player", hitpos, GetCfg("medic.revive_aim_radius"))) != null)
                    {
                        if (target.IsValid() && target != player && target.IsSurvivor() && !target.IsDead()
                            && target.IsIncapacitated() && !IsSurvivorGrabbed(target))
                        {
                            target.ReviveFromIncap();
                            GiveAdrenalineEffect(target, adrenDur, reviveHp);
                            adrenalineEnt.Kill();
                            break;
                        }
                    }
                }
            }
        }
    }
}