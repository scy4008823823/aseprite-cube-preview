local importer = {}
local fs = app.fs

-- Only _up and _down can match both naming schemes.
function importer.resolve(filename, suffixes, locale)
    local base, direction = fs.fileName(filename):match("^(.+)_([%a]+)%.[Pp][Nn][Gg]$")
    if not base or not fs.isFile(filename) then
        return nil, locale.bad_face
    end

    local folder = fs.filePath(filename)
    local complete, errors = {}, {}
    for _, scheme in ipairs({ "minecraft_style", "relative" }) do
        local names = suffixes[scheme]
        local selected
        for i, name in ipairs(names) do
            if name == direction:lower() then selected = i end
        end
        if selected then
            local plan = { scheme = scheme, names = names }
            local missing = {}
            for i, name in ipairs(names) do
                local file = base .. "_" .. name .. ".png"
                plan[i] = i == selected and filename or fs.joinPath(folder, file)
                if not fs.isFile(plan[i]) then table.insert(missing, file) end
            end
            if #missing == 0 then
                table.insert(complete, plan)
            else
                local label = scheme == "relative" and locale.relative or scheme
                table.insert(errors, label .. " — " .. table.concat(missing, ", "))
            end
        end
    end
    if #complete == 0 then
        if #errors == 0 then return nil, locale.bad_face end
        return nil, { locale.missing_files, table.unpack(errors) }
    end
    return complete
end

local function load_face(path)
    local image = Image{ fromFile = path }
    if not image or image.colorMode == ColorMode.RGB then return image end

    -- Render indexed PNGs with their own palettes before combining them.
    local source = Sprite{ fromFile = path, oneFrame = true }
    if not source then return nil end
    local ok, result = pcall(function()
        local rgba = Image(source.width, source.height, ColorMode.RGB)
        rgba:drawSprite(source, 1)
        return rgba
    end)
    source:close()
    if ok then return result end
end

-- A new RGB sprite starts with 256 black swatches, independent of its pixels.
local function build_palette(images)
    local colors, seen = {}, {}
    local pc = app.pixelColor
    for _, image in ipairs(images) do
        for pixel in image:pixels() do
            local value = pixel()
            if pc.rgbaA(value) > 0 and not seen[value] then
                seen[value] = true
                colors[#colors + 1] = value
                if #colors == 256 then break end
            end
        end
        if #colors == 256 then break end
    end

    if #colors == 0 then colors[1] = pc.rgba(0, 0, 0, 0) end
    local palette = Palette(#colors)
    for i, value in ipairs(colors) do
        palette:setColor(i - 1, Color{ r = pc.rgbaR(value), g = pc.rgbaG(value),
            b = pc.rgbaB(value), a = pc.rgbaA(value) })
    end
    return palette
end

function importer.assemble(uv, plan, separate, reverse_ew, locale)
    local images, size = {}
    for i, path in ipairs(plan) do
        local ok, image = pcall(load_face, path)
        if not ok or not image then return nil, locale.unreadable:format(fs.fileName(path)) end
        size = size or image.width
        if image.width ~= size or image.height ~= size then
            return nil, locale.bad_size:format(fs.fileName(path), image.width, image.height)
        end
        if plan.scheme == "minecraft_style" and reverse_ew ~= false and (i == 2 or i == 4) then
            image:flip(FlipType.HORIZONTAL)
        end
        images[i] = image
    end

    local width, height = size * 4, size * 3
    local faces = uv.build_faces("Cross", width, height)
    local sprite
    local ok, err = pcall(function()
        sprite = Sprite(width, height, ColorMode.RGB)
        app.transaction(locale.import, function()
            sprite:setPalette(build_palette(images))
            local first = sprite.layers[1]
            local atlas = not separate and Image(width, height, ColorMode.RGB)
            for i, image in ipairs(images) do
                local pos = Point(faces[i].x, faces[i].y)
                if separate then
                    local layer = i == 1 and first or sprite:newLayer()
                    layer.name = plan.names[i]
                    sprite:newCel(layer, 1, image, pos)
                else
                    atlas:drawImage(image, pos)
                end
            end
            if atlas then sprite:newCel(first, 1, atlas) end
        end)
    end)
    if not ok then
        if sprite then sprite:close() end
        return nil, locale.import_failed .. " — " .. tostring(err)
    end
    return sprite
end

function importer.show_dialog(uv, suffixes, locale, preferences)
    local dialog = Dialog{ title = locale.import }
    local imported
    local folder = preferences.import_folder or preferences.export_folder or fs.userDocsPath
    dialog:file{ id = "path", label = locale.pick_face, title = locale.pick_face, open = true,
        entry = true, basepath = folder, filetypes = { "png" } }
    dialog:check{ id = "reverse_ew", text = locale.reverse_ew .. " (minecraft_style)",
        selected = preferences.import_reverse_ew ~= false }
    dialog:check{ id = "separate", text = locale.separate, selected = preferences.import_separate == true }
    dialog:button{ text = locale.import, onclick = function()
        local settings = dialog.data
        local plans, message = importer.resolve(settings.path or "", suffixes, locale)
        if not plans then
            app.alert{ title = locale.import, text = message }
            return
        end
        local choice = 1
        if #plans > 1 then
            choice = app.alert{ title = locale.import, text = locale.ambiguous,
                buttons = { "minecraft_style", locale.relative, locale.cancel } }
            if not plans[choice] then return end
        end
        imported, message = importer.assemble(uv, plans[choice], settings.separate, settings.reverse_ew, locale)
        if not imported then
            app.alert{ title = locale.import, text = message }
            return
        end
        preferences.import_folder = fs.filePath(settings.path)
        preferences.import_reverse_ew = settings.reverse_ew
        preferences.import_separate = settings.separate
        dialog:close()
    end }
    dialog:button{ text = locale.cancel }
    dialog:show()
    return imported
end

return importer
