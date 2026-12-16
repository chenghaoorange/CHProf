-- CHProfessionHelper 核心模块
-- 负责初始化 SavedVariables、事件分发、斜杠命令 (/chph) 与通用工具函数

local ADDON_NAME, ns = ...
ns.ADDON_NAME = ADDON_NAME
CHProfessionHelper = ns

-- 默认数据库结构 (Schema v2: 基于 itemID 与 spellID 的无限服精确数据)
local DEFAULT_DB = {
    schemaVersion = 2,
    prices = {},          -- [itemID] = { minPrice = copper, totalQuantity = qty, tiers = {{p,q},...}, timestamp = time }
    customRecipes = {},   -- [profKey] = { [spellID] = { ... } } 游戏内打开专业面板实采校准
    learnedRecipes = {},  -- [profKey] = { [spellID] = true, [recipeName] = true }
    charSkills = {},      -- [profKey] = { rank = cur, maxRank = max }
    lastScanTime = nil,
    lastProfScanTime = {},-- [profKey] = timestamp
    lastPlan = nil,
    lastProf = nil,       -- 记忆上次操作的专业
    lastTarget = 300,     -- 记忆上次设置的目标点数
    lastMainShown = false,-- 记忆主窗口上次是否处于打开状态（隐藏了下次打开AH就保持隐藏）
    lockedPlans = {},     -- [profKey] = plan (开始购买后锁定的路线，防止买到一半路线变化)
    planHistory = {},     -- 最近保存的历史购买路线列表 (最多10条)
    settings = {
        reserveMode = "safe",       -- "safe" = 一次备足(90%把握), "expected" = 期望均值
        includeNonTrainer = true,   -- 允许在AH确认有低价图纸时采用非训练师配方
        buyRecipeFirst = true,      -- 采购时优先购买配方图纸，防止买了材料没图纸
        avoidLowStock = true,       -- 规划时优先避开AH库存不足的材料路线
        deductOwned = true,         -- 自动抵扣背包/银行/邮箱刚买的材料并降低预估花费
        autoShowOnAH = true,        -- 打开拍卖行时自动弹出右侧简洁助手
        netRecovery = true,         -- 默认开启：扣除成品卖出(AH 95%)或卖店回血后的净花费
    },
}

local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

-- 格式化金币显示（金/银/铜，带色彩）
function ns.FormatMoney(copper, showZero)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then
        return showZero and "|cffeda55f0铜|r" or "|cff888888待扫描|r"
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local c = copper % 100
    if gold >= 100 then
        return string.format("|cffffd100%d金|r |cffc7c7cf%02d银|r", gold, silver)
    elseif gold > 0 then
        return string.format("|cffffd100%d金|r |cffc7c7cf%d银|r |cffeda55f%d铜|r", gold, silver, c)
    elseif silver > 0 then
        return string.format("|cffc7c7cf%d银|r |cffeda55f%d铜|r", silver, c)
    else
        return string.format("|cffeda55f%d铜|r", c)
    end
end

-- 精简版金币显示（用于紧凑表格列）
function ns.FormatGoldShort(copper)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then return "|cff777777-|r" end
    local gold = copper / 10000
    if gold >= 10 then
        return string.format("|cffffd100%.1fG|r", gold)
    elseif gold >= 1 then
        return string.format("|cffffd100%.2fG|r", gold)
    elseif copper >= 100 then
        return string.format("|cffc7c7cf%.1fS|r", copper / 100)
    else
        return string.format("|cffeda55f%dC|r", copper)
    end
end

-- 获取带小图标的物品或法术富文本
function ns.IconText(iconID, text, size)
    size = size or 15
    if iconID then
        return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60|t %s", tostring(iconID), size, size, tostring(text or ""))
    end
    return tostring(text or "")
end

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd100[CHProf]|r " .. tostring(msg))
    end
end

-- 主事件框架（全部使用 pcall 安全注册，100% 兼容无限服现代客户端）
local eventFrame = CreateFrame("Frame")
local function SafeRegisterEvent(frame, ev)
    pcall(frame.RegisterEvent, frame, ev)
end

SafeRegisterEvent(eventFrame, "ADDON_LOADED")
SafeRegisterEvent(eventFrame, "PLAYER_ENTERING_WORLD")
SafeRegisterEvent(eventFrame, "TRADE_SKILL_SHOW")
SafeRegisterEvent(eventFrame, "TRADE_SKILL_LIST_UPDATE")
SafeRegisterEvent(eventFrame, "TRADE_SKILL_DATA_SOURCE_CHANGED")
SafeRegisterEvent(eventFrame, "SKILL_LINES_CHANGED")
SafeRegisterEvent(eventFrame, "CRAFT_SHOW")
SafeRegisterEvent(eventFrame, "CRAFT_UPDATE")
SafeRegisterEvent(eventFrame, "BAG_UPDATE_DELAYED")
SafeRegisterEvent(eventFrame, "AUCTION_HOUSE_SHOW")
SafeRegisterEvent(eventFrame, "AUCTION_HOUSE_CLOSED")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        CHPH_DB = CopyDefaults(DEFAULT_DB, CHPH_DB)
        -- 升级旧版按中文名存储的价格表
        if CHPH_DB.schemaVersion ~= 2 then
            CHPH_DB.schemaVersion = 2
        end
        ns.db = CHPH_DB
        if ns.Scanner and ns.Scanner.Init then
            ns.Scanner:Init()
        end
        if ns.UI and ns.UI.Init then
            ns.UI:Init()
        end
        -- 钩住现代专业面板 OnShow / OnHide，100% 确保每次打开专业窗口必弹出 CHProf
        C_Timer.After(1.0, function()
            if ProfessionsFrame and ProfessionsFrame.HookScript then
                ProfessionsFrame:HookScript("OnShow", function()
                    C_Timer.After(0.05, function()
                        if ns.Scanner and ns.Scanner.SyncTradeSkill then
                            local pk = ns.Scanner:SyncTradeSkill(false)
                            if pk and ns.UI and ns.UI.OnTradeSkillOpened then
                                ns.UI:OnTradeSkillOpened(pk)
                            end
                        end
                    end)
                end)
            end
        end)
        ns.Print("已就绪！输入 |cffffd100/chprof|r 打开专业冲点规划。")
    elseif event == "PLAYER_ENTERING_WORLD" or event == "SKILL_LINES_CHANGED" then
        if ns.Scanner and ns.Scanner.SyncCharacterSkills then
            ns.Scanner:SyncCharacterSkills()
        end
        if event == "SKILL_LINES_CHANGED" and ns.UI and ns.UI.ScheduleRefresh then
            ns.UI:ScheduleRefresh()
        end
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
        if ns.Scanner and ns.Scanner.SyncTradeSkill then
            local isOpenEvent = (event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "CRAFT_SHOW")
            local profKey = ns.Scanner:SyncTradeSkill(not isOpenEvent)
            if isOpenEvent and profKey and ns.UI and ns.UI.OnTradeSkillOpened then
                ns.UI:OnTradeSkillOpened(profKey)
            elseif profKey and ns.UI and ns.UI.ScheduleRefresh then
                ns.UI:ScheduleRefresh(profKey)
            end
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if ns.UI and ns.UI.ScheduleRefresh then
            ns.UI:ScheduleRefresh()
        end
    elseif event == "AUCTION_HOUSE_SHOW" then
        if ns.UI and ns.UI.OnAuctionShow then
            ns.UI:OnAuctionShow()
        end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if ns.UI and ns.UI.OnAuctionClosed then
            ns.UI:OnAuctionClosed()
        end
    end
end)

-- 斜杠命令
SLASH_CHPH1 = "/chph"
SLASH_CHPH2 = "/chprof"
SlashCmdList["CHPH"] = function(msg)
    if ns.UI and ns.UI.Toggle then
        local ok, err = pcall(ns.UI.Toggle, ns.UI)
        if not ok then
            ns.Print("|cffff5050打开界面异常:|r " .. tostring(err))
        end
    else
        ns.Print("|cffff5050UI模块未加载|r")
    end
end
