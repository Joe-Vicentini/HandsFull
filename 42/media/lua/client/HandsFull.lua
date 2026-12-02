require "TimedActions/ISTransferAction"
require "ISUI/ISInventoryPage"

HandsFull = HandsFull or {}

local positions = setmetatable({}, { __mode = "k" })

local personalItems = {
    ["Base.Wallet"] = true,
    ["Base.Wallet_Female"] = true,
    ["Base.Wallet_Male"] = true,
    ["Base.Wallet_Hide"] = true,
    ["Base.IDcard"] = true,
    ["Base.IDcard_Blank"] = true,
    ["Base.IDcard_Female"] = true,
    ["Base.IDcard_Male"] = true,
    ["Base.IDcard_Stolen"] = true,
    ["Base.Money"] = true,
    ["Base.Key1"] = true,
    ["Base.CarKey"] = true,
    ["Base.KeyPadlock"] = true,
    ["Base.Key_Blank"] = true,
    ["Base.KeyRing"] = true,
    ["Base.KeyRing_CarDealer"] = true,
    ["Base.KeyRing_Racing12"] = true,
    ["Base.KeyRing_Racing34"] = true,
    ["Base.KeyRing_Racing58"] = true,
    ["Base.KeyRing_EagleFlag"] = true,
    ["Base.KeyRing_Bass"] = true,
    ["Base.KeyRing_BlueFox"] = true,
    ["Base.KeyRing_Bug"] = true,
    ["Base.KeyRing_EightBall"] = true,
    ["Base.KeyRing_Forged"] = true,
    ["Base.KeyRing_Clover"] = true,
    ["Base.KeyRing_Forged_Gold"] = true,
    ["Base.KeyRing_Hotdog"] = true,
    ["Base.KeyRing_Kitty"] = true,
    ["Base.KeyRing_Large"] = true,
    ["Base.KeyRing_Nolans"] = true,
    ["Base.KeyRing_Panther"] = true,
    ["Base.KeyRing_PineTree"] = true,
    ["Base.KeyRing_PrayingHands"] = true,
    ["Base.KeyRing_RabbitFoot"] = true,
    ["Base.KeyRing_RainbowStar"] = true,
    ["Base.KeyRing_RubberDuck"] = true,
    ["Base.KeyRing_Sexy"] = true,
    ["Base.KeyRing_Forged_Silver"] = true,
    ["Base.KeyRing_Spiffos"] = true,
    ["Base.KeyRing_StinkyFace"] = true,
    ["Base.KeyRing_WestMaple"] = true,
    ["Base.KeyRing_SecurityPass"] = true,
}

local walletItems = {
    ["Base.Money"] = true,
    ["Base.CreditCard"] = true,
    ["Base.IDcard"] = true,
    ["Base.IDcard_Blank"] = true,
    ["Base.IDcard_Female"] = true,
    ["Base.IDcard_Male"] = true,
    ["Base.IDcard_Stolen"] = true,
}

local purseItems = {
    ["Base.Lipstick"] = true,
    ["Base.MakeupEyeshadow"] = true,
    ["Base.MakeupFoundation"] = true,
    ["Base.Perfume"] = true,
    ["Base.Comb"] = true,
    ["Base.Mirror"] = true,
    ["Base.Hairgel"] = true,
    ["Base.Hairspray2"] = true,
    ["Base.Locket"] = true,
}

local function getPreferredStorageType(item)
    local fullType = item:getFullType()
    if walletItems[fullType] then
        return "wallet"
    elseif purseItems[fullType] or string.match(fullType, "^Base%.Earring_")
        or string.match(fullType, "^Base%.Bracelet_") or string.match(fullType, "^Base%.Ring_")
        or string.match(fullType, "^Base%.Necklace_") or string.match(fullType, "^Base%.NecklaceLong_") then
        return "purse"
    elseif item:getCategory() == "Key" or instanceof(item, "Key") then
        return "keyring"
    end
end

local function getSpecialContainerType(item)
    if not instanceof(item, "InventoryContainer") then
        return nil
    end
    local fullType = item:getFullType()
    if fullType == "Base.Wallet" or fullType == "Base.Wallet_Female"
        or fullType == "Base.Wallet_Male" or fullType == "Base.Wallet_Hide" then
        return "wallet"
    elseif fullType == "Base.Purse" or fullType == "Base.Handbag" then
        return "purse"
    elseif (personalItems[fullType] and string.sub(fullType, 1, 12) == "Base.KeyRing")
        or (ItemTag and ItemTag.KEY_RING and item:hasTag(ItemTag.KEY_RING)) then
        return "keyring"
    end
end

local function isCarried(player, item, keepPersonalItems)
    return item == player:getPrimaryHandItem()
        or item == player:getSecondaryHandItem()
        or player:getWornItems():contains(item)
        or player:getAttachedItems():contains(item)
        or (keepPersonalItems and personalItems[item:getFullType()])
end

local function getStorageContainers(player)
    local containers, bags, other = {}, {}, {}
    local wornItems = player:getWornItems()
    local back = player:getClothingItem_Back()
    for i = 0, wornItems:size() - 1 do
        local item = wornItems:get(i):getItem()
        if instanceof(item, "InventoryContainer") then
            local container = item:getInventory()
            if container then
                if item == back then
                    table.insert(containers, container)
                elseif item:getDisplayCategory() == "Bag" then
                    table.insert(bags, container)
                else
                    table.insert(other, container)
                end
            end
        end
    end
    for _, container in ipairs(bags) do
        table.insert(containers, container)
    end
    for _, container in ipairs(other) do
        table.insert(containers, container)
    end
    return containers
end

local function getSpecialContainers(player, inventory, keepPersonalItems)
    local containers = { wallet = {}, purse = {}, keyring = {} }
    local visited = {}
    local function collect(item)
        if not instanceof(item, "InventoryContainer") then
            return
        end
        local container = item:getInventory()
        if not container or visited[container] then
            return
        end
        visited[container] = true
        local kind = getSpecialContainerType(item)
        if kind then
            table.insert(containers[kind], container)
        end
        local items = container:getItems()
        for i = 0, items:size() - 1 do
            collect(items:get(i))
        end
    end

    local items = inventory:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if isCarried(player, item, keepPersonalItems) then
            collect(item)
        end
    end
    return containers
end

local function hasRoomInParents(player, item, inventory, container)
    local owner = container:getContainingItem()
    local parent = owner and owner:getContainer()
    while parent and parent ~= inventory do
        if not parent:hasRoomFor(player, item) then
            return false
        end
        owner = parent:getContainingItem()
        parent = owner and owner:getContainer()
    end
    return parent == inventory
end

local function tryStoreItem(player, item, inventory, containers, checkParents)
    if #containers == 0 or not inventory:isRemoveItemAllowed(item) then
        return false
    end
    for _, container in ipairs(containers) do
        if not container:isInside(item)
            and container:isItemAllowed(item)
            and container:hasRoomFor(player, item)
            and (not checkParents or hasRoomInParents(player, item, inventory, container)) then
            ISTransferAction:transferItem(player, item, inventory, container, nil)
            if not inventory:getItems():contains(item) then
                inventory:setDrawDirty(true)
                container:setDrawDirty(true)
                ISInventoryPage.renderDirty = true
                return true
            end
        end
    end
    return false
end

function HandsFull.onPlayerUpdate(player)
    if not player or player:isDead() then
        return
    end

    local x, y, z = player:getX(), player:getY(), player:getZ()
    local previous = positions[player]
    local square = player:getCurrentSquare()
    if not square or player:getVehicle() or isClient() then
        positions[player] = nil
        return
    end

    if not previous then
        positions[player] = { x = x, y = y, z = z, distance = 0 }
        return
    end

    local dx, dy, dz = x - previous.x, y - previous.y, z - previous.z
    if dx == 0 and dy == 0 and dz == 0 then
        return
    end

    previous.x, previous.y, previous.z = x, y, z
    previous.distance = previous.distance + math.sqrt(dx * dx + dy * dy + dz * dz)

    local options = SandboxVars and SandboxVars.HandsFull
    local threshold = options and options.DropDistance or 3
    if previous.distance < threshold then
        return
    end

    previous.distance = 0
    local keepPersonalItems = not options or options.KeepPersonalItems ~= false
    local inventory = player:getInventory()
    local containers = {}
    local specialContainers = {}
    local autoStore = not options or options.AutoStoreBeforeDrop ~= false
    if autoStore then
        containers = getStorageContainers(player)
        -- Secure loose wallets, purses and keyrings before using them as destinations.
        local items = inventory:getItems()
        for i = items:size() - 1, 0, -1 do
            local item = items:get(i)
            if getSpecialContainerType(item) and not isCarried(player, item, keepPersonalItems) then
                tryStoreItem(player, item, inventory, containers)
            end
        end
        specialContainers = getSpecialContainers(player, inventory, keepPersonalItems)
    end
    local floor = ISInventoryPage.GetFloorContainer(player:getPlayerNum())
    local items = inventory:getItems()
    local dropped = false
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        local stored = false
        if autoStore and not isCarried(player, item, false) then
            local preferred = getPreferredStorageType(item)
            if preferred then
                stored = tryStoreItem(player, item, inventory, specialContainers[preferred], true)
                    or tryStoreItem(player, item, inventory, containers)
            elseif not isCarried(player, item, keepPersonalItems) then
                stored = tryStoreItem(player, item, inventory, containers)
            end
        end
        if not stored and not isCarried(player, item, keepPersonalItems) then
            local dropSquare = ISTransferAction:getNotFullFloorSquare(player, item, floor)
            if dropSquare then
                ISTransferAction:transferItem(player, item, inventory, floor, dropSquare)
                if item:getWorldItem() then
                    dropped = true
                end
                inventory:setDrawDirty(true)
                floor:setDrawDirty(true)
                ISInventoryPage.renderDirty = true
            end
        end
    end

    if dropped then
        if not options or options.PlayDropSound ~= false then
            player:playSound("BroomDrop")
        end
        local multiplier = options and options.DropNoiseRadiusMultiplier or 1.0
        local radius = math.floor(6 * multiplier + 0.5)
        if radius > 0 then
            player:addWorldSoundUnlessInvisible(radius, 10, false)
        end
    end
end

Events.OnPlayerUpdate.Add(HandsFull.onPlayerUpdate)
