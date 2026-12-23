-- Lightweight Object-Pooled 3D Green Grass Accents & Shoreline Stones (Zero Pink Grass -> High FPS!)
-- Terrain GPU grass covers the wide rolling meadow seamlessly; this pool only adds light near-range accents.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local templatesFolder = lakeTobaRS and lakeTobaRS:WaitForChild("FoliageTemplates", 15)
if not templatesFolder then return end

local isMobile = (UserInputService.PreferredInput == Enum.PreferredInput.Touch)

local GRASS_MAX_RADIUS  = if isMobile then 88  else 125
local GRASS_FADE_START  = if isMobile then 60  else 88
local WIND_RADIUS       = if isMobile then 48  else 72
local FINE_CELL         = if isMobile then 12  else 9.5
local SHORE_CELL        = if isMobile then 14  else 11

local REFRESH_MOVE_DIST = if isMobile then 6.0 else 4.0
local REFRESH_INTERVAL  = if isMobile then 0.22 else 0.14

local GRASS_TINTS = {
	Color3.fromRGB(112, 128, 54),
	Color3.fromRGB(96, 116, 48),
	Color3.fromRGB(84, 104, 42),
	Color3.fromRGB(122, 132, 58),
	Color3.fromRGB(74, 94, 38),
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
local BIANGLALA_POS = Vector3.new(-1660.0, 5.0, -520.0)
local BIANGLALA_CLEAR_SQ = 48 * 48
local BENCH_SPOTS = {
	Vector3.new(-1697.42, 5.0, -952.89),
	Vector3.new(-1707.02, 5.0, -567.02),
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
	category: string, -- "grass" | "shoreRock"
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

-- Lightweight green 3D grass accents + shoreline stones ONLY (no heavy pink grass!)
addSpec("SlenderGrass_Meadow", "grass",     0.85, 0.25, GRASS_MAX_RADIUS, GRASS_FADE_START, 34, 14)
addSpec("SlenderGrass_Tall",   "grass",     0.95, 0.25, GRASS_MAX_RADIUS, GRASS_FADE_START, 30, 12)
addSpec("SlenderGrass_Fine",   "grass",     1.05, 0.22, GRASS_MAX_RADIUS, GRASS_FADE_START, 26, 10)
addSpec("ShoreRock_A",         "shoreRock", 0.00, 0.42, GRASS_MAX_RADIUS, GRASS_FADE_START, 10, 5)
addSpec("ShoreRock_B",         "shoreRock", 0.00, 0.35, GRASS_MAX_RADIUS, GRASS_FADE_START, 10, 5)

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

local grassIndices: {number} = {}
local shoreRockIndices: {number} = {}

for specIdx, spec in ipairs(specs) do
	if spec.category == "grass" then
		table.insert(grassIndices, specIdx)
	elseif spec.category == "shoreRock" then
		table.insert(shoreRockIndices, specIdx)
	end

	local pool: {PoolSlot} = table.create(spec.poolCount)
	for i = 1, spec.poolCount do
		local clone = spec.template:Clone()
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanTouch = false
		clone.CanQuery = false
		clone.CastShadow = false
		clone.CFrame = HIDDEN_CF
		clone.Parent = poolFolder

		local sa = clone:FindFirstChildOfClass("SurfaceAppearance")
		pool[i] = {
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
		}
	end
	poolsBySpec[specIdx] = pool
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = {Workspace.Terrain}
rayParams.IgnoreWater = false

type GroundHit = {
	valid: boolean,
	pos: Vector3,
	normal: Vector3,
	mat: Enum.Material,
}

local groundCache: {[string]: GroundHit} = {}
local cacheCount = 0

local function sampleTerrainRaw(cellKey: string, wx: number, wz: number, refY: number): GroundHit
	local cached = groundCache[cellKey]
	if cached then return cached end

	if cacheCount > 4500 then
		table.clear(groundCache)
		cacheCount = 0
	end

	local startY = math.max(refY + 120, 260)
	local result = Workspace:Raycast(Vector3.new(wx, startY, wz), Vector3.new(0, -420, 0), rayParams)
	local hit: GroundHit
	if result and result.Material ~= Enum.Material.Water and result.Normal.Y >= 0.74 then
		hit = { valid = true, pos = result.Position, normal = result.Normal, mat = result.Material }
	else
		hit = { valid = false, pos = Vector3.zero, normal = Vector3.yAxis, mat = Enum.Material.Air }
	end
	if result ~= nil then
		groundCache[cellKey] = hit
		cacheCount += 1
	end
	return hit
end

local function isInExclusionZone(wx: number, wz: number): boolean
	local dxs = wx - SPAWN_POS.X
	local dzs = wz - SPAWN_POS.Z
	if (dxs * dxs + dzs * dzs) < SPAWN_CLEAR_SQ then return true end

	local dxb = wx - BIANGLALA_POS.X
	local dzb = wz - BIANGLALA_POS.Z
	if (dxb * dxb + dzb * dzb) < BIANGLALA_CLEAR_SQ then return true end

	for _, bp in ipairs(BENCH_SPOTS) do
		local dx = wx - bp.X
		local dz = wz - bp.Z
		if (dx * dx + dz * dz) < BENCH_CLEAR_SQ then return true end
	end
	return false
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function releaseSlot(slot: PoolSlot)
	if slot.cellKey then
		cellToSlot[slot.cellKey] = nil
		slot.cellKey = nil
	end
	slot.active = false
	slot.lastLod = -1
	slot.placedStatic = false
	slot.part.CFrame = HIDDEN_CF
end

local function acquireOrRecycleSlot(choices: {number}, preferredIdx: number, centerPos: Vector3, newDistSq: number): (PoolSlot?, number)
	local pool = poolsBySpec[preferredIdx]
	if pool then
		for i = 1, #pool do
			if not pool[i].active then return pool[i], preferredIdx end
		end
	end
	for _, sIdx in ipairs(choices) do
		if sIdx ~= preferredIdx then
			local p = poolsBySpec[sIdx]
			if p then
				for i = 1, #p do
					if not p[i].active then return p[i], sIdx end
				end
			end
		end
	end

	local farthestSlot: PoolSlot? = nil
	local farthestSpec = 0
	local farthestDistSq = newDistSq + 140
	for _, sIdx in ipairs(choices) do
		local p = poolsBySpec[sIdx]
		if p then
			for i = 1, #p do
				local sl = p[i]
				if sl.active then
					local dx = sl.rootPos.X - centerPos.X
					local dz = sl.rootPos.Z - centerPos.Z
					local d2 = dx * dx + dz * dz
					if d2 > farthestDistSq then
						farthestDistSq = d2
						farthestSlot = sl
						farthestSpec = sIdx
					end
				end
			end
		end
	end
	if farthestSlot then
		releaseSlot(farthestSlot)
		return farthestSlot, farthestSpec
	end
	return nil, 0
end

local function applySlotTint(slot: PoolSlot, spec: TemplateSpec, hTint: number, posY: number)
	local palette = if spec.category == "grass" then GRASS_TINTS
		elseif posY < 0.95 then ROCK_TINTS_WET else ROCK_TINTS_DRY
	local col = palette[math.clamp(math.floor(hTint * #palette) + 1, 1, #palette)]
	if slot.sa then
		slot.sa.Color = col
	else
		slot.part.Color = col
	end
end

local function mountSlot(key: string, specIdx: number, slot: PoolSlot, hit: GroundHit, gx: number, gz: number, scaleMult: number)
	local spec = specs[specIdx]
	local yaw = hash2(gx, gz, 61) * math.pi * 2
	local up = (hit.normal:Lerp(Vector3.yAxis, 0.35)).Unit
	local ref = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local right = up:Cross(ref)
	if right.Magnitude < 1e-3 then
		right = up:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local fwd = right:Cross(up).Unit

	slot.active = true
	slot.cellKey = key
	slot.rootPos = hit.pos - up * spec.embed
	slot.upVec = up
	slot.baseRot = CFrame.fromMatrix(Vector3.zero, right, up, -fwd)
	slot.scaleMult = scaleMult
	slot.lastLod = -1
	slot.phase = (hit.pos.X * 0.08 + hit.pos.Z * 0.06) + hash2(gx, gz, 89) * 1.4
	slot.placedStatic = false

	applySlotTint(slot, spec, hash2(gx, gz, 97), hit.pos.Y)
	cellToSlot[key] = { specIdx = specIdx, slot = slot }
end

local function placeLandCell(gx: number, gz: number, centerPos: Vector3, maxRadSq: number)
	local key = "F:" .. gx .. "," .. gz
	if cellToSlot[key] then return end

	local jx = (hash2(gx, gz, 11) - 0.5) * FINE_CELL * 0.86
	local jz = (hash2(gx, gz, 19) - 0.5) * FINE_CELL * 0.86
	local wx = (gx + 0.5) * FINE_CELL + jx
	local wz = (gz + 0.5) * FINE_CELL + jz

	local dx = wx - centerPos.X
	local dz = wz - centerPos.Z
	local d2 = dx * dx + dz * dz
	if d2 > maxRadSq then return end

	if isInExclusionZone(wx, wz) then return end

	local density = patchDensity(wx, wz)
	if hash2(gx, gz, 7) > (0.65 * (0.55 + 0.45 * density)) then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_LAND_MATS[hit.mat] or hit.pos.Y < 2.2 then return end

	local prefIdx = grassIndices[math.clamp(math.floor(hash2(gx, gz, 43) * #grassIndices) + 1, 1, #grassIndices)]
	local slot, specIdx = acquireOrRecycleSlot(grassIndices, prefIdx, centerPos, d2)
	if not slot then return end

	local scaleMult = 0.78 + hash2(gx, gz, 73) * 0.55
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
	if hash2(gx, gz, 53) > (0.48 + cluster * 0.30) then return end

	local hit = sampleTerrainRaw(key, wx, wz, centerPos.Y)
	if not hit.valid or not ALLOWED_SHORE_MATS[hit.mat] then return end
	if hit.pos.Y < -0.45 or hit.pos.Y > 1.50 then return end
	if #shoreRockIndices == 0 then return end

	local prefIdx = shoreRockIndices[math.clamp(math.floor(hash2(gx, gz, 41) * #shoreRockIndices) + 1, 1, #shoreRockIndices)]
	local slot, specIdx = acquireOrRecycleSlot(shoreRockIndices, prefIdx, centerPos, d2)
	if not slot then return end
	mountSlot(key, specIdx, slot, hit, gx, gz, 0.45 + hash2(gx, gz, 79) * 0.90)
end

local function buildSortedOffsets(cellSize: number, maxRadius: number): {{number}}
	local r = math.ceil(maxRadius / cellSize)
	local rMaxSq = (r + 0.6) * (r + 0.6)
	local list: {{number}} = {}
	for dx = -r, r do
		for dz = -r, r do
			local d2 = dx * dx + dz * dz
			if d2 <= rMaxSq then
				table.insert(list, {dx, dz, d2})
			end
		end
	end
	table.sort(list, function(a, b) return a[3] < b[3] end)
	return list
end

local grassOffsets = buildSortedOffsets(FINE_CELL, GRASS_MAX_RADIUS)
local GRASS_MAX_SQ = GRASS_MAX_RADIUS * GRASS_MAX_RADIUS

local lastRefreshPos = Vector3.new(1e9, 1e9, 1e9)
local lastRefreshTime = 0

local function refreshPool(centerPos: Vector3)
	for _, entry in pairs(cellToSlot) do
		local slot = entry.slot
		local p = slot.rootPos
		local dx = p.X - centerPos.X
		local dz = p.Z - centerPos.Z
		local limit = slot.maxRadius + 10
		if (dx * dx + dz * dz) > (limit * limit) then
			releaseSlot(slot)
		end
	end

	local cgx = math.floor(centerPos.X / FINE_CELL)
	local cgz = math.floor(centerPos.Z / FINE_CELL)
	for _, off in ipairs(grassOffsets) do
		placeLandCell(cgx + off[1], cgz + off[2], centerPos, GRASS_MAX_SQ)
	end

	if centerPos.Y <= 45 then
		local shoreRange = math.ceil(math.min(GRASS_MAX_RADIUS, 100) / SHORE_CELL)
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

		local lodChanged = (math.abs(lod - slot.lastLod) > 0.04)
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
			slot.part.CFrame = (CFrame.new(slot.rootPos) * slot.baseRot) * CFrame.new(0, halfH, 0)
			slot.placedStatic = true
		end
	end
end)
