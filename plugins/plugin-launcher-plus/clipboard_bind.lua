#!/usr/bin/env lua
-- Edits the block in the Caelestia dots' hypr-user.lua that points their clipboard and emoji keys at
-- Launcher+. Usage: clipboard_bind.lua add|remove <marker file> <variable>...
-- A variable is one of the dots' names for a key, such as kbClipboard.
-- Prints "added" or "removed" when it changed the file. The marker keeps the variables that were added
-- before, so a block or variable the user deleted by hand stays deleted.

local mode, marker = arg[1], arg[2]
local path = os.getenv("HOME") .. "/.config/caelestia/hypr-user.lua"

local first = "-- >>> Launcher+ clipboard key >>>"
local last  = "-- <<< Launcher+ clipboard key <<<"
local block = first .. [[

-- Added by the Launcher+ plugin: these keys from hypr-vars.lua open its lists instead of fuzzel while
-- the plugin is enabled. To undo, turn off "Use the clipboard keys" and "Use the emoji key" in the
-- Launcher+ settings, or delete this block.
do
    local file = io.open(os.getenv("HOME") .. "/.config/caelestia/plugins.json")
    local enabled = file and file:read("*a"):match('"enabled"%s*:%s*(%b[])') or ""
    if file then file:close() end

    if enabled:find('"deeadly137/launcherplus"', 1, true) then
        for _, name in ipairs({ @NAMES@ }) do
            local keys = require("variables")[name]
            local list = name == "kbEmoji" and "emoji" or "clipboard"
            for _, key in pairs(type(keys) == "table" and keys or { keys }) do
                if type(key) == "string" and key:match("%S") then
                    hl.unbind(key)
                    hl.bind(key, hl.dsp.global("caelestia-plugins:" .. list))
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

local function names_in(str)
    local names = {}
    for name in str:gmatch("[%w_]+") do
        if not names[name] then
            table.insert(names, name)
            names[name] = true
        end
    end
    return names
end

-- Launcher+ 1.6 only had kbClipboard: no list in the block, and an empty marker
local known = read(marker)
known = names_in(known == "" and "kbClipboard" or known or "")
local current = names_in(from and (text:sub(from, to):match("ipairs%(({.-})%)") or "kbClipboard") or "")
local before = table.concat(current, " ")

if mode == "add" then
    for i = 3, #arg do
        local name = arg[i]
        -- Someone who deleted the block when it only had kbClipboard doesn't want this one either
        local refused = known[name] or (name == "kbClipboardDel" and known.kbClipboard and not from)
        if not refused and not current[name] then
            table.insert(current, name)
            table.insert(known, name)
        end
    end
elseif mode == "remove" then
    local drop = names_in(table.concat(arg, " ", 3))
    local function without(names)
        local rest = {}
        for _, name in ipairs(names) do
            if not drop[name] then table.insert(rest, name) end
        end
        return rest
    end
    current, known = without(current), without(known)
end

if table.concat(current, " ") ~= before then
    if #current == 0 then
        save(text, text:sub(1, from - 1):gsub("\n\n$", "\n") .. text:sub(to + 1))
    else
        local new = block:gsub("@NAMES@", '"' .. table.concat(current, '", "') .. '"')
        if from then
            save(text, text:sub(1, from - 1) .. new .. text:sub(to + 1))
        else
            local gap = (text == "" and "") or (text:sub(-1) == "\n" and "\n") or "\n\n"
            save(text, text .. gap .. new)
        end
    end
    print(mode == "add" and "added" or "removed")
end

if #known > 0 then
    write(marker, table.concat(known, " "))
else
    os.remove(marker)
end
