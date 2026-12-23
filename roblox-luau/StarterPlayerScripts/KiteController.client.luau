-- Interactive Detailed 3D Festival Kite Flight Controller
-- Features:
--  - Smooth wind-driven figure-8 flight synced to Workspace.GlobalWind & player movement
--  - Crisp catenary-curved Beam kite string from hand-held bamboo spool eyelet to 4-point kite bridle tow-ring
--  - 14-segment wave-animated silk tail + 5 fluttering 3D festival bow-ties + dual wingtip streamers
--  - Click while holding LayangLayang to tug the string (snaps string taut, swoops kite higher & cycles string length!)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local kiteTemplate = lakeTobaRS and lakeTobaRS:WaitForChild("KiteTemplate", 15)
if not kiteTemplate then return end

-- 3 interactive string lengths (cycled on click with a satisfying string tug!)
local LENGTH_MODES = { 30, 50, 19 }
local TAIL_SEGS     = 14
local TAIL_SEG_LEN  = 0.88
local STREAMER_SEGS = 8
local STREAMER_LEN  = 0.64

local RIBBON_COLORS = {
	Color3.fromRGB(242, 92, 112),  -- coral rose
	Color3.fromRGB(255, 174, 210), -- sakura pink
	Color3.fromRGB(255, 208, 96),  -- sunset gold
	Color3.fromRGB(255, 246, 236), -- washi cream
}

local BOW_INDICES = { [3] = true, [5] = true, [7] = true, [9] = true, [11] = true }

local activeFolder: Folder? = nil
local activeKite: Model? = nil
local activeCore: BasePart? = nil
local kitePartsRel: { { part: BasePart, rel: CFrame } } = {}
local stringBeam: Beam? = nil
local spoolAttRef: Attachment? = nil
local kiteAttRef: Attachment? = nil
local tailAnchorRef: Attachment? = nil
local leftAnchorRef: Attachment? = nil
local rightAnchorRef: Attachment? = nil

type TailSegRec = {
	seg: BasePart,
	bowL: BasePart?,
	bowR: BasePart?,
	bowKnot: BasePart?,
}
local mainTail: { TailSegRec } = {}
local leftStreamer: { BasePart } = {}
local rightStreamer: { BasePart } = {}

local activeTool: Tool? = nil
local activateConn: RBXScriptConnection? = nil
local renderConn: RBXScriptConnection? = nil

-- Flight state
local lengthIdx = 1
local targetLen = LENGTH_MODES[1]
local currentLen = 10.0
local tugEnergy = 0.0
local flightTime = 0.0
local kitePos = Vector3.zero
local kiteVel = Vector3.zero
local kiteDirHoriz = Vector3.new(0, 0, -1)
local prevHandPos = Vector3.zero

local function makeRibbonPart(name: string, size: Vector3, col: Color3, transp: number, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transp
	p.Reflectance = 0.06
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function destroyActiveKite()
	if renderConn then renderConn:Disconnect() renderConn = nil end
	if activateConn then activateConn:Disconnect() activateConn = nil end
	if stringBeam then stringBeam:Destroy() stringBeam = nil end
	if activeFolder then activeFolder:Destroy() activeFolder = nil end
	activeKite = nil
	activeCore = nil
	table.clear(kitePartsRel)
	table.clear(mainTail)
	table.clear(leftStreamer)
	table.clear(rightStreamer)
	spoolAttRef = nil
	kiteAttRef = nil
	tailAnchorRef = nil
	leftAnchorRef = nil
	rightAnchorRef = nil
	activeTool = nil
end

local function findSpoolAttachment(tool: Tool): Attachment?
	local eyelet = tool:FindFirstChild("BrassEyelet", true)
	if eyelet then
		local att = eyelet:FindFirstChild("SpoolStringAttachment")
		if att and att:IsA("Attachment") then return att end
	end
	local handle = tool:FindFirstChild("Handle")
	if handle and handle:IsA("BasePart") then
		local existing = handle:FindFirstChild("SpoolStringAttachment")
		if existing and existing:IsA("Attachment") then return existing end
		local att = Instance.new("Attachment")
		att.Name = "SpoolStringAttachment"
		att.Position = Vector3.new(0, 0.2, -0.3)
		att.Parent = handle
		return att
	end
	return nil
end

local function spawnActiveKite(tool: Tool, char: Model)
	destroyActiveKite()

	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end

	local spoolAtt = findSpoolAttachment(tool)
	if not spoolAtt then return end

	activeTool = tool
	spoolAttRef = spoolAtt

	local folder = Instance.new("Folder")
	folder.Name = "ClientActiveKite_" .. player.UserId
	folder.Parent = Workspace
	activeFolder = folder

	local kite = kiteTemplate:Clone()
	kite.Name = "FlyingKite"
	kite.Parent = folder
	activeKite = kite

	local core = kite:FindFirstChild("KiteCore") :: BasePart?
	if not core then destroyActiveKite() return end
	activeCore = core

	-- Precompute relative CFrames for ultra-fast 60 FPS rigid body transform without PivotTo overhead
	local invCore = core.CFrame:Inverse()
	table.clear(kitePartsRel)
	for _, desc in ipairs(kite:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= core then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			table.insert(kitePartsRel, { part = desc, rel = invCore * desc.CFrame })
		end
	end

	kiteAttRef = kite:FindFirstChild("KiteBridleAttachment", true) :: Attachment?
	tailAnchorRef = core:FindFirstChild("TailAnchor") :: Attachment?
	leftAnchorRef = core:FindFirstChild("LeftStreamerAnchor") :: Attachment?
	rightAnchorRef = core:FindFirstChild("RightStreamerAnchor") :: Attachment?

	-- Build crisp, always-visible catenary curved kite string (Beam)
	if kiteAttRef then
		local beam = Instance.new("Beam")
		beam.Name = "KiteStringBeam"
		beam.Attachment0 = spoolAtt
		beam.Attachment1 = kiteAttRef
		beam.Width0 = 0.036
		beam.Width1 = 0.032
		beam.Segments = 28
		beam.FaceCamera = true
		beam.LightEmission = 0.24
		beam.LightInfluence = 0.75
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 236)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 244, 218)),
		})
		beam.Transparency = NumberSequence.new(0.05)
		beam.Parent = folder
		stringBeam = beam
	end

	-- Build 14-segment wave-animated silk tail + 5 3D festival bow-ties!
	for i = 1, TAIL_SEGS do
		local tFrac = (i - 1) / (TAIL_SEGS - 1)
		local width = 0.24 * (1 - 0.35 * tFrac)
		local col = RIBBON_COLORS[((i - 1) % #RIBBON_COLORS) + 1]
		local seg = makeRibbonPart("TailSeg_" .. i, Vector3.new(width, 0.032, TAIL_SEG_LEN * 1.06), col, 0.10, folder)

		local bowL: BasePart? = nil
		local bowR: BasePart? = nil
		local bowKnot: BasePart? = nil
		if BOW_INDICES[i] then
			local bowCol = RIBBON_COLORS[((i + 1) % #RIBBON_COLORS) + 1]
			bowL = makeRibbonPart("TailBowL_" .. i, Vector3.new(0.68, 0.038, 0.28), bowCol, 0.06, folder)
			bowR = makeRibbonPart("TailBowR_" .. i, Vector3.new(0.68, 0.038, 0.28), bowCol, 0.06, folder)
			bowKnot = makeRibbonPart("TailBowKnot_" .. i, Vector3.new(0.16, 0.10, 0.16), Color3.fromRGB(255, 206, 92), 0, folder)
		end
		table.insert(mainTail, { seg = seg, bowL = bowL, bowR = bowR, bowKnot = bowKnot })
	end

	-- Build dual wingtip silk streamers (8 slender fluttering segments per wing!)
	for i = 1, STREAMER_SEGS do
		local tFrac = (i - 1) / (STREAMER_SEGS - 1)
		local w = 0.15 * (1 - 0.45 * tFrac)
		local colL = if i % 2 == 1 then RIBBON_COLORS[2] else RIBBON_COLORS[3]
		local colR = if i % 2 == 1 then RIBBON_COLORS[3] else RIBBON_COLORS[2]
		table.insert(leftStreamer,  makeRibbonPart("LeftStreamer_" .. i,  Vector3.new(w, 0.026, STREAMER_LEN * 1.06), colL, 0.14, folder))
		table.insert(rightStreamer, makeRibbonPart("RightStreamer_" .. i, Vector3.new(w, 0.026, STREAMER_LEN * 1.06), colR, 0.14, folder))
	end

	-- Initialize flight state gracefully right in front & above the player
	lengthIdx = 1
	targetLen = LENGTH_MODES[lengthIdx]
	currentLen = 9.0
	tugEnergy = 0.45
	flightTime = 0.0

	local startHand = spoolAtt.WorldPosition
	prevHandPos = startHand
	local lookH = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if lookH.Magnitude < 0.05 then lookH = Vector3.new(-1, 0, 0) else lookH = lookH.Unit end
	kiteDirHoriz = lookH
	kitePos = startHand + kiteDirHoriz * 7.5 + Vector3.new(0, 6.5, 0)
	kiteVel = Vector3.zero

	-- Interactive Click = Tug String + Cycle String Length (Sedang -> Tinggi -> Dekat)
	activateConn = tool.Activated:Connect(function()
		lengthIdx = (lengthIdx % #LENGTH_MODES) + 1
		targetLen = LENGTH_MODES[lengthIdx]
		tugEnergy = 1.0
	end)

	renderConn = RunService.RenderStepped:Connect(function(dt)
		local clampedDt = math.min(dt, 0.05)
		if not activeTool or activeTool.Parent ~= char or not activeCore or not spoolAttRef then
			destroyActiveKite()
			return
		end

		flightTime += clampedDt
		tugEnergy = math.max(0, tugEnergy - clampedDt * 1.45)

		-- Smoothly reel string length toward targetLen
		currentLen += (targetLen - currentLen) * (1 - math.exp(-clampedDt * 3.2))

		local handPos = spoolAttRef.WorldPosition
		local handVel = (handPos - prevHandPos) / math.max(clampedDt, 0.005)
		prevHandPos = handPos
		local playerSpeed = Vector3.new(handVel.X, 0, handVel.Z).Magnitude

		-- Blend GlobalWind with character's view direction so kite flies naturally in front of the player's vista!
		local gw = Workspace.GlobalWind
		local gwH = Vector3.new(gw.X, 0, gw.Z)
		local windSpeed = gwH.Magnitude
		local windDir = if windSpeed > 0.2 then (gwH / windSpeed) else Vector3.new(-0.85, 0, -0.52)

		local cam = Workspace.CurrentCamera
		local refLook = if cam then Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) else Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		if refLook.Magnitude > 0.05 then
			refLook = refLook.Unit
		else
			refLook = windDir
		end

		local desiredHoriz = (refLook * 0.72 + windDir * 0.28)
		if desiredHoriz.Magnitude < 0.05 then desiredHoriz = refLook else desiredHoriz = desiredHoriz.Unit end
		kiteDirHoriz = kiteDirHoriz:Lerp(desiredHoriz, 1 - math.exp(-clampedDt * 1.25)).Unit
		local sideAxis = Vector3.yAxis:Cross(kiteDirHoriz).Unit

		-- Graceful organic figure-8 wind weave + gust bobbing + click tug swoop!
		local gust = 1 + 0.22 * math.sin(flightTime * 1.15) + 0.12 * math.sin(flightTime * 2.7)
		local weaveX = math.sin(flightTime * 0.92) * (currentLen * 0.21) + math.sin(flightTime * 2.1) * 1.1
		local weaveY = math.sin(flightTime * 1.84) * (currentLen * 0.065) + tugEnergy * 4.8 + math.min(playerSpeed * 0.22, 4.0)

		-- Elevation angle (~36 to 48 deg up in the sky — always framed cleanly in player's view!)
		local elevRad = math.rad(math.clamp(38 + tugEnergy * 10 + math.min(playerSpeed * 0.35, 6), 34, 54))
		local horizDist = currentLen * math.cos(elevRad)
		local vertHeight = currentLen * math.sin(elevRad) + weaveY

		local idealPos = handPos + kiteDirHoriz * horizDist + sideAxis * weaveX + Vector3.new(0, vertHeight, 0)
		-- Keep kite safely above terrain/water
		idealPos = Vector3.new(idealPos.X, math.max(idealPos.Y, handPos.Y + 6.5), idealPos.Z)

		-- Spring-damped aerodynamic flight motion
		local toIdeal = idealPos - kitePos
		local accel = toIdeal * (6.2 + tugEnergy * 5.0) - kiteVel * 3.8
		kiteVel += accel * clampedDt
		kitePos += kiteVel * clampedDt

		-- Enforce taut string sphere constraint (kite never drifts farther than currentLen!)
		local fromHand = kitePos - handPos
		local distFromHand = fromHand.Magnitude
		if distFromHand > currentLen and distFromHand > 0.01 then
			kitePos = handPos + (fromHand / distFromHand) * currentLen
		end

		-- Aerodynamic kite attitude:
		--  Front (-Z) faces back & slightly down toward the player's string (classic kite angle of attack!)
		--  Nose (+Y) points upward, banking smoothly into horizontal weave velocity!
		local toHandDir = (handPos - kitePos)
		if toHandDir.Magnitude > 0.01 then toHandDir = toHandDir.Unit else toHandDir = -kiteDirHoriz end

		local lateralSpeed = kiteVel:Dot(sideAxis)
		local bankRad = math.clamp(-lateralSpeed * 0.045, math.rad(-28), math.rad(28))
		local pitchFlutter = math.sin(flightTime * 4.8) * math.rad(2.8) * gust
		local yawFlutter   = math.cos(flightTime * 3.4) * math.rad(3.5)

		-- Build right-handed CFrame where -Z looks toward hand (tilted ~38 deg steeper up so kite catches wind!)
		local faceNormal = (toHandDir + Vector3.new(0, -0.52, 0)).Unit -- points where -Z (front face) looks
		local zBack = -faceNormal
		local upRef = (Vector3.yAxis * 0.92 + kiteDirHoriz * 0.39).Unit
		local xRight = upRef:Cross(zBack)
		if xRight.Magnitude < 0.01 then xRight = sideAxis else xRight = xRight.Unit end
		local yUp = zBack:Cross(xRight).Unit

		local kiteCF = CFrame.fromMatrix(kitePos, xRight, yUp, zBack)
			* CFrame.Angles(pitchFlutter, yawFlutter, bankRad)

		-- Transform entire rigid 3D kite instantly
		activeCore.CFrame = kiteCF
		for i = 1, #kitePartsRel do
			local rec = kitePartsRel[i]
			rec.part.CFrame = kiteCF * rec.rel
		end

		-- Update realistic catenary curve on the kite string Beam!
		if stringBeam and kiteAttRef then
			local strVec = kiteAttRef.WorldPosition - handPos
			local strLen = strVec.Magnitude
			local strDir = if strLen > 0.05 then (strVec / strLen) else kiteDirHoriz
			-- Align Attachment0 & Attachment1 WorldAxis along the string with natural downward gravity sag
			local sagFactor = math.clamp(1.0 - tugEnergy * 0.82 - math.min(playerSpeed * 0.03, 0.45), 0.10, 1.0)
			local sagDrop = 0.24 * sagFactor
			local startTan = (strDir - Vector3.new(0, sagDrop, 0)).Unit
			local endTan   = (strDir + Vector3.new(0, sagDrop * 1.15, 0)).Unit
			spoolAttRef.WorldAxis = startTan
			kiteAttRef.WorldAxis  = endTan
			local curveMag = strLen * 0.26
			stringBeam.CurveSize0 = curveMag
			stringBeam.CurveSize1 = -curveMag
		end

		-- Animate flowing 14-segment Main Silk Tail + 5 fluttering 3D festival bow-ties!
		local flowBack = (kiteDirHoriz * 0.72 + Vector3.new(0, -0.68, 0)).Unit
		local tailUp   = sideAxis:Cross(flowBack).Unit

		if tailAnchorRef then
			local prevPt = tailAnchorRef.WorldPosition
			for i = 1, #mainTail do
				local rec = mainTail[i]
				local tFrac = i / TAIL_SEGS
				local amp = (0.14 + 0.42 * tFrac) * gust
				local phase = flightTime * 7.4 - i * 0.62
				local waveSide = math.sin(phase) * amp
				local waveVert = math.cos(phase * 0.85) * (amp * 0.45)

				local stepVec = (flowBack + sideAxis * (waveSide * 0.55) + tailUp * (waveVert * 0.45) + Vector3.new(0, -0.18 * tFrac, 0)).Unit
				local nextPt = prevPt + stepVec * TAIL_SEG_LEN
				local midPt = (prevPt + nextPt) * 0.5
				local twist = math.sin(phase + 0.5) * math.rad(22)
				local segCF = CFrame.lookAt(midPt, nextPt) * CFrame.Angles(0, 0, twist)
				rec.seg.CFrame = segCF

				if rec.bowL and rec.bowR and rec.bowKnot then
					local flutter = math.sin(phase * 1.4) * math.rad(16)
					rec.bowKnot.CFrame = segCF
					rec.bowL.CFrame = segCF * CFrame.new(-0.30, 0, 0) * CFrame.Angles(0, math.rad(16), math.rad(10) + flutter)
					rec.bowR.CFrame = segCF * CFrame.new( 0.30, 0, 0) * CFrame.Angles(0, math.rad(-16), math.rad(-10) - flutter)
				end
				prevPt = nextPt
			end
		end

		-- Animate dual flowing wingtip silk streamers!
		local function updateStreamer(anchor: Attachment?, list: { BasePart }, phaseShift: number, sideSign: number)
			if not anchor then return end
			local prevPt = anchor.WorldPosition
			for i = 1, #list do
				local tFrac = i / STREAMER_SEGS
				local amp = (0.09 + 0.28 * tFrac) * gust
				local phase = flightTime * 9.2 - i * 0.78 + phaseShift
				local waveSide = math.sin(phase) * amp + sideSign * 0.08 * tFrac
				local waveVert = math.cos(phase * 0.9) * (amp * 0.4)
				local stepVec = (flowBack + sideAxis * (waveSide * 0.6) + tailUp * (waveVert * 0.45) + Vector3.new(0, -0.12 * tFrac, 0)).Unit
				local nextPt = prevPt + stepVec * STREAMER_LEN
				local midPt = (prevPt + nextPt) * 0.5
				list[i].CFrame = CFrame.lookAt(midPt, nextPt) * CFrame.Angles(0, 0, math.sin(phase) * math.rad(28))
				prevPt = nextPt
			end
		end

		updateStreamer(leftAnchorRef,  leftStreamer,  0.0, -1)
		updateStreamer(rightAnchorRef, rightStreamer, 1.9,  1)
	end)
end

local function watchCharacter(char: Model)
	destroyActiveKite()

	local function checkEquip(child: Instance)
		if child:IsA("Tool") and (child.Name == "Layang" or child.Name == "LayangLayang" or child:GetAttribute("IsKite") == true) then
			task.defer(function()
				if child.Parent == char then
					spawnActiveKite(child, char)
				end
			end)
		end
	end

	for _, ch in ipairs(char:GetChildren()) do
		checkEquip(ch)
	end

	char.ChildAdded:Connect(checkEquip)
	char.ChildRemoved:Connect(function(child)
		if child == activeTool then
			destroyActiveKite()
		end
	end)

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(destroyActiveKite)
	end
end

if player.Character then watchCharacter(player.Character) end
player.CharacterAdded:Connect(watchCharacter)
