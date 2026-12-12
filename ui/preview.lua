local preview = {}
local default_size = 242

local function apply_render_style(view, style)
    view.game = style == "Game Perspective"
    view.classic = style == "Classic Pixel"
end

local function build_view(style)
    local view = { pan_x = 0, pan_y = 0 }
    apply_render_style(view, style)
    view.yaw = math.rad(view.game and 28 or 38)
    view.pitch = math.rad(view.game and 21 or 28)
    view.zoom = view.game and 0.88 or 1

    return view
end

local function build_background()
    local size = default_size
    local checker = Image(size, size, ColorMode.RGB)
    for pixel in checker:pixels() do
        local gray = (pixel.x // 8 + pixel.y // 8) % 2 == 0 and 82 or 99
        pixel(app.pixelColor.rgba(gray, gray, gray, 255))
    end

    return checker
end

local function draw_edges(context, mapping, bounds, classic)
    local scale = bounds.width / mapping.size
    context.antialias = not classic
    context.color = Color{ r = 250, g = 250, b = 250, a = 195 }
    context.strokeWidth = 1
    for _, layer in ipairs(mapping.layers) do
        local origin, right, bottom = layer.origin, layer.right, layer.bottom
        context:beginPath()
        context:moveTo(bounds.x + origin.x * scale, bounds.y + origin.y * scale)
        context:lineTo(bounds.x + right.x * scale, bounds.y + right.y * scale)
        context:lineTo(bounds.x + layer.opposite.x * scale, bounds.y + layer.opposite.y * scale)
        context:lineTo(bounds.x + bottom.x * scale, bounds.y + bottom.y * scale)
        context:closePath()
        context:stroke()
    end
end

-- Translate preferences saved by releases through 1.3.
local legacy_names = {
    ["\u{5341}\u{5b57}\u{5c55}\u{5f00}"] = "Cross",
    ["\u{5355}\u{9762}\u{91cd}\u{590d}"] = "Repeat",
    ["\u{9876}\u{4fa7}\u{5e95}"] = "Top / Side / Bottom",
    ["\u{81ea}\u{5b9a}\u{4e49}"] = "Custom",
    ["\u{6e38}\u{620f}\u{900f}\u{89c6}"] = "Game Perspective",
    ["\u{7ecf}\u{5178}\u{50cf}\u{7d20}"] = "Classic Pixel",
    ["\u{5e73}\u{6ed1}"] = "Smooth"
}

local function draw_layout(context, uv, layout, faces, sprite, highlighted, locale)
    local font = context:measureText("M")
    local cell = math.max(context:measureText(locale.cross[3]).width + 4, font.height + 3)
    local width, height = 4 * cell, 3 * cell

    if layout == "Custom" and sprite then
        local scale = math.min(width / sprite.width, height / sprite.height)
        width = math.max(1, math.floor(sprite.width * scale))
        height = math.max(1, math.floor(sprite.height * scale))
    end

    local left, top = context.width - width - 8, context.height - height - 8
    local guide_bounds = Rectangle(left, top, width, height)
    local alpha = highlighted and 255 or 142
    local function draw_cell(rect, caption)
        context.color = Color{ r = 22, g = 24, b = 30, a = alpha }
        context:fillRect(rect)
        context.color = Color{ r = 245, g = 246, b = 250, a = alpha }
        context:strokeRect(rect)

        if caption then
            local label = context:measureText(caption)
            context:fillText(caption, rect.x + (rect.width - label.width) // 2,
                rect.y + (rect.height - label.height) // 2)
        end
    end

    if layout == "Custom" then
        draw_cell(guide_bounds)

        if sprite and faces then
            for _, rect in pairs(faces) do
                context:strokeRect(Rectangle(left + rect.x * width // sprite.width,
                    top + rect.y * height // sprite.height,
                    math.max(1, rect.width * width // sprite.width),
                    math.max(1, rect.height * height // sprite.height)))
            end
        end

        return guide_bounds
    end

    if layout == "Cross" then
        local regions = uv.build_faces(layout, width, height)
        for face_index, rect in ipairs(regions) do
            local caption = locale.cross[face_index]
            draw_cell(Rectangle(left + rect.x, top + rect.y, cell, cell), caption)
        end

    elseif layout == "Repeat" then
        draw_cell(Rectangle(left + 2 * cell, top + cell, 2 * cell, 2 * cell), locale.all)
    else
        for column, caption in ipairs(locale.strip) do
            draw_cell(Rectangle(left + column * cell, top + 2 * cell, cell, cell), caption)
        end
    end

    return guide_bounds
end

function preview.open_dialog(uv, renderer, preferences, custom_by_sprite, on_close, version, catalog, exporter, importer)
    local locale = catalog.get_locale(preferences.language) or catalog.get_locale("en")
    local face_index, translating = 1, false
    local is_error, show_binding = false, false
    local style = legacy_names[preferences.style] or preferences.style or "Smooth"
    local view = build_view(style)
    view.reverse_ew = preferences.preview_reverse_ew ~= false
    local checker = build_background()
    local output
    local sprite, sprite_id, sprite_listener, site_listener, timer
    local texture, mapping, faces, drag_pos, dialog
    local texture_dirty, layout_dirty = true, true
    local canvas_size = default_size
    local motion_ticks = 0
    local status_text = ""
    local layout = legacy_names[preferences.layout] or preferences.layout or "Cross"
    local spinning = false
    local info_bounds, guide_bounds
    local highlighted = false

    local function detach_sprite()
        if sprite_listener then
            -- A document can already be closed when sitechange arrives.
            pcall(function() sprite.events:off(sprite_listener) end)
            sprite_listener = nil
        end

        sprite, sprite_id = nil, nil
    end

    local function on_dialog_close()
        timer:stop()
        app.events:off(site_listener)
        detach_sprite()
        on_close()
    end

    dialog = Dialog{ title = "Cube Preview v" .. tostring(version), resizeable = true, onclose = on_dialog_close }

    local function show_status(message, invalid, binding)
        is_error, show_binding = invalid == true, binding == true

        if message ~= status_text then
            status_text = message
            dialog:repaint()
        end
    end

    local function on_sprite_change()
        texture_dirty = true
    end

    local function sync_active_sprite()
        local active = app.sprite
        local active_id = active and active.id

        if active_id ~= sprite_id then
            detach_sprite()
            sprite, sprite_id = active, active_id
            texture, mapping, faces = nil, nil, nil
            layout_dirty = true

            if sprite then
                custom_by_sprite[sprite_id] = custom_by_sprite[sprite_id] or {}
                sprite_listener = sprite.events:on("change", on_sprite_change)
            end
        end

        texture_dirty = true
    end

    local function rebuild_texture()
        if not texture or texture.width ~= sprite.width or texture.height ~= sprite.height then
            texture = Image(sprite.width, sprite.height, ColorMode.RGB)
            layout_dirty = true
        end

        texture:clear()
        texture:drawSprite(sprite, app.frame.frameNumber)
    end

    local function on_timer_tick()
        if not sprite or not app.frame then
            if texture_dirty then
                show_status(locale.open)
                dialog:repaint()
                texture_dirty = false
            end

            return
        end

        if spinning then
            view.yaw = view.yaw + 0.018
            mapping = nil
        end

        if motion_ticks > 0 then
            motion_ticks = motion_ticks - 1
        end

        local moving = spinning or motion_ticks > 0
        local max_size = view.game and 512 or 1024
        local render_size = view.classic and 192 or math.min(canvas_size, moving and 256 or max_size)

        if mapping and (output.width ~= render_size or moving ~= mapping.moving) then
            mapping = nil
        end

        if (mapping or not faces) and not texture_dirty and not layout_dirty then
            return
        end

        if texture_dirty then
            rebuild_texture()
            texture_dirty = false
        end

        if layout_dirty then
            local width, height
            faces, width, height = uv.build_faces(layout, sprite.width, sprite.height, custom_by_sprite[sprite_id])

            if not faces then
                show_status(locale.invalid:format(width, height), true)
            elseif layout == "Custom" then
                show_status(locale.bound:format(width), false, true)
            else
                show_status(locale.size:format(width, height))
            end

            layout_dirty = false
            mapping = nil
        end

        if faces then
            if not output or output.width ~= render_size then
                output = Image(render_size, render_size, ColorMode.RGB)
            end

            if not mapping then
                local build_mapping = (moving or view.classic or view.game)
                    and renderer.build_mapping or renderer.build_smooth_mapping
                mapping = build_mapping(view, render_size, faces, texture.rowStride)
                mapping.moving = moving
            end

            renderer.render_image(mapping, texture, output)
        end

        dialog:repaint()
    end

    local function on_canvas_paint(args)
        local context = args.context
        local new_size = math.max(1, math.min(context.width, context.height))

        if canvas_size ~= new_size then
            canvas_size = new_size
            motion_ticks = 5
        end

        local bounds = Rectangle((context.width - canvas_size) // 2,
            (context.height - canvas_size) // 2, canvas_size, canvas_size)
        local settings = dialog.data
        local canvas = Rectangle(0, 0, context.width, context.height)
        context:save()
        context.color = app.theme.color.window_face
        context:fillRect(canvas)
        context.color = settings.background
        context:fillRect(canvas)
        context:restore()

        -- drawImage inherits the current paint alpha, even for opaque textures.
        context.color = Color{ r = 255, g = 255, b = 255, a = 255 }
        context.opacity = 255

        if settings.checker then
            context:drawImage(checker, checker.bounds, canvas)
        end

        if mapping then
            context:drawImage(output, output.bounds, bounds)

            if settings.wireframe then
                draw_edges(context, mapping, bounds, view.classic)
            end
        end

        local caption = status_text

        if layout == "Custom" and faces and show_binding then
            local rect = faces[face_index]

            if rect then
                caption = locale.region:format(locale.faces[face_index], rect.width, rect.height)
            end
        end

        local label = context:measureText(caption)
        info_bounds = Rectangle(6, context.height - label.height - 14, label.width + 12, label.height + 8)
        context.color = Color{ r = 18, g = 20, b = 25, a = 175 }
        context:fillRect(info_bounds)
        context.color = is_error and Color{ r = 232, g = 145, b = 143 } or Color{ r = 245, g = 246, b = 250 }
        context:fillText(caption, info_bounds.x + 6, info_bounds.y + 4)
        guide_bounds = draw_layout(context, uv, layout, faces, sprite, highlighted, locale)
    end

    local function reset_view()
        view = build_view(style)
        view.reverse_ew = dialog.data.reverse_ew
        view.shading = dialog.data.shading
        mapping = nil
    end

    local function on_mouse_down(args)
        if args.button == MouseButton.LEFT or args.button == MouseButton.MIDDLE then
            drag_pos = { x = args.x, y = args.y, pan = args.button == MouseButton.MIDDLE }
        end
    end

    local function on_mouse_move(args)
        if not drag_pos then
            local pos = Point(args.x, args.y)
            local hover = info_bounds and (info_bounds:contains(pos) or guide_bounds:contains(pos))

            if hover ~= highlighted then
                highlighted = hover
                dialog:repaint()
            end

            return
        end

        local dx, dy = args.x - drag_pos.x, args.y - drag_pos.y
        drag_pos.x, drag_pos.y = args.x, args.y
        motion_ticks = 5

        if drag_pos.pan then
            view.pan_x = view.pan_x + dx / canvas_size
            view.pan_y = view.pan_y + dy / canvas_size
        else
            view.yaw = view.yaw - dx * 0.015
            view.pitch = math.max(-math.pi / 2, math.min(math.pi / 2, view.pitch + dy * 0.015))
        end

        mapping = nil
    end

    local function on_mouse_wheel(args)
        motion_ticks = 5
        view.zoom = math.max(0.2, math.min(8, view.zoom * 1.12 ^ (-args.deltaY)))
        mapping = nil
    end

    local function show_custom_controls()
        local custom = layout == "Custom"
        for _, widget_id in ipairs({ "face", "bind", "unbind" }) do
            dialog:modify{ id = widget_id, visible = custom }
        end
    end

    local function on_layout_change()
        if translating then
            return
        end

        layout = uv.layouts[catalog.get_index(locale.layouts, dialog.data.layout)]
        preferences.layout = layout
        layout_dirty = true
        show_custom_controls()
    end

    local function on_bind_selection()
        if not sprite or sprite.selection.isEmpty then
            show_status(locale.select, true)
            return
        end

        local rect = sprite.selection.bounds

        if not uv.is_inside(rect, sprite.width, sprite.height) then
            show_status(locale.outside, true)
            return
        end

        custom_by_sprite[sprite_id][uv.faces[face_index]] = rect
        layout_dirty = true
    end

    local function on_unbind_face()
        if sprite then
            custom_by_sprite[sprite_id][uv.faces[face_index]] = nil
            layout_dirty = true
        end
    end

    local function sync_display_options()
        local settings = dialog.data
        if view.game then
            preferences.game_shading = settings.shading
            preferences.game_wireframe = settings.wireframe
        else
            preferences.shading = settings.shading
            preferences.wireframe = settings.wireframe
        end

        preferences.checker = settings.checker
        preferences.background = settings.background.rgbaPixel
        if view.shading ~= settings.shading then
            view.shading = settings.shading
            mapping = nil
        else
            dialog:repaint()
        end
    end

    local function get_display_options()
        if style == "Game Perspective" then
            return preferences.game_shading ~= false, preferences.game_wireframe == true
        end

        return preferences.shading == true, preferences.wireframe == true
    end

    local function on_style_change()
        if translating then
            return
        end

        style = catalog.styles[catalog.get_index(locale.styles, dialog.data.style)]
        preferences.style = style
        local shading, wireframe = get_display_options()
        dialog:modify{ id = "shading", selected = shading }
        dialog:modify{ id = "wireframe", selected = wireframe }
        apply_render_style(view, style)
        view.shading = shading
        mapping = nil
    end

    local function on_language_change()
        local selected = catalog.get_locale(dialog.data.language)

        if not selected or selected == locale then
            return
        end

        locale = selected
        preferences.language = locale.code
        translating = true
        for _, widget_id in ipairs({ "wireframe", "reset", "checker", "bind", "unbind", "import", "export" }) do
            dialog:modify{ id = widget_id, text = locale[widget_id] }
        end

        dialog:modify{ id = "style", options = locale.styles,
            option = locale.styles[catalog.get_index(catalog.styles, style)] }
        dialog:modify{ id = "layout", options = locale.layouts,
            option = locale.layouts[catalog.get_index(uv.layouts, layout)] }
        dialog:modify{ id = "face", options = locale.faces, option = locale.faces[face_index] }
        translating = false
        layout_dirty, texture_dirty = true, true
        dialog:repaint()
    end

    local function add_margin(width)
        dialog:canvas{ width = width or 3, height = 1, hexpand = false, vexpand = false }
    end

    local function begin_row(left_margin)
        dialog:newrow()
        add_margin(left_margin)
        dialog:samerow()
    end

    local function finish_row()
        dialog:samerow()
        add_margin()
    end

    local function add_caption(widget_id, on_click, width)
        dialog:canvas{
            width = width or 64, height = 14, hexpand = false, vexpand = false,
            onmousedown = on_click,
            onpaint = function(args)
                local context = args.context
                local caption = locale[widget_id]
                local label_size = context:measureText(caption)
                context.color = app.theme.color.text
                context:fillText(caption, 0, (context.height - label_size.height) // 2)
            end
        }
        dialog:samerow()
    end

    local function begin_field(widget_id)
        begin_row()
        add_caption(widget_id)
    end

    -- Native checkboxes size themselves to their text. A fixed caption
    -- column keeps the next checkbox at the same x in both languages.
    local function begin_toggle_row(widget_id, selected, callback, caption_width)
        begin_row()
        dialog:check{ id = widget_id, text = "", selected = selected, hexpand = false, onclick = callback }
        dialog:samerow()
        add_caption(widget_id, function(args)
            if args.button == MouseButton.LEFT then
                dialog:modify{ id = widget_id, selected = not dialog.data[widget_id] }
                callback()
            end
        end, caption_width)
    end

    local initial_wireframe
    view.shading, initial_wireframe = get_display_options()
    begin_field("language")
    dialog:combobox{ id = "language", options = catalog.names, option = locale.name, onchange = on_language_change }
    finish_row()

    begin_row()
    dialog:canvas{
        id = "cube", width = default_size, height = default_size, autoscaling = false,
        onpaint = on_canvas_paint, onmousedown = on_mouse_down, onmousemove = on_mouse_move,
        onmouseup = function() drag_pos = nil end, onwheel = on_mouse_wheel, ondblclick = reset_view
    }
    finish_row()

    begin_toggle_row("spin", false, function() spinning = dialog.data.spin end)
    dialog:check{ id = "wireframe", text = locale.wireframe, selected = initial_wireframe,
        onclick = sync_display_options }
    dialog:samerow()
    dialog:button{ id = "reset", text = locale.reset, onclick = reset_view }
    finish_row()

    begin_toggle_row("shading", view.shading, sync_display_options)
    dialog:check{ id = "checker", text = locale.checker, selected = preferences.checker ~= false,
        onclick = sync_display_options }
    finish_row()

    begin_toggle_row("reverse_ew", view.reverse_ew, function()
        view.reverse_ew = dialog.data.reverse_ew
        preferences.preview_reverse_ew = view.reverse_ew
        mapping = nil
    end, 180)
    finish_row()

    begin_field("style")
    dialog:combobox{ id = "style", options = locale.styles,
        option = locale.styles[catalog.get_index(catalog.styles, style)], onchange = on_style_change }
    finish_row()
    begin_field("layout")
    dialog:combobox{ id = "layout", options = locale.layouts,
        option = locale.layouts[catalog.get_index(uv.layouts, layout)], onchange = on_layout_change }
    finish_row()

    begin_row()
    dialog:combobox{ id = "face", options = locale.faces, option = locale.faces[face_index],
        onchange = function()
            if not translating then
                face_index = catalog.get_index(locale.faces, dialog.data.face) or 1
                layout_dirty = true
            end
        end }
    dialog:samerow()
    dialog:button{ id = "bind", text = locale.bind, onclick = on_bind_selection }
    dialog:button{ id = "unbind", text = locale.unbind, onclick = on_unbind_face }
    finish_row()

    begin_field("background")
    dialog:color{ id = "background",
        color = Color(preferences.background or app.pixelColor.rgba(52, 55, 63, 255)),
        onchange = sync_display_options }
    finish_row()
    dialog:newrow()
    dialog:canvas{ width = 1, height = 2, vexpand = false }
    -- Compensate for the inset on the rounded button border.
    begin_row(2)
    dialog:button{ id = "import", text = locale.import, onclick = function()
        if importer.show_dialog(uv, exporter.suffixes, locale, preferences) then
            dialog:modify{ id = "layout", option = locale.layouts[1] }
            on_layout_change()
            sync_active_sprite()
        end
    end }
    dialog:samerow()
    dialog:button{ id = "export", text = locale.export, onclick = function()
        if not app.sprite or not app.frame then
            app.alert(locale.open)
            return
        end

        exporter.show_dialog(uv, layout, custom_by_sprite[app.sprite.id] or {}, locale, preferences)
    end }
    finish_row()
    dialog:newrow()
    dialog:canvas{ width = 1, height = 4, vexpand = false }
    show_custom_controls()
    timer = Timer{ interval = 0.02, ontick = on_timer_tick }
    site_listener = app.events:on("sitechange", sync_active_sprite)
    sync_active_sprite()
    dialog:show{ wait = false }
    timer:start()
    return dialog
end

return preview
