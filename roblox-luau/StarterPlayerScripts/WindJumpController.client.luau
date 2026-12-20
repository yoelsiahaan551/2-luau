-- Dreamy Symmetrical Floaty Jump & Relaxed Soft-Landing Controller
-- Buoyant low-gravity feel BOTH going UP (~0.32g) and coming DOWN (~0.22g),
-- zero apex snag, calm launch, ~19.5 stud peak, and gentle touchdown!
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ws = game:GetService("Workspace")

local player = Players.LocalPlayer

local BASE_JUMP_HEIGHT = 6.2 -- Calm launch; with ~0.68 lift going up, reaches ~19.5 studs smoothly!

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function setupCharacter(char: Model)
	local hrp = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hrp or not hum then return end

	hum.UseJumpPower = false
	hum.JumpHeight = BASE_JUMP_HEIGHT

	local att = Instance.new("Attachment")
	att.Name = "SoftLandingAttachment"
	att.Parent = hrp

	-- Pure vertical dreamy float force (zero horizontal drift — 100% crisp WASD control)
	local vf = Instance.new("VectorForce")
	vf.Name = "SoftLandingForce"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Enabled = false
	vf.Parent = hrp

	local curLift = 0.68

	local conn: RBXScriptConnection?
	conn = RunService.Heartbeat:Connect(function(dt)
		if not char.Parent or hum.Health <= 0 then
			if conn then conn:Disconnect() end
			return
		end

		local state = hum:GetState()
		local isAirborne = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		if not isAirborne then
			curLift = 0.68 -- Pre-warmed at 0.68 so the very first frame of jump is immediately floaty!
			vf.Enabled = false
			vf.Force = Vector3.zero
			return
		end

		local mass = hrp.AssemblyMass
		local velY = hrp.AssemblyLinearVelocity.Y
		local grav = ws.Gravity

		-- Nearly symmetric dreamy buoyancy: 0.68 rising -> 0.73 apex -> 0.78 descending!
		-- Feels slow, graceful, and weightless both going UP and coming DOWN with zero snag!
		local blend = smoothstep(35.0, -14.0, velY)
		local targetLift = 0.68 + blend * 0.10

		-- Gentle air-drag cushion when jumping off steep Samosir slopes (keeps landing ~12 studs/s)
		if velY < -11.5 then
			local over = (-11.5 - velY)
			targetLift += math.min(0.55, over * 0.06)
		end

		local alpha = 1 - math.exp(-dt * 12.0)
		curLift += (targetLift - curLift) * alpha

		vf.Force = Vector3.new(0, mass * grav * curLift, 0)
		vf.Enabled = true
	end)
end

if player.Character then setupCharacter(player.Character) end
player.CharacterAdded:Connect(setupCharacter)
