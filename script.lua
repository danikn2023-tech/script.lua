local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Настройки
local ENABLED = true
local CLICK_COOLDOWN = 0.2 -- Задержка между нажатиями (в секундах)
local lastClickTime = 0
local lastPositions = {}

-- Функция клика по центру кнопки Press!
local function clickPressButton(btn)
    local inset = GuiService:GetGuiInset()
    local x = btn.AbsolutePosition.X + (btn.AbsoluteSize.X / 2)
    local y = btn.AbsolutePosition.Y + (btn.AbsoluteSize.Y / 2) + inset.Y

    VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
end

-- Проверка, является ли элемент зеленым
local function isGreenColor(color)
    return color.G > 0.45 and color.G > (color.R * 1.25) and color.G > (color.B * 1.25)
end

-- Поиск элементов мини-игры в интерфейсе
local function findMinigameElements()
    local pressBtn = nil

    -- 1. Ищем кнопку с текстом "Press!"
    for _, obj in ipairs(PlayerGui:GetDescendants()) do
        if obj:IsA("TextButton") or obj:IsA("TextLabel") then
            if obj.Visible and string.find(string.lower(obj.Text), "press") then
                pressBtn = obj:IsA("GuiButton") and obj or obj:FindFirstAncestorWhichIsA("GuiButton") or obj
                break
            end
        end
    end

    if not pressBtn then return nil end

    -- Поднимаемся к общему контейнеру мини-игры
    local container = pressBtn.Parent
    if container and container.Parent and container.Parent:IsA("GuiObject") then
        container = container.Parent
    end

    local greenZone = nil
    local candidates = {}

    -- 2. Ищем зеленую зону и кандидатов на роль бегунка
    for _, obj in ipairs(container:GetDescendants()) do
        if obj:IsA("GuiObject") and obj.Visible and obj ~= pressBtn and not obj:IsDescendantOf(pressBtn) then
            if obj:IsA("Frame") and isGreenColor(obj.BackgroundColor3) and obj.AbsoluteSize.X > 15 and obj.AbsoluteSize.Y > 5 then
                greenZone = obj
            elseif obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.X <= 25 and obj.AbsoluteSize.Y >= 10 then
                table.insert(candidates, obj)
            end
        end
    end

    if not greenZone then return nil end

    -- 3. Определяем движущийся бегунок рядом с зеленой зоной по вертикали
    local greenCenterY = greenZone.AbsolutePosition.Y + (greenZone.AbsoluteSize.Y / 2)
    local movingCursor = nil

    for _, cand in ipairs(candidates) do
        local candCenterY = cand.AbsolutePosition.Y + (cand.AbsoluteSize.Y / 2)
        if math.abs(candCenterY - greenCenterY) < 30 then
            local prevX = lastPositions[cand]
            local currX = cand.AbsolutePosition.X
            lastPositions[cand] = currX

            if prevX and math.abs(currX - prevX) > 0.1 then
                movingCursor = cand
                break
            end
        end
    end

    return pressBtn, greenZone, movingCursor
end

-- Основной цикл проверки каждый кадр
RunService.RenderStepped:Connect(function()
    if not ENABLED then return end
    if tick() - lastClickTime < CLICK_COOLDOWN then return end

    local pressBtn, greenZone, cursor = findMinigameElements()
    if pressBtn and greenZone and cursor then
        local cursorCenter = cursor.AbsolutePosition.X + (cursor.AbsoluteSize.X / 2)
        local greenLeft = greenZone.AbsolutePosition.X
        local greenRight = greenZone.AbsolutePosition.X + greenZone.AbsoluteSize.X

        -- Если центр полоски внутри зеленой зоны — жмем Press!
        if cursorCenter >= greenLeft and cursorCenter <= greenRight then
            lastClickTime = tick()
            task.spawn(clickPressButton, pressBtn)
        end
    end
end)

print("Auto-Press скрипт запущен!")
