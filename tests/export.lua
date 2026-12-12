local uv = dofile("core/uv.lua")
local exporter = dofile("core/export.lua")
local locale = dofile("ui/languages.lua").get_locale("en")
local atlas = Image(64, 48, ColorMode.RGB)
local faces = uv.build_faces("Cross", 64, 48)
local prefix = app.fs.joinPath(app.fs.currentPath, "切片 test-" .. math.random(1000000, 9999999))

for index, face in ipairs(faces) do
    atlas:drawPixel(face.x, face.y, app.pixelColor.rgba(index, 25, 200, 150))
    atlas:drawPixel(face.x + 15, face.y + 15, app.pixelColor.rgba(255, index, 0, 255))
end

local function verify_slices(scheme, names, reverse_ew)
    local base = prefix .. "-" .. scheme
    local success, message = exporter.export_slices(atlas, faces, base .. ".png", scheme, "", locale, reverse_ew)
    assert(success, message)
    assert(not app.fs.isFile(base .. ".png"))

    for index, suffix in ipairs(names) do
        local path = base .. "_" .. suffix .. ".png"
        local image = Image{ fromFile = path }
        assert(image.width == 16 and image.height == 16)
        local flipped = (suffix == "east" or suffix == "west") and reverse_ew ~= false
        assert(image:getPixel(flipped and 15 or 0, 0) == app.pixelColor.rgba(index, 25, 200, 150))
        assert(image:getPixel(flipped and 0 or 15, 15) == app.pixelColor.rgba(255, index, 0, 255))
        assert(app.pixelColor.rgbaA(image:getPixel(1, 1)) == 0)
        assert(os.remove(path))
    end
end

verify_slices("minecraft_style", { "north", "east", "south", "west", "up", "down" })
verify_slices("minecraft_style", { "north", "east", "south", "west", "up", "down" }, false)
verify_slices("relative", { "front", "right", "back", "left", "up", "down" })
local ok, message = exporter.export_slices(atlas, faces, prefix, "relative", prefix .. "_left.png", locale)
assert(not ok and message == locale.source)
print("PASS 18 PNGs, orientation, transparency and source protection")

local choice = 1
local fail_at_install = false
local test_os = setmetatable({}, { __index = os })
function test_os.rename(source, target)
    if fail_at_install and target == prefix .. "_right.png" and source:match("%.png$") then
        return nil, "interrupted"
    end

    return os.rename(source, target)
end

local test_app = { fs = app.fs, alert = function() return choice end }
local environment = setmetatable({ app = test_app, os = test_os }, { __index = _G })
local retry = assert(loadfile("core/export.lua", "t", environment))()
local previous = Image(2, 2)
local original = prefix .. "_front.png"
assert(previous:saveAs(original))
assert(not retry.export_slices(atlas, faces, prefix, "relative", "", locale))
assert(Image{fromFile=original}.width == 2)
choice, fail_at_install = 2, true
assert(not retry.export_slices(atlas, faces, prefix, "relative", "", locale))
assert(Image{fromFile=original}.width == 2)
assert(not app.fs.isFile(prefix .. "_right.png"))
fail_at_install = false
assert(retry.export_slices(atlas, faces, prefix, "relative", "", locale))
assert(Image{fromFile=original}.width == 16)
for _, suffix in ipairs({ "front", "right", "back", "left", "up", "down" }) do
    assert(os.remove(prefix .. "_" .. suffix .. ".png"))
end

print("PASS cancel, rollback, overwrite and retry")
