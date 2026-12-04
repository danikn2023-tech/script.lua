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
local LEAD_TIME = 0.06            -- Упреждение в секундах (0.06 = 60 мс)
local CLICK_COOLDOWN = 0.25       -- Защита от двойного клика за один проход
local SEARCH_INTERVAL = 0.4       -- Интервал поиска мини-игры, пока она закрыта

local lastClickTime = 0
local lastSearchTime = 0
local cachedData = nil

-- === ИНТЕРФЕЙС УПРАВЛЕНИЯ ===
local controlGui = Instance.new("ScreenGui")
controlGui.Name = "AutoPressControl"
controlGui.ResetOnSpawn = false

local ok = pcall(function()
    controlGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not ok then
    controlGui.Parent = PlayerGui
end

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 185, 0, 66)
mainFrame.Position = UDim2.new(0.5, -92, 0.05, 0)
mainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
mainFrame.BackgroundTransparency = 0.15
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = controlGui

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 8)
frameCorner.Parent = mainFrame

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(1, -10, 0, 30)
toggleBtn.Position = UDim2.new(0, 5, 0, 5)
toggleBtn.BackgroundColor3 = Color3.fromRGB(180, 45, 45)
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 13
toggleBtn.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВЫКЛ"
toggleBtn.Parent = mainFrame

local btnCorner = Instance.new("UICorner")
btnCorner.CornerRadius = UDim.new(0, 6)
btnCorner.Parent = toggleBtn

local leadLabel = Instance.new("TextLabel")
leadLabel.Size = UDim2.new(0, 115, 0, 22)
leadLabel.Position = UDim2.new(0, 8, 0, 39)
leadLabel.BackgroundTransparency = 1
leadLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
leadLabel.Font = Enum.Font.Gotham
leadLabel.TextSize = 12
leadLabel.TextXAlignment = Enum.TextXAlignment.Left
leadLabel.Text = string.format("Упреждение: %.2fс", LEAD_TIME)
leadLabel.Parent = mainFrame

local minusBtn = Instance.new("TextButton")
minusBtn.Size = UDim2.new(0, 24, 0, 22)
minusBtn.Position = UDim2.new(1, -56, 0, 39)
minusBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minusBtn.Font = Enum.Font.GothamBold
minusBtn.TextSize = 14
minusBtn.Text = "-"
minusBtn.Parent = mainFrame

local minusCorner = Instance.new("UICorner")
minusCorner.CornerRadius = UDim.new(0, 5)
minusCorner.Parent = minusBtn

local plusBtn = Instance.new("TextButton")
plusBtn.Size = UDim2.new(0, 24, 0, 22)
plusBtn.Position = UDim2.new(1, -29, 0, 39)
plusBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
plusBtn.Font = Enum.Font.GothamBold
plusBtn.TextSize = 14
plusBtn.Text = "+"
plusBtn.Parent = mainFrame

local plusCorner = Instance.new("UICorner")
plusCorner.CornerRadius = UDim.new(0, 5)
plusCorner.Parent = plusBtn

-- Настройка упреждения кнопками на экране
minusBtn.MouseButton1Click:Connect(function()
    LEAD_TIME = math.clamp(LEAD_TIME - 0.01, 0, 0.30)
    leadLabel.Text = string.format("Упреждение: %.2fс", LEAD_TIME)
end)

plusBtn.MouseButton1Click:Connect(function()
    LEAD_TIME = math.clamp(LEAD_TIME + 0.01, 0, 0.30)
    leadLabel.Text = string.format("Упреждение: %.2fс", LEAD_TIME)
end)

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
            Duration = 1.2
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

-- === ЛОГИКА МИНИ-ИГРЫ ===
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
    RunService.Heartbeat:Wait()
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
end

local function isGreenColor(color)
    return color.G > 0.45 and color.G > (color.R * 1.25) and color.G > (color.B * 1.25)
end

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
        cursor = nil,
        prevX = nil
    }
end

RunService.Heartbeat:Connect(function(dt)
    if not ENABLED then return end

    if not cachedData then
        if tick() - lastSearchTime < SEARCH_INTERVAL then return end
        lastSearchTime = tick()
        cachedData = findMinigameData()
        return
    end

    if not isVisibleOnScreen(cachedData.btn) or not isVisibleOnScreen(cachedData.green) then
        cachedData = nil
        return
    end

    if not cachedData.cursor then
        for cand, prevX in pairs(cachedData.candidates) do
            if cand and cand.Parent then
                local currX = cand.AbsolutePosition.X
                if math.abs(currX - prevX) > 0.1 then
                    cachedData.cursor = cand
                    cachedData.prevX = currX
                    return
                end
                cachedData.candidates[cand] = currX
            end
        end
        return
    end

    local cursor = cachedData.cursor
    local green = cachedData.green

    local currX = cursor.AbsolutePosition.X
    local velocity = (currX - cachedData.prevX) / math.max(dt, 0.001)
    cachedData.prevX = currX

    -- Игнорируем, если бегунок стоит на месте
    if math.abs(velocity) < 15 then return end
    if tick() - lastClickTime < CLICK_COOLDOWN then return end

    local cursorCenter = currX + (cursor.AbsoluteSize.X / 2)
    local predictedCenter = cursorCenter + (velocity * LEAD_TIME)

    local greenLeft = green.AbsolutePosition.X
    local greenWidth = green.AbsoluteSize.X
    local greenCenter = greenLeft + (greenWidth / 2)
        
