RegisterConfig("core.hud_items_per_col",   9);
RegisterConfig("core.hud_timer_col",       0);

::BuildMenuChunk <- function(startIdx, endIdx)
{
    if (startIdx >= ::MenuItems.len())
        return "";

    if (endIdx >= ::MenuItems.len())
        endIdx = ::MenuItems.len() - 1;

    local str = "";
    for (local i = startIdx; i <= endIdx; i++)
    {
        if (::MenuItems[i].visible)
            str += ::MenuItems[i].id.tostring() + ". " + ::MenuItems[i].classname + "\n";
        else
            str += " \n";
    }
    return str;
}

::GetHUDColumnText <- function(colIdx)
{
    local itemsPerCol = ::ClassesScope.GetCfg("core.hud_items_per_col");
    if (itemsPerCol < 1) itemsPerCol = 1;

    local total = ::MenuItems.len();
    local startIdx = colIdx * itemsPerCol;

    if (!::HUDStatus.g_bShowHUD || total <= startIdx)
        return "";

    local text = ::BuildMenuChunk(startIdx, startIdx + itemsPerCol - 1);

    local activeCols = ceil(total.tofloat() / itemsPerCol).tointeger();
    local cfgTimerCol = ::ClassesScope.GetCfg("core.hud_timer_col");
    local timerCol = (cfgTimerCol >= 0 && cfgTimerCol < activeCols) ? cfgTimerCol : 0;

    if (colIdx == timerCol && !::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime != 0)
    {
        local rem = ceil(::ClassesScope.GetCfg("core.hud_time") - (Time() - ::HUDStatus.g_nTimerTime)).tointeger();
        if (rem < 0) rem = 0;
        text += rem;
    }

    return text;
}

function GetHUDText1() { return GetHUDColumnText(0); }
function GetHUDText2() { return GetHUDColumnText(1); }
function GetHUDText3() { return GetHUDColumnText(2); }

HUDTable <-
{
    Fields =
    {
        menu_1 =
        {
            slot = HUD_FAR_LEFT,
            datafunc = GetHUDText1,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        },
        menu_2 =
        {
            slot = HUD_LEFT_TOP,
            datafunc = GetHUDText2,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        },
        menu_3 =
        {
            slot = HUD_LEFT_BOT,
            datafunc = GetHUDText3,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        }
    }
}

function HUDTimerfunc()
{
    if (!::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime != 0.0 && (Time() - ::HUDStatus.g_nTimerTime) >= GetCfg("core.hud_time"))
    {
        EndHUDTimer();
    }
}