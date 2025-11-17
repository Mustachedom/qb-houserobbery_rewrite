local QBCore = exports['qb-core']:GetCoreObject()
local inside = false
local houseObj = {}
local currentCops = 0
-- Functions
local show = false

local function showRequiredItems()
    if show then return end
    local requiredItems = {
        [1] = { name = QBCore.Shared.Items['lockpick']['name'], image = QBCore.Shared.Items['lockpick']['image'] },
        [2] = { name = QBCore.Shared.Items['screwdriverset']['name'], image = QBCore.Shared.Items['screwdriverset']['image'] },
    }
    local has = #requiredItems
    for i = 1, #requiredItems do
        if QBCore.Functions.HasItem(requiredItems[i].name) then
            has = has - 1
        end
    end
    if has == 0 then return end
    show = true
    TriggerEvent('qb-inventory:client:requiredItems', requiredItems, true)
    CreateThread(function()
        Wait(3000)
        TriggerEvent('qb-inventory:client:requiredItems', requiredItems, false)
        show = false
    end)
end


local function loadAnimDict(dict)
    if HasAnimDictLoaded(dict) then
        return
    end
    RequestAnimDict(dict)
    while (not HasAnimDictLoaded(dict)) do Wait(5) end
end

local function openHouseAnim()
    loadAnimDict('anim@heists@keycard@')
    TaskPlayAnim(PlayerPedId(), 'anim@heists@keycard@', 'exit', 5.0, 1.0, -1, 16, 0, 0, 0, 0)
    Wait(GetAnimDuration("anim@heists@keycard@","exit") * 1000)
    ClearPedTasks(PlayerPedId())
end

local function leaveRobberyHouse(house)
    local ped = PlayerPedId()
    TriggerServerEvent('InteractSound_SV:PlayOnSource', 'houses_door_open', 0.25)
    openHouseAnim()
    Wait(250)
    DoScreenFadeOut(250)
    Wait(500)
    exports['qb-interior']:DespawnInterior(houseObj, function()
        TriggerEvent('qb-weathersync:client:EnableSync')
        Wait(250)
        DoScreenFadeIn(250)
        SetEntityCoords(ped, GlobalState.QBHouseRobbery[house]['coords']['x'], GlobalState.QBHouseRobbery[house]['coords']['y'], GlobalState.QBHouseRobbery[house]['coords']['z'] + 0.5, false, false, false, false)
        SetEntityHeading(ped, GlobalState.QBHouseRobbery[house]['coords']['w'])
        inside = false
    end)
    exports['qb-interact']:removeInteractZones('houseRobberyExit_' .. house)
    for cabin, _ in pairs(GlobalState.QBHouseRobbery[house].furniture) do
        exports['qb-interact']:removeInteractZones('houseRobberyCabin_' .. house .. '_' .. cabin)
    end
end

local function searchCabin(house, cabin)
    local ped = PlayerPedId()
    TriggerServerEvent('qb-houserobbery:server:busyFurn', house, cabin)
    if math.random(1, 100) <= 85 and not QBCore.Functions.IsWearingGloves() then
        local pos = GetEntityCoords(PlayerPedId())
        TriggerServerEvent('evidence:server:CreateFingerDrop', pos)
    end
    loadAnimDict('creatures@rottweiler@tricks@')
    TaskPlayAnim(PlayerPedId(), 'creatures@rottweiler@tricks@', 'petting_franklin', 8.0, 8.0, -1, 17, 0, false, false, false)
    FreezeEntityPosition(ped, true)
    local success = exports['qb-minigames']:Skillbar()
    if success then
        ClearPedTasks(PlayerPedId())
        TriggerServerEvent('qb-houserobbery:server:searchFurniture', cabin, house)
        FreezeEntityPosition(ped, false)
    else
        ClearPedTasks(PlayerPedId())
        TriggerServerEvent('qb-houserobbery:server:busyFurn', house, cabin)
        QBCore.Functions.Notify(Lang:t('error.process_cancelled'), 'error', 3500)
        FreezeEntityPosition(ped, false)
    end
end

local function addExitAndCabin(house)
    if not GlobalState.QBHouseRobbery[house].opened then return end
    for cabin, v in pairs(GlobalState.QBHouseRobbery[house].furniture) do
        local coords = vector3(GlobalState.QBHouseRobbery[house].coords.x + v.coords.x, GlobalState.QBHouseRobbery[house].coords.y + v.coords.y, GlobalState.QBHouseRobbery[house].coords.z - Config.MinZOffset + v.coords.z)
        exports['qb-interact']:addInteractZone({
            name = 'houseRobberyCabin_' .. house .. '_' .. cabin,
            coords = coords,
            length = 1.2,
            width = 1.2,
            options = {
                {
                    label = v.text,
                    icon = 'fa-solid fa-box-open',
                    action = function()
                        searchCabin(house, cabin)
                    end,
                    canInteract = function()
                        return inside and not GlobalState.QBHouseRobbery[house].furniture[cabin].searched and not GlobalState.QBHouseRobbery[house].furniture[cabin].isBusy
                    end,
                }
            },
            debugPoly = true,
        })
    end
end

local function enterRobberyHouse(house)
    TriggerServerEvent('InteractSound_SV:PlayOnSource', 'houses_door_open', 0.25)
    openHouseAnim()
    Wait(250)
    local coords = { x = GlobalState.QBHouseRobbery[house].coords.x, y = GlobalState.QBHouseRobbery[house].coords.y, z = GlobalState.QBHouseRobbery[house].coords.z - Config.MinZOffset }
    local data = exports['qb-interior']:CreateHouseRobbery(coords)
    if not data then return end
    houseObj = data[1]
    POIOffsets = data[2]
    local coords = vector3(GlobalState.QBHouseRobbery[house].coords.x + POIOffsets.exit.x, GlobalState.QBHouseRobbery[house].coords.y + POIOffsets.exit.y, GlobalState.QBHouseRobbery[house].coords.z - Config.MinZOffset + POIOffsets.exit.z)
    exports['qb-interact']:addInteractZone({
        name = 'houseRobberyExit_' .. house,
        coords = coords,
        length = 1.5,
        width = 1.5,
        options = {
            {
                label = Lang:t('target.leave_house'),
                icon = Lang:t('target.leave_house_icon'),
                action = function()
                    leaveRobberyHouse(house)
                end,
                canInteract = function()
                    return inside
                end,
            }
        },
        debugPoly = true,
    })
    addExitAndCabin(house)
    inside = true
    Wait(500)
    TriggerEvent('qb-weathersync:client:DisableSync')
end

local function alertCops()
    if math.random(1, 100) < Config.ChanceToAlertPolice then
        TriggerServerEvent('police:server:policeAlert', Lang:t('info.palert'))
    end
end

-- Events
RegisterNetEvent('police:SetCopCount', function(amount)
    CurrentCops = amount
end)

RegisterNetEvent('qb-houserobbery:client:enterHouse', function(house)
    enterRobberyHouse(house)
end)


local function hasItems()
    local requiredItems = {}
    if QBCore.Functions.HasItem('advancedlockpick') then
        return true
    else
        requiredItems = { 'lockpick', 'screwdriverset' }
    end
    local need, hasItems = #requiredItems, 0
    for i = 1, #requiredItems do
        if QBCore.Functions.HasItem(requiredItems[i]) then
            hasItems = hasItems + 1
        end
    end
    return need == hasItems
end

CreateThread(function()
    repeat Wait(10) print('ad') until GlobalState.QBHouseRobbery ~= nil
    for k, v in pairs(GlobalState.QBHouseRobbery) do
        local options = {
            {
                label = Lang:t('target.rob_house'),
                icon = Lang:t('target.rob_house_icon'),
                action = function()
                    if currentCops < Config.PoliceOnDutyRequired then
                        QBCore.Functions.Notify(Lang:t('error.not_enough_police'), 'error', 3500)
                        return false
                    end
                    if Config.LimitTime then
                        if GetClockHours() < Config.MinimumTime or GetClockHours() > Config.MaximumTime then
                            QBCore.Functions.Notify(Lang:t('error.not_allowed_time'), 'error', 3500)
                            return false
                        end
                    end
                    TriggerServerEvent('qb-houserobbery:server:Busy', k)
                    local difficulty
                    if QBCore.Functions.HasItem('advancedlockpick') then
                        difficulty = 'easy'
                    else
                        difficulty = 'hard'
                    end
                    local pass = exports['qb-minigames']:Skillbar(difficulty)
                    if not pass then
                        TriggerServerEvent('qb-houserobbery:server:break', k)
                        return
                    end
                    alertCops()
                    TriggerServerEvent('qb-houserobbery:server:enterHouse', k)
                end,
                canInteract = function()
                    if GlobalState.QBHouseRobbery[k].opened then
                        return false
                    end
                    if not hasItems() then
                        showRequiredItems()
                        return false
                    end
                    return true
                end,
            },
            {
                label = Lang:t('target.enter_house'),
                icon = Lang:t('target.enter_house_icon'),
                action = function() enterRobberyHouse(k) end,
                canInteract = function()
                    return GlobalState.QBHouseRobbery[k].opened
                end,
            }
        }
        if Config.UseTarget then
            exports['qb-target']:AddBoxZone('houseRobbery_' .. k, vector3(v.coords.x, v.coords.y, v.coords.z), 1.5, 1.5, {
                name = 'houseRobbery_' .. k,
                heading = 0,
                debugPoly = false,
            }, {
                options = options,
                distance = 2.5,
            })
        else
            exports['qb-interact']:addInteractZone({
                name = 'houseRobbery_' .. k,
                coords = vector3(v.coords.x, v.coords.y, v.coords.z),
                length = 1.5,
                width = 1.5,
                options = options,
                debugPoly = false,
            })
        end
    end
end)