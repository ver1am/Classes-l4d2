const DEBUG_LEVEL_NONE  = 0;
const DEBUG_LEVEL_ERROR = 1;
const DEBUG_LEVEL_WARN  = 2;
const DEBUG_LEVEL_INFO  = 3;
::CURRENT_DEBUG_CLASS <- 0;

// === CONTENTS (для сборки кастомных масок) ===
const CONTENTS_EMPTY            = 0;
const CONTENTS_SOLID            = 1;          // 0x1 (стены, земля, браши)
const CONTENTS_WINDOW           = 2;          // 0x2 (стекло)
const CONTENTS_AUX              = 4;          // 0x4
const CONTENTS_GRATE            = 8;          // 0x8 (решетки, через которые проходит свет/пули)
const CONTENTS_SLIME            = 16;         // 0x10
const CONTENTS_WATER            = 32;         // 0x20
const CONTENTS_BLOCKLOS         = 64;         // 0x40 (блокирует видимость для ботов/ИИ)
const CONTENTS_OPAQUE           = 128;        // 0x80
const CONTENTS_MOVEABLE         = 16384;      // 0x4000 (физ. пропы, двери)
const CONTENTS_PLAYERCLIP       = 65536;      // 0x10000 (невидимые стены для игроков)
const CONTENTS_MONSTERCLIP      = 131072;     // 0x20000 (невидимые стены для зараженных)
const CONTENTS_ORIGIN           = 16777216;   // 0x1000000
const CONTENTS_MONSTER          = 33554432;   // 0x2000000 (игроки и зараженные)
const CONTENTS_DEBRIS           = 67108864;   // 0x4000000 (мелкие обломки, рэгдоллы)
const CONTENTS_DETAIL           = 134217728;  // 0x8000000
const CONTENTS_TRANSLUCENT      = 268435456;  // 0x10000000
const CONTENTS_LADDER           = 536870912;  // 0x20000000 (лестницы)
const CONTENTS_HITBOX           = 1073741824; // 0x40000000 (хитбоксы персонажей)

// === TRACE MASKS ===
const MASK_ALL                  = -1;         // 0xFFFFFFFF (вообще всё)
const MASK_SOLID_ONLY           = 1;          // CONTENTS_SOLID
const MASK_SOLID_AND_GLASS      = 3;          // CONTENTS_SOLID | CONTENTS_WINDOW
const MASK_PHYSICS              = 16395;      // SOLID | WINDOW | GRATE | MOVEABLE (игнорирует игроков/зомби)
const MASK_SOLID                = 33570827;   // SOLID | MOVEABLE | WINDOW | MONSTER | GRATE
const MASK_PLAYERSOLID          = 33636363;   // SOLID | MOVEABLE | PLAYERCLIP | WINDOW | MONSTER | GRATE
const MASK_NPCSOLID             = 33701899;   // SOLID | MOVEABLE | MONSTERCLIP | WINDOW | MONSTER | GRATE
const MASK_WATER                = 16432;      // WATER | MOVEABLE | SLIME
const MASK_OPAQUE               = 16513;      // SOLID | MOVEABLE | OPAQUE
const MASK_VISIBLE              = 24705;      // OPAQUE | IGNORE_NODRAW_OPAQUE (проверка прямой видимости)
const MASK_SHOT_HULL            = 100679691;  // SOLID | MOVEABLE | MONSTER | WINDOW | DEBRIS | GRATE (пули без учета хитбоксов)
const MASK_SHOT                 = 1174421507; // SOLID | MOVEABLE | MONSTER | WINDOW | DEBRIS | HITBOX (стандартный трейс для пуль/лазера)

// === DAMAGE TYPES ===
const DMG_GENERIC               = 0;          // Обычный урон без типа
const DMG_CRUSH                 = 1;          // Раздавливание (физическими объектами/дверьми)
const DMG_BULLET                = 2;          // Пулевой урон
const DMG_SLASH                 = 4;          // Режущий урон (когти, мачете, катана)
const DMG_BURN                  = 8;          // Огонь / горение
const DMG_FIRE                  = 8;          // Алиас для DMG_BURN
const DMG_VEHICLE               = 16;         // Урон от транспорта
const DMG_FALL                  = 32;         // Падение с высоты
const DMG_BLAST                 = 64;         // Взрыв (гранатомет, пайпа, канистра)
const DMG_CLUB                  = 128;        // Дробящий урон (бита, дубинка, приклад)
const DMG_SHOCK                 = 256;        // Электричество
const DMG_SONIC                 = 512;        // Звуковая волна
const DMG_ENERGYBEAM            = 1024;       // Лазер / энергетический луч
const DMG_PREVENT_PHYSICS_FORCE = 2048;       // Урон без отбрасывания физикой
const DMG_NEVERGIB              = 4096;       // Никогда не разрывает на куски
const DMG_ALWAYSGIB             = 8192;       // Всегда разрывает на куски
const DMG_DROWN                 = 16384;      // Утопление
const DMG_PARALYZE              = 32768;      // Паралич
const DMG_NERVEGAS              = 65536;      // Токсин / кислота плевальщицы
const DMG_POISON                = 131072;     // Отравление
const DMG_RADIATION             = 262144;     // Радиация
const DMG_DROWNRECOVER          = 524288;     // Восстановление после утопления
const DMG_ACID                  = 1048576;    // Кислота (Spitter)
const DMG_SLOWBURN              = 2097152;    // Медленное горение
const DMG_REMOVENORAGDOLL       = 4194304;    // Удаляет труп без создания рэгдолла
const DMG_PHYSGUN               = 8388608;    // Гравипушка
const DMG_PLASMA                = 16777216;   // Плазма
const DMG_AIRBOAT               = 33554432;   // Катер
const DMG_DISSOLVE              = 67108864;   // Растворение (как от энергетического шара HL2)
const DMG_BLAST_SURFACE         = 134217728;  // Взрыв по поверхности (не наносит урон под водой)
const DMG_DIRECT                = 268435456;  // Прямой урон (например, прямое попадание снаряда)
const DMG_BUCKSHOT              = 536870912;  // Дробь (дробовики)
const DMG_HEADSHOT              = 1073741824; // Выстрел в голову (L4D2 специфичный флаг)

// === TEAMS & INFECTED ===
const TEAM_SURVIVOR  = 2;
const TEAM_INFECTED  = 3;

const ZCLASS_SMOKER  = 1;
const ZCLASS_BOOMER  = 2;
const ZCLASS_HUNTER  = 3;
const ZCLASS_SPITTER = 4;
const ZCLASS_JOCKEY  = 5;
const ZCLASS_CHARGER = 6;
const ZCLASS_TANK    = 8;

// === WEAPON UPGRADE BITS ===
const UPG_INCENDIARY = 1;
const UPG_EXPLOSIVE  = 2;
const UPG_AMMO_MASK  = 3; // UPG_INCENDIARY | UPG_EXPLOSIVE
const UPG_LASER      = 4;

// === MISC ENGINE CONSTS ===
const DOOR_STATE_CLOSED = 0;
const FL_ONFIRE         = 134217728; // (1 << 27)

// === MATH & FX ===
const DEG_TO_RAD = 0.0174532925;
const RAD_TO_DEG = 57.2957795;

// === ALLOWTAKEDAMAGE PHASES ===
const DMG_PHASE_IMMUNITY   = 10; // Иммунитеты, friendly-fire турелей (return false)
const DMG_PHASE_MULTIPLIER = 20; // Множители урона (Collector, Officer)
const DMG_PHASE_ABSORB     = 30; // Поглощение урона (броня Welder)
const DMG_PHASE_REDIRECT   = 35; // Перенаправление урона (Bodyguard)

const LASER_BEAM_SPRITE     = "sprites/laserbeam.vmt";
const LASER_BEAM_SPRITE_SPR = "sprites/laserbeam.spr";

//#region
const IN_ATTACK     = 1;        // (1 << 0)  ЛКМ (стрельба)
const IN_JUMP       = 2;        // (1 << 1)  Space (прыжок)
const IN_DUCK       = 4;        // (1 << 2)  Ctrl (приседание)
const IN_FORWARD    = 8;        // (1 << 3)  W (вперед)
const IN_BACK       = 16;       // (1 << 4)  S (назад)
const IN_USE        = 32;       // (1 << 5)  E (использовать)
const IN_CANCEL     = 64;       // (1 << 6)  Отмена
const IN_LEFT       = 128;      // (1 << 7)  Поворот влево
const IN_RIGHT      = 256;      // (1 << 8)  Поворот вправо
const IN_MOVELEFT   = 512;      // (1 << 9)  A (шаг влево)
const IN_MOVERIGHT  = 1024;     // (1 << 10) D (шаг вправо)
const IN_ATTACK2    = 2048;     // (1 << 11) ПКМ (приклад / вторичная атака)
const IN_RUN        = 4096;     // (1 << 12) Бег (+run)
const IN_RELOAD     = 8192;     // (1 << 13) R (перезарядка)
const IN_ALT1       = 16384;    // (1 << 14) +alt1
const IN_ALT2       = 32768;    // (1 << 15) +alt2
const IN_SCORE      = 65536;    // (1 << 16) Tab (счет)
const IN_SPEED      = 131072;   // (1 << 17) Shift (медленный шаг)
const IN_WALK       = 262144;   // (1 << 18) Ходьба (+walk)
const IN_ZOOM       = 524288;   // (1 << 19) СКМ (зум снайперки)
const IN_WEAPON1    = 1048576;  // (1 << 20) Сигнал оружия 1
const IN_WEAPON2    = 2097152;  // (1 << 21) Сигнал оружия 2
const IN_BULLRUSH   = 4194304;  // (1 << 22) Рывок
const IN_GRENADE1   = 8388608;  // (1 << 23) +grenade1
const IN_GRENADE2   = 16777216; // (1 << 24) +grenade2
const IN_LOOKSPIN   = 33554432; // (1 << 25) Разворот на 180 (+lookspin)
//#endregion

::HUDStatus <- {
    g_bShowHUD      = false,
    g_nTimerTime    = 0.0,
    g_bTimerDone    = false
}

if (!("ClassesStatus" in getroottable()))
{
    ::ClassesStatus <- {
        survivors      = {},
        fromTransition = false,
        isWipe         = false,
        chapterchoosen = false
    };
}

// if (!("CorePrecachedSounds" in getroottable()))
//     ::CorePrecachedSounds <- {};

// For testing
if (!("CLASSES_DEBUG" in getroottable()))
    ::CLASSES_DEBUG <- false; // Can change classes in match

function DebugLog(msg, level = DEBUG_LEVEL_INFO, prefix = "CORE")
{
    local curLevel = ("CFG" in getroottable() && "core.debug_level" in ::CFG)
        ? ::CFG["core.debug_level"]
        : DEBUG_LEVEL_NONE;

    if (level <= DEBUG_LEVEL_NONE || level > curLevel)
        return;

    local color = (level == DEBUG_LEVEL_ERROR) ? "\x03" : (level == DEBUG_LEVEL_WARN) ? "\x04" : "\x01";
    printl(color + "[" + prefix + "] " + msg);
}
// Использование: DebugLog("Player speed modified", DEBUG_LEVEL_INFO, "SPEED_SYS");

function PackColor(r, g, b)
{
    return r + (g * 256) + (b * 65536);
}