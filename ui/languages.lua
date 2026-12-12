-- Add a locale to this list. Keep option arrays in the same order as
-- English. Missing entries inherit the English wording.
local languages = {
    {
        code = "en", name = "English",
        language = "Language", style = "Style", layout = "Layout", background = "Background",
        spin = "Auto Rotate", wireframe = "Wireframe", reset = "Reset View",
        shading = "Shading", checker = "Checkerboard",
        reverse_ew = "Flip East/West Horizontally",
        bind = "Bind Selection", unbind = "Clear Face",
        import = "Import Slices", pick_face = "Any face PNG", separate = "One layer per face",
        bad_face = "Choose a PNG with a direction suffix, e.g. block_north.png.",
        missing_files = "Missing faces", ambiguous = "Both sets are complete. Choose the suffixes to use.",
        bad_size = "All faces must be squares of the same size. Check %s (%d x %d).",
        unreadable = "Cannot load %s", import_failed = "Import failed",
        export = "Export Slices", destination = "Path and base name", scheme = "Suffixes",
        relative = "Relative", cancel = "Cancel", replace = "Replace",
        confirm = "Replace the following files?", missing = "Bind all six faces first.",
        bad_path = "Choose an existing folder and a valid base name.",
        failed = "Export failed", recovery = "Check the export folder for backup files.",
        exported = "Saved six PNGs to", source = "An output would overwrite the open sprite.",
        styles = { "Smooth", "Classic Pixel", "Game Perspective" },
        layouts = { "Cross", "Repeat", "Top / Side / Bottom", "Custom" },
        faces = { "Front", "Right", "Back", "Left", "Top", "Bottom" },
        cross = { "F", "R", "Bk", "L", "T", "B" }, strip = { "T", "S", "B" }, all = "All",
        open = "Open a sprite", select = "Select a region first", outside = "Selection outside canvas",
        invalid = "Use a %d x %d grid", bound = "%d/6 bound", size = "%d x %d px / face",
        region = "%s  %d x %d px"
    },
    {
        code = "zh-CN", name = "简体中文",
        language = "语言", style = "风格", layout = "布局", background = "底色",
        spin = "自动旋转", wireframe = "线框模式", reset = "重置视角",
        shading = "明暗", checker = "棋盘格",
        reverse_ew = "反向东西面",
        bind = "绑定选区", unbind = "清除该面",
        import = "切片导入", pick_face = "任选一面 PNG", separate = "每面独立图层",
        bad_face = "请选择带方向后缀的 PNG，例如 block_north.png。",
        missing_files = "缺少贴图", ambiguous = "找到两套完整贴图，请选择后缀方案。",
        bad_size = "六面须为相同尺寸的正方形，请检查 %s（%d × %d）。",
        unreadable = "无法读取 %s", import_failed = "导入失败",
        export = "切片导出", destination = "路径与基础名称", scheme = "后缀方案",
        relative = "相对位置", cancel = "取消", replace = "覆盖",
        confirm = "是否覆盖以下文件？", missing = "请先绑定全部六个面。",
        bad_path = "请选择已有的文件夹并填写有效的基础名称。",
        failed = "导出失败", recovery = "请检查导出目录中的备份文件。",
        exported = "六张 PNG 已保存至", source = "输出文件与当前打开的画布重名。",
        styles = { "平滑", "经典像素", "游戏透视" },
        layouts = { "十字展开", "单面重复", "顶侧底", "自定义" },
        faces = { "前", "右", "后", "左", "顶", "底" },
        cross = { "前", "右", "后", "左", "顶", "底" }, strip = { "顶", "侧", "底" }, all = "全部",
        open = "请打开画布", select = "请先框选区域", outside = "选区超出画布",
        invalid = "画布需等分为 %d × %d 格", bound = "已绑定 %d/6 面", size = "每面 %d × %d px",
        region = "%s面  %d × %d px"
    }
}

local english = languages[1]
local catalog = { names = {}, styles = english.styles }
for index, locale in ipairs(languages) do
    catalog.names[index] = locale.name

    if locale ~= english then
        setmetatable(locale, { __index = english })
    end
end

function catalog.get_locale(language_code)
    for _, locale in ipairs(languages) do
        if locale.code == language_code or locale.name == language_code then
            return locale
        end
    end
end

function catalog.get_index(options, option)
    for index, value in ipairs(options) do
        if value == option then
            return index
        end
    end
end

return catalog
