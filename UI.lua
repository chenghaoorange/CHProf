-- CHProfessionHelper (CHProf) 现代暗黑鎏金 UI 模块 v2.2
-- 设计原则：克制留白、按钮归位、一眼看清
-- 1. 去掉拍卖行自动弹出的简洁版窗口，改为在拍卖行右上角嵌入精致的 [CHProf 助手] 按钮
-- 2. 记忆用户上次操作的专业、目标点数与主窗口显隐状态（关闭/隐藏了，下次打开AH就保持隐藏）
-- 3. 整理主界面布局：区间与策略归左、花费与扫拍/购买大按钮归右、重算/历史归入路线栏标题

local _, ns = ...
local L = function(s) return (ns.L and ns.L(s)) or s end

local UI = {
    selectedProf = "Alchemy",
    frame = nil,
    ahToggleBtn = nil,
    profToggleBtn = nil,
    minimapBtn = nil,
    routeRows = {},
    mainShopRows = {},
    profTabs = {},
}
ns.UI = UI

local C = {
    bg          = { 0.06, 0.07, 0.10, 0.96 },
    headerBg    = { 0.09, 0.11, 0.16, 0.98 },
    card        = { 0.10, 0.12, 0.17, 0.92 },
    cardDark    = { 0.07, 0.08, 0.12, 0.95 },
    rowOdd      = { 0.11, 0.13, 0.20, 0.50 },
    rowEven     = { 0.08, 0.10, 0.15, 0.30 },
    rowHover    = { 0.20, 0.25, 0.36, 0.78 },
    border      = { 0.28, 0.34, 0.46, 0.85 },
    accent      = { 0.95, 0.78, 0.25, 0.95 },
    btnNormal   = { 0.14, 0.17, 0.24, 0.95 },
    btnHover    = { 0.22, 0.27, 0.38, 0.98 },
    btnPrimary  = { 0.62, 0.46, 0.10, 0.95 },
    btnPrimHov  = { 0.78, 0.58, 0.14, 0.98 },
    btnAction   = { 0.12, 0.46, 0.36, 0.95 },
    btnActHov   = { 0.16, 0.58, 0.45, 0.98 },

    hexGold     = "|cffffd100",
    hexGreen    = "|cff33dd66",
    hexRed      = "|cffff5555",
    hexBlue     = "|cff66ccff",
    hexPurple   = "|cffc888ff",
    hexOrange   = "|cffff8822",
    hexYellow   = "|cffffdd33",
    hexGrey     = "|cff8c93a4",
    hexWhite    = "|cffeaeef7",
}

local QUALITY_HEX = {
    [0] = "|cff9d9d9d",
    [1] = "|cffeaeef7",
    [2] = "|cff1eff00",
    [3] = "|cff0070dd",
    [4] = "|cffa335ee",
    [5] = "|cffff8000",
}

local SKILL_COLOR_HEX = {
    orange = "|cffff8822",
    yellow = "|cffffdd33",
    green  = "|cff44dd66",
}

local FLAT_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Buttons\\WHITE8x8",
    edgeSize = 1,
}

local function CreateStyledFrame(frameType, name, parent, bgCol, borderCol)
    local ok, f = pcall(CreateFrame, frameType, name, parent, "BackdropTemplate")
    if not ok or not f then
        f = CreateFrame(frameType, name, parent)
    end
    if f.SetBackdrop then
        f:SetBackdrop(FLAT_BACKDROP)
        local bg = bgCol or C.card
        local bd = borderCol or C.border
        f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.95)
        f:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 0.85)
    end
    return f
end

local function SetFontSize(fs, size, flags)
    if not fs then return end
    local font = STANDARD_TEXT_FONT or "Fonts\\ARKai_T.ttf"
    fs:SetFont(font, size or 13, flags or "")
end

local function CreateFlatButton(parent, width, height, text, style, fontSize)
    local normalCol = C.btnNormal
    local hoverCol = C.btnHover
    local borderCol = C.border
    local textCol = { 0.92, 0.94, 0.98 }

    if style == "primary" then
        normalCol = C.btnPrimary
        hoverCol = C.btnPrimHov
        borderCol = C.accent
        textCol = { 1.0, 0.96, 0.85 }
    elseif style == "action" then
        normalCol = C.btnAction
        hoverCol = C.btnActHov
        borderCol = { 0.25, 0.78, 0.58, 0.95 }
        textCol = { 0.94, 1.0, 0.96 }
    end

    local btn = CreateStyledFrame("Button", nil, parent, normalCol, borderCol)
    btn:SetSize(width, height)
    btn._normalCol = normalCol
    btn._hoverCol = hoverCol
    btn._borderCol = borderCol

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(label, fontSize or 12)
    label:SetPoint("CENTER", 0, 0)
    label:SetTextColor(textCol[1], textCol[2], textCol[3])
    label:SetText(text or "")
    btn.label = label

    function btn:SetText(t)
        self.label:SetText(t)
    end

    function btn:SetActive(active)
        self._isActive = active
        if not self.SetBackdropColor then return end
        if active then
            self:SetBackdropColor(0.24, 0.20, 0.08, 0.98)
            self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            self.label:SetTextColor(1, 0.85, 0.20)
        else
            self:SetBackdropColor(self._normalCol[1], self._normalCol[2], self._normalCol[3], self._normalCol[4])
            self:SetBackdropBorderColor(self._borderCol[1], self._borderCol[2], self._borderCol[3], self._borderCol[4])
            self.label:SetTextColor(textCol[1], textCol[2], textCol[3])
        end
    end

    btn:SetScript("OnEnter", function(self)
        if self.SetBackdropColor and not self._isActive then
            self:SetBackdropColor(self._hoverCol[1], self._hoverCol[2], self._hoverCol[3], self._hoverCol[4])
            self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
        end
        if self.tooltipText then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.tooltipTitle or "提示", 1, 0.82, 0)
            GameTooltip:AddLine(self.tooltipText, 0.88, 0.90, 0.95, true)
            GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function(self)
        if self.SetBackdropColor and not self._isActive then
            self:SetBackdropColor(self._normalCol[1], self._normalCol[2], self._normalCol[3], self._normalCol[4])
            self:SetBackdropBorderColor(self._borderCol[1], self._borderCol[2], self._borderCol[3], self._borderCol[4])
        end
        if self.tooltipText then
            GameTooltip:Hide()
        end
    end)

    return btn
end

local function CreateFlatEditBox(parent, width, height, defaultText)
    local wrap = CreateStyledFrame("Frame", nil, parent, C.cardDark, C.border)
    wrap:SetSize(width, height)

    local eb = CreateFrame("EditBox", nil, wrap)
    eb:SetAllPoints(wrap)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(3)
    eb:SetJustifyH("CENTER")
    local font = STANDARD_TEXT_FONT or "Fonts\\ARKai_T.ttf"
    eb:SetFont(font, 13, "")
    eb:SetTextColor(1, 0.86, 0.25)
    eb:SetText(defaultText or "1")

    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if UI.GenerateAndShow then UI:GenerateAndShow() end
    end)
    eb:SetScript("OnEditFocusGained", function()
        if wrap.SetBackdropBorderColor then
            wrap:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
        end
    end)
    eb:SetScript("OnEditFocusLost", function()
        if wrap.SetBackdropBorderColor then
            wrap:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], C.border[4])
        end
    end)

    wrap.edit = eb
    return eb, wrap
end

local function CreateTogglePill(parent, text, getFn, setFn, tooltip)
    local btn = CreateFlatButton(parent, 86, 22, text, "normal", 11)
    btn.tooltipTitle = text
    btn.tooltipText = tooltip
    local function syncVisual()
        local on = getFn()
        btn:SetActive(on)
        btn:SetText((on and "✓ " or "○ ") .. text)
    end
    btn:SetScript("OnClick", function()
        setFn(not getFn())
        syncVisual()
        UI:GenerateAndShow()
    end)
    btn.Sync = syncVisual
    syncVisual()
    return btn
end

-- 小地图快捷按钮
function UI:CreateMinimapButton()
    if self.minimapBtn or not Minimap then return end
    local btn = CreateFrame("Button", "CHPH_MinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)

    local angle = math.rad((ns.db and ns.db.minimapAngle) or 215)
    local function updatePos()
        local r = 80
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
    end
    updatePos()

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    icon:SetTexture("Interface\\AddOns\\CHProfessionHelper\\icon")

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    btn:RegisterForClicks("LeftButtonUp")
    btn:RegisterForDrag("LeftButton")

    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            angle = math.atan2(cy - my, cx - mx)
            if ns.db then ns.db.minimapAngle = math.deg(angle) end
            updatePos()
        end)
    end)
    btn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function()
        self:Toggle()
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("CHProf - 专业助手", 1, 0.82, 0)
        GameTooltip:AddLine("点击: 打开/关闭规划主窗口", 0.9, 0.92, 0.96)
        GameTooltip:AddLine("拖动: 调整图标位置", 0.65, 0.70, 0.80)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.minimapBtn = btn
end

function UI:Init()
    if ns.Scanner and ns.Scanner.SyncCharacterSkills then
        ns.Scanner:SyncCharacterSkills()
    end
    -- 优先恢复上次操作的专业；若无记录则默认选第一个未满级制造专业
    if ns.db and ns.db.lastProf then
        self.selectedProf = ns.db.lastProf
    elseif ns.db and ns.db.charSkills then
        for _, p in ipairs(ns.Professions) do
            local cs = ns.db.charSkills[p.key]
            if cs and cs.rank and cs.rank > 0 and cs.rank < 300 then
                self.selectedProf = p.key
                break
            end
        end
    end
    self:CreateMinimapButton()
end

function UI:GetProfMeta(profKey)
    for _, p in ipairs(ns.Professions) do
        if p.key == profKey then return p end
    end
    return ns.Professions[1]
end

function UI:GetSkillRange()
    local s, t = 1, (ns.db and ns.db.lastTarget) or 300
    if self.startBox and self.targetBox then
        s = tonumber(self.startBox:GetText()) or 1
        t = tonumber(self.targetBox:GetText()) or 300
    else
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[self.selectedProf]
        s = (cs and cs.rank and cs.rank > 0) and cs.rank or 1
    end
    return math.max(1, math.min(300, s)), math.max(1, math.min(300, t))
end

function UI:SelectProfession(profKey)
    self.selectedProf = profKey
    if ns.db then ns.db.lastProf = profKey end

    if C_Item and C_Item.RequestLoadItemDataByID then
        for _, r in ipairs(ns.GetRecipesForProfession(profKey)) do
            if r.recipeItemID then pcall(C_Item.RequestLoadItemDataByID, r.recipeItemID) end
            if r.outID then pcall(C_Item.RequestLoadItemDataByID, r.outID) end
        end
    end
    if ns.Scanner and ns.Scanner.SyncCharacterSkills then
        ns.Scanner:SyncCharacterSkills()
    end
    local cs = ns.db and ns.db.charSkills and ns.db.charSkills[profKey]
    if cs and cs.rank and cs.rank > 0 then
        local cur = math.min(299, cs.rank)
        if self.startBox then self.startBox:SetText(tostring(cur)) end
    else
        if self.startBox then self.startBox:SetText("1") end
    end
    local locked = ns.db and ns.db.lockedPlans and ns.db.lockedPlans[profKey]
    if locked and locked.targetSkill and self.targetBox then
        self.targetBox:SetText(tostring(locked.targetSkill))
    end
    self:RefreshProfTabs()
    self:GenerateAndShow()
end

function UI:RefreshProfTabs()
    for pKey, tab in pairs(self.profTabs) do
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[pKey]
        local meta = self:GetProfMeta(pKey)
        local pDisplay = L(meta.name)
        if cs and cs.rank and cs.rank > 0 then
            tab:SetText(ns.IconText(meta.icon, string.format("%s |cff33dd66%d|r", pDisplay, cs.rank), 14))
        else
            tab:SetText(ns.IconText(meta.icon, pDisplay, 14))
        end
        tab:SetActive(pKey == self.selectedProf)
    end
end

function UI:GetScanTimeText(profKey)
    local ts = (ns.db and ns.db.lastProfScanTime and ns.db.lastProfScanTime[profKey]) or (ns.db and ns.db.lastScanTime)
    if not ts then
        return C.hexGrey .. "参考价 (未扫AH)|r"
    end
    local diff = math.max(0, time() - ts)
    local clockStr = date("%H:%M:%S", ts)
    if diff < 600 then
        return string.format("%s%s (最新)|r", C.hexGreen, clockStr)
    elseif diff < 3600 then
        return string.format("%s%s (%d分前)|r", C.hexYellow, clockStr, math.floor(diff / 60))
    else
        return string.format("%s%s (建议重扫)|r", C.hexOrange, clockStr)
    end
end

-- ============================================================================
-- 完整版主窗口 (860 x 560) — 布局清爽、按钮归位
-- ============================================================================
function UI:CreateMainFrame()
    if self.frame then return self.frame end

    local f = CreateStyledFrame("Frame", "CHPH_MainFrame", UIParent, C.bg, C.border)
    f:SetSize(860, 564)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("HIGH")
    f:Hide()

    if UISpecialFrames then
        table.insert(UISpecialFrames, "CHPH_MainFrame")
    end

    -- 用户关闭/隐藏主窗口时记住状态（下次打开 AH 保持隐藏）
    f:SetScript("OnHide", function()
        if ns.db and not self._systemHiding then
            ns.db.lastMainShown = false
        end
    end)
    f:SetScript("OnShow", function()
        if ns.db then
            ns.db.lastMainShown = true
        end
    end)

    -- 1. 顶部标题栏
    local header = CreateStyledFrame("Frame", nil, f, C.headerBg, { 0.22, 0.26, 0.36, 0.9 })
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(38)

    local goldLine = header:CreateTexture(nil, "OVERLAY")
    goldLine:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.85)
    goldLine:SetPoint("BOTTOMLEFT", 0, 0)
    goldLine:SetPoint("BOTTOMRIGHT", 0, 0)
    goldLine:SetHeight(2)

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(22, 22)
    logo:SetPoint("LEFT", 12, 0)
    logo:SetTexture("Interface\\AddOns\\CHProfessionHelper\\icon")

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(title, 15)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(C.hexGold .. L("CHProf - 专业助手") .. "|r")

    local closeBtn = CreateFlatButton(header, 24, 22, "×", "normal", 15)
    closeBtn:SetPoint("RIGHT", -8, 0)
    closeBtn:SetScript("OnClick", function()
        f:Hide()
    end)

    local autoOpenBtn = CreateTogglePill(header, L("自动弹出"),
        function() return ns.db.settings.autoOpenOnProf ~= false end,
        function(v)
            ns.db.settings.autoOpenOnProf = v
            ns.db.settings.autoShowOnAH = v
        end,
        "开启后，打开未满300级的专业或拍卖行时自动弹出 CHProf；关闭后仅通过按钮手动打开。"
    )
    autoOpenBtn:SetSize(82, 20)
    autoOpenBtn:SetPoint("RIGHT", closeBtn, "LEFT", -8, 0)

    local scanTimeBadge = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(scanTimeBadge, 12)
    scanTimeBadge:SetPoint("RIGHT", autoOpenBtn, "LEFT", -12, 0)
    scanTimeBadge:SetText("物价: -")
    self.scanTimeBadge = scanTimeBadge

    -- 2. 9大专业图标导航栏
    local navBar = CreateFrame("Frame", nil, f)
    navBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 12, -8)
    navBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -12, -8)
    navBar:SetHeight(28)

    local tabW = 89
    local prevTab = nil
    for i, p in ipairs(ns.Professions) do
        local tab = CreateFlatButton(navBar, tabW, 28, ns.IconText(p.icon, p.name, 14), "normal", 12)
        if i == 1 then
            tab:SetPoint("LEFT", navBar, "LEFT", 0, 0)
        else
            tab:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        end
        tab:SetScript("OnClick", function()
            self:SelectProfession(p.key)
        end)
        self.profTabs[p.key] = tab
        prevTab = tab
    end

    -- 3. 中部精简操作栏（左卡：区间与4个策略开关；右卡：花费看板与2个动作大按钮）
    local ctrlCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    ctrlCard:SetSize(416, 68)
    ctrlCard:SetPoint("TOPLEFT", navBar, "BOTTOMLEFT", 0, -8)

    local lblCur = ctrlCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    SetFontSize(lblCur, 12)
    lblCur:SetPoint("TOPLEFT", 12, -11)
    lblCur:SetText(C.hexGrey .. L("冲点区间") .. "|r")

    local startBox, startWrap = CreateFlatEditBox(ctrlCard, 44, 22, "1")
    startWrap:SetPoint("LEFT", lblCur, "RIGHT", 8, 0)
    self.startBox = startBox

    local arrowLbl = ctrlCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(arrowLbl, 12)
    arrowLbl:SetPoint("LEFT", startWrap, "RIGHT", 5, 0)
    arrowLbl:SetText(C.hexGold .. "→|r")

    local targetBox, targetWrap = CreateFlatEditBox(ctrlCard, 44, 22, tostring((ns.db and ns.db.lastTarget) or 300))
    targetWrap:SetPoint("LEFT", arrowLbl, "RIGHT", 5, 0)
    self.targetBox = targetBox

    local prevCap = targetWrap
    for _, cap in ipairs({ 75, 150, 225, 300 }) do
        local capBtn = CreateFlatButton(ctrlCard, 42, 22, tostring(cap), "normal", 11)
        capBtn:SetPoint("LEFT", prevCap, "RIGHT", 6, 0)
        capBtn:SetScript("OnClick", function()
            self.targetBox:SetText(tostring(cap))
            self:GenerateAndShow()
        end)
        prevCap = capBtn
    end

    local pillSafe = CreateTogglePill(ctrlCard, "备足90%",
        function() return ns.db.settings.reserveMode == "safe" end,
        function(v) ns.db.settings.reserveMode = v and "safe" or "expected" end,
        "开启后对黄色/绿色看脸区间按90%置信度留足安全材料，争取一次逛拍卖行直接冲到顶。"
    )
    pillSafe:SetPoint("BOTTOMLEFT", ctrlCard, "BOTTOMLEFT", 10, 8)

    local pillRecipeFirst = CreateTogglePill(ctrlCard, "先买配方",
        function() return ns.db.settings.buyRecipeFirst ~= false end,
        function(v) ns.db.settings.buyRecipeFirst = v end,
        "开启后优先购买非训练师配方图纸，防止材料全买了却没买到图纸。"
    )
    pillRecipeFirst:SetPoint("LEFT", pillSafe, "RIGHT", 8, 0)

    local pillStock = CreateTogglePill(ctrlCard, "避开缺货",
        function() return ns.db.settings.avoidLowStock ~= false end,
        function(v) ns.db.settings.avoidLowStock = v end,
        "开启后自动检查拍卖行总挂单库存，若某材料现货不够，自动绕道选择现货充足的路线。"
    )
    pillStock:SetPoint("LEFT", pillRecipeFirst, "RIGHT", 8, 0)

    local pillNet = CreateTogglePill(ctrlCard, "扣除回血",
        function() return ns.db.settings.netRecovery ~= false end,
        function(v) ns.db.settings.netRecovery = v end,
        "开启后自动计算成品卖出(AH扣5%手续费)或卖店的回血金额，按净花费选路。"
    )
    pillNet:SetPoint("LEFT", pillStock, "RIGHT", 8, 0)
    self.togglePills = { pillSafe, pillRecipeFirst, pillStock, pillNet }

    -- 右卡：花费与动作按钮
    local kpiCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    kpiCard:SetSize(412, 68)
    kpiCard:SetPoint("TOPRIGHT", navBar, "BOTTOMRIGHT", 0, -8)

    local costBig = kpiCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(costBig, 12)
    costBig:SetPoint("TOPLEFT", 12, -10)
    costBig:SetWidth(272)
    costBig:SetJustifyH("LEFT")
    costBig:SetText("-")
    self.costText = costBig

    local subStatus = kpiCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(subStatus, 11)
    subStatus:SetPoint("BOTTOMLEFT", kpiCard, "BOTTOMLEFT", 12, 10)
    subStatus:SetText("打开拍卖行后可点击右侧扫描最新物价")
    self.statusText = subStatus

    local scanBtn = CreateFlatButton(kpiCard, 116, 26, L("1. 扫描AH物价"), "primary", 12)
    scanBtn:SetPoint("TOPRIGHT", kpiCard, "TOPRIGHT", -10, -8)
    scanBtn:SetScript("OnClick", function() self:TriggerScan() end)
    self.scanBtn = scanBtn

    local buyBtn = CreateFlatButton(kpiCard, 116, 26, L("2. 买下一项"), "action", 12)
    buyBtn:SetPoint("BOTTOMRIGHT", kpiCard, "BOTTOMRIGHT", -10, 8)
    buyBtn:SetScript("OnClick", function() self:TriggerNextBuy() end)
    self.buyBtn = buyBtn

    -- 扫描进度条
    local progWrap = CreateStyledFrame("Frame", nil, f, C.cardDark, C.accent)
    progWrap:SetPoint("TOPLEFT", ctrlCard, "BOTTOMLEFT", 0, -4)
    progWrap:SetPoint("TOPRIGHT", kpiCard, "BOTTOMRIGHT", 0, -4)
    progWrap:SetHeight(16)
    progWrap:Hide()

    local progBar = CreateFrame("StatusBar", nil, progWrap)
    progBar:SetPoint("TOPLEFT", 1, -1)
    progBar:SetPoint("BOTTOMRIGHT", -1, 1)
    progBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    progBar:SetStatusBarColor(0.88, 0.68, 0.16, 0.9)
    progBar:SetMinMaxValues(0, 100)
    progBar:SetValue(0)

    local progTxt = progBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    SetFontSize(progTxt, 11)
    progTxt:SetPoint("CENTER", 0, 0)
    progWrap.bar = progBar
    progWrap.txt = progTxt
    self.progWrap = progWrap

    table.insert(self.togglePills, autoOpenBtn)
    -- 4. 下半区：左右双栏卡片
    local leftCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    leftCard:SetSize(416, 396)
    leftCard:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)

    local leftHdr = CreateStyledFrame("Frame", nil, leftCard, C.headerBg, C.border)
    leftHdr:SetPoint("TOPLEFT", 1, -1)
    leftHdr:SetPoint("TOPRIGHT", -1, -1)
    leftHdr:SetHeight(28)

    local leftTitle = leftHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(leftTitle, 13)
    leftTitle:SetPoint("LEFT", 10, 0)
    leftTitle:SetText(C.hexGold .. L("冲点路线") .. "|r")

    local lockBadge = leftHdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(lockBadge, 11)
    lockBadge:SetPoint("LEFT", leftTitle, "RIGHT", 8, 0)
    lockBadge:SetText("")
    self.lockBadge = lockBadge

    -- 推荐 & 重算 & 历史按钮归入路线栏标题右侧
    local histBtn = CreateFlatButton(leftHdr, 42, 20, L("历史"), "normal", 11)
    histBtn:SetPoint("RIGHT", -6, 0)
    histBtn.tooltipTitle = "历史购买路线"
    histBtn.tooltipText = "查看并选择恢复最近保存的 3 条购买路线"
    histBtn:SetScript("OnClick", function(btn) self:ToggleHistoryMenu(btn) end)

    local recalcBtn = CreateFlatButton(leftHdr, 42, 20, L("重算"), "normal", 11)
    recalcBtn:SetPoint("RIGHT", histBtn, "LEFT", -4, 0)
    recalcBtn.tooltipTitle = "按实时AH物价重新规划"
    recalcBtn.tooltipText = "解除当前路线锁定，按最新扫到的拍卖行物价重新计算最优路线"
    recalcBtn:SetScript("OnClick", function()
        if ns.db and ns.db.lockedPlans then
            ns.db.lockedPlans[self.selectedProf] = nil
        end
        self:GenerateAndShow(true)
    end)

    local recBtn = CreateFlatButton(leftHdr, 42, 20, L("推荐"), "primary", 11)
    recBtn:SetPoint("RIGHT", recalcBtn, "LEFT", -4, 0)
    recBtn.tooltipTitle = "使用插件自带默认推荐路线"
    recBtn.tooltipText = "加载无限服全专业经典省钱推荐路线，结合当前点数与最新物价生成采购清单"
    recBtn:SetScript("OnClick", function()
        if ns.db and ns.db.lockedPlans then
            ns.db.lockedPlans[self.selectedProf] = nil
        end
        self:GenerateAndShow("recommended")
    end)

    local routeScroll = CreateFrame("ScrollFrame", "CHPH_RouteScrollV2", leftCard, "UIPanelScrollFrameTemplate")
    routeScroll:SetPoint("TOPLEFT", leftHdr, "BOTTOMLEFT", 4, -4)
    routeScroll:SetPoint("BOTTOMRIGHT", leftCard, "BOTTOMRIGHT", -26, 6)

    local routeContent = CreateFrame("Frame", nil, routeScroll)
    routeContent:SetSize(384, 400)
    routeScroll:SetScrollChild(routeContent)
    self.routeContent = routeContent

    -- 右栏：采购清单
    local rightCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    rightCard:SetSize(412, 396)
    rightCard:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

    local rightHdr = CreateStyledFrame("Frame", nil, rightCard, C.headerBg, C.border)
    rightHdr:SetPoint("TOPLEFT", 1, -1)
    rightHdr:SetPoint("TOPRIGHT", -1, -1)
    rightHdr:SetHeight(28)

    local rightTitle = rightHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(rightTitle, 13)
    rightTitle:SetPoint("LEFT", 10, 0)
    rightTitle:SetText(C.hexGold .. L("采购清单") .. "|r")

    local rightHint = rightHdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(rightHint, 11)
    rightHint:SetPoint("RIGHT", -10, 0)
    rightHint:SetText("")
    self.shopSummaryText = rightHint

    local shopScroll = CreateFrame("ScrollFrame", "CHPH_ShopScrollV2", rightCard, "UIPanelScrollFrameTemplate")
    shopScroll:SetPoint("TOPLEFT", rightHdr, "BOTTOMLEFT", 4, -4)
    shopScroll:SetPoint("BOTTOMRIGHT", rightCard, "BOTTOMRIGHT", -26, 6)

    local shopContent = CreateFrame("Frame", nil, shopScroll)
    shopContent:SetSize(380, 400)
    shopScroll:SetScrollChild(shopContent)
    self.mainShopContent = shopContent

    self.frame = f
    self:SelectProfession(self.selectedProf)
    return f
end

-- ============================================================================
-- 拍卖行顶部快捷入口按钮 (取代原来的简洁版窗口)
-- ============================================================================
function UI:EnsureAHToggleButton()
    local ahFrame = AuctionHouseFrame or AuctionFrame
    if not ahFrame then return nil end
    if self.ahToggleBtn then return self.ahToggleBtn end

    local btn = CreateFlatButton(ahFrame, 96, 22, ns.IconText("Interface\\AddOns\\CHProfessionHelper\\icon", "CHProf", 14), "primary", 12)
    btn:SetPoint("TOPRIGHT", ahFrame, "TOPRIGHT", -34, -3)
    btn:SetFrameLevel(ahFrame:GetFrameLevel() + 10)
    btn.tooltipTitle = "CHProf 专业助手"
    btn.tooltipText = "点击打开或隐藏 CHProf 专业冲点规划与一键采购窗口"
    btn:SetScript("OnClick", function()
        self:Toggle()
    end)

    self.ahToggleBtn = btn
    return btn
end

-- 专业技能窗口顶部手动打开按钮（无论是否开启自动弹出、或是否满300级，随时点击手动打开）
function UI:EnsureProfToggleButton()
    local pf = ProfessionsFrame or TradeSkillFrame
    if not pf then return nil end
    if self.profToggleBtn then return self.profToggleBtn end

    local btn = CreateFlatButton(pf, 78, 22, ns.IconText("Interface\\AddOns\\CHProfessionHelper\\icon", "CHProf", 14), "primary", 11)
    btn:SetPoint("TOPRIGHT", pf, "TOPRIGHT", -14, -34)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel(pf:GetFrameLevel() + 20)
    btn:Show()
    btn.tooltipTitle = "CHProf 专业助手"
    btn.tooltipText = "点击手动打开或隐藏 CHProf 专业冲点助手"
    btn:SetScript("OnClick", function()
        if ns.Scanner and ns.Scanner.SyncTradeSkill then
            local pk = ns.Scanner:SyncTradeSkill(true)
            if pk then self.selectedProf = pk end
        end
        self:Toggle()
        if self.frame and self.frame:IsShown() and pf:IsShown() then
            self.frame:ClearAllPoints()
            self.frame:SetPoint("TOPLEFT", pf, "TOPRIGHT", 8, 0)
        end
    end)

    self.profToggleBtn = btn
    return btn
end

-- ============================================================================
-- 扫描与连点购买
-- ============================================================================
function UI:TriggerScan()
    if self.progWrap then
        self.progWrap:Show()
        self.progWrap.bar:SetValue(5)
        self.progWrap.txt:SetText("准备扫描拍卖行...")
    end

    ns.Scanner:StartScan(self.selectedProf, function(idx, total, label)
        local pct = math.floor((idx / math.max(1, total)) * 100)
        if self.progWrap then
            self.progWrap:Show()
            self.progWrap.bar:SetValue(pct)
            self.progWrap.txt:SetText(string.format("%s (%d%%)", tostring(label or ""), pct))
        end
    end, function()
        if self.progWrap then
            self.progWrap:Hide()
        end
        self:GenerateAndShow(true)
    end)
end

function UI:LockCurrentPlan(plan)
    if not plan or not ns.db then return end
    ns.db.lockedPlans = ns.db.lockedPlans or {}
    if ns.db.lockedPlans[plan.profKey] == plan then return end

    plan.lockedAt = time()
    ns.db.lockedPlans[plan.profKey] = plan

    ns.db.planHistoryByProf = ns.db.planHistoryByProf or {}
    local hist = ns.db.planHistoryByProf[plan.profKey] or {}
    ns.db.planHistoryByProf[plan.profKey] = hist
    for i = #hist, 1, -1 do
        if hist[i].lockedAt == plan.lockedAt then
            table.remove(hist, i)
        end
    end
    table.insert(hist, 1, plan)
    while #hist > 3 do
        table.remove(hist)
    end
end

-- 点击“历史”按钮弹出当前选中专业最近3条历史路线菜单供查看与切换（不跨专业）
function UI:ToggleHistoryMenu(anchorBtn)
    local hist = ns.db and ns.db.planHistoryByProf and ns.db.planHistoryByProf[self.selectedProf]
    if not hist or #hist == 0 then
        local meta = self:GetProfMeta(self.selectedProf)
        ns.Print(string.format("[%s] 暂无历史购买路线记录。", meta.name))
        return
    end

    if not self.histMenu then
        local menu = CreateStyledFrame("Frame", "CHPH_HistoryMenu", self.frame or UIParent, C.bg, C.accent)
        menu:SetFrameStrata("DIALOG")
        menu:EnableMouse(true)
        menu:Hide()
        menu.rows = {}

        local hdr = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        SetFontSize(hdr, 11)
        hdr:SetPoint("TOPLEFT", 8, -6)
        hdr:SetText(C.hexGold .. "最近保存的购买路线 (最多3条):|r")
        self.histMenu = menu
    end

    local menu = self.histMenu
    if menu:IsShown() then
        menu:Hide()
        return
    end

    for _, r in ipairs(menu.rows) do r:Hide() end
    local count = math.min(3, #hist)
    menu:SetSize(288, 26 + count * 28 + 6)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchorBtn, "BOTTOMRIGHT", 0, -4)

    for i = 1, count do
        local p = hist[i]
        local row = menu.rows[i]
        if not row then
            row = CreateFlatButton(menu, 272, 24, "", "normal", 11)
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", 6, 0)
            row.label:SetJustifyH("LEFT")
            menu.rows[i] = row
        end
        local meta = self:GetProfMeta(p.profKey)
        local timeStr = p.lockedAt and date("%H:%M", p.lockedAt) or ""
        row:SetText(string.format("%s  %d→%d  %s  |cff8c93a4%s|r",
            ns.IconText(meta.icon, meta.name, 13), p.startSkill or 1, p.targetSkill or 300,
            ns.FormatGoldShort(p.totalCost or 0), timeStr))
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 8, -24 - (i - 1) * 28)
        row:SetScript("OnClick", function()
            menu:Hide()
            self.selectedProf = p.profKey
            if ns.db then
                ns.db.lastProf = p.profKey
                ns.db.lastTarget = p.targetSkill or 300
                ns.db.lockedPlans[p.profKey] = p
            end
            if self.startBox then self.startBox:SetText(tostring(p.startSkill or 1)) end
            if self.targetBox then self.targetBox:SetText(tostring(p.targetSkill or 300)) end
            self:GenerateAndShow()
        end)
        row:Show()
    end

    menu:Show()
end

function UI:RefreshLockedPlanCounts(plan)
    local curSkill = plan.startSkill or 1
    local cs = ns.db and ns.db.charSkills and ns.db.charSkills[plan.profKey]
    if cs and cs.rank and cs.rank > curSkill then
        curSkill = cs.rank
    end

    local remDemands = {}
    for _, st in ipairs(plan.steps or {}) do
        if st.recipe then
            if st.isToolStep then
                local alreadyHas = st.toolItemID and ns.Scanner and (ns.Scanner:GetOwnedCount(st.toolItemID) > 0)
                if not alreadyHas then
                    for _, reg in ipairs(st.recipe.regs or {}) do
                        remDemands[reg[1]] = (remDemands[reg[1]] or 0) + (st.crafts or 1) * reg[2]
                    end
                end
            elseif st.isSubCraft then
                if st.fromSkill >= curSkill then
                    for _, reg in ipairs(st.recipe.regs or {}) do
                        remDemands[reg[1]] = (remDemands[reg[1]] or 0) + (st.crafts or 1) * reg[2]
                    end
                end
            elseif st.toSkill > curSkill then
                local sFrom = math.max(st.fromSkill, curSkill)
                local remCrafts = st.crafts or 1
                if sFrom > st.fromSkill and ns.Planner and ns.Planner.CalcSegmentCrafts then
                    local c = ns.Planner:CalcSegmentCrafts(st.recipe, sFrom, st.toSkill, plan.reserveMode)
                    if c then remCrafts = c end
                end
                for _, reg in ipairs(st.recipe.regs or {}) do
                    remDemands[reg[1]] = (remDemands[reg[1]] or 0) + remCrafts * reg[2]
                end
            end
        end
    end

    local total = 0
    for _, rec in ipairs(plan.recipeList or {}) do
        local learned = ns.Planner and ns.Planner.IsRecipeLearned and ns.Planner:IsRecipeLearned(plan.profKey, { id = 0, name = rec.forRecipe })
        local owned = (not learned and ns.Scanner and ns.Scanner:GetOwnedCount(rec.itemID)) or 0
        if not learned and owned == 0 then
            total = total + (rec.price or 0)
        end
    end

    for _, item in ipairs(plan.shoppingList or {}) do
        local owned = ns.Scanner and ns.Scanner:GetOwnedCount(item.itemID) or 0
        local reqNow = (curSkill > (plan.startSkill or 1)) and (remDemands[item.itemID] or 0) or (item.count or 0)
        item.owned = owned
        item.needToBuy = math.max(0, reqNow - owned)
        item.totalCost = item.needToBuy * (item.unitPrice or 0)
        total = total + item.totalCost
    end
    plan.totalCost = math.floor(total / 100) * 100
    plan.netFinalCost = math.max(0, plan.totalCost - math.floor((plan.recoveryTotal or 0) / 100) * 100)
    return plan
end

function UI:TriggerNextBuy()
    local plan = ns.db and ns.db.lastPlan
    if plan and plan.profKey == self.selectedProf then
        self:LockCurrentPlan(plan)
    end
    local entry, idx, total = ns.Scanner:SearchNextBuyItem()
    if entry then
        if self.statusText then
            self.statusText:SetText(string.format("%s采购(%d/%d): %s ×%d|r", C.hexGreen, idx, total, entry.name, math.max(1, entry.count - (entry.bought or 0))))
        end
    else
        self:GenerateAndShow()
    end
end

-- ============================================================================
-- 渲染左侧：冲点路线
-- ============================================================================
function UI:RenderRouteRows(plan)
    if not self.routeContent then return end
    for _, row in ipairs(self.routeRows) do row:Hide() end

    local curSkill = plan.startSkill or 1
    local cs = ns.db and ns.db.charSkills and ns.db.charSkills[plan.profKey]
    if cs and cs.rank and cs.rank > curSkill then
        curSkill = cs.rank
    end

    local steps = {}
    for _, st in ipairs(plan.steps or {}) do
        if st.isToolStep then
            local alreadyHas = st.toolItemID and ns.Scanner and (ns.Scanner:GetOwnedCount(st.toolItemID) > 0)
            if not alreadyHas then
                table.insert(steps, st)
            end
        elseif st.isSubCraft then
            if st.fromSkill >= curSkill then
                table.insert(steps, st)
            end
        elseif st.toSkill > curSkill then
            if st.recipe and curSkill > st.fromSkill then
                local copy = {}
                for k, v in pairs(st) do copy[k] = v end
                copy.fromSkill = curSkill
                if ns.Planner and ns.Planner.CalcSegmentCrafts then
                    local c, sumMu, cStart = ns.Planner:CalcSegmentCrafts(copy.recipe, curSkill, copy.toSkill, plan.reserveMode)
                    if c then
                        copy.crafts = c
                        copy.expectedCrafts = sumMu
                        copy.color = cStart
                    end
                end
                table.insert(steps, copy)
            else
                table.insert(steps, st)
            end
        end
    end

    local rowW = 384
    local rowH = 28
    local y = -2

    for i, st in ipairs(steps) do
        local row = self.routeRows[i]
        if not row then
            row = CreateStyledFrame("Button", nil, self.routeContent, C.rowOdd, { 0, 0, 0, 0 })
            row:SetSize(rowW, rowH)

            row.badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.badge, 12)
            row.badge:SetPoint("LEFT", 6, 0)
            row.badge:SetWidth(66)
            row.badge:SetJustifyH("LEFT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            SetFontSize(row.nameText, 12)
            row.nameText:SetPoint("LEFT", row.badge, "RIGHT", 4, 0)
            row.nameText:SetWidth(202)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.countText, 12)
            row.countText:SetPoint("LEFT", row.nameText, "RIGHT", 4, 0)
            row.countText:SetWidth(44)
            row.countText:SetJustifyH("RIGHT")

            row.costText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            SetFontSize(row.costText, 11)
            row.costText:SetPoint("RIGHT", -6, 0)
            row.costText:SetWidth(52)
            row.costText:SetJustifyH("RIGHT")

            row:SetScript("OnEnter", function(self)
                if self.SetBackdropColor then
                    self:SetBackdropColor(C.rowHover[1], C.rowHover[2], C.rowHover[3], C.rowHover[4])
                end
                local step = self._step
                if step and step.recipe then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if GameTooltip.SetSpellByID then
                        pcall(GameTooltip.SetSpellByID, GameTooltip, step.recipe.id)
                    else
                        GameTooltip:AddLine(step.recipe.name, 1, 0.82, 0)
                    end
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(string.format("冲点区间: %d → %d  (变色: 橙%d / 黄%d / 绿%d / 灰%d)",
                        step.fromSkill, step.toSkill, step.recipe.o, step.recipe.y, step.recipe.g, step.recipe.gr), 0.55, 0.82, 1)
                    GameTooltip:AddLine(string.format("建议制作: %d 次  (数学期望 %.1f 次)", step.crafts or 1, step.expectedCrafts or 1), 0.3, 0.9, 0.45)
                    GameTooltip:AddLine("单次所需材料:", 1, 0.82, 0)
                    for _, reg in ipairs(step.recipe.regs or {}) do
                        local it = ns.Items[reg[1]]
                        local rName = (it and it.name) or ("物品#" .. reg[1])
                        local p, src = ns.Planner:GetDirectUnitPrice(reg[1])
                        local pStr = p and string.format("%s [%s]", ns.FormatGoldShort(p), src) or "参考价"
                        GameTooltip:AddLine(string.format("  • %s ×%d  (%s)", rName, reg[2], pStr), 0.9, 0.9, 0.95)
                    end
                    if step.recipe.recipeItemID and ns.VendorLocs and ns.VendorLocs[step.recipe.recipeItemID] then
                        GameTooltip:AddLine("图纸售卖商人:", 0.4, 0.95, 0.5)
                        for _, loc in ipairs(ns.VendorLocs[step.recipe.recipeItemID]) do
                            GameTooltip:AddLine("  • " .. loc, 0.82, 0.95, 0.85)
                        end
                    end
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function(self)
                if self.SetBackdropColor then
                    local base = (self._idx % 2 == 1) and C.rowOdd or C.rowEven
                    self:SetBackdropColor(base[1], base[2], base[3], base[4])
                end
                GameTooltip:Hide()
            end)

            self.routeRows[i] = row
        end

        row._idx = i
        row._step = st
        local base = (i % 2 == 1) and C.rowOdd or C.rowEven
        if row.SetBackdropColor then
            row:SetBackdropColor(base[1], base[2], base[3], base[4])
        end
        row:SetPoint("TOPLEFT", self.routeContent, "TOPLEFT", 0, y)

        if st.missing then
            row.badge:SetText(string.format("%s%d-%d|r", C.hexRed, st.fromSkill, st.toSkill))
            if self.selectedProf == "Mining" then
                row.nameText:SetText(C.hexOrange .. "此区间需野外采矿升至下一熔炼等级|r")
            else
                row.nameText:SetText(C.hexRed .. "暂无可用配方|r")
            end
            row.countText:SetText("-")
            row.costText:SetText("-")
        elseif st.recipe then
            local rec = st.recipe
            if st.isToolStep then
                row.badge:SetText(C.hexPurple .. "[工具]|r")
            elseif st.isSubCraft then
                row.badge:SetText(C.hexBlue .. "[底材]|r")
            else
                local cHex = SKILL_COLOR_HEX[st.color] or C.hexOrange
                row.badge:SetText(string.format("%s%d→%d|r", cHex, st.fromSkill, st.toSkill))
            end

            local tag = ""
            if st.recipeCost and st.recipeCost > 0 then
                tag = (st.recipeSrc == "NPC") and " |cff88ff88[店图]|r" or " |cff66ccff[AH图]|r"
            end
            row.nameText:SetText(ns.IconText(rec.icon, rec.name, 16) .. tag)
            row.countText:SetText(string.format("%s×%d|r", C.hexWhite, st.crafts or 1))
            row.costText:SetText(ns.FormatGoldShort(st.estCost or 0))
        end

        row:Show()
        y = y - (rowH + 2)
    end

    self.routeContent:SetHeight(math.max(340, #steps * (rowH + 2) + 8))
    if self.lockBadge then
        local isLocked = ns.db and ns.db.lockedPlans and ns.db.lockedPlans[self.selectedProf]
        if isLocked then
            self.lockBadge:SetText(C.hexGold .. "[已锁定]|r")
        elseif plan and plan.isRecommended then
            self.lockBadge:SetText(C.hexBlue .. "[推荐路线]|r")
        else
            self.lockBadge:SetText("")
        end
    end
end

-- ============================================================================
-- 渲染右侧：采购清单
-- ============================================================================
function UI:RenderShoppingRows(parent, rowPool, plan, rowWidth)
    if not parent then return end
    for _, r in ipairs(rowPool) do r:Hide() end

    local entries = {}
    local buyRecipeFirst = (ns.db.settings.buyRecipeFirst ~= false)

    for _, rec in ipairs(plan.recipeList or {}) do
        local owned = ns.Scanner:GetOwnedCount(rec.itemID)
        local done = (owned >= 1)
        table.insert(entries, {
            itemID = rec.itemID,
            name = rec.name,
            icon = rec.icon or 134939,
            quality = 2,
            source = rec.source or "AH",
            isRecipe = true,
            owned = owned,
            count = 1,
            needToBuy = done and 0 or 1,
            unitPrice = rec.price,
            totalCost = done and 0 or rec.price,
            stockEnough = true,
            note = "教: " .. tostring(rec.forRecipe or ""),
        })
    end

    for _, item in ipairs(plan.shoppingList or {}) do
        table.insert(entries, item)
    end

    table.sort(entries, function(a, b)
        local aDone = ((a.needToBuy or 0) <= 0)
        local bDone = ((b.needToBuy or 0) <= 0)
        if aDone ~= bDone then return not aDone end

        local aIsNPC = (a.source == "NPC")
        local bIsNPC = (b.source == "NPC")
        if aIsNPC ~= bIsNPC then return not aIsNPC end

        if buyRecipeFirst then
            local aRec = (a.isRecipe == true)
            local bRec = (b.isRecipe == true)
            if aRec ~= bRec then return aRec end
        end

        return (a.totalCost or 0) > (b.totalCost or 0)
    end)

    local rowH = 28
    local y = -2

    for i, entry in ipairs(entries) do
        local row = rowPool[i]
        if not row then
            row = CreateStyledFrame("Frame", nil, parent, C.rowOdd, { 0, 0, 0, 0 })
            row:SetHeight(rowH)
            row:EnableMouse(true)

            row.srcBadge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.srcBadge, 11)
            row.srcBadge:SetPoint("LEFT", 6, 0)
            row.srcBadge:SetWidth(32)
            row.srcBadge:SetJustifyH("LEFT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            SetFontSize(row.nameText, 12)
            row.nameText:SetPoint("LEFT", row.srcBadge, "RIGHT", 2, 0)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.btn = CreateFlatButton(row, 34, 21, "搜", "primary", 11)
            row.btn:SetPoint("RIGHT", -4, 0)

            row.rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.rightText, 11)
            row.rightText:SetPoint("RIGHT", row.btn, "LEFT", -6, 0)
            row.rightText:SetJustifyH("RIGHT")

            row:SetScript("OnEnter", function(self)
                if self.SetBackdropColor then
                    self:SetBackdropColor(C.rowHover[1], C.rowHover[2], C.rowHover[3], C.rowHover[4])
                end
                local e = self._entry
                if e and e.itemID then
                    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                    if GameTooltip.SetItemByID then
                        pcall(GameTooltip.SetItemByID, GameTooltip, e.itemID)
                    else
                        GameTooltip:AddLine(e.name, 1, 0.82, 0)
                    end
                    local tot, bagBank, inMail, boughtNow = ns.Scanner:GetOwnedCount(e.itemID)
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(string.format("总需求: %d  |  当前共拥有: %d  |  还需购买: %d",
                        e.count or 0, tot, e.needToBuy or 0), 0.55, 0.85, 1)
                    GameTooltip:AddLine(string.format("  背包+银行: %d  |  邮箱未取: %d  |  刚拍下: %d",
                        bagBank, inMail, boughtNow), 0.78, 0.82, 0.90)
                    if e.source == "AH" then
                        local ahInfo = ns.Planner:GetAHInfo(e.itemID)
                        local stockStr = (ahInfo and ahInfo.totalQuantity) and tostring(ahInfo.totalQuantity) or "参考价"
                        GameTooltip:AddLine(string.format("AH核算均价: %s  |  AH当前总挂单量: %s",
                            ns.FormatMoney(e.unitPrice or 0, true), stockStr), 1, 0.84, 0.25)
                    elseif e.source == "NPC" then
                        GameTooltip:AddLine("购买渠道: 专业材料商人无限量直购 (" .. ns.FormatMoney(e.unitPrice or 0, true) .. ")", 0.4, 0.95, 0.5)
                    end
                    if ns.VendorLocs and ns.VendorLocs[e.itemID] then
                        GameTooltip:AddLine("售卖NPC位置:", 1, 0.84, 0.25)
                        for _, loc in ipairs(ns.VendorLocs[e.itemID]) do
                            GameTooltip:AddLine("  • " .. loc, 0.78, 0.95, 0.82)
                        end
                    end
                    if e.note then
                        GameTooltip:AddLine("智能提示: " .. e.note, 0.8, 0.65, 1)
                    end
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function(self)
                if self.SetBackdropColor then
                    local base = (self._idx % 2 == 1) and C.rowOdd or C.rowEven
                    self:SetBackdropColor(base[1], base[2], base[3], base[4])
                end
                GameTooltip:Hide()
            end)

            rowPool[i] = row
        end

        row._idx = i
        row._entry = entry
        row:SetWidth(rowWidth)
        local base = (i % 2 == 1) and C.rowOdd or C.rowEven
        if row.SetBackdropColor then
            row:SetBackdropColor(base[1], base[2], base[3], base[4])
        end
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)

        if entry.isRecipe then
            row.srcBadge:SetText("|cff66ccff图纸|r")
        elseif entry.source == "NPC" then
            row.srcBadge:SetText("|cff88ff88商人|r")
        else
            row.srcBadge:SetText("|cffffd100AH|r")
        end

        local qHex = QUALITY_HEX[entry.quality or 1] or C.hexWhite
        local locHint = ""
        if entry.isRecipe and entry.source == "NPC" and ns.VendorLocs and ns.VendorLocs[entry.itemID] and ns.VendorLocs[entry.itemID][1] then
            local zone = ns.VendorLocs[entry.itemID][1]:match("%-%s*(.-)%s*%(") or ns.VendorLocs[entry.itemID][1]:match("%-%s*(.+)")
            if zone and zone ~= "" then
                locHint = " |cff88ff88(" .. zone .. ")|r"
            end
        end
        local dispName = ns.GetLocalizedItemName and ns.GetLocalizedItemName(entry.itemID, entry.name) or entry.name
        row.nameText:SetWidth(196)
        row.nameText:SetText(ns.IconText(entry.icon, qHex .. dispName .. "|r" .. locHint, 16))

        row.rightText:SetWidth(104)
        local needBuy = entry.needToBuy or 0
        if needBuy <= 0 then
            row.rightText:SetText(C.hexGreen .. "✓ 已齐|r")
        elseif entry.source == "AH" and entry.stockEnough == false then
            row.rightText:SetText(string.format("%s缺%d(仅%d)|r", C.hexRed, needBuy, entry.ahStock or 0))
        else
            row.rightText:SetText(string.format("缺%s%d|r  %s", C.hexWhite, needBuy, ns.FormatGoldShort(entry.totalCost)))
        end

        if needBuy > 0 then
            row.btn:Show()
            row.btn:SetScript("OnClick", function()
                local curPlan = ns.db and ns.db.lastPlan
                if curPlan and curPlan.profKey == self.selectedProf then
                    self:LockCurrentPlan(curPlan)
                end
                ns.Scanner:SearchItemInAHUI(entry.itemID, entry.name, needBuy)
            end)
        else
            row.btn:Hide()
        end

        row:Show()
        y = y - (rowH + 2)
    end

    parent:SetHeight(math.max(220, #entries * (rowH + 2) + 8))
    if self.shopSummaryText then
        local ahTodo = 0
        for _, e in ipairs(entries) do
            if e.source == "AH" and (e.needToBuy or 0) > 0 then ahTodo = ahTodo + 1 end
        end
        self.shopSummaryText:SetText(string.format("%s待AH采购 %d 项|r", C.hexGrey, ahTodo))
    end
end

-- ============================================================================
-- 统一规划生成与刷新
-- ============================================================================
function UI:GenerateAndShow(forceRecalc)
    local startSkill, targetSkill = self:GetSkillRange()
    if ns.db then ns.db.lastTarget = targetSkill end
    if self.startBox then self.startBox:SetText(tostring(startSkill)) end
    if self.targetBox then self.targetBox:SetText(tostring(targetSkill)) end

    if self.togglePills then
        for _, p in ipairs(self.togglePills) do p:Sync() end
    end
    self:RefreshProfTabs()

    local locked = (not forceRecalc) and ns.db and ns.db.lockedPlans and ns.db.lockedPlans[self.selectedProf]
    local plan
    if locked then
        plan = self:RefreshLockedPlanCounts(locked)
        ns.db.lastPlan = plan
    elseif forceRecalc == "recommended" then
        plan = ns.Planner:BuildRecommendedPlan(self.selectedProf, startSkill, targetSkill)
    else
        plan = ns.Planner:BuildPlan(self.selectedProf, startSkill, targetSkill)
    end
    ns.Scanner:PrepareBuyQueue(plan)

    if self.scanTimeBadge then
        self.scanTimeBadge:SetText("物价: " .. self:GetScanTimeText(self.selectedProf))
    end

    if self.costText then
        self.costText:SetText(string.format("%s总花费:%s  %s成品回血:-%s\n%s最终净花:%s",
            C.hexGrey, ns.FormatMoney(plan.totalCost, startSkill >= targetSkill),
            C.hexGreen, ns.FormatGoldShort(plan.recoveryTotal or 0),
            C.hexGold, ns.FormatMoney(plan.netFinalCost or 0, true)))
    end

    if self.statusText then
        if startSkill >= targetSkill then
            self.statusText:SetText(C.hexGreen .. "已达到目标点数！|r")
        elseif #plan.lowStockItems > 0 then
            self.statusText:SetText(string.format("%s注意: %d种材料AH库存不足|r", C.hexRed, #plan.lowStockItems))
        elseif plan.savedByOwned > 0 then
            self.statusText:SetText(string.format("%s已有库存省下 %s|r", C.hexBlue, ns.FormatGoldShort(plan.savedByOwned)))
        else
            self.statusText:SetText(C.hexGrey .. "悬停列表项可查看详情、NPC位置与单次材料|r")
        end
    end

    if self.frame and self.frame:IsShown() then
        self:RenderRouteRows(plan)
        self:RenderShoppingRows(self.mainShopContent, self.mainShopRows, plan, 380)
    end
end

function UI:ScheduleRefresh(profKey)
    local mainVis = self.frame and self.frame:IsShown()
    if not mainVis then return end
    if profKey and profKey ~= self.selectedProf then return end

    if self._refreshPending then return end
    self._refreshPending = true
    C_Timer.After(0.35, function()
        self._refreshPending = false
        self:OnInventoryChanged()
    end)
end

function UI:OnInventoryChanged()
    local mainVis = self.frame and self.frame:IsShown()
    if not mainVis then return end

    local plan = (ns.db and ns.db.lockedPlans and ns.db.lockedPlans[self.selectedProf])
        or (ns.db and ns.db.lastPlan and ns.db.lastPlan.profKey == self.selectedProf and ns.db.lastPlan)
    if plan then
        self:RefreshLockedPlanCounts(plan)
        self:RefreshProfTabs()
        self:RenderRouteRows(plan)
        self:RenderShoppingRows(self.mainShopContent, self.mainShopRows, plan, 380)
        if self.costText then
            self.costText:SetText(string.format("%s总花费:%s  %s成品回血:-%s\n%s最终净花:%s",
                C.hexGrey, ns.FormatMoney(plan.totalCost, plan.startSkill >= plan.targetSkill),
                C.hexGreen, ns.FormatGoldShort(plan.recoveryTotal or 0),
                C.hexGold, ns.FormatMoney(plan.netFinalCost or 0, true)))
        end
    else
        self:GenerateAndShow()
    end
end

function UI:Toggle()
    local f = self:CreateMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        if ns.Scanner and ns.Scanner.SyncCharacterSkills then
            ns.Scanner:SyncCharacterSkills()
        end
        f:Show()
        self:GenerateAndShow()
    end
end

function UI:OnTradeSkillOpened(profKey)
    self:EnsureProfToggleButton()
    if not ns.db or not profKey then return end
    if ns.db.settings and ns.db.settings.autoOpenOnProf == false then return end
    local cs = ns.db.charSkills and ns.db.charSkills[profKey]
    local curRank = (cs and cs.rank and cs.rank > 0) and cs.rank or 1
    -- 如果该专业技能已经满 300，不自动弹出助手（需要时可点击专业栏右上角 CHProf 按钮手动打开）
    if curRank >= 300 then return end

    local plan = (ns.db.lockedPlans and ns.db.lockedPlans[profKey])
        or (ns.db.lastPlan and ns.db.lastPlan.profKey == profKey and ns.db.lastPlan)
    local target = (plan and plan.targetSkill) or ns.db.lastTarget or 300

    self.selectedProf = profKey
    ns.db.lastProf = profKey
    local f = self:CreateMainFrame()
    if self.startBox then self.startBox:SetText(tostring(math.min(299, curRank))) end
    if self.targetBox then self.targetBox:SetText(tostring(target)) end

    local pf = ProfessionsFrame or TradeSkillFrame
    if pf and pf:IsShown() then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", pf, "TOPRIGHT", 8, 0)
    end

    f:Show()
    self:GenerateAndShow()
end

function UI:OnAuctionShow()
    self:EnsureAHToggleButton()
    if ns.db and ns.db.settings and ns.db.settings.autoShowOnAH == false then return end
    -- 如果用户上次没有隐藏主窗口且当前专业未满300，打开AH时自动恢复上次操作过的完整版；如果上次隐藏了，就保持隐藏
    if ns.db and ns.db.lastMainShown then
        local curProf = ns.db.lastProf or self.selectedProf
        local cs = ns.db.charSkills and ns.db.charSkills[curProf]
        if cs and cs.rank and cs.rank >= 300 then return end
        local f = self:CreateMainFrame()
        local ahFrame = AuctionHouseFrame or AuctionFrame
        if ahFrame and ahFrame:IsShown() then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", ahFrame, "TOPRIGHT", 6, 0)
        end
        f:Show()
        self:GenerateAndShow()
    end
end

function UI:OnAuctionClosed()
    -- 关闭拍卖行时自动收起主窗口，但不覆盖用户的 lastMainShown 偏好（方便下次进AH继续自动打开）
    if self.frame and self.frame:IsShown() then
        self._systemHiding = true
        self.frame:Hide()
        self._systemHiding = false
    end
    if ns.Scanner then
        ns.Scanner.isScanning = false
    end
    if self.progWrap then
        self.progWrap:Hide()
    end
end
