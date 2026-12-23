-- Cozy Lake Toba Fishing Controller ("Pancingan") — Fish It Style Hold, Whip-Cast & Hook-Set Yank!
-- Pure instinct fishing (no bottom hint text) + server-awarded 3D holdable Fish items in Backpack!
-- Supports BOTH Roblox 2026 AnimationConstraint AND classic Motor6D via RunService.Stepped .Transform!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local remotes = lakeTobaRS and lakeTobaRS:WaitForChild("FishingRemotes", 15)
if not remotes then return end

local RequestCatchFish: RemoteEvent = remotes:WaitForChild("RequestCatchFish")
local FishCaughtResult: RemoteEvent = remotes:WaitForChild("FishCaughtResult")

-- Clean Frosted-Slate Catch Toast (ONLY shows briefly when you catch a fish!)
local BG_DARK    = Color3.fromRGB(22, 24, 32)
local SKY_AQUA   = Color3.fromRGB(125, 211, 252)
local TEXT_MAIN  = Color3.fromRGB(248, 250, 255)
local TEXT_MUTED = Color3.fromRGB(178, 188, 206)

local gui = Instance.new("ScreenGui")
gui.Name = "LakeTobaFishingGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local function addCorner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function addStroke(p: Instance, col: Color3, thick: number, tr: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.Transparency = tr or 0.35
	s.Parent = p
	return s
end

local catchCard = Instance.new("Frame")
catchCard.Name = "CatchCard"
catchCard.AnchorPoint = Vector2.new(0.5, 0)
catchCard.Position = UDim2.new(0.5, 0, 0, -84)
catchCard.Size = UDim2.fromOffset(370, 66)
catchCard.BackgroundColor3 = BG_DARK
catchCard.BackgroundTransparency = 0.08
catchCard.Visible = false
catchCard.Parent = gui
addCorner(catchCard, 16)
local catchStroke = addStroke(catchCard, SKY_AQUA, 1.6, 0.25)

local catchTitle = Instance.new("TextLabel")
catchTitle.Position = UDim2.fromOffset(16, 10)
catchTitle.Size = UDim2.new(1, -32, 0, 22)
catchTitle.BackgroundTransparency = 1
catchTitle.Font = Enum.Font.GothamBold
catchTitle.Text = ""
catchTitle.TextColor3 = TEXT_MAIN
catchTitle.TextSize = 15
catchTitle.TextXAlignment = Enum.TextXAlignment.Left
catchTitle.Parent = catchCard

local catchSub = Instance.new("TextLabel")
catchSub.Position = UDim2.fromOffset(16, 35)
catchSub.Size = UDim2.new(1, -32, 0, 18)
catchSub.BackgroundTransparency = 1
catchSub.Font = Enum.Font.GothamSemibold
catchSub.Text = ""
catchSub.TextColor3 = TEXT_MUTED
catchSub.TextSize = 12
catchSub.TextXAlignment = Enum.TextXAlignment.Left
catchSub.Parent = catchCard

local catchSerial = 0
local function showCatchBanner(data: any)
	catchSerial += 1
	local mySerial = catchSerial
	local col = if typeof(data.rarityColor) == "Color3" then data.rarityColor else SKY_AQUA
	catchTitle.Text = string.format("Dapat %s! (%.1f kg)", tostring(data.name), tonumber(data.kg) or 0)
	catchTitle.TextColor3 = col
	catchSub.Text = string.format("%s  •  Masuk ke item (%s)", tostring(data.rarity), tostring(data.toolName))
	catchStroke.Color = col
	catchCard.Visible = true
	catchCard.Position = UDim2.new(0.5, 0, 0, -76)
	TweenService:Create(catchCard, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 18),
	}):Play()

	task.delay(4.2, function()
		if catchSerial ~= mySerial then return end
		local tw = TweenService:Create(catchCard, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -76),
		})
		tw:Play()
		tw.Completed:Wait()
		if catchSerial == mySerial then catchCard.Visible = false end
	end)
end

-- =====================================================================
-- WATER DETECTION, SPLASH RIPPLES & LEAPING 3D FISH ARC VFX
-- =====================================================================
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }
rayParams.IgnoreWater = false

local function findLakeWaterTarget(hrp: BasePart): Vector3?
	local cam = Workspace.CurrentCamera
	local look = if cam then Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then look = Vector3.new(-1, 0, 0) else look = look.Unit end

	local p = hrp.Position
	local tryDists = { 26, 34, 18, 42, 13, 50 }
	local tryAngles = { 0, math.rad(14), math.rad(-14) }
	for _, ang in ipairs(tryAngles) do
		local ca, sa = math.cos(ang), math.sin(ang)
		local dir = Vector3.new(look.X * ca - look.Z * sa, 0, look.X * sa + look.Z * ca)
		for _, dist in ipairs(tryDists) do
			local tx = p.X + dir.X * dist
			local tz = p.Z + dir.Z * dist
			local res = Workspace:Raycast(Vector3.new(tx, p.Y + 40, tz), Vector3.new(0, -120, 0), rayParams)
			if res and res.Material == Enum.Material.Water then
				return Vector3.new(res.Position.X, res.Position.Y, res.Position.Z)
			end
		end
	end
	return nil
end

local function spawnSplashRipple(pos: Vector3, big: boolean?)
	local ring = Instance.new("Part")
	ring.Name = "FishingRipple"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.05, 0.9, 0.9)
	ring.Color = Color3.fromRGB(236, 246, 255)
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.32
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(pos.X, pos.Y + 0.06, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local endDiam = if big then 6.2 else 3.4
	local dur = if big then 0.85 else 0.65
	TweenService:Create(ring, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.03, endDiam, endDiam),
		Transparency = 1,
	}):Play()

	if big then
		local spray = Instance.new("ParticleEmitter")
		spray.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(1, 0.04) })
		spray.Lifetime = NumberRange.new(0.45, 0.85)
		spray.Speed = NumberRange.new(6, 13)
		spray.SpreadAngle = Vector2.new(52, 52)
		spray.Acceleration = Vector3.new(0, -24, 0)
		spray.Rate = 0
		spray.Parent = ring
		spray:Emit(24)
	end

	task.delay(dur + 0.4, function()
		if ring.Parent then ring:Destroy() end
	end)
end

local function spawnLeapingFishArc(bodyCol: Color3, finCol: Color3, sc: number, startPos: Vector3, endPos: Vector3)
	local m = Instance.new("Model")
	m.Name = "LeapingFishVFX"

	local body = Instance.new("Part")
	body.Size = Vector3.new(0.52 * sc, 0.80 * sc, 1.85 * sc)
	body.Color = bodyCol
	body.Material = Enum.Material.SmoothPlastic
	body.Reflectance = 0.22
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CastShadow = false
	body.Parent = m
	local bm = Instance.new("SpecialMesh"); bm.MeshType = Enum.MeshType.Sphere; bm.Parent = body

	local tail = Instance.new("WedgePart")
	tail.Size = Vector3.new(0.09 * sc, 0.65 * sc, 0.65 * sc)
	tail.Color = finCol
	tail.Material = Enum.Material.SmoothPlastic
	tail.Anchored = true
	tail.CanCollide = false
	tail.CanQuery = false
	tail.CastShadow = false
	tail.Parent = m

	m.Parent = Workspace

	task.spawn(function()
		local dur = 0.72
		local t0 = os.clock()
		local apexH = math.max(startPos.Y, endPos.Y) + 7.2
		while true do
			local u = math.clamp((os.clock() - t0) / dur, 0, 1)
			local pos = startPos:Lerp(endPos, u)
			local arcY = 4 * u * (1 - u) * (apexH - (startPos.Y * (1 - u) + endPos.Y * u))
			local curPos = Vector3.new(pos.X, pos.Y + arcY, pos.Z)
			local nextU = math.min(1, u + 0.05)
			local nPos = startPos:Lerp(endPos, nextU)
			local nArcY = 4 * nextU * (1 - nextU) * (apexH - (startPos.Y * (1 - nextU) + endPos.Y * nextU))
			local lookPt = Vector3.new(nPos.X, nPos.Y + nArcY, nPos.Z)
			local wiggle = math.sin(u * 26) * math.rad(16)

			local cf = if (lookPt - curPos).Magnitude > 0.01 then CFrame.lookAt(curPos, lookPt) else CFrame.new(curPos)
			cf = cf * CFrame.Angles(0, wiggle, 0)
			body.CFrame = cf
			tail.CFrame = cf * CFrame.new(0, 0, 0.96 * sc) * CFrame.Angles(0, math.rad(180), 0)

			if u >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		m:Destroy()
	end)
end

FishCaughtResult.OnClientEvent:Connect(function(data: any)
	if type(data) ~= "table" then return end
	showCatchBanner(data)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and typeof(data.waterPos) == "Vector3" then
		spawnSplashRipple(data.waterPos, true)
		spawnLeapingFishArc(
			if typeof(data.bodyColor) == "Color3" then data.bodyColor else Color3.fromRGB(242, 138, 64),
			if typeof(data.finColor) == "Color3" then data.finColor else Color3.fromRGB(255, 186, 98),
			tonumber(data.scale) or 1.0,
			data.waterPos,
			hrp.Position + Vector3.new(0, 1.5, 0)
		)
	end
end)

-- =====================================================================
-- FISH IT PROCEDURAL POSE & CAST ANIMATION + FISHING STATE MACHINE
-- =====================================================================
local state = "idle" -- "idle" | "windup" | "casting" | "waiting" | "biting"
local activeTool: Tool? = nil
local activeChar: Model? = nil
local tipAttRef: Attachment? = nil

local joints: { [string]: any } = {}
local isR15 = true
local poseBlend = 0.0
local castAnimTimer = -1.0
local yankAnimTimer = -1.0

local sessionFolder: Folder? = nil
local bobberCore: BasePart? = nil
local bobberPartsRel: { { part: BasePart, rel: CFrame } } = {}
local bobberAttRef: Attachment? = nil
local lineBeam: Beam? = nil

local castStartPos = Vector3.zero
local waterPos = Vector3.zero
local stateStartTime = 0
local biteTriggerTime = 0
local biteDeadline = 0
local lastRippleTime = 0
local animTime = 0

local activateConn: RBXScriptConnection? = nil
local renderConn: RBXScriptConnection? = nil
local stepConn: RBXScriptConnection? = nil

local function cacheCharJoints(char: Model)
	table.clear(joints)
	local hum = char:FindFirstChildOfClass("Humanoid")
	isR15 = not hum or (hum.RigType == Enum.HumanoidRigType.R15)

	local function grab(key: string, partName: string, jointName: string)
		local p = char:FindFirstChild(partName)
		if not p then return end
		local j = p:FindFirstChild(jointName)
		if j and (j:IsA("AnimationConstraint") or j:IsA("Motor6D")) then
			joints[key] = j
		end
	end

	if isR15 then
		grab("Waist", "UpperTorso", "Waist")
		grab("RightShoulder", "RightUpperArm", "RightShoulder")
		grab("RightElbow", "RightLowerArm", "RightElbow")
		grab("RightWrist", "RightHand", "RightWrist")
		grab("LeftShoulder", "LeftUpperArm", "LeftShoulder")
		grab("LeftElbow", "LeftLowerArm", "LeftElbow")
	else
		grab("RightShoulder", "Torso", "Right Shoulder")
		grab("LeftShoulder", "Torso", "Left Shoulder")
	end
end

local function blendJoint(key: string, targetCF: CFrame, alpha: number)
	local j = joints[key]
	if not j or not j.Parent then return end
	local cur = j.Transform
	if cur.X ~= cur.X or cur.Y ~= cur.Y or cur.Z ~= cur.Z then
		j.Transform = targetCF
	else
		j.Transform = cur:Lerp(targetCF, alpha)
	end
end

local function easeOutCubic(x: number): number
	local t = math.clamp(x, 0, 1)
	return 1 - (1 - t) ^ 3
end

local function easeInOutQuad(x: number): number
	local t = math.clamp(x, 0, 1)
	return if t < 0.5 then 2 * t * t else 1 - ((-2 * t + 2) ^ 2) / 2
end

local function clearLineAndBobber()
	if lineBeam then lineBeam:Destroy() lineBeam = nil end
	if sessionFolder then sessionFolder:Destroy() sessionFolder = nil end
	bobberCore = nil
	table.clear(bobberPartsRel)
	bobberAttRef = nil
	state = "idle"
end

local function fullCleanup()
	clearLineAndBobber()
	if renderConn then renderConn:Disconnect() renderConn = nil end
	if stepConn then stepConn:Disconnect() stepConn = nil end
	if activateConn then activateConn:Disconnect() activateConn = nil end
	activeTool = nil
	activeChar = nil
	tipAttRef = nil
	poseBlend = 0
	castAnimTimer = -1
	yankAnimTimer = -1
	table.clear(joints)
end

local function buildBobberAndLine(startPos: Vector3)
	if lineBeam then lineBeam:Destroy() lineBeam = nil end
	if sessionFolder then sessionFolder:Destroy() sessionFolder = nil end
	bobberCore = nil
	table.clear(bobberPartsRel)
	bobberAttRef = nil

	local folder = Instance.new("Folder")
	folder.Name = "ClientFishingRig_" .. player.UserId
	folder.Parent = Workspace
	sessionFolder = folder

	local core = Instance.new("Part")
	core.Name = "BobberCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(0.62, 0.62, 0.62)
	core.Color = Color3.fromRGB(246, 248, 252)
	core.Material = Enum.Material.SmoothPlastic
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CastShadow = false
	core.CFrame = CFrame.new(startPos)
	core.Parent = folder
	bobberCore = core

	local function addSub(name, shape, size, relCF, col, mat)
		local p = Instance.new("Part")
		p.Name = name
		if shape then p.Shape = shape end
		p.Size = size
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = core.CFrame * relCF
		p.Parent = folder
		table.insert(bobberPartsRel, { part = p, rel = relCF })
		return p
	end

	local cylY = CFrame.Angles(0, 0, math.rad(90))
	addSub("BobberRedTop", Enum.PartType.Ball, Vector3.new(0.64, 0.44, 0.64), CFrame.new(0, 0.16, 0), Color3.fromRGB(242, 86, 98), Enum.Material.SmoothPlastic)
	addSub("BobberAntenna", Enum.PartType.Cylinder, Vector3.new(0.76, 0.085, 0.085), CFrame.new(0, 0.58, 0) * cylY, Color3.fromRGB(255, 118, 128), Enum.Material.Neon)
	addSub("BobberKeel", Enum.PartType.Cylinder, Vector3.new(0.38, 0.055, 0.055), CFrame.new(0, -0.38, 0) * cylY, Color3.fromRGB(38, 42, 52), Enum.Material.Metal)

	local bAtt = Instance.new("Attachment")
	bAtt.Name = "BobberLineAttachment"
	bAtt.Position = Vector3.new(0, 0.88, 0)
	bAtt.Parent = core
	bobberAttRef = bAtt

	if tipAttRef then
		local beam = Instance.new("Beam")
		beam.Name = "FishingLineBeam"
		beam.Attachment0 = tipAttRef
		beam.Attachment1 = bAtt
		beam.Width0 = 0.042
		beam.Width1 = 0.036
		beam.Segments = 22
		beam.FaceCamera = true
		beam.LightEmission = 0.28
		beam.LightInfluence = 0.7
		beam.Color = ColorSequence.new(Color3.fromRGB(238, 246, 255))
		beam.Transparency = NumberSequence.new(0.16)
		beam.Parent = folder
		lineBeam = beam
	end
end

local function updateBobberPose(cf: CFrame)
	if not bobberCore then return end
	bobberCore.CFrame = cf
	for i = 1, #bobberPartsRel do
		local rec = bobberPartsRel[i]
		rec.part.CFrame = cf * rec.rel
	end
end

local function onEquipRod(tool: Tool, char: Model)
	fullCleanup()
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local tipNode = tool:FindFirstChild("RodTipNode")
	local tipAtt = tipNode and tipNode:FindFirstChild("RodTipAttachment") :: Attachment?
	if not hrp or not tipAtt then return end

	activeTool = tool
	activeChar = char
	tipAttRef = tipAtt
	cacheCharJoints(char)
	state = "idle"
	poseBlend = 0.0
	castAnimTimer = -1.0
	yankAnimTimer = -1.0

	activateConn = tool.Activated:Connect(function()
		if not activeChar or not hrp.Parent then return end

		if state == "idle" then
			local target = findLakeWaterTarget(hrp)
			if not target then return end
			waterPos = target
			state = "windup"
			stateStartTime = os.clock()
			castAnimTimer = 0.0

		elseif state == "waiting" then
			spawnSplashRipple(waterPos, false)
			clearLineAndBobber()
			yankAnimTimer = 0.0

		elseif state == "biting" then
			local caughtAt = waterPos
			clearLineAndBobber()
			yankAnimTimer = 0.0
			RequestCatchFish:FireServer(caughtAt)
		end
	end)

	renderConn = RunService.RenderStepped:Connect(function(dt)
		local cdt = math.min(dt, 0.05)
		animTime += cdt
		if not activeTool or activeTool.Parent ~= char or not hrp.Parent then
			fullCleanup()
			return
		end

		poseBlend = math.min(1, poseBlend + cdt * 7.5)
		if castAnimTimer >= 0 then
			castAnimTimer += cdt
			if castAnimTimer > 0.78 then castAnimTimer = -1.0 end
		end
		if yankAnimTimer >= 0 then
			yankAnimTimer += cdt
			if yankAnimTimer > 0.65 then yankAnimTimer = -1.0 end
		end

		local now = os.clock()

		-- Launch bobber right at the snappy forward whip flick (t = 0.25s!)
		if state == "windup" then
			if now - stateStartTime >= 0.25 then
				castStartPos = tipAttRef.WorldPosition
				buildBobberAndLine(castStartPos)
				state = "casting"
				stateStartTime = now
			end
			return
		end

		if state == "idle" or not bobberCore or not tipAttRef or not bobberAttRef then return end

		local tipPos = tipAttRef.WorldPosition
		if (hrp.Position - waterPos).Magnitude > 68 then
			clearLineAndBobber()
			return
		end

		local bobPos = waterPos
		local sagFactor = 0.75

		if state == "casting" then
			local u = math.clamp((now - stateStartTime) / 0.52, 0, 1)
			local flat = castStartPos:Lerp(waterPos, u)
			local arcH = math.max(castStartPos.Y, waterPos.Y) + 7.2
			local y = flat.Y + 4 * u * (1 - u) * (arcH - flat.Y)
			bobPos = Vector3.new(flat.X, y, flat.Z)
			updateBobberPose(CFrame.new(bobPos) * CFrame.Angles(math.rad(-28 * (1 - u)), 0, 0))
			sagFactor = 0.22

			if u >= 1 then
				spawnSplashRipple(waterPos, true)
				state = "waiting"
				stateStartTime = now
				lastRippleTime = now
				biteTriggerTime = now + (3.2 + math.random() * 4.8)
			end

		elseif state == "waiting" then
			local waveY = math.sin(animTime * 2.8) * 0.11 + math.cos(animTime * 1.7) * 0.06
			local tiltX = math.sin(animTime * 2.1) * math.rad(7)
			local tiltZ = math.cos(animTime * 2.5) * math.rad(7)
			bobPos = Vector3.new(waterPos.X, waterPos.Y + waveY, waterPos.Z)
			updateBobberPose(CFrame.new(bobPos) * CFrame.Angles(tiltX, animTime * 0.2, tiltZ))
			sagFactor = 0.85

			if now - lastRippleTime >= 1.9 then
				lastRippleTime = now
				spawnSplashRipple(waterPos, false)
			end

			if now >= biteTriggerTime then
				state = "biting"
				biteDeadline = now + 3.0
				lastRippleTime = now
				spawnSplashRipple(waterPos, true)
			end

		elseif state == "biting" then
			local thrashX = math.sin(animTime * 26) * 0.24
			local thrashZ = math.cos(animTime * 22) * 0.24
			local dunkY = -0.48 + math.sin(animTime * 20) * 0.18
			bobPos = Vector3.new(waterPos.X + thrashX, waterPos.Y + dunkY, waterPos.Z + thrashZ)
			updateBobberPose(CFrame.new(bobPos) * CFrame.Angles(math.rad(24), animTime * 3.0, math.rad(14)))
			sagFactor = 0.08

			if now - lastRippleTime >= 0.34 then
				lastRippleTime = now
				spawnSplashRipple(bobPos, true)
			end

			if now >= biteDeadline then
				state = "waiting"
				biteTriggerTime = now + (3.0 + math.random() * 4.2)
			end
		end

		if lineBeam then
			local strVec = bobberAttRef.WorldPosition - tipPos
			local strLen = strVec.Magnitude
			local strDir = if strLen > 0.05 then (strVec / strLen) else Vector3.new(0, -1, 0)
			local drop = 0.35 * sagFactor
			tipAttRef.WorldAxis = (strDir - Vector3.new(0, drop, 0)).Unit
			bobberAttRef.WorldAxis = (strDir + Vector3.new(0, drop * 1.1, 0)).Unit
			local curveMag = strLen * 0.22 * sagFactor
			lineBeam.CurveSize0 = curveMag
			lineBeam.CurveSize1 = -curveMag
		end
	end)

	-- Stepped: authentic Fish It two-handed holding stance + over-the-shoulder whip-cast + hook-set yank!
	stepConn = RunService.Stepped:Connect(function()
		if not activeTool or activeTool.Parent ~= char or not activeChar then return end
		if next(joints) == nil then cacheCharJoints(char) end
		if poseBlend <= 0.001 then return end

		local b = poseBlend * poseBlend * (3 - 2 * poseBlend)
		local breathe = math.sin(animTime * 1.9)

		-- Fish It relaxed two-handed angler stance:
		--  Right hand grips cork rod angled upward-forward; Left hand rests across at the spinning reel!
		local rShPitch  = 38 + breathe * 1.8
		local rShYaw    = 16
		local rShRoll   = -10
		local rElbBend  = 44
		local rWriPitch = 10

		local lShPitch  = 44 + breathe * 1.4
		local lShYaw    = -34
		local lShRoll   = 12
		local lElbBend  = 48

		local waistPitch = 4
		local waistYaw   = 8

		if state == "biting" then
			local tug = math.sin(animTime * 22)
			rShPitch = 56 + tug * 7
			rElbBend = 34
			waistPitch = -6 + tug * 2
			lShPitch = 54 + math.sin(animTime * 14) * 5
			lElbBend = 60 + math.cos(animTime * 14) * 6
		end

		if castAnimTimer >= 0 then
			local t = castAnimTimer
			if t < 0.22 then
				-- Phase 1: Over-the-shoulder backswing wind-up!
				local u = easeInOutQuad(t / 0.22)
				rShPitch   = 42 + u * 116
				rShYaw     = 16 - u * 26
				rShRoll    = -10 + u * 26
				rElbBend   = 44 + u * 24
				rWriPitch  = 10 - u * 26
				lShPitch   = 44 - u * 28
				lShYaw     = -34 + u * 34
				lShRoll    = 12 - u * 28
				lElbBend   = 48 - u * 26
				waistPitch = 4 - u * 14
				waistYaw   = 8 - u * 26
			elseif t < 0.42 then
				-- Phase 2: Fast snappy forward whip-cast!
				local u = easeOutCubic((t - 0.22) / 0.20)
				rShPitch   = 158 - u * 100
				rShYaw     = -10 + u * 26
				rShRoll    = 16 - u * 26
				rElbBend   = 68 - u * 42
				rWriPitch  = -16 + u * 38
				lShPitch   = 16 + u * 22
				lShYaw     = 0 - u * 24
				lShRoll    = -16 + u * 22
				lElbBend   = 22 + u * 20
				waistPitch = -10 + u * 18
				waistYaw   = -18 + u * 32
			else
				-- Phase 3: Smooth settle back into two-handed Fish It waiting stance!
				local u = easeInOutQuad((t - 0.42) / 0.36)
				rShPitch   = 58 + (38 - 58) * u
				rShYaw     = 16
				rShRoll    = -10
				rElbBend   = 26 + (44 - 26) * u
				rWriPitch  = 22 + (10 - 22) * u
				lShPitch   = 38 + (44 - 38) * u
				lShYaw     = -24 + (-34 - (-24)) * u
				lShRoll    = 6 + (12 - 6) * u
				lElbBend   = 42 + (48 - 42) * u
				waistPitch = 8 + (4 - 8) * u
				waistYaw   = 14 + (8 - 14) * u
			end
		elseif yankAnimTimer >= 0 then
			-- Snappy upward Fish It Hook-Set Yank + reel crank!
			local t = yankAnimTimer
			if t < 0.22 then
				local u = easeOutCubic(t / 0.22)
				rShPitch   = 48 + u * 78
				rElbBend   = 42 - u * 16
				rWriPitch  = 14 - u * 22
				waistPitch = 4 - u * 16
				waistYaw   = 8 - u * 14
				lShPitch   = 52 + math.sin(t * 36) * 8
				lElbBend   = 58 + math.cos(t * 36) * 10
			else
				local u = easeInOutQuad((t - 0.22) / 0.43)
				rShPitch   = 126 + (42 - 126) * u
				rElbBend   = 26 + (42 - 26) * u
				rWriPitch  = -8 + (14 - (-8)) * u
				waistPitch = -12 + (4 - (-12)) * u
				waistYaw   = -6 + (8 - (-6)) * u
				lShPitch   = 52 + (48 - 52) * u
				lElbBend   = 58 + (56 - 58) * u
			end
		end

		if isR15 then
			blendJoint("Waist",         CFrame.Angles(math.rad(waistPitch), math.rad(waistYaw), 0), b)
			blendJoint("RightShoulder", CFrame.Angles(math.rad(rShPitch), math.rad(rShYaw), math.rad(rShRoll)), b)
			blendJoint("RightElbow",    CFrame.Angles(math.rad(rElbBend), 0, 0), b)
			blendJoint("RightWrist",    CFrame.Angles(math.rad(rWriPitch), 0, 0), b)
			blendJoint("LeftShoulder",  CFrame.Angles(math.rad(lShPitch), math.rad(lShYaw), math.rad(lShRoll)), b)
			blendJoint("LeftElbow",     CFrame.Angles(math.rad(lElbBend), 0, 0), b)
		else
			blendJoint("RightShoulder", CFrame.Angles(0, 0, math.rad(rShPitch)), b)
			blendJoint("LeftShoulder",  CFrame.Angles(0, math.rad(20), math.rad(-lShPitch * 0.7)), b)
		end
	end)
end

local function isFishingRod(inst: Instance): boolean
	return inst:IsA("Tool") and (inst.Name == "Pancingan" or inst.Name == "Pancing" or inst:GetAttribute("IsFishingRod") == true)
end

local function watchCharacter(char: Model)
	fullCleanup()
	for _, ch in ipairs(char:GetChildren()) do
		if isFishingRod(ch) then
			task.defer(function()
				if ch.Parent == char then onEquipRod(ch :: Tool, char) end
			end)
		end
	end
	char.ChildAdded:Connect(function(ch)
		if isFishingRod(ch) then
			task.defer(function()
				if ch.Parent == char then onEquipRod(ch :: Tool, char) end
			end)
		end
	end)
	char.ChildRemoved:Connect(function(ch)
		if ch == activeTool then fullCleanup() end
	end)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then hum.Died:Connect(fullCleanup) end
end

if player.Character then watchCharacter(player.Character) end
player.CharacterAdded:Connect(watchCharacter)
