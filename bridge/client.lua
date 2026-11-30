-- ============================================================
-- CLIENT BRIDGE
-- Notifications go through kq_link, with ox_lib as the fallback. Edit to swap them.
-- ============================================================
Bridge = {}

local kq = exports.kq_link

-- kind: 'info' | 'success' | 'error' | 'warning'
function Bridge.notify(message, kind)
    if not message or message == '' then return end
    local ok = pcall(function() kq:Notify(message, kind or 'info') end)
    if not ok then
        lib.notify({ description = message, type = kind == 'info' and 'inform' or kind or 'inform' })
    end
end

RegisterNetEvent('bakery_xmasmods:client:notify', function(message, kind)
    if source == 65535 then Bridge.notify(message, kind) end
end)
