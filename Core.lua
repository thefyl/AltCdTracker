local addonName, ns = ...
local L, Skills, Display, Options = ns.L, ns.Skills, ns.Display, ns.Options

local Core = {}
ns.Core = Core

local function say(msg) print("|cffffd100AltCdTracker:|r " .. msg) end
local function secret(value) return issecretvalue and issecretvalue(value) end

-------------------------------------------------------------------------------
-- Cada personaje tiene su lista: skills[id] = {kind, prof, cooldown, enabled,
--   readyAt = nil (sin leer) | 0 (lista) | hora del servidor}
-------------------------------------------------------------------------------
local function playerKey()
    local guid = UnitGUID("player")
    if guid and not secret(guid) then return guid end
end

local function me()
    local key = playerKey()
    if not key then return end
    local c = ns.db.chars[key] or {skills = {}}
    ns.db.chars[key] = c
    c.skills = c.skills or {}
    -- En Forever, UnitName devuelve nombre y apellido por separado.
    local first, last = UnitName("player")
    if first and not secret(first) then
        c.name = (last and not secret(last) and last ~= "") and (first .. " " .. last) or first
    end
    c.realm = GetRealmName()
    c.class = select(2, UnitClass("player"))
    return c
end

local function label(c)
    local name = c.name or "?"
    if c.realm and c.realm ~= GetRealmName() then name = name .. " - " .. c.realm end
    return name
end

-------------------------------------------------------------------------------
-- Lectura de enfriamientos
-------------------------------------------------------------------------------
-- Segundos que faltan según el hechizo; 0 si no tiene enfriamiento; nil si no se puede leer.
local function spellRemaining(id)
    local info = C_Spell.GetSpellCooldown(id)
    if not info or secret(info.startTime) or secret(info.duration) then return end
    -- menos de un minuto es el enfriamiento global, no el de la skill
    if not info.startTime or info.startTime <= 0 or info.duration <= 60 then return 0 end
    local left = info.startTime + info.duration - GetTime()
    if left > info.duration + 60 then left = left - 4294967.296 end -- desbordamiento del reloj del cliente
    return math.max(0, left)
end

local function isKnown(id)
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, id)
        if ok and known and not secret(known) then return true end
    end
    if IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, id)
        if ok and known and not secret(known) then return true end
    end
    return false
end

function Core.ProfessionOpen(profID)
    if not (ProfessionsFrame and ProfessionsFrame:IsShown()) then return false end
    local T = C_TradeSkillUI
    if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return false end
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return false end
    if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return false end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    return base ~= nil and (base.professionID == profID or base.parentProfessionID == profID)
end

local function setReadyAt(entry, left)
    -- justo después de lanzarla el juego puede tardar en reflejar el enfriamiento
    if left <= 0 and entry.castAt and GetServerTime() - entry.castAt < 10 then return end
    entry.readyAt = left > 0 and math.floor(GetServerTime() + left) or 0
end

local function knownSkill(id)
    for _, skill in ipairs(Skills.BUILTIN) do
        if skill.id == id then return skill end
    end
end

local function baseCooldown(id)
    local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
    if base and base > 0 then return base / 1000 end
    local known = knownSkill(id)
    return known and known.cooldown
end

local function newEntry(kind, prof, cooldown)
    return {kind = kind, prof = prof, cooldown = cooldown, enabled = true}
end

local function scanSkill(id, entry)
    local left = spellRemaining(id)
    if entry.kind == "recipe" then
        -- Con la profesión abierta el juego da el dato fiable, también "ya está lista".
        if Core.ProfessionOpen(entry.prof) then
            local info = C_TradeSkillUI.GetRecipeInfo(id)
            if not info or not info.learned then entry.readyAt = nil; return end
            local cooldown = C_TradeSkillUI.GetRecipeCooldown(id)
            if not secret(cooldown) then setReadyAt(entry, cooldown or left or 0) end
        elseif left and left > 0 then
            -- Fuera de la ventana un 0 no demuestra que esté lista.
            setReadyAt(entry, left)
        end
    else
        local known = isKnown(id)
        if known then entry.seen = true end
        if known or (left and left > 0) then
            if left then setReadyAt(entry, left) end
        elseif entry.seen then
            entry.readyAt = nil -- talento reiniciado: no avisar
        end
    end
end

local function refresh()
    Display.Update()
    Options.Refresh()
end
Core.Refresh = refresh

local function insert(c, id, entry)
    c.skills[id] = entry
    scanSkill(id, entry)
    say(string.format(L.ADDED, Skills.Name(id)))
    local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
    if entry.kind == "recipe" and base == 0 and not knownSkill(id) and (entry.readyAt or 0) == 0 then
        say(string.format(L.CHECK_CD, Skills.Name(id)))
    end
end

-- receta a la espera de que se abra su profesión para comprobar que se conoce
local pending

local function resolvePending(c)
    if not pending or not Core.ProfessionOpen(pending.prof) then return end
    local id, prof = pending.id, pending.prof
    pending = nil
    local info = C_TradeSkillUI.GetRecipeInfo(id)
    if info and info.learned then
        insert(c, id, newEntry("recipe", prof, baseCooldown(id)))
    else
        say(string.format(L.NOT_KNOWN, Skills.Name(id)))
    end
end

function Core.Scan()
    if InCombatLockdown() then return end
    local c = me()
    if not c then return end
    resolvePending(c)
    for id, entry in pairs(c.skills) do scanSkill(id, entry) end
    refresh()
end

local queued = false
local function requestScan(delay)
    if queued then return end
    queued = true
    C_Timer.After(delay or 0.5, function()
        queued = false
        Core.Scan()
    end)
end

-------------------------------------------------------------------------------
-- Datos para los avisos y la ventana
-------------------------------------------------------------------------------
local function sortEntries(a, b)
    if a.current ~= b.current then return a.current end
    if a.name ~= b.name then return a.name < b.name end
    return a.skill.id < b.skill.id
end

local function asSkill(id, entry)
    return {id = id, kind = entry.kind, prof = entry.prof}
end

function Core.ReadyEntries()
    local list, now, mine = {}, GetServerTime(), playerKey()
    for key, c in pairs(ns.db.chars) do
        for id, entry in pairs(c.skills) do
            if entry.enabled and entry.readyAt and entry.readyAt <= now then
                list[#list + 1] = {skill = asSkill(id, entry), name = label(c), class = c.class, current = key == mine}
            end
        end
    end
    table.sort(list, sortEntries)
    return list
end

-- Vista previa: todo lo marcado para seguir (esté listo o no); sin nada, dos ejemplos.
function Core.PreviewEntries()
    local list, c, mine = {}, me(), playerKey()
    for key, char in pairs(ns.db.chars) do
        for id, entry in pairs(char.skills) do
            if entry.enabled then
                list[#list + 1] = {skill = asSkill(id, entry), name = label(char), class = char.class,
                    current = key == mine, preview = true}
            end
        end
    end
    table.sort(list, sortEntries)
    if #list == 0 then
        local name, class = c and c.name or "?", c and c.class
        list[1] = {skill = {kind = "spell", name = L.EXAMPLE_SKILL, icon = "Interface\\Icons\\INV_Misc_Book_09"},
            name = name, class = class, current = true, preview = true}
        list[2] = {skill = {kind = "recipe", prof = 197, name = L.EXAMPLE_CRAFT, icon = "Interface\\Icons\\INV_Fabric_Linen_01"},
            name = name, class = class, current = true, preview = true}
    end
    return list
end

-- Aviso previo: lo marcado que quedará listo dentro del umbral configurado (horas + minutos).
function Core.GetNotify()
    local n = ns.db.notify
    return {enabled = n.enabled and true or false, hours = n.hours or 0, minutes = n.minutes or 0}
end

function Core.SetNotify(enabled, hours, minutes)
    local n = ns.db.notify
    n.enabled = enabled and true or false
    n.hours = math.max(0, math.min(999, math.floor(tonumber(hours) or 0)))
    n.minutes = math.max(0, math.min(59, math.floor(tonumber(minutes) or 0)))
    refresh()
end

function Core.SoonEntries(preview)
    local list, n = {}, ns.db.notify
    local limit = (n.hours or 0) * 3600 + (n.minutes or 0) * 60
    if n.enabled and limit > 0 then
        local now, mine = GetServerTime(), playerKey()
        for key, c in pairs(ns.db.chars) do
            for id, entry in pairs(c.skills) do
                local left = entry.enabled and entry.readyAt and entry.readyAt - now
                if left and left > 0 and left <= limit then
                    list[#list + 1] = {title = Skills.Name(id), name = label(c), class = c.class, left = left, current = key == mine}
                end
            end
        end
        table.sort(list, function(a, b)
            if a.left ~= b.left then return a.left < b.left end
            if a.name ~= b.name then return a.name < b.name end
            return a.title < b.title
        end)
    end
    if preview and #list == 0 then
        local c = me()
        local name, class = c and c.name or "?", c and c.class
        list[1] = {title = L.EXAMPLE_SKILL, name = name, class = class, left = 1200, current = true}
        list[2] = {title = L.EXAMPLE_CRAFT, name = name, class = class, left = 2700, current = true}
    end
    return list
end

-- Personajes con algo en su lista (activado o no), el conectado primero.
function Core.Characters()
    local list, mine = {}, playerKey()
    for key, c in pairs(ns.db.chars) do
        if next(c.skills) then
            local skills = {}
            for id, entry in pairs(c.skills) do
                skills[#skills + 1] = {id = id, enabled = entry.enabled,
                    left = entry.readyAt and math.max(0, entry.readyAt - GetServerTime())}
            end
            table.sort(skills, function(a, b) return Skills.Name(a.id) < Skills.Name(b.id) end)
            list[#list + 1] = {key = key, name = label(c), class = c.class, current = key == mine, skills = skills}
        end
    end
    table.sort(list, function(a, b)
        if a.current ~= b.current then return a.current end
        return a.name < b.name
    end)
    return list
end

function Core.SetEnabled(key, id, value)
    local c = ns.db.chars[key]
    if c and c.skills[id] then
        c.skills[id].enabled = value and true or false
        refresh()
    end
end

function Core.Delete(key, id)
    local c = ns.db.chars[key]
    if c then
        c.skills[id] = nil
        refresh()
    end
end

local function openProfession(id, prof)
    if not (C_TradeSkillUI.OpenRecipe and pcall(C_TradeSkillUI.OpenRecipe, id)) then
        C_TradeSkillUI.OpenTradeSkill(prof)
    end
end

-------------------------------------------------------------------------------
-- Clic en un aviso (los hechizos los lanza el botón seguro; aquí van las recetas)
-------------------------------------------------------------------------------
function Core.OnRowClick(entry, button)
    if button == "RightButton" then Options.Toggle(); return end
    if entry.preview then return end
    if not entry.current then say(string.format(L.OTHER_CHAR, entry.name)); return end
    local skill = entry.skill
    if skill.kind ~= "recipe" then return end
    if InCombatLockdown() then say(L.COMBAT); return end
    if Core.ProfessionOpen(skill.prof) then
        C_TradeSkillUI.CraftRecipe(skill.id, 1)
    else
        openProfession(skill.id, skill.prof)
        say(L.OPENED)
    end
end

-------------------------------------------------------------------------------
-- Añadir por ID (solo lo que tiene el personaje conectado)
-------------------------------------------------------------------------------
local function recipeProfession(id)
    for _, skill in ipairs(Skills.BUILTIN) do
        if skill.id == id then return skill.prof end
    end
    if C_TradeSkillUI.GetTradeSkillLineForRecipe then
        local ok, line, _, parent = pcall(C_TradeSkillUI.GetTradeSkillLineForRecipe, id)
        if ok then
            if parent and Skills.PROFESSIONS[parent] then return parent end
            if line and Skills.PROFESSIONS[line] then return line end
        end
    end
end

local function hasProfession(prof)
    if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return true end
    local ok, info = pcall(C_SkillInfo.GetSkillLineInfoByID, prof)
    return ok and info ~= nil and (secret(info.rank) or (info.rank or 0) > 0)
end

-- Devuelve true si se ha aceptado el ID (o queda comprobándose).
function Core.AddSkill(text)
    if InCombatLockdown() then say(L.COMBAT); return false end
    text = strtrim(text or "")
    local id = tonumber(text:match("Hspell:(%d+)") or text:match("Henchant:(%d+)") or text:match("^(%d+)$"))
    local name = id and C_Spell.GetSpellName(id)
    if not name then say(L.BAD_ID); return false end
    local c = me()
    if not c then return false end
    if c.skills[id] then
        c.skills[id].enabled = true
        say(string.format(L.ALREADY, name))
        refresh()
        return true
    end

    local prof = recipeProfession(id)
    if prof then
        if not hasProfession(prof) then say(string.format(L.NOT_KNOWN, name)); return false end
        pending = {id = id, prof = prof}
        if Core.ProfessionOpen(prof) then
            resolvePending(c)
            refresh()
            return c.skills[id] ~= nil
        end
        say(string.format(L.OPENING, name))
        openProfession(id, prof)
        return true
    end

    if C_Spell.IsSpellPassive and C_Spell.IsSpellPassive(id) then say(string.format(L.PASSIVE, name)); return false end
    local left = spellRemaining(id) or 0
    if not isKnown(id) and left <= 0 then say(string.format(L.NOT_KNOWN, name)); return false end
    local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
    if base and base <= 60000 and left <= 0 and not knownSkill(id) then say(string.format(L.NO_CD, name)); return false end
    insert(c, id, newEntry("spell", nil, baseCooldown(id)))
    refresh()
    return true
end

function Core.ResetPosition()
    if InCombatLockdown() then say(L.COMBAT); return end
    ns.db.position, ns.db.scale, ns.db.soonPosition = nil, nil, nil
    Display.ApplyPosition()
end

local function forget(name)
    for key, c in pairs(ns.db.chars) do
        if name ~= "" and (label(c):lower() == name:lower() or (c.name or ""):lower() == name:lower()) then
            ns.db.chars[key] = nil
            say(string.format(L.FORGOT, label(c)))
            refresh()
            return
        end
    end
    say(string.format(L.NOT_FOUND, name))
end

-------------------------------------------------------------------------------
-- Eventos y comandos
-------------------------------------------------------------------------------
local events = {}
function events.ADDON_LOADED(name)
    if name ~= addonName then return end
    AltCdTrackerDB = AltCdTrackerDB or {}
    local db = AltCdTrackerDB
    db.chars, db.minimap = db.chars or {}, db.minimap or {}
    db.notify = db.notify or {enabled = false, hours = 1, minutes = 0}
    -- desde la 0.4 todo se añade a mano: se vacían las listas de versiones anteriores
    if (db.version or 1) < 2 then
        for _, c in pairs(db.chars) do c.skills, c.removed = {}, nil end
    end
    db.version = 2
    ns.db = db
end
-- Botón del minimapa (LibDBIcon): MinimapButtonButton y similares lo recogen solos.
local function setupMinimapButton()
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    local icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (LDB and icon) then return end
    local launcher = LDB:NewDataObject("AltCdTracker", {
        type = "launcher",
        text = "AltCdTracker",
        icon = "Interface\\AddOns\\AltCdTracker\\icon",
        OnClick = function(_, button)
            if button == "RightButton" then Options.SetPreview(not ns.preview) else Options.Toggle() end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("|cffffd100AltCdTracker|r")
            tooltip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
            tooltip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
        end,
    })
    icon:Register("AltCdTracker", launcher, ns.db.minimap)
end

function events.PLAYER_LOGIN()
    setupMinimapButton()
    Display.Init()
    -- unos segundos de margen para que el juego cargue los enfriamientos
    C_Timer.After(4, function()
        Core.Scan()
        -- revisa cada 5 s si ha terminado algún enfriamiento (de este personaje o de otro)
        C_Timer.NewTicker(5, refresh)
    end)
end
local loaded = GetTime()
local function afterLogin() if GetTime() - loaded > 4 then requestScan() end end
events.SPELL_UPDATE_COOLDOWN = afterLogin
events.SPELLS_CHANGED = afterLogin
events.TRADE_SKILL_SHOW = function() requestScan() end
events.TRADE_SKILL_LIST_UPDATE = function() requestScan() end
events.TRADE_SKILL_CLOSE = function() C_Timer.After(0.2, Display.Update) end
events.PLAYER_REGEN_ENABLED = function() requestScan() end
events.PLAYER_REGEN_DISABLED = function() Display.StopDrag() end
function events.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if unit ~= "player" or not spellID or secret(spellID) then return end
    local c = me()
    if not c then return end
    local entry = c.skills[spellID]
    if not entry then return end
    entry.castAt = GetServerTime()
    entry.readyAt = entry.cooldown and (GetServerTime() + entry.cooldown) or nil
    refresh()
    C_Timer.After(1.5, Core.Scan) -- corrige con el dato real del juego
end

local frame = CreateFrame("Frame")
for event in pairs(events) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)

SLASH_ALTCDTRACKER1 = "/altcdtracker"
SLASH_ALTCDTRACKER2 = "/acd"
SlashCmdList.ALTCDTRACKER = function(msg)
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" then Options.Toggle()
    elseif cmd == "mover" or cmd == "move" then Options.SetPreview(not ns.preview)
    elseif cmd == "add" then Core.AddSkill(rest)
    elseif cmd == "olvidar" or cmd == "forget" then forget(rest)
    elseif cmd == "centrar" or cmd == "reset" then Core.ResetPosition()
    else say(L.HELP) end
end

function AltCdTracker_OnAddonCompartmentClick() Options.Toggle() end
