local renderer = {}

-- Each row lists the top-left, top-right and bottom-left corners,
-- then the normal axis and sign. X points right, Y down, Z toward the viewer.
local face_axes = {
    {5, 6, 7, 3,  1, 8}, {6, 2, 8, 1,  1, 4}, {2, 1, 4, 3, -1, 3},
    {1, 5, 3, 1, -1, 7}, {1, 2, 5, 2, -1, 6}, {7, 8, 3, 2,  1, 4}
}
local game_light = { 0.61, 0.79, 0.61, 0.79, 1, 0.5 }

local function build_projection(view, size)
    local sy, cy = math.sin(view.yaw), math.cos(view.yaw)
    local sp, cp = math.sin(view.pitch), math.cos(view.pitch)
    local scale = size * 0.265 * view.zoom
    local perspective = view.game and 0.115 or 0
    local corners = {}
    for corner_index = 0, 7 do
        local x = ((corner_index & 1) * 2 - 1) * scale
        local y = ((corner_index & 2) - 1) * scale
        local z = ((corner_index & 4) / 2 - 1) * scale
        local rotated_z = sy * x + cy * z
        local inverse_depth = 1 / (1 - perspective * (cp * rotated_z - sp * y) / scale)
        corners[corner_index + 1] = {
            x = size / 2 + view.pan_x * size + (cy * x - sy * z) * inverse_depth,
            y = size / 2 + view.pan_y * size + (cp * y + sp * rotated_z) * inverse_depth,
            inverse_depth = inverse_depth
        }
    end

    return corners, { sy * cp, -sp, cy * cp }, perspective
end

-- Orthographic UV coordinates vary linearly across a pixel. Only pixels
-- touching a texel or face boundary need the full subpixel grid.
local function build_sampler(mapping, width, height, stride, start_byte, pixel_step, du, dv, row_u, row_v)
    local grid = mapping.grid
    local radius = (grid - 1) / (2 * grid)
    local margin_u = radius * (math.abs(du) + math.abs(row_u))
    local margin_v = radius * (math.abs(dv) + math.abs(row_v))
    local delta_u, delta_v = {}, {}
    for y = 0, grid - 1 do
        for x = 0, grid - 1 do
            local dx, dy = x / grid - radius, y / grid - radius
            delta_u[#delta_u + 1] = dx * du + dy * row_u
            delta_v[#delta_v + 1] = dx * dv + dy * row_v
        end
    end

    local offsets, floor = mapping.offsets, math.floor
    return function(screen_index, u, v)
        if u < -margin_u or u > width + margin_u or v < -margin_v or v > height + margin_v then
            return
        end

        local col, row = floor(u - margin_u), floor(v - margin_v)

        if col >= 0 and row >= 0 and col < width and row < height
            and u + margin_u < col + 1 and v + margin_v < row + 1 then
            offsets[screen_index] = start_byte + row * stride + col * pixel_step
            return
        end

        local samples = offsets[screen_index]
        for sample_index = 1, #delta_u do
            local x, y = u + delta_u[sample_index], v + delta_v[sample_index]

            if x >= -1e-9 and x <= width + 1e-9 and y >= -1e-9 and y <= height + 1e-9 then
                if type(samples) ~= "table" then
                    samples = {}
                    offsets[screen_index] = samples
                end

                col = math.min(width - 1, math.max(0, floor(x)))
                row = math.min(height - 1, math.max(0, floor(y)))
                samples[sample_index] = start_byte + row * stride + col * pixel_step
            end
        end
    end
end

-- Invert each projected face once. Cache source byte offsets by screen pixel.
local function map_face(mapping, rect, stride, origin, right, bottom, opposite, brightness, mirror)
    local ux, uy = right.x - origin.x, right.y - origin.y
    local vx, vy = bottom.x - origin.x, bottom.y - origin.y
    local determinant = ux * vy - uy * vx
    local du, dv = vy / determinant, -uy / determinant
    local size = mapping.size
    local left = math.max(0, math.floor(math.min(origin.x, right.x, bottom.x, opposite.x)))
    local last_x = math.min(size - 1, math.ceil(math.max(origin.x, right.x, bottom.x, opposite.x)))
    local top = math.max(0, math.floor(math.min(origin.y, right.y, bottom.y, opposite.y)))
    local last_y = math.min(size - 1, math.ceil(math.max(origin.y, right.y, bottom.y, opposite.y)))
    local offsets = mapping.offsets
    local width, height = rect.width, rect.height
    -- The two low bits identify the visible face for per-face shading.
    local start_byte = rect.y * stride + rect.x * 4 + #mapping.layers
    -- Read mirrored rows from the right edge, keeping the face and its lighting intact.
    local pixel_step = mirror and -4 or 4
    if mirror then
        start_byte = start_byte + (width - 1) * 4
    end
    local floor, min, max = math.floor, math.min, math.max
    -- Interpolate u/w, v/w and 1/w across the projected plane.
    local w0, w1, w2 = origin.inverse_depth, right.inverse_depth, bottom.inverse_depth
    local depth_step = du * (w1 - w0) + dv * (w2 - w0)
    local u_step, v_step = du * w1, dv * w2
    local sample_pixel

    if mapping.grid then
        sample_pixel = build_sampler(mapping, width, height, stride, start_byte, pixel_step,
            du * width, dv * height, -vx * width / determinant, ux * height / determinant)
    end

    for y = top, last_y do
        local dy = y + 0.5 - origin.y
        local u = (left + 0.5 - origin.x) * du - dy * vx / determinant
        local v = (left + 0.5 - origin.x) * dv + dy * ux / determinant
        local depth = w0 + u * (w1 - w0) + v * (w2 - w0)
        u, v = u * w1, v * w2
        local screen_index = y * size + left + 1
        for x = left, last_x do
            if sample_pixel then
                sample_pixel(screen_index, u * width, v * height)
            elseif depth > 0 and u >= -1e-9 and u <= depth + 1e-9 and v >= -1e-9 and v <= depth + 1e-9 then
                local source_x = max(0, min(width - 1, floor(u * width / depth)))
                local source_y = max(0, min(height - 1, floor(v * height / depth)))
                offsets[screen_index] = start_byte + source_y * stride + source_x * pixel_step
            end

            u, v, depth = u + u_step, v + v_step, depth + depth_step
            screen_index = screen_index + 1
        end
    end

    mapping.layers[#mapping.layers + 1] = {
        origin = origin, right = right, bottom = bottom, brightness = brightness,
        rect = rect, opposite = opposite
    }
end

function renderer.build_mapping(view, size, faces, stride, grid)
    local corners, depth, perspective = build_projection(view, size)
    local mapping = { size = size, offsets = {}, layers = {}, grid = grid }
    for face_index, axes in ipairs(face_axes) do
        local facing = depth[axes[4]] * axes[5]
        local rect = faces[face_index]

        if facing > perspective + 1e-7 then
            local light = view.game and game_light[face_index] or (0.58 + 0.42 * facing)
            local brightness = view.shading and light or 1
            map_face(mapping, rect or Rectangle(0, 0, 1, 1), stride,
                corners[axes[1]], corners[axes[2]], corners[axes[3]], corners[axes[6]], brightness,
                view.reverse_ew and (face_index == 2 or face_index == 4))
            mapping.layers[#mapping.layers].assigned = rect ~= nil
        end
    end

    return mapping
end

-- Group repeated texels into runs and count subpixel coverage once per view.
local function build_runs(mapping)
    local offsets = mapping.offsets
    local runs, lengths = {}, {}
    local previous, count = nil, 0
    for pixel_index = 1, mapping.size * mapping.size do
        local sample = offsets[pixel_index] or false

        if sample == previous then
            lengths[count] = lengths[count] + 1
        else
            count = count + 1
            previous = sample
            lengths[count] = 1

            if type(sample) == "table" then
                local weights = {}
                for _, offset in pairs(sample) do
                    weights[offset] = (weights[offset] or 0) + 1
                end

                runs[count] = weights
            else
                runs[count] = sample
            end
        end
    end

    mapping.offsets = nil
    mapping.runs, mapping.lengths = runs, lengths
end

function renderer.build_smooth_mapping(view, size, faces, stride)
    local grid = 4
    for _, rect in pairs(faces) do
        if math.max(rect.width, rect.height) > 64 then
            grid = 2
            break
        end
    end

    local mapping = renderer.build_mapping(view, size, faces, stride, grid)
    build_runs(mapping)
    return mapping
end

local function build_color(source_bytes, sample, layer)
    if not layer.assigned then
        return string.char(110, 116, 125, 160)
    end

    local offset = (sample & ~3) + 1
    local light = layer.brightness

    if light == 1 then
        return source_bytes:sub(offset, offset + 3)
    end

    local red, green, blue, alpha = source_bytes:byte(offset, offset + 3)
    return string.char(math.floor(red * light), math.floor(green * light),
        math.floor(blue * light), alpha)
end

local function blend_samples(samples, colors, sample_count)
    local red, green, blue, alpha = 0, 0, 0, 0
    for offset, weight in pairs(samples) do
        local r, g, b, a = colors[offset]:byte(1, 4)
        a = a * weight
        red, green, blue = red + r * a, green + g * a, blue + b * a
        alpha = alpha + a
    end

    if alpha == 0 then
        return colors[false]
    end

    return string.char(math.floor(red / alpha + 0.5), math.floor(green / alpha + 0.5),
        math.floor(blue / alpha + 0.5), (alpha + sample_count // 2) // sample_count)
end

function renderer.render_image(mapping, texture, output)
    local source_bytes = texture.bytes
    local offsets, layers = mapping.offsets, mapping.layers
    local colors = setmetatable({ [false] = string.char(0, 0, 0, 0) }, {
        __index = function(palette, sample)
            if type(sample) == "table" then
                return blend_samples(sample, palette, mapping.grid * mapping.grid)
            end

            local color = build_color(source_bytes, sample, layers[(sample & 3) + 1])
            palette[sample] = color
            return color
        end
    })
    local pixels = {}
    local size = mapping.size
    if mapping.runs then
        local lengths = mapping.lengths
        for run_index, sample in ipairs(mapping.runs) do
            local color = colors[sample]
            local length = lengths[run_index]
            pixels[run_index] = length == 1 and color or color:rep(length)
        end
    else
        for screen_index = 1, size * size do
            pixels[screen_index] = colors[offsets[screen_index] or false]
        end
    end

    output.bytes = table.concat(pixels)
end

return renderer
