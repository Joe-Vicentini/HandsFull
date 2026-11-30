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

local function tryStoreItem(player, item, inventory, containers)
    if #containers == 0 or not inventory:isRemoveItemAllowed(item) then
        return false
    end
    for _, container in ipairs(containers) do
        if not container:isInside(item)
            and container:isItemAllowed(item)
            and container:hasRoomFor(player, item) then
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
    if not options or options.AutoStoreBeforeDrop ~= false then
        containers = getStorageContainers(player)
    end
    local floor = ISInventoryPage.GetFloorContainer(player:getPlayerNum())
    local items = inventory:getItems()
    local dropped = false
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        if not isCarried(player, item, keepPersonalItems)
            and not tryStoreItem(player, item, inventory, containers) then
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
