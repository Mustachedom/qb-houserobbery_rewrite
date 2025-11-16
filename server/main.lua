local QBCore = exports['qb-core']:GetCoreObject()
local flags = {}

local function checkDistance(src, coords, dist)
    local pcoords = GetEntityCoords(GetPlayerPed(src))
    local distance = #(pcoords - vector3(coords.x, coords.y, coords.z))
    if distance <= dist then
        return true
    else
        local Player = QBCore.Functions.GetPlayer(src)
        local ID = Player.PlayerData.citizenid
        if flags[ID] then
            flags[ID] = flags[ID] + 1
        else
            flags[ID] = 1
        end
        if flags[ID] >= 4 then
            print('Player:' ..ID..' kicked for cheating (houserobbery)')
            DropPlayer(src, 'Kicked for cheating (houserobbery)')
        end
        return false
    end
end
-- Functions

local function ResetHouseStateTimer(house)
    CreateThread(function()
        Wait(Config.TimeToCloseDoors * 60000)
        Houses[house].opened = false
        for _, v in pairs(Houses[house].furniture) do
            v.searched = false
        end
        GlobalState.QBHouseRobbery = Houses
    end)
end


-- Events

RegisterNetEvent('qb-houserobbery:server:Busy', function(house)
    local src = source
    if not checkDistance(src, Houses[house].coords, 4.0) then
        return
    end
    Houses[house].busy = not Houses[house].busy
    GlobalState.QBHouseRobbery = Houses
end)

RegisterNetEvent('qb-houserobbery:server:busyFurn', function(house, cabin)
    local src = source
    local hCoords, cCoords = Houses[house].coords, Houses[house].furniture[cabin].coords
    local location = vector3(hCoords.x + cCoords.x, hCoords.y + cCoords.y, hCoords.z + cCoords.z - Config.MinZOffset)
    if not checkDistance(src, location, 4.0) then
        return
    end
    Houses[house].furniture[cabin].busy = not Houses[house].furniture[cabin].busy
    GlobalState.QBHouseRobbery = Houses
end)


RegisterNetEvent('qb-houserobbery:server:enterHouse', function(house)
    local src = source
    if not checkDistance(src, Houses[house].coords, 4.0) then
        return
    end
    local Player = QBCore.Functions.GetPlayer(src)
    local need = 0
    if Player.Functions.HasItem('lockpick') and Player.Functions.HasItem('screwdriverset') then
        need = need + 1
    end
    if Player.Functions.HasItem('advancedlockpick') then
        need = need + 1
    end
    if need == 0 then
        return
    end
    if not Houses[house].opened then
        ResetHouseStateTimer(house)
    end
   TriggerClientEvent('qb-houserobbery:client:enterHouse', src, house)
   Houses[house].opened = true
   GlobalState.QBHouseRobbery = Houses
end)

RegisterNetEvent('qb-houserobbery:server:searchFurniture', function(cabin, house)
    local src = source
    local hCoords, cCoords = Houses[house].coords, Houses[house].furniture[cabin].coords
    local location = vector3(hCoords.x + cCoords.x, hCoords.y + cCoords.y, hCoords.z + cCoords.z - Config.MinZOffset)
    if not checkDistance(src, location, 4.0) then
        return
    end
    if not Houses[house].opened then
        return
    end
    local tier = Houses[house].tier
    local availableItems = Rewards[tier][Houses[house].furniture[cabin].type]
    local itemCount = math.random(0, 3)
    if itemCount > 0 then
        for _ = 1, itemCount do
            local selectedItem = availableItems[math.random(1, #availableItems)]
            local itemInfo = QBCore.Shared.Items[selectedItem.item]

            if not itemInfo.unique then
                local amount = math.random(selectedItem.min, selectedItem.max)
                exports['qb-inventory']:AddItem(src, selectedItem.item, amount, false, false, 'qb-houserobbery:server:searchFurniture')
            else
                exports['qb-inventory']:AddItem(src, selectedItem.item, 1, false, false, 'qb-houserobbery:server:searchFurniture')
            end
            TriggerClientEvent('qb-inventory:client:ItemBox', src, itemInfo, 'add')
            Wait(500)
        end
    else
        TriggerClientEvent('QBCore:Notify', src, Lang:t('error.emty_box'), 'error')
    end
    Houses[house].furniture[cabin].searched = true
    Houses[house].furniture[cabin].busy = false
    GlobalState.QBHouseRobbery = Houses
end)

RegisterNetEvent('qb-houserobbery:server:break', function(house)
    local src = source
    if not checkDistance(src, Houses[house].coords, 4.0) then
        return
    end
    local Player = QBCore.Functions.GetPlayer(src)
    if Player.Functions.HasItem('advancedlockpick') then
        local math = math.random(1, 100)
        if math < Config.ChanceToBreakAdvancedLockPick then
            Player.Functions.RemoveItem('advancedlockpick', 1, false, 'qb-houserobbery:server:break')
            TriggerClientEvent('QBCore:Notify', src, Lang:t('info.alockpick_broke'), 'error')
        end
        return
    end
    if Player.Functions.HasItem('lockpick') then
        local math = math.random(1, 100)
        if math < Config.ChanceToBreakLockPick then
            Player.Functions.RemoveItem('lockpick', 1, false, 'qb-houserobbery:server:break')
            TriggerClientEvent('QBCore:Notify', src, Lang:t('info.lockpick_broke'), 'error')
        end
        return
    end
end)