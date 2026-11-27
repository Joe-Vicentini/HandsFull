require "TimedActions/ISTransferAction"
require "ISUI/ISInventoryPage"

HandsFull = HandsFull or {}

local positions = setmetatable({}, { __mode = "k" })

local function isCarried(player, item)
    return item == player:getPrimaryHandItem()
        or item == player:getSecondaryHandItem()
        or player:getWornItems():contains(item)
        or player:getAttachedItems():contains(item)
end

function HandsFull.onPlayerUpdate(player)
    if not player or player:isDead() then
        return
    end

    local x, y, z = player:getX(), player:getY(), player:getZ()
    local previous = positions[player]
    positions[player] = { x = x, y = y, z = z }

    if not previous or (previous.x == x and previous.y == y and previous.z == z) then
        return
    end

    local square = player:getCurrentSquare()
    if not square or player:getVehicle() or isClient() then
        return
    end

    local inventory = player:getInventory()
    local floor = ISInventoryPage.GetFloorContainer(player:getPlayerNum())
    local items = inventory:getItems()
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        if not isCarried(player, item) then
            local dropSquare = ISTransferAction:getNotFullFloorSquare(player, item, floor)
            if dropSquare then
                ISTransferAction:transferItem(player, item, inventory, floor, dropSquare)
                inventory:setDrawDirty(true)
                floor:setDrawDirty(true)
                ISInventoryPage.renderDirty = true
            end
        end
    end
end

Events.OnPlayerUpdate.Add(HandsFull.onPlayerUpdate)
