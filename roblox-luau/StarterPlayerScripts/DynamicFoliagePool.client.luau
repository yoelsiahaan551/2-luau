-- High-Performance Long-Range Object-Pooled 3D Green Grass, Far-Visible Sakura Pink Tufts & Shoreline Stones
-- Eliminates pool starvation (instant farthest-slot recycling) & extends pink grass visibility smoothly out to 340 studs!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local templatesFolder = lakeTobaRS and lakeTobaRS:WaitForChild("FoliageTemplates", 15)
if not templatesFolder then return end

local isMobile = (UserInputService.PreferredInput == Enum.PreferredInput.Touch)

-- Green grass radius (near-mid dense 3D grass; terrain decoration covers far green seamlessly)
local GRASS_MAX_RADIUS  = if isMobile then 112 else 155
local GRASS_FADE_START  = if isMobile then 78  else 110

-- Pink Sakura tuft radius (dual-band: dense swaying near/mid + far meadow carpet visible across the whole plain!)
local PINK_NEAR_RADIUS  = if isMobile then 118 else 160
local PINK_MAX_RADIUS   = if isMobile then 215 else 340
local PINK_FADE_START   = if isMobile then 155 else 245

local WIND_RADIUS       = if isMobile then 60  else 88
local FINE_CELL         = if isMobile then 11  else 8.5
local PINK_NEAR_CELL    = if isMobile then 12  else 10
local PINK_FAR_CELL     = if isMobile then 22  else 19
local SHORE_CELL        = if isMobile then 13  else 10

local REFRESH_MOVE_DIST = if isMobile then 4.5 else 3.0
local REFRESH_INTERVAL  = if isMobile then 0.10 else 0.06

local GRASS_TINTS = {
	Color3.fromRGB(112, 128, 54),
	Color3.fromRGB(96, 116, 48),
	Color3.fromRGB(84, 104, 42),
	Color3.fromRGB(122, 132, 58),
	Color3.fromRGB(74, 94, 38),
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
	Vector3.new(-1340.00, 5.0, -728.00),
	Vector3.new(-1338.50, 5.0, -732.00),
	Vector3.new(-1341.50, 5.0, -724.00),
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
	category: string, -- "grass" | "pinkNear" | "pinkFar" | "shoreRock"
	flex: number,
	embed: number,
	maxRadius: number,
	fadeStart: number,
	poolCount: number,
}

local specs: {TemplateSpec} = {}
local function addSpec(name: string, category: string, flex: number, embed: number, maxRad: number, fadeStart: number, pcCount: number, mobCount: number)
	local tpl = templatesFolder:FindFirstChild(name)
	if tpl and tpl:IsA("BasePart") then
		table.insert(specs, {
			template = tpl,
			baseSize = tpl:GetAttribute("BaseSize") or tpl.Size,
			category = category,
			flex = flex,
			embed = embed,
			maxRadius = maxRad,
			fadeStart = fadeStart,
			poolCount = if isMobile then mobCount else pcCount,
		})
	end
end

-- Dense near-mid 3D green grass
addSpec("SlenderGrass_Meadow", "grass",     0.85, 0.25, GRASS_MAX_RADIUS, GRASS_FADE_START, 60, 26)
addSpec("SlenderGrass_Tall",   "grass",     0.95, 0.25, GRASS_MAX_RADIUS, GRASS_FADE_START, 50, 22)
addSpec("SlenderGrass_Fine",   "grass",     1.05, 0.22, GRASS_MAX_RADIUS, GRASS_FADE_START, 44, 18)

-- Near-Mid swaying Sakura pink tufts (generous pool -> zero starvation!)
addSpec("SakuraPinkTuft_A",    "pinkNear",  0.90, 0.22, PINK_NEAR_RADIUS, PINK_NEAR_RADIUS - 25, 130, 52)
addSpec("SakuraPinkTuft_B",    "pinkNear",  0.98, 0.22, PINK_NEAR_RADIUS, PINK_NEAR_RADIUS - 25, 120, 48)
addSpec("SakuraPinkTuft_C",    "pinkNear",  1.05, 0.20, PINK_NEAR_RADIUS, PINK_NEAR_RADIUS - 25, 110, 44)

-- Far-Range Sakura pink meadow tufts (static, zero shadow overhead -> visible seamlessly out to 340 studs!)
addSpec("SakuraPinkTuft_A",    "pinkFar",   0.00, 0.24, PINK_MAX_RADIUS,  PINK_FADE_START,  150, 52)
addSpec("SakuraPinkTuft_B",    "pinkFar",   0.00, 0.24, PINK_MAX_RADIUS,  PINK_FADE_START,  110, 38)
addSpec("SakuraPinkTuft_C",    "pinkFar",   0.00, 0.22, PINK_MAX_RADIUS,  PINK_FADE_START,   95, 32)

-- Shoreline volcanic stones
addSpec("ShoreRock_A",         "shoreRock", 0.00, 0.42, GRASS_MAX_RADIUS, GRASS_FADE_START,  14, 7)
addSpec("ShoreRock_B",         "shoreRock", 0.00, 0.35, GRASS_MAX_RADIUS, GRASS_FADE_START,  14, 7)

if #specs == 0 then return end

type PoolSlot = {
	part: BasePart,
	sa: SurfaceAppearance?,
	baseSize: Vector3,
	flex: number,
	embed: number,
	maxRadius: number,
	fadeStart: number,
	active: boolean,
	cellKey: string?,
	rootPos: Vector3,
	upVec: Vector3,
	baseRot: CFrame,
	scaleMult: number,
	lastLod: number,
	phase: number,
	placedStatic: boolean,
}

local poolsBySpec: {{PoolSlot}} = {}
local activeSlots: {PoolSlot} = {}
local cellToSlot: {[string]: {specIdx: number, slot: PoolSlot}} = {}
local HIDDEN_CF = CFrame.new(0, -10000, 0)

-- Instant pre-warm pool (no per-spec task.wait lag so pink grass appears immediately on frame 1!)
for sIdx, spec in ipairs(specs) do
	local list: {PoolSlot} = {}
	local keepShadow = (spec.category == "shoreRock")
	for i = 1, spec.poolCount do
		local clone = spec.template:Clone()
		clone.Name = spec.category .. "_" .. i
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanTouch = false
		clone.CanQuery = false
		clone.CastShadow = keepShadow
		clone.CFrame = HIDDEN_CF
		clone.Parent = poolFolder

		local sa = clone:FindFirstChildOfClass("SurfaceAppearance")
		table.insert(list, {
			part = clone,
			sa = sa,
			baseSize = spec.baseSize,
			flex = spec.flex,
			embed = spec.embed,
			maxRadius = spec.maxRadius,
			fadeStart = spec.fadeStart,
			active = false,
			cellKey = nil,
			rootPos = Vector3.zero,
			upVec = Vector3.yAxis,
			baseRot = CFrame.identity,
			scaleMult = 1,
			lastLod = -1,
			phase = 0,
			placedStatic = false,
		})
	end
	poolsBySpec[sIdx] = list
end

local grassIndices: {number} = {}
local pinkNearIndices: {number} = {}
local pinkFarIndices: {number} = {}
local shoreRockIndices: {number} = {}
for i, sp in ipairs(specs) do
	if sp.category == "pinkNear" then
		table.insert(pinkNearIndices, i)
	elseif sp.category == "pinkFar" then
		table.insert(pinkFarIndices, i)
	elseif sp.category == "shoreRock" then
		table.insert(shoreRockIndices, i)
	else
		table.insert(grassIndices, i)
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

	if groundCacheCount > 9000 then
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
	if result ~= nil then
		groundCache[cellKey] = entry
		groundCacheCount += 1
	end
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
	slot.placedStatic = false
	slot.part.CFrame = HIDDEN_CF
end

-- Acquire a free slot OR immediately recycle the farthest active slot if this new cell is closer (ZERO late pop-in!)
local function acquireOrRecycleSlot(choices: {number}, preferredIdx: number, centerPos: Vector3, newDistSq: number): (PoolSlot?, number)
	-- 1. Try preferred spec first
	local prefList = poolsBySpec[preferredIdx]
	if prefList then
		for _, slot in ipairs(prefList) do
			if not slot.active then return slot, preferredIdx end
		end
	end
	-- 2. Try any free slot in category
	for _, altIdx in ipairs(choices) do
		if altIdx ~= preferredIdx then
			local list = poolsBySpec[altIdx]
			if list then
				for _, slot in ipairs(list) do
					if not slot.active then return slot, altIdx end
				end
			end
		end
	end
	-- 3. Pool full: recycle the FARTHEST active slot if it is meaningfully farther than our new cell!
	local farthestSlot: PoolSlot? = nil
	local farthestSpecIdx = preferredIdx
	local farthestDistSq = newDistSq + 225 -- require at least ~15 studs advantage to avoid thrashing
	for _, altIdx in ipairs(choices) do
		local list = poolsBySpec[altIdx]
		if list then
			for _, slot in ipairs(list) do
				if slot.active then
					local dx = slot.rootPos.X - centerPos.X
					local dz = slot.rootPos.Z - centerPos.Z
					local d2 = dx * dx + dz * dz
					if d2 > farthestDistSq then
						farthestDistSq = d2
						farthestSlot = slot
						farthestSpecIdx = altIdx
					end
				end
			end
		end
	end
	if farthestSlot then
		releaseSlot(farthestSlot)
		return farthestSlot, farthestSpecIdx
	end
	return nil, preferredIdx
end

local function applySlotTint(slot: PoolSlot, spec: TemplateSpec, hTint: number, posY: number)
	local palette
	if spec.category == "grass" then palette = GRASS_TINTS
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
	slot.placedStatic = false
	slot.phase = hit.pos.X * 0.068 - hit.pos.Z * 0.044

	applySlotTint(slot, spec, hash2(gx, gz, 97), hit.pos.Y)
	cellToSlot[key] = { specIdx = specIdx, slot = slot }
end

local function isInExclusionZone(wx: number, wz: number, isPink: boolean): boolean
	local sdx = wx - SPAWN_POS.X
	local sdz = wz - SPAWN_POS.Z
	if isPink and (sdx * sdx + sdz * sdz) < (4 * 4) then return true end
	if (sdx * sdx + sdz * sdz) < SPAWN_CLEAR_SQ then return true end
	local bdx, bdz = wx - BIANGLALA_POS.X, wz - BIANGLALA_POS.Z
	if (bdx * bdx + bdz * bdz) < BIANGLALA_CLEAR_SQ then return true end
	for _, bp in ipairs(BENCH_SPOTS) do
		local dx2, dz2 = wx - bp.X, wz - bp.Z
		if (dx2 * dx2 + dz2 * dz2) < BENCH_CLEAR_SQ then return true end
	end
	return false
end

local function placeLandCell(
	layerTag: string,
	gx: number,
	gz: number,
	cellSize: number,
	centerPos: Vector3,
	choices: {number},
	minRadSq: number,
	maxRadSq: number,
	seed: number,
	baseProb: number,
	scaleBoost: number,
	isPink: boolean
)
	local key = layerTag .. ":" .. gx .. "," .. gz
	if cellToSlot[key] then return end

	local jx = (hash2(gx, gz, 11) - 0.5) * cellSize * 0.86
	local jz = (hash2(gx, gz, 19) - 0.5) * cellSize * 0.86
	local wx = (gx + 0.5) * cellSize + jx
	local wz = (gz + 0.5) * cellSize + jz

	local dx = wx - centerPos.X
	local dz = wz - centerPos.Z
	local d2 = dx * dx + dz * dz
	if d2 < minRadSq or d2 > maxRadSq then return end

	if isInExclusionZone(wx, wz, isPink) then return end

	local density = patchDensity(wx, wz)
	local threshold = baseProb * (0.55 + 0.45 * density)
	if hash2(gx, gz, seed) > threshold then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_LAND_MATS[hit.mat] or hit.pos.Y < 2.2 then return end
	if isPink and hit.pos.Y > 116 then return end

	local prefIdx = choices[math.clamp(math.floor(hash2(gx, gz, 43) * #choices) + 1, 1, #choices)]
	local slot, specIdx = acquireOrRecycleSlot(choices, prefIdx, centerPos, d2)
	if not slot then return end

	local scaleMult = (0.78 + hash2(gx, gz, 73) * 0.62) * scaleBoost
	mountSlot(key, specIdx, slot, hit, gx, gz, scaleMult)
end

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
	local d2 = dx * dx + dz * dz
	if d2 > (GRASS_MAX_RADIUS * GRASS_MAX_RADIUS) then return end

	local cluster = math.noise(wx * 0.032, wz * 0.032, 17.5)
	if hash2(gx, gz, 53) > (0.52 + cluster * 0.35) then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_SHORE_MATS[hit.mat] then return end
	if hit.pos.Y < -0.45 or hit.pos.Y > 2.85 then return end

	local choices: {number}
	local scaleMult: number
	if hit.pos.Y <= 1.45 then
		choices = shoreRockIndices
		scaleMult = 0.45 + hash2(gx, gz, 79) * 0.95
	else
		choices = grassIndices
		scaleMult = 0.65 + hash2(gx, gz, 83) * 0.55
	end
	if #choices == 0 then return end

	local prefIdx = choices[math.clamp(math.floor(hash2(gx, gz, 41) * #choices) + 1, 1, #choices)]
	local slot, specIdx = acquireOrRecycleSlot(choices, prefIdx, centerPos, d2)
	if not slot then return end
	mountSlot(key, specIdx, slot, hit, gx, gz, scaleMult)
end

local function buildSortedOffsets(cellSize: number, minRadius: number, maxRadius: number): {{number}}
	local r = math.ceil(maxRadius / cellSize)
	local rMaxSq = (r + 0.6) * (r + 0.6)
	local rMin = math.max(0, math.floor((minRadius - cellSize) / cellSize))
	local rMinSq = rMin * rMin
	local list: {{number}} = {}
	for dx = -r, r do
		for dz = -r, r do
			local d2 = dx * dx + dz * dz
			if d2 >= rMinSq and d2 <= rMaxSq then
				table.insert(list, {dx, dz, d2})
			end
		end
	end
	table.sort(list, function(a, b) return a[3] < b[3] end)
	return list
end

local grassOffsets    = buildSortedOffsets(FINE_CELL,      0,                     GRASS_MAX_RADIUS)
local pinkNearOffsets = buildSortedOffsets(PINK_NEAR_CELL, 0,                     PINK_NEAR_RADIUS)
local pinkFarOffsets  = buildSortedOffsets(PINK_FAR_CELL,  PINK_NEAR_RADIUS - 22, PINK_MAX_RADIUS)

local GRASS_MAX_SQ     = GRASS_MAX_RADIUS * GRASS_MAX_RADIUS
local PINK_NEAR_MAX_SQ = PINK_NEAR_RADIUS * PINK_NEAR_RADIUS
local PINK_FAR_MIN_SQ  = (PINK_NEAR_RADIUS - 24) * (PINK_NEAR_RADIUS - 24)
local PINK_FAR_MAX_SQ  = PINK_MAX_RADIUS * PINK_MAX_RADIUS

local lastRefreshPos = Vector3.new(1e9, 1e9, 1e9)
local lastRefreshTime = 0

local function refreshPool(centerPos: Vector3)
	-- Release slots outside their own category's outer radius (no stale outer ring hogging slots!)
	for _, entry in pairs(cellToSlot) do
		local slot = entry.slot
		local p = slot.rootPos
		local dx = p.X - centerPos.X
		local dz = p.Z - centerPos.Z
		local d2 = dx * dx + dz * dz
		local limit = slot.maxRadius + 10
		if d2 > (limit * limit) then
			releaseSlot(slot)
		elseif specs[entry.specIdx].category == "pinkFar" and d2 < (PINK_FAR_MIN_SQ * 0.72) then
			-- Release far-band slot once near-band takes over cleanly
			releaseSlot(slot)
		end
	end

	-- 1. Near-Mid 3D Green Grass
	local cgx = math.floor(centerPos.X / FINE_CELL)
	local cgz = math.floor(centerPos.Z / FINE_CELL)
	for _, off in ipairs(grassOffsets) do
		placeLandCell("F", cgx + off[1], cgz + off[2], FINE_CELL, centerPos, grassIndices, 0, GRASS_MAX_SQ, 7, 0.82, 1.0, false)
	end

	-- 2. Near-Mid Swaying Sakura Pink Tufts (dense & instant!)
	local pnx = math.floor(centerPos.X / PINK_NEAR_CELL)
	local pnz = math.floor(centerPos.Z / PINK_NEAR_CELL)
	for _, off in ipairs(pinkNearOffsets) do
		placeLandCell("PN", pnx + off[1], pnz + off[2], PINK_NEAR_CELL, centerPos, pinkNearIndices, 0, PINK_NEAR_MAX_SQ, 31, 0.78, 1.05, true)
	end

	-- 3. Far-Range Sakura Pink Meadow Carpet (visible seamlessly out to 340 studs!)
	local pfx = math.floor(centerPos.X / PINK_FAR_CELL)
	local pfz = math.floor(centerPos.Z / PINK_FAR_CELL)
	for _, off in ipairs(pinkFarOffsets) do
		placeLandCell("PF", pfx + off[1], pfz + off[2], PINK_FAR_CELL, centerPos, pinkFarIndices, PINK_FAR_MIN_SQ, PINK_FAR_MAX_SQ, 47, 0.76, 1.32, true)
	end

	-- 4. Shoreline Volcanic Cobbles
	if centerPos.Y <= 45 then
		local shoreRange = math.ceil(math.min(GRASS_MAX_RADIUS, 115) / SHORE_CELL)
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

		local lod = smoothstep(slot.maxRadius, slot.fadeStart, dist)
		local effScale = slot.scaleMult * (0.12 + 0.88 * lod)

		local lodChanged = (math.abs(lod - slot.lastLod) > 0.03)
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
				slot.placedStatic = false
			elseif lodChanged or not slot.placedStatic then
				slot.part.CFrame = (CFrame.new(slot.rootPos) * slot.baseRot) * CFrame.new(0, halfH, 0)
				slot.placedStatic = true
			end
		elseif lodChanged or not slot.placedStatic then
			-- Far pink tufts & shoreline stones: placed ONCE & never touched again until LOD changes!
			slot.part.CFrame = (CFrame.new(slot.rootPos) * slot.baseRot) * CFrame.new(0, halfH, 0)
			slot.placedStatic = true
		end
	end
end)
