--[[
    MysteryBoxConfig.luau
    Shared configuration for the Mystery Box system
    Place in: ReplicatedStorage/MysteryBox/

    This module contains all configurable values for the mystery box animation.
    Modify these values to customize the effect without changing core logic.
]]

local MysteryBoxConfig = {}

-- ============================================================================
-- TIMING CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Timing = {
    ShakeDuration = 2.0,           -- How long the box shakes (seconds)
    ShakeInterval = 0.05,          -- Time between each shake movement
    FlashDuration = 0.3,           -- How long the flash lasts
    FlashFadeOutTime = 0.5,        -- Time for flash to fade away
    RewardRiseTime = 1.0,          -- Time for reward to float up
    RewardSpawnDelay = 0.2,        -- Delay after flash before reward appears
    CooldownTime = 3.0,            -- Time before box can be opened again
}

-- ============================================================================
-- SHAKE ANIMATION CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Shake = {
    Intensity = 0.15,              -- Maximum shake offset in studs
    RotationIntensity = 3,         -- Maximum rotation shake in degrees
    EasingStyle = Enum.EasingStyle.Quad,
    EasingDirection = Enum.EasingDirection.InOut,
}

-- ============================================================================
-- FLASH EFFECT CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Flash = {
    Color = Color3.fromRGB(255, 215, 0),  -- Gold flash color
    MaxBrightness = 3,                      -- Maximum light brightness
    MaxRange = 30,                          -- Light range in studs
    StartBrightness = 0,
    ParticleCount = 50,                     -- Number of sparkle particles
}

-- ============================================================================
-- REWARD CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Reward = {
    FloatHeight = 5,               -- How high above the box the reward floats
    RotationSpeed = 45,            -- Degrees per second for continuous rotation
    BobAmplitude = 0.3,            -- How much the reward bobs up and down
    BobSpeed = 2,                  -- Speed of bobbing animation
    GlowColor = Color3.fromRGB(255, 255, 100),  -- Glow color for reward
    GlowBrightness = 1.5,
}

-- ============================================================================
-- SOUND CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Sounds = {
    -- Replace these with your own sound asset IDs
    BuildupHum = "rbxassetid://9114488965",     -- Suspenseful buildup sound
    RevealChime = "rbxassetid://9114491296",    -- Victory/reveal chime

    BuildupVolume = 0.7,
    RevealVolume = 1.0,
}

-- ============================================================================
-- INTERACTION CONFIGURATION
-- ============================================================================
MysteryBoxConfig.Interaction = {
    PromptText = "Open Mystery Box",
    PromptHoldDuration = 0,        -- Set > 0 for hold-to-open
    MaxActivationDistance = 10,
    RequiresLineOfSight = true,
}

return MysteryBoxConfig
