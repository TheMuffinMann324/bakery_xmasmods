-- Database tables are created on start.
DB = {}

function DB.init()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `xmasmods_vehicles` (
            `plate` VARCHAR(16) NOT NULL,
            `model` BIGINT NOT NULL,
            `lights` TINYINT NOT NULL DEFAULT 1,
            `data` LONGTEXT NOT NULL,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`plate`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `xmasmods_presets` (
            `id` INT NOT NULL AUTO_INCREMENT,
            `owner` VARCHAR(64) NOT NULL,
            `name` VARCHAR(40) NOT NULL,
            `model` BIGINT NOT NULL,
            `data` LONGTEXT NOT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `owner` (`owner`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    ]])
end

local function decode(text)
    local ok, data = pcall(json.decode, text)
    return ok and type(data) == 'table' and data or nil
end

function DB.loadVehicles()
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT plate, model, lights, data FROM xmasmods_vehicles') or {}) do
        local data = decode(r.data)
        if data then
            out[r.plate] = { model = tonumber(r.model), lights = r.lights == 1 or r.lights == true, list = data }
        end
    end
    return out
end

function DB.saveVehicle(plate, rec)
    return MySQL.query.await([[
        INSERT INTO xmasmods_vehicles (plate, model, lights, data) VALUES (?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE model = VALUES(model), lights = VALUES(lights), data = VALUES(data)
    ]], { plate, rec.model, rec.lights and 1 or 0, json.encode(rec.list) })
end

function DB.setLights(plate, on)
    MySQL.query('UPDATE xmasmods_vehicles SET lights = ? WHERE plate = ?', { on and 1 or 0, plate })
end

function DB.deleteVehicle(plate)
    return MySQL.query.await('DELETE FROM xmasmods_vehicles WHERE plate = ?', { plate })
end

function DB.presets(owner)
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT id, name, model, data FROM xmasmods_presets WHERE owner = ? ORDER BY id', { owner }) or {}) do
        local data = decode(r.data)
        if data then out[#out + 1] = { id = r.id, name = r.name, model = tonumber(r.model), list = data } end
    end
    return out
end

function DB.countPresets(owner)
    return tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM xmasmods_presets WHERE owner = ?', { owner })) or 0
end

function DB.addPreset(owner, name, model, list)
    return MySQL.insert.await('INSERT INTO xmasmods_presets (owner, name, model, data) VALUES (?, ?, ?, ?)', { owner, name, model, json.encode(list) })
end

function DB.deletePreset(owner, id)
    return MySQL.query.await('DELETE FROM xmasmods_presets WHERE id = ? AND owner = ?', { id, owner })
end
