-- ===================================================================
-- 1. CONFIGURATION & SERVICES
-- ===================================================================
local config = {
    TARGET_BOX_SIZE = Vector3.new(12, 12, 12),
    HITBOX_TRANSPARENCY = 1.0,               -- 1.0 完全透明消除物理表面 Overdraw 渲染
    HITBOX_COLOR = Color3.fromRGB(255, 255, 255),
    OUTLINE_COLOR = Color3.fromRGB(255, 0, 0), -- 红色矢量线框
}

local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

shared.HitboxEnabled = true
shared.EspEnabled = true
shared.NoRecoilEnabled = true
shared.MenuFrameVisible = true

local originalStates = {}
local wallConnections = {}
local activeEsps = {}
local activeWireframes = {} 
local originalWeaponTunes = {}

-- ===================================================================
-- 2. ABSOLUTE REVERSION & CLEAN ENGINE (强效状态恢复与完全断开机制)
-- ===================================================================
local function revertAllHitboxesToNormal()
    for part, state in pairs(originalStates) do
        pcall(function()
            if part and part.Parent then
                part.Size = state.Size
                part.Transparency = state.Transparency
                part.Color = state.Color
                part.CanCollide = state.CanCollide
            end
        end)
    end
    originalStates = {}
end

local function clearAllVisuals()
    for model, box in pairs(activeEsps) do pcall(function() box:Destroy() end) end
    activeEsps = {}
    for part, wire in pairs(activeWireframes) do pcall(function() wire:Destroy() end) end
    activeWireframes = {}
end

local function restoreWeaponsToNormal()
    for tuneTable, savedData in pairs(originalWeaponTunes) do
        pcall(function()
            for key, val in pairs(savedData) do tuneTable[key] = val end
        end)
    end
    originalWeaponTunes = {}
end

local function cleanAndRestoreEverything()
    if shared.BrmMainLoop then shared.BrmMainLoop:Disconnect() shared.BrmMainLoop = nil end
    for _, conn in ipairs(wallConnections) do if conn then pcall(function() conn:Disconnect() end) end end
    wallConnections = {}

    revertAllHitboxesToNormal()
    clearAllVisuals()
    restoreWeaponsToNormal()

    local existingGui = CoreGui:FindFirstChild("BRM5_Ultimate_Hub")
    if existingGui then existingGui:Destroy() end
    
    print("[BRM5 Hub] 核心已断开。所有视觉与物理体积完全同步还原。")
end

if shared.KillOriginalRun then pcall(function() shared.KillOriginalRun() end) end
shared.KillOriginalRun = cleanAndRestoreEverything

-- ===================================================================
-- 3. THE AUTHORITATIVE NPC-ONLY FILTER (精准NPC过滤)
-- ===================================================================
local function isLegitimateNPC(child)
    if not child or not child:IsA("Model") then return false end
    if Players:GetPlayerFromCharacter(child) or Players:GetPlayerFromCharacter(child.Parent) then return false end
    
    if child.Name == "NPCS" then
        return true
    elseif child.Name == "Male" then
        local hasBillboard = child:FindFirstChildOfClass("BillboardGui") ~= nil
        if not hasBillboard then
            child.Name = "NPCS"
            return true
        end
    end
    return false
end

-- ===================================================================
-- 4. OFFICIAL WEAPON MODIFIER ENGINE (枪械修改)
-- ===================================================================
local function patchWeaponsCore()
    local weaponsFolder = ReplicatedStorage:FindFirstChild("Shared")
        and ReplicatedStorage.Shared:FindFirstChild("Configs")
        and ReplicatedStorage.Shared.Configs:FindFirstChild("Weapon")
        and ReplicatedStorage.Shared.Configs.Weapon:FindFirstChild("Weapons_Player")
    
    if not weaponsFolder then return end

    for _, platform in pairs(weaponsFolder:GetChildren()) do
        if platform.Name:match("^Platform_") then
            for _, weapon in pairs(platform:GetChildren()) do
                for _, child in pairs(weapon:GetChildren()) do
                    if child:IsA("ModuleScript") and child.Name:match("^Receiver%.") then
                        local success, receiver = pcall(require, child)
                        if success and receiver and receiver.Config and receiver.Config.Tune then
                            local tune = receiver.Config.Tune
                            
                            if shared.NoRecoilEnabled then
                                if not originalWeaponTunes[tune] then
                                    originalWeaponTunes[tune] = {
                                        Recoil_X = tune.Recoil_X, Recoil_Z = tune.Recoil_Z,
                                        RecoilForce_Tap = tune.RecoilForce_Tap, RecoilForce_Impulse = tune.RecoilForce_Impulse,
                                        Recoil_Range = tune.Recoil_Range, Recoil_Camera = tune.Recoil_Camera,
                                        RecoilAccelDamp_Crouch = tune.RecoilAccelDamp_Crouch, RecoilAccelDamp_Prone = tune.RecoilAccelDamp_Prone,
                                        Firemodes = tune.Firemodes,
                                    }
                                end
                                
                                tune.Recoil_X = 0 
                                tune.Recoil_Z = 0 
                                tune.RecoilForce_Tap = 0
                                tune.RecoilForce_Impulse = 0 
                                tune.Recoil_Range = Vector2.zero
                                tune.Recoil_Camera = 0 
                                tune.RecoilAccelDamp_Crouch = Vector3.new(1, 1, 1)
                                tune.RecoilAccelDamp_Prone = Vector3.new(1, 1, 1)
                                tune.Firemodes = {3, 2, 1, 0}
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ===================================================================
-- 5. THE FORCING TICK ENGINE (已深度修复还原链)
-- ===================================================================
shared.BrmMainLoop = RunService.Heartbeat:Connect(function()
    -- 1. 无后坐力动态切换
    if shared.NoRecoilEnabled then patchWeaponsCore() elseif not shared.NoRecoilEnabled and next(originalWeaponTunes) ~= nil then restoreWeaponsToNormal() end
    
    -- 2. 【核心修复】功能关闭时，不仅还原物理，同时强制将所有红色线框完全清除
    if not shared.HitboxEnabled then
        if next(originalStates) ~= nil then
            revertAllHitboxesToNormal()
        end
        if next(activeWireframes) ~= nil then
            for p, w in pairs(activeWireframes) do pcall(function() w:Destroy() end) end
            activeWireframes = {}
        end
    end
    
    -- 3. ESP 关闭清理
    if not shared.EspEnabled and next(activeEsps) ~= nil then for m, b in pairs(activeEsps) do pcall(function() b:Destroy() end) end activeEsps = {} end

    -- 4. 扫描容器执行开启状态下的应用
    if shared.HitboxEnabled or shared.EspEnabled then
        for _, container in ipairs(Workspace:GetChildren()) do
            if container:IsA("Model") and container.Name == "Model" then
                for _, child in ipairs(container:GetChildren()) do
                    if isLegitimateNPC(child) then
                        local root = child:FindFirstChild("Hitbox") or child:FindFirstChild("Root") or child:FindFirstChild("HumanoidRootPart") or child:FindFirstChild("UpperTorso")
                        
                        if root and root:IsA("BasePart") then
                            -- 应用 Hitbox 放大
                            if shared.HitboxEnabled then
                                if not originalStates[root] then
                                    originalStates[root] = {
                                        Size = root.Size, Transparency = root.Transparency, Color = root.Color, CanCollide = root.CanCollide
                                    }
                                end
                                root.Size = config.TARGET_BOX_SIZE
                                root.Transparency = config.HITBOX_TRANSPARENCY
                                root.Color = config.HITBOX_COLOR
                                if not root.CanCollide then root.CanCollide = true end

                                -- 生成红色矢量线框
                                if not activeWireframes[root] then
                                    local wire = Instance.new("SelectionBox")
                                    wire.Name = "BrmOptimizedWire"
                                    wire.Adornee = root
                                    wire.Color3 = config.OUTLINE_COLOR
                                    wire.LineThickness = 0.04
                                    wire.SurfaceTransparency = 1.0
                                    wire.Parent = CoreGui
                                    activeWireframes[root] = wire
                                end
                            end

                            -- 应用 Chams ESP
                            if shared.EspEnabled and not activeEsps[child] then
                                local box = Instance.new("Highlight")
                                box.Name = "BrmCovertEsp"
                                box.Adornee = child
                                box.FillColor = config.OUTLINE_COLOR
                                box.FillTransparency = 0.6
                                box.OutlineColor = Color3.fromRGB(255, 255, 255)
                                box.OutlineTransparency = 0.2
                                box.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                                box.Parent = CoreGui
                                activeEsps[child] = box
                            end
                        end
                    end
                    end
                    end
                    end
                    end
                    -- 动态清理失活、已被击杀 NPC 的线框与 ESP
                    for root, wire in pairs(activeWireframes) do
                    if not root or not root.Parent or not shared.HitboxEnabled then
                    pcall(function() wire:Destroy() end)
                    activeWireframes[root] = nil
                    end
                    end
                    for model, box in pairs(activeEsps) do
                    if not model or not model.Parent or not model:FindFirstChild("Head") or not shared.EspEnabled then
                    pcall(function() box:Destroy() end)
                    activeEsps[model] = nil
                    end
                    end
                    end)
                    -- ===================================================================
                    -- 6. FULL GUI SYSTEM INTERFACE (四合一全新控制台)
                    -- ===================================================================
                    local ScreenGui = Instance.new("ScreenGui")
                    ScreenGui.Name = "BRM5_Ultimate_Hub"
                    ScreenGui.ResetOnSpawn = false
                    ScreenGui.Parent = CoreGui
                    local MainFrame = Instance.new("Frame")
                    MainFrame.Name = "MainFrame"
                    MainFrame.Size = UDim2.new(0, 220, 0, 190)
                    MainFrame.Position = UDim2.new(0.05, 0, 0.3, 0)
                    MainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
                    MainFrame.BorderSizePixel = 0
                    MainFrame.Active = true
                    MainFrame.Draggable = true
                    MainFrame.Parent = ScreenGui
                    local UICorner = Instance.new("UICorner")
                    UICorner.CornerRadius = UDim.new(0, 6)
                    UICorner.Parent = MainFrame
                    local Title = Instance.new("TextLabel")
                    Title.Size = UDim2.new(1, 0, 0, 30)
                    Title.BackgroundTransparency = 1
                    Title.Text = "  BRM5 COVERT HUD v15"
                    Title.TextColor3 = Color3.fromRGB(240, 240, 240)
                    Title.TextSize = 13
                    Title.Font = Enum.Font.SourceSansBold
                    Title.TextXAlignment = Enum.TextXAlignment.Left
                    Title.Parent = MainFrame
                    local ToggleButton = Instance.new("TextButton")
                    ToggleButton.Name = "MenuToggleButton"
                    ToggleButton.Size = UDim2.new(0, 80, 0, 28)
                    ToggleButton.Position = UDim2.new(0.05, 0, 0.23, 0)
                    ToggleButton.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
                    ToggleButton.TextColor3 = Color3.fromRGB(200, 200, 200)
                    ToggleButton.TextSize = 12
                    ToggleButton.Font = Enum.Font.SourceSansBold
                    ToggleButton.Text = "HIDE MENU"
                    ToggleButton.Parent = ScreenGui
                    local ToggleCorner = Instance.new("UICorner")
                    ToggleCorner.CornerRadius = UDim.new(0, 4)
                    ToggleCorner.Parent = ToggleButton
                    ToggleButton.MouseButton1Click:Connect(function()
                    shared.MenuFrameVisible = not shared.MenuFrameVisible
                    MainFrame.Visible = shared.MenuFrameVisible
                    ToggleButton.Text = shared.MenuFrameVisible and "HIDE MENU" or "SHOW MENU"
                    end)
                    local function buildButton(text, yPos, isExit, callback)
                    local btn = Instance.new("TextButton")
                    btn.Size = UDim2.new(0.9, 0, 0, 30)
                    btn.Position = UDim2.new(0.05, 0, 0, yPos)
                    btn.BorderSizePixel = 0
                    btn.Font = Enum.Font.SourceSans
                    btn.TextSize = 13
                    btn.Parent = MainFrame
                    local corner = Instance.new("UICorner")
                    corner.CornerRadius = UDim.new(0, 4)
                    corner.Parent = btn
                    local state = true
                    local function draw()
                    if isExit then
                    btn.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
                    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
                    btn.Text = text
                    else
                    btn.BackgroundColor3 = state and Color3.fromRGB(0, 120, 200) or Color3.fromRGB(45, 45, 45)
                    btn.TextColor3 = state and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(160, 160, 160)
                    btn.Text = text .. (state and ": ON" or ": OFF")
                    end
                    end
                    btn.MouseButton1Click:Connect(function()
                    if isExit then
                    callback()
                    else
                    state = not state
                    draw()
                    callback(state)
                    end
                    end)
                    draw()
                    end
                    buildButton("LOW-GPU HITBOX WIRE", 35, false, function(v) shared.HitboxEnabled = v end)
                    buildButton("NPC CHAMS ESP", 70, false, function(v) shared.EspEnabled = v end)
                    buildButton("TRUE NO RECOIL", 105, false, function(v) shared.NoRecoilEnabled = v end)
                    local TipLabel = Instance.new("TextLabel")
                    TipLabel.Size = UDim2.new(0.9, 0, 0, 20)
                    TipLabel.Position = UDim2.new(0.05, 0, 0, 140)
                    TipLabel.BackgroundTransparency = 1
                    TipLabel.Text = "*Toggle Recoil? Re-equip weapon to apply"
                    TipLabel.TextColor3 = Color3.fromRGB(180, 180, 130)
                    TipLabel.TextSize = 11
                    TipLabel.Font = Enum.Font.SourceSansItalic
                    TipLabel.Parent = MainFrame
                    buildButton("SAFE CLEAN (EXIT)", 165, true, function() cleanAndRestoreEverything() end)
