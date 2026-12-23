-- Dreamy Symmetrical Floaty Jump, Anti-Salto Default Roblox Pose & Japanese Clear Umbrella Glide
-- Keeps 100% standard default Roblox Jump & Fall animations at Core priority (so ToolNoneAnim keeps the umbrella steady!)
-- while blocking any custom avatar bundle somersault / salto / flip jump animations.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ws = game:GetService("Workspace")

local player = Players.LocalPlayer

local NORMAL_JUMP_HEIGHT   = 6.2
local UMBRELLA_JUMP_HEIGHT = 7.7

-- Standard default Roblox Jump & Fall animation IDs (100% classic Roblox pose, ZERO salto!)
local DEFAULT_R15_JUMP = "rbxassetid://507765000"
local DEFAULT_R15_FALL = "rbxassetid://507767968"
local DEFAULT_R6_JUMP  = "rbxassetid://125750702"
local DEFAULT_R6_FALL  = "rbxassetid://180436148"

local function isAllowedAirTrack(track: AnimationTrack, jTrack: AnimationTrack?, fTrack: AnimationTrack?): boolean
	if track == jTrack or track == fTrack then return true end
	local anim = track.Animation
	local aid = if anim then anim.AnimationId else ""
	local nm = string.lower(track.Name .. " " .. (if anim then anim.Name else ""))
	-- Always keep Roblox Tool-hold animation (ToolNoneAnim) so umbrella arm stays upright!
	if string.find(nm, "tool") or string.find(aid, "507768375") or string.find(aid, "182393478") then
		return true
	end
	-- Keep standard default Roblox jump/fall IDs if Animate plays them natively
	if string.find(aid, "507765000") or string.find(aid, "507767968")
		or string.find(aid, "125750702") or string.find(aid, "180436148") then
		return true
	end
	return false
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function isHoldingUmbrella(char: Model): boolean
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Tool") and ((ch.Name == "Payung" or ch.Name == "PayungBening") or ch:GetAttribute("IsUmbrella") == true) then
			return true
		end
	end
	return false
end

local function setupCharacter(char: Model)
	local hrp = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hrp or not hum then return end

	hum.UseJumpPower = false
	hum.JumpHeight = NORMAL_JUMP_HEIGHT

	-- Prevent ragdoll / tumble / flip states
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

	local isR15 = (hum.RigType == Enum.HumanoidRigType.R15)
	local jumpId = if isR15 then DEFAULT_R15_JUMP else DEFAULT_R6_JUMP
	local fallId = if isR15 then DEFAULT_R15_FALL else DEFAULT_R6_FALL

	-- Replace Animate's jump & fall folders with standard default Roblox Jump/Fall (removes avatar salto bundle!)
	task.spawn(function()
		local animate = char:WaitForChild("Animate", 8)
		if not animate then return end
		local jf = animate:FindFirstChild("jump")
		if jf then
			for _, a in ipairs(jf:GetChildren()) do if a:IsA("Animation") then a.AnimationId = jumpId end end
		end
		local ff = animate:FindFirstChild("fall")
		if ff then
			for _, a in ipairs(ff:GetChildren()) do if a:IsA("Animation") then a.AnimationId = fallId end end
		end
	end)

	-- Preload standard default Roblox Jump & Fall at CORE priority (exact default Roblox priority so ToolNoneAnim stays steady!)
	local animator = hum:WaitForChild("Animator", 8) :: Animator?
	local defaultJumpTrack: AnimationTrack? = nil
	local defaultFallTrack: AnimationTrack? = nil
	if animator then
		local ja = Instance.new("Animation")
		ja.AnimationId = jumpId
		local fa = Instance.new("Animation")
		fa.AnimationId = fallId
		defaultJumpTrack = animator:LoadAnimation(ja)
		defaultFallTrack = animator:LoadAnimation(fa)
		if defaultJumpTrack then defaultJumpTrack.Priority = Enum.AnimationPriority.Core end
		if defaultFallTrack then defaultFallTrack.Priority = Enum.AnimationPriority.Core end
	end

	local att = Instance.new("Attachment")
	att.Name = "SoftLandingAttachment"
	att.Parent = hrp

	-- Pure vertical buoyancy / umbrella float glide (zero sideways wind drift)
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

		local hasUmbrella = isHoldingUmbrella(char)
		local desiredJumpH = if hasUmbrella then UMBRELLA_JUMP_HEIGHT else NORMAL_JUMP_HEIGHT
		if math.abs(hum.JumpHeight - desiredJumpH) > 0.01 then
			hum.JumpHeight = desiredJumpH
		end

		local state = hum:GetState()
		local isAirborne = (state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall)
		if not isAirborne then
			curLift = if hasUmbrella then 0.725 else 0.68
			vf.Enabled = false
			vf.Force = Vector3.zero
			if defaultJumpTrack and defaultJumpTrack.IsPlaying then defaultJumpTrack:Stop(0.10) end
			if defaultFallTrack and defaultFallTrack.IsPlaying then defaultFallTrack:Stop(0.10) end
			return
		end

		local velY = hrp.AssemblyLinearVelocity.Y

		-- 1. Anti-Salto: Stop any custom avatar bundle salto/flip track; play standard default Roblox Jump/Fall at Core priority!
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
				if not isAllowedAirTrack(tr, defaultJumpTrack, defaultFallTrack) then
					tr:Stop(0)
				end
			end
			if velY > 2.0 then
				if defaultFallTrack and defaultFallTrack.IsPlaying then defaultFallTrack:Stop(0.08) end
				if defaultJumpTrack and not defaultJumpTrack.IsPlaying then defaultJumpTrack:Play(0.06) end
			else
				if defaultJumpTrack and defaultJumpTrack.IsPlaying then defaultJumpTrack:Stop(0.10) end
				if defaultFallTrack and not defaultFallTrack.IsPlaying then defaultFallTrack:Play(0.10) end
			end
		end

		-- 2. Keep HumanoidRootPart strictly upright (zero pitch/roll salto tumble)
		local av = hrp.AssemblyAngularVelocity
		if math.abs(av.X) > 0.05 or math.abs(av.Z) > 0.05 then
			hrp.AssemblyAngularVelocity = Vector3.new(0, math.clamp(av.Y, -6, 6), 0)
		end

		-- 3. Smooth vertical buoyancy / umbrella float glide
		local mass = hrp.AssemblyMass
		local grav = ws.Gravity

		local targetLift: number
		if hasUmbrella then
			local blend = smoothstep(32.0, -8.0, velY)
			targetLift = 0.725 + blend * 0.15
			if velY < -6.0 then
				local over = (-6.0 - velY)
				targetLift += math.min(0.65, over * 0.095)
			end
		else
			local blend = smoothstep(35.0, -14.0, velY)
			targetLift = 0.68 + blend * 0.10
			if velY < -11.5 then
				local over = (-11.5 - velY)
				targetLift += math.min(0.55, over * 0.06)
			end
		end

		local alpha = 1 - math.exp(-dt * 12.0)
		curLift += (targetLift - curLift) * alpha

		vf.Force = Vector3.new(0, mass * grav * curLift, 0)
		vf.Enabled = true
	end)
end

if player.Character then setupCharacter(player.Character) end
player.CharacterAdded:Connect(setupCharacter)
