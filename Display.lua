local _, ns = ...
local L, Skills = ns.L, ns.Skills

local Display = {}
ns.Display = Display

local WIDTH, HEIGHT, GAP = 290, 50, 12
local rows = {}
local anchor

local MIN_SCALE, MAX_SCALE = 0.5, 2
local grip, help

local function getScale() return ns.db.scale or 1 end

-- La posición se guarda en unidades de pantalla, como el centro superior de la lista,
-- para que al cambiar el tamaño no se desplace.
local function savePosition()
    local x, top = anchor:GetCenter(), anchor:GetTop()
    if not x or not top then return end
    local scale = getScale()
    ns.db.position = {"TOP", "BOTTOMLEFT", x * scale, top * scale}
end

function Display.ApplyPosition()
    if InCombatLockdown() then return end
    local p, scale = ns.db.position or {"TOP", "CENTER", 0, 220}, getScale()
    anchor:SetScale(scale)
    anchor:ClearAllPoints()
    anchor:SetPoint(p[1], UIParent, p[2], p[3] / scale, p[4] / scale)
end

local function updateHelp()
    help:SetText(L.PREVIEW_HELP .. "  (" .. math.floor(getScale() * 100 + 0.5) .. "%)")
end

function Display.SetScale(value)
    if InCombatLockdown() or not value then return end
    ns.db.scale = math.max(MIN_SCALE, math.min(MAX_SCALE, value))
    Display.ApplyPosition()
    updateHelp()
end

local dragging = false
local function startDrag()
    if InCombatLockdown() then return end
    dragging = true
    anchor:StartMoving()
end
function Display.StopDrag()
    if grip then grip:SetScript("OnUpdate", nil) end
    if not dragging then return end
    dragging = false
    anchor:StopMovingOrSizing()
    anchor:SetUserPlaced(false)
    savePosition()
    Display.ApplyPosition()
end

local function cursorX()
    local x = GetCursorPosition()
    return x / UIParent:GetEffectiveScale()
end

-- Tirador de la esquina: la lista crece o encoge siguiendo al ratón.
local function startResize()
    if InCombatLockdown() then return end
    savePosition()
    Display.ApplyPosition()
    local scale, center = getScale(), anchor:GetCenter()
    if not center then return end
    center = center * scale
    local distance = cursorX() - center
    if distance <= 0 then return end
    grip:SetScript("OnUpdate", function()
        if InCombatLockdown() then grip:SetScript("OnUpdate", nil) return end
        Display.SetScale(scale * (cursorX() - center) / distance)
    end)
end

-- Recuadro brillante: un borde dorado más tres halos cada vez más suaves.
local function createGlow(row)
    local glow = CreateFrame("Frame", nil, row)
    glow:SetAllPoints()
    glow.textures = {}
    local layers = {{0, 3, 1}, {3, 2, 0.55}, {5, 3, 0.3}, {8, 3, 0.12}} -- separación, grosor, opacidad
    for _, layer in ipairs(layers) do
        local out, size, alpha = layer[1] + layer[2], layer[2], layer[3]
        local function edge(p1, x1, y1, p2, x2, y2, horizontal)
            local t = glow:CreateTexture(nil, "OVERLAY")
            t:SetColorTexture(1, 1, 1, 1)
            t:SetBlendMode("ADD")
            t:SetPoint(p1, row, p1, x1, y1)
            t:SetPoint(p2, row, p2, x2, y2)
            if horizontal then t:SetHeight(size) else t:SetWidth(size) end
            t.alpha = alpha
            glow.textures[#glow.textures + 1] = t
        end
        edge("TOPLEFT", -out, out, "TOPRIGHT", out, out, true)
        edge("BOTTOMLEFT", -out, -out, "BOTTOMRIGHT", out, -out, true)
        edge("TOPLEFT", -out, out - size, "BOTTOMLEFT", -out, -out + size, false)
        edge("TOPRIGHT", out, out - size, "BOTTOMRIGHT", out, -out + size, false)
    end
    local anim = glow:CreateAnimationGroup()
    local fade = anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.15)
    fade:SetDuration(0.55)
    fade:SetSmoothing("IN_OUT")
    anim:SetLooping("BOUNCE")
    glow.anim = anim
    return glow
end

local function setGlowColor(glow, r, g, b)
    for _, t in ipairs(glow.textures) do t:SetVertexColor(r, g, b, t.alpha) end
end

local function createRow(index)
    local row = CreateFrame("Button", "AltCdTrackerRow" .. index, anchor, "SecureActionButtonTemplate")
    row:SetSize(WIDTH, HEIGHT)
    row:SetPoint("TOP", anchor, "TOP", 0, -(index - 1) * (HEIGHT + GAP))
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetAttribute("useOnKeyDown", false)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", startDrag)
    row:SetScript("OnDragStop", Display.StopDrag)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.04, 0.02, 0.9)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(38, 38)
    row.icon:SetPoint("LEFT", 7, 0)

    local function text(font, y)
        local fs = row:CreateFontString(nil, "ARTWORK", font)
        fs:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 9, y)
        fs:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    row.title = text("GameFontNormal", 1)
    row.who = text("GameFontHighlightSmall", -14)
    row.hint = text("GameFontDisableSmall", -27)
    row.glow = createGlow(row)

    row:SetScript("OnEnter", function(self)
        if not self.entry then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.entry.skill.id then
            GameTooltip:SetSpellByID(self.entry.skill.id)
            GameTooltip:AddLine(" ")
        end
        GameTooltip:AddLine(L.DRAG, 0.6, 0.6, 0.6)
        GameTooltip:AddLine(L.RIGHT_CLICK, 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnMouseWheel", function(_, delta)
        if ns.preview then Display.SetScale(getScale() + delta * 0.05) end
    end)
    row:SetScript("PostClick", function(self, button)
        if self.entry then ns.Core.OnRowClick(self.entry, button) end
    end)
    row:Hide()
    return row
end

local function fill(row, entry)
    local skill = entry.skill
    row.entry = entry
    row.icon:SetTexture(skill.icon or Skills.Icon(skill.id))
    row.icon:SetDesaturated(not entry.current)
    row.title:SetText(skill.name or Skills.Name(skill.id))
    -- la rueda solo se captura en la vista previa, para no bloquear el zoom de la cámara
    row:EnableMouseWheel(entry.preview == true)
    local color = entry.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[entry.class]
    row.who:SetText(color and ("|c" .. color.colorStr .. entry.name .. "|r") or entry.name)

    -- Solo el personaje conectado puede usar la skill.
    local castable = entry.current and skill.kind == "spell" and not entry.preview
    row:SetAttribute("type1", castable and "spell" or nil)
    row:SetAttribute("spell1", castable and (C_Spell.GetSpellName(skill.id) or skill.id) or nil)

    if not entry.current then
        row.hint:SetText(L.LOG_IN)
        setGlowColor(row.glow, 0.45, 0.65, 1)
    else
        if skill.kind == "spell" then
            row.hint:SetText(L.CLICK_CAST)
        else
            row.hint:SetText(ns.Core.ProfessionOpen(skill.prof) and L.CLICK_CRAFT or L.CLICK_OPEN)
        end
        setGlowColor(row.glow, 1, 0.82, 0.15)
    end
    row:Show()
    if not row.glow.anim:IsPlaying() then row.glow.anim:Play() end
end

-- En combate no se pueden tocar botones seguros: se actualiza al salir.
function Display.Update()
    if not anchor or InCombatLockdown() then return end
    local entries = ns.preview and ns.Core.PreviewEntries() or ns.Core.ReadyEntries()
    for index, entry in ipairs(entries) do
        rows[index] = rows[index] or createRow(index)
        fill(rows[index], entry)
    end
    for index = #entries + 1, #rows do
        rows[index].entry = nil
        rows[index]:Hide()
    end
    local last = ns.preview and rows[#entries]
    if last then
        grip:ClearAllPoints()
        grip:SetPoint("TOPLEFT", last, "BOTTOMRIGHT", 0, 0)
        updateHelp()
    end
    grip:SetShown(last and true or false)
    help:SetShown(last and true or false)
end

function Display.Init()
    anchor = CreateFrame("Frame", "AltCdTrackerAnchor", UIParent, "SecureHandlerStateTemplate")
    anchor:SetSize(WIDTH, HEIGHT)
    anchor:SetFrameStrata("HIGH")
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)

    grip = CreateFrame("Button", "AltCdTrackerGrip", anchor)
    grip:SetSize(22, 22)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", startResize)
    grip:SetScript("OnMouseUp", function() grip:SetScript("OnUpdate", nil) end)
    grip:Hide()
    help = anchor:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    help:SetPoint("BOTTOM", anchor, "TOP", 0, 16)
    help:Hide()

    Display.ApplyPosition()
    RegisterStateDriver(anchor, "visibility", "[combat] hide; show")
end
