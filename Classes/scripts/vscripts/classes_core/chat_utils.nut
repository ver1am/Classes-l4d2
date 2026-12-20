local binds = [
    { bit = IN_DUCK,      name = "CTRL" },
    { bit = IN_SPEED,     name = "SHIFT" },
    { bit = IN_WALK,      name = "WALK" },
    { bit = IN_USE,       name = "E" },
    { bit = IN_RELOAD,    name = "R" },
    { bit = IN_JUMP,      name = "SPACE" },
    { bit = IN_ATTACK,    name = "LMB" },
    { bit = IN_ATTACK2,   name = "RMB" },
    { bit = IN_ZOOM,      name = "ZOOM" },
    { bit = IN_SCORE,     name = "TAB" },
    { bit = IN_FORWARD,   name = "W" },
    { bit = IN_BACK,      name = "S" },
    { bit = IN_MOVELEFT,  name = "A" },
    { bit = IN_MOVERIGHT, name = "D" },
    { bit = IN_LEFT,      name = "LEFT" },
    { bit = IN_RIGHT,     name = "RIGHT" },
    { bit = IN_RUN,       name = "RUN" },
    { bit = IN_ALT1,      name = "ALT1" },
    { bit = IN_ALT2,      name = "ALT2" },
    { bit = IN_CANCEL,    name = "CANCEL" },
    { bit = IN_WEAPON1,   name = "WEAPON1" },
    { bit = IN_WEAPON2,   name = "WEAPON2" },
    { bit = IN_BULLRUSH,  name = "BULLRUSH" },
    { bit = IN_GRENADE1,  name = "GRENADE1" },
    { bit = IN_GRENADE2,  name = "GRENADE2" },
    { bit = IN_LOOKSPIN,  name = "LOOKSPIN" }
];

function GetBindsText(mask)
{
    if (mask == null || mask == 0)
        return "";

    local parts = [];
    foreach (item in binds)
    {
        if ((mask & item.bit) != 0)
            parts.append(item.name);
    }

    if (parts.len() == 0)
        return "";

    local result = "\x05[";
    for (local i = 0; i < parts.len(); i++)
    {
        if (i > 0)
            result += " + ";
        result += parts[i];
    }
    result += "]\x01";

    return result;
}

function ClientPrintTeam(teamNum, msg)
{
    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.IsValid() && !IsPlayerABot(p) && NetProps.GetPropInt(p, "m_iTeamNum") == teamNum)
        {
            ClientPrint(p, 3, msg);
        }
    }
}

function FormatChatTemplate(text, vars)
{
    if (vars == null || typeof vars != "table")
        return text;

    foreach (key, val in vars)
    {
        local placeholder = "{" + key + "}";
        local pos = text.find(placeholder);
        if (pos == null)
            continue;

        local valStr = (val != null) ? val.tostring() : "";
        local keyLen = placeholder.len();
        local result = "";
        local start = 0;

        while (pos != null)
        {
            result += text.slice(start, pos) + valStr;
            start = pos + keyLen;
            pos = text.find(placeholder, start);
        }

        text = result + text.slice(start);
    }

    return text;
}

function BotSayTeamAbility(bot, text, vars = null, cooldown = 1.5)
{
    if (bot == null || !bot.IsValid() || !IsPlayerABot(bot))
        return;

    // Обратная совместимость, если 3-м аргументом передали число (cooldown)
    if (typeof vars == "float" || typeof vars == "integer")
    {
        cooldown = vars;
        vars = null;
    }

    if (typeof text == "array")
    {
        if (text.len() == 0)
            return;

        text = text[RandomInt(0, text.len() - 1)];
    }

    if (text == null || text == "")
        return;

    text = FormatChatTemplate(text, vars);

    bot.ValidateScriptScope();
    if (cooldown > 0.0 && !CheckThrottle(bot.GetScriptScope(), "_nextBotChat", cooldown))
        return;

    local cid = GetPlayerClass(bot);
    local item = (cid != null) ? GetMenuItemById(cid) : null;
    local classTag = (item != null) ? (" \x04[" + item.classname + "]\x01") : "";

    local teamNum = NetProps.GetPropInt(bot, "m_iTeamNum");
    local msg = "\x03" + bot.GetPlayerName() + "\x01" + classTag + ": " + text;

    ClientPrintTeam(teamNum, msg);
}

function ClassSay(player,source,text) {
    ClientPrint(player, 3, "\x04[" + source + "]\x01 " + text);
}

function PlaySoundToTeam(teamNum, soundName)
{
    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.IsValid() && !IsPlayerABot(p) && NetProps.GetPropInt(p, "m_iTeamNum") == teamNum)
            EmitSoundOnClient(soundName, p);
    }
}

function NotifyDeny(player, source, msg = null, cooldownKey = null, cooldown = 0.0)
{
    if (player == null || !player.IsValid() || IsPlayerABot(player))
        return;

    EmitSoundOnClient("Player.DenyWeaponSelection", player);

    if (msg == null || msg == "")
        return;

    if (cooldownKey != null && cooldown > 0.0)
    {
        player.ValidateScriptScope();
        if (!CheckThrottle(player.GetScriptScope(), cooldownKey, cooldown))
            return;
    }

    ClassSay(player, source, msg);
}

function NotifyCooldown(player, source, label, remainingSec, cooldownKey = null, throttle = 0.0)
{
    local rem = ceil(remainingSec).tointeger();
    if (rem < 1) rem = 1;
    NotifyDeny(player, source, label + " cooldown: \x05" + rem + "s", cooldownKey, throttle);
}

function NotifyReady(player, source, label, bindMask = null)
{
    if (player == null || !player.IsValid() || IsPlayerABot(player))
        return;

    EmitSoundOnClient("Player.PickupWeapon", player);

    local msg = label + " ready!";
    if (bindMask != null && bindMask != 0)
    {
        local bindText = GetBindsText(bindMask);
        if (bindText != "")
            msg += " " + bindText;
    }

    ClassSay(player, source, msg);
}