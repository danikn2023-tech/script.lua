local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- === НАСТРОЙКИ ===
local TOGGLE_KEY = Enum.KeyCode.F -- Клавиша бинда
local ENABLED = false             -- При запуске выключен
local CLICK_COOLDOWN = 0.2        -- Задержка между кликами (сек)
local SEARCH_INTERVAL = 0.4       -- Как часто искать мини-игру, если она закрыта (сек)

local lastClickTime = 0
local lastSearchTime = 0
local cachedData = nil

-- Мини-кнопка управления на экране
local controlGui = Instance.new("ScreenGui")
controlGui.Name = "AutoPressControl"
controlGui.ResetOnSpawn = false

local ok = pcall(function()
    controlGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not ok then
    controlGui.Parent = PlayerGui
end

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 150, 0, 36)
toggleBtn.Position = UDim2.new(0.5, -75, 0.05, 0)
toggleBtn.BackgroundColor3 = Color3.fromRGB(180, 45, 45)
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
toggleBtn.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВЫКЛ"
toggleBtn.Active = true
toggleBtn.Draggable = true
toggleBtn.Parent = controlGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = toggleBtn

local function toggleScript()
    ENABLED = not ENABLED
    cachedData = nil

    if ENABLED then
        toggleBtn.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВКЛ"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(45, 170, 75)
    else
        toggleBtn.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВЫКЛ"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(180, 45, 45)
    end

    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Auto-Press",
            Text = ENABLED and "Скрипт ВКЛЮЧЕН" or "Скрипт ВЫКЛЮЧЕН",
            Duration = 1.5
        })
    end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == TOGGLE_KEY then
        toggleScript()
    end
end)

toggleBtn.MouseButton1Click:Connect(toggleScript)

-- Проверка, виден ли элемент на экране (учитывая скрытых родителей)
local function isVisibleOnScreen(obj)
    if not obj or not obj.Parent then return false end
    local current = obj
    while current and current ~= PlayerGui do
        if current:IsA("GuiObject") and not current.Visible then
            return false
        elseif current:IsA("LayerCollector") and not current.Enabled then
            return false
        end
        current = current.Parent
    end
    return current == PlayerGui
end

local function clickPressButton(btn)
    local inset = GuiService:GetGuiInset()
    local x = btn.AbsolutePosition.X + (btn.AbsoluteSize.X / 2)
    local y = btn.AbsolutePosition.Y + (btn.AbsoluteSize.Y / 2) + inset.Y

    VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
end

local function isGreenColor(color)
    return color.G > 0.45 and color.G > (color.R * 1.25) and color.G > (color.B * 1.25)
end

-- Поиск элементов (вызывается редко, только пока мини-игра не найдена)
local function findMinigameData()
    local pressBtn = nil

    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if (obj:IsA("TextButton") or obj:IsA("TextLabel")) and not obj:IsDescendantOf(controlGui) then
            local cleanText = string.lower(obj.Text):gsub("%s+", "")
            if (cleanText == "press!" or cleanText == "press") and isVisibleOnScreen(obj) then
                pressBtn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton") or obj
                break
            end
        end
    end

    if not pressBtn then return nil end

    local container = pressBtn.Parent
    if container and container.Parent and container.Parent:IsA("GuiObject") then
        container = container.Parent
    end

    local greenZone = nil
    local candidates = {}

    for _, obj in ipairs(container:GetDescendants()) do
        if obj:IsA("GuiObject") and obj ~= pressBtn and not obj:IsDescendantOf(pressBtn) and obj.Visible then
            if obj:IsA("Frame") and isGreenColor(obj.BackgroundColor3) and obj.AbsoluteSize.X > 15 and obj.AbsoluteSize.Y > 5 then
                greenZone = obj
            elseif obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 25 and obj.AbsoluteSize.Y >= 10 then
                table.insert(candidates, obj)
            end
        end
    end

    if not greenZone or #candidates == 0 then return nil end

    local greenCenterY = greenZone.AbsolutePosition.Y + (greenZone.AbsoluteSize.Y / 2)
    local filteredCandidates = {}

    for _, cand in ipairs(candidates) do
        local candCenterY = cand.AbsolutePosition.Y + (cand.AbsoluteSize.Y / 2)
        if math.abs(candCenterY - greenCenterY) < 30 then
            filteredCandidates[cand] = cand.AbsolutePosition.X
        end
    end

    return {
        btn = pressBtn,
        green = greenZone,
        candidates = filteredCandidates,
        cursor = nil
    }
end

-- Легкий цикл без перебора интерфейса
RunService.Heartbeat:Connect(function()
    if not ENABLED then return end

    -- Если элементы еще не найдены, ищем с задержкой, чтобы не грузить FPS
    if not cachedData then
        if tick() - lastSearchTime < SEARCH_INTERVAL then return end
        lastSearchTime = tick()
        cachedData = findMinigameData()
        return
    end

    -- Проверяем, не закрылась ли мини-игра
    if not isVisibleOnScreen(cachedData.btn) or not isVisibleOnScreen(cachedData.green) then
        cachedData = nil
        return
    end

    -- Определяем, какой из кандидатов двигается (бегунок)
    if not cachedData.cursor then
        for cand, prevX in pairs(cachedData.candidates) do
            if cand and cand.Parent then
                local currX = cand.AbsolutePosition.X
                if math.abs(currX - prevX) > 0.1 then
                    cachedData.cursor = cand
                    break
                end
                cachedData.candidates[cand] = currX
            end
        end
        return
    end

    -- Быстрая проверка попадания в зеленую зону
    if tick() - lastClickTime < CLICK_COOLDOWN then return end

    local cursor = cachedData.cursor
    local green = cachedData.green

    local cursorCenter = cursor.AbsolutePosition.X + (cursor.AbsoluteSize.X / 2)
    local greenLeft = green.AbsolutePosition.X
    local greenRight = green.AbsolutePosition.X + green.AbsoluteSize.X

    if cursorCenter >= greenLeft and cursorCenter <= greenRight then
        lastClickTime = tick()
        task.spawn(clickPressButton, cachedData.btn)
    end
end)
