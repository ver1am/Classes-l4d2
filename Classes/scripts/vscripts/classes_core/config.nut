if (!("CFG" in getroottable()))          ::CFG <- {};
if (!("CFG_DEFAULTS" in getroottable())) ::CFG_DEFAULTS <- {};
if (!("CFG_BINDS" in getroottable()))    ::CFG_BINDS <- {};

local CFG_BIND_ALIASES = {
    ctrl = IN_DUCK, duck = IN_DUCK,
    e = IN_USE, use = IN_USE,
    r = IN_RELOAD, reload = IN_RELOAD,
    zoom = IN_ZOOM, mmb = IN_ZOOM,
    shift = IN_SPEED, speed = IN_SPEED,
    walk = IN_WALK,
    space = IN_JUMP, jump = IN_JUMP,
    lmb = IN_ATTACK, attack = IN_ATTACK,
    rmb = IN_ATTACK2, attack2 = IN_ATTACK2,
    tab = IN_SCORE, score = IN_SCORE,
    w = IN_FORWARD, s = IN_BACK, a = IN_MOVELEFT, d = IN_MOVERIGHT,
    left = IN_LEFT, right = IN_RIGHT, run = IN_RUN,
    alt1 = IN_ALT1, alt2 = IN_ALT2, cancel = IN_CANCEL,
    weapon1 = IN_WEAPON1, weapon2 = IN_WEAPON2,
    bullrush = IN_BULLRUSH, grenade1 = IN_GRENADE1, grenade2 = IN_GRENADE2,
    lookspin = IN_LOOKSPIN
};

local CFG_BIND_NAMES = [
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

const CFG_FILE_NAME = "classes_l4d2_config.cfg";

function RegisterConfig(key, defaultVal)
{
    ::CFG_DEFAULTS[key] <- defaultVal;
    if (!(key in ::CFG))
        ::CFG[key] <- defaultVal;
}

function RegisterBind(key, defaultMask)
{
    ::CFG_BINDS[key] <- true;
    RegisterConfig(key, defaultMask);
}

function GetCfg(key)
{
    return (key in ::CFG) ? ::CFG[key] : ::CFG_DEFAULTS[key];
}

function FormatBindPlain(mask)
{
    if (mask == null || mask == 0)
        return "NONE";

    local parts = [];
    foreach (item in CFG_BIND_NAMES)
    {
        if ((mask & item.bit) != 0)
            parts.append(item.name);
    }

    if (parts.len() == 0)
        return mask.tostring();

    local res = "";
    for (local i = 0; i < parts.len(); i++)
    {
        if (i > 0) res += "+";
        res += parts[i];
    }
    return res;
}

function FormatCfgValue(key, val)
{
    if (key in ::CFG_BINDS)
        return FormatBindPlain(val);

    return (val != null) ? val.tostring() : "null";
}

function ParseBindMask(text)
{
    if (text == null)
        return null;

    local clean = strip(text.tolower());
    if (clean == "")
        return null;
    if (clean == "none" || clean == "0")
        return 0;

    local mask = 0;
    foreach (part in split(clean, "+"))
    {
        part = strip(part);
        if (part == "")
            continue;
        if (part in CFG_BIND_ALIASES)
            mask = mask | CFG_BIND_ALIASES[part];
        else
            return null;
    }

    return (mask != 0) ? mask : null;
}

function SaveConfig()
{
    SaveTable("ClassesConfig", ::CFG);
}

function ApplySavedConfigTable(saved)
{
    local applied = 0;
    foreach (k, v in saved)
    {
        if (!(k in ::CFG_DEFAULTS))
            continue;

        local dt = typeof ::CFG_DEFAULTS[k];
        local vt = typeof v;
        if (vt == dt)
        {
            ::CFG[k] <- v;
            applied++;
        }
        else if (dt == "float" && vt == "integer")
        {
            ::CFG[k] <- v.tofloat();
            applied++;
        }
        else if (dt == "integer" && vt == "float")
        {
            ::CFG[k] <- v.tointeger();
            applied++;
        }
    }
    return applied;
}

function LoadConfig()
{
    local saved = {};
    RestoreTable("ClassesConfig", saved);
    return ApplySavedConfigTable(saved);
}

function SetCfgFromString(key, rawVal, autoSave = true)
{
    if (!(key in ::CFG_DEFAULTS))
        return { ok = false, err = "Unknown key: " + key };

    local def = ::CFG_DEFAULTS[key];
    local t = typeof def;
    local clean = strip(rawVal.tostring());
    local parsed = null;

    try
    {
        if (key in ::CFG_BINDS)
        {
            parsed = ParseBindMask(clean);
            if (parsed == null)
                parsed = clean.tointeger();
        }
        else if (t == "integer")
        {
            parsed = clean.tointeger();
        }
        else if (t == "float")
        {
            parsed = clean.tofloat();
        }
        else if (t == "bool")
        {
            local s = clean.tolower();
            if (s == "1" || s == "true" || s == "on")       parsed = true;
            else if (s == "0" || s == "false" || s == "off") parsed = false;
            else return { ok = false, err = "Expected bool (0/1/on/off)" };
        }
        else
        {
            parsed = clean;
        }
    }
    catch (e)
    {
        return { ok = false, err = "Invalid value for type " + t };
    }

    ::CFG[key] <- parsed;
    if (autoSave)
        SaveConfig();

    return { ok = true, key = key, val = parsed };
}

function ResetCfg(prefix = "")
{
    local count = 0;
    foreach (k, def in ::CFG_DEFAULTS)
    {
        if (prefix == "" || k.find(prefix) == 0)
        {
            ::CFG[k] <- def;
            count++;
        }
    }
    SaveConfig();
    return count;
}

function SaveConfigToFile()
{
    local keys = [];
    foreach (k, _ in ::CFG_DEFAULTS)
        keys.append(k);
    keys.sort();

    local out = "# Classes L4D2 config\n";
    foreach (k in keys)
        out += k + "=" + FormatCfgValue(k, GetCfg(k)) + "\n";

    StringToFile(CFG_FILE_NAME, out);
    return keys.len();
}

function LoadConfigFromFile()
{
    local raw = FileToString(CFG_FILE_NAME);
    if (raw == null || raw == "")
        return 0;

    local loaded = 0;
    foreach (line in split(raw, "\n"))
    {
        line = strip(line);
        if (line == "" || line.slice(0, 1) == "#")
            continue;

        local eq = line.find("=");
        if (eq == null)
            continue;

        local k = strip(line.slice(0, eq));
        local v = strip(line.slice(eq + 1));
        if (k in ::CFG_DEFAULTS)
        {
            local res = SetCfgFromString(k, v, false);
            if (res.ok)
                loaded++;
        }
    }

    if (loaded > 0)
        SaveConfig();

    return loaded;
}