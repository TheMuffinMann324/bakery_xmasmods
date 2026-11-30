-- Every decoration in the shop. Add your own by adding an entry with a streamed model.
--
--   id      also the inventory item: 'xmas_' .. id  (override with item = '...')
--   models  one or more looks to pick from. key = model name without 'bxm_' (or set model = 'full_name')
--   align   'surface' (default) sticks flat to whatever it's placed on, 'up' always stands upright
--   light   the model has light overlays: bxm_<key>_l<palette><phase>. phases = how many (1 or 2)
--   fixed   the lights have one set colour (palette 'x'). Its glow is the rgb given here
--   string  the light string tool: drawn point to point over the bodywork
Catalog = {}

Catalog.Categories = {
    { id = 'lights',  label = 'Lights' },
    { id = 'antlers', label = 'Antlers & hats' },
    { id = 'greens',  label = 'Wreaths & greens' },
    { id = 'roof',    label = 'Roof' },
    { id = 'sweets',  label = 'Sweets' },
    { id = 'hang',    label = 'Ornaments' },
    { id = 'bows',    label = 'Bows & gifts' },
    { id = 'snow',    label = 'Snow & signs' },
}

Catalog.Items = {
    { id = 'string',    cat = 'lights', label = 'Light string', price = 120, light = true, phases = 1, string = true, models = { { key = 'string', label = 'String' } } },
    { id = 'bulbs',     cat = 'lights', label = 'Big bulb row', price = 90, light = true, phases = 2, models = { { key = 'bulbs', label = 'Row' } } },
    { id = 'icicles',   cat = 'lights', label = 'Icicle lights', price = 110, light = true, phases = 2, models = { { key = 'icicles', label = 'Icicles' } } },
    { id = 'star_lit',  cat = 'lights', label = 'Light star', price = 130, light = true, phases = 2, models = { { key = 'star_lit', label = 'Star' } } },
    { id = 'flake_lit', cat = 'lights', label = 'Light snowflake', price = 140, light = true, phases = 2, models = { { key = 'flake_lit', label = 'Snowflake' } } },

    { id = 'antlers',     cat = 'antlers', label = 'Reindeer antlers', price = 100, align = 'up', models = { { key = 'antlers', label = 'Large' }, { key = 'antlers_s', label = 'Small' } } },
    { id = 'antlers_lit', cat = 'antlers', label = 'Light-up antlers', price = 180, align = 'up', light = true, phases = 2, models = { { key = 'antlers_lit', label = 'Large' } } },
    { id = 'nose',        cat = 'antlers', label = 'Red nose', price = 40, light = true, phases = 1, fixed = true, rgb = { 255, 40, 25 }, models = { { key = 'nose', label = 'Nose' } } },
    { id = 'hat_santa',   cat = 'antlers', label = 'Santa hat', price = 60, align = 'up', models = { { key = 'hat_santa', label = 'Hat' } } },
    { id = 'hat_elf',     cat = 'antlers', label = 'Elf hat', price = 60, align = 'up', models = { { key = 'hat_elf', label = 'Hat' } } },

    { id = 'wreath',      cat = 'greens', label = 'Wreath', price = 80, models = { { key = 'wreath', label = 'Red' }, { key = 'wreath_gold', label = 'Gold' }, { key = 'wreath_s', label = 'Small' } } },
    { id = 'wreath_lit',  cat = 'greens', label = 'Light-up wreath', price = 150, light = true, phases = 2, models = { { key = 'wreath_lit', label = 'Wreath' } } },
    { id = 'garland',     cat = 'greens', label = 'Garland', price = 70, models = { { key = 'garland', label = 'Garland' } } },
    { id = 'garland_lit', cat = 'greens', label = 'Light-up garland', price = 130, light = true, phases = 2, models = { { key = 'garland_lit', label = 'Garland' } } },
    { id = 'holly',       cat = 'greens', label = 'Holly sprig', price = 15, models = { { key = 'holly', label = 'Holly' } } },
    { id = 'mistletoe',   cat = 'greens', label = 'Mistletoe', price = 20, models = { { key = 'mistletoe', label = 'Mistletoe' } } },
    { id = 'poinsettia',  cat = 'greens', label = 'Poinsettia', price = 20, models = { { key = 'poinsettia', label = 'Poinsettia' } } },

    { id = 'tree_strapped', cat = 'roof', label = 'Strapped tree', price = 250, align = 'up', models = { { key = 'tree_strapped', label = 'Tree' } } },
    { id = 'tree',          cat = 'roof', label = 'Christmas tree', price = 220, align = 'up', light = true, phases = 2, models = { { key = 'tree', label = 'Large' }, { key = 'tree_s', label = 'Small' } } },
    { id = 'tree_snow',     cat = 'roof', label = 'Snowy tree', price = 160, align = 'up', models = { { key = 'tree_snow', label = 'Tree' } } },
    { id = 'sleigh',        cat = 'roof', label = 'Sleigh', price = 350, align = 'up', models = { { key = 'sleigh', label = 'Sleigh' } } },
    { id = 'legs',          cat = 'roof', label = 'Stuck Santa', price = 300, align = 'up', models = { { key = 'legs', label = 'Chimney' } } },
    { id = 'snowman',       cat = 'roof', label = 'Snowman', price = 180, align = 'up', models = { { key = 'snowman', label = 'Snowman' } } },
    { id = 'sack',          cat = 'roof', label = 'Santa\'s sack', price = 120, align = 'up', models = { { key = 'sack', label = 'Sack' } } },
    { id = 'nutcracker',    cat = 'roof', label = 'Nutcracker', price = 140, align = 'up', models = { { key = 'nutcracker', label = 'Nutcracker' } } },

    { id = 'cane',        cat = 'sweets', label = 'Candy cane', price = 15, models = { { key = 'cane', label = 'Single' }, { key = 'canes', label = 'Crossed' } } },
    { id = 'cane_big',    cat = 'sweets', label = 'Giant candy cane', price = 80, align = 'up', models = { { key = 'cane_big', label = 'Giant' } } },
    { id = 'cane_lit',    cat = 'sweets', label = 'Light-up candy cane', price = 120, align = 'up', light = true, phases = 2, models = { { key = 'cane_lit', label = 'Giant' } } },
    { id = 'lollipop',    cat = 'sweets', label = 'Peppermint pop', price = 15, models = { { key = 'lollipop', label = 'Lollipop' } } },
    { id = 'gingerbread', cat = 'sweets', label = 'Gingerbread man', price = 20, models = { { key = 'gingerbread', label = 'Gingerbread' } } },

    { id = 'bauble',   cat = 'hang', label = 'Bauble', price = 10, models = {
        { key = 'bauble_red', label = 'Red' }, { key = 'bauble_gold', label = 'Gold' }, { key = 'bauble_green', label = 'Green' },
        { key = 'bauble_blue', label = 'Blue' }, { key = 'bauble_silver', label = 'Silver' }, { key = 'bauble_pink', label = 'Pink' } } },
    { id = 'baubles',  cat = 'hang', label = 'Bauble cluster', price = 35, models = { { key = 'baubles', label = 'Cluster' } } },
    { id = 'bells',    cat = 'hang', label = 'Bells', price = 35, models = { { key = 'bells', label = 'Bells' } } },
    { id = 'star',     cat = 'hang', label = 'Star', price = 25, models = { { key = 'star_gold', label = 'Gold' }, { key = 'star_silver', label = 'Silver' } } },
    { id = 'flake',    cat = 'hang', label = 'Snowflake', price = 20, models = { { key = 'flake_white', label = 'White' }, { key = 'flake_blue', label = 'Ice' } } },
    { id = 'stocking', cat = 'hang', label = 'Stocking', price = 25, models = { { key = 'stocking', label = 'Felt' }, { key = 'stocking_knit', label = 'Knitted' } } },

    { id = 'bow',     cat = 'bows', label = 'Bow', price = 15, models = { { key = 'bow_red', label = 'Red' }, { key = 'bow_gold', label = 'Gold' }, { key = 'bow_green', label = 'Green' } } },
    { id = 'bow_big', cat = 'bows', label = 'Giant bow', price = 90, models = { { key = 'bow_big_red', label = 'Red' }, { key = 'bow_big_gold', label = 'Gold' }, { key = 'bow_big_green', label = 'Green' } } },
    { id = 'gift',    cat = 'bows', label = 'Present', price = 30, align = 'up', models = { { key = 'gift_red', label = 'Dots' }, { key = 'gift_green', label = 'Stripes' }, { key = 'gift_cream', label = 'Stars' }, { key = 'gift_blue', label = 'Snow' } } },
    { id = 'gifts',   cat = 'bows', label = 'Pile of presents', price = 110, align = 'up', models = { { key = 'gifts', label = 'Pile' } } },

    { id = 'snow',    cat = 'snow', label = 'Snow drift', price = 20, models = { { key = 'snow', label = 'Snow' } } },
    { id = 'scarf',   cat = 'snow', label = 'Knitted scarf', price = 45, models = { { key = 'scarf', label = 'Scarf' } } },
    { id = 'sign',    cat = 'snow', label = 'Sign', price = 50, models = { { key = 'sign_merry', label = 'Merry Christmas' }, { key = 'sign_ho', label = 'Ho ho ho' } } },
}

-- Light colours. id is the letter in the overlay's model name, rgb the glow cast on the car.
Catalog.Palettes = {
    { id = 'm', label = 'Multi',   swatch = { '#ff1a14', '#19ff48', '#2a5cff', '#ffa012' }, rgb = { 255, 140, 60 } },
    { id = 'w', label = 'Warm',    swatch = { '#ffd38a' }, rgb = { 255, 190, 110 } },
    { id = 'i', label = 'Ice',     swatch = { '#a8dcff' }, rgb = { 140, 205, 255 } },
    { id = 'f', label = 'Festive', swatch = { '#ff1a14', '#19ff48' }, rgb = { 255, 90, 60 } },
}

Catalog.Patterns = {
    { id = 'steady',    label = 'Steady' },
    { id = 'alternate', label = 'Alternate' },
    { id = 'twinkle',   label = 'Twinkle' },
    { id = 'chase',     label = 'Chase' },
    { id = 'flash',     label = 'Flash' },
}

-- What a decoration is fixed to. Anything but the body moves with that part when it opens.
Catalog.Anchors = {
    { id = 'body',    label = 'Automatic' },    -- the part it sits on, worked out in client/parts.lua
    { id = 'chassis', label = 'Body' },
    { id = 'bonnet',  label = 'Bonnet',      bone = 'bonnet',       door = 4 },
    { id = 'boot',    label = 'Boot',        bone = 'boot',         door = 5 },
    { id = 'door_fl', label = 'Front left',  bone = 'door_dside_f', door = 0, mirror = 'door_fr' },
    { id = 'door_fr', label = 'Front right', bone = 'door_pside_f', door = 1, mirror = 'door_fl' },
    { id = 'door_rl', label = 'Rear left',   bone = 'door_dside_r', door = 2, mirror = 'door_rr' },
    { id = 'door_rr', label = 'Rear right',  bone = 'door_pside_r', door = 3, mirror = 'door_rl' },
}

Catalog.SegmentLength = 0.32    -- length of the bxm_string model

-- ---------- lookups ----------
Catalog.ByKey, Catalog.ById, Catalog.PaletteById, Catalog.PatternById, Catalog.AnchorById = {}, {}, {}, {}, {}
for _, it in ipairs(Catalog.Items) do
    it.item = it.item or ('xmas_' .. it.id)
    it.align = it.align or 'surface'
    Catalog.ById[it.id] = it
    for _, m in ipairs(it.models) do
        m.model = m.model or ('bxm_' .. m.key)
        Catalog.ByKey[m.key] = { item = it, model = m }
    end
end
for _, p in ipairs(Catalog.Palettes) do Catalog.PaletteById[p.id] = p end
for _, p in ipairs(Catalog.Patterns) do Catalog.PatternById[p.id] = p end
for _, a in ipairs(Catalog.Anchors) do Catalog.AnchorById[a.id] = a end
