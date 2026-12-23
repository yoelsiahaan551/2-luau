-- Bersantai Sejenak — Client Chill Music Playlist Player
-- Top-center frosted-slate player with full Hide/Show collapse button so it never blocks the view.
-- 20 verified slow, drum-free English relaxing tracks (per-player local audio).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

type TrackInfo = {
	title: string,
	mood: string,
	assetId: string,
}

local PLAYLIST: {TrackInfo} = {
	{ title = "Relaxed Scene",       mood = "Soft Classic",    assetId = "rbxassetid://1848354536" },
	{ title = "Slowly Drifting",     mood = "Soft Piano",      assetId = "rbxassetid://92933320353873" },
	{ title = "Like the Story Goes", mood = "Acoustic Ballad", assetId = "rbxassetid://1839935161" },
	{ title = "Glowing Light",       mood = "Warm Ambient",    assetId = "rbxassetid://9046865270" },
	{ title = "Looking For Stars",   mood = "Soft Piano",      assetId = "rbxassetid://114621229237037" },
	{ title = "Home Town Easy",      mood = "Acoustic Breeze", assetId = "rbxassetid://9047104571" },
	{ title = "Finding Peace",       mood = "Peaceful Piano",  assetId = "rbxassetid://139599018773011" },
	{ title = "Mellow Mind",         mood = "Slow Ambient",    assetId = "rbxassetid://9046863235" },
	{ title = "Twilight Blue",       mood = "Solo Acoustic",   assetId = "rbxassetid://1842361805" },
	{ title = "Letting Go",          mood = "Soft Piano",      assetId = "rbxassetid://71573759638347" },
	{ title = "Home Again",          mood = "Soft Vocal",      assetId = "rbxassetid://127648588028189" },
	{ title = "Peaceful Grace",      mood = "Warm Piano",      assetId = "rbxassetid://9042152099" },
	{ title = "Under the Duvet",     mood = "Cozy Chill",      assetId = "rbxassetid://9042666614" },
	{ title = "Stillness Speaks",    mood = "Calm Piano",      assetId = "rbxassetid://106364952376857" },
	{ title = "In the End",          mood = "Folk Guitar",     assetId = "rbxassetid://9042655410" },
	{ title = "Oceanic Passions",    mood = "Airy Vocal",      assetId = "rbxassetid://9046013020" },
	{ title = "Slow Hearts",         mood = "Gentle Piano",    assetId = "rbxassetid://124781769347372" },
	{ title = "Night Reflections",   mood = "Evening Piano",   assetId = "rbxassetid://90707207328226" },
	{ title = "Calm Space",          mood = "Tranquil Pads",   assetId = "rbxassetid://9042041852" },
	{ title = "Blooming Moments",    mood = "Soft Piano",      assetId = "rbxassetid://86521961943604" },
}

-- Frosted dark-slate + sakura-pink + sky-aqua palette (zero yellow/gold)
local COL_BG          = Color3.fromRGB(19, 24, 34)
local COL_PANEL       = Color3.fromRGB(24, 30, 42)
local COL_ROW         = Color3.fromRGB(34, 43, 60)
local COL_ROW_ACTIVE  = Color3.fromRGB(60, 43, 64)
local COL_STROKE      = Color3.fromRGB(148, 178, 212)
local COL_SAKURA      = Color3.fromRGB(244, 158, 192)
local COL_AQUA        = Color3.fromRGB(132, 214, 232)
local COL_TEXT        = Color3.fromRGB(242, 246, 252)
local COL_SUBTEXT     = Color3.fromRGB(168, 182, 202)

-- State
local currentIndex = 1
local isPlaying = true
local isMuted = false
local loopSingle = false
local isDrawerOpen = false
local isPlayerMinimized = false
local userVolume = 0.34
local activeTween: Tween? = nil
local trackToken = 0

-- 2D background Sound inside SoundService
local musicFolder = SoundService:FindFirstChild("BersantaiMusic")
if not musicFolder then
	musicFolder = Instance.new("Folder")
	musicFolder.Name = "BersantaiMusic"
	musicFolder.Parent = SoundService
end

local oldSound = musicFolder:FindFirstChild("PlaylistSound")
if oldSound then oldSound:Destroy() end

local sound = Instance.new("Sound")
sound.Name = "PlaylistSound"
sound.Volume = 0
sound.Looped = false
sound.Parent = musicFolder

local function getEffectiveVolume(): number
	return if isMuted or not isPlaying then 0 else userVolume
end

local function tweenVolume(targetVol: number, duration: number)
	if activeTween then
		activeTween:Cancel()
		activeTween = nil
	end
	if duration <= 0.01 then
		sound.Volume = targetVol
		return
	end
	local tw = TweenService:Create(
		sound,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Volume = targetVol }
	)
	activeTween = tw
	tw:Play()
end

-- Build ScreenGui
local oldGui = playerGui:FindFirstChild("ChillMusicGui")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "ChillMusicGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Compact Re-Open Toggle Pill (Top-Center, shown ONLY when player minimizes the music bar!)
local reopenPill = Instance.new("TextButton")
reopenPill.Name = "MusicMinimizedPill"
reopenPill.AnchorPoint = Vector2.new(0, 0.5)
reopenPill.Position = UDim2.new(0, 12, 0.5, 0)
reopenPill.Size = UDim2.fromOffset(82, 30)
reopenPill.BackgroundColor3 = COL_BG
reopenPill.BackgroundTransparency = 0.22
reopenPill.BorderSizePixel = 0
reopenPill.Text = ""
reopenPill.AutoButtonColor = true
reopenPill.Visible = false
reopenPill.Parent = gui
Instance.new("UICorner", reopenPill).CornerRadius = UDim.new(1, 0)

local reopenStroke = Instance.new("UIStroke")
reopenStroke.Color = COL_STROKE
reopenStroke.Transparency = 0.72
reopenStroke.Thickness = 1.1
reopenStroke.Parent = reopenPill

local miniEqBars: {Frame} = {}
for b = 1, 3 do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromOffset(16 + (b - 1) * 5, 20)
	bar.Size = UDim2.fromOffset(2, 9)
	bar.BackgroundColor3 = COL_SAKURA
	bar.BorderSizePixel = 0
	bar.Parent = reopenPill
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	miniEqBars[b] = bar
end

local reopenLbl = Instance.new("TextLabel")
reopenLbl.Position = UDim2.fromOffset(34, 0)
reopenLbl.Size = UDim2.new(1, -40, 1, 0)
reopenLbl.BackgroundTransparency = 1
reopenLbl.Font = Enum.Font.GothamBold
reopenLbl.TextSize = 11
reopenLbl.TextColor3 = COL_TEXT
reopenLbl.TextXAlignment = Enum.TextXAlignment.Left
reopenLbl.Text = "Musik"
reopenLbl.Parent = reopenPill

-- Main Container (Top-Center, away from Roblox Top-Left icons AND Top-Right Native Leaderboard!)
local BAR_W = 296
local container = Instance.new("Frame")
container.Name = "MusicContainer"
container.AnchorPoint = Vector2.new(0.5, 0)
container.Position = UDim2.new(0.5, 0, 0, 4)
container.Size = UDim2.fromOffset(BAR_W, 44)
container.BackgroundTransparency = 1
container.Parent = gui

-- Compact Mini-Bar
local miniBar = Instance.new("Frame")
miniBar.Name = "MiniBar"
miniBar.Size = UDim2.new(1, 0, 0, 44)
miniBar.BackgroundColor3 = COL_BG
miniBar.BackgroundTransparency = 0.16
miniBar.BorderSizePixel = 0
miniBar.Parent = container
Instance.new("UICorner", miniBar).CornerRadius = UDim.new(0, 14)

local miniStroke = Instance.new("UIStroke")
miniStroke.Color = COL_STROKE
miniStroke.Transparency = 0.72
miniStroke.Thickness = 1.2
miniStroke.Parent = miniBar

-- Sakura Music Badge with animated 3-bar equalizer
local noteBadge = Instance.new("TextButton")
noteBadge.Name = "NoteBadge"
noteBadge.Size = UDim2.fromOffset(28, 28)
noteBadge.Position = UDim2.fromOffset(8, 8)
noteBadge.BackgroundColor3 = COL_ROW_ACTIVE
noteBadge.BackgroundTransparency = 0.12
noteBadge.BorderSizePixel = 0
noteBadge.Text = ""
noteBadge.AutoButtonColor = false
noteBadge.Parent = miniBar
Instance.new("UICorner", noteBadge).CornerRadius = UDim.new(1, 0)

local eqBars: {Frame} = {}
for b = 1, 3 do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromOffset(8 + (b - 1) * 6, 20)
	bar.Size = UDim2.fromOffset(3, 10)
	bar.BackgroundColor3 = COL_SAKURA
	bar.BorderSizePixel = 0
	bar.Parent = noteBadge
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	eqBars[b] = bar
end

-- Clickable Song Info area (toggles playlist drawer)
local infoBtn = Instance.new("TextButton")
infoBtn.Name = "TrackInfoButton"
infoBtn.Size = UDim2.new(1, -182, 1, -6)
infoBtn.Position = UDim2.fromOffset(42, 3)
infoBtn.BackgroundTransparency = 1
infoBtn.Text = ""
infoBtn.AutoButtonColor = false
infoBtn.Parent = miniBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Size = UDim2.new(1, 0, 0, 19)
titleLabel.Position = UDim2.fromOffset(0, 2)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 12
titleLabel.TextColor3 = COL_TEXT
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
titleLabel.Text = PLAYLIST[1].title
titleLabel.Parent = infoBtn

local moodLabel = Instance.new("TextLabel")
moodLabel.Name = "MoodLabel"
moodLabel.Size = UDim2.new(1, 0, 0, 14)
moodLabel.Position = UDim2.fromOffset(0, 21)
moodLabel.BackgroundTransparency = 1
moodLabel.Font = Enum.Font.Gotham
moodLabel.TextSize = 10
moodLabel.TextColor3 = COL_SUBTEXT
moodLabel.TextXAlignment = Enum.TextXAlignment.Left
moodLabel.TextTruncate = Enum.TextTruncate.AtEnd
moodLabel.Text = PLAYLIST[1].mood
moodLabel.Parent = infoBtn

-- Crisp control buttons
local function makeCtrlBtn(name: string, label: string, xRightOffset: number, accent: Color3?): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, xRightOffset, 0.5, 0)
	btn.Size = UDim2.fromOffset(25, 25)
	btn.BackgroundColor3 = COL_ROW
	btn.BackgroundTransparency = 0.25
	btn.BorderSizePixel = 0
	btn.Text = label
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.TextColor3 = accent or COL_TEXT
	btn.AutoButtonColor = true
	btn.Parent = miniBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	return btn
end

local prevBtn = makeCtrlBtn("PrevButton",     "|<", -122, COL_TEXT)
local playBtn = makeCtrlBtn("PlayButton",     "||", -94,  COL_SAKURA)
local nextBtn = makeCtrlBtn("NextButton",     ">|", -66,  COL_TEXT)
local listBtn = makeCtrlBtn("PlaylistButton", "",   -37,  COL_AQUA)
local hideBtn = makeCtrlBtn("HideButton", "", -8, COL_SUBTEXT)
do
	local mBar = Instance.new("Frame")
	mBar.AnchorPoint = Vector2.new(0.5, 0.5)
	mBar.Position = UDim2.fromOffset(12.5, 12.5)
	mBar.Size = UDim2.fromOffset(10, 2)
	mBar.BackgroundColor3 = COL_TEXT
	mBar.BorderSizePixel = 0
	mBar.Active = false
	mBar.Parent = hideBtn
	Instance.new("UICorner", mBar).CornerRadius = UDim.new(1, 0)
end

-- Crisp 3-bar hamburger inside PlaylistButton
local listBars: {Frame} = {}
for line = 1, 3 do
	local hBar = Instance.new("Frame")
	hBar.AnchorPoint = Vector2.new(0.5, 0.5)
	hBar.Position = UDim2.fromOffset(12.5, 7.5 + (line - 1) * 5)
	hBar.Size = UDim2.fromOffset(11, 2)
	hBar.BackgroundColor3 = COL_AQUA
	hBar.BorderSizePixel = 0
	hBar.Active = false
	hBar.Parent = listBtn
	Instance.new("UICorner", hBar).CornerRadius = UDim.new(1, 0)
	listBars[line] = hBar
end

-- Thin sakura progress bar
local progBg = Instance.new("Frame")
progBg.Name = "ProgressTrack"
progBg.AnchorPoint = Vector2.new(0.5, 1)
progBg.Position = UDim2.new(0.5, 0, 1, -1)
progBg.Size = UDim2.new(1, -24, 0, 2)
progBg.BackgroundColor3 = COL_ROW
progBg.BackgroundTransparency = 0.3
progBg.BorderSizePixel = 0
progBg.Parent = miniBar

local progFill = Instance.new("Frame")
progFill.Name = "ProgressFill"
progFill.Size = UDim2.new(0, 0, 1, 0)
progFill.BackgroundColor3 = COL_SAKURA
progFill.BorderSizePixel = 0
progFill.Parent = progBg

-- Expandable Playlist Drawer
local drawer = Instance.new("Frame")
drawer.Name = "PlaylistDrawer"
drawer.Position = UDim2.fromOffset(0, 50)
drawer.Size = UDim2.new(1, 0, 0, 0)
drawer.BackgroundColor3 = COL_PANEL
drawer.BackgroundTransparency = 0.10
drawer.BorderSizePixel = 0
drawer.ClipsDescendants = true
drawer.Visible = false
drawer.Parent = container
Instance.new("UICorner", drawer).CornerRadius = UDim.new(0, 14)

local drawerStroke = Instance.new("UIStroke")
drawerStroke.Color = COL_STROKE
drawerStroke.Transparency = 0.72
drawerStroke.Thickness = 1.2
drawerStroke.Parent = drawer

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundTransparency = 1
header.Parent = drawer

local headerTitle = Instance.new("TextLabel")
headerTitle.Size = UDim2.new(1, -106, 1, 0)
headerTitle.Position = UDim2.fromOffset(12, 0)
headerTitle.BackgroundTransparency = 1
headerTitle.Font = Enum.Font.GothamBold
headerTitle.TextSize = 12
headerTitle.TextColor3 = COL_TEXT
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.Text = "Playlist Santai (1/" .. #PLAYLIST .. ")"
headerTitle.Parent = header

local loopBtn = Instance.new("TextButton")
loopBtn.Name = "LoopButton"
loopBtn.AnchorPoint = Vector2.new(1, 0.5)
loopBtn.Position = UDim2.new(1, -54, 0.5, 0)
loopBtn.Size = UDim2.fromOffset(36, 22)
loopBtn.BackgroundColor3 = COL_ROW
loopBtn.BackgroundTransparency = 0.2
loopBtn.BorderSizePixel = 0
loopBtn.Font = Enum.Font.GothamBold
loopBtn.TextSize = 10
loopBtn.TextColor3 = COL_SUBTEXT
loopBtn.Text = "All"
loopBtn.Parent = header
Instance.new("UICorner", loopBtn).CornerRadius = UDim.new(0, 6)

local muteBtn = Instance.new("TextButton")
muteBtn.Name = "MuteButton"
muteBtn.AnchorPoint = Vector2.new(1, 0.5)
muteBtn.Position = UDim2.new(1, -10, 0.5, 0)
muteBtn.Size = UDim2.fromOffset(40, 22)
muteBtn.BackgroundColor3 = COL_ROW
muteBtn.BackgroundTransparency = 0.2
muteBtn.BorderSizePixel = 0
muteBtn.Font = Enum.Font.GothamBold
muteBtn.TextSize = 10
muteBtn.TextColor3 = COL_AQUA
muteBtn.Text = "On"
muteBtn.Parent = header
Instance.new("UICorner", muteBtn).CornerRadius = UDim.new(0, 6)

local volRow = Instance.new("Frame")
volRow.Name = "VolumeRow"
volRow.Position = UDim2.fromOffset(12, 34)
volRow.Size = UDim2.new(1, -24, 0, 24)
volRow.BackgroundTransparency = 1
volRow.Parent = drawer

local volText = Instance.new("TextLabel")
volText.Size = UDim2.fromOffset(48, 20)
volText.Position = UDim2.fromOffset(0, 2)
volText.BackgroundTransparency = 1
volText.Font = Enum.Font.Gotham
volText.TextSize = 10
volText.TextColor3 = COL_SUBTEXT
volText.TextXAlignment = Enum.TextXAlignment.Left
volText.Text = "Vol 34%"
volText.Parent = volRow

local volTrack = Instance.new("TextButton")
volTrack.Name = "VolumeTrack"
volTrack.Position = UDim2.fromOffset(52, 8)
volTrack.Size = UDim2.new(1, -52, 0, 8)
volTrack.BackgroundColor3 = COL_ROW
volTrack.BorderSizePixel = 0
volTrack.Text = ""
volTrack.AutoButtonColor = false
volTrack.Parent = volRow
Instance.new("UICorner", volTrack).CornerRadius = UDim.new(1, 0)

local volFill = Instance.new("Frame")
volFill.Name = "VolumeFill"
volFill.Size = UDim2.new(userVolume, 0, 1, 0)
volFill.BackgroundColor3 = COL_AQUA
volFill.BorderSizePixel = 0
volFill.Parent = volTrack
Instance.new("UICorner", volFill).CornerRadius = UDim.new(1, 0)

local volKnob = Instance.new("Frame")
volKnob.AnchorPoint = Vector2.new(0.5, 0.5)
volKnob.Position = UDim2.new(userVolume, 0, 0.5, 0)
volKnob.Size = UDim2.fromOffset(12, 12)
volKnob.BackgroundColor3 = COL_TEXT
volKnob.BorderSizePixel = 0
volKnob.Parent = volTrack
Instance.new("UICorner", volKnob).CornerRadius = UDim.new(1, 0)

local listScroll = Instance.new("ScrollingFrame")
listScroll.Name = "TrackList"
listScroll.Position = UDim2.fromOffset(8, 62)
listScroll.Size = UDim2.new(1, -16, 0, 224)
listScroll.BackgroundTransparency = 1
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 3
listScroll.ScrollBarImageColor3 = COL_SAKURA
listScroll.CanvasSize = UDim2.fromOffset(0, #PLAYLIST * 34 + 6)
listScroll.Parent = drawer

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listScroll

local rowButtons: {TextButton} = {}
local rowIndices: {TextLabel} = {}

local function refreshUI()
	local tr = PLAYLIST[currentIndex]
	titleLabel.Text = tr.title
	moodLabel.Text = tr.mood
	headerTitle.Text = string.format("Playlist Santai (%d/%d)", currentIndex, #PLAYLIST)

	playBtn.Text = if isPlaying then "||" else ">"
	playBtn.TextColor3 = if isPlaying then COL_SAKURA else COL_AQUA

	muteBtn.Text = if isMuted then "Mute" else "On"
	muteBtn.TextColor3 = if isMuted then COL_SUBTEXT else COL_AQUA

	loopBtn.Text = if loopSingle then "1x" else "All"
	loopBtn.TextColor3 = if loopSingle then COL_SAKURA else COL_SUBTEXT

	for _, b in ipairs(listBars) do
		b.BackgroundColor3 = if isDrawerOpen then COL_SAKURA else COL_AQUA
	end

	local pct = math.round(userVolume * 100)
	volText.Text = if isMuted then "Mute" else ("Vol " .. pct .. "%")
	volFill.Size = UDim2.new(if isMuted then 0 else userVolume, 0, 1, 0)
	volKnob.Position = UDim2.new(if isMuted then 0 else userVolume, 0, 0.5, 0)

	for i, row in ipairs(rowButtons) do
		local active = (i == currentIndex)
		row.BackgroundColor3 = if active then COL_ROW_ACTIVE else COL_ROW
		row.BackgroundTransparency = if active then 0.12 else 0.45
		local idxLbl = rowIndices[i]
		if idxLbl then
			idxLbl.Text = if active then ">" else tostring(i)
			idxLbl.TextColor3 = if active then COL_SAKURA else COL_SUBTEXT
		end
	end
end

local function playTrack(idx: number, autoFade: boolean)
	currentIndex = ((idx - 1) % #PLAYLIST) + 1
	local tr = PLAYLIST[currentIndex]
	trackToken += 1
	local myToken = trackToken

	isPlaying = true
	refreshUI()

	task.spawn(function()
		if autoFade and sound.IsPlaying and sound.Volume > 0.02 then
			tweenVolume(0, 0.32)
			task.wait(0.34)
			if myToken ~= trackToken then return end
		end

		sound:Stop()
		sound.SoundId = tr.assetId
		sound.TimePosition = 0
		sound.Looped = loopSingle
		sound.Volume = 0
		sound:Play()

		local waitStart = os.clock()
		while not sound.IsLoaded and (os.clock() - waitStart) < 5.0 do
			if myToken ~= trackToken then return end
			task.wait(0.1)
		end
		if myToken ~= trackToken then return end

		if sound.TimeLength <= 0.1 then
			if #PLAYLIST > 1 then
				playTrack(currentIndex + 1, false)
			end
			return
		end

		tweenVolume(getEffectiveVolume(), 0.55)
	end)
end

for i, tr in ipairs(PLAYLIST) do
	local row = Instance.new("TextButton")
	row.Name = "TrackRow_" .. i
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -2, 0, 30)
	row.BackgroundColor3 = COL_ROW
	row.BackgroundTransparency = 0.45
	row.BorderSizePixel = 0
	row.Text = ""
	row.AutoButtonColor = true
	row.Parent = listScroll
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

	local numLbl = Instance.new("TextLabel")
	numLbl.Size = UDim2.fromOffset(24, 30)
	numLbl.Position = UDim2.fromOffset(4, 0)
	numLbl.BackgroundTransparency = 1
	numLbl.Font = Enum.Font.GothamBold
	numLbl.TextSize = 11
	numLbl.TextColor3 = COL_SUBTEXT
	numLbl.Text = tostring(i)
	numLbl.Parent = row

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -118, 1, 0)
	nameLbl.Position = UDim2.fromOffset(28, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamSemibold
	nameLbl.TextSize = 11
	nameLbl.TextColor3 = COL_TEXT
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Text = tr.title
	nameLbl.Parent = row

	local tagLbl = Instance.new("TextLabel")
	tagLbl.AnchorPoint = Vector2.new(1, 0.5)
	tagLbl.Position = UDim2.new(1, -8, 0.5, 0)
	tagLbl.Size = UDim2.fromOffset(82, 18)
	tagLbl.BackgroundTransparency = 1
	tagLbl.Font = Enum.Font.Gotham
	tagLbl.TextSize = 9
	tagLbl.TextColor3 = COL_SUBTEXT
	tagLbl.TextXAlignment = Enum.TextXAlignment.Right
	tagLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tagLbl.Text = tr.mood
	tagLbl.Parent = row

	row.Activated:Connect(function()
		playTrack(i, true)
	end)

	rowButtons[i] = row
	rowIndices[i] = numLbl
end

local DRAWER_H = 294
local function setDrawerOpen(open: boolean)
	isDrawerOpen = open
	refreshUI()
	if open then
		drawer.Visible = true
		container.Size = UDim2.fromOffset(BAR_W, 50 + DRAWER_H)
		TweenService:Create(
			drawer,
			TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Size = UDim2.new(1, 0, 0, DRAWER_H) }
		):Play()
	else
		local tw = TweenService:Create(
			drawer,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = UDim2.new(1, 0, 0, 0) }
		)
		tw:Play()
		tw.Completed:Connect(function()
			if not isDrawerOpen then
				drawer.Visible = false
				container.Size = UDim2.fromOffset(BAR_W, 44)
			end
		end)
	end
end

-- Minimize / Restore entire Music Bar so players can hide it completely out of the way!
local function setPlayerMinimized(minimized: boolean)
	isPlayerMinimized = minimized
	if minimized then
		if isDrawerOpen then
			isDrawerOpen = false
			drawer.Visible = false
			drawer.Size = UDim2.new(1, 0, 0, 0)
			container.Size = UDim2.fromOffset(BAR_W, 44)
		end
		local tw = TweenService:Create(
			container,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -64) }
		)
		tw:Play()
		tw.Completed:Connect(function()
			if isPlayerMinimized then
				container.Visible = false
				reopenPill.Visible = true
			end
		end)
	else
		reopenPill.Visible = false
		container.Visible = true
		container.Position = UDim2.new(0.5, 0, 0, -64)
		TweenService:Create(
			container,
			TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
			{ Position = UDim2.new(0.5, 0, 0, 4) }
		):Play()
	end
	refreshUI()
end

prevBtn.Activated:Connect(function() playTrack(currentIndex - 1, true) end)
nextBtn.Activated:Connect(function() playTrack(currentIndex + 1, true) end)

playBtn.Activated:Connect(function()
	isPlaying = not isPlaying
	if isPlaying then
		if not sound.IsPlaying then
			if sound.SoundId == "" then
				playTrack(currentIndex, false)
				return
			end
			sound:Resume()
		end
		tweenVolume(getEffectiveVolume(), 0.25)
	else
		tweenVolume(0, 0.22)
		task.delay(0.24, function()
			if not isPlaying and sound.IsPlaying then
				sound:Pause()
			end
		end)
	end
	refreshUI()
end)

listBtn.Activated:Connect(function() setDrawerOpen(not isDrawerOpen) end)
infoBtn.Activated:Connect(function() setDrawerOpen(not isDrawerOpen) end)
noteBadge.Activated:Connect(function() setDrawerOpen(not isDrawerOpen) end)
hideBtn.Activated:Connect(function() setPlayerMinimized(true) end)
reopenPill.Activated:Connect(function() setPlayerMinimized(false) end)

muteBtn.Activated:Connect(function()
	isMuted = not isMuted
	tweenVolume(getEffectiveVolume(), 0.18)
	refreshUI()
end)

loopBtn.Activated:Connect(function()
	loopSingle = not loopSingle
	sound.Looped = loopSingle
	refreshUI()
end)

local draggingVol = false
local function updateVolumeFromX(screenX: number)
	local absPos = volTrack.AbsolutePosition.X
	local absSize = math.max(volTrack.AbsoluteSize.X, 1)
	local ratio = math.clamp((screenX - absPos) / absSize, 0, 1)
	userVolume = math.clamp(ratio, 0, 1)
	isMuted = (userVolume <= 0.01)
	sound.Volume = getEffectiveVolume()
	refreshUI()
end

volTrack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingVol = true
		updateVolumeFromX(input.Position.X)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if draggingVol and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		updateVolumeFromX(input.Position.X)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingVol = false
	end
end)

sound.Ended:Connect(function()
	if not loopSingle and isPlaying then
		playTrack(currentIndex + 1, false)
	end
end)

-- Smooth equalizer animation on both full bar and minimized pill
local eqT = 0
RunService.RenderStepped:Connect(function(dt)
	if sound.IsPlaying and sound.TimeLength > 0.1 then
		local frac = math.clamp(sound.TimePosition / sound.TimeLength, 0, 1)
		progFill.Size = UDim2.new(frac, 0, 1, 0)
	end
	if isPlaying and not isMuted then
		eqT += dt * 4.5
		for b, bar in ipairs(eqBars) do
			local h = 6 + math.round((math.sin(eqT + b * 1.4) * 0.5 + 0.5) * 9)
			bar.Size = UDim2.fromOffset(3, h)
			bar.BackgroundColor3 = COL_SAKURA
		end
		for b, bar in ipairs(miniEqBars) do
			local h = 4 + math.round((math.sin(eqT + b * 1.4) * 0.5 + 0.5) * 7)
			bar.Size = UDim2.fromOffset(2, h)
			bar.BackgroundColor3 = COL_SAKURA
		end
	else
		for _, bar in ipairs(eqBars) do
			bar.Size = UDim2.fromOffset(3, 4)
			bar.BackgroundColor3 = COL_SUBTEXT
		end
		for _, bar in ipairs(miniEqBars) do
			bar.Size = UDim2.fromOffset(2, 3)
			bar.BackgroundColor3 = COL_SUBTEXT
		end
	end
end)

refreshUI()
task.delay(0.8, function()
	playTrack(1, false)
end)
