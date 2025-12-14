local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- Rayfield UIライブラリの読み込み
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- 横一列の配置設定
local rowConfig = {
    spacing = 1.2,  -- FireworkSparkler間の間隔（適度な間隔）
    heightOffset = 1,  -- 地面からの高さ
    forwardOffset = 4,  -- プレイヤーの前方向のオフセット
    maxSparklers = 20,  -- 最大表示数（右10本、左10本）
    waveSpeed = 2.5,  -- 上下動の速度
    baseAmplitude = 2,  -- 基本の上下動の振幅
    distanceMultiplier = 0.4,  -- 距離による振幅の増加率
    phaseOffset = 0.3,  -- 隣の花火との位相差（波のように）
    xRotation = -45,  -- X軸回転
    yRotation = 0,  -- Y軸回転（プレイヤーの向きに追加）
    zRotation = 90,  -- Z軸回転
    enabled = true,  -- システムのオンオフ
    smoothness = 0.6,  -- 回転と位置の滑らかさ（0-1、高いほど滑らか）
    horizontalWaveAmount = 0.5,  -- 上下に合わせた左右の動き（内側に寄る量）
    targetPlayer = nil,  -- 対象プレイヤー（nilなら自分）
}

local speed = 2
local uiVisible = true

local function findFireworkSparklers()
    local toys = {}
    
    for _, item in ipairs(workspace:GetDescendants()) do
        if item:IsA("Model") and item.Name == "FireworkSparkler" then
            local alreadyAdded = false
            for _, existingToy in ipairs(toys) do
                if existingToy == item then
                    alreadyAdded = true
                    break
                end
            end
            if not alreadyAdded then
                table.insert(toys, item)
            end
        end
    end
    
    table.sort(toys, function(a, b)
        return a.Name < b.Name
    end)
    
    return toys
end

local Toys = findFireworkSparklers()

local function CP()
    local Part = Instance.new("Part")
    Part.CanCollide = false
    Part.Anchored = true
    Part.Transparency = 1
    Part.Size = Vector3.new(4, 1, 4)
    Part.Parent = workspace
    return Part
end

local function CBM(Part)
    if not Part then return nil, nil end
    
    local existingBG = Part:FindFirstChildOfClass("BodyGyro")
    local existingBP = Part:FindFirstChildOfClass("BodyPosition")
    
    if existingBG and existingBP then 
        return existingBG, existingBP
    end
    
    if existingBG then existingBG:Destroy() end
    if existingBP then existingBP:Destroy() end
    
    local BP = Instance.new("BodyPosition")  
    local BG = Instance.new("BodyGyro")  
    
    BP.P = 25000
    BP.D = 800
    BP.MaxForce = Vector3.new(1, 1, 1) * 1e10  
    BP.Parent = Part  
    
    BG.P = 25000  
    BG.D = 800  
    BG.MaxTorque = Vector3.new(1, 1, 1) * 1e10  
    BG.Parent = Part  
    
    return BG, BP
end

local function getPrimaryPart(model)
    if model.PrimaryPart then
        return model.PrimaryPart
    end
    
    local potentialParts = {"Handle", "Main", "Part", "Base", "Sparkler", "Firework"}
    for _, partName in ipairs(potentialParts) do
        local part = model:FindFirstChild(partName)
        if part and part:IsA("BasePart") then
            return part
        end
    end
    
    for _, child in ipairs(model:GetChildren()) do
        if child:IsA("BasePart") then
            return child
        end
    end
    
    return nil
end

local function createRowPoints(count)
    local points = {}
    
    if count == 0 then return points end
    
    local halfCount = math.floor(count / 2)
    local isOdd = count % 2 == 1
    
    local index = 1
    
    if isOdd then
        points[index] = {
            offsetX = 0,
            part = CP(),
            assignedToy = nil,
            index = index,
            baseOffsetX = 0,
        }
        index = index + 1
    end
    
    for i = 1, halfCount do
        local offset = i * rowConfig.spacing
        
        points[index] = {
            offsetX = offset,
            part = CP(),
            assignedToy = nil,
            index = index,
            baseOffsetX = offset,
        }
        index = index + 1
        
        points[index] = {
            offsetX = -offset,
            part = CP(),
            assignedToy = nil,
            index = index,
            baseOffsetX = -offset,
        }
        index = index + 1
    end
    
    return points
end

local rowPoints = createRowPoints(math.min(#Toys, rowConfig.maxSparklers))

local function disableSystem()
    for _, point in ipairs(rowPoints) do
        if point.assignedToy and point.assignedToy.Pallet then
            if point.assignedToy.BP then
                point.assignedToy.BP:Destroy()
                point.assignedToy.BP = nil
            end
            if point.assignedToy.BG then
                point.assignedToy.BG:Destroy()
                point.assignedToy.BG = nil
            end
            
            for _, child in ipairs(point.assignedToy.Model:GetChildren()) do
                if child:IsA("BasePart") then
                    child.Anchored = true
                    child.Velocity = Vector3.new(0, 0, 0)
                    child.RotVelocity = Vector3.new(0, 0, 0)
                end
            end
        end
    end
end

local function enableSystem()
    for _, point in ipairs(rowPoints) do
        if point.assignedToy and point.assignedToy.Pallet then
            for _, child in ipairs(point.assignedToy.Model:GetChildren()) do
                if child:IsA("BasePart") then
                    child.Anchored = false
                end
            end
            
            local BG, BP = CBM(point.assignedToy.Pallet)
            point.assignedToy.BG = BG
            point.assignedToy.BP = BP
        end
    end
end

local function getTargetCharacter()
    if rowConfig.targetPlayer and rowConfig.targetPlayer.Character then
        return rowConfig.targetPlayer.Character
    elseif LocalPlayer.Character then
        return LocalPlayer.Character
    end
    return nil
end

local function assignToysToPoints()
    local assignedToys = {}
    
    local character = getTargetCharacter()
    if not character or not character:FindFirstChild("HumanoidRootPart") then
        return assignedToys
    end
    
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
    
    if not humanoidRootPart or not torso then
        return assignedToys
    end
    
    local charCFrame = humanoidRootPart.CFrame
    local rightVector = charCFrame.RightVector
    local lookVector = charCFrame.LookVector
    
    local basePosition = torso.Position + 
                         Vector3.new(0, rowConfig.heightOffset, 0) + 
                         (lookVector * rowConfig.forwardOffset)
    
    for i = 1, math.min(#Toys, #rowPoints) do
        local toy = Toys[i]
        if toy and toy:IsA("Model") and toy.Name == "FireworkSparkler" then
            local primaryPart = getPrimaryPart(toy)
            
            if primaryPart then  
                for _, child in ipairs(toy:GetChildren()) do  
                    if child:IsA("BasePart") then  
                        child.CanCollide = false
                        child.CanTouch = false
                        child.Anchored = false
                    end  
                end
                
                local BG, BP = CBM(primaryPart)  
                
                local initialPosition = basePosition + (rightVector * rowPoints[i].offsetX)
                
                local toyTable = {  
                    BG = BG,  
                    BP = BP,  
                    Pallet = primaryPart,
                    Model = toy,
                    RowIndex = i,
                    offsetX = rowPoints[i].offsetX,
                    baseOffsetX = rowPoints[i].baseOffsetX,
                    index = rowPoints[i].index,
                }  
                
                if BP then
                    BP.Position = initialPosition
                end
                
                if BG then
                    local baseCFrame = CFrame.new(initialPosition)
                    local _, playerYRot, _ = charCFrame:ToOrientation()
                    baseCFrame = baseCFrame * CFrame.Angles(0, playerYRot + math.rad(rowConfig.yRotation), 0)
                    baseCFrame = baseCFrame * CFrame.Angles(math.rad(rowConfig.xRotation), 0, 0)
                    baseCFrame = baseCFrame * CFrame.Angles(0, 0, math.rad(rowConfig.zRotation))
                    
                    BG.CFrame = baseCFrame
                end
                
                rowPoints[i].assignedToy = toyTable
                table.insert(assignedToys, toyTable)
            end  
        end
    end
    
    return assignedToys
end

local assignedToys = assignToysToPoints()

workspace.DescendantAdded:Connect(function(descendant)
    if descendant:IsA("Model") and descendant.Name == "FireworkSparkler" then
        task.wait(0.5)
        Toys = findFireworkSparklers()
        rowPoints = createRowPoints(math.min(#Toys, rowConfig.maxSparklers))
        assignedToys = assignToysToPoints()
    end
end)

local Window = Rayfield:CreateWindow({
    Name = "FireworkSparkler コントロール",
    LoadingTitle = "花火システム読み込み中...",
    LoadingSubtitle = "by Script",
    ConfigurationSaving = {
        Enabled = false,
    },
    Discord = {
        Enabled = false,
    },
    KeySystem = false,
})

local MainTab = Window:CreateTab("メイン設定", 4483362458)

local Section0 = MainTab:CreateSection("システム制御")

local EnableToggle = MainTab:CreateToggle({
    Name = "システムを有効化",
    CurrentValue = rowConfig.enabled,
    Flag = "EnableToggle",
    Callback = function(Value)
        rowConfig.enabled = Value
        if Value then
            enableSystem()
            Rayfield:Notify({
                Title = "システム有効化",
                Content = "花火システムがオンになりました",
                Duration = 2,
                Image = 4483362458,
            })
        else
            disableSystem()
            Rayfield:Notify({
                Title = "システム無効化",
                Content = "花火がその場で固定されました",
                Duration = 2,
                Image = 4483362458,
            })
        end
    end,
})

-- プレイヤーリストを取得する関数
local function getPlayerList()
    local playerNames = {"自分"}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            table.insert(playerNames, player.Name)
        end
    end
    return playerNames
end

local PlayerDropdown = MainTab:CreateDropdown({
    Name = "対象プレイヤー",
    Options = getPlayerList(),
    CurrentOption = {"自分"},
    MultipleOptions = false,
    Flag = "PlayerDropdown",
    Callback = function(Option)
        if Option[1] == "自分" then
            rowConfig.targetPlayer = nil
            Rayfield:Notify({
                Title = "対象変更",
                Content = "自分に設定しました",
                Duration = 2,
                Image = 4483362458,
            })
        else
            local targetPlayer = Players:FindFirstChild(Option[1])
            if targetPlayer then
                rowConfig.targetPlayer = targetPlayer
                Rayfield:Notify({
                    Title = "対象変更",
                    Content = Option[1] .. "に設定しました",
                    Duration = 2,
                    Image = 4483362458,
                })
            end
        end
        assignedToys = assignToysToPoints()
    end,
})

local RefreshPlayersButton = MainTab:CreateButton({
    Name = "プレイヤーリストを更新",
    Callback = function()
        PlayerDropdown:Refresh(getPlayerList())
        Rayfield:Notify({
            Title = "更新完了",
            Content = "プレイヤーリストを更新しました",
            Duration = 2,
            Image = 4483362458,
        })
    end,
})

local Section1 = MainTab:CreateSection("配置設定")

local MaxSparklersSlider = MainTab:CreateSlider({
    Name = "最大花火数",
    Range = {2, 40},
    Increment = 2,
    CurrentValue = rowConfig.maxSparklers,
    Flag = "MaxSparklersSlider",
    Callback = function(Value)
        rowConfig.maxSparklers = Value
        rowPoints = createRowPoints(math.min(#Toys, rowConfig.maxSparklers))
        assignedToys = assignToysToPoints()
        Rayfield:Notify({
            Title = "最大花火数変更",
            Content = "新しい最大数: " .. Value,
            Duration = 2,
            Image = 4483362458,
        })
    end,
})

local SpacingSlider = MainTab:CreateSlider({
    Name = "花火の間隔",
    Range = {0.5, 5},
    Increment = 0.1,
    CurrentValue = rowConfig.spacing,
    Flag = "SpacingSlider",
    Callback = function(Value)
        rowConfig.spacing = Value
        rowPoints = createRowPoints(math.min(#Toys, rowConfig.maxSparklers))
        assignedToys = assignToysToPoints()
    end,
})

local HeightSlider = MainTab:CreateSlider({
    Name = "高さオフセット",
    Range = {-5, 10},
    Increment = 0.5,
    CurrentValue = rowConfig.heightOffset,
    Flag = "HeightSlider",
    Callback = function(Value)
        rowConfig.heightOffset = Value
    end,
})

local ForwardSlider = MainTab:CreateSlider({
    Name = "前方オフセット",
    Range = {0, 15},
    Increment = 0.5,
    CurrentValue = rowConfig.forwardOffset,
    Flag = "ForwardSlider",
    Callback = function(Value)
        rowConfig.forwardOffset = Value
    end,
})

local Section2 = MainTab:CreateSection("回転設定")

local XRotationSlider = MainTab:CreateSlider({
    Name = "X軸回転（前後の傾き）",
    Range = {-180, 180},
    Increment = 5,
    CurrentValue = rowConfig.xRotation,
    Flag = "XRotationSlider",
    Callback = function(Value)
        rowConfig.xRotation = Value
    end,
})

local YRotationSlider = MainTab:CreateSlider({
    Name = "Y軸回転（左右の向き）",
    Range = {-180, 180},
    Increment = 5,
    CurrentValue = rowConfig.yRotation,
    Flag = "YRotationSlider",
    Callback = function(Value)
        rowConfig.yRotation = Value
    end,
})

local ZRotationSlider = MainTab:CreateSlider({
    Name = "Z軸回転（ロール）",
    Range = {-180, 180},
    Increment = 5,
    CurrentValue = rowConfig.zRotation,
    Flag = "ZRotationSlider",
    Callback = function(Value)
        rowConfig.zRotation = Value
    end,
})

local ResetRotationButton = MainTab:CreateButton({
    Name = "回転をリセット",
    Callback = function()
        rowConfig.xRotation = -45
        rowConfig.yRotation = 0
        rowConfig.zRotation = 90
        XRotationSlider:Set(-45)
        YRotationSlider:Set(0)
        ZRotationSlider:Set(90)
        Rayfield:Notify({
            Title = "回転リセット",
            Content = "デフォルト値に戻しました",
            Duration = 2,
            Image = 4483362458,
        })
    end,
})

local Section3 = MainTab:CreateSection("波動設定（鳥の翼のような動き）")

local WaveSpeedSlider = MainTab:CreateSlider({
    Name = "波の速度",
    Range = {0, 10},
    Increment = 0.5,
    CurrentValue = rowConfig.waveSpeed,
    Flag = "WaveSpeedSlider",
    Callback = function(Value)
        rowConfig.waveSpeed = Value
    end,
})

local BaseAmplitudeSlider = MainTab:CreateSlider({
    Name = "基本振幅（上下の動き）",
    Range = {0, 10},
    Increment = 0.5,
    CurrentValue = rowConfig.baseAmplitude,
    Flag = "BaseAmplitudeSlider",
    Callback = function(Value)
        rowConfig.baseAmplitude = Value
    end,
})

local DistanceMultiplierSlider = MainTab:CreateSlider({
    Name = "距離による振幅増加",
    Range = {0, 2},
    Increment = 0.05,
    CurrentValue = rowConfig.distanceMultiplier,
    Flag = "DistanceMultiplierSlider",
    Callback = function(Value)
        rowConfig.distanceMultiplier = Value
    end,
})

local PhaseOffsetSlider = MainTab:CreateSlider({
    Name = "波の位相差",
    Range = {0, 2},
    Increment = 0.1,
    CurrentValue = rowConfig.phaseOffset,
    Flag = "PhaseOffsetSlider",
    Callback = function(Value)
        rowConfig.phaseOffset = Value
    end,
})

local HorizontalWaveSlider = MainTab:CreateSlider({
    Name = "内側への寄り具合",
    Range = {0, 2},
    Increment = 0.1,
    CurrentValue = rowConfig.horizontalWaveAmount,
    Flag = "HorizontalWaveSlider",
    Callback = function(Value)
        rowConfig.horizontalWaveAmount = Value
    end,
})

local SmoothnessSlider = MainTab:CreateSlider({
    Name = "動きの滑らかさ",
    Range = {0.1, 1},
    Increment = 0.05,
    CurrentValue = rowConfig.smoothness,
    Flag = "SmoothnessSlider",
    Callback = function(Value)
        rowConfig.smoothness = Value
    end,
})

local Section4 = MainTab:CreateSection("その他")

local RefreshButton = MainTab:CreateButton({
    Name = "花火を再検出",
    Callback = function()
        Toys = findFireworkSparklers()
        rowPoints = createRowPoints(math.min(#Toys, rowConfig.maxSparklers))
        assignedToys = assignToysToPoints()
        Rayfield:Notify({
            Title = "再検出完了",
            Content = "花火数: " .. #Toys,
            Duration = 3,
            Image = 4483362458,
        })
    end,
})

local time = 0

RunService.RenderStepped:Connect(function(dt)
    if not rowConfig.enabled then
        return
    end
    
    local character = getTargetCharacter()
    if not character or not character:FindFirstChild("HumanoidRootPart") then
        return
    end
    
    local torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not torso or not humanoidRootPart then
        return
    end
    
    time += dt * rowConfig.waveSpeed
    
    local charCFrame = humanoidRootPart.CFrame
    local rightVector = charCFrame.RightVector
    local lookVector = charCFrame.LookVector
    
    local basePosition = torso.Position + 
                         Vector3.new(0, rowConfig.heightOffset, 0) + 
                         (lookVector * rowConfig.forwardOffset)
    
    for i, point in ipairs(rowPoints) do
        if point.assignedToy and point.assignedToy.BP and point.assignedToy.BG then
            local toy = point.assignedToy
            
            local distanceFromCenter = math.abs(toy.baseOffsetX)
            local amplitude = rowConfig.baseAmplitude + (distanceFromCenter * rowConfig.distanceMultiplier)
            
            local phase = time + (toy.index * rowConfig.phaseOffset)
            local waveValue = math.sin(phase)
            local waveMovement = waveValue * amplitude
            
            local horizontalOffset = toy.baseOffsetX
            if toy.baseOffsetX ~= 0 then
                local horizontalShrink = waveValue * rowConfig.horizontalWaveAmount
                local sign = toy.baseOffsetX > 0 and 1 or -1
                horizontalOffset = toy.baseOffsetX - (sign * math.abs(toy.baseOffsetX) * horizontalShrink)
            end
            
            local targetPosition = basePosition + (rightVector * horizontalOffset)
            local finalPosition = targetPosition + Vector3.new(0, waveMovement, 0)
            
            if point.part then
                point.part.Position = finalPosition
            end
            
            toy.BP.Position = finalPosition
            
            local baseCFrame = CFrame.new(finalPosition)
            local _, playerYRot, _ = charCFrame:ToOrientation()
            baseCFrame = baseCFrame * CFrame.Angles(0, playerYRot + math.rad(rowConfig.yRotation), 0)
            baseCFrame = baseCFrame * CFrame.Angles(math.rad(rowConfig.xRotation), 0, 0)
            baseCFrame = baseCFrame * CFrame.Angles(0, 0, math.rad(rowConfig.zRotation))
            
            local currentCFrame = toy.BG.CFrame
            local interpolatedCFrame = currentCFrame:Lerp(baseCFrame, rowConfig.smoothness)
            
            toy.BG.CFrame = interpolatedCFrame
        end
    end
end)

Rayfield:Notify({
    Title = "FireworkSparklerシステム起動",
    Content = "検出された花火数: " .. #Toys .. " / 最大20本",
    Duration = 5,
    Image = 4483362458,
})

print("FireworkSparkler横一列システムが起動しました")
print("検出されたFireworkSparkler数: " .. #Toys)
print("配置されている数: " .. #assignedToys)
print("他のプレイヤーにも花火を付けられます")
