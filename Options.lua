local _, ns = ...
local L, Skills = ns.L, ns.Skills

local Options = {}
ns.Options = Options

local frame, content, empty
local headers, lines = {}, {}
local notifyCheck, hoursBox, minutesBox

local function createLine()
    local line = CreateFrame("Frame", nil, content)
    line:SetSize(384, 26)
    line.check = CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate")
    line.check:SetSize(24, 24)
    line.check:SetPoint("LEFT", 14, 0)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(20, 20)
    line.icon:SetPoint("LEFT", line.check, "RIGHT", 4, 0)
    line.remove = CreateFrame("Button", nil, line, "UIPanelButtonTemplate")
    line.remove:SetSize(60, 20)
    line.remove:SetPoint("RIGHT", -2, 0)
    line.remove:SetText(L.REMOVE)
    line.status = line:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    line.status:SetPoint("RIGHT", line.remove, "LEFT", -8, 0)
    line.name = line:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    line.name:SetPoint("LEFT", line.icon, "RIGHT", 6, 0)
    line.name:SetPoint("RIGHT", line.status, "LEFT", -6, 0)
    line.name:SetJustifyH("LEFT")
    line.name:SetWordWrap(false)

    line.check:SetScript("OnClick", function(self)
        ns.Core.SetEnabled(line.key, line.id, self:GetChecked())
    end)
    line.remove:SetScript("OnClick", function() ns.Core.Delete(line.key, line.id) end)
    line:EnableMouse(true)
    line:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(self.id)
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", GameTooltip_Hide)
    return line
end

local function statusText(left)
    if not left then return "|cff999999" .. L.UNKNOWN .. "|r" end
    if left > 0 then return "|cffffaa33" .. SecondsToTime(left) .. "|r" end
    return "|cff55ff55" .. L.READY .. "|r"
end

-- Árbol: personaje y debajo sus skills/crafts.
function Options.Refresh()
    if not frame or not frame:IsShown() then return end
    local characters = ns.Core.Characters()
    local y, h, n = 0, 0, 0
    for _, c in ipairs(characters) do
        h = h + 1
        local header = headers[h] or content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        headers[h] = header
        header:ClearAllPoints()
        header:SetPoint("TOPLEFT", 4, -y - 6)
        local color = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
        header:SetText(color and ("|c" .. color.colorStr .. c.name .. "|r") or c.name)
        header:Show()
        y = y + 28
        for _, skill in ipairs(c.skills) do
            n = n + 1
            local line = lines[n] or createLine()
            lines[n] = line
            line.key, line.id = c.key, skill.id
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", 0, -y)
            line.check:SetChecked(skill.enabled)
            line.icon:SetTexture(Skills.Icon(skill.id))
            line.icon:SetDesaturated(not skill.enabled)
            line.name:SetText(Skills.Name(skill.id))
            line.status:SetText(statusText(skill.left))
            line:Show()
            y = y + 26
        end
        y = y + 6
    end
    for i = h + 1, #headers do headers[i]:Hide() end
    for i = n + 1, #lines do lines[i]:Hide() end
    empty:SetShown(h == 0)
    content:SetHeight(math.max(10, y))
end

local function button(text, width)
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    return b
end

-- Aviso previo: casilla + horas + minutos.
local function applyNotify()
    local hours = tonumber(hoursBox:GetText()) or 0
    local minutes = tonumber(minutesBox:GetText()) or 0
    local on = notifyCheck:GetChecked() and true or false
    ns.Core.SetNotify(on, hours, minutes)
    local n = ns.Core.GetNotify()
    hoursBox:SetText(tostring(n.hours))
    minutesBox:SetText(tostring(n.minutes))
    hoursBox:SetEnabled(on)
    minutesBox:SetEnabled(on)
end

function Options.LoadNotify()
    if not notifyCheck then return end
    local n = ns.Core.GetNotify()
    notifyCheck:SetChecked(n.enabled)
    hoursBox:SetText(tostring(n.hours))
    minutesBox:SetText(tostring(n.minutes))
    hoursBox:SetEnabled(n.enabled)
    minutesBox:SetEnabled(n.enabled)
end

local function numberBox(letters)
    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetSize(letters == 3 and 34 or 26, 22)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(letters)
    box:SetJustifyH("CENTER")
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEditFocusLost", applyNotify)
    return box
end

local function createNotify()
    notifyCheck = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    notifyCheck:SetSize(24, 24)
    notifyCheck:SetPoint("BOTTOMLEFT", 14, 94)
    notifyCheck:SetScript("OnClick", applyNotify)
    local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("LEFT", notifyCheck, "RIGHT", 2, 0)
    text:SetText(L.NOTIFY)
    hoursBox = numberBox(3)
    hoursBox:SetPoint("LEFT", text, "RIGHT", 14, 0)
    local h = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    h:SetPoint("LEFT", hoursBox, "RIGHT", 4, 0)
    h:SetText(L.HOURS_SHORT)
    minutesBox = numberBox(2)
    minutesBox:SetPoint("LEFT", h, "RIGHT", 12, 0)
    local m = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    m:SetPoint("LEFT", minutesBox, "RIGHT", 4, 0)
    m:SetText(L.MINUTES_SHORT)
end

local function create()
    frame = CreateFrame("Frame", "AltCdTrackerOptions", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(430, 460)
    frame:SetPoint("LEFT", UIParent, "LEFT", 80, 60)
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("TOP", 0, -5)
    frame.title:SetText(L.OPTIONS)
    tinsert(UISpecialFrames, "AltCdTrackerOptions")

    local scroll = CreateFrame("ScrollFrame", "AltCdTrackerScroll", frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -32)
    scroll:SetPoint("BOTTOMRIGHT", -32, 130)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(384, 10)
    scroll:SetScrollChild(content)
    empty = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    empty:SetPoint("TOPLEFT", 6, -8)
    empty:SetWidth(370)
    empty:SetText(L.EMPTY)

    local label = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    label:SetPoint("BOTTOMLEFT", 18, 70)
    label:SetText(L.ADD_LABEL)
    local box = CreateFrame("EditBox", "AltCdTrackerAddBox", frame, "InputBoxTemplate")
    box:SetSize(300, 22)
    box:SetPoint("BOTTOMLEFT", 22, 42)
    box:SetAutoFocus(false)
    local add = button(L.ADD, 76)
    add:SetPoint("LEFT", box, "RIGHT", 8, 0)
    local function submit()
        if ns.Core.AddSkill(box:GetText()) then
            box:SetText("")
            box:ClearFocus()
        end
    end
    add:SetScript("OnClick", submit)
    box:SetScript("OnEnterPressed", submit)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    -- Mayús+clic sobre un hechizo o receta pega el enlace en la caja.
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        hooksecurefunc(ChatFrameUtil, "InsertLink", function(link) if box:HasFocus() then box:SetText(link) end end)
    elseif ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", function(link) if box:HasFocus() then box:SetText(link) end end)
    end

    local preview = button(L.PREVIEW, 160)
    preview:SetPoint("BOTTOMLEFT", 16, 12)
    preview:SetScript("OnClick", function() Options.SetPreview(not ns.preview) end)
    local reset = button(L.RESET, 140)
    reset:SetPoint("BOTTOMRIGHT", -16, 12)
    reset:SetScript("OnClick", function() ns.Core.ResetPosition() end)

    createNotify()
    Options.LoadNotify()

    frame:SetScript("OnHide", function() Options.SetPreview(false) end)
    frame:Hide()
end

function Options.SetPreview(value)
    ns.preview = value or nil
    ns.Display.Update()
end

function Options.Toggle()
    if not frame then create() end
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
        Options.LoadNotify()
        Options.Refresh()
    end
end
