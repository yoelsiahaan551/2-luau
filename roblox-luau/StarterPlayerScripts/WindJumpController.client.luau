-- Natural Moderate Jump + Relaxed Soft-Landing Controller (Vertical Only — Zero Sideways Drift)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ws = game:GetService("Workspace")

local player = Players.LocalPlayer

local JUMP_HEIGHT = 9.5       -- Natural comfortable jump height (not too high!)
local MAX_SOFT_FALL = -11.5   -- Relaxed, gentle landing speed even off steep Samosir hills

local function setupCharacter(char: Model)
	local hrp = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hrp or not hum then return end

	hum.UseJumpPower = false
	hum.JumpHeight = JUMP_HEIGHT

	local att = Instance.new("Attachment")
	att.Name = "SoftLandingAttachment"
	att.Parent = hrp

	-- Pure vertical soft-landing air cushion (zero horizontal push — 100% player WASD control)
	local vf = Instance.new("VectorForce")
	vf.Name = "SoftLandingForce"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Enabled = false
	vf.Parent = hrp

	local conn: RBXScriptConnection?
	conn = RunService.Heartbeat:Connect(function()
		if not char.Parent or hum.Health <= 0 then
			if conn then conn:Disconnect() end
			return
		end

		local state = hum:GetState()
		local isAirborne = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		if not isAirborne then
			vf.Enabled = false
			vf.Force = Vector3.zero
			return
		end

		local mass = hrp.AssemblyMass
		local vel = hrp.AssemblyLinearVelocity
		local grav = ws.Gravity

		if vel.Y >= 0 then
			-- Clean natural jump arc without launching too high
			vf.Force = Vector3.new(0, mass * grav * 0.10, 0)
		else
			-- Smooth, relaxed cushioned descent for a gentle landing!
			local excessFall = math.max(0, MAX_SOFT_FALL - vel.Y)
			local liftRatio = math.clamp(0.82 + excessFall * 0.22, 0.82, 1.55)
			vf.Force = Vector3.new(0, mass * grav * liftRatio, 0)
		end
		vf.Enabled = true
	end)
end

if player.Character then setupCharacter(player.Character) end
player.CharacterAdded:Connect(setupCharacter)
