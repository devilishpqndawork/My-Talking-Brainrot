--[[
    MysteryBoxServer.luau
    Server-side handler for Mystery Box opening mechanics
    Place in: ServerScriptService/

    This script handles:
    - Player interaction detection via ProximityPrompt
    - Box shaking animation (server-authoritative)
    - Spawning the reward placeholder
    - Firing RemoteEvents to clients for visual effects
    - Sound effect playback (3D positional audio)

    SETUP REQUIREMENTS:
    1. Create a Part or Model named "MysteryBox" in Workspace
    2. The MysteryBox needs a PrimaryPart if it's a Model
    3. Place this script in ServerScriptService
    4. Place MysteryBoxClient.luau in StarterPlayerScripts
    5. Place MysteryBoxConfig.luau in ReplicatedStorage/MysteryBox/
]]

-- ============================================================================
-- SERVICES
-- ============================================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
-- Wait for config module to be available
local MysteryBoxFolder = ReplicatedStorage:WaitForChild("MysteryBox", 10)
if not MysteryBoxFolder then
    -- Create folder if it doesn't exist (for initial setup)
    MysteryBoxFolder = Instance.new("Folder")
    MysteryBoxFolder.Name = "MysteryBox"
    MysteryBoxFolder.Parent = ReplicatedStorage
end

-- Try to load config, use defaults if not found
local Config
local configModule = MysteryBoxFolder:FindFirstChild("MysteryBoxConfig")
if configModule then
    Config = require(configModule)
else
    warn("[MysteryBox] Config not found, using default values")
    Config = {
        Timing = {
            ShakeDuration = 2.0,
            ShakeInterval = 0.05,
            FlashDuration = 0.3,
            FlashFadeOutTime = 0.5,
            RewardRiseTime = 1.0,
            RewardSpawnDelay = 0.2,
            CooldownTime = 3.0,
        },
        Shake = {
            Intensity = 0.15,
            RotationIntensity = 3,
            EasingStyle = Enum.EasingStyle.Quad,
            EasingDirection = Enum.EasingDirection.InOut,
        },
        Flash = {
            Color = Color3.fromRGB(255, 215, 0),
            MaxBrightness = 3,
            MaxRange = 30,
        },
        Reward = {
            FloatHeight = 5,
            RotationSpeed = 45,
            GlowColor = Color3.fromRGB(255, 255, 100),
            GlowBrightness = 1.5,
        },
        Sounds = {
            BuildupHum = "rbxassetid://9114488965",
            RevealChime = "rbxassetid://9114491296",
            BuildupVolume = 0.7,
            RevealVolume = 1.0,
        },
        Interaction = {
            PromptText = "Open Mystery Box",
            PromptHoldDuration = 0,
            MaxActivationDistance = 10,
            RequiresLineOfSight = true,
        },
    }
end

-- ============================================================================
-- REMOTE EVENTS SETUP
-- ============================================================================
local function setupRemoteEvents()
    local remotes = MysteryBoxFolder:FindFirstChild("Remotes")
    if not remotes then
        remotes = Instance.new("Folder")
        remotes.Name = "Remotes"
        remotes.Parent = MysteryBoxFolder
    end

    -- Event to trigger flash effect on all clients
    local flashEvent = remotes:FindFirstChild("FlashEffect")
    if not flashEvent then
        flashEvent = Instance.new("RemoteEvent")
        flashEvent.Name = "FlashEffect"
        flashEvent.Parent = remotes
    end

    -- Event to notify clients when reward spawns
    local rewardEvent = remotes:FindFirstChild("RewardSpawned")
    if not rewardEvent then
        rewardEvent = Instance.new("RemoteEvent")
        rewardEvent.Name = "RewardSpawned"
        rewardEvent.Parent = remotes
    end

    -- Event to sync shake animation to clients (optional enhancement)
    local shakeEvent = remotes:FindFirstChild("ShakeStarted")
    if not shakeEvent then
        shakeEvent = Instance.new("RemoteEvent")
        shakeEvent.Name = "ShakeStarted"
        shakeEvent.Parent = remotes
    end

    return {
        Flash = flashEvent,
        Reward = rewardEvent,
        Shake = shakeEvent,
    }
end

local RemoteEvents = setupRemoteEvents()

-- ============================================================================
-- STATE MANAGEMENT
-- ============================================================================
-- Track which boxes are currently animating to prevent double-triggers
local activeBoxes = {}

-- ============================================================================
-- SOUND FUNCTIONS
-- ============================================================================

--[[
    Creates and plays a 3D positional sound at the given position
    @param parent - The part to attach the sound to
    @param soundId - The Roblox asset ID for the sound
    @param volume - Playback volume (0-1)
    @param looped - Whether the sound should loop
    @return Sound instance
]]
local function createSound(parent: BasePart, soundId: string, volume: number, looped: boolean): Sound
    local sound = Instance.new("Sound")
    sound.SoundId = soundId
    sound.Volume = volume
    sound.Looped = looped
    sound.RollOffMode = Enum.RollOffMode.Linear
    sound.RollOffMinDistance = 10
    sound.RollOffMaxDistance = 50
    sound.Parent = parent
    return sound
end

--[[
    Plays the buildup hum sound during box shaking
    @param boxPart - The mystery box part
    @return Sound instance (for later cleanup)
]]
local function playBuildupSound(boxPart: BasePart): Sound
    local sound = createSound(
        boxPart,
        Config.Sounds.BuildupHum,
        Config.Sounds.BuildupVolume,
        true
    )
    sound.Name = "BuildupSound"
    sound:Play()
    return sound
end

--[[
    Plays the reveal chime when the reward appears
    @param boxPart - The mystery box part
]]
local function playRevealSound(boxPart: BasePart)
    local sound = createSound(
        boxPart,
        Config.Sounds.RevealChime,
        Config.Sounds.RevealVolume,
        false
    )
    sound.Name = "RevealSound"
    sound:Play()

    -- Clean up sound after it finishes
    sound.Ended:Connect(function()
        sound:Destroy()
    end)
end

-- ============================================================================
-- ANIMATION FUNCTIONS
-- ============================================================================

--[[
    Shakes the mystery box with random offsets using TweenService
    Creates a suspenseful buildup effect before the reveal

    @param box - The MysteryBox Model or Part
    @param duration - How long to shake (seconds)
]]
local function shakeBox(box: Model | BasePart, duration: number)
    -- Get the part to animate (PrimaryPart for Models, the Part itself otherwise)
    local boxPart: BasePart
    if box:IsA("Model") then
        boxPart = box.PrimaryPart
        if not boxPart then
            warn("[MysteryBox] Model has no PrimaryPart set!")
            return
        end
    else
        boxPart = box
    end

    -- Store original position and orientation for restoration
    local originalCFrame = boxPart.CFrame

    -- Calculate shake parameters
    local shakeInterval = Config.Timing.ShakeInterval
    local intensity = Config.Shake.Intensity
    local rotIntensity = Config.Shake.RotationIntensity

    -- TweenInfo for each micro-shake
    local tweenInfo = TweenInfo.new(
        shakeInterval,
        Config.Shake.EasingStyle,
        Config.Shake.EasingDirection
    )

    -- Perform shake loop
    local elapsed = 0
    while elapsed < duration do
        -- Generate random offset
        local offsetX = (math.random() - 0.5) * 2 * intensity
        local offsetZ = (math.random() - 0.5) * 2 * intensity
        local rotY = (math.random() - 0.5) * 2 * rotIntensity

        -- Calculate target CFrame with offset
        local targetCFrame = originalCFrame
            * CFrame.new(offsetX, 0, offsetZ)
            * CFrame.Angles(0, math.rad(rotY), 0)

        -- Create and play tween
        local tween = TweenService:Create(boxPart, tweenInfo, {
            CFrame = targetCFrame
        })
        tween:Play()
        tween.Completed:Wait()

        elapsed = elapsed + shakeInterval
    end

    -- Return to original position smoothly
    local returnTween = TweenService:Create(boxPart, TweenInfo.new(0.1), {
        CFrame = originalCFrame
    })
    returnTween:Play()
    returnTween.Completed:Wait()
end

--[[
    Creates the RewardPlaceholder that appears after the box opens
    This placeholder can be easily swapped with real reward items

    @param boxPart - The mystery box part (for positioning)
    @return Model - The created reward placeholder
]]
local function createRewardPlaceholder(boxPart: BasePart): Model
    -- Create the reward model
    local reward = Instance.new("Model")
    reward.Name = "RewardPlaceholder"

    -- Create main reward part (a glowing sphere as placeholder)
    local rewardPart = Instance.new("Part")
    rewardPart.Name = "RewardMain"
    rewardPart.Shape = Enum.PartType.Ball
    rewardPart.Size = Vector3.new(2, 2, 2)
    rewardPart.Material = Enum.Material.Neon
    rewardPart.Color = Config.Reward.GlowColor
    rewardPart.Anchored = true
    rewardPart.CanCollide = false
    rewardPart.CastShadow = false

    -- Position above the box (starting position)
    local targetHeight = boxPart.Position.Y + boxPart.Size.Y / 2 + Config.Reward.FloatHeight
    rewardPart.Position = boxPart.Position + Vector3.new(0, boxPart.Size.Y / 2 + 0.5, 0)
    rewardPart.Parent = reward

    -- Add PointLight for glow effect
    local glow = Instance.new("PointLight")
    glow.Name = "RewardGlow"
    glow.Color = Config.Reward.GlowColor
    glow.Brightness = Config.Reward.GlowBrightness
    glow.Range = 8
    glow.Parent = rewardPart

    -- Add BillboardGui with question mark (placeholder visual)
    local billboard = Instance.new("BillboardGui")
    billboard.Name = "RewardLabel"
    billboard.Size = UDim2.new(3, 0, 3, 0)
    billboard.StudsOffset = Vector3.new(0, 0, 0)
    billboard.AlwaysOnTop = false

    local textLabel = Instance.new("TextLabel")
    textLabel.Name = "QuestionMark"
    textLabel.Size = UDim2.new(1, 0, 1, 0)
    textLabel.BackgroundTransparency = 1
    textLabel.Text = "?"
    textLabel.TextColor3 = Color3.new(1, 1, 1)
    textLabel.TextScaled = true
    textLabel.Font = Enum.Font.GothamBold
    textLabel.Parent = billboard

    billboard.Parent = rewardPart

    -- Set PrimaryPart for the model
    reward.PrimaryPart = rewardPart
    reward.Parent = workspace

    return reward
end

--[[
    Animates the reward rising up from the box position
    Uses TweenService for smooth interpolation

    @param reward - The reward Model to animate
    @param targetY - The Y position to rise to
]]
local function animateRewardRise(reward: Model, targetY: number)
    local rewardPart = reward.PrimaryPart
    if not rewardPart then return end

    local startPos = rewardPart.Position
    local targetPos = Vector3.new(startPos.X, targetY, startPos.Z)

    local tweenInfo = TweenInfo.new(
        Config.Timing.RewardRiseTime,
        Enum.EasingStyle.Back,
        Enum.EasingDirection.Out
    )

    local riseTween = TweenService:Create(rewardPart, tweenInfo, {
        Position = targetPos
    })

    riseTween:Play()
end

--[[
    Sets up continuous rotation and bobbing animation for the reward
    Uses RunService for frame-by-frame updates

    @param reward - The reward Model to animate
]]
local function startRewardAnimation(reward: Model)
    local rewardPart = reward.PrimaryPart
    if not rewardPart then return end

    local baseY = rewardPart.Position.Y
    local rotationSpeed = Config.Reward.RotationSpeed
    local bobAmplitude = Config.Reward.BobAmplitude
    local bobSpeed = Config.Reward.BobSpeed

    local startTime = tick()
    local connection: RBXScriptConnection

    connection = RunService.Heartbeat:Connect(function(deltaTime)
        -- Check if reward still exists
        if not rewardPart or not rewardPart.Parent then
            connection:Disconnect()
            return
        end

        local elapsed = tick() - startTime

        -- Calculate rotation (continuous spin)
        local rotationAngle = math.rad(rotationSpeed * elapsed)

        -- Calculate bobbing (sine wave)
        local bobOffset = math.sin(elapsed * bobSpeed * math.pi) * bobAmplitude

        -- Apply transformation
        local currentPos = rewardPart.Position
        rewardPart.CFrame = CFrame.new(currentPos.X, baseY + bobOffset, currentPos.Z)
            * CFrame.Angles(0, rotationAngle, 0)
    end)

    -- Store connection for cleanup
    rewardPart:SetAttribute("AnimationConnection", true)

    -- Clean up when reward is destroyed
    reward.Destroying:Connect(function()
        connection:Disconnect()
    end)
end

--[[
    Spawns the reward placeholder above the box with rise animation
    Notifies clients via RemoteEvent

    @param box - The mystery box Model or Part
    @return Model - The spawned reward
]]
local function spawnReward(box: Model | BasePart): Model
    local boxPart: BasePart
    if box:IsA("Model") then
        boxPart = box.PrimaryPart or box:FindFirstChildWhichIsA("BasePart")
    else
        boxPart = box
    end

    if not boxPart then
        warn("[MysteryBox] Cannot spawn reward - no valid box part found")
        return nil
    end

    -- Create the reward placeholder
    local reward = createRewardPlaceholder(boxPart)

    -- Calculate target height
    local targetY = boxPart.Position.Y + boxPart.Size.Y / 2 + Config.Reward.FloatHeight

    -- Animate the rise
    animateRewardRise(reward, targetY)

    -- Wait for rise to complete, then start continuous animation
    task.delay(Config.Timing.RewardRiseTime, function()
        if reward and reward.Parent then
            -- Update baseY for bobbing animation after rise completes
            if reward.PrimaryPart then
                startRewardAnimation(reward)
            end
        end
    end)

    -- Notify clients that reward has spawned
    RemoteEvents.Reward:FireAllClients(reward, boxPart.Position)

    return reward
end

-- ============================================================================
-- MAIN BOX OPENING SEQUENCE
-- ============================================================================

--[[
    Executes the complete mystery box opening sequence
    Coordinates all animations, sounds, and effects

    @param box - The mystery box to open
    @param player - The player who triggered the opening
]]
local function openMysteryBox(box: Model | BasePart, player: Player)
    -- Get box identifier for state tracking
    local boxId = box:GetFullName()

    -- Prevent double-triggering
    if activeBoxes[boxId] then
        return
    end
    activeBoxes[boxId] = true

    -- Get the box part for positioning
    local boxPart: BasePart
    if box:IsA("Model") then
        boxPart = box.PrimaryPart or box:FindFirstChildWhichIsA("BasePart")
    else
        boxPart = box
    end

    if not boxPart then
        warn("[MysteryBox] No valid box part found!")
        activeBoxes[boxId] = nil
        return
    end

    -- Disable interaction during animation
    local prompt = box:FindFirstChildWhichIsA("ProximityPrompt", true)
    if prompt then
        prompt.Enabled = false
    end

    -- Notify clients that shake is starting
    RemoteEvents.Shake:FireAllClients(boxPart, Config.Timing.ShakeDuration)

    -- Start buildup sound
    local buildupSound = playBuildupSound(boxPart)

    -- Phase 1: Shake the box
    shakeBox(box, Config.Timing.ShakeDuration)

    -- Stop buildup sound
    if buildupSound then
        buildupSound:Stop()
        buildupSound:Destroy()
    end

    -- Phase 2: Trigger flash effect on all clients
    RemoteEvents.Flash:FireAllClients(boxPart, Config.Flash)

    -- Play reveal sound
    playRevealSound(boxPart)

    -- Wait for flash peak before spawning reward
    task.wait(Config.Timing.RewardSpawnDelay)

    -- Phase 3: Spawn the reward
    local reward = spawnReward(box)

    -- Wait for cooldown before allowing another opening
    task.wait(Config.Timing.CooldownTime)

    -- Clean up previous reward (optional - remove if you want rewards to persist)
    -- if reward and reward.Parent then
    --     reward:Destroy()
    -- end

    -- Re-enable interaction
    if prompt then
        prompt.Enabled = true
    end

    -- Clear active state
    activeBoxes[boxId] = nil
end

-- ============================================================================
-- BOX SETUP FUNCTION
-- ============================================================================

--[[
    Sets up a mystery box with ProximityPrompt interaction
    Call this function for each mystery box in your game

    @param box - The box Model or Part to set up
]]
local function setupMysteryBox(box: Model | BasePart)
    -- Determine where to add the ProximityPrompt
    local promptParent: BasePart
    if box:IsA("Model") then
        promptParent = box.PrimaryPart or box:FindFirstChildWhichIsA("BasePart")
    else
        promptParent = box
    end

    if not promptParent then
        warn("[MysteryBox] Cannot setup box - no valid part found in", box:GetFullName())
        return
    end

    -- Check if prompt already exists
    local existingPrompt = box:FindFirstChildWhichIsA("ProximityPrompt", true)
    if existingPrompt then
        -- Connect to existing prompt
        existingPrompt.Triggered:Connect(function(player)
            openMysteryBox(box, player)
        end)
        return
    end

    -- Create ProximityPrompt for interaction
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "MysteryBoxPrompt"
    prompt.ActionText = Config.Interaction.PromptText
    prompt.ObjectText = "Mystery Box"
    prompt.HoldDuration = Config.Interaction.PromptHoldDuration
    prompt.MaxActivationDistance = Config.Interaction.MaxActivationDistance
    prompt.RequiresLineOfSight = Config.Interaction.RequiresLineOfSight
    prompt.Parent = promptParent

    -- Connect interaction event
    prompt.Triggered:Connect(function(player)
        openMysteryBox(box, player)
    end)

    print("[MysteryBox] Setup complete for:", box:GetFullName())
end

-- ============================================================================
-- INITIALIZATION
-- ============================================================================

-- Auto-setup any existing mystery boxes in workspace
local function initializeMysteryBoxes()
    -- Find all objects named "MysteryBox" in workspace
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "MysteryBox" and (obj:IsA("Model") or obj:IsA("BasePart")) then
            setupMysteryBox(obj)
        end
    end

    -- Listen for new mystery boxes being added
    workspace.DescendantAdded:Connect(function(descendant)
        if descendant.Name == "MysteryBox" and (descendant:IsA("Model") or descendant:IsA("BasePart")) then
            -- Small delay to ensure the object is fully loaded
            task.wait(0.1)
            setupMysteryBox(descendant)
        end
    end)
end

-- Run initialization
initializeMysteryBoxes()

-- ============================================================================
-- MODULE EXPORTS (for manual setup if needed)
-- ============================================================================
return {
    SetupBox = setupMysteryBox,
    OpenBox = openMysteryBox,
    Config = Config,
}
