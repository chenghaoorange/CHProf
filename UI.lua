-- CHProfessionHelper 现代暗黑鎏金 UI 模块 (CH Series Unified Design v2)
-- 视觉与交互特性：
-- 1. 与 CHGoldStats 统一的深邃暗黑卡片 + 鎏金高光扁平化设计，彻底告别简陋原生框体
-- 2. 9大无限服专业图标导航栏，自动识别角色当前专业等级填入起始点数
-- 3. 悬浮原生 GameTooltip（路线行查看法术与单次材料，清单行查看物品详情与背包/银行/邮箱/AH库存分项）
-- 4. 动态扫描进度条、快捷目标胶囊按钮(75/150/225/300)、策略勾选开关与小地图快捷按钮
-- 5. 拍卖行右侧自动吸附的精致简洁版采购面板，支持单行直搜与连点自动填数购齐

local _, ns = ...

local UI = {
    selectedProf = "Alchemy",
    frame = nil,
    miniFrame = nil,
    minimapBtn = nil,
    routeRows = {},
    mainShopRows = {},
    miniShopRows = {},
    profTabs = {},
}
ns.UI = UI

-- CH 系列标志性配色系统（深邃暗黑 + 鎏金点缀）
local C = {
    bg          = { 0.06, 0.07, 0.10, 0.96 },
    headerBg    = { 0.09, 0.11, 0.16, 0.98 },
    card        = { 0.10, 0.12, 0.18, 0.94 },
    cardDark    = { 0.07, 0.08, 0.12, 0.95 },
    rowOdd      = { 0.11, 0.13, 0.20, 0.55 },
    rowEven     = { 0.08, 0.10, 0.15, 0.35 },
    rowHover    = { 0.22, 0.27, 0.38, 0.75 },
    border      = { 0.32, 0.38, 0.52, 0.85 },
    accent      = { 0.95, 0.78, 0.25, 0.95 }, -- 鎏金
    btnNormal   = { 0.15, 0.18, 0.26, 0.95 },
    btnHover    = { 0.23, 0.28, 0.40, 0.98 },
    btnPrimary  = { 0.62, 0.46, 0.10, 0.95 }, -- 鎏金主按钮
    btnPrimHov  = { 0.78, 0.58, 0.14, 0.98 },
    btnAction   = { 0.12, 0.46, 0.36, 0.95 }, -- 翡翠绿购买主按钮
    btnActHov   = { 0.16, 0.58, 0.45, 0.98 },

    hexGold     = "|cffffd100",
    hexGreen    = "|cff33dd66",
    hexRed      = "|cffff5555",
    hexBlue     = "|cff66ccff",
    hexPurple   = "|cffc888ff",
    hexOrange   = "|cffff8822",
    hexYellow   = "|cffffdd33",
    hexGrey     = "|cff9096a6",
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

-- 通用 Backdrop 工厂（兼容 BackdropTemplate 与原生 SetBackdrop）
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

-- 创建现代扁平按钮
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
            self:SetBackdropColor(0.28, 0.24, 0.10, 0.98)
            self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            self.label:SetTextColor(1, 0.84, 0.15)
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

-- 创建现代扁平数字输入框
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

-- 创建现代扁平勾选框按钮
local function CreateTogglePill(parent, text, getFn, setFn, tooltip)
    local btn = CreateFlatButton(parent, 106, 22, text, "normal", 11)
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

-- 创建小地图快捷按钮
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
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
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

    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.db.settings.autoShowOnAH = not ns.db.settings.autoShowOnAH
            ns.Print("打开拍卖行自动弹出简洁助手: " .. (ns.db.settings.autoShowOnAH and "|cff33dd66已开启|r" or "|cffff5555已关闭|r"))
        else
            self:Toggle()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("CH 专业助手 (无限服专版)", 1, 0.82, 0)
        GameTooltip:AddLine("左键点击: 打开/关闭冲点规划主窗口", 0.9, 0.92, 0.96)
        GameTooltip:AddLine("右键点击: 切换打开AH自动弹出简洁面板", 0.7, 0.75, 0.85)
        GameTooltip:AddLine("按住左键拖动: 调整图标位置", 0.6, 0.65, 0.75)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.minimapBtn = btn
end

function UI:Init()
    -- 自动默认选中角色当前已学习的第一个制造专业
    if ns.Scanner and ns.Scanner.SyncCharacterSkills then
        ns.Scanner:SyncCharacterSkills()
    end
    if ns.db and ns.db.charSkills then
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
    local s, t = 1, 300
    if self.frame and self.frame:IsShown() and self.startBox and self.targetBox then
        s = tonumber(self.startBox:GetText()) or 1
        t = tonumber(self.targetBox:GetText()) or 300
    elseif self.miniFrame and self.miniFrame:IsShown() and self.miniStartBox and self.miniTargetBox then
        s = tonumber(self.miniStartBox:GetText()) or 1
        t = tonumber(self.miniTargetBox:GetText()) or 300
    elseif self.startBox and self.targetBox then
        s = tonumber(self.startBox:GetText()) or 1
        t = tonumber(self.targetBox:GetText()) or 300
    else
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[self.selectedProf]
        s = (cs and cs.rank and cs.rank > 0) and cs.rank or 1
    end
    return math.max(1, math.min(300, s)), math.max(1, math.min(300, t))
end

-- 选择专业并自动带入该角色当前的真实技能等级
function UI:SelectProfession(profKey)
    self.selectedProf = profKey
    -- 预加载该专业非训练师图纸与成品的物品等级缓存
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
        if self.miniStartBox then self.miniStartBox:SetText(tostring(cur)) end
    else
        if self.startBox then self.startBox:SetText("1") end
        if self.miniStartBox then self.miniStartBox:SetText("1") end
    end
    self:RefreshProfTabs()
    self:GenerateAndShow()
end

function UI:RefreshProfTabs()
    for pKey, tab in pairs(self.profTabs) do
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[pKey]
        local meta = self:GetProfMeta(pKey)
        if cs and cs.rank and cs.rank > 0 then
            tab:SetText(ns.IconText(meta.icon, string.format("%s |cff33dd66%d|r", meta.name, cs.rank), 14))
        else
            tab:SetText(ns.IconText(meta.icon, meta.name, 14))
        end
        tab:SetActive(pKey == self.selectedProf)
    end
end

-- 获取格式化的最后扫描时间描述
function UI:GetScanTimeText(profKey)
    local ts = (ns.db and ns.db.lastProfScanTime and ns.db.lastProfScanTime[profKey]) or (ns.db and ns.db.lastScanTime)
    if not ts then
        return C.hexRed .. "未扫描AH行情|r"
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
-- 完整版主窗口 (880 x 580)
-- ============================================================================
function UI:CreateMainFrame()
    if self.frame then return self.frame end

    local f = CreateStyledFrame("Frame", "CHPH_MainFrame", UIParent, C.bg, C.border)
    f:SetSize(880, 580)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("HIGH")
    f:Hide()

    -- ESC 关闭支持
    if UISpecialFrames then
        table.insert(UISpecialFrames, "CHPH_MainFrame")
    end

    -- 顶部标题栏背景 + 鎏金分割线
    local header = CreateStyledFrame("Frame", nil, f, C.headerBg, { 0.22, 0.26, 0.36, 0.9 })
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(40)

    local goldLine = header:CreateTexture(nil, "OVERLAY")
    goldLine:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.85)
    goldLine:SetPoint("BOTTOMLEFT", 0, 0)
    goldLine:SetPoint("BOTTOMRIGHT", 0, 0)
    goldLine:SetHeight(2)

    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(24, 24)
    logo:SetPoint("LEFT", 12, 0)
    logo:SetTexture("Interface\\AddOns\\CHProfessionHelper\\icon")

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(title, 15)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(C.hexGold .. "CHProf - 专业助手|r")

    local closeBtn = CreateFlatButton(header, 26, 24, "×", "normal", 16)
    closeBtn:SetPoint("RIGHT", -8, 0)
    closeBtn:SetScript("OnClick", function()
        f:Hide()
        if ns.Scanner and ns.Scanner:IsAuctionHouseOpen() then
            self:OnAuctionShow()
        end
    end)

    local scanTimeBadge = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(scanTimeBadge, 12)
    scanTimeBadge:SetPoint("RIGHT", closeBtn, "LEFT", -14, 0)
    scanTimeBadge:SetText("物价更新: -")
    self.scanTimeBadge = scanTimeBadge

    -- 9 大专业图标导航栏
    local navBar = CreateFrame("Frame", nil, f)
    navBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 12, -8)
    navBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -12, -8)
    navBar:SetHeight(30)

    local tabW = 92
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

    -- 中部仪表盘（左：区间与策略配置卡；右：总花费与拍卖行一键操作卡）
    local ctrlCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    ctrlCard:SetSize(465, 76)
    ctrlCard:SetPoint("TOPLEFT", navBar, "BOTTOMLEFT", 0, -8)

    local lblCur = ctrlCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    SetFontSize(lblCur, 13)
    lblCur:SetPoint("TOPLEFT", 12, -12)
    lblCur:SetText(C.hexWhite .. "冲点区间:|r")

    local startBox, startWrap = CreateFlatEditBox(ctrlCard, 48, 24, "1")
    startWrap:SetPoint("LEFT", lblCur, "RIGHT", 8, 0)
    self.startBox = startBox

    local arrowLbl = ctrlCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(arrowLbl, 13)
    arrowLbl:SetPoint("LEFT", startWrap, "RIGHT", 6, 0)
    arrowLbl:SetText(C.hexGold .. "→|r")

    local targetBox, targetWrap = CreateFlatEditBox(ctrlCard, 48, 24, "300")
    targetWrap:SetPoint("LEFT", arrowLbl, "RIGHT", 6, 0)
    self.targetBox = targetBox

    -- 快捷目标胶囊按钮 (75 / 150 / 225 / 300)
    local prevCap = targetWrap
    for _, cap in ipairs({ 75, 150, 225, 300 }) do
        local capBtn = CreateFlatButton(ctrlCard, 38, 22, tostring(cap), "normal", 11)
        capBtn:SetPoint("LEFT", prevCap, "RIGHT", 5, 0)
        capBtn:SetScript("OnClick", function()
            self.targetBox:SetText(tostring(cap))
            if self.miniTargetBox then self.miniTargetBox:SetText(tostring(cap)) end
            self:GenerateAndShow()
        end)
        prevCap = capBtn
    end

    local recalcBtn = CreateFlatButton(ctrlCard, 66, 22, "重算路线", "normal", 11)
    recalcBtn:SetPoint("LEFT", prevCap, "RIGHT", 6, 0)
    recalcBtn:SetScript("OnClick", function()
        if ns.db and ns.db.lockedPlans then
            ns.db.lockedPlans[self.selectedProf] = nil
        end
        self:GenerateAndShow(true)
    end)

    local histBtn = CreateFlatButton(ctrlCard, 66, 22, "历史路线", "normal", 11)
    histBtn:SetPoint("LEFT", recalcBtn, "RIGHT", 4, 0)
    histBtn.tooltipTitle = "找回历史购买路线"
    histBtn.tooltipText = "点击循环切换并恢复最近锁定/购买过的历史路线"
    histBtn:SetScript("OnClick", function()
        self:RestoreHistoryPlan()
    end)

    -- 第二排：4个极简策略开关胶囊
    local pillSafe = CreateTogglePill(ctrlCard, "备足90%",
        function() return ns.db.settings.reserveMode == "safe" end,
        function(v) ns.db.settings.reserveMode = v and "safe" or "expected" end,
        "开启后对黄色/绿色看脸区间按90%置信度留足安全材料，争取一次逛拍卖行直接冲到顶。"
    )
    pillSafe:SetPoint("BOTTOMLEFT", ctrlCard, "BOTTOMLEFT", 10, 10)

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

    -- 右侧：预估花费看板 + 核心动作大按钮卡
    local kpiCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    kpiCard:SetSize(383, 76)
    kpiCard:SetPoint("TOPRIGHT", navBar, "BOTTOMRIGHT", 0, -8)

    local costTitle = kpiCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(costTitle, 11)
    costTitle:SetPoint("TOPLEFT", 12, -8)
    costTitle:SetText(C.hexGrey .. "花费 / 回血 / 最终净花:|r")

    local costBig = kpiCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(costBig, 13)
    costBig:SetPoint("TOPLEFT", costTitle, "BOTTOMLEFT", 0, -4)
    costBig:SetText("-")
    self.costText = costBig

    local subStatus = kpiCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(subStatus, 11)
    subStatus:SetPoint("BOTTOMLEFT", kpiCard, "BOTTOMLEFT", 14, 8)
    subStatus:SetText("打开拍卖行后点击右侧扫描行情")
    self.statusText = subStatus

    local scanBtn = CreateFlatButton(kpiCard, 136, 28, "1. 扫描AH物价", "primary", 12)
    scanBtn:SetPoint("TOPRIGHT", kpiCard, "TOPRIGHT", -12, -10)
    scanBtn.tooltipTitle = "批量极速扫描 + 阶梯订单簿核验"
    scanBtn.tooltipText = "按物品ID批量扫描本专业全部原材料与非训练师图纸(约2秒)，并对核心材料拉取前25档挂单阶梯核准真实总价与库存！"
    scanBtn:SetScript("OnClick", function()
        self:TriggerScan()
    end)
    self.scanBtn = scanBtn

    local buyBtn = CreateFlatButton(kpiCard, 136, 28, "2. 买下一项", "action", 12)
    buyBtn:SetPoint("BOTTOMRIGHT", kpiCard, "BOTTOMRIGHT", -12, 8)
    buyBtn.tooltipTitle = "半自动连点一站式购齐"
    buyBtn.tooltipText = "点击后自动在拍卖行打开下一项待购图纸或材料，并自动填入精确缺口数量！你在拍卖行点确认购买后0.35秒自动跳入下一项。"
    buyBtn:SetScript("OnClick", function()
        self:TriggerNextBuy()
    end)
    self.buyBtn = buyBtn

    -- 扫描进度条（默认隐藏，扫描时平滑展示）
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

    -- ========================================================================
    -- 下半区：左右双栏卡片 (左：最优冲点路线；右：一站式采购清单)
    -- ========================================================================
    local leftCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    leftCard:SetSize(422, 392)
    leftCard:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)

    local leftHdr = CreateStyledFrame("Frame", nil, leftCard, C.headerBg, C.border)
    leftHdr:SetPoint("TOPLEFT", 1, -1)
    leftHdr:SetPoint("TOPRIGHT", -1, -1)
    leftHdr:SetHeight(28)

    local leftTitle = leftHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(leftTitle, 13)
    leftTitle:SetPoint("LEFT", 10, 0)
    leftTitle:SetText(C.hexGold .. "最优省钱冲点路线|r")

    local leftHint = leftHdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(leftHint, 11)
    leftHint:SetPoint("RIGHT", -10, 0)
    leftHint:SetText(C.hexGrey .. "悬停查看配方与单次材料|r")
    self.routeSummaryText = leftHint

    local routeScroll = CreateFrame("ScrollFrame", "CHPH_RouteScrollV2", leftCard, "UIPanelScrollFrameTemplate")
    routeScroll:SetPoint("TOPLEFT", leftHdr, "BOTTOMLEFT", 4, -4)
    routeScroll:SetPoint("BOTTOMRIGHT", leftCard, "BOTTOMRIGHT", -26, 6)

    local routeContent = CreateFrame("Frame", nil, routeScroll)
    routeContent:SetSize(390, 400)
    routeScroll:SetScrollChild(routeContent)
    self.routeContent = routeContent

    -- 右栏：一站式采购清单
    local rightCard = CreateStyledFrame("Frame", nil, f, C.card, C.border)
    rightCard:SetSize(426, 392)
    rightCard:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

    local rightHdr = CreateStyledFrame("Frame", nil, rightCard, C.headerBg, C.border)
    rightHdr:SetPoint("TOPLEFT", 1, -1)
    rightHdr:SetPoint("TOPRIGHT", -1, -1)
    rightHdr:SetHeight(28)

    local rightTitle = rightHdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(rightTitle, 13)
    rightTitle:SetPoint("LEFT", 10, 0)
    rightTitle:SetText(C.hexGold .. "一站式采购清单|r")

    local rightHint = rightHdr:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(rightHint, 11)
    rightHint:SetPoint("RIGHT", -10, 0)
    rightHint:SetText(C.hexGrey .. "背包+银行+邮箱+刚买 实时统计|r")
    self.shopSummaryText = rightHint

    local shopScroll = CreateFrame("ScrollFrame", "CHPH_ShopScrollV2", rightCard, "UIPanelScrollFrameTemplate")
    shopScroll:SetPoint("TOPLEFT", rightHdr, "BOTTOMLEFT", 4, -4)
    shopScroll:SetPoint("BOTTOMRIGHT", rightCard, "BOTTOMRIGHT", -26, 6)

    local shopContent = CreateFrame("Frame", nil, shopScroll)
    shopContent:SetSize(394, 400)
    shopScroll:SetScrollChild(shopContent)
    self.mainShopContent = shopContent

    self.frame = f
    self:SelectProfession(self.selectedProf)
    return f
end

-- ============================================================================
-- 拍卖行右侧自动弹出简洁版面板 (340 x 450)
-- ============================================================================
function UI:CreateMiniFrame()
    if self.miniFrame then return self.miniFrame end

    local mf = CreateStyledFrame("Frame", "CHPH_MiniFrame", UIParent, C.bg, C.border)
    mf:SetSize(345, 456)
    mf:SetMovable(true)
    mf:EnableMouse(true)
    mf:RegisterForDrag("LeftButton")
    mf:SetScript("OnDragStart", mf.StartMoving)
    mf:SetScript("OnDragStop", mf.StopMovingOrSizing)
    mf:SetFrameStrata("HIGH")
    mf:Hide()

    -- 顶栏
    local hdr = CreateStyledFrame("Frame", nil, mf, C.headerBg, C.border)
    hdr:SetPoint("TOPLEFT", 1, -1)
    hdr:SetPoint("TOPRIGHT", -1, -1)
    hdr:SetHeight(34)

    local gLine = hdr:CreateTexture(nil, "OVERLAY")
    gLine:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.85)
    gLine:SetPoint("BOTTOMLEFT", 0, 0)
    gLine:SetPoint("BOTTOMRIGHT", 0, 0)
    gLine:SetHeight(2)

    local logo = hdr:CreateTexture(nil, "ARTWORK")
    logo:SetSize(18, 18)
    logo:SetPoint("LEFT", 8, 0)
    logo:SetTexture("Interface\\AddOns\\CHProfessionHelper\\icon")

    local title = hdr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(title, 13)
    title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    title:SetText(C.hexGold .. "CHProf 采购助手|r")

    local closeBtn = CreateFlatButton(hdr, 22, 20, "×", "normal", 14)
    closeBtn:SetPoint("RIGHT", -6, 0)
    closeBtn:SetScript("OnClick", function() mf:Hide() end)

    local fullBtn = CreateFlatButton(hdr, 56, 20, "完整版", "normal", 11)
    fullBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    fullBtn:SetScript("OnClick", function() self:Toggle() end)

    -- 专业切换 & 点数行
    local bar1 = CreateFrame("Frame", nil, mf)
    bar1:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 8, -8)
    bar1:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", -8, -8)
    bar1:SetHeight(26)

    local prevProfBtn = CreateFlatButton(bar1, 22, 24, "◀", "normal", 11)
    prevProfBtn:SetPoint("LEFT", 0, 0)

    local profDisplayBtn = CreateFlatButton(bar1, 108, 24, "炼金术", "normal", 12)
    profDisplayBtn:SetPoint("LEFT", prevProfBtn, "RIGHT", 3, 0)
    profDisplayBtn.tooltipTitle = "切换冲点专业"
    profDisplayBtn.tooltipText = "点击切换专业，自动读取角色当前等级"
    self.miniProfBtn = profDisplayBtn

    local nextProfBtn = CreateFlatButton(bar1, 22, 24, "▶", "normal", 11)
    nextProfBtn:SetPoint("LEFT", profDisplayBtn, "RIGHT", 3, 0)

    local function cycleProf(delta)
        local idx = 1
        for i, p in ipairs(ns.Professions) do
            if p.key == self.selectedProf then idx = i break end
        end
        local nextIdx = ((idx - 1 + delta) % #ns.Professions) + 1
        self:SelectProfession(ns.Professions[nextIdx].key)
    end
    prevProfBtn:SetScript("OnClick", function() cycleProf(-1) end)
    profDisplayBtn:SetScript("OnClick", function() cycleProf(1) end)
    nextProfBtn:SetScript("OnClick", function() cycleProf(1) end)

    -- 迷你起始->目标框
    local mStart, mStartWrap = CreateFlatEditBox(bar1, 42, 24, "1")
    mStartWrap:SetPoint("LEFT", nextProfBtn, "RIGHT", 10, 0)
    mStart:SetScript("OnEnterPressed", function(eb)
        eb:ClearFocus()
        if self.startBox then self.startBox:SetText(eb:GetText()) end
        self:GenerateAndShow()
    end)
    self.miniStartBox = mStart

    local mArr = bar1:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mArr:SetPoint("LEFT", mStartWrap, "RIGHT", 4, 0)
    mArr:SetText(C.hexGold .. "→|r")

    local mTarget, mTargetWrap = CreateFlatEditBox(bar1, 42, 24, "300")
    mTargetWrap:SetPoint("LEFT", mArr, "RIGHT", 4, 0)
    mTarget:SetScript("OnEnterPressed", function(eb)
        eb:ClearFocus()
        if self.targetBox then self.targetBox:SetText(eb:GetText()) end
        self:GenerateAndShow()
    end)
    self.miniTargetBox = mTarget

    local mGoBtn = CreateFlatButton(bar1, 38, 24, "确定", "normal", 11)
    mGoBtn:SetPoint("RIGHT", bar1, "RIGHT", 0, 0)
    mGoBtn:SetScript("OnClick", function()
        if self.startBox then self.startBox:SetText(mStart:GetText()) end
        if self.targetBox then self.targetBox:SetText(mTarget:GetText()) end
        self:GenerateAndShow()
    end)

    -- 行动按钮行
    local bar2 = CreateFrame("Frame", nil, mf)
    bar2:SetPoint("TOPLEFT", bar1, "BOTTOMLEFT", 0, -6)
    bar2:SetPoint("TOPRIGHT", bar1, "BOTTOMRIGHT", 0, -6)
    bar2:SetHeight(28)

    local mScanBtn = CreateFlatButton(bar2, 160, 26, "⚡ 扫描AH并生成清单", "primary", 12)
    mScanBtn:SetPoint("LEFT", 0, 0)
    mScanBtn:SetScript("OnClick", function() self:TriggerScan() end)

    local mBuyBtn = CreateFlatButton(bar2, 162, 26, "🛒 连点买下一项", "action", 12)
    mBuyBtn:SetPoint("RIGHT", 0, 0)
    mBuyBtn:SetScript("OnClick", function() self:TriggerNextBuy() end)

    -- 花费与更新时间信息卡
    local infoCard = CreateStyledFrame("Frame", nil, mf, C.card, C.border)
    infoCard:SetPoint("TOPLEFT", bar2, "BOTTOMLEFT", 0, -6)
    infoCard:SetPoint("TOPRIGHT", bar2, "BOTTOMRIGHT", 0, -6)
    infoCard:SetHeight(42)

    local mCost = infoCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    SetFontSize(mCost, 14)
    mCost:SetPoint("TOPLEFT", 8, -6)
    mCost:SetText("净需花费: -")
    self.miniCostText = mCost

    local mStatus = infoCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    SetFontSize(mStatus, 11)
    mStatus:SetPoint("BOTTOMLEFT", 8, 5)
    mStatus:SetText("点击 [扫描AH并生成清单] 获取实时最优价")
    self.miniStatusText = mStatus

    -- 清单滚动区
    local listCard = CreateStyledFrame("Frame", nil, mf, C.card, C.border)
    listCard:SetPoint("TOPLEFT", infoCard, "BOTTOMLEFT", 0, -6)
    listCard:SetPoint("BOTTOMRIGHT", mf, "BOTTOMRIGHT", -8, 8)

    local scroll = CreateFrame("ScrollFrame", "CHPH_MiniScrollV2", listCard, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -24, 4)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(298, 400)
    scroll:SetScrollChild(content)
    self.miniShopContent = content

    self.miniFrame = mf
    return mf
end

-- ============================================================================
-- 扫描与连点购买触发器
-- ============================================================================
function UI:TriggerScan()
    if self.startBox and self.miniStartBox then
        -- 保持两边点数同步
        if self.miniFrame and self.miniFrame:IsShown() and not (self.frame and self.frame:IsShown()) then
            self.startBox:SetText(self.miniStartBox:GetText())
            self.targetBox:SetText(self.miniTargetBox:GetText())
        end
    end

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
        if self.miniStatusText then
            self.miniStatusText:SetText(C.hexGold .. tostring(label or "扫描中...") .. "|r")
        end
    end, function()
        if self.progWrap then
            self.progWrap:Hide()
        end
        self:GenerateAndShow()
    end)
end

-- 锁定当前路线并存入历史购买路线
function UI:LockCurrentPlan(plan)
    if not plan or not ns.db then return end
    ns.db.lockedPlans = ns.db.lockedPlans or {}
    if ns.db.lockedPlans[plan.profKey] == plan then return end

    plan.lockedAt = time()
    ns.db.lockedPlans[plan.profKey] = plan

    ns.db.planHistory = ns.db.planHistory or {}
    -- 避免重复插入同一条
    for i = #ns.db.planHistory, 1, -1 do
        if ns.db.planHistory[i].lockedAt == plan.lockedAt and ns.db.planHistory[i].profKey == plan.profKey then
            table.remove(ns.db.planHistory, i)
        end
    end
    table.insert(ns.db.planHistory, 1, plan)
    while #ns.db.planHistory > 10 do
        table.remove(ns.db.planHistory)
    end
end

-- 恢复历史购买路线
function UI:RestoreHistoryPlan()
    local hist = ns.db and ns.db.planHistory
    if not hist or #hist == 0 then
        ns.Print("暂无历史购买路线记录。")
        return
    end
    self._histCursor = ((self._histCursor or 0) % #hist) + 1
    local p = hist[self._histCursor]
    if p then
        self.selectedProf = p.profKey
        ns.db.lockedPlans[p.profKey] = p
        if self.startBox then self.startBox:SetText(tostring(p.startSkill or 1)) end
        if self.targetBox then self.targetBox:SetText(tostring(p.targetSkill or 300)) end
        ns.Print(string.format("已恢复历史路线 (%d/%d): %s %d→%d",
            self._histCursor, #hist, self:GetProfMeta(p.profKey).name, p.startSkill or 1, p.targetSkill or 300))
        self:GenerateAndShow()
    end
end

-- 基于已锁定路线与当前真实技能等级实时刷新剩余所需材料与花费（不重新跑DP改变路线）
function UI:RefreshLockedPlanCounts(plan)
    local curSkill = plan.startSkill or 1
    local cs = ns.db and ns.db.charSkills and ns.db.charSkills[plan.profKey]
    if cs and cs.rank and cs.rank > curSkill then
        curSkill = cs.rank
    end

    -- 计算当前技能点之后仍需消耗的各材料数量（扣除已经制造升上去的点数）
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
    plan.totalCost = total
    plan.netFinalCost = math.max(0, total - (plan.recoveryTotal or 0))
    return plan
end

function UI:TriggerNextBuy()
    local plan = ns.db and ns.db.lastPlan
    if plan and plan.profKey == self.selectedProf then
        self:LockCurrentPlan(plan)
    end
    local entry, idx, total = ns.Scanner:SearchNextBuyItem()
    if entry then
        local msg = string.format("采购进度 (%d/%d): %s ×%d (数量已自动填入)", idx, total, entry.name, math.max(1, entry.count - (entry.bought or 0)))
        if self.statusText then self.statusText:SetText(C.hexGreen .. msg .. "|r") end
        if self.miniStatusText then self.miniStatusText:SetText(C.hexGreen .. msg .. "|r") end
    else
        self:GenerateAndShow()
    end
end

-- ============================================================================
-- 渲染左侧：最优冲点路线行 (带图标、变色徽章、段花费与悬浮配方 Tooltip)
-- ============================================================================
function UI:RenderRouteRows(plan)
    if not self.routeContent then return end
    for _, row in ipairs(self.routeRows) do row:Hide() end

    -- 根据当前真实技能点数，实时过滤已完成的旧阶段，并动态缩减当前阶段的起点与剩余制作次数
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

    local rowW = 390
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
            row.badge:SetWidth(68)
            row.badge:SetJustifyH("LEFT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            SetFontSize(row.nameText, 12)
            row.nameText:SetPoint("LEFT", row.badge, "RIGHT", 4, 0)
            row.nameText:SetWidth(205)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.countText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.countText, 12)
            row.countText:SetPoint("LEFT", row.nameText, "RIGHT", 4, 0)
            row.countText:SetWidth(46)
            row.countText:SetJustifyH("RIGHT")

            row.costText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            SetFontSize(row.costText, 11)
            row.costText:SetPoint("RIGHT", -6, 0)
            row.costText:SetWidth(54)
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
                        local pStr = p and string.format("%s [%s]", ns.FormatGoldShort(p), src) or "未扫到物价"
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
                row.nameText:SetText(C.hexRed .. "缺少AH材料物价，请先点击扫描行情|r")
            end
            row.countText:SetText("-")
            row.costText:SetText("-")
        elseif st.recipe then
            local rec = st.recipe
            if st.isToolStep then
                row.badge:SetText(C.hexPurple .. "[必备工具]|r")
            elseif st.isSubCraft then
                row.badge:SetText(C.hexBlue .. "[自制底材]|r")
            else
                local cHex = SKILL_COLOR_HEX[st.color] or C.hexOrange
                row.badge:SetText(string.format("%s%d → %d|r", cHex, st.fromSkill, st.toSkill))
            end

            local tag = ""
            if st.recipeCost and st.recipeCost > 0 then
                tag = (st.recipeSrc == "NPC") and " |cff88ff88[店图]|r" or " |cff66ccff[AH图]|r"
            elseif rec.isNew then
                tag = " |cffffd100[新]|r"
            end
            row.nameText:SetText(ns.IconText(rec.icon, rec.name, 16) .. tag)
            row.countText:SetText(string.format("%s×%d|r", C.hexWhite, st.crafts or 1))
            row.costText:SetText(ns.FormatGoldShort(st.estCost or 0))
        end

        row:Show()
        y = y - (rowH + 2)
    end

    self.routeContent:SetHeight(math.max(340, #steps * (rowH + 2) + 8))
    if self.routeSummaryText then
        self.routeSummaryText:SetText(string.format("%s共 %d 个阶段 (%s)|r",
            C.hexGrey, #steps, plan.reserveMode == "safe" and "90%一次备足" or "期望均值"))
    end
end

-- ============================================================================
-- 渲染采购清单行（同时支持完整版宽行 392px 与简洁版紧凑行 296px）
-- ============================================================================
function UI:RenderShoppingRows(parent, rowPool, plan, rowWidth, isCompact)
    if not parent then return end
    for _, r in ipairs(rowPool) do r:Hide() end

    local entries = {}
    local buyRecipeFirst = (ns.db.settings.buyRecipeFirst ~= false)

    local function addRecipes()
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
    end

    local function addMaterials()
        for _, item in ipairs(plan.shoppingList or {}) do
            table.insert(entries, item)
        end
    end

    if buyRecipeFirst then
        addRecipes()
        addMaterials()
    else
        addMaterials()
        addRecipes()
    end

    -- 统一排序：未齐且需去AH买的排最前（若开启先买配方则AH图纸最前） -> 商人(NPC)购买的瓶子/材料/图纸放后面 -> 已齐的放最后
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

    local rowH = isCompact and 26 or 28
    local y = -2

    for i, entry in ipairs(entries) do
        local row = rowPool[i]
        if not row then
            row = CreateStyledFrame("Frame", nil, parent, C.rowOdd, { 0, 0, 0, 0 })
            row:SetHeight(rowH)
            row:EnableMouse(true)

            row.srcBadge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            SetFontSize(row.srcBadge, 11)
            row.srcBadge:SetPoint("LEFT", 4, 0)
            row.srcBadge:SetWidth(isCompact and 34 or 40)
            row.srcBadge:SetJustifyH("LEFT")

            row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            SetFontSize(row.nameText, isCompact and 11 or 12)
            row.nameText:SetPoint("LEFT", row.srcBadge, "RIGHT", 2, 0)
            row.nameText:SetJustifyH("LEFT")
            row.nameText:SetWordWrap(false)

            row.btn = CreateFlatButton(row, isCompact and 32 or 36, rowH - 6, "搜", "primary", 11)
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
                        local stockStr = (ahInfo and ahInfo.totalQuantity) and tostring(ahInfo.totalQuantity) or "未知"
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

        -- 来源微标（极简）
        if entry.isRecipe then
            row.srcBadge:SetText("|cff66ccff图纸|r")
        elseif entry.source == "NPC" then
            row.srcBadge:SetText("|cff88ff88商人|r")
        else
            row.srcBadge:SetText("|cffffd100AH|r")
        end

        -- 名称 + 图标（若是商人直购图纸，直接附带显示所在地图名，方便一眼看清去哪买）
        local qHex = QUALITY_HEX[entry.quality or 1] or C.hexWhite
        local locHint = ""
        if not isCompact and entry.isRecipe and entry.source == "NPC" and ns.VendorLocs and ns.VendorLocs[entry.itemID] and ns.VendorLocs[entry.itemID][1] then
            local zone = ns.VendorLocs[entry.itemID][1]:match("%-%s*(.-)%s*%(") or ns.VendorLocs[entry.itemID][1]:match("%-%s*(.+)")
            if zone and zone ~= "" then
                locHint = " |cff88ff88(" .. zone .. ")|r"
            end
        end
        row.nameText:SetWidth(isCompact and 136 or 190)
        row.nameText:SetText(ns.IconText(entry.icon, qHex .. entry.name .. "|r" .. locHint, isCompact and 14 or 16))

        -- 右侧库存与花费状态（极简）
        row.rightText:SetWidth(isCompact and 88 or 118)
        local needBuy = entry.needToBuy or 0
        if needBuy <= 0 then
            row.rightText:SetText(C.hexGreen .. "✓ 已齐|r")
        elseif entry.source == "AH" and entry.stockEnough == false then
            row.rightText:SetText(string.format("%s缺%d(仅%d)|r", C.hexRed, needBuy, entry.ahStock or 0))
        else
            row.rightText:SetText(string.format("缺%s%d|r  %s", C.hexWhite, needBuy, ns.FormatGoldShort(entry.totalCost)))
        end

        -- “搜”按钮（只要还缺货就显示，方便玩家选择直接AH顺手买或去商人买）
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
    if not isCompact and self.shopSummaryText then
        local ahTodo = 0
        for _, e in ipairs(entries) do
            if e.source == "AH" and (e.needToBuy or 0) > 0 then ahTodo = ahTodo + 1 end
        end
        self.shopSummaryText:SetText(string.format("%s待AH采购 %d 项  |  共 %d 项物料|r", C.hexGrey, ahTodo, #entries))
    end
end

-- ============================================================================
-- 统一规划生成与界面刷新
-- ============================================================================
function UI:GenerateAndShow(forceRecalc)
    local startSkill, targetSkill = self:GetSkillRange()
    if self.startBox then self.startBox:SetText(tostring(startSkill)) end
    if self.targetBox then self.targetBox:SetText(tostring(targetSkill)) end
    if self.miniStartBox then self.miniStartBox:SetText(tostring(startSkill)) end
    if self.miniTargetBox then self.miniTargetBox:SetText(tostring(targetSkill)) end

    if self.togglePills then
        for _, p in ipairs(self.togglePills) do p:Sync() end
    end
    self:RefreshProfTabs()

    local locked = (not forceRecalc) and ns.db and ns.db.lockedPlans and ns.db.lockedPlans[self.selectedProf]
    local plan
    if locked then
        plan = self:RefreshLockedPlanCounts(locked)
        ns.db.lastPlan = plan
    else
        plan = ns.Planner:BuildPlan(self.selectedProf, startSkill, targetSkill)
    end
    ns.Scanner:PrepareBuyQueue(plan)

    local timeBadgeStr = "物价更新: " .. self:GetScanTimeText(self.selectedProf)
    if self.scanTimeBadge then
        self.scanTimeBadge:SetText(timeBadgeStr)
    end

    if self.costText then
        self.costText:SetText(string.format("%s  |  %s-%s|r  |  最终 %s",
            ns.FormatMoney(plan.totalCost, startSkill >= targetSkill),
            C.hexGreen,
            ns.FormatGoldShort(plan.recoveryTotal or 0),
            ns.FormatMoney(plan.netFinalCost or 0, true)))
    end

    if self.statusText then
        if startSkill >= targetSkill then
            self.statusText:SetText(C.hexGreen .. "当前技能等级已达到或超过目标点数！|r")
        elseif #plan.lowStockItems > 0 then
            self.statusText:SetText(string.format("%s注意: %d种材料AH库存不足(如%s)，已标红提示|r",
                C.hexRed, #plan.lowStockItems, plan.lowStockItems[1]))
        elseif #plan.missingPrices > 0 and plan.totalCost == 0 then
            self.statusText:SetText(string.format("%s尚有 %d 种候选材料未扫价格，请打开AH点[极速扫描]|r",
                C.hexOrange, #plan.missingPrices))
        elseif plan.savedByOwned > 0 then
            self.statusText:SetText(string.format("%s✓ 最优路线就绪|r  |cff8fb8e6已有库存帮你省下 %s|r",
                C.hexGreen, ns.FormatGoldShort(plan.savedByOwned)))
        else
            self.statusText:SetText(C.hexGreen .. "✓ 全局最优省钱路线已就绪！点击 [2.连点买下一项] 一站购齐|r")
        end
    end

    if self.frame and self.frame:IsShown() then
        self:RenderRouteRows(plan)
        self:RenderShoppingRows(self.mainShopContent, self.mainShopRows, plan, 392, false)
    end

    if self.miniFrame and self.miniFrame:IsShown() then
        self:RefreshMiniFrame(plan)
    end
end

function UI:RefreshMiniFrame(plan)
    if not self.miniFrame then return end
    local meta = self:GetProfMeta(self.selectedProf)
    local cs = ns.db and ns.db.charSkills and ns.db.charSkills[self.selectedProf]
    if cs and cs.rank and cs.rank > 0 then
        self.miniProfBtn:SetText(ns.IconText(meta.icon, string.format("%s %d", meta.name, cs.rank), 14))
    else
        self.miniProfBtn:SetText(ns.IconText(meta.icon, meta.name, 14))
    end

    plan = plan or (ns.db and ns.db.lastPlan)
    if not plan or plan.profKey ~= self.selectedProf then
        local s, t = self:GetSkillRange()
        plan = ns.Planner:BuildPlan(self.selectedProf, s, t)
        ns.Scanner:PrepareBuyQueue(plan)
    end

    self.miniCostText:SetText(string.format("总:%s | 回:%s-%s|r | 净:%s",
        ns.FormatGoldShort(plan.totalCost),
        C.hexGreen,
        ns.FormatGoldShort(plan.recoveryTotal or 0),
        ns.FormatGoldShort(plan.netFinalCost or 0)))
    if #plan.lowStockItems > 0 then
        self.miniStatusText:SetText(string.format("%s警告: %d项AH库存不足|r | %s", C.hexRed, #plan.lowStockItems, self:GetScanTimeText(self.selectedProf)))
    else
        self.miniStatusText:SetText("更新: " .. self:GetScanTimeText(self.selectedProf))
    end

    self:RenderShoppingRows(self.miniShopContent, self.miniShopRows, plan, 296, true)
end

-- 当背包、邮箱或制造技能变动时，防抖合并轻量刷新（0.35秒内多次事件只刷新一次，且不重跑DP，彻底消除卡顿）
function UI:ScheduleRefresh(profKey)
    local mainVis = self.frame and self.frame:IsShown()
    local miniVis = self.miniFrame and self.miniFrame:IsShown()
    if not (mainVis or miniVis) then return end
    if profKey and profKey ~= self.selectedProf then return end

    if self._refreshPending then return end
    self._refreshPending = true
    C_Timer.After(0.35, function()
        self._refreshPending = false
        self:OnInventoryChanged()
    end)
end

-- 轻量刷新库存与当前路线进度（优先复用已有 plan，不重跑耗时的全局DP）
function UI:OnInventoryChanged()
    local mainVis = self.frame and self.frame:IsShown()
    local miniVis = self.miniFrame and self.miniFrame:IsShown()
    if not (mainVis or miniVis) then return end

    local plan = (ns.db and ns.db.lockedPlans and ns.db.lockedPlans[self.selectedProf])
        or (ns.db and ns.db.lastPlan and ns.db.lastPlan.profKey == self.selectedProf and ns.db.lastPlan)
    if plan then
        self:RefreshLockedPlanCounts(plan)
        if mainVis then
            self:RefreshProfTabs()
            self:RenderRouteRows(plan)
            self:RenderShoppingRows(self.mainShopContent, self.mainShopRows, plan, 392, false)
            if self.costText then
                self.costText:SetText(string.format("%s  |  %s-%s|r  |  最终 %s",
                    ns.FormatMoney(plan.totalCost, plan.startSkill >= plan.targetSkill),
                    C.hexGreen,
                    ns.FormatGoldShort(plan.recoveryTotal or 0),
                    ns.FormatMoney(plan.netFinalCost or 0, true)))
            end
        end
        if miniVis then
            self:RefreshMiniFrame(plan)
        end
    else
        self:GenerateAndShow()
    end
end

function UI:Toggle()
    local f = self:CreateMainFrame()
    if f:IsShown() then
        f:Hide()
        if ns.Scanner and ns.Scanner:IsAuctionHouseOpen() then
            self:OnAuctionShow()
        end
    else
        if self.miniFrame and self.miniFrame:IsShown() then
            self.miniFrame:Hide()
        end
        if ns.Scanner and ns.Scanner.SyncCharacterSkills then
            ns.Scanner:SyncCharacterSkills()
        end
        f:Show()
        self:GenerateAndShow()
    end
end

-- 当玩家打开专业技能面板时，自动弹出 CHProf 窗口并切换到该专业
function UI:OnTradeSkillOpened(profKey)
    if not ns.db or not profKey then return end
    local cs = ns.db.charSkills and ns.db.charSkills[profKey]
    local curRank = (cs and cs.rank and cs.rank > 0) and cs.rank or 1

    local plan = (ns.db.lockedPlans and ns.db.lockedPlans[profKey])
        or (ns.db.lastPlan and ns.db.lastPlan.profKey == profKey and ns.db.lastPlan)
    local target = (plan and plan.targetSkill) or 300

    self.selectedProf = profKey
    local f = self:CreateMainFrame()
    if self.miniFrame and self.miniFrame:IsShown() then
        self.miniFrame:Hide()
    end
    if self.startBox then self.startBox:SetText(tostring(math.min(299, curRank))) end
    if self.targetBox then self.targetBox:SetText(tostring(target)) end

    -- 智能并排定位在专业面板右侧，避免遮挡制造按钮
    local pf = ProfessionsFrame or TradeSkillFrame
    if pf and pf:IsShown() then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", pf, "TOPRIGHT", 8, 0)
    end

    f:Show()
    self:GenerateAndShow()
end

function UI:OnAuctionShow()
    if ns.db and ns.db.settings and ns.db.settings.autoShowOnAH == false then
        return
    end
    local mf = self:CreateMiniFrame()
    mf:ClearAllPoints()
    local ahFrame = AuctionHouseFrame or AuctionFrame
    if ahFrame and ahFrame:IsShown() then
        mf:SetPoint("TOPLEFT", ahFrame, "TOPRIGHT", 6, 0)
    else
        mf:SetPoint("CENTER", UIParent, "CENTER", 350, 0)
    end
    mf:Show()
    self:RefreshMiniFrame()
end

function UI:OnAuctionClosed()
    if self.miniFrame then
        self.miniFrame:Hide()
    end
    if ns.Scanner then
        ns.Scanner.isScanning = false
    end
    if self.progWrap then
        self.progWrap:Hide()
    end
end
