::SpeedRequests <- {}; // [userid] = { [source] = mult }
function ApplyBestPlayerSpeed(player)
{
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

    local uid = player.GetPlayerUserId();
    local finalSpeed = 1.0;

    if (uid in ::SpeedRequests)
    {
        foreach (src, mult in ::SpeedRequests[uid])
            finalSpeed *= mult;
    }

    if (fabs(NetProps.GetPropFloat(player, "m_flLaggedMovementValue") - finalSpeed) > 0.001)
        NetProps.SetPropFloat(player, "m_flLaggedMovementValue", finalSpeed);
}

function RequestPlayerSpeed(player, source, mult)
{
    if (player == null || !player.IsValid()) return;
    local uid = player.GetPlayerUserId();

    if (!(uid in ::SpeedRequests))
        ::SpeedRequests[uid] <- {};

    if (!(source in ::SpeedRequests[uid]) || fabs(::SpeedRequests[uid][source] - mult) > 0.001)
    {
        ::SpeedRequests[uid][source] <- mult;
        ApplyBestPlayerSpeed(player);
    }
}

function ReleasePlayerSpeed(player, source)
{
    if (player == null || !player.IsValid()) return;
    local uid = player.GetPlayerUserId();

    if (uid in ::SpeedRequests && source in ::SpeedRequests[uid])
    {
        delete ::SpeedRequests[uid][source];
        if (::SpeedRequests[uid].len() == 0)
            delete ::SpeedRequests[uid];
        ApplyBestPlayerSpeed(player);
    }
}