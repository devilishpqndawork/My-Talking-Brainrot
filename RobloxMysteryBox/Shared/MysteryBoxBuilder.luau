--[[
    MysteryBoxBuilder.luau
    Utility module for creating Mystery Box models programmatically
    Place in: ReplicatedStorage/MysteryBox/

    This module provides functions to:
    - Create default mystery box models
    - Customize box appearance
    - Add decorative elements

    Usage:
        local MysteryBoxBuilder = require(ReplicatedStorage.MysteryBox.MysteryBoxBuilder)
        local myBox = MysteryBoxBuilder.CreateBox(Vector3.new(0, 5, 0))
]]

local TweenService = game:GetService("TweenService")

local MysteryBoxBuilder = {}

-- ============================================================================
-- DEFAULT CONFIGURATION
-- ============================================================================
MysteryBoxBuilder.Defaults = {
    -- Box dimensions
    Size = Vector3.new(4, 4, 4),

    -- Box colors
    PrimaryColor = Color3.fromRGB(138, 43, 226),    -- Purple
    SecondaryColor = Color3.fromRGB(255, 215, 0),   -- Gold
    TrimColor = Color3.fromRGB(255, 200, 50),       -- Light gold

    -- Materials
    BoxMaterial = Enum.Material.SmoothPlastic,
    TrimMaterial = Enum.Material.Neon,

    -- Decorations
    AddQuestionMark = true,
    AddGlow = true,
    AddParticles = true,
}

-- ============================================================================
-- BOX CREATION FUNCTIONS
-- ============================================================================

--[[
    Creates a basic mystery box part

    @param position - Where to place the box
    @param config - Optional configuration overrides
    @return Part - The created box part
]]
function MysteryBoxBuilder.CreateBasicBox(position: Vector3, config: {[string]: any}?): Part
    config = config or {}

    local size = config.Size or MysteryBoxBuilder.Defaults.Size
    local color = config.PrimaryColor or MysteryBoxBuilder.Defaults.PrimaryColor
    local material = config.BoxMaterial or MysteryBoxBuilder.Defaults.BoxMaterial

    local box = Instance.new("Part")
    box.Name = "MysteryBox"
    box.Size = size
    box.Position = position
    box.Anchored = true
    box.CanCollide = true
    box.Color = color
    box.Material = material

    return box
end

--[[
    Creates a full mystery box model with decorations

    @param position - Where to place the box
    @param config - Optional configuration overrides
    @return Model - The complete mystery box model
]]
function MysteryBoxBuilder.CreateBox(position: Vector3, config: {[string]: any}?): Model
    config = config or {}

    -- Merge config with defaults
    for key, value in pairs(MysteryBoxBuilder.Defaults) do
        if config[key] == nil then
            config[key] = value
        end
    end

    -- Create the model container
    local model = Instance.new("Model")
    model.Name = "MysteryBox"

    -- Create main box body
    local mainBox = Instance.new("Part")
    mainBox.Name = "BoxBody"
    mainBox.Size = config.Size
    mainBox.Position = position
    mainBox.Anchored = true
    mainBox.CanCollide = true
    mainBox.Color = config.PrimaryColor
    mainBox.Material = config.BoxMaterial
    mainBox.Parent = model

    -- Set as PrimaryPart
    model.PrimaryPart = mainBox

    -- Create decorative trim (gold edges)
    local trimThickness = 0.2
    local trimPositions = {
        -- Top edges
        {
            size = Vector3.new(config.Size.X + trimThickness, trimThickness, trimThickness),
            offset = Vector3.new(0, config.Size.Y / 2, config.Size.Z / 2)
        },
        {
            size = Vector3.new(config.Size.X + trimThickness, trimThickness, trimThickness),
            offset = Vector3.new(0, config.Size.Y / 2, -config.Size.Z / 2)
        },
        {
            size = Vector3.new(trimThickness, trimThickness, config.Size.Z + trimThickness),
            offset = Vector3.new(config.Size.X / 2, config.Size.Y / 2, 0)
        },
        {
            size = Vector3.new(trimThickness, trimThickness, config.Size.Z + trimThickness),
            offset = Vector3.new(-config.Size.X / 2, config.Size.Y / 2, 0)
        },
        -- Vertical corners
        {
            size = Vector3.new(trimThickness, config.Size.Y, trimThickness),
            offset = Vector3.new(config.Size.X / 2, 0, config.Size.Z / 2)
        },
        {
            size = Vector3.new(trimThickness, config.Size.Y, trimThickness),
            offset = Vector3.new(-config.Size.X / 2, 0, config.Size.Z / 2)
        },
        {
            size = Vector3.new(trimThickness, config.Size.Y, trimThickness),
            offset = Vector3.new(config.Size.X / 2, 0, -config.Size.Z / 2)
        },
        {
            size = Vector3.new(trimThickness, config.Size.Y, trimThickness),
            offset = Vector3.new(-config.Size.X / 2, 0, -config.Size.Z / 2)
        },
    }

    for i, trimData in ipairs(trimPositions) do
        local trim = Instance.new("Part")
        trim.Name = "Trim" .. i
        trim.Size = trimData.size
        trim.Position = position + trimData.offset
        trim.Anchored = true
        trim.CanCollide = false
        trim.Color = config.SecondaryColor
        trim.Material = config.TrimMaterial
        trim.CastShadow = false
        trim.Parent = model
    end

    -- Add question mark decal on front
    if config.AddQuestionMark then
        -- Create question mark using SurfaceGui
        local surfaceGui = Instance.new("SurfaceGui")
        surfaceGui.Name = "QuestionMarkGui"
        surfaceGui.Face = Enum.NormalId.Front
        surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
        surfaceGui.PixelsPerStud = 50

        local textLabel = Instance.new("TextLabel")
        textLabel.Name = "QuestionMark"
        textLabel.Size = UDim2.new(1, 0, 1, 0)
        textLabel.BackgroundTransparency = 1
        textLabel.Text = "?"
        textLabel.TextColor3 = config.SecondaryColor
        textLabel.TextScaled = true
        textLabel.Font = Enum.Font.GothamBold
        textLabel.Parent = surfaceGui

        surfaceGui.Parent = mainBox

        -- Add to back side too
        local surfaceGuiBack = surfaceGui:Clone()
        surfaceGuiBack.Name = "QuestionMarkGuiBack"
        surfaceGuiBack.Face = Enum.NormalId.Back
        surfaceGuiBack.Parent = mainBox
    end

    -- Add glow effect
    if config.AddGlow then
        local pointLight = Instance.new("PointLight")
        pointLight.Name = "BoxGlow"
        pointLight.Color = config.SecondaryColor
        pointLight.Brightness = 0.5
        pointLight.Range = 8
        pointLight.Parent = mainBox

        -- Add subtle pulsing animation
        task.spawn(function()
            while mainBox and mainBox.Parent do
                local pulseUp = TweenService:Create(pointLight, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    Brightness = 0.8
                })
                local pulseDown = TweenService:Create(pointLight, TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                    Brightness = 0.3
                })

                pulseUp:Play()
                pulseUp.Completed:Wait()
                pulseDown:Play()
                pulseDown.Completed:Wait()
            end
        end)
    end

    -- Add ambient particles
    if config.AddParticles then
        local particles = Instance.new("ParticleEmitter")
        particles.Name = "AmbientSparkles"

        particles.Color = ColorSequence.new(config.SecondaryColor)
        particles.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.1),
            NumberSequenceKeypoint.new(0.5, 0.2),
            NumberSequenceKeypoint.new(1, 0),
        })
        particles.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.5),
            NumberSequenceKeypoint.new(1, 1),
        })

        particles.LightEmission = 1
        particles.LightInfluence = 0
        particles.Lifetime = NumberRange.new(1, 2)
        particles.Speed = NumberRange.new(0.5, 1)
        particles.SpreadAngle = Vector2.new(180, 180)
        particles.Rate = 5
        particles.RotSpeed = NumberRange.new(-90, 90)

        particles.Parent = mainBox
    end

    model.Parent = workspace

    return model
end

--[[
    Creates a simple reward placeholder model

    @param rewardName - Name to give the reward
    @param color - Color of the reward
    @return Model - The reward placeholder
]]
function MysteryBoxBuilder.CreateRewardPlaceholder(rewardName: string?, color: Color3?): Model
    rewardName = rewardName or "RewardPlaceholder"
    color = color or Color3.fromRGB(255, 255, 100)

    local model = Instance.new("Model")
    model.Name = rewardName

    -- Create floating orb
    local orb = Instance.new("Part")
    orb.Name = "RewardMain"
    orb.Shape = Enum.PartType.Ball
    orb.Size = Vector3.new(2, 2, 2)
    orb.Material = Enum.Material.Neon
    orb.Color = color
    orb.Anchored = true
    orb.CanCollide = false
    orb.CastShadow = false
    orb.Parent = model

    -- Add glow
    local glow = Instance.new("PointLight")
    glow.Name = "RewardGlow"
    glow.Color = color
    glow.Brightness = 1.5
    glow.Range = 8
    glow.Parent = orb

    model.PrimaryPart = orb

    return model
end

--[[
    Utility function to swap reward placeholder with actual reward

    @param placeholder - The current placeholder model
    @param newReward - The new reward model to show
    @param preservePosition - Whether to keep the same position
]]
function MysteryBoxBuilder.SwapReward(placeholder: Model, newReward: Model, preservePosition: boolean?)
    preservePosition = preservePosition ~= false  -- Default to true

    if preservePosition and placeholder.PrimaryPart and newReward.PrimaryPart then
        newReward:SetPrimaryPartCFrame(placeholder.PrimaryPart.CFrame)
    end

    newReward.Parent = placeholder.Parent
    placeholder:Destroy()

    return newReward
end

return MysteryBoxBuilder
