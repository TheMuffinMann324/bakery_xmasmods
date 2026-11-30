fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'bakery_xmasmods'
author 'Bakery'
description 'Christmas vehicle decorations - antlers, wreaths, light strings, roof trees and more, placed by hand and saved to the vehicle'
version '1.0.0'

ui_page 'web/dist/index.html'

files {
    'web/dist/*.html',
    'web/dist/assets/*',
    'web/dist/props/*',
}

-- Streamed props share the texture dictionary in stream/bxm_props.ytd.
data_file 'DLC_ITYP_REQUEST' 'stream/bxm_props.ytyp'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/catalog.lua',
    'shared/utils.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/space.lua',
    'client/parts.lua',
    'client/render.lua',
    'client/editor.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/db.lua',
    'server/vehicles.lua',
    'server/editing.lua',
    'server/main.lua',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'kq_link',
}
