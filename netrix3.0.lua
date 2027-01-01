-- NETRIX HUB 3.0
-- Fluxo PVP | ESP sincronizado por bounding box real, linha de cima, jogadores novos automaticos e bolinha no FOV

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local IMAGE_ID = "rbxassetid://93648099558577"
local DISCORD_URL = "https://discord.gg/yQyvXYM2CK"

local Settings = {
    Aimbot = false,
    AimPart = "Head",
    IgnoreDead = true,
    IgnoreTeam = false,
    FOVSize = 100,
    ShowFOV = false,

    ESP_Master = false,
    ESP_Boxes = false,
    ESP_Lines = false,
    ESP_Names = false,
    ESP_Player = false,

    Spinbot = false
}

-- ==========================================
-- DETECCAO DE MORTE / CAIDO (DOWNED)
-- ==========================================
local DeadCache = {}
local HookedPlayers = {}

local function ClearDeadCache(player)
    DeadCache[player] = nil
end

local function HookCharacter(player, char)
    ClearDeadCache(player)

    local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 6)
    if not hum then return end

    hum.Died:Connect(function()
        DeadCache[player] = true
    end)

    hum.HealthChanged:Connect(function(hp)
        if hp <= 0.1 then
            DeadCache[player] = true
        elseif DeadCache[player] and hp > 1 then
            DeadCache[player] = nil
        end
    end)

    hum.StateChanged:Connect(function(_, newState)
        if newState == Enum.HumanoidStateType.Dead
            or newState == Enum.HumanoidStateType.Ragdoll
            or newState == Enum.HumanoidStateType.FallingDown
            or newState == Enum.HumanoidStateType.Physics then
            DeadCache[player] = true
        end
    end)
end

local function HookPlayer(player)
    if not player or player == LocalPlayer or HookedPlayers[player] then return end
    HookedPlayers[player] = true

    if player.Character then
        task.spawn(HookCharacter, player, player.Character)
    end
    player.CharacterAdded:Connect(function(char)
        task.spawn(HookCharacter, player, char)
    end)
    player.CharacterRemoving:Connect(function()
        DeadCache[player] = true
    end)
end

for _, p in ipairs(Players:GetPlayers()) do
    HookPlayer(p)
end
Players.PlayerAdded:Connect(function(p)
    HookPlayer(p)
end)

local function IsAliveStrict(player)
    if not player or player == LocalPlayer then return false end
    if DeadCache[player] then return false end

    local char = player.Character
    if not char or not char.Parent or not char:IsDescendantOf(Workspace) then return false end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local head = char:FindFirstChild("Head")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not head or not root then return false end

    if hum.Health <= 0.1 or hum.MaxHealth <= 0 then return false end

    if player:GetAttribute("Dead") == true
        or player:GetAttribute("Downed") == true
        or player:GetAttribute("Knocked") == true
        or char:GetAttribute("Dead") == true
        or char:GetAttribute("Downed") == true
        or char:GetAttribute("Knocked") == true then
        return false
    end

    local deadVal = char:FindFirstChild("Dead") or char:FindFirstChild("IsDead") or char:FindFirstChild("Downed")
    if deadVal and deadVal:IsA("BoolValue") and deadVal.Value == true then
        return false
    end

    local state = hum:GetState()
    if state == Enum.HumanoidStateType.Dead
        or state == Enum.HumanoidStateType.Physics
        or state == Enum.HumanoidStateType.Ragdoll
        or state == Enum.HumanoidStateType.FallingDown
        or state == Enum.HumanoidStateType.PlatformStanding then
        return false
    end

    if (hum.PlatformStand or hum.Sit) and root.CFrame.UpVector.Y < 0.45 then
        return false
    end

    if root.CFrame.UpVector.Y < 0.45 then
        return false
    end

    if (head.Position.Y - root.Position.Y) < -0.5 then
        return false
    end

    if not head:FindFirstAncestorOfClass("Model") then
        return false
    end

    return true
end

local function IsBasicValid(player)
    if not player or player == LocalPlayer then return false end
    local char = player.Character
    if not char or not char.Parent then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local head = char:FindFirstChild("Head")
    return hum and head and hum.Health > 0
end

local function IsTeammate(player)
    if not player or player == LocalPlayer then return false end
    if LocalPlayer.Team and player.Team then
        return LocalPlayer.Team == player.Team
    end
    local myAttr, theirAttr = LocalPlayer:GetAttribute("Team"), player:GetAttribute("Team")
    if myAttr ~= nil and theirAttr ~= nil then
        return myAttr == theirAttr
    end
    if not LocalPlayer.Neutral and not player.Neutral then
        return LocalPlayer.TeamColor == player.TeamColor
    end
    return false
end

local function GetAimPart(char)
    if Settings.AimPart == "Torso" then
        return char:FindFirstChild("UpperTorso")
            or char:FindFirstChild("Torso")
            or char:FindFirstChild("HumanoidRootPart")
    end
    return char:FindFirstChild("Head")
end

local function GetClosestTarget()
    local bestPlayer, bestPart = nil, nil
    local bestDist = Settings.FOVSize
    local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)

    for _, player in ipairs(Players:GetPlayers()) do
        HookPlayer(player)
        local ok = Settings.IgnoreDead and IsAliveStrict(player) or IsBasicValid(player)
        if ok and Settings.IgnoreTeam and IsTeammate(player) then
            ok = false
        end

        if ok then
            local char = player.Character
            local part = char and GetAimPart(char)
            if part then
                local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen and screenPos.Z > 0 then
                    local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                    if dist <= bestDist then
                        bestDist = dist
                        bestPlayer = player
                        bestPart = part
                    end
                end
            end
        end
    end

    return bestPlayer, bestPart
end

-- ==========================================
-- ESP (DRAWING)
-- ==========================================
local Accent = Color3.fromRGB(0, 212, 255)
local ESPObjects = {}

local function EnsureESP(player)
    local obj = ESPObjects[player]
    if obj then return obj end

    local box = Drawing.new("Square")
    box.Color = Accent
    box.Thickness = 1.3
    box.Filled = false
    box.Visible = false

    local line = Drawing.new("Line")
    line.Color = Accent
    line.Thickness = 1.1
    line.Visible = false

    local name = Drawing.new("Text")
    name.Color = Color3.fromRGB(235, 240, 248)
    name.Size = 13
    name.Center = true
    name.Outline = true
    name.Visible = false

    obj = { Box = box, Line = line, Name = name }
    ESPObjects[player] = obj
    return obj
end

local function HideESP(obj)
    if not obj then return end
    obj.Box.Visible = false
    obj.Line.Visible = false
    obj.Name.Visible = false
end

local function CleanupPlayer(player)
    local obj = ESPObjects[player]
    if obj then
        pcall(function() obj.Box:Remove() end)
        pcall(function() obj.Line:Remove() end)
        pcall(function() obj.Name:Remove() end)
        ESPObjects[player] = nil
    end
    HookedPlayers[player] = nil
    ClearDeadCache(player)
    if player.Character then
        local hl = player.Character:FindFirstChild("NetrixChams")
        if hl then hl:Destroy() end
    end
end

Players.PlayerRemoving:Connect(CleanupPlayer)

-- Calcula caixa 2D real projetando os 8 cantos do corpo do personagem
local function GetCharacterScreenBox(char, inset)
    local root = char:FindFirstChild("HumanoidRootPart")
    local head = char:FindFirstChild("Head")
    if not root or not head then return nil end

    local origin = root.CFrame
    local halfX, halfY, halfZ = 1.15, 2.95, 0.95

    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.RigType == Enum.HumanoidRigType.R6 then
        halfX, halfY, halfZ = 1.05, 2.75, 0.85
    end

    local corners = {
        Vector3.new(-halfX, -halfY, -halfZ),
        Vector3.new(-halfX, -halfY,  halfZ),
        Vector3.new(-halfX,  halfY, -halfZ),
        Vector3.new(-halfX,  halfY,  halfZ),
        Vector3.new( halfX, -halfY, -halfZ),
        Vector3.new( halfX, -halfY,  halfZ),
        Vector3.new( halfX,  halfY, -halfZ),
        Vector3.new( halfX,  halfY,  halfZ)
    }

    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local anyVisible = false

    for _, offset in ipairs(corners) do
        local worldPos = origin:PointToWorldSpace(offset)
        local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
        if screenPos.Z > 0 then
            local sx = screenPos.X + inset.X
            local sy = screenPos.Y + inset.Y
            if sx < minX then minX = sx end
            if sx > maxX then maxX = sx end
            if sy < minY then minY = sy end
            if sy > maxY then maxY = sy end
            if onScreen then anyVisible = true end
        end
    end

    -- Garante que a cabeca fique dentro do topo da caixa
    local headScreen, headOnScreen = Camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.65, 0))
    if headScreen.Z > 0 then
        local hy = headScreen.Y + inset.Y
        if hy < minY then minY = hy end
        if headOnScreen then anyVisible = true end
    end

    if not anyVisible or maxX <= minX or maxY <= minY then
        return nil
    end

    local width = math.clamp(maxX - minX, 10, 900)
    local height = math.clamp(maxY - minY, 16, 1200)
    local centerX = (minX + maxX) * 0.5

    return minX, minY, width, height, centerX, maxY
end

-- ==========================================
-- INTERFACE NATIVA
-- ==========================================
local function CreateGui(name)
    local gui = Instance.new("ScreenGui")
    gui.Name = name
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    if syn and syn.protect_gui then
        syn.protect_gui(gui)
        gui.Parent = game:GetService("CoreGui")
    elseif gethui then
        gui.Parent = gethui()
    else
        gui.Parent = game:GetService("CoreGui")
    end
    return gui
end

local Gui = CreateGui("NetrixHub30")

-- FOV centralizado via ScreenGui
local FOVFrame = Instance.new("Frame")
FOVFrame.Name = "NetrixFOV"
FOVFrame.Parent = Gui
FOVFrame.AnchorPoint = Vector2.new(0.5, 0.5)
FOVFrame.Position = UDim2.fromScale(0.5, 0.5)
FOVFrame.Size = UDim2.fromOffset(Settings.FOVSize * 2, Settings.FOVSize * 2)
FOVFrame.BackgroundTransparency = 1
FOVFrame.BorderSizePixel = 0
FOVFrame.Visible = false
FOVFrame.ZIndex = 1

Instance.new("UICorner", FOVFrame).CornerRadius = UDim.new(1, 0)
local FOVStroke = Instance.new("UIStroke", FOVFrame)
FOVStroke.Color = Accent
FOVStroke.Thickness = 1.4
FOVStroke.Transparency = 0.2

local Colors = {
    Window = Color3.fromRGB(16, 17, 21),
    Sidebar = Color3.fromRGB(12, 13, 17),
    Surface = Color3.fromRGB(22, 24, 30),
    Border = Color3.fromRGB(40, 44, 56),
    Text = Color3.fromRGB(232, 236, 244),
    Muted = Color3.fromRGB(132, 140, 156),
    Accent = Accent,
    Off = Color3.fromRGB(48, 52, 64)
}

local function MakeDraggable(frame, handle)
    handle = handle or frame
    local dragging = false
    local dragInput, startPos, startFramePos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            startPos = input.Position
            startFramePos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - startPos
            frame.Position = UDim2.new(
                startFramePos.X.Scale,
                startFramePos.X.Offset + delta.X,
                startFramePos.Y.Scale,
                startFramePos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Botao flutuante limpo
local FloatBtn = Instance.new("ImageButton")
FloatBtn.Name = "NetrixFloat"
FloatBtn.Parent = Gui
FloatBtn.AnchorPoint = Vector2.new(0.5, 0.5)
FloatBtn.Size = UDim2.fromOffset(50, 50)
FloatBtn.Position = UDim2.new(0.055, 0, 0.22, 0)
FloatBtn.Image = IMAGE_ID
FloatBtn.BackgroundTransparency = 1
FloatBtn.BorderSizePixel = 0
FloatBtn.AutoButtonColor = false
FloatBtn.ScaleType = Enum.ScaleType.Crop
FloatBtn.ZIndex = 30
Instance.new("UICorner", FloatBtn).CornerRadius = UDim.new(0, 12)
MakeDraggable(FloatBtn)

-- Janela principal compacta (sem imagem de fundo fora da area de funcoes)
local Main = Instance.new("Frame")
Main.Name = "MainWindow"
Main.Parent = Gui
Main.AnchorPoint = Vector2.new(0.5, 0.5)
Main.Position = UDim2.fromScale(0.5, 0.5)
Main.Size = UDim2.fromOffset(470, 310)
Main.BackgroundColor3 = Colors.Window
Main.BackgroundTransparency = 0.04
Main.BorderSizePixel = 0
Main.ClipsDescendants = true
Main.ZIndex = 5
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 8)

local MainStroke = Instance.new("UIStroke", Main)
MainStroke.Color = Colors.Border
MainStroke.Thickness = 1

-- Barra superior
local TopBar = Instance.new("Frame")
TopBar.Parent = Main
TopBar.Size = UDim2.new(1, 0, 0, 36)
TopBar.BackgroundColor3 = Colors.Sidebar
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 6

local TopLine = Instance.new("Frame")
TopLine.Parent = TopBar
TopLine.Position = UDim2.new(0, 0, 1, -1)
TopLine.Size = UDim2.new(1, 0, 0, 1)
TopLine.BackgroundColor3 = Colors.Border
TopLine.BorderSizePixel = 0
TopLine.ZIndex = 7

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Parent = TopBar
TitleLbl.Position = UDim2.fromOffset(12, 0)
TitleLbl.Size = UDim2.new(0, 100, 1, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "NETRIX HUB"
TitleLbl.TextColor3 = Colors.Text
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 13
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.ZIndex = 7

local VerLbl = Instance.new("TextLabel")
VerLbl.Parent = TopBar
VerLbl.Position = UDim2.fromOffset(96, 0)
VerLbl.Size = UDim2.new(0, 120, 1, 0)
VerLbl.BackgroundTransparency = 1
VerLbl.Text = "v3.0  |  Fluxo PVP"
VerLbl.TextColor3 = Colors.Muted
VerLbl.Font = Enum.Font.Gotham
VerLbl.TextSize = 11
VerLbl.TextXAlignment = Enum.TextXAlignment.Left
VerLbl.ZIndex = 7

local MinBtn = Instance.new("TextButton")
MinBtn.Parent = TopBar
MinBtn.Size = UDim2.fromOffset(28, 24)
MinBtn.Position = UDim2.new(1, -36, 0.5, -12)
MinBtn.BackgroundColor3 = Colors.Surface
MinBtn.Text = "-"
MinBtn.TextColor3 = Colors.Muted
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 14
MinBtn.BorderSizePixel = 0
MinBtn.ZIndex = 8
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 5)

MakeDraggable(Main, TopBar)

-- Sidebar limpa (sem imagem)
local Sidebar = Instance.new("Frame")
Sidebar.Parent = Main
Sidebar.Position = UDim2.fromOffset(0, 36)
Sidebar.Size = UDim2.new(0, 118, 1, -36)
Sidebar.BackgroundColor3 = Colors.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 6

local SideLayout = Instance.new("UIListLayout", Sidebar)
SideLayout.Padding = UDim.new(0, 4)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder

local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 10)
SidePad.PaddingLeft = UDim.new(0, 8)
SidePad.PaddingRight = UDim.new(0, 8)

local SideLine = Instance.new("Frame")
SideLine.Parent = Main
SideLine.Position = UDim2.fromOffset(118, 36)
SideLine.Size = UDim2.new(0, 1, 1, -36)
SideLine.BackgroundColor3 = Colors.Border
SideLine.BorderSizePixel = 0
SideLine.ZIndex = 7

-- Area das funcoes (com a imagem do Netrix apenas neste quadradinho)
local Container = Instance.new("Frame")
Container.Name = "FunctionsArea"
Container.Parent = Main
Container.Position = UDim2.fromOffset(126, 44)
Container.Size = UDim2.new(1, -134, 1, -52)
Container.BackgroundColor3 = Color3.fromRGB(14, 15, 19)
Container.BackgroundTransparency = 0.25
Container.BorderSizePixel = 0
Container.ClipsDescendants = true
Container.ZIndex = 6
Instance.new("UICorner", Container).CornerRadius = UDim.new(0, 7)

local ContainerBg = Instance.new("ImageLabel")
ContainerBg.Name = "NetrixPanelBg"
ContainerBg.Parent = Container
ContainerBg.Size = UDim2.fromScale(1, 1)
ContainerBg.BackgroundTransparency = 1
ContainerBg.Image = IMAGE_ID
ContainerBg.ImageTransparency = 0.84
ContainerBg.ScaleType = Enum.ScaleType.Crop
ContainerBg.ZIndex = 6
Instance.new("UICorner", ContainerBg).CornerRadius = UDim.new(0, 7)

local ContainerStroke = Instance.new("UIStroke", Container)
ContainerStroke.Color = Colors.Border
ContainerStroke.Thickness = 1

-- Notificacao discreta
local Toast = Instance.new("Frame")
Toast.Parent = Gui
Toast.Size = UDim2.fromOffset(220, 32)
Toast.Position = UDim2.new(1, -236, 1, 50)
Toast.BackgroundColor3 = Colors.Sidebar
Toast.BorderSizePixel = 0
Toast.ZIndex = 40
Instance.new("UICorner", Toast).CornerRadius = UDim.new(0, 6)
local ToastStroke = Instance.new("UIStroke", Toast)
ToastStroke.Color = Colors.Border
ToastStroke.Thickness = 1

local ToastText = Instance.new("TextLabel")
ToastText.Parent = Toast
ToastText.Size = UDim2.fromScale(1, 1)
ToastText.BackgroundTransparency = 1
ToastText.TextColor3 = Colors.Text
ToastText.Font = Enum.Font.GothamMedium
ToastText.TextSize = 11
ToastText.ZIndex = 41

local function Notify(msg)
    ToastText.Text = msg
    TweenService:Create(Toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
        Position = UDim2.new(1, -236, 1, -46)
    }):Play()
    task.delay(2.4, function()
        TweenService:Create(Toast, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
            Position = UDim2.new(1, -236, 1, 50)
        }):Play()
    end)
end

-- Abrir / fechar
local isOpen = true
local function SetOpen(state)
    isOpen = state
    Main.Visible = isOpen
end

FloatBtn.MouseButton1Click:Connect(function() SetOpen(not isOpen) end)
MinBtn.MouseButton1Click:Connect(function() SetOpen(false) end)

UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.LeftControl then
        SetOpen(not isOpen)
    end
end)

-- ==========================================
-- COMPONENTES DA UI
-- ==========================================
local TabButtons = {}
local TabPages = {}

local function CreateTab(title, order)
    local btn = Instance.new("TextButton")
    btn.Name = title .. "Tab"
    btn.Parent = Sidebar
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = Colors.Surface
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel = 0
    btn.Text = "   " .. title
    btn.TextColor3 = Colors.Muted
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 12
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.LayoutOrder = order
    btn.ZIndex = 8
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local indicator = Instance.new("Frame")
    indicator.Name = "Indicator"
    indicator.Parent = btn
    indicator.Size = UDim2.new(0, 2, 0, 14)
    indicator.Position = UDim2.new(0, 2, 0.5, -7)
    indicator.BackgroundColor3 = Colors.Accent
    indicator.BorderSizePixel = 0
    indicator.Visible = false
    indicator.ZIndex = 9
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

    local page = Instance.new("ScrollingFrame")
    page.Parent = Container
    page.Position = UDim2.fromOffset(8, 8)
    page.Size = UDim2.new(1, -16, 1, -16)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 2
    page.ScrollBarImageColor3 = Colors.Border
    page.CanvasSize = UDim2.fromOffset(0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = false
    page.ZIndex = 7

    local layout = Instance.new("UIListLayout", page)
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder

    btn.MouseButton1Click:Connect(function()
        for k, p in pairs(TabPages) do
            p.Visible = (k == title)
        end
        for k, b in pairs(TabButtons) do
            local active = (k == title)
            b.BackgroundTransparency = active and 0 or 1
            b.TextColor3 = active and Colors.Text or Colors.Muted
            b.Indicator.Visible = active
        end
    end)

    TabButtons[title] = btn
    TabPages[title] = page
    return page
end

local function AddSection(page, name)
    local lbl = Instance.new("TextLabel")
    lbl.Parent = page
    lbl.Size = UDim2.new(1, -4, 0, 18)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(name)
    lbl.TextColor3 = Colors.Muted
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 8
end

local function AddToggle(page, label, default, callback)
    local row = Instance.new("Frame")
    row.Parent = page
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = Colors.Surface
    row.BackgroundTransparency = 0.25
    row.BorderSizePixel = 0
    row.ZIndex = 8
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Parent = row
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.Size = UDim2.new(1, -56, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 9

    local state = default or false
    local track = Instance.new("TextButton")
    track.Parent = row
    track.Size = UDim2.fromOffset(34, 18)
    track.Position = UDim2.new(1, -44, 0.5, -9)
    track.BackgroundColor3 = state and Colors.Accent or Colors.Off
    track.Text = ""
    track.BorderSizePixel = 0
    track.ZIndex = 9
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Parent = track
    knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = state and UDim2.fromOffset(19, 3) or UDim2.fromOffset(3, 3)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.ZIndex = 10
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    track.MouseButton1Click:Connect(function()
        state = not state
        TweenService:Create(track, TweenInfo.new(0.12), {
            BackgroundColor3 = state and Colors.Accent or Colors.Off
        }):Play()
        TweenService:Create(knob, TweenInfo.new(0.12), {
            Position = state and UDim2.fromOffset(19, 3) or UDim2.fromOffset(3, 3)
        }):Play()
        if callback then callback(state) end
    end)
end

local function AddSelector(page, label, options, defaultIndex, callback)
    local idx = defaultIndex or 1
    local row = Instance.new("Frame")
    row.Parent = page
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = Colors.Surface
    row.BackgroundTransparency = 0.25
    row.BorderSizePixel = 0
    row.ZIndex = 8
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Parent = row
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.Size = UDim2.new(1, -110, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 9

    local btn = Instance.new("TextButton")
    btn.Parent = row
    btn.Size = UDim2.fromOffset(88, 22)
    btn.Position = UDim2.new(1, -96, 0.5, -11)
    btn.BackgroundColor3 = Colors.Off
    btn.BorderSizePixel = 0
    btn.Text = options[idx]
    btn.TextColor3 = Colors.Text
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 11
    btn.ZIndex = 9
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

    btn.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        btn.Text = options[idx]
        if callback then callback(options[idx]) end
    end)
end

local function AddSlider(page, label, minV, maxV, defaultV, callback)
    local value = defaultV or minV
    local relInit = math.clamp((value - minV) / (maxV - minV), 0, 1)

    local row = Instance.new("Frame")
    row.Parent = page
    row.Size = UDim2.new(1, -4, 0, 48)
    row.BackgroundColor3 = Colors.Surface
    row.BackgroundTransparency = 0.25
    row.BorderSizePixel = 0
    row.ZIndex = 8
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Parent = row
    lbl.Position = UDim2.fromOffset(10, 5)
    lbl.Size = UDim2.new(1, -60, 0, 16)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Colors.Text
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 9

    local valLbl = Instance.new("TextLabel")
    valLbl.Parent = row
    valLbl.Position = UDim2.new(1, -48, 0, 5)
    valLbl.Size = UDim2.fromOffset(38, 16)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(value)
    valLbl.TextColor3 = Colors.Accent
    valLbl.Font = Enum.Font.GothamBold
    valLbl.TextSize = 11
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.ZIndex = 9

    local bar = Instance.new("Frame")
    bar.Parent = row
    bar.Position = UDim2.fromOffset(10, 31)
    bar.Size = UDim2.new(1, -20, 0, 6)
    bar.BackgroundColor3 = Colors.Off
    bar.BorderSizePixel = 0
    bar.ZIndex = 9
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame")
    fill.Parent = bar
    fill.Size = UDim2.fromScale(relInit, 1)
    fill.BackgroundColor3 = Colors.Accent
    fill.BorderSizePixel = 0
    fill.ZIndex = 10
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame")
    knob.Parent = bar
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(relInit, 0, 0.5, 0)
    knob.Size = UDim2.fromOffset(14, 14)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    knob.BorderSizePixel = 0
    knob.ZIndex = 11
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local knobStroke = Instance.new("UIStroke", knob)
    knobStroke.Color = Colors.Accent
    knobStroke.Thickness = 2

    local hit = Instance.new("TextButton")
    hit.Parent = bar
    hit.Position = UDim2.fromOffset(-6, -10)
    hit.Size = UDim2.new(1, 12, 0, 26)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.ZIndex = 12

    local dragging = false
    local function update(input)
        local rel = math.clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        value = math.floor(minV + (maxV - minV) * rel + 0.5)
        fill.Size = UDim2.fromScale(rel, 1)
        knob.Position = UDim2.new(rel, 0, 0.5, 0)
        valLbl.Text = tostring(value)
        if callback then callback(value) end
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            update(input)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            update(input)
        end
    end)
end

local function AddButton(page, label, callback)
    local btn = Instance.new("TextButton")
    btn.Parent = page
    btn.Size = UDim2.new(1, -4, 0, 32)
    btn.BackgroundColor3 = Colors.Surface
    btn.BackgroundTransparency = 0.2
    btn.BorderSizePixel = 0
    btn.Text = label
    btn.TextColor3 = Colors.Text
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 12
    btn.ZIndex = 8
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = Colors.Border
    stroke.Thickness = 1

    btn.MouseButton1Click:Connect(function()
        if callback then callback() end
    end)
end

-- ==========================================
-- ABAS (SEM EMOJIS)
-- ==========================================
local CombatPage = CreateTab("Combate", 1)
local VisualsPage = CreateTab("Visuals", 2)
local MovementPage = CreateTab("Movimento", 3)
local DiscordPage = CreateTab("Discord", 4)

AddSection(CombatPage, "Mira")
AddToggle(CombatPage, "Aimbot", false, function(v) Settings.Aimbot = v end)
AddSelector(CombatPage, "Mirar em", { "Cabeca", "Tronco" }, 1, function(v)
    Settings.AimPart = (v == "Tronco") and "Torso" or "Head"
end)
AddToggle(CombatPage, "Ignorar Mortos", true, function(v) Settings.IgnoreDead = v end)
AddToggle(CombatPage, "Ignorar Parceiro", false, function(v) Settings.IgnoreTeam = v end)

AddSection(CombatPage, "FOV")
AddToggle(CombatPage, "Mostrar FOV", false, function(v) Settings.ShowFOV = v end)
AddSlider(CombatPage, "Tamanho do FOV", 30, 500, 100, function(v) Settings.FOVSize = v end)

AddSection(VisualsPage, "ESP")
AddToggle(VisualsPage, "Ativar ESP", false, function(v) Settings.ESP_Master = v end)
AddToggle(VisualsPage, "Chams", false, function(v) Settings.ESP_Player = v end)
AddToggle(VisualsPage, "Caixas", false, function(v) Settings.ESP_Boxes = v end)
AddToggle(VisualsPage, "Linhas", false, function(v) Settings.ESP_Lines = v end)
AddToggle(VisualsPage, "Nomes", false, function(v) Settings.ESP_Names = v end)

AddSection(MovementPage, "Extras")
AddToggle(MovementPage, "Spinbot", false, function(v) Settings.Spinbot = v end)

AddSection(DiscordPage, "Comunidade")
AddButton(DiscordPage, "Copiar Link do Discord", function()
    if setclipboard then
        setclipboard(DISCORD_URL)
    end
    Notify("Link do Discord copiado")
end)

TabButtons["Combate"].BackgroundTransparency = 0
TabButtons["Combate"].TextColor3 = Colors.Text
TabButtons["Combate"].Indicator.Visible = true
TabPages["Combate"].Visible = true

-- ==========================================
-- LOOP PRINCIPAL (ESP SINCRONIZADO)
-- ==========================================
RunService.RenderStepped:Connect(function()
    local viewport = Camera.ViewportSize
    local inset = GuiService:GetGuiInset()

    FOVFrame.Size = UDim2.fromOffset(Settings.FOVSize * 2, Settings.FOVSize * 2)
    FOVFrame.Visible = Settings.ShowFOV

    if Settings.Aimbot then
        local target, part = GetClosestTarget()
        if target and part then
            if not Settings.IgnoreDead or IsAliveStrict(target) then
                Camera.CFrame = CFrame.new(Camera.CFrame.Position, part.Position)
            end
        end
    end

    if Settings.Spinbot and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(150), 0)
        end
    end

    local currentPlayers = Players:GetPlayers()
    local activeSet = {}

    for _, player in ipairs(currentPlayers) do
        if player ~= LocalPlayer then
            activeSet[player] = true
            HookPlayer(player)

            local obj = EnsureESP(player)
            local char = player.Character
            local show = Settings.ESP_Master and IsAliveStrict(player) and not (Settings.IgnoreTeam and IsTeammate(player))

            if show and char then
                local boxX, boxY, width, height, centerX = GetCharacterScreenBox(char, inset)
                if boxX then
                    obj.Box.Size = Vector2.new(width, height)
                    obj.Box.Position = Vector2.new(boxX, boxY)
                    obj.Box.Visible = Settings.ESP_Boxes

                    obj.Line.From = Vector2.new(viewport.X * 0.5, 0)
                    obj.Line.To = Vector2.new(centerX, boxY)
                    obj.Line.Visible = Settings.ESP_Lines

                    obj.Name.Text = player.Name
                    obj.Name.Position = Vector2.new(centerX, boxY - 16)
                    obj.Name.Visible = Settings.ESP_Names

                    if Settings.ESP_Player then
                        local hl = char:FindFirstChild("NetrixChams")
                        if not hl then
                            hl = Instance.new("Highlight")
                            hl.Name = "NetrixChams"
                            hl.FillColor = Accent
                            hl.OutlineColor = Accent
                            hl.FillTransparency = 0.55
                            hl.OutlineTransparency = 0
                            hl.Adornee = char
                            hl.Parent = char
                        end
                        hl.Enabled = true
                    elseif char:FindFirstChild("NetrixChams") then
                        char.NetrixChams.Enabled = false
                    end
                else
                    HideESP(obj)
                    if char:FindFirstChild("NetrixChams") then char.NetrixChams.Enabled = false end
                end
            else
                HideESP(obj)
                if char and char:FindFirstChild("NetrixChams") then
                    char.NetrixChams.Enabled = false
                end
            end
        end
    end

    for player in pairs(ESPObjects) do
        if not activeSet[player] then
            CleanupPlayer(player)
        end
    end
end)
