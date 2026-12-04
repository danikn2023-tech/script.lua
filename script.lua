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
local LEAD_TIME = 0.06            -- Упреждение в секундах (настраивается кнопками - / +)
local CLICK_COOLDOWN = 0.35       -- Задержка между кликами (защита от двойного нажатия за ход)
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

-- === ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ===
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

-- Проверяем, что сейчас именно наш ход, а не ход противника
local function isMyTurn(btn, textObj, container)
    if not isVisibleOnScreen(btn) then return false end

    -- 1. Текст на самой кнопке должен оставаться "Press!" или "Press"
    if textObj and textObj.Parent then
        local cleanText = string.lower(textObj.Text):gsub("%s+", "")
        if cleanText ~= "press!" and cleanText ~= "press" then
            return false
        end
    end

    -- 2. Кнопка не должна быть затемнена, выключена или перекрашена в серый
    if btn:IsA("GuiObject") then
        if btn.BackgroundTransparency > 0.35 then
            return false
        end
        local c = btn.BackgroundColor3
        local isGrey = math.abs(c.R - c.G) < 0.08 and math.abs(c.G - c.B) < 0.08 and c.R < 0.75
        if isGrey then
            return false
        end
    end
    if btn:IsA("GuiButton") and not btn.Active then
        return false
    end

    -- 3. Проверяем подписи вокруг шкалы на фразы о ходе соперника
    if container and container.Parent then
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("TextLabel") and obj.Visible then
                local txt = string.lower(obj.Text)
                if string.find(txt, "opponent's turn")
                    or string.find(txt, "rival's turn")
                    or string.find(txt, "enemy's turn")
                    or string.find(txt, "their turn")
                    or string.find(txt, "not your turn")
                    or string.find(txt, "wait for") then
                    return false
                end
            end
        end
    end

    return true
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
    return color.G > 0.45 and color.G > (color.R * 1.25) and color.G > (color.B
