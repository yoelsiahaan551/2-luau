-- Photorealistic Object-Pooled 3D Grass, Fern, Tropical Undergrowth & Shoreline Stone/Reed LOD System
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local templatesFolder = lakeTobaRS and lakeTobaRS:WaitForChild("FoliageTemplates", 15)
if not templatesFolder then return end

local isMobile = (UserInputService.PreferredInput == Enum.PreferredInput.Touch)

local MAX_RADIUS = if isMobile then 108 else 142
local FADE_START = if isMobile then 72 else 96
local WIND_RADIUS = if isMobile then 64 else 92
local FINE_CELL = if isMobile then 11 else 8
local COARSE_CELL = if isMobile then 12 else 9
local SHORE_CELL = if isMobile then 13 else 10
local REFRESH_MOVE_DIST = if isMobile then 7.0 else 5.0
local REFRESH_INTERVAL = if isMobile then 0.16 else 0.11

local GRASS_TINTS = {
	Color3.fromRGB(112, 128, 54), -- sunlit spring meadow green
	Color3.fromRGB(96, 116, 48),  -- fresh Japanese park green
	Color3.fromRGB(84, 104, 42),  -- lush natural grass
	Color3.fromRGB(122, 132, 58), -- warm golden-hour grass tip
	Color3.fromRGB(74, 94, 38),   -- rich shaded moss green
}

local FERN_TINTS = {
	Color3.fromRGB(255, 192, 222),
	Color3.fromRGB(255, 170, 210),
	Color3.fromRGB(255, 216, 236),
	Color3.fromRGB(246, 152, 198),
	Color3.fromRGB(255, 230, 242),
}

local BUSH_TINTS = {
	Color3.fromRGB(255, 186, 218),
	Color3.fromRGB(255, 210, 232),
	Color3.fromRGB(248, 160, 204),
	Color3.fromRGB(255, 226, 238),
}

local ROCK_TINTS_WET = {
	Color3.fromRGB(98, 94, 88),
	Color3.fromRGB(84, 82, 78),
	Color3.fromRGB(110, 104, 96),
}

local ROCK_TINTS_DRY = {
	Color3.fromRGB(154, 148, 136),
	Color3.fromRGB(138, 134, 124),
	Color3.fromRGB(166, 158, 144),
}

local ALLOWED_LAND_MATS: {[Enum.Material]: boolean} = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Mud] = true,
}

local ALLOWED_SHORE_MATS: {[Enum.Material]: boolean} = {
	[Enum.Material.Sand] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Rock] = true,
}

local SPAWN_POS = Vector3.new(-1694.85, 3.79, -981.87)
local SPAWN_CLEAR_SQ = 11 * 11
local BIANGLALA_POS = Vector3.new(-1655.0, 5.0, -215.0)
local BIANGLALA_CLEAR_SQ = 44 * 44
local BENCH_SPOTS = {
	Vector3.new(-1697.42, 5.0, -952.89),
	Vector3.new(-1702.02, 5.0, -262.02),
	Vector3.new(-1708.63, 5.0, -877.30),
	Vector3.new(-1317.20, 5.0, -766.50),
	Vector3.new(-1307.06, 5.0, -789.28),
	Vector3.new(-1301.77, 5.0, -797.42),
	-- PicnicTable_SakuraShade (10.4x9.2 footprint)
	Vector3.new(-1340.00, 5.0, -728.00),
	Vector3.new(-1338.50, 5.0, -732.00),
	Vector3.new(-1341.50, 5.0, -724.00),
	-- PicnicTable_LakesideSunset (10.4x9.2 footprint)
	Vector3.new(-1698.50, 5.0, -915.00),
	Vector3.new(-1698.00, 5.0, -919.00),
	Vector3.new(-1699.00, 5.0, -911.00),
}
local BENCH_CLEAR_SQ = 5 * 5

local poolFolder = Instance.new("Folder")
poolFolder.Name = "ClientDynamicFoliagePool"
poolFolder.Parent = Workspace

local function hash2(x: number, z: number, seed: number): number
	local n = math.sin(x * 127.1 + z * 311.7 + seed * 74.7) * 43758.5453123
	return n - math.floor(n)
end

local function patchDensity(wx: number, wz: number): number
	local a = math.noise(wx * 0.018, wz * 0.018, 3.17)
	local b = math.noise(wx * 0.052, wz * 0.052, 9.41)
	return math.clamp(0.54 + a * 0.42 + b * 0.22, 0, 1)
end

type TemplateSpec = {
	template: BasePart,
	baseSize: Vector3,
	category: string, -- "grass" | "fern" | "bush" | "shoreRock"
	flex: number,
	embed: number,
	poolCount: number,
}

local specs: {TemplateSpec} = {}
local function addSpec(name: string, category: string, flex: number, embed: number, pcCount: number, mobCount: number)
	local tpl = templatesFolder:FindFirstChild(name)
	if tpl and tpl:IsA("BasePart") then
		table.insert(specs, {
			template = tpl,
			baseSize = tpl:GetAttribute("BaseSize") or tpl.Size,
			category = category,
			flex = flex,
			embed = embed,
			poolCount = if isMobile then mobCount else pcCount,
		})
	end
end

addSpec("SlenderGrass_Meadow", "grass",     0.85, 0.25, 52, 24)
addSpec("SlenderGrass_Tall",   "grass",     0.95, 0.25, 44, 20)
addSpec("SlenderGrass_Fine",   "grass",     1.05, 0.22, 38, 18)
addSpec("SakuraPinkTuft_A",    "bush",      0.90, 0.22, 72, 32)
addSpec("SakuraPinkTuft_B",    "bush",      0.98, 0.22, 68, 30)
addSpec("SakuraPinkTuft_C",    "bush",      1.05, 0.20, 60, 26)
addSpec("ShoreRock_A",    "shoreRock", 0.00, 0.42, 14, 7)
addSpec("ShoreRock_B",    "shoreRock", 0.00, 0.35, 14, 7)

if #specs == 0 then return end

type PoolSlot = {
	part: BasePart,
	sa: SurfaceAppearance?,
	baseSize: Vector3,
	flex: number,
	embed: number,
	active: boolean,
	cellKey: string?,
	rootPos: Vector3,
	upVec: Vector3,
	baseRot: CFrame,
	scaleMult: number,
	lastLod: number,
	phase: number,
}

local poolsBySpec: {{PoolSlot}} = {}
local activeSlots: {PoolSlot} = {}
local cellToSlot: {[string]: {specIdx: number, slot: PoolSlot}} = {}
local HIDDEN_CF = CFrame.new(0, -10000, 0)

for sIdx, spec in ipairs(specs) do
	local list: {PoolSlot} = {}
	for i = 1, spec.poolCount do
		local clone = spec.template:Clone()
		clone.Name = spec.template.Name .. "_" .. i
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanTouch = false
		clone.CanQuery = false
		clone.CFrame = HIDDEN_CF
		clone.Parent = poolFolder

		local sa = clone:FindFirstChildOfClass("SurfaceAppearance")
		table.insert(list, {
			part = clone,
			sa = sa,
			baseSize = spec.baseSize,
			flex = spec.flex,
			embed = spec.embed,
			active = false,
			cellKey = nil,
			rootPos = Vector3.zero,
			upVec = Vector3.yAxis,
			baseRot = CFrame.identity,
			scaleMult = 1,
			lastLod = -1,
			phase = 0,
		})
	end
	poolsBySpec[sIdx] = list
	task.wait()
end

local fineIndices: {number} = {}
local bushIndices: {number} = {}
local shoreRockIndices: {number} = {}
local shoreReedIndices: {number} = {}
for i, sp in ipairs(specs) do
	if sp.category == "bush" then
		table.insert(bushIndices, i)
	elseif sp.category == "shoreRock" then
		table.insert(shoreRockIndices, i)
	else
		table.insert(fineIndices, i)
		if sp.category == "grass" then
			table.insert(shoreReedIndices, i)
		end
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { Workspace.Terrain }
rayParams.IgnoreWater = false

type GroundHit = {
	valid: boolean,
	pos: Vector3,
	normal: Vector3,
	mat: Enum.Material,
}
local groundCache: {[string]: GroundHit} = {}
local groundCacheCount = 0

local function sampleTerrainRaw(cellKey: string, wx: number, wz: number, refY: number): GroundHit
	local cached = groundCache[cellKey]
	if cached then return cached end

	if groundCacheCount > 4500 then
		table.clear(groundCache)
		groundCacheCount = 0
	end

	local startY = math.max(refY + 120, 260)
	local result = Workspace:Raycast(Vector3.new(wx, startY, wz), Vector3.new(0, -420, 0), rayParams)
	local entry: GroundHit
	if result and result.Material ~= Enum.Material.Water and result.Normal.Y >= 0.74 then
		entry = {
			valid = true,
			pos = result.Position,
			normal = result.Normal.Unit,
			mat = result.Material,
		}
	else
		entry = {
			valid = false,
			pos = Vector3.zero,
			normal = Vector3.yAxis,
			mat = Enum.Material.Air,
		}
	end
	groundCache[cellKey] = entry
	groundCacheCount += 1
	return entry
end

local function releaseSlot(slot: PoolSlot)
	if not slot.active then return end
	if slot.cellKey then
		cellToSlot[slot.cellKey] = nil
		slot.cellKey = nil
	end
	slot.active = false
	slot.lastLod = -1
	slot.part.CFrame = HIDDEN_CF
end

local function acquireFreeSlot(specIdx: number): PoolSlot?
	local list = poolsBySpec[specIdx]
	if not list then return nil end
	for _, slot in ipairs(list) do
		if not slot.active then
			return slot
		end
	end
	return nil
end

local function applySlotTint(slot: PoolSlot, spec: TemplateSpec, hTint: number, posY: number)
	local palette
	if spec.category == "grass" then palette = GRASS_TINTS
	elseif spec.category == "fern" then palette = FERN_TINTS
	elseif spec.category == "shoreRock" then palette = if posY < 0.95 then ROCK_TINTS_WET else ROCK_TINTS_DRY
	else palette = BUSH_TINTS end

	local col = palette[math.clamp(math.floor(hTint * #palette) + 1, 1, #palette)]
	if slot.sa then
		pcall(function() slot.sa.Color = col end)
	end
	slot.part.Color = col
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function mountSlot(key: string, specIdx: number, slot: PoolSlot, hit: GroundHit, gx: number, gz: number, scaleMult: number)
	local spec = specs[specIdx]
	local yaw = hash2(gx, gz, 59) * math.pi * 2
	local up = hit.normal
	local ref = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local right = up:Cross(ref)
	if right.Magnitude < 1e-4 then right = Vector3.xAxis end
	right = right.Unit
	local back = right:Cross(up).Unit
	local baseRot = CFrame.fromMatrix(Vector3.zero, right, up, back)


	slot.active = true
	slot.cellKey = key
	slot.rootPos = hit.pos - up * (slot.embed * scaleMult)
	slot.upVec = up
	slot.baseRot = baseRot
	slot.scaleMult = scaleMult
	slot.lastLod = -1
	slot.phase = hit.pos.X * 0.068 - hit.pos.Z * 0.044

	applySlotTint(slot, spec, hash2(gx, gz, 97), hit.pos.Y)
	cellToSlot[key] = { specIdx = specIdx, slot = slot }
end

local function placeLandCell(layerTag: string, gx: number, gz: number, cellSize: number, centerPos: Vector3, isBushLayer: boolean)
	local key = layerTag .. ":" .. gx .. "," .. gz
	if cellToSlot[key] then return end

	local hExist = hash2(gx, gz, if isBushLayer then 31 else 7)
	local jx = (hash2(gx, gz, 11) - 0.5) * cellSize * 0.86
	local jz = (hash2(gx, gz, 19) - 0.5) * cellSize * 0.86
	local wx = (gx + 0.5) * cellSize + jx
	local wz = (gz + 0.5) * cellSize + jz

	local dx = wx - centerPos.X
	local dz = wz - centerPos.Z
	if (dx * dx + dz * dz) > (MAX_RADIUS * MAX_RADIUS) then return end

	local sdx = wx - SPAWN_POS.X
	local sdz = wz - SPAWN_POS.Z
	if isBushLayer and (sdx * sdx + sdz * sdz) < (4 * 4) then return end
	if (sdx * sdx + sdz * sdz) < SPAWN_CLEAR_SQ then return end
	local bdx, bdz = wx - BIANGLALA_POS.X, wz - BIANGLALA_POS.Z
	if (bdx * bdx + bdz * bdz) < BIANGLALA_CLEAR_SQ then return end
	for _, bp in ipairs(BENCH_SPOTS) do local dx2, dz2 = wx - bp.X, wz - bp.Z if (dx2 * dx2 + dz2 * dz2) < BENCH_CLEAR_SQ then return end end

	local density = patchDensity(wx, wz)
	local threshold = if isBushLayer then (0.78 * (0.55 + 0.45 * density)) else (0.82 * (0.50 + 0.50 * density))
	if hExist > threshold then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_LAND_MATS[hit.mat] or hit.pos.Y < 2.2 then return end
	if isBushLayer and hit.pos.Y > 116 then return end

	local choices = if isBushLayer then bushIndices else fineIndices
	local specIdx = choices[math.clamp(math.floor(hash2(gx, gz, 43) * #choices) + 1, 1, #choices)]
	local slot = acquireFreeSlot(specIdx)
	if not slot then
		for _, altIdx in ipairs(choices) do
			slot = acquireFreeSlot(altIdx)
			if slot then specIdx = altIdx break end
		end
		if not slot then return end
	end

	local scaleMult = 0.76 + hash2(gx, gz, 73) * 0.62
	if hit.pos.Y > 118 and specs[specIdx].category == "fern" then
		scaleMult *= 0.80
	end
	mountSlot(key, specIdx, slot, hit, gx, gz, scaleMult)
end

-- Dedicated Shoreline Wet Volcanic Stones & Lakeside Reeds Layer (active whenever player is near Y=0..30!)
local function placeShoreCell(gx: number, gz: number, centerPos: Vector3)
	if centerPos.Y > 45 then return end
	local key = "S:" .. gx .. "," .. gz
	if cellToSlot[key] then return end

	local jx = (hash2(gx, gz, 13) - 0.5) * SHORE_CELL * 0.85
	local jz = (hash2(gx, gz, 29) - 0.5) * SHORE_CELL * 0.85
	local wx = (gx + 0.5) * SHORE_CELL + jx
	local wz = (gz + 0.5) * SHORE_CELL + jz

	local dx = wx - centerPos.X
	local dz = wz - centerPos.Z
	if (dx * dx + dz * dz) > (MAX_RADIUS * MAX_RADIUS) then return end

	-- Natural rocky patches & open sandy stretches along the lake shore
	local cluster = math.noise(wx * 0.032, wz * 0.032, 17.5)
	if hash2(gx, gz, 53) > (0.52 + cluster * 0.35) then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_SHORE_MATS[hit.mat] then return end
	if hit.pos.Y < -0.45 or hit.pos.Y > 2.85 then return end

	local choices: {number}
	local scaleMult: number
	if hit.pos.Y <= 1.45 then
		-- Wet volcanic cobbles & flat shoreline pebbles right along the water's edge!
		choices = shoreRockIndices
		scaleMult = 0.45 + hash2(gx, gz, 79) * 0.95
	else
		-- Lakeside reeds/sedge tufts framing the upper dry sand-to-grass edge!
		choices = shoreReedIndices
		scaleMult = 0.65 + hash2(gx, gz, 83) * 0.55
	end
	if #choices == 0 then return end

	local specIdx = choices[math.clamp(math.floor(hash2(gx, gz, 41) * #choices) + 1, 1, #choices)]
	local slot = acquireFreeSlot(specIdx)
	if not slot then
		for _, altIdx in ipairs(choices) do
			slot = acquireFreeSlot(altIdx)
			if slot then specIdx = altIdx break end
		end
		if not slot then return end
	end
	mountSlot(key, specIdx, slot, hit, gx, gz, scaleMult)
end

local function buildSortedOffsets(cellSize: number, maxRadius: number): {{number}}
	local r = math.ceil(maxRadius / cellSize)
	local rSqLimit = (r + 0.5) * (r + 0.5)
	local list: {{number}} = {}
	for dx = -r, r do
		for dz = -r, r do
			local d2 = dx * dx + dz * dz
			if d2 <= rSqLimit then
				table.insert(list, {dx, dz, d2})
			end
		end
	end
	table.sort(list, function(a, b) return a[3] < b[3] end)
	return list
end

local fineOffsets = buildSortedOffsets(FINE_CELL, MAX_RADIUS)
local coarseOffsets = buildSortedOffsets(COARSE_CELL, MAX_RADIUS)

local lastRefreshPos = Vector3.new(1e9, 1e9, 1e9)
local lastRefreshTime = 0

local function refreshPool(centerPos: Vector3)
	local maxRadSq = (MAX_RADIUS + 8) * (MAX_RADIUS + 8)

	for _, entry in pairs(cellToSlot) do
		local p = entry.slot.rootPos
		local dx = p.X - centerPos.X
		local dz = p.Z - centerPos.Z
		if (dx * dx + dz * dz) > maxRadSq then
			releaseSlot(entry.slot)
		end
	end

	local cgx = math.floor(centerPos.X / FINE_CELL)
	local cgz = math.floor(centerPos.Z / FINE_CELL)
	for _, off in ipairs(fineOffsets) do
		placeLandCell("F", cgx + off[1], cgz + off[2], FINE_CELL, centerPos, false)
	end

	local bgx = math.floor(centerPos.X / COARSE_CELL)
	local bgz = math.floor(centerPos.Z / COARSE_CELL)
	for _, off in ipairs(coarseOffsets) do
		placeLandCell("B", bgx + off[1], bgz + off[2], COARSE_CELL, centerPos, true)
	end

	-- Populate volcanic shoreline cobbles & lakeside reeds whenever near lake elevation!
	if centerPos.Y <= 45 then
		local shoreRange = math.ceil(math.min(MAX_RADIUS, 115) / SHORE_CELL)
		local sgx = math.floor(centerPos.X / SHORE_CELL)
		local sgz = math.floor(centerPos.Z / SHORE_CELL)
		for dx = -shoreRange, shoreRange do
			for dz = -shoreRange, shoreRange do
				placeShoreCell(sgx + dx, sgz + dz, centerPos)
			end
		end
	end

	table.clear(activeSlots)
	for _, entry in pairs(cellToSlot) do
		table.insert(activeSlots, entry.slot)
	end
end

local windTime = 0
local WIND_RADIUS_SQ = WIND_RADIUS * WIND_RADIUS

RunService.RenderStepped:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	if not cam then return end

	windTime += math.min(dt, 0.05)

	local localPlayer = Players.LocalPlayer
	local char = localPlayer and localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local centerPos = if (hrp and hrp:IsA("BasePart")) then hrp.Position else cam.CFrame.Position

	local now = os.clock()
	if (centerPos - lastRefreshPos).Magnitude >= REFRESH_MOVE_DIST or (now - lastRefreshTime) >= REFRESH_INTERVAL then
		lastRefreshPos = centerPos
		lastRefreshTime = now
		refreshPool(centerPos)
	end

	local gw = Workspace.GlobalWind
	local gwHoriz = Vector3.new(gw.X, 0, gw.Z)
	local windSpeed = gwHoriz.Magnitude
	local windDir = if windSpeed > 0.1 then (gwHoriz / windSpeed) else Vector3.new(0.84, 0, -0.54)
	local bendAxis = Vector3.yAxis:Cross(windDir)
	if bendAxis.Magnitude < 1e-4 then bendAxis = Vector3.zAxis else bendAxis = bendAxis.Unit end
	local speedNorm = math.clamp(windSpeed / 14.0, 0.2, 1.8)

	local camPos = cam.CFrame.Position

	for i = 1, #activeSlots do
		local slot = activeSlots[i]
		local dx = slot.rootPos.X - centerPos.X
		local dz = slot.rootPos.Z - centerPos.Z
		local dist = math.sqrt(dx * dx + dz * dz)

		local lod = smoothstep(MAX_RADIUS, FADE_START, dist)
		local effScale = slot.scaleMult * (0.06 + 0.94 * lod)

		local lodChanged = (math.abs(lod - slot.lastLod) > 0.025)
		if lodChanged then
			slot.lastLod = lod
			slot.part.Size = slot.baseSize * effScale
		end

		local halfH = slot.baseSize.Y * effScale * 0.5

		if slot.flex > 0 then
			local cdx = slot.rootPos.X - camPos.X
			local cdy = slot.rootPos.Y - camPos.Y
			local cdz = slot.rootPos.Z - camPos.Z
			local camDistSq = cdx * cdx + cdy * cdy + cdz * cdz

			if camDistSq <= WIND_RADIUS_SQ then
				local ph = slot.phase
				local gust = 0.55 + 0.45 * math.sin(windTime * 2.5 - ph) + 0.28 * math.sin(windTime * 5.2 - ph * 1.7)
				local bendRad = math.rad(3.4 * gust * slot.flex * speedNorm * lod)
				local sideRad = math.rad(2.2 * math.sin(windTime * 3.8 + ph * 0.8) * slot.flex * speedNorm * lod)
				local swayCF = CFrame.fromAxisAngle(bendAxis, bendRad) * CFrame.fromAxisAngle(windDir, sideRad)
				slot.part.CFrame = (CFrame.new(slot.rootPos) * swayCF * slot.baseRot) * CFrame.new(0, halfH, 0)
			elseif lodChanged or slot.part.CFrame == HIDDEN_CF then
				slot.part.CFrame = (CFrame.new(slot.rootPos) * slot.baseRot) * CFrame.new(0, halfH, 0)
			end
		elseif lodChanged or slot.part.CFrame == HIDDEN_CF then
			-- Static shoreline volcanic cobble/stone: position once & update only on LOD scale change!
			slot.part.CFrame = (CFrame.new(slot.rootPos) * slot.baseRot) * CFrame.new(0, halfH, 0)
		end
	end
end)

