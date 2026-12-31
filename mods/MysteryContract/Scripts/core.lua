-- MysteryContract / core.lua - Configuration, logging, helpers.
-- Loaded by main.lua into the mod's shared environment (no "local" at file level for names
-- the other files need).

---------------------------------------------------------------------------
-- Configuration
---------------------------------------------------------------------------
okCfg, cfg = pcall(require, "config")
cfgError = not okCfg and tostring(cfg) or nil
if not okCfg or type(cfg) ~= "table" then cfg = {} end
function default(k, v) if cfg[k] == nil then cfg[k] = v end end
default("enabled", true)
default("minModifiers", 1)
default("maxModifiers", 6)
default("modifiers", {})        -- a modifier missing from the list is drawn like the others
default("randomExtraction", true)
default("randomElimination", true)
default("randomCapture", true)
default("randomDestruction", true)
default("fullRandomContract", true)
default("language", "auto")
default("testOtherMap", false)
default("testNoCapture", false)
default("debugLogs", false)
default("hookRetrySeconds", 3)

---------------------------------------------------------------------------
-- Logging (MysteryContract.log next to the mod, rewritten at every launch)
---------------------------------------------------------------------------
function modDir()
    local ok, info = pcall(debug.getinfo, modDir, "S")
    if ok and info and type(info.source) == "string" then
        local src = info.source:gsub("^@", "")
        local scripts = src:match("^(.*)[/\\][^/\\]+$")
        if scripts then return scripts:match("^(.*)[/\\][^/\\]+$") or scripts end
    end
    return "."
end

LOG_PATH = modDir() .. "\\MysteryContract.log"
logFile = io.open(LOG_PATH, "w")

function log(fmt, ...)
    local msg
    if select("#", ...) > 0 then
        local ok, s = pcall(string.format, fmt, ...)
        msg = ok and s or (tostring(fmt) .. " <format err>")
    else
        msg = tostring(fmt)
    end
    pcall(print, "[" .. MOD .. "] " .. msg .. "\n")
    if logFile then
        pcall(function()
            logFile:write(tostring(os.date("%H:%M:%S")) .. " " .. msg .. "\n")
            logFile:flush()
        end)
    end
end

function dlog(fmt, ...) if cfg.debugLogs then log(fmt, ...) end end

errCount = 0
function logErr(where, err)
    errCount = errCount + 1
    if errCount <= 30 then log("ERROR %s: %s", where, tostring(err)) end
    if errCount == 30 then log("(further errors hidden)") end
end

logged = {}
function logOnce(key, fmt, ...)
    if logged[key] then return end
    logged[key] = true
    log(fmt, ...)
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function safe(f, ...)
    local ok, r = pcall(f, ...)
    if ok then return r end
    return nil
end

function valid(o)
    if o == nil or type(o) ~= "userdata" then return false end
    return safe(function() return o:IsValid() end) == true
end

function shortName(o) return safe(function() return o:GetFName():ToString() end) or "?" end
function className(o) return shortName(safe(function() return o:GetClass() end)) end
function fullName(o) return safe(function() return o:GetFullName() end) end
function readProp(o, name) return safe(function() return o[name] end) end

---------------------------------------------------------------------------
-- Timers, on the game's own thread only
---------------------------------------------------------------------------
-- v0.4.1: ExecuteWithDelay and LoopAsync run their callback on another thread, with the same Lua
-- memory as the hooks. When both ran at the same moment the game crashed (v0.4.0, crash dump:
-- UE4SS.dll, Lua table read, second thread inside the same Lua state). Never use them here.
LATER = {}   -- key -> true: a timer is already waiting for this work

hasTimers = type(ExecuteInGameThreadWithDelay) == "function"

-- fn once, in ms milliseconds; one waiting timer per key. Without the game thread timers (older
-- UE4SS): at the next frame. To be called from a hook (the game's thread).
function later(key, ms, fn)
    if LATER[key] then return end
    LATER[key] = true
    local function run()
        LATER[key] = nil
        local ok, err = pcall(fn)
        if not ok then logErr("later " .. key, err) end
    end
    local ok, err
    if hasTimers then ok, err = pcall(ExecuteInGameThreadWithDelay, ms, run)
    else ok, err = pcall(ExecuteInGameThread, run) end
    if not ok then
        LATER[key] = nil
        logErr("timer " .. key, err)
    end
end
