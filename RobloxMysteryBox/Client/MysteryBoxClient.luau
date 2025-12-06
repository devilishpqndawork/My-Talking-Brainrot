--[[
    MysteryBoxClient.luau
    Client-side visual effects for Mystery Box opening
    Place in: StarterPlayerScripts/ (as LocalScript)

    This script handles:
    - Flash/light burst effects (PointLight, screen flash)
    - Particle effects for sparkles
    - Camera shake during box opening
    - Client-side visual polish

    All gameplay logic is handled server-side for security.
    This script only handles visual feedback.
]]

-- ============================================================================
-- SERVICES
-- ============================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

-- ============================================================================
-- PLAYER REFERENCE
-- ============================================================================
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- ============================================================================
-- WAIT FOR REMOTES
-- ============================================================================
local MysteryBoxFolder = ReplicatedStorage:WaitForChild("MysteryBox", 30)
if not MysteryBoxFolder then
    warn("[MysteryBoxClient] Could not find MysteryBox folder in ReplicatedStorage")
    return
end

local Remotes = MysteryBoxFolder:WaitForChild("Remotes", 10)
if not Remotes then
    warn("[MysteryBoxClient] Could not find Remotes folder")
    return
end

local FlashEvent = Remotes:WaitForChild("FlashEffect", 10)
local RewardEvent = Remotes:WaitForChild("RewardSpawned", 10)
local ShakeEvent = Remotes:WaitForChild("ShakeStarted", 10)

-- ============================================================================
-- CONFIGURATION (can override with server-sent config)
-- ============================================================================
local DefaultConfig = {
    Flash = {
        Color = Color3.fromRGB(255, 215, 0),
        MaxBrightness = 3,
        MaxRange = 30,
    },
    ScreenFlash = {
        Enabled = true,
        MaxTransparency = 0.3,  -- 0 = fully opaque, 1 = invisible
        FadeTime = 0.5,
    },
    CameraShake = {
        Enabled = true,
        Intensity = 0.3,
        Duration = 2.0,
    },
    Particles = {
        Enabled = true,
        SparkleCount = 30,
        BurstCount = 50,
    },
}

-- ============================================================================
-- FLASH EFFECT FUNCTIONS
-- ============================================================================

--[[
    Creates a PointLight flash effect at the box position
    The light rapidly increases in brightness then fades out

    @param boxPart - The part to attach the light to
    @param config - Flash configuration from server
]]
local function createLightFlash(boxPart: BasePart, config)
    -- Merge with defaults
    config = config or DefaultConfig.Flash

    -- Create the PointLight
    local light = Instance.new("PointLight")
    light.Name = "MysteryFlash"
    light.Color = config.Color or DefaultConfig.Flash.Color
    light.Brightness = 0
    light.Range = config.MaxRange or DefaultConfig.Flash.MaxRange
    light.Shadows = true
    light.Parent = boxPart

    -- Create brightness tween (flash in)
    local flashInInfo = TweenInfo.new(
        0.1,
        Enum.EasingStyle.Exponential,
        Enum.EasingDirection.Out
    )

    local flashIn = TweenService:Create(light, flashInInfo, {
        Brightness = config.MaxBrightness or DefaultConfig.Flash.MaxBrightness
    })

    -- Create brightness tween (fade out)
    local fadeOutInfo = TweenInfo.new(
        0.5,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out
    )

    local fadeOut = TweenService:Create(light, fadeOutInfo, {
        Brightness = 0
    })

    -- Play the flash sequence
    flashIn:Play()
    flashIn.Completed:Connect(function()
        fadeOut:Play()
        fadeOut.Completed:Connect(function()
            light:Destroy()
        end)
    end)
end

--[[
    Creates a screen-wide flash effect using a ScreenGui
    Provides visual feedback that works at any distance

    @param color - The flash color
]]
local function createScreenFlash(color: Color3)
    if not DefaultConfig.ScreenFlash.Enabled then
        return
    end

    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
    if not playerGui then return end

    -- Create the flash GUI
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "MysteryFlashGui"
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 100

    local flashFrame = Instance.new("Frame")
    flashFrame.Name = "FlashFrame"
    flashFrame.Size = UDim2.new(1, 0, 1, 0)
    flashFrame.Position = UDim2.new(0, 0, 0, 0)
    flashFrame.BackgroundColor3 = color or Color3.new(1, 1, 1)
    flashFrame.BackgroundTransparency = 1  -- Start invisible
    flashFrame.BorderSizePixel = 0
    flashFrame.Parent = screenGui

    screenGui.Parent = playerGui

    -- Flash in
    local flashInInfo = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local flashIn = TweenService:Create(flashFrame, flashInInfo, {
        BackgroundTransparency = DefaultConfig.ScreenFlash.MaxTransparency
    })

    -- Fade out
    local fadeOutInfo = TweenInfo.new(
        DefaultConfig.ScreenFlash.FadeTime,
        Enum.EasingStyle.Quad,
        Enum.EasingDirection.Out
    )
    local fadeOut = TweenService:Create(flashFrame, fadeOutInfo, {
        BackgroundTransparency = 1
    })

    -- Play sequence
    flashIn:Play()
    flashIn.Completed:Connect(function()
        fadeOut:Play()
        fadeOut.Completed:Connect(function()
            screenGui:Destroy()
        end)
    end)
end

--[[
    Creates a ColorCorrection effect for a more cinematic flash
    Adjusts the entire scene brightness momentarily
]]
local function createColorCorrectionFlash()
    -- Create temporary ColorCorrection
    local colorCorrection = Instance.new("ColorCorrectionEffect")
    colorCorrection.Name = "MysteryFlashCC"
    colorCorrection.Brightness = 0
    colorCorrection.Contrast = 0
    colorCorrection.Saturation = 0
    colorCorrection.TintColor = Color3.new(1, 1, 1)
    colorCorrection.Parent = Lighting

    -- Flash effect
    local flashInfo = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local flashTween = TweenService:Create(colorCorrection, flashInfo, {
        Brightness = 0.5,
        Saturation = -0.3
    })

    local fadeInfo = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local fadeTween = TweenService:Create(colorCorrection, fadeInfo, {
        Brightness = 0,
        Saturation = 0
    })

    flashTween:Play()
    flashTween.Completed:Connect(function()
        fadeTween:Play()
        fadeTween.Completed:Connect(function()
            colorCorrection:Destroy()
        end)
    end)
end

-- ============================================================================
-- PARTICLE EFFECT FUNCTIONS
-- ============================================================================

--[[
    Creates sparkle particles that burst outward from the box
    Adds visual excitement to the reveal moment

    @param position - World position for particle origin
    @param color - Particle color
]]
local function createSparkleParticles(position: Vector3, color: Color3)
    if not DefaultConfig.Particles.Enabled then
        return
    end

    -- Create an invisible part to hold the ParticleEmitter
    local emitterPart = Instance.new("Part")
    emitterPart.Name = "SparkleEmitter"
    emitterPart.Size = Vector3.new(1, 1, 1)
    emitterPart.Position = position
    emitterPart.Anchored = true
    emitterPart.CanCollide = false
    emitterPart.Transparency = 1
    emitterPart.Parent = workspace

    -- Create the ParticleEmitter
    local particles = Instance.new("ParticleEmitter")
    particles.Name = "Sparkles"

    -- Particle appearance
    particles.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color or Color3.fromRGB(255, 215, 0)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 200)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 200, 100)),
    })

    particles.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.5),
        NumberSequenceKeypoint.new(0.3, 0.8),
        NumberSequenceKeypoint.new(1, 0),
    })

    particles.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.8, 0.3),
        NumberSequenceKeypoint.new(1, 1),
    })

    particles.LightEmission = 1
    particles.LightInfluence = 0

    -- Particle behavior
    particles.Lifetime = NumberRange.new(0.5, 1.5)
    particles.Speed = NumberRange.new(10, 25)
    particles.SpreadAngle = Vector2.new(180, 180)  -- Emit in all directions
    particles.Drag = 3
    particles.RotSpeed = NumberRange.new(-180, 180)
    particles.Rotation = NumberRange.new(0, 360)

    -- Emit settings
    particles.Rate = 0  -- We'll use :Emit() for burst
    particles.Parent = emitterPart

    -- Emit burst of particles
    particles:Emit(DefaultConfig.Particles.BurstCount)

    -- Clean up after particles fade
    task.delay(2, function()
        emitterPart:Destroy()
    end)
end

--[[
    Creates a ring of light beams that expand outward
    Dramatic visual effect for the reveal

    @param position - Center position
    @param color - Beam color
]]
local function createLightRing(position: Vector3, color: Color3)
    local beamCount = 8
    local beamParts = {}

    for i = 1, beamCount do
        local angle = (i / beamCount) * math.pi * 2
        local direction = Vector3.new(math.cos(angle), 0.3, math.sin(angle))

        -- Create beam part
        local beam = Instance.new("Part")
        beam.Name = "LightBeam"
        beam.Size = Vector3.new(0.3, 0.3, 2)
        beam.CFrame = CFrame.new(position, position + direction)
        beam.Material = Enum.Material.Neon
        beam.Color = color or Color3.fromRGB(255, 215, 0)
        beam.Anchored = true
        beam.CanCollide = false
        beam.CastShadow = false
        beam.Transparency = 0
        beam.Parent = workspace

        table.insert(beamParts, beam)

        -- Animate beam expanding outward
        local endPosition = position + direction * 15
        local expandInfo = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        local expandTween = TweenService:Create(beam, expandInfo, {
            Size = Vector3.new(0.1, 0.1, 15),
            CFrame = CFrame.new((position + endPosition) / 2, endPosition),
            Transparency = 1
        })

        expandTween:Play()
    end

    -- Clean up after animation
    task.delay(0.5, function()
        for _, beam in ipairs(beamParts) do
            beam:Destroy()
        end
    end)
end

-- ============================================================================
-- CAMERA SHAKE FUNCTIONS
-- ============================================================================

--[[
    Applies a camera shake effect during the box opening
    Adds physicality and excitement to the animation

    @param duration - How long to shake (seconds)
    @param intensity - Shake strength multiplier
]]
local function applyCameraShake(duration: number, intensity: number)
    if not DefaultConfig.CameraShake.Enabled then
        return
    end

    local originalCFrame = Camera.CFrame
    local startTime = tick()
    local shakeConnection: RBXScriptConnection

    shakeConnection = RunService.RenderStepped:Connect(function()
        local elapsed = tick() - startTime
        local progress = elapsed / duration

        if progress >= 1 then
            shakeConnection:Disconnect()
            return
        end

        -- Reduce shake intensity over time
        local currentIntensity = intensity * (1 - progress)

        -- Generate random offset
        local offsetX = (math.random() - 0.5) * 2 * currentIntensity
        local offsetY = (math.random() - 0.5) * 2 * currentIntensity
        local offsetZ = (math.random() - 0.5) * 2 * currentIntensity * 0.5

        -- Apply shake offset to camera
        local shakeOffset = CFrame.new(offsetX, offsetY, offsetZ)
        Camera.CFrame = Camera.CFrame * shakeOffset
    end)
end

-- ============================================================================
-- MAIN FLASH EFFECT HANDLER
-- ============================================================================

--[[
    Coordinates all flash effects when triggered by server
    Called via RemoteEvent from server

    @param boxPart - The mystery box part
    @param config - Configuration from server
]]
local function onFlashEffect(boxPart: BasePart, config)
    if not boxPart then
        warn("[MysteryBoxClient] Received flash event with nil boxPart")
        return
    end

    local flashColor = config and config.Color or Color3.fromRGB(255, 215, 0)
    local boxPosition = boxPart.Position

    -- Run all effects simultaneously
    task.spawn(function()
        createLightFlash(boxPart, config)
    end)

    task.spawn(function()
        createScreenFlash(flashColor)
    end)

    task.spawn(function()
        createColorCorrectionFlash()
    end)

    task.spawn(function()
        createSparkleParticles(boxPosition, flashColor)
    end)

    task.spawn(function()
        createLightRing(boxPosition, flashColor)
    end)
end

--[[
    Handles shake event from server
    Applies camera shake on client for responsive feel

    @param boxPart - The shaking box
    @param duration - Shake duration
]]
local function onShakeStarted(boxPart: BasePart, duration: number)
    if not boxPart then return end

    -- Only shake if player is close enough to the box
    local character = LocalPlayer.Character
    if not character then return end

    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return end

    local distance = (humanoidRootPart.Position - boxPart.Position).Magnitude
    local maxDistance = 50

    if distance <= maxDistance then
        -- Scale intensity based on distance
        local distanceScale = 1 - (distance / maxDistance)
        local adjustedIntensity = DefaultConfig.CameraShake.Intensity * distanceScale

        applyCameraShake(duration, adjustedIntensity)
    end
end

--[[
    Handles reward spawn notification
    Could be used for additional client-side effects

    @param reward - The spawned reward model
    @param spawnPosition - Where the reward spawned
]]
local function onRewardSpawned(reward: Model, spawnPosition: Vector3)
    -- Currently just a hook for future effects
    -- Could add:
    -- - Sound effect
    -- - Additional particles around reward
    -- - UI notification
    -- - etc.

    if reward and reward:FindFirstChild("RewardMain") then
        -- Add subtle sparkle particles around the reward
        task.spawn(function()
            task.wait(0.5)  -- Wait for rise animation
            if reward and reward.Parent then
                local rewardPart = reward:FindFirstChild("RewardMain")
                if rewardPart then
                    createSparkleParticles(
                        rewardPart.Position,
                        Color3.fromRGB(255, 255, 200)
                    )
                end
            end
        end)
    end
end

-- ============================================================================
-- EVENT CONNECTIONS
-- ============================================================================

if FlashEvent then
    FlashEvent.OnClientEvent:Connect(onFlashEffect)
    print("[MysteryBoxClient] Connected to FlashEffect event")
end

if ShakeEvent then
    ShakeEvent.OnClientEvent:Connect(onShakeStarted)
    print("[MysteryBoxClient] Connected to ShakeStarted event")
end

if RewardEvent then
    RewardEvent.OnClientEvent:Connect(onRewardSpawned)
    print("[MysteryBoxClient] Connected to RewardSpawned event")
end

print("[MysteryBoxClient] Initialization complete")

-- ============================================================================
-- MODULE EXPORTS (for testing/debugging)
-- ============================================================================
return {
    CreateFlash = onFlashEffect,
    CreateParticles = createSparkleParticles,
    ShakeCamera = applyCameraShake,
}
