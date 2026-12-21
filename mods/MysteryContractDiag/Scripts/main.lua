-- MysteryContractDiag v0.1 - UE4SS (Lua) diagnostic for Species: Unknown
-- Author: Remilulz_91
--
-- Prepares the MysteryContract mod (a contract whose map and modifiers are drawn at random):
--   Ctrl+F1  data    : contract fields, enums, modifier tables, functions
--   Ctrl+F2  boards  : the contracts of the moment, the boards and their widgets
--   Ctrl+F3  marker  : numbered marker in the log
--   Ctrl+F4  watcher : logs every change of every contract, until the mission has loaded
--   Ctrl+F5  hooks   : spies the contract / launch functions (order of the calls)
--
-- Lessons kept from the previous diagnostics:
--   - every key and every loop tick runs inside ExecuteInGameThread;
--   - no UObject kept across frames: path + address, found again before each use;
--   - loops at 500 ms or slower, few hooks, really unregistered when turned OFF.
-- Each long step is announced in the log first: after a crash, the last line tells where.
--
-- READ-ONLY: no property written, no function blocked, no widget created.

local VERSION = "0.1.0"
local MOD = "MysteryContractDiag"

local okCfg, cfg = pcall(require, "config")
if not okCfg or type(cfg) ~= "table" then
    print("[" .. MOD .. "] config.lua failed to load: " .. tostring(cfg) .. "\n")
    return
end

---------------------------------------------------------------------------
-- Log (one timestamped file per game launch, in the mod folder)
---------------------------------------------------------------------------
local function modDir()
    local ok, info = pcall(debug.getinfo, modDir, "S")
    if ok and info and type(info.source) == "string" then
        local src = info.source:gsub("^@", "")
        local scripts = src:match("^(.*)[/\\][^/\\]+$")
        if scripts then return scripts:match("^(.*)[/\\][^/\\]+$") or scripts end
    end
    return "."
end

local LOG_PATH = modDir() .. "\\MysteryContractDiag_" .. os.date("%Y%m%d_%H%M%S") .. ".log"
local logFile = io.open(LOG_PATH, "a")

local function log(fmt, ...)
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

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function safe(f, ...)
    local ok, r = pcall(f, ...)
    if ok then return r end
    return nil
end

local function valid(o)
    if o == nil or type(o) ~= "userdata" then return false end
    return safe(function() return o:IsValid() end) == true
end

local function fullName(o)  return safe(function() return o:GetFullName() end) or "?" end
local function shortName(o) return safe(function() return o:GetFName():ToString() end) or "?" end
local function classOf(o)   return safe(function() return o:GetClass() end) end
local function className(o) return shortName(classOf(o)) end
local function objPath(o)   return (fullName(o):gsub("^%S+%s+", "")) end
local function addr(o)      return safe(function() return o:GetAddress() end) end
local function readProp(o, name) return safe(function() return o[name] end) end
local function fieldClass(p) return safe(function() return p:GetClass():GetFName():ToString() end) or "?" end
local function isBp(name)   return type(name) == "string" and name:sub(-2) == "_C" end

local function matchAny(name, patterns)
    local n = string.lower(name or "")
    for _, p in ipairs(patterns or {}) do
        if safe(function() return n:find(p) end) then return true end
    end
    return false
end

local function oneLine(s) return (s:gsub("[\r\n]+", " / ")) end

-- FText / FString / FName value -> Lua string (nil if it is not one)
local function str(v)
    if type(v) == "string" then return v end
    if type(v) ~= "userdata" then return nil end
    local s = safe(function() return v:ToString() end)
    return type(s) == "string" and s or nil
end

-- a value handed over by a map / array iteration may be wrapped (RemoteUnrealParam)
local function unwrap(v)
    if type(v) ~= "userdata" then return v end
    local r = safe(function() return v:get() end)
    if r ~= nil then return r end
    return v
end

local function entry(o)
    return { path = objPath(o), addr = addr(o) }
end

local function live(e)
    local o = safe(function() return StaticFindObject(e.path) end)
    if not valid(o) then return nil end
    if e.addr ~= nil and addr(o) ~= e.addr then return nil end
    return o
end

local function findAll(cname)
    local out = {}
    for _, a in ipairs(safe(function() return FindAllOf(cname) end) or {}) do
        if valid(a) and not shortName(a):find("Default__", 1, true) then out[#out + 1] = a end
    end
    return out
end

local STOP = { Actor = true, Pawn = true, Character = true, Object = true, UserWidget = true,
               Widget = true, ActorComponent = true, GameStateBase = true, GameModeBase = true }

-- Blueprint levels of an object's class, most derived first: { {cls=, name=}, ... }
local function bpLevels(o)
    local out = {}
    local c = classOf(o)
    local guard = 0
    while valid(c) and guard < 40 do
        local n = shortName(c)
        if STOP[n] then break end
        if isBp(n) then out[#out + 1] = { cls = c, name = n } end
        local cur = c
        c = safe(function() return cur:GetSuperStruct() end)
        guard = guard + 1
    end
    return out
end

local function props(struct)
    local out = {}
    safe(function()
        struct:ForEachProperty(function(p)
            out[#out + 1] = { name = shortName(p), type = fieldClass(p), p = p }
        end)
    end)
    return out
end

local function funcs(cls)
    local out = {}
    safe(function() cls:ForEachFunction(function(f) out[#out + 1] = f end) end)
    return out
end

local function isLocalVar(n)
    return n:find("^CallFunc_") or n:find("^K2Node_") or n:find("^Temp_") or n:find("^LocalVar")
end

local function params(f)
    local out = {}
    for _, p in ipairs(props(f)) do
        if isLocalVar(p.name) then break end
        out[#out + 1] = p
    end
    return out
end

local function fmt(v)
    if v == nil then return "nil" end
    local t = type(v)
    if t == "number" then return v == math.floor(v) and string.format("%d", v) or string.format("%.2f", v) end
    if t ~= "userdata" then return tostring(v) end
    if safe(function() return v.GetFullName ~= nil end) then
        return valid(v) and (shortName(v) .. " <" .. className(v) .. ">") or "None"
    end
    local s = str(v)
    if s then return '"' .. oneLine(s) .. '"' end
    local n = safe(function() return v:GetArrayNum() end)
    if type(n) == "number" then return "TArray[" .. n .. "]" end
    return "<" .. t .. ">"
end

---------------------------------------------------------------------------
-- Player position
---------------------------------------------------------------------------
local function playerPos()
    for _, pc in ipairs(findAll("PlayerController")) do
        if safe(function() return pc:IsLocalController() end) == true then
            local pawn = safe(function() return pc:K2_GetPawn() end)
            local v = valid(pawn) and safe(function() return pawn:K2_GetActorLocation() end) or nil
            local x = v and safe(function() return v.X end)
            if type(x) == "number" then return { x = x, y = v.Y, z = v.Z } end
        end
    end
    return nil
end

local function distance(pos, v)
    local x = v and safe(function() return v.X end)
    if type(x) ~= "number" or not pos then return nil end
    local dx, dy, dz = x - pos.x, v.Y - pos.y, v.Z - pos.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

---------------------------------------------------------------------------
-- Types: struct fields and enums turned into plain Lua tables (no property object is kept)
---------------------------------------------------------------------------
-- "Map_33_0A1B..." -> "Map"
local function niceName(n) return (n:gsub("_%d+_%x+$", "")) end

local function structOf(p) local s = safe(function() return p:GetStruct() end) return valid(s) and s or nil end
local function innerOf(p)  return safe(function() return p:GetInner() end) end
local function enumOf(p)   local e = safe(function() return p:GetEnum() end) return valid(e) and e or nil end

-- value -> name ("0 = Hawking"), display names first (Blueprint enums), internal names otherwise
local function enumLabels(en)
    local internal, shown, out = {}, {}, {}
    safe(function()
        en:ForEachName(function(n, v) internal[v] = str(n) or tostring(n) end)
    end)
    local map = readProp(en, "DisplayNameMap")
    if map ~= nil then
        safe(function()
            map:ForEach(function(k, v) shown[str(unwrap(k)) or "?"] = str(unwrap(v)) end)
        end)
    end
    for v, n in pairs(internal) do
        out[v] = shown[n:match("([^:]+)$") or n] or n
    end
    return out
end

local function typeText(p)
    local t = p.type
    if t == "StructProperty" then local s = structOf(p.p) return "Struct<" .. (s and shortName(s) or "?") .. ">" end
    if t == "ArrayProperty" then
        local i = innerOf(p.p)
        return "Array<" .. (i and typeText({ type = fieldClass(i), p = i }) or "?") .. ">"
    end
    if t == "EnumProperty" or t == "ByteProperty" then
        local e = enumOf(p.p)
        if e then return "Enum<" .. shortName(e) .. ">" end
    end
    return (t:gsub("Property$", ""))
end

-- every field of a struct, nested structs included: { {path=, label=, type=, enum=}, ... }
local function schemaOf(struct, prefix, label, out, depth)
    prefix, label, out, depth = prefix or {}, label or "", out or {}, depth or 0
    for _, p in ipairs(props(struct)) do
        local path = { table.unpack(prefix) }
        path[#path + 1] = p.name
        local l = label .. niceName(p.name)
        local st = p.type == "StructProperty" and structOf(p.p) or nil
        if st and depth < 2 then
            schemaOf(st, path, l .. ".", out, depth + 1)
        else
            local en = (p.type == "EnumProperty" or p.type == "ByteProperty") and enumOf(p.p) or nil
            out[#out + 1] = { path = path, label = l, type = p.type, text = typeText(p),
                              enum = en and enumLabels(en) or nil }
        end
    end
    return out
end

local function readPath(v, path)
    for _, key in ipairs(path) do
        if v == nil then return nil end
        local cur = v
        v = safe(function() return cur[key] end)
    end
    return v
end

local function fieldText(v, f)
    local s = fmt(v)
    if type(v) == "number" and f.enum then s = s .. " (" .. tostring(f.enum[v] or "?") .. ")" end
    return s
end

---------------------------------------------------------------------------
-- Contracts: where the game holds them
---------------------------------------------------------------------------
-- class name -> { {name=, list=bool}, ... }, and the fields of a contract
local slots, contractSchema = {}, nil

local function isContractStruct(p)
    local st = structOf(p)
    if not st or shortName(st) ~= cfg.contractStruct then return false end
    if not contractSchema then contractSchema = schemaOf(st) end
    return true
end

local function slotsOf(o)
    local cn = className(o)
    if slots[cn] then return slots[cn] end
    local out = {}
    for _, l in ipairs(bpLevels(o)) do
        for _, p in ipairs(props(l.cls)) do
            if not isLocalVar(p.name) then
                if p.type == "StructProperty" and isContractStruct(p.p) then
                    out[#out + 1] = { name = p.name, list = false }
                elseif p.type == "ArrayProperty" then
                    local i = innerOf(p.p)
                    if i and fieldClass(i) == "StructProperty" and isContractStruct(i) then
                        out[#out + 1] = { name = p.name, list = true }
                    end
                end
            end
        end
    end
    slots[cn] = out
    return out
end

local function readContract(v)
    local out = {}
    for i, f in ipairs(contractSchema or {}) do out[i] = fieldText(readPath(v, f.path), f) end
    return out
end

-- every contract of an object: { ["Contract"] = {...}, ["generatedContracts[1]"] = {...} }
local function contractsOf(o)
    local out, order = {}, {}
    local function add(key, v)
        if v == nil then return end
        out[key] = readContract(v)
        order[#order + 1] = key
    end
    for _, s in ipairs(slotsOf(o)) do
        local v = readProp(o, s.name)
        if s.list then
            local n = v ~= nil and safe(function() return #v end) or 0
            out[s.name .. " (count)"] = n
            for i = 1, math.min(n, 40) do add(s.name .. "[" .. i .. "]", safe(function() return v[i] end)) end
        else
            add(s.name, v)
        end
    end
    return out, order
end

local function holders()
    local out = {}
    for _, cn in ipairs(cfg.holders) do
        for _, o in ipairs(findAll(cn)) do out[#out + 1] = o end
    end
    return out
end

local function step(name, fn)
    log("-- %s...", name)   -- last line of the log if this step crashes the game
    local t0 = os.clock()
    local ok, err = pcall(fn)
    if not ok then log("ERROR %s: %s", name, tostring(err)) end
    log("   (%s: %.0f ms)", name, (os.clock() - t0) * 1000)
end

---------------------------------------------------------------------------
-- Ctrl+F1 - contract fields, enums, modifier tables, functions
---------------------------------------------------------------------------
local function scanFields()
    for _, o in ipairs(holders()) do
        local list = slotsOf(o)
        for _, s in ipairs(list) do log("  %s.%s%s", className(o), s.name, s.list and "  (list)" or "") end
        if #list == 0 then log("  %s: no contract property", className(o)) end
    end
    if not contractSchema then log("  %s not found: run this scan in the lobby", cfg.contractStruct) return end
    log("  FIELDS of %s: %d", cfg.contractStruct, #contractSchema)
    for _, f in ipairs(contractSchema) do
        log("    %-34s %-28s %s", f.label, f.text, table.concat(f.path, "."))
        if f.enum then
            local vals = {}
            for v, n in pairs(f.enum) do vals[#vals + 1] = { v = v, n = n } end
            table.sort(vals, function(a, b) return a.v < b.v end)
            for _, e in ipairs(vals) do log("        %d = %s", e.v, e.n) end
        end
    end
end

local function scanEnums()
    for _, e in ipairs(findAll("UserDefinedEnum")) do
        if matchAny(shortName(e), cfg.enumPatterns) then
            local vals = {}
            for v, n in pairs(enumLabels(e)) do vals[#vals + 1] = v .. "=" .. oneLine(n) end
            table.sort(vals)
            log("  ENUM %s: %s", shortName(e), table.concat(vals, "  "))
        end
    end
end

local function scanTables()
    for _, dt in ipairs(findAll("DataTable")) do
        local name = shortName(dt)
        if matchAny(name, cfg.tablePatterns) then
            local st = safe(function() return dt:GetRowStruct() end)
            if not valid(st) then st = readProp(dt, "RowStruct") end
            local cols = valid(st) and schemaOf(st) or {}
            log("  TABLE %s  row struct=%s  (%s)", name, valid(st) and shortName(st) or "?", objPath(dt))
            for _, c in ipairs(cols) do log("     column %-26s %-24s %s", c.label, c.text, table.concat(c.path, ".")) end
            local names = safe(function() return dt:GetRowNames() end)
            if type(names) ~= "table" then log("     row names unreadable") names = {} end
            for i, rn in ipairs(names) do
                if i > cfg.maxRows then log("     ... (cut at %d rows)", cfg.maxRows) break end
                rn = str(rn) or tostring(rn)
                local row = safe(function() return dt:FindRow(rn) end)
                local parts = {}
                for _, c in ipairs(row ~= nil and cols or {}) do
                    parts[#parts + 1] = c.label .. "=" .. fieldText(readPath(row, c.path), c)
                end
                log("     ROW %-24s %s", rn, table.concat(parts, " | "))
            end
        end
    end
end

local dumped = {}
local function dumpFunctions(cls, all)
    local cn = shortName(cls)
    if dumped[cn] then return end
    dumped[cn] = true
    log("  FUNCTIONS of %s  (%s)", cn, objPath(cls))
    for _, f in ipairs(funcs(cls)) do
        local fname = shortName(f)
        local hit = matchAny(fname, cfg.words)
        if all or hit then
            local ps = {}
            for _, p in ipairs(params(f)) do ps[#ps + 1] = p.name .. ":" .. typeText(p) end
            log("  %s   %s(%s)", hit and "**" or "  ", fname, table.concat(ps, ", "))
        end
    end
end

local function scanFunctions()
    dumped = {}
    local lib = safe(function() return StaticFindObject(cfg.libraryPath) end)
    if valid(lib) then dumpFunctions(lib, true) else log("  library not loaded: %s", cfg.libraryPath) end
    for _, o in ipairs(holders()) do
        for _, l in ipairs(bpLevels(o)) do dumpFunctions(l.cls, l.name:find("Contract") ~= nil) end
    end
end

local function scanData()
    log("================ DATA SCAN ================")
    local gps = safe(function() return StaticFindObject("/Script/EngineSettings.Default__GeneralProjectSettings") end)
    log("game version: %s", valid(gps) and fmt(readProp(gps, "ProjectVersion")) or "?")
    slots, contractSchema = {}, nil
    step("contract fields", scanFields)
    step("enums", scanEnums)
    step("tables", scanTables)
    step("functions", scanFunctions)
    log("================ DATA SCAN END ================")
end

---------------------------------------------------------------------------
-- Ctrl+F2 - the contracts of the moment and the boards' widgets
---------------------------------------------------------------------------
local function logContract(where, vals)
    log("  CONTRACT %s", where)
    local line = {}
    for i, f in ipairs(contractSchema or {}) do line[#line + 1] = f.label .. "=" .. tostring(vals[i]) end
    log("      %s", table.concat(line, " | "))
end

local function scanContracts()
    local pos = playerPos()
    for _, o in ipairs(holders()) do
        local d = distance(pos, safe(function() return o:K2_GetActorLocation() end))
        log("  HOLDER %s <%s>%s  host=%s  (%s)", shortName(o), className(o),
            d and string.format("  at %.0f m", d / 100) or "",
            tostring(safe(function() return o:HasAuthority() end)), objPath(o))
        local vals, order = contractsOf(o)
        for k, v in pairs(vals) do if type(v) == "number" then log("    %s = %d", k, v) end end
        for _, k in ipairs(order) do logContract(className(o) .. "." .. k, vals[k]) end
    end
end

local VIS = { [0] = "Visible", [1] = "Collapsed", [2] = "Hidden", [3] = "HitTestInvisible",
              [4] = "SelfHitTestInvisible" }

local function wchildren(w)
    local out = {}
    local n = safe(function() return w:GetChildrenCount() end)
    if type(n) == "number" then
        for i = 0, n - 1 do
            local c = safe(function() return w:GetChildAt(i) end)
            if valid(c) then out[#out + 1] = c end
        end
    else
        local tree = readProp(w, "WidgetTree")
        local root = valid(tree) and readProp(tree, "RootWidget") or nil
        if valid(root) then out[1] = root end
    end
    return out
end

local function wtext(w)
    if not className(w):find("Text") then return nil end
    return str(safe(function() return w:GetText() end))
end

local function wvis(w)
    local v = safe(function() return w:GetVisibility() end)
    return type(v) == "number" and (VIS[v] or tostring(v)) or "?"
end

local function walk(w, fn, depth, state)
    depth, state = depth or 0, state or { n = 0 }
    if depth > cfg.treeMaxDepth or state.n >= cfg.treeMaxLines or not valid(w) then return end
    state.n = state.n + 1
    fn(w, depth)
    for _, c in ipairs(wchildren(w)) do walk(c, fn, depth + 1, state) end
end

-- the panels a widget sits in, nearest first: "VerticalBox_3 <VerticalBox> (4 children) < ..."
local function parentsOf(w)
    local out, cur = {}, w
    for _ = 1, 8 do
        local c = cur
        cur = safe(function() return c:GetParent() end)
        if not valid(cur) then break end
        local p = cur
        local n = safe(function() return p:GetChildrenCount() end)
        out[#out + 1] = string.format("%s <%s> (%s)", shortName(cur), className(cur), tostring(n))
    end
    return #out > 0 and table.concat(out, " < ") or "none"
end

local function dumpWidgetClass(o)
    for _, l in ipairs(bpLevels(o)) do
        if not dumped[l.name] then
            for _, p in ipairs(props(l.cls)) do
                if not isLocalVar(p.name) then
                    log("    prop  %-34s %-30s = %s", p.name, typeText(p), fmt(readProp(o, p.name)))
                end
            end
            dumpFunctions(l.cls, true)
        end
    end
end

local function scanWidgets()
    dumped = {}
    local byClass, order = {}, {}
    for _, w in ipairs(findAll("UserWidget")) do
        local cn = className(w)
        if matchAny(cn, cfg.widgetPatterns) and not objPath(w):find("^/Engine/Transient") then
            log("  (template skipped: %s)", objPath(w))
        elseif matchAny(cn, cfg.widgetPatterns) then
            if not byClass[cn] then byClass[cn] = {} order[#order + 1] = cn end
            table.insert(byClass[cn], w)
        end
    end
    if #order == 0 then log("  no contract widget: open a contract board first") end
    table.sort(order)
    for _, cn in ipairs(order) do
        log("  WIDGET CLASS %s: %d instance(s)", cn, #byClass[cn])
        for _, w in ipairs(byClass[cn]) do
            log("    %s  %s  parents: %s", objPath(w), wvis(w), parentsOf(w))
        end
    end
    for _, cn in ipairs(order) do
        local w = byClass[cn][1]
        log("  TREE of %s", cn)
        walk(w, function(x, depth)
            local t = wtext(x)
            log("    %s%s <%s> %s%s", string.rep("  ", depth), shortName(x), className(x), wvis(x),
                t and (' "' .. oneLine(t) .. '"') or "")
        end)
        dumpWidgetClass(w)
    end
end

local function scanBoards()
    log("================ BOARDS SCAN ================")
    step("contracts", scanContracts)
    step("widgets", scanWidgets)
    log("================ BOARDS SCAN END ================")
end

---------------------------------------------------------------------------
-- Ctrl+F4 - watcher: every change of every contract (selection, copy, launch)
---------------------------------------------------------------------------
local watch = { on = false, gen = 0, busy = false, items = {}, nextRefresh = 0 }

local function logChanges(name, old, new)
    for k, v in pairs(new) do
        local o = old[k]
        if type(v) == "number" then
            if o ~= v then log("CHANGE %s.%s: %s -> %d", name, k, tostring(o), v) end
        elseif type(o) ~= "table" then
            logContract("(new) " .. name .. "." .. k, v)
        else
            local diff = {}
            for i, f in ipairs(contractSchema or {}) do
                if o[i] ~= v[i] then diff[#diff + 1] = f.label .. ": " .. tostring(o[i]) .. " -> " .. tostring(v[i]) end
            end
            if #diff > 0 then log("CHANGE %s.%s: %s", name, k, table.concat(diff, " | ")) end
        end
    end
    for k in pairs(old) do if new[k] == nil then log("CHANGE %s.%s: gone", name, k) end end
end

local function watchTick(first)
    local t0 = os.clock()
    if t0 >= watch.nextRefresh then
        watch.nextRefresh = t0 + cfg.refreshSeconds
        for _, o in ipairs(holders()) do
            local e = entry(o)
            local cur = watch.items[e.path]
            if not cur or cur.e.addr ~= e.addr then
                watch.items[e.path] = { e = e, name = className(o) .. "/" .. shortName(o), last = contractsOf(o) }
                if not first then
                    log("WATCH: new holder %s", e.path)
                    for k, v in pairs(watch.items[e.path].last) do
                        if type(v) == "table" then logContract(className(o) .. "." .. k, v) end
                    end
                end
            end
        end
    end
    for path, it in pairs(watch.items) do
        local o = live(it.e)
        if not o then
            log("WATCH: %s is gone (level change?)", it.name)
            watch.items[path] = nil
            watch.nextRefresh = 0
        else
            local now = contractsOf(o)
            logChanges(it.name, it.last, now)
            it.last = now
        end
    end
    local dt = (os.clock() - t0) * 1000
    if dt > 30 then log("SLOW watch tick: %.0f ms", dt) end
end

local function toggleWatch()
    watch.on = not watch.on
    watch.gen = watch.gen + 1
    watch.items, watch.nextRefresh = {}, 0
    if not watch.on then log("WATCH: OFF") return end
    watchTick(true)
    local n = 0
    for _ in pairs(watch.items) do n = n + 1 end
    log("WATCH: ON (%d objects) - only changes are logged", n)
    local gen = watch.gen
    LoopAsync(math.max(500, cfg.watchMs), function()
        if not watch.on or watch.gen ~= gen then return true end
        if not watch.busy then
            watch.busy = true
            ExecuteInGameThread(function()
                if watch.on and watch.gen == gen then
                    local ok, err = pcall(watchTick)
                    if not ok then log("WATCH error: %s", tostring(err)) end
                end
                watch.busy = false
            end)
        end
        return false
    end)
end

---------------------------------------------------------------------------
-- Ctrl+F5 - function spy (log only, really unregistered when OFF)
---------------------------------------------------------------------------
local hooks = { on = false, list = {}, seen = {}, last = {}, counts = {}, lines = {} }
local SIMPLE = { BoolProperty = true, ByteProperty = true, EnumProperty = true, IntProperty = true,
                 FloatProperty = true, DoubleProperty = true, NameProperty = true, StrProperty = true,
                 TextProperty = true, ObjectProperty = true, ClassProperty = true }

local function onCall(label, spec, args)
    hooks.counts[label] = (hooks.counts[label] or 0) + 1
    if not hooks.on or (hooks.lines[label] or 0) >= cfg.hookMaxLines then return end
    local out = {}
    for i, p in ipairs(spec) do
        local a = args[i]
        out[#out + 1] = p.name .. "=" .. (a ~= nil and SIMPLE[p.type]
            and fmt(safe(function() return a:get() end)) or "<" .. p.type .. ">")
    end
    local line = label .. "(" .. table.concat(out, ", ") .. ")"
    local prev, now = hooks.last[label], os.clock()
    if prev and prev.line == line and now - prev.t < cfg.hookDedupSeconds then return end
    hooks.last[label] = { line = line, t = now }
    hooks.lines[label] = (hooks.lines[label] or 0) + 1
    log("CALL %.3f %s", now, line)
    if hooks.lines[label] == cfg.hookMaxLines then log("  (%s: only counted from now on)", label) end
end

local function hookClass(cls)
    local cn = shortName(cls)
    if hooks.seen[cn] then return end
    hooks.seen[cn] = true
    local clsPath = objPath(cls)
    for _, f in ipairs(funcs(cls)) do
        local fname = shortName(f)
        if matchAny(fname, cfg.hookPatterns) and not matchAny(fname, cfg.hookExclude) then
            if #hooks.list >= cfg.maxHooks then log("HOOK - %s:%s not spied (max %d)", cn, fname, cfg.maxHooks)
            else
                local spec, label, path = {}, cn .. ":" .. fname, clsPath .. ":" .. fname
                for i, p in ipairs(params(f)) do spec[i] = { name = p.name, type = p.type } end
                local ok, pre, post = pcall(RegisterHook, path, function(_, ...)
                    local ok2, err = pcall(onCall, label, spec, { ... })
                    if not ok2 then log("HOOK error %s: %s", label, tostring(err)) end
                end)
                if ok then
                    hooks.list[#hooks.list + 1] = { path = path, pre = pre, post = post }
                    log("HOOK + %s", label)
                else log("HOOK x %s: %s", path, tostring(pre)) end
            end
        end
    end
end

local function toggleHooks()
    if hooks.on then
        hooks.on = false
        local n = 0
        for _, h in ipairs(hooks.list) do
            if pcall(UnregisterHook, h.path, h.pre, h.post) then n = n + 1 end
        end
        log("HOOKS: OFF (%d / %d removed)", n, #hooks.list)
        for label, c in pairs(hooks.counts) do log("  %8d  %s", c, label) end
        hooks.list, hooks.seen, hooks.last, hooks.counts, hooks.lines = {}, {}, {}, {}, {}
        return
    end
    local lib = safe(function() return StaticFindObject(cfg.libraryPath) end)
    if valid(lib) then hookClass(lib) end
    for _, o in ipairs(holders()) do
        for _, l in ipairs(bpLevels(o)) do hookClass(l.cls) end
    end
    if #hooks.list == 0 then hooks.seen = {} log("HOOKS: nothing to spy, stays OFF") return end
    hooks.on = true
    log("HOOKS: ON (%d functions, max %d) - turn them OFF as soon as the mission has loaded",
        #hooks.list, cfg.maxHooks)
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
local markerN = 0
local function marker()
    markerN = markerN + 1
    log("######## MARKER %d ########", markerN)
end

local ACTIONS = {
    { "data", scanData }, { "boards", scanBoards }, { "marker", marker },
    { "watch", toggleWatch }, { "hooks", toggleHooks },
}

local prefix = cfg.modifier and (cfg.modifier .. "+") or ""
log("%s v%s loaded (READ-ONLY). Log: %s", MOD, VERSION, LOG_PATH)
for _, a in ipairs(ACTIONS) do
    local name, fn = a[1], a[2]
    local k = Key and Key[cfg.keys[name]]
    local mod = cfg.modifier and ModifierKey and ModifierKey[cfg.modifier]
    local cb = function()
        ExecuteInGameThread(function()
            local ok, err = pcall(fn)
            if not ok then log("ERROR %s: %s", name, tostring(err)) end
        end)
    end
    local ok, err = false, "unknown key"
    if k and mod then ok, err = pcall(RegisterKeyBind, k, { mod }, cb)
    elseif k then ok, err = pcall(RegisterKeyBind, k, cb) end
    log("  %s%s  %s%s", prefix, tostring(cfg.keys[name]), name, ok and "" or ("  NOT BOUND: " .. tostring(err)))
end
