local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- === НАСТРОЙКИ ДЛЯ ПК ===
local TOGGLE_KEY = Enum.KeyCode.F           -- Вкл / Выкл
local DECREASE_KEY = Enum.KeyCode.LeftBracket  -- Клавиша [ (уменьшить упреждение)
local INCREASE_KEY = Enum.KeyCode.RightBracket -- Клавиша ] (увеличить упреждение)

local ENABLED = false
local LEAD_TIME = 0.025     -- Начальное упреждение (25 мс — оптимально для мгновенного клика на ПК)
local CLICK_COOLDOWN = 0.35 -- Защита от двойного нажатия за один ход
local SEARCH_INTERVAL = 0.4 -- Интервал поиска мини-игры, пока она закрыта

local lastClickTime = 0
local lastSearchTime = 0
local cachedData = nil

-- === КОМПАКТНЫЙ ИНДИКАТОР В УГЛУ ЭКРАНА ===
local controlGui = Instance.new("ScreenGui")
controlGui.Name = "AutoPressPC"
controlGui.ResetOnSpawn = false

local ok = pcall(function()
    controlGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not ok then
    controlGui.Parent = PlayerGui
end

local statusFrame = Instance.new("Frame")
statusFrame.Size = UDim2.new(0, 210, 0, 48)
statusFrame.Position = UDim2.new(0.5, -105, 0.03, 0)
statusFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
statusFrame.BackgroundTransparency = 0.2
statusFrame.Active = true
statusFrame.Draggable = true
statusFrame.Parent = controlGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = statusFrame

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -12, 0, 22)
statusLabel.Position = UDim2.new(0, 6, 0, 4)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextSize = 13
statusLabel.Text = "[F] Auto-Press: ВЫКЛ"
statusLabel.Parent = statusFrame

local leadLabel = Instance.new("TextLabel")
leadLabel.Size = UDim2.new(1, -12, 0, 18)
leadLabel.Position = UDim2.new(0, 6, 0, 26)
leadLabel.BackgroundTransparency = 1
leadLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
leadLabel.Font = Enum.Font.Gotham
leadLabel.TextSize = 11
leadLabel.Text = string.format("Упреждение: %.3fс  ([ / ])", LEAD_TIME)
leadLabel.Parent = statusFrame

local function updateLeadDisplay()
    leadLabel.Text = string.format("Упреждение: %.3fс  ([ / ])", LEAD_TIME)
end

local function toggleScript()
    ENABLED = not ENABLED
    cachedData = nil

    if ENABLED then
        statusLabel.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВКЛ"
        statusLabel.TextColor3 = Color3.fromRGB(80, 235, 120)
    else
        statusLabel.Text = "[" .. TOGGLE_KEY.Name .. "] Auto-Press: ВЫКЛ"
        statusLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
    end

    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = "Auto-Press",
            Text = ENABLED and "ВКЛЮЧЕН" or "ВЫКЛЮЧЕН",
            Duration = 1
        })
    end)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.KeyCode == TOGGLE_KEY then
        toggleScript()
    elseif input.KeyCode == DECREASE_KEY then
        LEAD_TIME = math.clamp(LEAD_TIME - 0.0
