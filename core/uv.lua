local uv = {
    faces = { "Front", "Right", "Back", "Left", "Top", "Bottom" },
    layouts = { "Cross", "Repeat", "Top / Side / Bottom", "Custom" }
}

local cross_cells = { {1,1}, {2,1}, {3,1}, {0,1}, {1,0}, {1,2} }

function uv.is_inside(rect, width, height)
    return rect and rect.width > 0 and rect.height > 0
        and rect.x >= 0 and rect.y >= 0
        and rect.x + rect.width <= width and rect.y + rect.height <= height or false
end

function uv.build_faces(layout, width, height, custom_faces)
    local columns, rows = 1, 1

    if layout == "Cross" then
        columns, rows = 4, 3
    elseif layout == "Top / Side / Bottom" then
        columns = 3
    end

    if width % columns ~= 0 or height % rows ~= 0 then
        return nil, columns, rows
    end

    local cell_width, cell_height = width // columns, height // rows
    local faces, assigned = {}, 0
    for face_index, face_name in ipairs(uv.faces) do
        local column, row = 0, 0

        if layout == "Custom" then
            local rect = custom_faces[face_name]

            if uv.is_inside(rect, width, height) then
                faces[face_index] = rect
                assigned = assigned + 1
            end

        else
            if layout == "Cross" then
                column, row = table.unpack(cross_cells[face_index])
            elseif layout == "Top / Side / Bottom" then
                column = ({ ["Top"] = 0, ["Bottom"] = 2 })[face_name] or 1
            end

            faces[face_index] = Rectangle(column * cell_width, row * cell_height, cell_width, cell_height)
        end
    end

    if layout == "Custom" then
        return faces, assigned
    end

    return faces, cell_width, cell_height
end

return uv
