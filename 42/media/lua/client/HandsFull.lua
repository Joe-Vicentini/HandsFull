require "TimedActions/ISEquipWeaponAction"

HandsFull = HandsFull or {}

local function isCarried(player, item)
    return item == player:getPrimaryHandItem()
        or item == player:getSecondaryHandItem()
        or player:getWornItems():contains(item)
        or player:getAttachedItems():contains(item)
end

function HandsFull.onPlayerUpdate(player)
    if not player or player:isDead() or not player:isMoving() then
        return
    end

    local square = player:getCurrentSquare()
    if not square or player:getVehicle() then
        return
    end

    local inventory = player:getInventory()
    local items = inventory:getItems()
    for i = items:size() - 1, 0, -1 do
        local item = items:get(i)
        if not isCarried(player, item) then
            local x, y, z = ISTransferAction.GetDropItemOffset(player, square, item)
            inventory:Remove(item)
            sendRemoveItemFromContainer(inventory, item)
            square:AddWorldInventoryItem(item, x, y, z)
            ISInventoryPage.renderDirty = true
        end
    end
end

Events.OnPlayerUpdate.Add(HandsFull.onPlayerUpdate)
