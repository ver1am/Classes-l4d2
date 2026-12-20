::WeaponModels <- {
    weapon_rifle           = "models/w_models/weapons/w_rifle_m16a2.mdl",
    weapon_rifle_ak47      = "models/w_models/weapons/w_rifle_ak47.mdl",
    weapon_rifle_desert    = "models/w_models/weapons/w_desert_rifle.mdl",
    weapon_rifle_sg552     = "models/w_models/weapons/w_rifle_sg552.mdl",
    weapon_smg             = "models/w_models/weapons/w_smg_uzi.mdl",
    weapon_smg_silenced    = "models/w_models/weapons/w_smg_a.mdl",
    weapon_smg_mp5         = "models/w_models/weapons/w_smg_mp5.mdl",
    weapon_pumpshotgun     = "models/w_models/weapons/w_shotgun.mdl",
    weapon_shotgun_chrome  = "models/w_models/weapons/w_pumpshotgun_a.mdl",
    weapon_autoshotgun     = "models/w_models/weapons/w_autoshot_m4super.mdl",
    weapon_shotgun_spas    = "models/w_models/weapons/w_shotgun_spas.mdl",
    weapon_hunting_rifle   = "models/w_models/weapons/w_sniper_mini14.mdl",
    weapon_sniper_military = "models/w_models/weapons/w_sniper_military.mdl",
    weapon_sniper_scout    = "models/w_models/weapons/w_sniper_scout.mdl",
    weapon_sniper_awp      = "models/w_models/weapons/w_sniper_awp.mdl"
};

// Для ксс оружий .Single и в начале Weapon_
// Spread is average
// Reload shotguns for shell
::WeaponStats <- {
    weapon_rifle            = { cd = 0.0875, dmg = 33.0, pellets = 1, spread = 1.5, reload = 2.20, isShotgun = false, snd = "Rifle.Fire" },
    weapon_rifle_ak47       = { cd = 0.13, dmg = 58.0, pellets = 1, spread = 2.0, reload = 2.50, isShotgun = false, snd = "Ak47.Fire" },
    weapon_rifle_desert     = { cd = 0.35, burstDelay = 0.075, dmg = 44.0, pellets = 1, spread = 1.2, reload = 3.30, isShotgun = false, snd = "Rifle_Desert.Fire", burst = 3 },
    weapon_rifle_sg552      = { cd = 0.0825, dmg = 33.0, pellets = 1, spread = 1.4, reload = 3.40, isShotgun = false, snd = "Weapon_SG552.Single" },
    weapon_smg              = { cd = 0.0625, dmg = 20.0, pellets = 1, spread = 2.2, reload = 2.27, isShotgun = false, snd = "SMG.Fire" },
    weapon_smg_silenced     = { cd = 0.0625, dmg = 25.0, pellets = 1, spread = 2.0, reload = 2.27, isShotgun = false, snd = "SMG_Silenced.Fire" },
    weapon_smg_mp5          = { cd = 0.075, dmg = 26.0, pellets = 1, spread = 1.8, reload = 3.07, isShotgun = false, snd = "Weapon_MP5Navy.Single" },
    weapon_pumpshotgun      = { cd = 0.875, dmg = 25.0, pellets = 10, spread = 6.5, reload = 0.473, isShotgun = true, snd = "Shotgun.Fire" },
    weapon_shotgun_chrome   = { cd = 0.875, dmg = 31.0, pellets = 8, spread = 5.0, reload = 0.473, isShotgun = true, snd = "Shotgun_Chrome.Fire" },
    weapon_autoshotgun      = { cd = 0.267, dmg = 23.0, pellets = 11, spread = 7.0, reload = 0.396, isShotgun = true, snd = "AutoShotgun.Fire" },
    weapon_shotgun_spas     = { cd = 0.267, dmg = 28.0, pellets = 9, spread = 5.5, reload = 0.396, isShotgun = true, snd = "Shotgun_Spas.Fire" },
    weapon_hunting_rifle    = { cd = 0.25, dmg = 90.0, pellets = 1, spread = 0.3, reload = 3.13, isShotgun = false, snd = "HuntingRifle.Fire" },
    weapon_sniper_military  = { cd = 0.25, dmg = 90.0, pellets = 1, spread = 0.3, reload = 3.30, isShotgun = false, snd = "Sniper_Military.Fire" },
    weapon_sniper_scout     = { cd = 0.90, dmg = 105.0, pellets = 1, spread = 0.1, reload = 2.90, isShotgun = false, snd = "Weapon_Scout.Single" },
    weapon_sniper_awp       = { cd = 1.05, dmg = 115.0, pellets = 1, spread = 0.1, reload = 3.66, isShotgun = false, snd = "Weapon_AWP.Single" }
};

::WeaponReloadSounds <- {
    weapon_smg_silenced = [
        // 2.27
        { time = 0.40, snd = "SMG_Silenced.ClipOut" },
        { time = 1.15, snd = "SMG_Silenced.ClipIn" },
        { time = 1.40, snd = "SMG_Silenced.ClipLocked" },
        { time = 2.0, snd = "SMG_Silenced.SlideForward" }
    ],
    weapon_smg = [
        // 2.27
        { time = 0.40, snd = "SMG.ClipOut" },
        { time = 1.15, snd = "SMG.ClipIn" },
        { time = 1.40, snd = "SMG.ClipLocked" },
        { time = 2.0, snd = "SMG.SlideForward" },
        { time = 2.2, snd = "SMG.SlideBack" }
    ]
};

function GetWeaponMaxReserveAmmo(weapon)
{
    if (weapon == null || !weapon.IsValid()) return 0;

    local cls = weapon.GetClassname();
    local cvar = null;

    if (cls == "weapon_rifle_m60") return 0;
    if (cls.find("rifle") != null && cls != "weapon_hunting_rifle")
        cvar = "ammo_assaultrifle_max";
    else if (cls.find("smg") != null)
        cvar = "ammo_smg_max";
    else if (cls == "weapon_pumpshotgun" || cls == "weapon_shotgun_chrome")
        cvar = "ammo_shotgun_max";
    else if (cls == "weapon_autoshotgun" || cls == "weapon_shotgun_spas")
        cvar = "ammo_autoshotgun_max";
    else if (cls == "weapon_hunting_rifle")
        cvar = "ammo_huntingrifle_max";
    else if (cls.find("sniper") != null)
        cvar = "ammo_sniperrifle_max";
    else if (cls == "weapon_grenade_launcher")
        cvar = "ammo_grenadelauncher_max";

    if (cvar == null) return 0; // пистолеты, M60, милишка

    local val = Convars.GetFloat(cvar);
    return (val != null) ? val.tointeger() : 0;
}

function GetWeaponAmmoData(player, weapon)
{
    if (player == null || !player.IsValid() || weapon == null || !weapon.IsValid())
        return null;

    local ammoType = NetProps.GetPropInt(weapon, "m_iPrimaryAmmoType");
    return {
        wepClass     = weapon.GetClassname(),
        clip         = weapon.Clip1(),
        maxClip      = weapon.GetMaxClip1(),
        ammoType     = ammoType,
        reserve      = (ammoType >= 0) ? NetProps.GetPropIntArray(player, "m_iAmmo", ammoType) : 0,
        reservemax   = GetWeaponMaxReserveAmmo(weapon),
        upgradedAmmo = NetProps.GetPropInt(weapon, "m_nUpgradedPrimaryAmmoLoaded"),
        upgradeBit   = NetProps.GetPropInt(weapon, "m_upgradeBitVec") // 1 = зажигательные, 2 = разрывные, 4 = ЛЦУ
    };
}

function GiveWeaponWithAmmo(player, ammoData, restoreReserve = true)
{
    if (player == null || !player.IsValid() || ammoData == null)
        return null;

    local wepClass = ammoData.wepClass;
    local shortName = (wepClass.find("weapon_") == 0) ? wepClass.slice(7) : wepClass;

    player.GiveItem(shortName);

    local wep = GetInventoryItemInSlot(player, 0);
    if (wep != null && wep.IsValid())
    {
        if ("clip" in ammoData && ammoData.clip != null)
            NetProps.SetPropInt(wep, "m_iClip1", ammoData.clip);

        if ("upgradeBit" in ammoData && ammoData.upgradeBit > 0)
        {
            local upgAmmo = ("upgradedAmmo" in ammoData) ? ammoData.upgradedAmmo : 0;
            local bits = ammoData.upgradeBit;

            if (upgAmmo <= 0)
                bits = bits & ~UPG_AMMO_MASK;

            NetProps.SetPropInt(wep, "m_upgradeBitVec", bits);
            NetProps.SetPropInt(wep, "m_nUpgradedPrimaryAmmoLoaded", upgAmmo > 0 ? upgAmmo : 0);
        }

        if (restoreReserve && "reserve" in ammoData && ammoData.reserve != null)
        {
            local ammoType = NetProps.GetPropInt(wep, "m_iPrimaryAmmoType");
            if (ammoType >= 0)
                NetProps.SetPropIntArray(player, "m_iAmmo", ammoData.reserve, ammoType);
        }
    }

    return wep;
}