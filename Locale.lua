-- CHProfessionHelper (CHProf) 多语言支持模块 (zhCN / zhTW / enUS)
local _, ns = ...

local loc = GetLocale and GetLocale() or "zhCN"
ns.isChinese = (loc == "zhCN" or loc == "zhTW")

local EN = {
    ["CHProf - 专业助手"] = "CHProf - Profession Helper",
    ["物价: "] = "Prices: ",
    ["参考价 (未扫AH)"] = "Ref (No AH Scan)",
    ["冲点区间"] = "Skill Range",
    ["备足90%"] = "Safe 90%",
    ["先买配方"] = "Recipes 1st",
    ["避开缺货"] = "Avoid Low",
    ["扣除回血"] = "Net Cost",
    ["1. 扫描AH物价"] = "1. Scan AH",
    ["2. 买下一项"] = "2. Buy Next",
    ["冲点路线"] = "Leveling Route",
    ["采购清单"] = "Shopping List",
    ["推荐"] = "Rec",
    ["重算"] = "Calc",
    ["历史"] = "Hist",
    ["搜"] = "Find",
    ["自动弹出"] = "Auto Open",
    ["✓ 已齐"] = "✓ Ready",
    ["[已锁定]"] = "[Locked]",
    ["[推荐路线]"] = "[Recommended]",
    ["总花费:"] = "Total:",
    ["成品回血:-"] = "Recovery:-",
    ["最终净花:"] = "Net:",
    ["已有库存省下 "] = "Saved by stock: ",
    ["已达到目标点数！"] = "Target skill reached!",
    ["悬停列表项可查看详情、NPC位置与单次材料"] = "Hover items for details, NPC locations & materials",
    ["待AH采购 %d 项"] = "%d AH items left",
    ["图纸"] = "Recipe",
    ["商人"] = "Vendor",
    ["炼金术"] = "Alchemy",
    ["锻造"] = "Blacksmithing",
    ["附魔"] = "Enchanting",
    ["工程学"] = "Engineering",
    ["制皮"] = "Leatherworking",
    ["裁缝"] = "Tailoring",
    ["烹饪"] = "Cooking",
    ["急救"] = "First Aid",
    ["熔炼"] = "Smelting",
}

function ns.L(str)
    if ns.isChinese then
        return str
    end
    return EN[str] or str
end

-- 获取本地化物品名称（中文客户端直接用离线库，英文客户端优先读取客户端原生物品名）
function ns.GetLocalizedItemName(itemID, fallbackName)
    if not ns.isChinese and itemID and C_Item and C_Item.GetItemNameByID then
        local enName = C_Item.GetItemNameByID(itemID)
        if enName and enName ~= "" then
            return enName
        end
    end
    return fallbackName or ("Item #" .. tostring(itemID))
end
