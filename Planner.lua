-- CHProfessionHelper 无限服全局最优冲点路线求解引擎 (Global DP Solver v2)
-- 特性：
-- 1. 真实魔兽涨点几何分布模型 + 90%置信度“一次备足”安全余量
-- 2. 全局区间最短路动态规划 (DP)：精确计入非训练师图纸一次性购买费，彻底消除贪心误差
-- 3. 半成品双路比价 (AH直购 vs 原材料自制) + 前序冲点余料自动免费抵扣
-- 4. 附魔精华 1:3 双向智能拆合比价 + 必备工具链 (符文铜棒~奥金棒/铁匠锤/扳手) 自动递归补齐
-- 5. AH 阶梯订单簿真实总价核算与库存充足性自动避障

local _, ns = ...

local Planner = {}
ns.Planner = Planner

-- 无限服2026年12月最新参考兜底物价（仅在玩家尚未扫描该物品AH时使用；一旦扫描AH立刻被实时价格覆盖）
local REF_PRICES = {
    [3577] = 1080,   -- 金锭 ~10.8S
    [7070] = 900,    -- 元素之水 ~9S
    [7068] = 2244,   -- 元素火焰 ~22.4S
    [7076] = 10799,  -- 大地精华 ~1.08G
    [7082] = 16789,  -- 空气精华 ~1.68G
    [7080] = 32500,  -- 水之精华 ~3.25G
    [12803] = 44476, -- 生命精华 ~4.45G
    [12655] = 10300, -- 魔化瑟银锭 ~1.03G
    [12799] = 6996,  -- 大块欧泊 ~70S
    [10620] = 955,   -- 瑟银矿石 ~9.5S
    [8838] = 1515,   -- 太阳草 ~15.1S
    [3821] = 2000,   -- 金棘草 ~20S
    [8831] = 1020,   -- 紫莲花 ~10.2S
    [13423] = 185,   -- 石鳞鱼油 ~1.85S
}

local Z_90 = 1.28155 -- 正态分布单侧 90% 分位数，用于黄绿配方一次备足安全垫
local SWITCH_PENALTY = 500 -- 500铜(5银)换方平滑项，彻底避免同一配方被拆成多碎段
local LOW_STOCK_PENALTY = 500000000 -- 5万金虚拟惩罚：优先避开AH库存不足的材料路线（若无其他路线仍可回退选中并告警）

-- 构建精华互转索引
local essenceByLesser = {}
local essenceByGreater = {}
local function EnsureEssenceIndex()
    if next(essenceByLesser) then return end
    for _, pair in ipairs(ns.EssencePairs or {}) do
        essenceByLesser[pair.lesserID] = pair
        essenceByGreater[pair.greaterID] = pair
    end
end

-- 读取单个物品的 AH 缓存信息（兼容 itemID 与旧版 itemName）
function Planner:GetAHInfo(itemID)
    if not ns.db or not ns.db.prices then return nil end
    local info = ns.db.prices[itemID]
    if info and info.minPrice and info.minPrice > 0 then
        return info
    end
    local item = ns.Items[itemID]
    if item and item.name then
        local byName = ns.db.prices[item.name]
        if byName and byName.minPrice and byName.minPrice > 0 then
            return byName
        end
    end
    return nil
end

-- 按 AH 阶梯订单簿计算购买 qty 个物品的真实总价与库存充足状态
-- 返回: totalCopper, avgUnitCopper, ahStock, stockEnough
function Planner:CalcAHOrderBookCost(itemID, qty)
    local info = self:GetAHInfo(itemID)
    if not info then
        return nil, nil, 0, false
    end
    if qty <= 0 then
        return 0, info.minPrice, info.totalQuantity or 0, true
    end

    local ahStock = info.totalQuantity
    if info.tiers and #info.tiers > 0 then
        local rem = qty
        local total = 0
        local maxTierPrice = info.minPrice
        local tierSumQty = 0
        for _, t in ipairs(info.tiers) do
            local tp = t.p or t.price or info.minPrice
            local tq = t.q or t.qty or 0
            tierSumQty = tierSumQty + tq
            if tp > maxTierPrice then maxTierPrice = tp end
            if rem > 0 and tq > 0 then
                local take = math.min(rem, tq)
                total = total + take * tp
                rem = rem - take
            end
        end
        ahStock = math.max(ahStock or 0, tierSumQty)
        if rem > 0 then
            -- 库存不够时，剩余缺口按最高档位价格估算并标记缺货
            total = total + rem * maxTierPrice
            return total, math.ceil(total / qty), ahStock, false
        end
        return total, math.ceil(total / qty), ahStock, true
    end

    local stockEnough = (ahStock == nil) or (ahStock >= qty)
    local total = qty * info.minPrice
    return total, info.minPrice, ahStock, stockEnough
end

-- 获取直接购买某物品的单价与来源 (比较 NPC无限直购 vs AH最低价，附带精华互转最优折算)
-- 返回: unitPrice, source("NPC"|"AH"), substituteInfo
function Planner:GetDirectUnitPrice(itemID)
    EnsureEssenceIndex()
    local item = ns.Items[itemID]
    local vp = item and item.vp
    local ahInfo = self:GetAHInfo(itemID)
    local ahPrice = ahInfo and ahInfo.minPrice

    local bestPrice = nil
    local bestSrc = "UNKNOWN"
    local subInfo = nil

    if vp and vp > 0 then
        bestPrice = vp
        bestSrc = "NPC"
    end
    if ahPrice and ahPrice > 0 then
        if not bestPrice or ahPrice < bestPrice then
            bestPrice = ahPrice
            bestSrc = "AH"
        end
    end

    -- 检查精华 1:3 互转是否有更便宜的买法
    local asGreater = essenceByGreater[itemID]
    if asGreater then
        local lInfo = self:GetAHInfo(asGreater.lesserID)
        if lInfo and lInfo.minPrice and lInfo.minPrice > 0 then
            local convPrice = lInfo.minPrice * 3
            if not bestPrice or convPrice < bestPrice then
                bestPrice = convPrice
                bestSrc = "AH"
                subInfo = { targetID = asGreater.lesserID, factor = 3, note = "买次级合强效" }
            end
        end
    end

    local asLesser = essenceByLesser[itemID]
    if asLesser then
        local gInfo = self:GetAHInfo(asLesser.greaterID)
        if gInfo and gInfo.minPrice and gInfo.minPrice > 0 then
            local convPrice = math.ceil(gInfo.minPrice / 3)
            if not bestPrice or convPrice < bestPrice then
                bestPrice = convPrice
                bestSrc = "AH"
                subInfo = { targetID = asLesser.greaterID, factor = 1 / 3, note = "买强效拆次级" }
            end
        end
    end

    return bestPrice, bestSrc, subInfo
end

-- 判断玩家是否已学会某个配方
function Planner:IsRecipeLearned(profKey, recipe)
    if recipe.src == "auto" then return true end
    if IsSpellKnown and IsSpellKnown(recipe.id) then return true end
    if IsPlayerSpell and IsPlayerSpell(recipe.id) then return true end
    local learned = ns.db and ns.db.learnedRecipes and ns.db.learnedRecipes[profKey]
    if learned and (learned[recipe.id] or learned[recipe.name]) then
        return true
    end
    return false
end

-- 获取物品/图纸的实时“需要等级”（从游戏客户端物品信息读取第5返回值 itemMinLevel）
function Planner:GetItemReqLevel(itemID)
    if not itemID then return 0 end
    local minLevel = 0
    if C_Item and C_Item.GetItemInfo then
        local _, _, _, _, reqLvl = C_Item.GetItemInfo(itemID)
        minLevel = reqLvl or 0
    elseif GetItemInfo then
        local _, _, _, _, reqLvl = GetItemInfo(itemID)
        minLevel = reqLvl or 0
    end
    return minLevel
end

-- 判断配方是否可用，以及获取图纸的一次性费用
-- 返回: available(bool), recipeCost(copper), recipeSource("LEARNED"|"TRAINER"|"NPC"|"AH")
function Planner:EvaluateRecipeAccess(profKey, recipe)
    -- 检查专精分支限制 (如侏儒/地精工程、龙鳞/元素/部族制皮)
    if recipe.reqSpec then
        local hasSpec = (IsPlayerSpell and IsPlayerSpell(recipe.reqSpec)) or (IsSpellKnown and IsSpellKnown(recipe.reqSpec))
        if not hasSpec then
            return false, 0, nil
        end
    end

    if self:IsRecipeLearned(profKey, recipe) then
        return true, 0, "LEARNED"
    end

    if recipe.src == "trainer" then
        return true, 0, "TRAINER"
    end

    -- 若玩家背包/银行里已经躺着这张图纸了，直接免费可用！
    if recipe.recipeItemID and ns.Scanner and ns.Scanner:GetOwnedCount(recipe.recipeItemID) > 0 then
        return true, 0, "OWNED_ITEM"
    end

    if recipe.src == "vendor" and recipe.recipeItemID then
        local rItem = ns.Items[recipe.recipeItemID]
        local vp = (rItem and rItem.vp) or 0
        local ahInfo = self:GetAHInfo(recipe.recipeItemID)
        if ahInfo and ahInfo.minPrice > 0 and (vp <= 0 or ahInfo.minPrice < vp) and (not ahInfo.totalQuantity or ahInfo.totalQuantity >= 1) then
            return true, ahInfo.minPrice, "AH"
        end
        if vp > 0 then
            return true, vp, "NPC"
        end
    end

    if recipe.src == "ah" and recipe.recipeItemID then
        if not ns.db.settings.includeNonTrainer then
            return false, 0, nil
        end
        -- 严格遵守规则：非训练师配方必须在 AH 搜索确认有货且低价时才使用
        local ahInfo = self:GetAHInfo(recipe.recipeItemID)
        if ahInfo and ahInfo.minPrice and ahInfo.minPrice > 0 then
            if ahInfo.totalQuantity == nil or ahInfo.totalQuantity >= 1 then
                return true, ahInfo.minPrice, "AH"
            end
        end
        return false, 0, nil
    end

    -- BoP (声望/任务/工匠文书等拾取绑定图纸) 未学时不可从 AH 购买，排除
    return false, 0, nil
end

-- 计算在技能点 s 制作 1 次配方的真实涨点概率 p(s)、期望次数 mu(s) 与方差 var(s)
function Planner:GetPointStats(recipe, s)
    if s < recipe.min or s >= recipe.gr then
        return nil, nil, nil, "gray"
    end
    if s < recipe.y then
        return 1.0, 1.0, 0.0, "orange"
    end
    local span = math.max(1, recipe.gr - recipe.y)
    local p = math.max(0.02, (recipe.gr - s) / span)
    local mu = 1.0 / p
    local var = (1.0 - p) / (p * p)
    local color = (s < recipe.g) and "yellow" or "green"
    return p, mu, var, color
end

-- 计算连续区间 [s1, s2) 使用同一配方所需的总制作次数（支持 90% 一次备足 与 期望均值）
function Planner:CalcSegmentCrafts(recipe, s1, s2, reserveMode)
    local sumMu = 0
    local sumVar = 0
    for s = s1, s2 - 1 do
        local _, mu, var = self:GetPointStats(recipe, s)
        if not mu then return nil, nil end
        sumMu = sumMu + mu
        sumVar = sumVar + var
    end
    local crafts
    if reserveMode == "safe" then
        crafts = math.ceil(sumMu + Z_90 * math.sqrt(sumVar) - 1e-9)
    else
        crafts = math.ceil(sumMu - 1e-9)
    end
    crafts = math.max(s2 - s1, crafts)
    local _, _, _, startColor = self:GetPointStats(recipe, s1)
    local _, _, _, endColor = self:GetPointStats(recipe, s2 - 1)
    return crafts, sumMu, startColor, endColor
end

-- 检查玩家是否已拥有满足 toolKey 的工具（高阶符文棒自动兼容低阶符文棒）
function Planner:HasRequiredTool(toolKey, craftedToolsSet)
    if not toolKey then return true end
    if craftedToolsSet and craftedToolsSet[toolKey] then return true end
    local tInfo = ns.Tools and ns.Tools[toolKey]
    if not tInfo then return true end

    if ns.Scanner then
        if ns.Scanner:GetOwnedCount(tInfo.itemID) > 0 then
            return true
        end
        -- 若是附魔符文棒，检查是否已有更高阶的符文棒
        if tInfo.rodTier and tInfo.rodTier > 0 then
            for k, other in pairs(ns.Tools) do
                if other.rodTier and other.rodTier >= tInfo.rodTier then
                    if (craftedToolsSet and craftedToolsSet[k]) or ns.Scanner:GetOwnedCount(other.itemID) > 0 then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- 计算单次制作成品的回血价值（用于展示：未绑定且AH有价按AH 95%与卖店价较高者，否则按卖店价）
function Planner:GetOutputRecoveryCopper(recipe, grossCraftCost)
    if not recipe or not recipe.outID then return 0 end
    local it = ns.Items[recipe.outID]
    if not it then return 0 end
    local vendorSell = it.sp or 0
    local ahNet = 0
    if it.bt ~= 1 then
        local ahInfo = self:GetAHInfo(recipe.outID)
        if ahInfo and ahInfo.minPrice and ahInfo.minPrice > 0 then
            ahNet = math.floor(ahInfo.minPrice * 0.95)
            if grossCraftCost and grossCraftCost > 0 then
                ahNet = math.min(ahNet, math.floor(grossCraftCost * 0.85))
            end
        end
    end
    local unitRec = math.max(vendorSell, ahNet)
    return math.floor(unitRec * (recipe.outCount or 1))
end

-- 计算DP选路专用的“风险调整后回血与惩罚”：
-- 1. 卖店回血100%确定零风险；AH卖出回血按数量阶梯递减折算，防止搓几百个滞销品砸盘
-- 2. 加入本金投入风险系数(18%)，优先选低投入短周期路线（如投入30G卖店回10G > 投入200G卖AH回190G）
-- 3. 除非卖店价接近成本(>=75%)，否则绿色概率阶段施加重度惩罚，避免在绿色下持续大量制造
function Planner:CalcRiskAdjustedCost(recipe, s, s2, crafts, segMatCost, baseUnitCraft)
    local outCount = (recipe.outCount or 1)
    local totalProduced = crafts * outCount
    local unitGross = baseUnitCraft or (segMatCost / math.max(1, crafts))
    local it = recipe.outID and ns.Items[recipe.outID]
    local vendorSell = (it and it.sp or 0) * outCount

    -- 卖店回血：零风险 100% 抵扣
    local safeVendorRec = vendorSell * crafts

    -- AH 卖出回血：使用线性保守折扣(25%)，消除“拆碎段白嫖前15个高回血”的DP套利漏洞
    local ahExtraRec = 0
    if it and it.bt ~= 1 then
        local ahInfo = self:GetAHInfo(recipe.outID)
        if ahInfo and ahInfo.minPrice and ahInfo.minPrice > 0 then
            local ahUnit = math.min(math.floor(ahInfo.minPrice * 0.95), math.floor(unitGross * 0.85))
            local extraPerUnit = math.max(0, ahUnit - (it.sp or 0))
            if extraPerUnit > 0 then
                -- 若单段制造超过40个，进一步压低AH回血预期防止砸盘
                local factor = (totalProduced > 40) and 0.10 or 0.25
                ahExtraRec = math.floor(extraPerUnit * totalProduced * factor)
            end
        end
    end

    local netCost = math.max(crafts, segMatCost - safeVendorRec - ahExtraRec)

    -- 本金投入风险惩罚（投入越大、周期越长，风险越高；只扣除无风险卖店部分后按18%计风险）
    local capitalAtRisk = math.max(0, segMatCost - safeVendorRec)
    local capitalRiskPenalty = math.floor(capitalAtRisk * 0.18)

    -- 绿色阶段惩罚：若需要额外掏钱买材料，严格禁止绿色(除非卖店>=75%成本)；若背包已有材料免费足够(segMatCost==0)，则允许优先消耗手头材料
    local greenPenalty = 0
    if (s2 - 1) >= recipe.g and vendorSell < unitGross * 0.75 then
        local greenSpan = s2 - math.max(s, recipe.g)
        if greenSpan > 0 then
            if segMatCost <= 0 then
                greenPenalty = 5000 * greenSpan -- 包里已有免费材料时，微弱惩罚(50银/点)优先于去AH花钱买，但仍次于免费橙/黄
            else
                greenPenalty = 100000000 * greenSpan
            end
        end
    end

    return netCost + capitalRiskPenalty + greenPenalty
end

-- 主入口：构建全局最省钱冲点路线与一站式采购清单
function Planner:BuildPlan(profKey, startSkill, targetSkill)
    -- 若未传 startSkill，优先使用角色当前已同步的真实技能点数
    if not startSkill then
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[profKey]
        startSkill = (cs and cs.rank and cs.rank > 0) and cs.rank or 1
    end
    startSkill = math.max(1, math.min(300, math.floor(tonumber(startSkill) or 1)))
    targetSkill = math.max(1, math.min(300, math.floor(tonumber(targetSkill) or 300)))

    local plan = {
        profKey = profKey,
        startSkill = startSkill,
        targetSkill = targetSkill,
        steps = {},
        shoppingList = {},
        recipeList = {},
        totalCost = 0,       -- 扣除现有库存后实际还需掏钱购买的总花费
        grossCost = 0,       -- 不扣库存的理论全额材料总价值
        recoveryTotal = 0,   -- 成品卖出(AH 95%)或卖店预估回血总额
        netFinalCost = 0,    -- 估算最终净花费 = totalCost - recoveryTotal
        savedByOwned = 0,    -- 现有背包/银行库存帮你省下的金币
        missingPrices = {},  -- 尚未扫描到AH价格的候选材料itemID列表
        lowStockItems = {},  -- AH库存不足以一次买齐的物品列表
        reserveMode = (ns.db and ns.db.settings and ns.db.settings.reserveMode) or "safe",
    }

    if startSkill >= targetSkill then
        ns.db.lastPlan = plan
        return plan
    end

    local recipes = ns.GetRecipesForProfession(profKey)
    local cfg = ns.db.settings
    local bySpellID = {}
    for _, r in ipairs(recipes) do
        bySpellID[r.id] = r
    end

    -- 第 1 步：筛选可访问配方，并做半成品自制成本松弛 (DAG Relaxation)
    local accessMap = {} -- [spellID] = { avail, recipeCost, recipeSrc }
    for _, r in ipairs(recipes) do
        local avail, rCost, rSrc = self:EvaluateRecipeAccess(profKey, r)
        if avail then
            accessMap[r.id] = { cost = rCost, src = rSrc }
        end
    end

    -- 计算每个物品的有效获取单价（直购 vs 本专业低等级配方自制）
    local effUnitPrice = {}   -- [itemID] = copper
    local selfCraftByOut = {} -- [outID] = { recipe = r, unitCost = copper }
    local missingSet = {}

    for itemID, it in pairs(ns.Items) do
        local p = self:GetDirectUnitPrice(itemID)
        if p then
            effUnitPrice[itemID] = p
        elseif REF_PRICES[itemID] then
            effUnitPrice[itemID] = REF_PRICES[itemID]
        else
            -- 结合无限服12月采集热修后的平民化兜底参考价（确保任何未扫专业都能生成合理路线）
            local fb = (it.sp and it.sp > 0) and (it.sp * 3) or ((it.q or 1) >= 2 and 2800 or 800)
            effUnitPrice[itemID] = fb
        end
    end

    -- 多轮松弛，穿透多级半成品（如 矿石->锭->螺栓->零件）
    for _ = 1, 4 do
        local changed = false
        for _, r in ipairs(recipes) do
            if accessMap[r.id] and r.outID and (accessMap[r.id].cost == 0) then
                local sum = 0
                local ok = true
                for _, reg in ipairs(r.regs) do
                    local p = effUnitPrice[reg[1]]
                    if not p then ok = false break end
                    sum = sum + p * reg[2]
                end
                if ok then
                    local outC = (r.outCount and r.outCount > 0) and r.outCount or 1
                    local unitC = math.ceil(sum / outC)
                    if not effUnitPrice[r.outID] or unitC < effUnitPrice[r.outID] then
                        effUnitPrice[r.outID] = unitC
                        selfCraftByOut[r.outID] = { recipe = r, unitCost = unitC }
                        changed = true
                    elseif not selfCraftByOut[r.outID] then
                        selfCraftByOut[r.outID] = { recipe = r, unitCost = unitC }
                    end
                end
            end
        end
        if not changed then break end
    end

    -- 计算每个可用配方的单次制作净成本，并记录缺失物价的候选材料
    local craftCostMap = {} -- [spellID] = singleCraftCopper
    for _, r in ipairs(recipes) do
        if accessMap[r.id] and r.gr > startSkill and r.min < targetSkill then
            local c = 0
            local ok = true
            for _, reg in ipairs(r.regs) do
                local iid, cnt = reg[1], reg[2]
                local p = effUnitPrice[iid]
                if not p then
                    ok = false
                    missingSet[iid] = true
                else
                    c = c + p * cnt
                end
            end
            if ok then
                if cfg.netRecovery and r.outID and ns.Items[r.outID] and ns.Items[r.outID].sp then
                    local recover = math.floor((ns.Items[r.outID].sp or 0) * (r.outCount or 1))
                    c = math.max(1, c - recover)
                end
                craftCostMap[r.id] = c
            end
        end
    end

    -- 第 2 步：执行全局区间动态规划 (Backward Interval Shortest Path DP)
    -- 支持两轮迭代：第1轮求基准最优路径，第2轮将前序步骤产出的半成品与玩家现有库存纳入边际成本微调！
    local virtualSurplus = {} -- [itemID] = 可免费抵扣的已有+前序半成品数量
    if cfg.deductOwned and ns.Scanner then
        for _, r in ipairs(recipes) do
            if craftCostMap[r.id] then
                for _, reg in ipairs(r.regs) do
                    local iid = reg[1]
                    if virtualSurplus[iid] == nil then
                        virtualSurplus[iid] = ns.Scanner:GetOwnedCount(iid)
                    end
                end
            end
        end
    end

    local chosenSegments = {}
    for iter = 1, 2 do
        local dp = {}
        local nextChoice = {}
        dp[targetSkill] = 0

        for s = targetSkill - 1, startSkill, -1 do
            local bestCost = math.huge
            local bestStep = nil

            for _, r in ipairs(recipes) do
                local baseUnitCraft = craftCostMap[r.id]
                if baseUnitCraft and s >= r.min and s < r.gr then
                    local acc = accessMap[r.id]
                    local maxS2 = math.min(targetSkill, r.gr)
                    local sumMu, sumVar = 0, 0

                    for s2 = s + 1, maxS2 do
                        local _, mu, var = self:GetPointStats(r, s2 - 1)
                        if not mu then break end
                        sumMu = sumMu + mu
                        sumVar = sumVar + var

                        if dp[s2] and dp[s2] < math.huge then
                            local crafts
                            if plan.reserveMode == "safe" then
                                crafts = math.ceil(sumMu + Z_90 * math.sqrt(sumVar) - 1e-9)
                            else
                                crafts = math.ceil(sumMu - 1e-9)
                            end
                            crafts = math.max(s2 - s, crafts)

                            -- 精确计算该段材料成本（含库存抵扣、AH阶梯价格与缺货避障）
                            local segMatCost = 0
                            local hasLowStock = false
                            for _, reg in ipairs(r.regs) do
                                local iid, cnt = reg[1], reg[2]
                                local totalNeed = crafts * cnt
                                local freeHave = virtualSurplus[iid] or 0
                                local netNeed = math.max(0, totalNeed - freeHave)

                                if netNeed > 0 then
                                    local dirPrice, dirSrc = self:GetDirectUnitPrice(iid)
                                    local sc = selfCraftByOut[iid]
                                    if sc and (not dirPrice or sc.unitCost < dirPrice) and sc.recipe.min <= s then
                                        segMatCost = segMatCost + netNeed * sc.unitCost
                                    elseif dirSrc == "AH" then
                                        local obTotal, _, _, enough = self:CalcAHOrderBookCost(iid, netNeed)
                                        segMatCost = segMatCost + (obTotal or (netNeed * effUnitPrice[iid]))
                                        if not enough then
                                            hasLowStock = true
                                        end
                                    else
                                        segMatCost = segMatCost + netNeed * (dirPrice or effUnitPrice[iid])
                                    end
                                end
                            end

                            if cfg.netRecovery ~= false then
                                segMatCost = self:CalcRiskAdjustedCost(r, s, s2, crafts, segMatCost, baseUnitCraft)
                            else
                                -- 即使关闭回血计算，也避免非卖店回本配方在绿色阶段大量制造
                                local unitGross = baseUnitCraft or (segMatCost / math.max(1, crafts))
                                local it = r.outID and ns.Items[r.outID]
                                local vendorSell = (it and it.sp or 0) * (r.outCount or 1)
                                if (s2 - 1) >= r.g and vendorSell < unitGross * 0.75 then
                                    local greenSpan = s2 - math.max(s, r.g)
                                    if greenSpan > 0 then
                                        if segMatCost <= 0 then
                                            segMatCost = segMatCost + 5000 * greenSpan
                                        else
                                            segMatCost = segMatCost + 100000000 * greenSpan
                                        end
                                    end
                                end
                            end

                            -- 简单材料优先：每多1种不同材料增加0.6银微弱权重；急救优先纯布绷带
                            local regCount = #(r.regs or {})
                            local complexityPenalty = math.max(0, regCount - 1) * 60
                            if profKey == "FirstAid" then
                                local regIt = (regCount == 1) and ns.Items[r.regs[1][1]]
                                local isPureCloth = regIt and regIt.name and (regIt.name:find("布") or regIt.name == "毛料" or regIt.name == "丝绸")
                                if not isPureCloth then
                                    complexityPenalty = complexityPenalty + 500000 -- 急救优先纯布绷带，避开药水/药膏/止血带
                                end
                            end

                            -- 尽量避免需要设施（如发酵桶、炼金实验室、熔炉等）才能制造的配方，除非无替代或明显更省
                            local stationPenalty = r.station and 30000 or 0

                            local penalty = SWITCH_PENALTY + complexityPenalty + stationPenalty
                            if hasLowStock and cfg.avoidLowStock then
                                penalty = penalty + LOW_STOCK_PENALTY
                            end

                            local totalCand = segMatCost + (acc.cost or 0) + penalty + dp[s2]
                            if totalCand < bestCost then
                                bestCost = totalCand
                                bestStep = {
                                    recipe = r,
                                    fromSkill = s,
                                    toSkill = s2,
                                    crafts = crafts,
                                    expectedCrafts = sumMu,
                                    recipeCost = acc.cost or 0,
                                    recipeSrc = acc.src,
                                }
                            end
                        end
                    end
                end
            end

            if bestStep then
                dp[s] = bestCost
                nextChoice[s] = bestStep
            else
                -- 若该单点因未扫描物价或熔炼固有断档无法连通，允许跳过 1 点并标记断档以保证后续区间继续规划
                if dp[s + 1] and dp[s + 1] < math.huge then
                    dp[s] = dp[s + 1] + 900000000
                    nextChoice[s] = { missing = true, fromSkill = s, toSkill = s + 1 }
                else
                    dp[s] = math.huge
                end
            end
        end

        -- 还原路径段并强制合并相邻同配方段
        chosenSegments = {}
        local cur = startSkill
        while cur < targetSkill and nextChoice[cur] do
            local st = nextChoice[cur]
            local prev = chosenSegments[#chosenSegments]
            if st.missing and prev and prev.missing then
                prev.toSkill = st.toSkill
            elseif st.recipe and prev and prev.recipe and prev.recipe.id == st.recipe.id then
                prev.toSkill = st.toSkill
                local crafts, sumMu, cStart, cEnd = self:CalcSegmentCrafts(prev.recipe, prev.fromSkill, prev.toSkill, plan.reserveMode)
                if crafts then
                    prev.crafts = crafts
                    prev.expectedCrafts = sumMu
                    prev.color = cStart
                    prev.endColor = cEnd
                end
            else
                local _, _, _, cStart = nil, nil, nil, "orange"
                local _, _, _, cEnd = nil, nil, nil, "orange"
                if st.recipe then
                    _, _, _, cStart = self:GetPointStats(st.recipe, st.fromSkill)
                    _, _, _, cEnd = self:GetPointStats(st.recipe, st.toSkill - 1)
                end
                st.color = cStart
                st.endColor = cEnd
                table.insert(chosenSegments, st)
            end
            cur = st.toSkill
        end

        -- 为第 2 轮收敛更新前序产出的半成品余料池
        if iter == 1 then
            local newSurplus = {}
            if cfg.deductOwned and ns.Scanner then
                for iid, v in pairs(virtualSurplus) do newSurplus[iid] = v end
            end
            for _, st in ipairs(chosenSegments) do
                if st.recipe and st.recipe.outID then
                    local produced = math.floor(st.crafts * (st.recipe.outCount or 1))
                    newSurplus[st.recipe.outID] = (newSurplus[st.recipe.outID] or 0) + produced
                end
            end
            virtualSurplus = newSurplus
        end
    end

    -- 第 3~5 步：统一由 FinalizePlan 完成工具链、余料抵扣、采购清单与三项花费核算
    return self:FinalizePlan(plan, profKey, startSkill, targetSkill, recipes, bySpellID, effUnitPrice, selfCraftByOut, chosenSegments, missingSet)
end

-- 构建插件自带的默认经典省钱推荐路线（基于无限服最新实装数据）
function Planner:BuildRecommendedPlan(profKey, startSkill, targetSkill)
    local recSpecs = ns.RecommendedRoutes and ns.RecommendedRoutes[profKey]
    if not recSpecs or #recSpecs == 0 then
        return self:BuildPlan(profKey, startSkill, targetSkill)
    end

    if not startSkill then
        local cs = ns.db and ns.db.charSkills and ns.db.charSkills[profKey]
        startSkill = (cs and cs.rank and cs.rank > 0) and cs.rank or 1
    end
    startSkill = math.max(1, math.min(300, math.floor(tonumber(startSkill) or 1)))
    targetSkill = math.max(1, math.min(300, math.floor(tonumber(targetSkill) or 300)))

    local plan = {
        profKey = profKey,
        startSkill = startSkill,
        targetSkill = targetSkill,
        isRecommended = true,
        steps = {},
        shoppingList = {},
        recipeList = {},
        totalCost = 0,
        grossCost = 0,
        recoveryTotal = 0,
        netFinalCost = 0,
        savedByOwned = 0,
        missingPrices = {},
        lowStockItems = {},
        reserveMode = (ns.db and ns.db.settings and ns.db.settings.reserveMode) or "safe",
    }

    if startSkill >= targetSkill then
        ns.db.lastPlan = plan
        return plan
    end

    local recipes = ns.GetRecipesForProfession(profKey)
    local bySpellID = {}
    for _, r in ipairs(recipes) do bySpellID[r.id] = r end

    local effUnitPrice, selfCraftByOut = {}, {}
    for itemID, it in pairs(ns.Items) do
        local p = self:GetDirectUnitPrice(itemID)
        if p then
            effUnitPrice[itemID] = p
        else
            effUnitPrice[itemID] = (it.sp and it.sp > 0) and (it.sp * 4) or ((it.q or 1) >= 2 and 3500 or 1200)
        end
    end
    for _ = 1, 3 do
        for _, r in ipairs(recipes) do
            if (r.src == "auto" or r.src == "trainer") and r.outID then
                local sum, ok = 0, true
                for _, reg in ipairs(r.regs) do
                    if not effUnitPrice[reg[1]] then ok = false break end
                    sum = sum + effUnitPrice[reg[1]] * reg[2]
                end
                if ok then
                    local uc = math.ceil(sum / math.max(1, r.outCount or 1))
                    if not effUnitPrice[r.outID] or uc < effUnitPrice[r.outID] then
                        effUnitPrice[r.outID] = uc
                        selfCraftByOut[r.outID] = { recipe = r, unitCost = uc }
                    elseif not selfCraftByOut[r.outID] then
                        selfCraftByOut[r.outID] = { recipe = r, unitCost = uc }
                    end
                end
            end
        end
    end

    local chosenSegments = {}
    for _, seg in ipairs(recSpecs) do
        local s1 = math.max(startSkill, seg.from)
        local s2 = math.min(targetSkill, seg.to)
        if s1 < s2 then
            local rec = bySpellID[seg.id]
            if rec then
                local crafts, sumMu, cStart, cEnd = self:CalcSegmentCrafts(rec, s1, s2, plan.reserveMode)
                if not crafts then
                    crafts = s2 - s1
                    sumMu = crafts
                    cStart = "yellow"
                    cEnd = "yellow"
                end
                local _, rCost, rSrc = self:EvaluateRecipeAccess(profKey, rec)
                table.insert(chosenSegments, {
                    recipe = rec,
                    fromSkill = s1,
                    toSkill = s2,
                    crafts = crafts,
                    expectedCrafts = sumMu,
                    color = cStart,
                    endColor = cEnd,
                    recipeCost = rCost or 0,
                    recipeSrc = rSrc,
                })
            end
        end
    end

    return self:FinalizePlan(plan, profKey, startSkill, targetSkill, recipes, bySpellID, effUnitPrice, selfCraftByOut, chosenSegments, {})
end

function Planner:FinalizePlan(plan, profKey, startSkill, targetSkill, recipes, bySpellID, effUnitPrice, selfCraftByOut, chosenSegments, missingSet)
    local cfg = ns.db.settings
    local craftedTools = {}
    local npcToolNeeds = {} -- [itemID] = 1
    local finalSteps = {}
    local simPool = {} -- 模拟当前背包可用余料 [itemID] = count
    local function getSimStock(iid)
        if simPool[iid] == nil then
            simPool[iid] = (cfg.deductOwned and ns.Scanner and ns.Scanner:GetOwnedCount(iid)) or 0
        end
        return simPool[iid]
    end

    local rawDemands = {} -- 最终需要对外采购的底层物料总需求 [itemID] = deficitCount
    local allGrossDemands = {} -- 不扣初始库存的总消耗统计
    local boughtRecipes = {}

    local function consumeReagents(recipe, crafts, atSkill)
        for _, reg in ipairs(recipe.regs) do
            local iid, cnt = reg[1], reg[2]
            local need = crafts * cnt
            allGrossDemands[iid] = (allGrossDemands[iid] or 0) + need

            local have = getSimStock(iid)
            local useStock = math.min(have, need)
            simPool[iid] = have - useStock
            local deficit = need - useStock

            if deficit > 0 then
                -- 判断缺口该直接买，还是用本专业自制半成品更划算（或AH根本没卖半成品）
                local dirPrice = self:GetDirectUnitPrice(iid)
                local sc = selfCraftByOut[iid]
                if sc and (not dirPrice or sc.unitCost < dirPrice) and sc.recipe.min <= atSkill and sc.recipe.id ~= recipe.id then
                    local outC = sc.recipe.outCount or 1
                    local subCrafts = math.ceil(deficit / outC)
                    table.insert(finalSteps, {
                        isSubCraft = true,
                        recipe = sc.recipe,
                        fromSkill = atSkill,
                        toSkill = atSkill,
                        crafts = subCrafts,
                        expectedCrafts = subCrafts,
                        color = "yellow",
                    })
                    consumeReagents(sc.recipe, subCrafts, atSkill)
                    -- consumeReagents 已把 subProduced 计入 simPool[iid]，现在从中扣除本次 deficit
                    simPool[iid] = math.max(0, getSimStock(iid) - deficit)
                else
                    rawDemands[iid] = (rawDemands[iid] or 0) + deficit
                end
            end
        end
        if recipe.outID then
            local produced = math.floor(crafts * (recipe.outCount or 1))
            simPool[recipe.outID] = getSimStock(recipe.outID) + produced
        end
    end

    local function ensureToolBeforeStep(toolKey)
        if not toolKey or self:HasRequiredTool(toolKey, craftedTools) then
            return
        end
        local tInfo = ns.Tools and ns.Tools[toolKey]
        if not tInfo then return end

        if tInfo.craftSpellID and bySpellID[tInfo.craftSpellID] then
            local toolRec = bySpellID[tInfo.craftSpellID]
            if toolRec.tool then
                ensureToolBeforeStep(toolRec.tool)
            end
            for _, reg in ipairs(toolRec.regs) do
                for tk, ti in pairs(ns.Tools) do
                    if ti.itemID == reg[1] then
                        ensureToolBeforeStep(tk)
                    end
                end
            end
            craftedTools[toolKey] = true
            -- 立即消费前阶底材并将产出的新工具棒放入 simPool，供下一阶符文棒无缝衔接抵扣！
            consumeReagents(toolRec, 1, toolRec.min)
            table.insert(finalSteps, {
                isToolStep = true,
                recipe = toolRec,
                fromSkill = toolRec.min,
                toSkill = toolRec.min,
                crafts = 1,
                expectedCrafts = 1,
                color = "orange",
                toolItemID = tInfo.itemID,
            })
        elseif tInfo.vendorPrice then
            craftedTools[toolKey] = true
            npcToolNeeds[tInfo.itemID] = 1
        end
    end

    -- 全专业必做/必备核心工具表（只要冲点目标跨过对应等级且尚未拥有，自动纳入路线与采购清单）
    local MANDATORY_TOOLS = {
        Alchemy = {
            { key = "philosophers_stone", atSkill = 225 },
        },
        Engineering = {
            { key = "arclight_spanner", atSkill = 50 },
            { key = "gyromatic_micro_adjustor", atSkill = 175 },
        },
        Enchanting = {
            { key = "runed_copper_rod", atSkill = 1 },
            { key = "runed_silver_rod", atSkill = 100 },
            { key = "runed_golden_rod", atSkill = 150 },
            { key = "runed_truesilver_rod", atSkill = 200 },
            { key = "runed_arcanite_rod", atSkill = 290, onlyIfAvail = true },
        },
        Blacksmithing = {
            { key = "blacksmith_hammer", atSkill = 1 },
        },
    }
    local profMandatory = MANDATORY_TOOLS[profKey] or {}
    local mandatoryDone = {}

    local function checkAndInsertMandatoryTool(tSpec)
        if mandatoryDone[tSpec.key] then return end
        mandatoryDone[tSpec.key] = true
        if self:HasRequiredTool(tSpec.key, craftedTools) then return end

        local tInfo = ns.Tools and ns.Tools[tSpec.key]
        if not tInfo then return end
        local toolRec = tInfo.craftSpellID and bySpellID[tInfo.craftSpellID]
        if tSpec.onlyIfAvail and toolRec and not self:EvaluateRecipeAccess(profKey, toolRec) then
            return
        end

        ensureToolBeforeStep(tSpec.key)
        if toolRec and toolRec.recipeItemID and not self:IsRecipeLearned(profKey, toolRec) then
            local ownRec = ns.Scanner and ns.Scanner:GetOwnedCount(toolRec.recipeItemID) or 0
            if ownRec == 0 and not boughtRecipes[toolRec.recipeItemID] then
                local avail, rCost, rSrc = self:EvaluateRecipeAccess(profKey, toolRec)
                if avail and rCost > 0 then
                    boughtRecipes[toolRec.recipeItemID] = true
                    local rItem = ns.Items[toolRec.recipeItemID]
                    table.insert(plan.recipeList, {
                        itemID = toolRec.recipeItemID,
                        name = (rItem and rItem.name) or ("图纸#" .. toolRec.recipeItemID),
                        icon = rItem and rItem.icon,
                        forRecipe = toolRec.name,
                        price = rCost,
                        source = rSrc or "NPC",
                    })
                    plan.totalCost = plan.totalCost + rCost
                    plan.grossCost = plan.grossCost + rCost
                end
            end
        end
    end

    for _, st in ipairs(chosenSegments) do
        if st.missing then
            table.insert(finalSteps, st)
        elseif st.recipe then
            for _, tSpec in ipairs(profMandatory) do
                if targetSkill > tSpec.atSkill and st.toSkill > tSpec.atSkill then
                    checkAndInsertMandatoryTool(tSpec)
                end
            end

            ensureToolBeforeStep(st.recipe.tool)

            -- 记录需购买的非训练师图纸
            if st.recipeCost and st.recipeCost > 0 and st.recipe.recipeItemID and not boughtRecipes[st.recipe.recipeItemID] then
                boughtRecipes[st.recipe.recipeItemID] = true
                local rItem = ns.Items[st.recipe.recipeItemID]
                table.insert(plan.recipeList, {
                    itemID = st.recipe.recipeItemID,
                    name = (rItem and rItem.name) or ("图纸#" .. st.recipe.recipeItemID),
                    icon = rItem and rItem.icon,
                    forRecipe = st.recipe.name,
                    price = st.recipeCost,
                    source = st.recipeSrc or "AH",
                })
                plan.totalCost = plan.totalCost + st.recipeCost
                plan.grossCost = plan.grossCost + st.recipeCost
            end

            consumeReagents(st.recipe, st.crafts, st.fromSkill)
            table.insert(finalSteps, st)
        end
    end

    plan.steps = finalSteps

    for toolItemID, cnt in pairs(npcToolNeeds) do
        rawDemands[toolItemID] = (rawDemands[toolItemID] or 0) + cnt
        allGrossDemands[toolItemID] = (allGrossDemands[toolItemID] or 0) + cnt
    end

    -- 第 5 步：执行精华 1:3 智能拆合折算 & 生成最终一站式采购清单 (Shopping List)
    local finalBuyMap = {} -- [buyItemID] = { needToBuy = n, note = str, origGross = g }
    for iid, deficit in pairs(rawDemands) do
        if deficit > 0 then
            local _, _, subInfo = self:GetDirectUnitPrice(iid)
            if subInfo and subInfo.targetID then
                local convNeed = math.ceil(deficit * subInfo.factor)
                local entry = finalBuyMap[subInfo.targetID] or { needToBuy = 0, notes = {} }
                entry.needToBuy = entry.needToBuy + convNeed
                entry.notes[subInfo.note] = true
                finalBuyMap[subInfo.targetID] = entry
            else
                local entry = finalBuyMap[iid] or { needToBuy = 0, notes = {} }
                entry.needToBuy = entry.needToBuy + deficit
                finalBuyMap[iid] = entry
            end
        end
    end

    -- 同时把已全部由背包库存满足的材料（needToBuy == 0）也列出来标绿 [已备齐]，让玩家心里有底！
    for iid, gross in pairs(allGrossDemands) do
        if not finalBuyMap[iid] then
            -- 检查是否已被精华折算走
            local _, _, subInfo = self:GetDirectUnitPrice(iid)
            if not (subInfo and rawDemands[iid] and rawDemands[iid] > 0) then
                finalBuyMap[iid] = { needToBuy = 0, notes = {}, grossOnly = gross }
            end
        end
    end

    for iid, bInfo in pairs(finalBuyMap) do
        local item = ns.Items[iid] or { name = "物品#" .. iid, icon = 134400 }
        local owned = (ns.Scanner and ns.Scanner:GetOwnedCount(iid)) or 0
        local needBuy = bInfo.needToBuy
        local totalReq = bInfo.grossOnly or (needBuy + math.min(owned, allGrossDemands[iid] or owned))
        if totalReq < needBuy then totalReq = needBuy end

        local unitPrice, src = self:GetDirectUnitPrice(iid)
        unitPrice = unitPrice or 0
        local totalCost = 0
        local ahStock = nil
        local stockEnough = true

        if src == "AH" and needBuy > 0 then
            local obTotal, obAvg, stQty, enough = self:CalcAHOrderBookCost(iid, needBuy)
            if obTotal then
                totalCost = obTotal
                unitPrice = obAvg
                ahStock = stQty
                stockEnough = enough
            else
                totalCost = needBuy * unitPrice
            end
        else
            if src == "UNKNOWN" and item.vp then
                src = "NPC"
                unitPrice = item.vp
            end
            totalCost = needBuy * unitPrice
            if src == "AH" then
                local ahInfo = self:GetAHInfo(iid)
                ahStock = ahInfo and ahInfo.totalQuantity
            end
        end

        if not stockEnough and needBuy > 0 then
            table.insert(plan.lowStockItems, item.name)
        end

        local noteList = {}
        for nk in pairs(bInfo.notes or {}) do table.insert(noteList, nk) end
        local noteStr = (#noteList > 0) and table.concat(noteList, "/") or nil

        local grossItemCost = totalReq * unitPrice
        plan.grossCost = plan.grossCost + grossItemCost
        plan.totalCost = plan.totalCost + totalCost

        -- 计算每个步骤的大致单段花费供 UI 展示
        table.insert(plan.shoppingList, {
            itemID = iid,
            name = item.name,
            icon = item.icon,
            quality = item.q or 1,
            count = totalReq,
            owned = owned,
            needToBuy = needBuy,
            unitPrice = unitPrice,
            totalCost = totalCost,
            source = src,
            ahStock = ahStock,
            stockEnough = stockEnough,
            note = noteStr,
        })
    end

    plan.savedByOwned = math.max(0, plan.grossCost - plan.totalCost)

    -- 为每个路线阶段填充参考花费与成品回血总额（跳过[工具]与已被消耗的[底材]，避免重复计算；AH卖出按保守防砸盘折算）
    local totalRec = 0
    for _, st in ipairs(plan.steps) do
        if st.recipe then
            local sc = 0
            for _, reg in ipairs(st.recipe.regs) do
                sc = sc + (effUnitPrice[reg[1]] or 0) * reg[2] * (st.crafts or 1)
            end
            st.estCost = sc + (st.recipeCost or 0)

            if not st.isSubCraft and not st.isToolStep and st.recipe.outID then
                local crafts = math.max(1, st.crafts or 1)
                local outCount = st.recipe.outCount or 1
                local totalProduced = crafts * outCount
                local it = ns.Items[st.recipe.outID]
                local vendorSell = (it and it.sp or 0) * totalProduced

                local ahExtra = 0
                if it and it.bt ~= 1 then
                    local ahInfo = self:GetAHInfo(st.recipe.outID)
                    if ahInfo and ahInfo.minPrice and ahInfo.minPrice > 0 then
                        local unitGross = sc / crafts
                        local ahUnit = math.min(math.floor(ahInfo.minPrice * 0.95), math.floor(unitGross * 0.85))
                        local extraPerUnit = math.max(0, ahUnit - (it.sp or 0))
                        if extraPerUnit > 0 then
                            local t1 = math.min(totalProduced, 15)
                            local t2 = math.max(0, math.min(totalProduced, 40) - 15)
                            local t3 = math.max(0, totalProduced - 40)
                            ahExtra = math.floor(extraPerUnit * (t1 * 0.50 + t2 * 0.15 + t3 * 0.05))
                        end
                    end
                end
                totalRec = totalRec + vendorSell + ahExtra
            end
        end
    end
    -- 总账忽略铜单位（向下取整到银）
    plan.totalCost = math.floor(plan.totalCost / 100) * 100
    plan.grossCost = math.floor(plan.grossCost / 100) * 100
    plan.recoveryTotal = math.floor(totalRec / 100) * 100
    plan.netFinalCost = math.max(0, plan.totalCost - plan.recoveryTotal)

    -- 排序采购清单：未集齐的 AH 材料排最前（按金额降序），其次 NPC 直购材料，已集齐的排最后
    table.sort(plan.shoppingList, function(a, b)
        local aDone = (a.needToBuy == 0)
        local bDone = (b.needToBuy == 0)
        if aDone ~= bDone then return not aDone end
        if a.source ~= b.source then
            return a.source == "AH"
        end
        if a.totalCost ~= b.totalCost then
            return a.totalCost > b.totalCost
        end
        return a.itemID < b.itemID
    end)

    for mID in pairs(missingSet) do
        local it = ns.Items[mID]
        table.insert(plan.missingPrices, (it and it.name) or ("物品#" .. mID))
    end
    table.sort(plan.missingPrices)

    ns.db.lastPlan = plan
    return plan
end
