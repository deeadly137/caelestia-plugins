#!/usr/bin/env lua
-- Adds or removes the block in the Caelestia dots' hypr-user.lua that points their clipboard keys at
-- Launcher+. Usage: clipboard_bind.lua add <marker file> <variable>... | remove <marker file>
-- A variable is one of the dots' names for a key, such as kbClipboard.
-- Prints "added" or "removed" when it changed the file. The marker keeps the variables that were added
-- before, so a block or variable the user deleted by hand stays deleted.

local mode, marker = arg[1], arg[2]
local path = os.getenv("HOME") .. "/.config/caelestia/hypr-user.lua"

local first = "-- >>> Launcher+ clipboard key >>>"
local last  = "-- <<< Launcher+ clipboard key <<<"
local block = first .. [[

-- Added by the Launcher+ plugin: the clipboard keys from hypr-vars.lua open its list instead of fuzzel
-- while the plugin is enabled. To undo, turn off "Use the clipboard keys" in the Launcher+ settings, or
-- delete this block.
do
    local file = io.open(os.getenv("HOME") .. "/.config/caelestia/plugins.json")
    local enabled = file and file:read("*a"):match('"enabled"%s*:%s*(%b[])') or ""
    if file then file:close() end

    if enabled:find('"deeadly137/launcherplus"', 1, true) then
        for _, name in ipairs({ @NAMES@ }) do
            local keys = require("variables")[name]
            for _, key in pairs(type(keys) == "table" and keys or { keys }) do
                if type(key) == "string" and key:match("%S") then
                    hl.unbind(key)
                    hl.bind(key, hl.dsp.global("caelestia-plugins:clipboard"))
                end
            end
        end
    end
end
]] .. last .. "\n"

local function read(name)
    local file = io.open(name, "rb")
    if not file then return nil end
    local text = file:read("*a")
    file:close()
    return text
end

-- In place and not through a rename, so a symlinked hypr-user.lua stays a symlink
local function write(name, text)
    local file = assert(io.open(name, "wb"))
    assert(file:write(text))
    assert(file:close())
end

local function save(old, new)
    -- Text that doesn't parse (a `return` at the end of the file, say) would break their config
    assert(load(new, "=hypr-user.lua"))
    write(path .. ".bak-launcherplus", old)
    write(path, new)
end

local text = read(path)
if not text then os.exit(1) end

local from = text:find(first, 1, true)
local to
if from then
    to = select(2, text:find(last, from, true))
    if not to then os.exit(1) end
    if text:sub(to + 1, to + 1) == "\n" then to = to + 1 end
end

if mode == "add" then
    local known = read(marker)
    -- Launcher+ 1.6 only had kbClipboard, and left the marker empty
    if known == "" then known = "kbClipboard" end
    if known and not from then return end

    local names, seen = {}, {}
    local function add(name)
        if not seen[name] then table.insert(names, name) end
        seen[name] = true
    end
    if from then
        local list = text:sub(from, to):match("ipairs%(({.-})%)") or '"kbClipboard"'
        for name in list:gmatch('"([%w_]+)"') do add(name) end
    end
    local before = #names
    for i = 3, #arg do
        if not (known or ""):find("%f[%w]" .. arg[i] .. "%f[%W]") then add(arg[i]) end
    end
    if #names == before then return end

    local quoted = {}
    for _, name in ipairs(names) do table.insert(quoted, '"' .. name .. '"') end
    local new = block:gsub("@NAMES@", table.concat(quoted, ", "))
    if from then
        save(text, text:sub(1, from - 1) .. new .. text:sub(to + 1))
    else
        local gap = (text == "" and "") or (text:sub(-1) == "\n" and "\n") or "\n\n"
        save(text, text .. gap .. new)
    end
    write(marker, (known and known .. " " or "") .. table.concat(names, " "))
    print("added")
elseif mode == "remove" then
    os.remove(marker)
    if not from then return end
    save(text, text:sub(1, from - 1):gsub("\n\n$", "\n") .. text:sub(to + 1))
    print("removed")
end
