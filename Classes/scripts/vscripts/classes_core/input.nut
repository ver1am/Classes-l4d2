::PrevPlayerButtons <- {};
function IsBindPressed(cur, pressed, mask)
{
    return ((cur & mask) == mask) && ((pressed & mask) != 0);
}

function IsBindReleased(cur, released, mask)
{
    return (((cur | released) & mask) == mask) && ((released & mask) != 0);
}
function RefreshPlayersButtons()
{
    foreach (cid, surv in ::ClassSurvivorCache)
    {
        if (surv == null || !surv.IsValid() || IsPlayerABot(surv))
            continue;

        local uid = surv.GetPlayerUserId();
        local cur = surv.GetButtonMask();
        local prev = (uid in ::PrevPlayerButtons) ? ::PrevPlayerButtons[uid] : cur;

        if (cur != prev)
        {
            local pressed = cur & ~prev;
            local released = prev & ~cur;

            if (pressed != 0)
            {
                RunClassEvent("OnButtonPressed", {
                    player  = surv,
                    pressed = pressed,
                    cur     = cur
                }, cid);
            }

            if (released != 0)
            {
                RunClassEvent("OnButtonReleased", {
                    player   = surv,
                    released = released,
                    cur      = cur
                }, cid);
            }
        }
        ::PrevPlayerButtons[uid] <- cur;
    }
}