-- Synchronized Strong Highland Wind Controller (3D Grass GlobalWind Gusts + Tree Trunk/Canopy Sway)
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ws = game:GetService("Workspace")

local BASE_WIND_DIR = Vector3.new(34, 0, -22).Unit
local BASE_WIND_SPEED = 8.5
local isMobile = (UserInputService.PreferredInput == Enum.PreferredInput.Touch)
local SWAY_RADIUS = if isMobile then 210.0 else 300.0
local SWAY_RADIUS_SQ = SWAY_RADIUS * SWAY_RADIUS

-- Axis perpendicular to horizontal wind direction for natural bending in the wind!
local BEND_AXIS = Vector3.yAxis:Cross(BASE_WIND_DIR).Unit

type TreeEntry = {
    model: Model,
    basePivot: CFrame,
    basePos: Vector3,
    leaves: BasePart?,
    leavesRelCF: CFrame?,
    phase: number,
    flex: number,
}

local trees: {[Model]: TreeEntry} = {}

local function registerTree(inst: Instance)
    if not inst:IsA("Model") then return end
    if trees[inst] then return end
    -- Only register actual tree models (children of regional Veg_* cluster models)
    local parent = inst.Parent
    if not parent or not parent:IsA("Model") or not string.find(parent.Name, "^Veg_") then return end

    local piv = inst:GetPivot()
    local pos = piv.Position
    local leaves = inst:FindFirstChild("Leaves")
    local leavesRel: CFrame? = nil
    if leaves and leaves:IsA("BasePart") then
        leavesRel = piv:ToObjectSpace(leaves.CFrame)
    end

    trees[inst] = {
        model = inst,
        basePivot = piv,
        basePos = pos,
        leaves = (leaves and leaves:IsA("BasePart")) and leaves or nil,
        leavesRelCF = leavesRel,
        -- Spatial wave phase aligned along wind direction so wind gusts visibly roll across the forest!
        phase = pos:Dot(BASE_WIND_DIR) * 0.035 + (pos.X * 0.017 - pos.Z * 0.013),
        flex = 0.85 + ((math.abs(pos.X * 13 + pos.Z * 7) % 100) / 100) * 0.45,
    }
end

local function unregisterTree(inst: Instance)
    if trees[inst] then
        trees[inst] = nil
    end
end

local lakeToba = ws:WaitForChild("LakeToba", 15)
local vegFolder = lakeToba and lakeToba:WaitForChild("Vegetation", 15)
if vegFolder then
    for _, cluster in ipairs(vegFolder:GetChildren()) do
        for _, child in ipairs(cluster:GetChildren()) do
            registerTree(child)
        end
    end
    vegFolder.DescendantAdded:Connect(registerTree)
    vegFolder.DescendantRemoving:Connect(unregisterTree)
end

local t = 0
RunService.RenderStepped:Connect(function(dt)
    t += math.min(dt, 0.05)

    -- 1. Strong natural breathing highland wind gusts for 3D Terrain Grass & Clouds!
    local gustWave = 0.5 + 0.5 * math.sin(t * 0.85) + 0.28 * math.sin(t * 2.15 + 1.3)
    local speed = BASE_WIND_SPEED * (0.72 + 0.52 * gustWave)
    ws.GlobalWind = Vector3.new(
        BASE_WIND_DIR.X * speed,
        2.5 + 2.0 * math.sin(t * 1.4),
        BASE_WIND_DIR.Z * speed
    )

    -- 2. Distance-culled smooth rolling tree sway synchronized with the wind direction!
    local cam = ws.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position

    for _, entry in pairs(trees) do
        local d = entry.basePos - camPos
        local distSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
        if distSq <= SWAY_RADIUS_SQ then
            local distFade = 1.0 - math.clamp((math.sqrt(distSq) - 240) / 140, 0, 1)
            local ph = entry.phase
            -- Rolling wind gust + brisk flutter in canopy
            local mainWave = 0.55 + 0.45 * math.sin(t * 2.1 - ph) + 0.25 * math.sin(t * 4.3 - ph * 1.6)
            local bendAngle = math.rad(2.9 * mainWave * entry.flex * distFade)
            local sideAngle = math.rad(0.95 * math.sin(t * 3.1 + ph * 0.7) * entry.flex * distFade)

            local swayRot = CFrame.fromAxisAngle(BEND_AXIS, bendAngle) * CFrame.fromAxisAngle(BASE_WIND_DIR, sideAngle)
            local newPiv = CFrame.new(entry.basePos) * swayRot * (entry.basePivot - entry.basePos)
            entry.model:PivotTo(newPiv)

            -- Extra lively wind flutter on the long cascading Leaves mesh!
            if entry.leaves and entry.leavesRelCF then
                local flutter = math.rad(2.6 * math.sin(t * 5.8 - ph * 2.1) * entry.flex * distFade)
                entry.leaves.CFrame = newPiv * entry.leavesRelCF * CFrame.fromAxisAngle(BEND_AXIS, flutter)
            end
        end
    end
end)
