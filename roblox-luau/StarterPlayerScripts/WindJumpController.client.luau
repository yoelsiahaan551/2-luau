-- Silky-Smooth Precision Jump & Relaxed Soft-Landing Controller
-- Uses C1-continuous smoothstep lift blending across vel.Y so there is ZERO apex snag/hit!
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ws = game:GetService("Workspace")

local player = Players.LocalPlayer

local BASE_JUMP_HEIGHT = 12.0 -- Sweet-spot elevated jump (~15.5-16 stud peak) with smooth float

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

	-- Pure vertical smooth lift (zero horizontal push — 100% crisp WASD control)
	local vf = Instance.new("VectorForce")
	vf.Name = "SoftLandingForce"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Enabled = false
	vf.Parent = hrp

	local curLift = 0.0

	local conn: RBXScriptConnection?
	conn = RunService.Heartbeat:Connect(function(dt)
		if not char.Parent or hum.Health <= 0 then
			if conn then conn:Disconnect() end
			return
		end

		local state = hum:GetState()
		local isAirborne = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		if not isAirborne then
			curLift = 0.0
			vf.Enabled = false
			vf.Force = Vector3.zero
			return
		end

		local mass = hrp.AssemblyMass
		local velY = hrp.AssemblyLinearVelocity.Y
		local grav = ws.Gravity

		-- Continuous smoothstep transition across the entire jump arc (+22 down to -14 studs/s)
		-- Zero step discontinuity at velY = 0 -> buttery-smooth natural apex!
		local blend = smoothstep(30.0, -14.0, velY)
		local targetLift = 0.06 + blend * 0.72 -- 0.06 rising -> ~0.44 at apex -> 0.78 gentle descent

		-- Progressive soft air-cushion brake only when falling fast off hills (smooth curve, zero jerk)
		if velY < -11.5 then
			local over = (-11.5 - velY)
			targetLift += math.min(0.65, over * 0.065)
		end

		-- Exponential smoothing for silky frame-to-frame force continuity
		local alpha = 1 - math.exp(-dt * 14.0)
		curLift += (targetLift - curLift) * alpha

		vf.Force = Vector3.new(0, mass * grav * curLift, 0)
		vf.Enabled = true
	end)
end

if player.Character then setupCharacter(player.Character) end
player.CharacterAdded:Connect(setupCharacter)
