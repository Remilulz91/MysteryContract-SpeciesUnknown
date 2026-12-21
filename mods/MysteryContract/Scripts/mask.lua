-- MysteryContract / mask.lua - What the lobby's boards show of the mystery contract.
--
-- Its contract holds a map (the one of the contract it was copied from) but the real one is drawn
-- at departure: the boards show "Mystery contract" and "???" instead. Display only, each screen is
-- changed right after the game has filled it, and given back for an ordinary contract: the game
-- uses the same page for every contract.
-- Nothing is hidden on arrival: the shuttle's screen shows the drawn contract.

TEXTS = {
    title = { "Mystery contract", "Mission aléatoire" },
    unknown = { "???", "???" },
    modifiers = { "Modifiers: ???", "Modificateurs : ???" },
    place = { "The location will be known on arrival.", "Le lieu sera connu à l'arrivée." },
}
CARD_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_ContractCard.WBP_ContractCard_C"
DETAIL_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_DetailPage.WBP_Contract_DetailPage_C"
RECAP_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_RecapPage.WBP_Contract_RecapPage_C"
MAPPAGE_PATH = "/Game/Blueprints/Screens/Terminals/Contract/WBP_Contract_MapDetailsPage.WBP_Contract_MapDetailsPage_C"
V_VISIBLE, V_HIDDEN = 0, 2

MASK = { texts = {} }   -- texts: the game's own text of a block it does not fill again itself

---------------------------------------------------------------------------
-- Language: { English, French } pairs
---------------------------------------------------------------------------
lang = "en"

-- sample: a text the game shows in its own language (the contract's objective)
function detectLanguage(sample)
    local new = nil
    if cfg.language == "en" or cfg.language == "fr" then new = cfg.language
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

-- "3750 $" -> "3750+ $": the drawn modifiers can only raise it
function openBounty(w)
    local t = textOf(w)
    if not t then return false end
    if t:find("+", 1, true) then return true end
    local new, n = t:gsub("^(.*%d)", "%1+", 1)
    return n == 1 and setText(w, new)
end

-- a title the game writes once: our text for the mystery contract, its own one otherwise
function swapTitle(page, name, mystery)
    local w = readProp(page, name)
    if not valid(w) then return end
    local key, cur = fullName(w), textOf(w)
    if cur and cur ~= TEXTS.title[1] and cur ~= TEXTS.title[2] then MASK.texts[key] = cur end
    if mystery then setText(w, L(TEXTS.title))
    elseif MASK.texts[key] then setText(w, MASK.texts[key]) end
end

function marked(contract)
    return contract ~= nil and readProp(contract, FIELDS.TimeLimit) == MARK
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
    local picture = readProp(card, "Bg_Img")
    if not marked(readProp(card, "contractData")) then
        setVisibility(picture, V_VISIBLE)
        return
    end
    detectLanguage(textOf(readProp(card, "contract_type_txt")))
    report("card", {
        title = setText(readProp(card, "map_name_txt"), L(TEXTS.title)),
        picture = setVisibility(picture, V_HIDDEN),
        bounty = openBounty(readProp(card, "bounty_amout_txt")),   -- (the game's own spelling)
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

function dressDetail(page, contract)
    local mystery = marked(contract)
    if mystery then detectLanguage(textOf(readProp(page, "contract_type_txt"))) end
    swapTitle(page, "contract_number", mystery)
    local line = unknownLine(page, mystery)
    local picture = setVisibility(readProp(page, "map_img"), mystery and V_HIDDEN or V_VISIBLE)
    dressMapPage(mapPageOf(page), mystery)
    if not mystery then return false end
    report("contract page", {
        place = setText(readProp(page, "map_name_txt"), L(TEXTS.unknown)),
        picture = picture,
        bounty = openBounty(readProp(page, "bounty_estimated_value")),
        modifiers = line,
    })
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
    setVisibility(readProp(page, "map_img"), mystery and V_HIDDEN or V_VISIBLE)
    if not mystery then return end
    local r = {}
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
    local mystery = marked(contract)
    if mystery then detectLanguage(textOf(readProp(page, "contract_type_txt"))) end
    swapTitle(page, "contract_number", mystery)
    local card = readProp(page, "WBP_ContractCard")
    if valid(card) then dressCard(card) end
    if not mystery then return false end
    report("accepted contract page", {
        place = setText(readProp(page, "location_value_txt"), L(TEXTS.unknown)),
        bounty = openBounty(readProp(page, "bounty_estimated_amount_txt")),
    })
    return true
end

---------------------------------------------------------------------------
-- Events (after the game has filled the screen)
---------------------------------------------------------------------------
-- once more a moment later, in case the game writes something after its setup
function again(widget, fn)
    local e = entry(widget)
    ExecuteWithDelay(250, function()
        ExecuteInGameThread(function()
            local w = live(e)
            if not w then return end
            local ok, err = pcall(fn, w)
            if not ok then logErr("mask (again)", err) end
        end)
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
