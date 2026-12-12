local importer = dofile("core/import.lua")
local exporter = dofile("core/export.lua")
local uv = dofile("core/uv.lua")
local locale = dofile("ui/languages.lua").get_locale("en")
local suffixes = exporter.suffixes
local prefix = app.fs.joinPath(app.fs.currentPath, "test_block_" .. math.random(10000000,99999999))
local paths = {}
local function path(name)
    local file = prefix .. "_" .. name .. ".png"
    paths[file] = true
    return file
end

local function roundtrip(size, scheme, flip)
    local atlas = Image(size * 4, size * 3, ColorMode.RGB)
    local faces = uv.build_faces("Cross", atlas.width, atlas.height)
    for i, rect in ipairs(faces) do
        path(suffixes[scheme][i])
        atlas:drawPixel(rect.x, rect.y, app.pixelColor.rgba(i, 125, 40, 144))
        atlas:drawPixel(rect.x + size - 1, rect.y + 1, app.pixelColor.rgba(255, 128, i, 255))
    end
    assert(exporter.export_slices(atlas, faces, prefix .. ".png", scheme, "", locale, flip))
    for _, name in ipairs(suffixes[scheme]) do
        local plans = assert(importer.resolve(path(name), suffixes, locale))
        assert(#plans == 1 and plans[1].scheme == scheme)
    end
    local plans = importer.resolve(path("up"), suffixes, locale)
    for _, separate in ipairs({false, true}) do
        local sprite = assert(importer.assemble(uv, plans[1], separate, flip, locale))
        assert(sprite.width == atlas.width and sprite.height == atlas.height)
        assert(#sprite.layers == (separate and 6 or 1))
        local palette = sprite.palettes[1]
        assert(#palette == 12, "expected only the twelve painted colors")
        local swatches = {}
        for i = 0, #palette - 1 do swatches[palette:getColor(i).rgbaPixel] = true end
        for i = 1, 6 do
            assert(swatches[app.pixelColor.rgba(i, 125, 40, 144)])
            assert(swatches[app.pixelColor.rgba(255, 128, i, 255)])
        end
        local result = Image(sprite)
        assert(result.bytes == atlas.bytes, "roundtrip mismatch " .. scheme .. tostring(separate))
        sprite:close()
    end
    for file in pairs(paths) do assert(os.remove(file)) end
    paths = {}
end

local function run()
    roundtrip(16, "minecraft_style")
    roundtrip(32, "minecraft_style", false)
    roundtrip(16, "relative", true)
    local tile = Image(16,16,ColorMode.RGB)
    assert(tile:saveAs(path("up")))
    local plans, message = importer.resolve(path("up"), suffixes, locale)
    assert(not plans and message[1] == locale.missing_files)
    for _, names in pairs(suffixes) do
        for _, name in ipairs(names) do assert(tile:saveAs(path(name))) end
    end
    assert(#importer.resolve(path("down"), suffixes, locale) == 2)
    plans = importer.resolve(path("west"), suffixes, locale)
    assert(#plans == 1 and plans[1].scheme == "minecraft_style")
    local blank = assert(importer.assemble(uv, plans[1], false, true, locale))
    assert(#blank.palettes[1] == 1 and blank.palettes[1]:getColor(0).alpha == 0)
    blank:close()
    local indexed = Sprite(16,16,ColorMode.INDEXED)
    indexed.palettes[1]:setColor(1, Color{r=79, g=16, b=206})
    indexed.cels[1].image:drawPixel(1, 2, 1)
    indexed:saveCopyAs(path("north"))
    indexed:close()
    local count_before = #app.sprites
    local mixed = assert(importer.assemble(uv, plans[1], false, true, locale))
    assert(Image(mixed):getPixel(17, 18) == app.pixelColor.rgba(79,16,206,255))
    mixed:close()
    assert(#app.sprites == count_before)
    assert(Image(32,16):saveAs(path("south")))
    local count = #app.sprites
    local sprite, error_text = importer.assemble(uv, plans[1], false, true, locale)
    assert(not sprite and error_text:find("south") and #app.sprites == count)
    assert(not importer.resolve("", suffixes, locale))
    print("PASS import, both schemes, all six entry points, merged/split RGBA roundtrips, missing/ambiguous/invalid inputs")
end

local ok, err = pcall(run)
for file in pairs(paths) do
    if app.fs.isFile(file) then os.remove(file) end
end
assert(ok, err)
