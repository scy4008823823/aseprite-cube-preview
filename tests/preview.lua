local uv = dofile("core/uv.lua")
local renderer = dofile("core/renderer.lua")
local size = 192
local view = { yaw = 0, pitch = 0, zoom = 1, pan_x = 0, pan_y = 0 }
local output = Image(size, size, ColorMode.RGB)
local texture = Image(64, 48, ColorMode.RGB)
local faces = uv.build_faces("Cross", 64, 48)
local angles = { {0,0}, {90,0}, {180,0}, {-90,0}, {0,90}, {0,-90} }

for face_index, rect in ipairs(faces) do
    for y = 0, 15 do
        for x = 0, 15 do
            texture:drawPixel(rect.x + x, rect.y + y, app.pixelColor.rgba(face_index, x, y, 255))
        end
    end
end

for face_index, angle in ipairs(angles) do
    view.yaw, view.pitch = math.rad(angle[1]), math.rad(angle[2])
    local mapping = renderer.build_mapping(view, size, faces, texture.rowStride)
    renderer.render_image(mapping, texture, output)
    assert(output:getPixel(50, 50) == app.pixelColor.rgba(face_index, 0, 0, 255))
    assert(output:getPixel(141, 141) == app.pixelColor.rgba(face_index, 15, 15, 255))
    view.game = true
    local projected = renderer.build_mapping(view, size, faces, texture.rowStride)
    renderer.render_image(projected, texture, output)
    assert(output:getPixel(41, 41) == app.pixelColor.rgba(face_index, 0, 0, 255))
    assert(output:getPixel(150, 150) == app.pixelColor.rgba(face_index, 15, 15, 255))
    view.game = false
end

view.reverse_ew = true
for index = 1, 6 do
    local flip = index == 2 or index == 4
    view.yaw, view.pitch = math.rad(angles[index][1]), math.rad(angles[index][2])
    for _, build in ipairs({ renderer.build_mapping, renderer.build_smooth_mapping }) do
        renderer.render_image(build(view, size, faces, texture.rowStride), texture, output)
        assert(output:getPixel(50, 50) == app.pixelColor.rgba(index, flip and 15 or 0, 0, 255))
        assert(output:getPixel(141, 141) == app.pixelColor.rgba(index, flip and 0 or 15, 15, 255))
    end
    view.game = true
    renderer.render_image(renderer.build_mapping(view, size, faces, texture.rowStride), texture, output)
    assert(output:getPixel(41, 41) == app.pixelColor.rgba(index, flip and 15 or 0, 0, 255))
    assert(output:getPixel(150, 150) == app.pixelColor.rgba(index, flip and 0 or 15, 15, 255))
    view.game = false
end
view.reverse_ew = false
print("PASS east/west horizontal flip without swapping")

local strips = uv.build_faces("Top / Side / Bottom", 48, 16)
assert(strips[5].x == 0 and strips[1].x == 16 and strips[6].x == 32)
assert(uv.build_faces("Repeat", 16, 16)[6].x == 0)
assert(not uv.build_faces("Cross", 63, 48))
local custom = uv.build_faces("Custom", 64, 48, { ["Front"] = faces[1], ["Right"] = Rectangle(60,0,16,16) })
assert(custom[1] and not custom[2])
view.pitch, view.shading = 0.55, true
local mapping
local start_seconds = os.clock()
for step = 1, 60 do
    view.yaw = step * math.pi / 30
    mapping = renderer.build_mapping(view, size, faces, texture.rowStride)
    renderer.render_image(mapping, texture, output)
    for y = 0, size - 1 do
        local filled, past_edge = false, false
        for x = 0, size - 1 do
            if mapping.offsets[y * size + x + 1] then
                assert(not past_edge, "gap in silhouette")
                filled = true
            elseif filled then
                past_edge = true
            end
        end
    end
end

print("rotation including gap checks (ms/frame)", (os.clock() - start_seconds) * 1000 / 60)
start_seconds = os.clock()
for step = 1, 60 do
    renderer.render_image(mapping, texture, output)
end

print("cached render (ms/frame)", (os.clock() - start_seconds) * 1000 / 60)
print("PASS six faces, UV layouts, seams")

for _, dimension in ipairs({ 16, 32, 64, 128, 256 }) do
    local atlas = Image(dimension * 4, dimension * 3, ColorMode.RGB)
    atlas:clear(app.pixelColor.rgba(200, 120, 80, 155))
    local regions = uv.build_faces("Cross", atlas.width, atlas.height)
    view.yaw = 0.6
    mapping = renderer.build_mapping(view, size, regions, atlas.rowStride)
    renderer.render_image(mapping, atlas, output)
    assert(app.pixelColor.rgbaA(output:getPixel(96, 96)) == 155)
end

print("PASS 16-256 px faces and partial opacity")

view.shading = false
texture:clear(app.pixelColor.rgba(210, 80, 22, 255))
for _, dimension in ipairs({ 242, 484, 512, 768, 1024 }) do
    local preview = Image(dimension, dimension, ColorMode.RGB)
    start_seconds = os.clock()
    local smooth = renderer.build_smooth_mapping(view, dimension, faces, texture.rowStride)
    print("mapping ms", dimension, (os.clock() - start_seconds) * 1000)
    start_seconds = os.clock()
    for step = 1, 5 do
        renderer.render_image(smooth, texture, preview)
    end

    print("smooth cached ms/frame", dimension, (os.clock() - start_seconds) * 200)
    local partial = 0
    for pixel in preview:pixels() do
        local alpha = app.pixelColor.rgbaA(pixel())

        if alpha > 0 and alpha < 255 then
            partial = partial + 1
            assert(app.pixelColor.rgbaR(pixel()) == 210, "dark fringe")
        end
    end

    assert(partial > 0 and preview:getPixel(dimension // 2, dimension // 2) == texture:getPixel(0, 0))
end

print("PASS antialiased silhouette, opaque interior and fringe color")

-- Compare the optimized mapping against a full supersampled render.
local function verify_coverage(dimension, grid)
    local atlas = Image(dimension, dimension, ColorMode.RGB)
    local regions = uv.build_faces("Repeat", dimension, dimension)
    for pixel in atlas:pixels() do
        pixel(app.pixelColor.rgba(255, 0, 0, (pixel.x + pixel.y) % 2 * 255))
    end

    local side = 85
    local smooth = renderer.build_smooth_mapping(view, side, regions, atlas.rowStride)
    local reference = renderer.build_mapping(view, side * grid, regions, atlas.rowStride)
    local result = Image(side, side, ColorMode.RGB)
    local full = Image(side * grid, side * grid, ColorMode.RGB)
    renderer.render_image(smooth, atlas, result)
    renderer.render_image(reference, atlas, full)
    for pixel in result:pixels() do
        local sum = 0
        for y = 0, grid - 1 do
            for x = 0, grid - 1 do
                sum = sum + app.pixelColor.rgbaA(full:getPixel(pixel.x * grid + x, pixel.y * grid + y))
            end
        end

        assert(app.pixelColor.rgbaA(pixel()) == math.floor(sum / (grid * grid) + 0.5))
    end
end

verify_coverage(16, 4)
verify_coverage(128, 2)
print("PASS subpixel coverage against full reference")

view.game, view.shading = true, true
view.pitch, view.yaw = math.rad(21), math.rad(28)
mapping = renderer.build_mapping(view, size, faces, texture.rowStride)
local front, right, top = table.unpack(mapping.layers)
assert(front.brightness < right.brightness and right.brightness < top.brightness)
assert(front.opposite.y - front.right.y > front.bottom.y - front.origin.y)
for step = 0, 119 do
    view.yaw, view.pitch = math.rad(step * 3), math.rad(75 * math.sin(step / 10))
    mapping = renderer.build_mapping(view, size, faces, texture.rowStride)
    for y = 0, size - 1 do
        local first_gap = false
        local filled = false
        for x = 1, size do
            if mapping.offsets[y * size + x] then
                assert(not first_gap, "perspective seam")
                filled = true
            elseif filled then
                first_gap = true
            end
        end
    end
end

print("PASS perspective, face lighting and 120 viewing angles")
