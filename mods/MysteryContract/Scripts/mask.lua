-- MysteryContract / mask.lua - What the lobby's boards show of our two contracts.
-- Mystery contract: the objective, the danger level and the respawn tickets stay visible (to choose the
-- equipment). Full random contract ("total" in this file): they are "???" too.
--
-- Its contract holds a map (the one of the contract it was copied from) but the real one is drawn
-- at departure: the boards show "Mystery contract" and "???" instead. Display only, each screen is
-- changed right after the game has filled it, and given back for an ordinary contract: the game
-- uses the same page for every contract.
-- Nothing is hidden on arrival: the shuttle's screen shows the drawn contract.

TEXTS = {
    title = { "Mystery contract", "Mission aléatoire" },
    totalTitle = { "100% random contract", "Mission 100 % aléatoire" },
    unknown = { "???", "???" },
    modifiers = { "Modifiers: ???", "Modificateurs : ???" },
    briefing = { "Objective, danger level and respawn tickets will be known on arrival.",
        "L'objectif, le danger et les tickets de résurrection seront connus à l'arrivée." },
    place = { "The location will be known on arrival.", "Le lieu sera connu à l'arrivée." },
}
CARD_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_ContractCard.WBP_ContractCard_C"
DETAIL_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_DetailPage.WBP_Contract_DetailPage_C"
RECAP_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_RecapPage.WBP_Contract_RecapPage_C"
MAPPAGE_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_MapDetailsPage.WBP_Contract_MapDetailsPage_C"
BRIEF_PATH = "/Game/Blueprints/UI/UMG_ObjectiveList.UMG_ObjectiveList_C"
V_HIDDEN = 2

-- what the game had put, to give it back: texts it does not write again itself, colours of the
-- pictures, visibility of the hidden parts
MASK = { texts = {}, colours = {}, seen = {} }

---------------------------------------------------------------------------
-- Language: { English, French } pairs
---------------------------------------------------------------------------
lang = "en"

-- sample: a text the game shows in its own language (the contract's objective)
function detectLanguage(sample)
    local new = nil
    if cfg.language == "en" or cfg.language == "fr" then new = cfg.language
    elseif sample == TEXTS.unknown[1] then return   -- already hidden: language known
    else
        local t = (sample or ""):lower()
        if t:find("^extraire") or t:find("^tuer") or t:find("^capturer") or t:find("^d.-truire") then new = "fr"
        elseif t:find("^extract") or t:find("^kill") or t:find("^capture ") or t:find("^destroy") then new = "en"
        else
            local lib = safe(function() return StaticFindObject("/Script/Engine.Default__KismetInternationalizationLibrary") end)
            local c = valid(lib) and safe(function() return lib:GetCurrentLanguage() end) or nil
            if c ~= nil and type(c) ~= "string" then c = safe(function() return c:ToString() end) end
            new = type(c) == "string" and c:lower():sub(1, 2) == "fr" and "fr" or "en"
        end
    end
    if new ~= lang then lang = new log("LANGUAGE: %s", lang) end
end

function L(pair) return lang == "fr" and pair[2] or pair[1] end

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
-- never keep a widget across frames: path + address, found again before each use
function entry(o)
    local fn = fullName(o)
    return fn and { path = (fn:gsub("^%S+%s+", "")), addr = safe(function() return o:GetAddress() end) } or nil
end

function live(e)
    local o = e and safe(function() return StaticFindObject(e.path) end) or nil
    if not valid(o) or safe(function() return o:GetAddress() end) ~= e.addr then return nil end
    return o
end

function textOf(w)
    local t = valid(w) and safe(function() return w:GetText():ToString() end) or nil
    return type(t) == "string" and t or nil
end

-- true when the block shows t
function setText(w, t)
    if not valid(w) then return false end
    if textOf(w) ~= t then pcall(function() w:SetText(FText(t)) end) end
    return textOf(w) == t
end

function setVisibility(w, v)
    if not valid(w) then return false end
    if safe(function() return w:GetVisibility() end) ~= v then pcall(function() w:SetVisibility(v) end) end
    return safe(function() return w:GetVisibility() end) == v
end

-- hidden (its place is kept), or as the game had it
function hideIf(w, hide)
    if not valid(w) then return false end
    local key, cur = fullName(w), safe(function() return w:GetVisibility() end)
    if hide then
        if cur ~= V_HIDDEN then MASK.seen[key] = cur end
        return setVisibility(w, V_HIDDEN)
    end
    if MASK.seen[key] then
        if cur == V_HIDDEN then setVisibility(w, MASK.seen[key]) end
        MASK.seen[key] = nil
    end
    return true
end

-- A picture made black, or as the game had it. v0.3 removed the pictures: the light background of
-- the game's frames showed instead.
function darkIf(w, dark)
    if not valid(w) then return false end
    local key = fullName(w)
    local function colour()
        local c = readProp(w, "ColorAndOpacity")
        return c ~= nil and { R = readProp(c, "R"), G = readProp(c, "G"), B = readProp(c, "B"), A = readProp(c, "A") } or {}
    end
    local function black(c) return c.R == 0 and c.G == 0 and c.B == 0 end
    local cur = colour()
    if dark then
        if black(cur) then return true end
        if type(cur.R) == "number" then MASK.colours[key] = cur end
        pcall(function() w:SetColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 }) end)
        return black(colour())
    end
    if MASK.colours[key] then
        if black(cur) then pcall(function() w:SetColorAndOpacity(MASK.colours[key]) end) end
        MASK.colours[key] = nil
    end
    return true
end

-- full random: the danger level can be read in the bounty
function dressBounty(w, total)
    if not total then return openBounty(w) end
    local t = textOf(w)
    if not t then return false end
    if t:find("???", 1, true) then return true end
    local new, n = t:gsub("%d[%d%s]*%d%+?", "???", 1)
    return n == 1 and setText(w, new)
end

-- "3750 $" -> "3750+ $": the drawn modifiers can only raise it
function openBounty(w)
    local t = textOf(w)
    if not t then return false end
    if t:find("+", 1, true) then return true end
    local new, n = t:gsub("^(.*%d)", "%1+", 1)
    return n == 1 and setText(w, new)
end

-- a title the game writes once: our text for the mystery contract, its own one otherwise
function titleOf(total) return L(total and TEXTS.totalTitle or TEXTS.title) end

function isOurTitle(t)
    for _, pair in ipairs({ TEXTS.title, TEXTS.totalTitle }) do
        if t == pair[1] or t == pair[2] then return true end
    end
    return false
end

function swapTitle(page, name, mystery, total)
    local w = readProp(page, name)
    if not valid(w) then return end
    local key, cur = fullName(w), textOf(w)
    if cur and not isOurTitle(cur) then MASK.texts[key] = cur end
    if mystery then setText(w, titleOf(total))
    elseif MASK.texts[key] then setText(w, MASK.texts[key]) end
end

function marked(contract)
    if contract == nil then return false end
    local t = readProp(contract, FIELDS.TimeLimit)
    return t == MARK or t == MARK_TOTAL
end

function markedTotal(contract)
    return contract ~= nil and readProp(contract, FIELDS.TimeLimit) == MARK_TOTAL
end

function report(what, results)
    local bad = {}
    for name, ok in pairs(results) do if not ok then bad[#bad + 1] = name end end
    table.sort(bad)
    logOnce("mask" .. what .. table.concat(bad), "MASK: %s: %s", what,
        #bad == 0 and "OK" or ("NOT CHANGED: " .. table.concat(bad, ", ")))
end

---------------------------------------------------------------------------
-- The card (boards and recap page)
---------------------------------------------------------------------------
function dressCard(card)
    local data = readProp(card, "contractData")
    local mystery, total = marked(data), markedTotal(data)
    local picture = darkIf(readProp(card, "Bg_Img"), mystery)
    local icon = hideIf(readProp(card, "contractType_CardIcon"), total)
    local icons = hideIf(readProp(card, "modifiers_wbox"), total)   -- danger level, respawns
    if not mystery then return end
    detectLanguage(textOf(readProp(card, "contract_type_txt")))
    report(total and "card (full random)" or "card", {
        title = setText(readProp(card, "map_name_txt"), titleOf(total)),
        picture = picture,
        bounty = dressBounty(readProp(card, "bounty_amout_txt"), total),   -- (the game's own spelling)
        objective = not total or setText(readProp(card, "contract_type_txt"), L(TEXTS.unknown)),
        icons = icon and icons,
    })
end

---------------------------------------------------------------------------
-- The contract page
---------------------------------------------------------------------------
-- a named part of a user widget: its variable, else searched in its tree
function part(w, name)
    local p = readProp(w, name)
    if valid(p) then return p end
    local function find(x, depth)
        if not valid(x) or depth > 8 then return nil end
        if shortName(x) == name then return x end
        local n = safe(function() return x:GetChildrenCount() end)
        for i = 0, (type(n) == "number" and n or 0) - 1 do
            local r = find(safe(function() return x:GetChildAt(i) end), depth + 1)
            if r then return r end
        end
        return nil
    end
    local tree = readProp(w, "WidgetTree")
    return valid(tree) and find(readProp(tree, "RootWidget"), 0) or nil
end

function localController()
    for _, pc in ipairs(safe(function() return FindAllOf("BP_MyPlayerController_C") end) or {}) do
        if valid(pc) and safe(function() return pc:IsLocalController() end) == true then return pc end
    end
    return nil
end

-- the "Modifiers: ???" line: a new instance of the page's own modifier line. Never put in the
-- page's lists (it indexes its lines by position): it cannot be selected.
function unknownLine(page, wanted)
    local box = readProp(page, "modifiers_scroll_box")
    if not valid(box) then return false end
    local ours, model = nil, nil
    for i = (safe(function() return box:GetChildrenCount() end) or 0) - 1, 0, -1 do
        local c = safe(function() return box:GetChildAt(i) end)
        if valid(c) then
            local t = textOf(part(c, "label_txt"))
            if t == TEXTS.modifiers[1] or t == TEXTS.modifiers[2] then
                if wanted and not ours then ours = c else pcall(function() c:RemoveFromParent() end) end
            else model = c end
        end
    end
    if not wanted then return true end
    if not ours then
        local lib = safe(function() return StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary") end)
        local pc = localController()
        if not model or not valid(lib) or not valid(pc) then return false end
        local ok, err = pcall(function()
            ours = lib:Create(page, model:GetClass(), pc)
            local pad = model.Slot.Padding
            box:AddChild(ours):SetPadding({ Left = pad.Left, Top = pad.Top, Right = pad.Right, Bottom = pad.Bottom })
        end)
        if not ok or not valid(ours) then logOnce("line", "MASK: line not created: %s", tostring(err)) return false end
    end
    setVisibility(part(ours, "icon_sizebox"), V_HIDDEN)
    local ok1 = setText(part(ours, "label_txt"), L(TEXTS.modifiers))
    local ok2 = setText(part(ours, "amount_txt"), "+ ???")
    return ok1 and ok2
end

-- full random: "Difficulty (Danger II)" -> "Difficulty: ???", same for the respawn tickets
function hideLines(page)
    local box = readProp(page, "modifiers_scroll_box")
    if not valid(box) then return false end
    local all = true
    for i = 0, (safe(function() return box:GetChildrenCount() end) or 0) - 1 do
        local c = safe(function() return box:GetChildAt(i) end)
        local label = valid(c) and part(c, "label_txt") or nil
        local t = textOf(label)
        if t and not t:find("???", 1, true) then
            local new, n = t:gsub("%s*%(.*%)%s*$", lang == "fr" and " : ???" or ": ???")
            all = setText(label, n == 1 and new or L(TEXTS.unknown)) and all
            all = setText(part(c, "amount_txt"), "+ ???") and all
            all = setVisibility(part(c, "icon_sizebox"), V_HIDDEN) and all
        end
    end
    return all
end

function dressDetail(page, contract)
    local mystery, total = marked(contract), markedTotal(contract)
    if mystery then detectLanguage(textOf(readProp(page, "contract_type_txt"))) end
    swapTitle(page, "contract_number", mystery, total)
    local line = unknownLine(page, mystery)
    local picture = darkIf(readProp(page, "map_img"), mystery)
    local icon = hideIf(readProp(page, "WBP_StartingBounty_CardIcon"), total)
    local side = hideIf(readProp(page, "cur_modif_sizebox"), total)   -- icon of the selected line
    dressMapPage(mapPageOf(page), mystery)
    if not mystery then return false end
    report("contract page", {
        place = setText(readProp(page, "map_name_txt"), L(TEXTS.unknown)),
        picture = picture,
        bounty = dressBounty(readProp(page, "bounty_estimated_value"), total),
        modifiers = line,
    })
    if total then
        report("contract page (full random)", {
            objective = setText(readProp(page, "contract_type_txt"), L(TEXTS.unknown)),
            briefing = setText(readProp(page, "contract_type_description_txt"), L(TEXTS.briefing)),
            start = dressBounty(readProp(page, "starting_bounty_amount_txt"), total),
            lines = hideLines(page),
            icons = icon and side,
        })
    end
    return true
end

---------------------------------------------------------------------------
-- The map's page (button "i"): the same for every contract of a map
---------------------------------------------------------------------------
-- pages of the same board
function sibling(page, from, to)
    local e = entry(page)
    if not e then return nil end
    local path, n = e.path:gsub(from .. "$", to)
    local o = n == 1 and safe(function() return StaticFindObject(path) end) or nil
    return valid(o) and o or nil
end
function mapPageOf(detail) return sibling(detail, "WBP_Contract_DetailPage", "WBP_Contract_MapDetailsPage") end
function detailPageOf(map) return sibling(map, "WBP_Contract_MapDetailsPage", "WBP_Contract_DetailPage") end

function dressMapPage(page, mystery)
    if not valid(page) then return end
    local picture = darkIf(readProp(page, "map_img"), mystery)
    if not mystery then return end
    local r = { picture = picture }
    for _, n in ipairs({ "map_name_txt", "map_type_in_title_txt", "map_type", "map_location", "map_size",
        "map_destruction_method_txt" }) do r[n] = setText(readProp(page, n), L(TEXTS.unknown)) end
    r.description = setText(readProp(page, "map_description_txt"), L(TEXTS.place))
    setText(readProp(page, "warning_msg_txt"), "")
    report("map page", r)
end

---------------------------------------------------------------------------
-- The page of the accepted contract
---------------------------------------------------------------------------
function dressRecap(page, contract)
    local mystery, total = marked(contract), markedTotal(contract)
    if mystery then detectLanguage(textOf(readProp(page, "contract_type_txt"))) end
    swapTitle(page, "contract_number", mystery, total)
    local card = readProp(page, "WBP_ContractCard")
    if valid(card) then dressCard(card) end
    if not mystery then return false end
    report("accepted contract page", {
        place = setText(readProp(page, "location_value_txt"), L(TEXTS.unknown)),
        bounty = dressBounty(readProp(page, "bounty_estimated_amount_txt"), total),
    })
    if total then
        report("accepted contract page (full random)", {
            objective = setText(readProp(page, "contract_type_txt"), L(TEXTS.unknown)),
            briefing = setText(readProp(page, "contract_type_description_txt"), L(TEXTS.briefing)),
        })
    end
    return true
end

---------------------------------------------------------------------------
-- The brief of the lobby (top left of the screen, and Tab): objective | place | bounty
---------------------------------------------------------------------------
-- the text blocks of a user widget (the widgets inside it are not entered)
function textBlocks(w)
    local out = {}
    local function walk(x, depth)
        if not valid(x) or depth > 12 then return end
        if textOf(x) then out[#out + 1] = x return end
        local n = safe(function() return x:GetChildrenCount() end)
        for i = 0, (type(n) == "number" and n or 0) - 1 do
            walk(safe(function() return x:GetChildAt(i) end), depth + 1)
        end
    end
    local tree = readProp(w, "WidgetTree")
    if valid(tree) then walk(readProp(tree, "RootWidget"), 0) end
    return out
end

-- Secret until the arrival: before the draw the contract is marked; between the draw and the
-- arrival it is not any more, but the crew is still in the lobby.
function briefIsSecret(contract)
    if marked(contract) then return true end
    if LAUNCH.arrived then return false end
    local gs = gameState()
    local level = gs and levelOf(gs) or "?"
    if level == "LobbyMap" or level == "TravelMap" then return true end
    -- another player's game: no draw here, the arrival ends the secret
    if level ~= "?" and gs and not isHost(gs) then LAUNCH.arrived = true end
    return false
end

-- The place and the bounty blocks are recognised by what they show (a map's name, an amount): the
-- game writes them again for every contract.
function dressBrief(list, contract)
    local mystery = briefIsSecret(contract)
    -- after the draw the contract is not marked any more: the launch knows which one it was
    local total = mystery and (markedTotal(contract) or (not marked(contract) and LAUNCH.total))
    local icon = hideIf(readProp(list, "ImgContractType"), total)
    local lines = hideIf(readProp(list, "WrapBox_Modifier"), total)
    if not mystery then return false end
    local place, bounty, seen = false, false, {}
    for _, b in ipairs(textBlocks(list)) do
        local t = textOf(b)
        seen[#seen + 1] = t
        if t == TEXTS.unknown[1] then place = true end
        for _, m in pairs(MAPS) do
            if t:lower():find(m.name:lower(), 1, true) then place = setText(b, L(TEXTS.unknown)) end
        end
        if t:find("$", 1, true) then bounty = dressBounty(b, total) end
    end
    if not place or not bounty then
        logOnce("brief texts", "MASK: brief: texts found: %s", table.concat(seen, " / "))
    end
    report(total and "brief (full random)" or "brief", { place = place, bounty = bounty, icon = icon, lines = lines,
        title = not total or setText(readProp(list, "TxtContractType"), titleOf(true)) })
    return true
end

---------------------------------------------------------------------------
-- The "Boarding" screens in front of the shuttle's seats: destination and location
---------------------------------------------------------------------------
-- Their own functions are not known by name: they are looked at every second instead, from the
-- choice of the mystery contract to the arrival. No timer for an ordinary contract.
SCREENS = { classes = { "UMG_OnBoardPlayers_Shuttle_C" }, found = {}, misses = 0, searches = 0, scanned = false }

-- widgets whose map names are normal (the other contracts) or already handled above
SCAN_IGNORED = { WBP_ContractCard_C = true, WBP_Contract_DetailPage_C = true, WBP_Contract_RecapPage_C = true,
    WBP_Contract_MapDetailsPage_C = true, UMG_ObjectiveList_C = true }

function isMapName(t)
    for _, m in pairs(MAPS) do
        if t and t:lower():find(m.name:lower(), 1, true) then return true end
    end
    return false
end

function screens()
    local out, keep = {}, {}
    for _, e in ipairs(SCREENS.found) do
        local w = live(e)
        if w then out[#out + 1] = w keep[#keep + 1] = e end
    end
    if #out == 0 and SCREENS.searches < 30 then
        SCREENS.searches = SCREENS.searches + 1
        for _, class in ipairs(SCREENS.classes) do
            for _, w in ipairs(safe(function() return FindAllOf(class) end) or {}) do
                local e = valid(w) and not shortName(w):find("Default__", 1, true) and entry(w) or nil
                if e and #textBlocks(w) > 0 then out[#out + 1] = w keep[#keep + 1] = e end
            end
        end
    end
    SCREENS.found = keep
    return out
end

-- "DESTINATION / : / HSS Hawking / LOCATION / : / UX-S03": the destination is recognised by the
-- map's name, the location is the first text after the next colon. The headings are never changed:
-- the game writes them once (v0.4.3 hid the word "LOCATION" itself, and it stayed hidden).
function dressScreen(w)
    local blocks, seen = textBlocks(w), {}
    local dest, colon, place = nil, false, nil
    for i, b in ipairs(blocks) do
        local t = textOf(b)
        seen[i] = t
        if not dest and (isMapName(t) or t == TEXTS.unknown[1]) then dest = i
        elseif dest and not place then
            if t:find(":%s*$") then colon = true
            elseif colon and t:find("%S") then place = i end
        end
    end
    if not dest then return false, false, seen end
    return setText(blocks[dest], L(TEXTS.unknown)),
        place ~= nil and setText(blocks[place], L(TEXTS.unknown)), seen
end

function dressScreens()
    local list = screens()
    if #list == 0 then return end
    local d, p, texts = true, true, ""
    for _, w in ipairs(list) do
        local d1, p1, seen = dressScreen(w)
        d, p = d and d1, p and p1
        if not (d1 and p1) then texts = table.concat(seen, " / ") end
    end
    -- (not filled by the game yet: looked at again at the next pass)
    if d and p then
        report("boarding screens", { destination = true, location = true })
        local now = {}
        for _, b in ipairs(textBlocks(list[1])) do now[#now + 1] = textOf(b) end
        logOnce("boarding now", "MASK: boarding screens (%d) now show: %s", #list, table.concat(now, " / "))
    else SCREENS.bad = texts end
end

-- Test versions: once per session, does another widget of the lobby still show a map's name?
-- One of the shuttle is hidden too, the others are only written in the log.
function scanLeaks()
    if SCREENS.scanned then return end
    SCREENS.scanned = true
    local n, names = 0, {}
    for _, b in ipairs(safe(function() return FindAllOf("TextBlock") end) or {}) do
        if valid(b) and isMapName(textOf(b)) then
            local owner = safe(function() return b:GetOuter():GetOuter() end)
            local class = valid(owner) and className(owner) or "?"
            -- (WidgetBlueprintGeneratedClass: the model of a screen, not a screen)
            if not SCAN_IGNORED[class] and class ~= "WidgetBlueprintGeneratedClass" and not names[class] then
                names[class], n = true, n + 1
                log("SCAN: %s shows \"%s\" (%s)", class, textOf(b), fullName(b) or "?")
                if class:find("Shuttle", 1, true) or class:find("OnBoard", 1, true) then
                    local known = false
                    for _, c in ipairs(SCREENS.classes) do known = known or c == class end
                    if not known then
                        SCREENS.classes[#SCREENS.classes + 1] = class
                        SCREENS.found, SCREENS.searches = {}, 0
                    end
                end
            end
        end
    end
    log("SCAN: %s", n == 0 and "no other screen shows a map" or (n .. " other screen(s) show a map"))
    if #SCREENS.found == 0 then log("MASK: boarding screens: not found")
    elseif SCREENS.bad and not logged["maskboarding screens"] then
        log("MASK: boarding screens: NOT CHANGED, texts found: %s", SCREENS.bad)
    end
end

function watchScreens()
    local gs = gameState()
    if gs then
        SCREENS.misses = 0
        local c = readProp(gs, "Contract")
        if c == nil or not briefIsSecret(c) then return end
        dressScreens()
    else
        SCREENS.misses = SCREENS.misses + 1   -- level change
        if SCREENS.misses > 60 then return end
    end
    if hasTimers then later("screens", 1000, watchScreens) end
end

function startScreens()
    SCREENS.searches, SCREENS.misses = 0, 0
    later("screens", 250, watchScreens)
    if hasTimers then later("scan", 3000, function()
        local gs = gameState()
        local c = gs and readProp(gs, "Contract") or nil
        if c ~= nil and briefIsSecret(c) then scanLeaks() end
    end) end
end

---------------------------------------------------------------------------
-- Events (after the game has filled the screen)
---------------------------------------------------------------------------
-- once more a moment later, in case the game writes something after its setup
function again(widget, fn)
    if not hasTimers then return end
    local e = entry(widget)
    if not e then return end
    later("mask " .. e.path, 250, function()
        local w = live(e)
        if w then fn(w) end
    end)
end

function onCardSetup(ctx)
    local card = ctx:get()
    if valid(card) then dressCard(card) end
end

function onDetailSetup(ctx, contractParam)
    local page = ctx:get()
    if not valid(page) then return end
    if dressDetail(page, contractParam:get()) then
        again(page, function(p)
            local c = readProp(p, "proxyContract")
            if marked(c) then dressDetail(p, c)
            else logOnce("proxy", "MASK: contract page: contract not kept by the page (or changed)") end
        end)
    end
end

function onRecapSetup(ctx, contractParam)
    local page = ctx:get()
    if not valid(page) then return end
    if dressRecap(page, contractParam:get()) then
        again(page, function(p)
            local card = readProp(p, "WBP_ContractCard")
            local c = valid(card) and readProp(card, "contractData") or nil
            if marked(c) then dressRecap(p, c) end
        end)
    end
end

function onMapPageSetup(ctx)
    local page = ctx:get()
    if not valid(page) then return end
    local detail = detailPageOf(page)
    dressMapPage(page, detail ~= nil and marked(readProp(detail, "proxyContract")))
end

function onBriefSetup(ctx, contractParam)
    local list = ctx:get()
    if not valid(list) then return end
    if dressBrief(list, contractParam:get()) then
        startScreens()
        again(list, function(l)
            local gs = gameState()
            local c = gs and readProp(gs, "Contract") or nil
            if c ~= nil then dressBrief(l, c) end
        end)
    end
end
