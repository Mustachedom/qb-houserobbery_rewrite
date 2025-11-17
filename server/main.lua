local QBCore = exports['qb-core']:GetCoreObject()
local flags = {}

--server_config already load all the houses in GlobalState so Houses should not be needed

local function doesHouseExist(house) -- lets check if the house actually exist
    if not GlobalState.QBHouseRobbery[house] then
        print(("Invalid House: %s"):format(house))
        return false
    end
    return true
end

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
        if not (doesHouseExist(house)) then return end
        GlobalState.QBHouseRobbery[house].opened = false
        for _, v in pairs(GlobalState.QBHouseRobbery[house].furniture) do
            v.searched = false
        end
    end)
end


-- Events

RegisterNetEvent('qb-houserobbery:server:Busy', function(house)
    local src = source
    if not (doesHouseExist(house)) then return end
    if not checkDistance(src, GlobalState.QBHouseRobbery[house].coords, 4.0) then
        return
    end
    GlobalState.QBHouseRobbery[house].busy = not GlobalState.QBHouseRobbery[house].busy
end)

RegisterNetEvent('qb-houserobbery:server:busyFurn', function(house, cabin)
    local src = source
    if not (doesHouseExist(house)) then return end
    local hCoords, cCoords = GlobalState.QBHouseRobbery[house].coords, GlobalState.QBHouseRobbery[house].furniture[cabin].coords
    local location = vector3(hCoords.x + cCoords.x, hCoords.y + cCoords.y, hCoords.z + cCoords.z - Config.MinZOffset)
    if not checkDistance(src, location, 4.0) then
        return
    end
    GlobalState.QBHouseRobbery[house].furniture[cabin].busy = not GlobalState.QBHouseRobbery[house].furniture[cabin].busy
    --GlobalState.QBHouseRobbery
end)


RegisterNetEvent('qb-houserobbery:server:enterHouse', function(house)
    local src = source
    if not (doesHouseExist(house)) then return end
    if not checkDistance(src, GlobalState.QBHouseRobbery[house].coords, 4.0) then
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
    if not GlobalState.QBHouseRobbery[house].opened then
        ResetHouseStateTimer(house)
    end
   TriggerClientEvent('qb-houserobbery:client:enterHouse', src, house)
   GlobalState.QBHouseRobbery[house].opened = true
end)

RegisterNetEvent('qb-houserobbery:server:searchFurniture', function(cabin, house)
    local src = source
    if not (doesHouseExist(house)) then return end
    local hCoords, cCoords = GlobalState.QBHouseRobbery[house].coords, GlobalState.QBHouseRobbery[house].furniture[cabin].coords
    local location = vector3(hCoords.x + cCoords.x, hCoords.y + cCoords.y, hCoords.z + cCoords.z - Config.MinZOffset)
    if not checkDistance(src, location, 4.0) then
        return
    end
    if not GlobalState.QBHouseRobbery[house].opened then
        return
    end
    local tier = GlobalState.QBHouseRobbery[house].tier
    local availableItems = Rewards[tier][GlobalState.QBHouseRobbery[house].furniture[cabin].type]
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
    GlobalState.QBHouseRobbery[house].furniture[cabin].searched = true
    GlobalState.QBHouseRobbery[house].furniture[cabin].busy = false
    --GlobalState.QBHouseRobbery
end)

RegisterNetEvent('qb-houserobbery:server:break', function(house)
    local src = source
    if not (doesHouseExist(house)) then return end
    if not checkDistance(src, GlobalState.QBHouseRobbery[house].coords, 4.0) then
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