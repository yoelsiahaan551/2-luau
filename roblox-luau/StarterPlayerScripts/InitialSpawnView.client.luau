local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local LOOK_DIR = Vector3.new(-0.9802, -0.0549, -0.1907).Unit
local FLAT_DIR = Vector3.new(LOOK_DIR.X, 0, LOOK_DIR.Z).Unit

local function orientCamera(character)
    local hrp = character:WaitForChild("HumanoidRootPart", 10)
    if not hrp then return end
    hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + FLAT_DIR * 50)
    -- Apply after CameraModule finishes initial CharacterAdded reset
    task.wait(0.35)
    local cam = workspace.CurrentCamera
    if cam then
        cam.CameraType = Enum.CameraType.Custom
        local camPos = hrp.Position - FLAT_DIR * 14.5 + Vector3.new(0, 5.2, 0)
        cam.CFrame = CFrame.lookAt(camPos, hrp.Position + LOOK_DIR * 250)
        RunService.RenderStepped:Wait()
        cam.CFrame = CFrame.lookAt(camPos, hrp.Position + LOOK_DIR * 250)
    end
end

if player.Character then orientCamera(player.Character) end
player.CharacterAdded:Connect(orientCamera)
