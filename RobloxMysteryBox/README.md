# Roblox Mystery Box Opening Animation System

A complete Luau implementation of a mystery box opening effect for Roblox games. Features box shaking, light flash effects, floating reward reveal, and full client-server architecture.

## Features

- **Box Shaking Animation** - TweenService-based shake effect with configurable intensity
- **Light Flash Burst** - PointLight + screen flash + ColorCorrection effects
- **Reward Placeholder** - Floating, rotating, glowing placeholder (easily swappable with real rewards)
- **Sound Effects** - Buildup hum during shaking, reveal chime on open
- **ProximityPrompt Interaction** - Clean player interaction with customizable prompts
- **Client-Server Architecture** - Proper RemoteEvent usage for secure, synchronized effects

## File Structure

```
RobloxMysteryBox/
├── Server/
│   └── MysteryBoxServer.luau      # Server-side logic (ServerScriptService)
├── Client/
│   └── MysteryBoxClient.luau      # Client-side effects (StarterPlayerScripts)
├── Shared/
│   ├── MysteryBoxConfig.luau      # Configuration module (ReplicatedStorage)
│   └── MysteryBoxBuilder.luau     # Model creation utility (ReplicatedStorage)
└── README.md
```

## Quick Setup

### Step 1: Create Folder Structure in Roblox Studio

1. In **ReplicatedStorage**, create a folder named `MysteryBox`
2. Copy `MysteryBoxConfig.luau` and `MysteryBoxBuilder.luau` into this folder as ModuleScripts

### Step 2: Add Server Script

1. In **ServerScriptService**, create a new Script
2. Copy the contents of `MysteryBoxServer.luau` into it
3. Rename it to `MysteryBoxServer`

### Step 3: Add Client Script

1. In **StarterPlayer > StarterPlayerScripts**, create a new LocalScript
2. Copy the contents of `MysteryBoxClient.luau` into it
3. Rename it to `MysteryBoxClient`

### Step 4: Create a Mystery Box

**Option A: Manual Creation**
1. Create a Part or Model in Workspace
2. Name it `MysteryBox`
3. If using a Model, set the PrimaryPart property

**Option B: Using the Builder (Recommended)**
```lua
-- In a Script or Command Bar
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MysteryBoxBuilder = require(ReplicatedStorage.MysteryBox.MysteryBoxBuilder)

-- Create a box at position (0, 5, 0)
local myBox = MysteryBoxBuilder.CreateBox(Vector3.new(0, 5, 0))

-- Or with custom colors
local customBox = MysteryBoxBuilder.CreateBox(Vector3.new(10, 5, 0), {
    PrimaryColor = Color3.fromRGB(50, 50, 200),  -- Blue box
    SecondaryColor = Color3.fromRGB(255, 100, 100),  -- Red trim
})
```

## Configuration

Edit `MysteryBoxConfig.luau` to customize the experience:

### Timing
```lua
MysteryBoxConfig.Timing = {
    ShakeDuration = 2.0,       -- How long the box shakes
    FlashDuration = 0.3,       -- Flash effect length
    RewardRiseTime = 1.0,      -- Time for reward to float up
    CooldownTime = 3.0,        -- Time before box can be reopened
}
```

### Visual Effects
```lua
MysteryBoxConfig.Flash = {
    Color = Color3.fromRGB(255, 215, 0),  -- Gold flash
    MaxBrightness = 3,
    MaxRange = 30,
}

MysteryBoxConfig.Reward = {
    FloatHeight = 5,           -- How high reward floats
    RotationSpeed = 45,        -- Degrees per second
    GlowColor = Color3.fromRGB(255, 255, 100),
}
```

### Sounds
```lua
MysteryBoxConfig.Sounds = {
    BuildupHum = "rbxassetid://YOUR_SOUND_ID",   -- Replace with your sound
    RevealChime = "rbxassetid://YOUR_SOUND_ID",  -- Replace with your sound
    BuildupVolume = 0.7,
    RevealVolume = 1.0,
}
```

### Interaction
```lua
MysteryBoxConfig.Interaction = {
    PromptText = "Open Mystery Box",
    PromptHoldDuration = 0,    -- Set > 0 for hold-to-open
    MaxActivationDistance = 10,
}
```

## Swapping Placeholder with Real Rewards

The system spawns a `RewardPlaceholder` by default. To integrate real rewards:

### Option 1: Modify the Server Script

In `MysteryBoxServer.luau`, find the `createRewardPlaceholder` function and replace it with your reward logic:

```lua
local function createRewardPlaceholder(boxPart: BasePart): Model
    -- Your custom reward logic here
    local rewards = {"Sword", "Shield", "Potion", "Gold"}
    local selectedReward = rewards[math.random(1, #rewards)]

    -- Clone from ReplicatedStorage
    local rewardTemplate = ReplicatedStorage.Rewards:FindFirstChild(selectedReward)
    if rewardTemplate then
        local reward = rewardTemplate:Clone()
        reward.Name = selectedReward
        -- Position above box
        reward:SetPrimaryPartCFrame(CFrame.new(
            boxPart.Position + Vector3.new(0, boxPart.Size.Y / 2 + 1, 0)
        ))
        reward.Parent = workspace
        return reward
    end
end
```

### Option 2: Use the Builder's Swap Function

```lua
local MysteryBoxBuilder = require(ReplicatedStorage.MysteryBox.MysteryBoxBuilder)

-- After reward spawns, swap it
local placeholder = workspace:FindFirstChild("RewardPlaceholder", true)
local realReward = ReplicatedStorage.Rewards.Sword:Clone()

MysteryBoxBuilder.SwapReward(placeholder, realReward, true)
```

## Animation Flow

1. **Player Interaction** → ProximityPrompt triggered
2. **Shake Phase** → Box shakes with random offsets (2 seconds default)
   - Buildup sound plays
   - Camera shake on nearby clients
3. **Flash Phase** → Bright flash effect
   - PointLight burst on box
   - Screen flash on all clients
   - Sparkle particles burst outward
   - Light ring expansion
4. **Reveal Phase** → Reward appears
   - Placeholder rises from box
   - Reveal chime plays
   - Continuous rotation + bobbing animation

## Technical Details

### Server-Side (Authoritative)
- Box shake animation (prevents client-side tampering)
- Reward spawning and positioning
- Cooldown enforcement
- RemoteEvent firing for client effects

### Client-Side (Visual Only)
- Flash/light effects (more responsive)
- Particle systems
- Camera shake
- Screen overlays

### RemoteEvents
| Event | Direction | Purpose |
|-------|-----------|---------|
| `FlashEffect` | Server → All Clients | Trigger flash visuals |
| `ShakeStarted` | Server → All Clients | Sync camera shake |
| `RewardSpawned` | Server → All Clients | Notify of reward appearance |

## Performance Considerations

- Particle emitters clean up automatically after animation
- Lights destroy themselves after fade-out
- RunService connections disconnect when reward is destroyed
- Uses TweenService (optimized) over manual frame-by-frame updates
- Camera shake intensity scales with distance

## Customization Ideas

1. **Different Box Styles**: Modify `MysteryBoxBuilder` to create themed boxes
2. **Rarity Tiers**: Add color coding based on reward rarity
3. **Multiple Rewards**: Show multiple items floating in a circle
4. **Chest Animation**: Add lid-opening animation before flash
5. **Purchase Integration**: Connect to a currency/shop system

## Sound Asset IDs

The default config uses placeholder sound IDs. Replace with your own:

**Free Alternatives:**
- Search Roblox Library for "mystery box" or "loot box" sounds
- Use the Toolbox in Roblox Studio to find audio assets
- Create custom sounds using audio import

## Troubleshooting

### Box not responding to interaction
- Ensure the Part/Model is named exactly `MysteryBox`
- Check that PrimaryPart is set for Models
- Verify the server script is in ServerScriptService

### No visual effects
- Check LocalScript is in StarterPlayerScripts
- Verify ReplicatedStorage folder structure is correct
- Check Output for error messages

### Sounds not playing
- Confirm sound asset IDs are valid
- Check that sounds are published and public
- Verify volume settings in config

## License

Free to use in any Roblox project. Attribution appreciated but not required.
