-- Bersantai Sejenak — Vivid Slow Color-Shifting Bianglala LED Lights
-- Rich saturated Neon colors so every light, spoke, and rim stays unmistakably vibrant
-- against the golden sunset sky, smoothly gliding through colors at a calm, relaxing pace.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local lakeToba = Workspace:WaitForChild("LakeToba", 20)
local bianglala = lakeToba and lakeToba:WaitForChild("Bianglala", 20)
if not bianglala then return end

-- Saturated Neon palette tuned specifically so Roblox Bloom enhances color (NOT white-wash!)
local PALETTE: {Color3} = {
	Color3.fromRGB(0, 215, 255),   -- Electric Cyan Aqua
	Color3.fromRGB(165, 55, 255),  -- Deep Aurora Violet
	Color3.fromRGB(255, 42, 148),  -- Vivid Sakura Magenta
	Color3.fromRGB(255, 92, 48),   -- Warm Sunset Coral
	Color3.fromRGB(28, 235, 162),  -- Emerald Mint
	Color3.fromRGB(68, 128, 255),  -- Twilight Sapphire Blue
}
local N_PAL = #PALETTE

local function samplePalette(u: number): Color3
	local wrapped = (u % 1) * N_PAL
	local idx0 = math.floor(wrapped)
	local frac = wrapped - idx0
	frac = frac * frac * (3 - 2 * frac)
	local c0 = PALETTE[(idx0 % N_PAL) + 1]
	local c1 = PALETTE[((idx0 + 1) % N_PAL) + 1]
	return c0:Lerp(c1, frac)
end

type LightEntry = {
	part: BasePart,
	phase: number,
	pointLight: PointLight?,
}

local lights: {LightEntry} = {}

local function registerPart(inst: Instance)
	if inst:IsA("BasePart") and inst:GetAttribute("SlowColorLight") == true then
		local ph = inst:GetAttribute("LightPhase")
		local pl = inst:FindFirstChildOfClass("PointLight")
		table.insert(lights, {
			part = inst,
			phase = if type(ph) == "number" then ph else 0,
			pointLight = pl,
		})
	end
end

for _, d in ipairs(bianglala:GetDescendants()) do
	registerPart(d)
end
bianglala.DescendantAdded:Connect(registerPart)

-- Very slow, calming color drift (~32 seconds per full cycle, subtle smooth gradient across the wheel!)
local CYCLE_SPEED = 0.031
local SPATIAL_SPREAD = 0.35
local elapsed = 0
local accum = 0

RunService.RenderStepped:Connect(function(dt)
	elapsed += dt
	accum += dt
	if accum < 0.04 then return end
	accum = 0

	local basePhase = elapsed * CYCLE_SPEED
	for i = 1, #lights do
		local entry = lights[i]
		local p = entry.part
		if p.Parent then
			local col = samplePalette(basePhase + entry.phase * SPATIAL_SPREAD)
			p.Color = col
			if entry.pointLight then
				entry.pointLight.Color = col
			end
		end
	end
end)
