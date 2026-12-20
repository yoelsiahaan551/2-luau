-- Subtle Sunlit Highland Pollen Motes (white wind streak lines removed for clean vistas)
local RunService = game:GetService("RunService")
local ws = game:GetService("Workspace")

local emitterPart = Instance.new("Part")
emitterPart.Name = "ClientWindAtmosphereBox"
emitterPart.Size = Vector3.new(95, 24, 95)
emitterPart.Anchored = true
emitterPart.CanCollide, emitterPart.CanTouch, emitterPart.CanQuery = false, false, false
emitterPart.Transparency = 1
emitterPart.Parent = ws.CurrentCamera or ws

local pollen = Instance.new("ParticleEmitter")
pollen.Name = "GoldenMotes"
pollen.Rate = 16
pollen.Lifetime = NumberRange.new(3.5, 5.5)
pollen.Speed = NumberRange.new(1.5, 4.5)
pollen.SpreadAngle = Vector2.new(180, 180)
pollen.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.3, 0.10),
	NumberSequenceKeypoint.new(0.75, 0.08),
	NumberSequenceKeypoint.new(1, 0),
})
pollen.Color = ColorSequence.new(Color3.fromRGB(255, 240, 196), Color3.fromRGB(255, 250, 232))
pollen.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0.45),
	NumberSequenceKeypoint.new(0.75, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
pollen.LightEmission = 0.8
pollen.Drag = 1.5
pollen.WindAffectsDrag = true
pollen.Parent = emitterPart

RunService.RenderStepped:Connect(function()
	local cam = ws.CurrentCamera
	if not cam then return end
	local wind = ws.GlobalWind
	local wDir = (wind.Magnitude > 0.1) and wind.Unit or Vector3.new(1, 0, 0)
	emitterPart.CFrame = CFrame.new(cam.CFrame.Position - wDir * 14 + Vector3.new(0, 5, 0))
	pollen.Acceleration = wind * 0.35 + Vector3.new(0, 0.4, 0)
end)
