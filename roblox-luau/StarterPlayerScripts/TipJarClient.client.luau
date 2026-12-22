-- Aesthetic Sunset-Gold Robux Tip Jar ("Toples Robux") UI & Celebration Toast Controller
-- Supports gifting 15, 30, and 70 Robux to any player's verified Game Pass + managing your own Tip Jar!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local lakeTobaRS = ReplicatedStorage:WaitForChild("LakeToba", 15)
local remotes = lakeTobaRS and lakeTobaRS:WaitForChild("TipJarRemotes", 15)
if not remotes then return end

local OpenTipJarUI: RemoteEvent      = remotes:WaitForChild("OpenTipJarUI")
local RequestGift: RemoteEvent       = remotes:WaitForChild("RequestGift")
local MoveMyJar: RemoteEvent         = remotes:WaitForChild("MoveMyJar")
local GiftBroadcast: RemoteEvent     = remotes:WaitForChild("GiftBroadcast")
local SavePassConfig: RemoteFunction = remotes:WaitForChild("SavePassConfig")
local GetServerJars: RemoteFunction  = remotes:WaitForChild("GetServerJars")

-- Colors (warm sunset glassmorphism matching Lake Toba Sakura theme!)
local BG_DARK     = Color3.fromRGB(24, 19, 25)
local BG_CARD     = Color3.fromRGB(36, 28, 36)
local BG_INPUT    = Color3.fromRGB(18, 14, 20)
local GOLD_ACCENT = Color3.fromRGB(255, 204, 102)
local SAKURA_PINK = Color3.fromRGB(255, 168, 210)
local CORAL_AMBER = Color3.fromRGB(248, 126, 98)
local TEXT_MAIN   = Color3.fromRGB(255, 248, 240)
local TEXT_MUTED  = Color3.fromRGB(196, 182, 190)
local GREEN_OK    = Color3.fromRGB(118, 232, 152)

local TIER_INFO = {
	{ amount = 15, title = "Gift Kecil",   color = SAKURA_PINK,  badge = "15 R$", net = 9,  tax = 2 },
	{ amount = 30, title = "Gift Spesial", color = GOLD_ACCENT,  badge = "30 R$", net = 18, tax = 3 },
	{ amount = 70, title = "Gift Sultan",  color = CORAL_AMBER,  badge = "70 R$", net = 42, tax = 7 },
}

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "LakeTobaTipJarGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transp: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transp or 0.25
	s.Parent = parent
	return s
end

-- =====================================================================
-- 1. SLEEK COMPACT HUD BUTTON (Top-Right: "Toples Robux")
-- =====================================================================
local hudBtn = Instance.new("TextButton")
hudBtn.Name = "OpenJarHudBtn"
hudBtn.Size = UDim2.fromOffset(132, 38)
hudBtn.Position = UDim2.new(1, -148, 0, 14)
hudBtn.BackgroundColor3 = BG_DARK
hudBtn.BackgroundTransparency = 0.14
hudBtn.Font = Enum.Font.GothamBold
hudBtn.Text = "Toples Robux"
hudBtn.TextColor3 = GOLD_ACCENT
hudBtn.TextSize = 13
hudBtn.AutoButtonColor = true
hudBtn.Parent = screenGui
addCorner(hudBtn, 19)
addStroke(hudBtn, GOLD_ACCENT, 1.5, 0.2)

-- =====================================================================
-- 2. CELEBRATORY TOAST BANNER (Top-Center)
-- =====================================================================
local toastFrame = Instance.new("Frame")
toastFrame.Name = "ToastBanner"
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Position = UDim2.new(0.5, 0, 0, -70)
toastFrame.Size = UDim2.fromOffset(440, 48)
toastFrame.BackgroundColor3 = BG_DARK
toastFrame.BackgroundTransparency = 0.08
toastFrame.Visible = false
toastFrame.ZIndex = 20
toastFrame.Parent = screenGui
addCorner(toastFrame, 24)
local toastStroke = addStroke(toastFrame, GOLD_ACCENT, 1.8, 0.1)

local toastLabel = Instance.new("TextLabel")
toastLabel.Size = UDim2.new(1, -28, 1, 0)
toastLabel.Position = UDim2.fromOffset(14, 0)
toastLabel.BackgroundTransparency = 1
toastLabel.Font = Enum.Font.GothamBold
toastLabel.Text = ""
toastLabel.TextColor3 = TEXT_MAIN
toastLabel.TextSize = 13
toastLabel.TextWrapped = true
toastLabel.ZIndex = 21
toastLabel.Parent = toastFrame

local toastSerial = 0
local function showToast(msg: string, accentColor: Color3?)
	toastSerial += 1
	local mySerial = toastSerial
	toastLabel.Text = msg
	toastStroke.Color = accentColor or GOLD_ACCENT
	toastFrame.Visible = true
	toastFrame.Position = UDim2.new(0.5, 0, 0, -64)
	TweenService:Create(toastFrame, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 18),
	}):Play()

	task.delay(4.2, function()
		if toastSerial ~= mySerial then return end
		local tw = TweenService:Create(toastFrame, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -64),
		})
		tw:Play()
		tw.Completed:Wait()
		if toastSerial == mySerial then
			toastFrame.Visible = false
		end
	end)
end

-- =====================================================================
-- 3. MAIN MODAL PANEL (Gift Robux / Kelola Toples / Daftar Player)
-- =====================================================================
local modal = Instance.new("Frame")
modal.Name = "TipJarModal"
modal.AnchorPoint = Vector2.new(0.5, 0.5)
modal.Position = UDim2.fromScale(0.5, 0.5)
modal.Size = UDim2.fromOffset(456, 392)
modal.BackgroundColor3 = BG_DARK
modal.BackgroundTransparency = 0.06
modal.Visible = false
modal.ZIndex = 10
modal.Parent = screenGui
addCorner(modal, 18)
addStroke(modal, GOLD_ACCENT, 1.8, 0.25)

-- Header
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 56)
header.BackgroundTransparency = 1
header.ZIndex = 11
header.Parent = modal

local headerTitle = Instance.new("TextLabel")
headerTitle.Position = UDim2.fromOffset(20, 10)
headerTitle.Size = UDim2.new(1, -68, 0, 22)
headerTitle.BackgroundTransparency = 1
headerTitle.Font = Enum.Font.GothamBold
headerTitle.Text = "Toples Robux"
headerTitle.TextColor3 = GOLD_ACCENT
headerTitle.TextSize = 17
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.ZIndex = 12
headerTitle.Parent = header

local headerSub = Instance.new("TextLabel")
headerSub.Position = UDim2.fromOffset(20, 32)
headerSub.Size = UDim2.new(1, -68, 0, 18)
headerSub.BackgroundTransparency = 1
headerSub.Font = Enum.Font.Gotham
headerSub.Text = "Gift 15 • 30 • 70 Robux langsung ke toples player"
headerSub.TextColor3 = TEXT_MUTED
headerSub.TextSize = 12
headerSub.TextXAlignment = Enum.TextXAlignment.Left
headerSub.ZIndex = 12
headerSub.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(32, 32)
closeBtn.Position = UDim2.new(1, -44, 0, 12)
closeBtn.BackgroundColor3 = BG_CARD
closeBtn.Font = Enum.Font.GothamBold
closeBtn.Text = "X"
closeBtn.TextColor3 = TEXT_MAIN
closeBtn.TextSize = 14
closeBtn.ZIndex = 12
closeBtn.Parent = header
addCorner(closeBtn, 16)

-- Navigation Tabs (visible when opened via HUD or own jar)
local tabBar = Instance.new("Frame")
tabBar.Position = UDim2.fromOffset(18, 58)
tabBar.Size = UDim2.new(1, -36, 0, 34)
tabBar.BackgroundColor3 = BG_INPUT
tabBar.ZIndex = 11
tabBar.Parent = modal
addCorner(tabBar, 10)

local tabMyJar = Instance.new("TextButton")
tabMyJar.Size = UDim2.new(0.5, -4, 1, -6)
tabMyJar.Position = UDim2.fromOffset(3, 3)
tabMyJar.BackgroundColor3 = BG_CARD
tabMyJar.Font = Enum.Font.GothamBold
tabMyJar.Text = "Kelola Toplesku"
tabMyJar.TextColor3 = GOLD_ACCENT
tabMyJar.TextSize = 13
tabMyJar.ZIndex = 12
tabMyJar.Parent = tabBar
addCorner(tabMyJar, 8)

local tabPlayers = Instance.new("TextButton")
tabPlayers.Size = UDim2.new(0.5, -4, 1, -6)
tabPlayers.Position = UDim2.new(0.5, 1, 0, 3)
tabPlayers.BackgroundColor3 = BG_INPUT
tabPlayers.Font = Enum.Font.GothamBold
tabPlayers.Text = "Gift ke Player Lain"
tabPlayers.TextColor3 = TEXT_MUTED
tabPlayers.TextSize = 13
tabPlayers.ZIndex = 12
tabPlayers.Parent = tabBar
addCorner(tabPlayers, 8)

-- Content Pages
local pageGift = Instance.new("Frame")
pageGift.Position = UDim2.fromOffset(18, 62)
pageGift.Size = UDim2.new(1, -36, 1, -76)
pageGift.BackgroundTransparency = 1
pageGift.Visible = false
pageGift.ZIndex = 11
pageGift.Parent = modal

local pageOwner = Instance.new("Frame")
pageOwner.Position = UDim2.fromOffset(18, 100)
pageOwner.Size = UDim2.new(1, -36, 1, -112)
pageOwner.BackgroundTransparency = 1
pageOwner.Visible = false
pageOwner.ZIndex = 11
pageOwner.Parent = modal

local pageList = Instance.new("ScrollingFrame")
pageList.Position = UDim2.fromOffset(18, 100)
pageList.Size = UDim2.new(1, -36, 1, -112)
pageList.BackgroundTransparency = 1
pageList.BorderSizePixel = 0
pageList.ScrollBarThickness = 5
pageList.CanvasSize = UDim2.new(0, 0, 0, 0)
pageList.AutomaticCanvasSize = Enum.AutomaticSize.Y
pageList.Visible = false
pageList.ZIndex = 11
pageList.Parent = modal
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.Parent = pageList

-- =====================================================================
-- PAGE A: GIFT ROBUX TO TARGET PLAYER (15, 30, 70 R$)
-- =====================================================================
local targetBanner = Instance.new("Frame")
targetBanner.Size = UDim2.new(1, 0, 0, 62)
targetBanner.BackgroundColor3 = BG_CARD
targetBanner.ZIndex = 12
targetBanner.Parent = pageGift
addCorner(targetBanner, 12)
addStroke(targetBanner, SAKURA_PINK, 1.2, 0.45)

local targetAvatar = Instance.new("ImageLabel")
targetAvatar.Size = UDim2.fromOffset(46, 46)
targetAvatar.Position = UDim2.fromOffset(10, 8)
targetAvatar.BackgroundColor3 = BG_INPUT
targetAvatar.BorderSizePixel = 0
targetAvatar.ZIndex = 13
targetAvatar.Parent = targetBanner
addCorner(targetAvatar, 23)

local targetNameLbl = Instance.new("TextLabel")
targetNameLbl.Position = UDim2.fromOffset(66, 10)
targetNameLbl.Size = UDim2.new(1, -76, 0, 22)
targetNameLbl.BackgroundTransparency = 1
targetNameLbl.Font = Enum.Font.GothamBold
targetNameLbl.Text = "Target Player"
targetNameLbl.TextColor3 = TEXT_MAIN
targetNameLbl.TextSize = 15
targetNameLbl.TextXAlignment = Enum.TextXAlignment.Left
targetNameLbl.ZIndex = 13
targetNameLbl.Parent = targetBanner

local targetTotalLbl = Instance.new("TextLabel")
targetTotalLbl.Position = UDim2.fromOffset(66, 33)
targetTotalLbl.Size = UDim2.new(1, -76, 0, 20)
targetTotalLbl.BackgroundTransparency = 1
targetTotalLbl.Font = Enum.Font.GothamSemibold
targetTotalLbl.Text = "Total di toples: 0 R$"
targetTotalLbl.TextColor3 = GOLD_ACCENT
targetTotalLbl.TextSize = 13
targetTotalLbl.TextXAlignment = Enum.TextXAlignment.Left
targetTotalLbl.ZIndex = 13
targetTotalLbl.Parent = targetBanner

-- 3 Gift Tier Cards (15, 30, 70 R$)
local cardsRow = Instance.new("Frame")
cardsRow.Position = UDim2.fromOffset(0, 76)
cardsRow.Size = UDim2.new(1, 0, 0, 148)
cardsRow.BackgroundTransparency = 1
cardsRow.ZIndex = 12
cardsRow.Parent = pageGift
local cardsLayout = Instance.new("UIListLayout")
cardsLayout.FillDirection = Enum.FillDirection.Horizontal
cardsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
cardsLayout.Padding = UDim.new(0, 10)
cardsLayout.Parent = cardsRow

local currentTargetSummary: any = nil
local giftButtons: { [number]: { btn: TextButton, statusLbl: TextLabel } } = {}

for _, info in ipairs(TIER_INFO) do
	local btn = Instance.new("TextButton")
	btn.Name = "GiftBtn_" .. info.amount
	btn.Size = UDim2.new(0.333, -7, 1, 0)
	btn.BackgroundColor3 = BG_CARD
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.ZIndex = 12
	btn.Parent = cardsRow
	addCorner(btn, 14)
	addStroke(btn, info.color, 1.8, 0.2)

	local priceLbl = Instance.new("TextLabel")
	priceLbl.Position = UDim2.fromOffset(0, 18)
	priceLbl.Size = UDim2.new(1, 0, 0, 32)
	priceLbl.BackgroundTransparency = 1
	priceLbl.Font = Enum.Font.GothamBlack
	priceLbl.Text = info.badge
	priceLbl.TextColor3 = info.color
	priceLbl.TextSize = 23
	priceLbl.ZIndex = 13
	priceLbl.Parent = btn

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(0, 52)
	nameLbl.Size = UDim2.new(1, 0, 0, 20)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.Text = info.title
	nameLbl.TextColor3 = TEXT_MAIN
	nameLbl.TextSize = 13
	nameLbl.ZIndex = 13
	nameLbl.Parent = btn

	local splitLbl = Instance.new("TextLabel")
	splitLbl.Position = UDim2.fromOffset(6, 76)
	splitLbl.Size = UDim2.new(1, -12, 0, 30)
	splitLbl.BackgroundTransparency = 1
	splitLbl.Font = Enum.Font.Gotham
	splitLbl.Text = string.format("Penerima ~%d R$\nPajak map ~%d R$", info.net, info.tax)
	splitLbl.TextColor3 = TEXT_MUTED
	splitLbl.TextSize = 10
	splitLbl.TextWrapped = true
	splitLbl.ZIndex = 13
	splitLbl.Parent = btn

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Position = UDim2.fromOffset(8, 114)
	statusLbl.Size = UDim2.new(1, -16, 0, 24)
	statusLbl.BackgroundColor3 = BG_INPUT
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.Text = "Kirim Gift"
	statusLbl.TextColor3 = GREEN_OK
	statusLbl.TextSize = 11
	statusLbl.ZIndex = 13
	statusLbl.Parent = btn
	addCorner(statusLbl, 8)

	btn.MouseButton1Click:Connect(function()
		if not currentTargetSummary then return end
		RequestGift:FireServer(currentTargetSummary.userId, info.amount)
	end)

	giftButtons[info.amount] = { btn = btn, statusLbl = statusLbl }
end

local taxNote = Instance.new("TextLabel")
taxNote.Position = UDim2.fromOffset(0, 234)
taxNote.Size = UDim2.new(1, 0, 0, 36)
taxNote.BackgroundTransparency = 1
taxNote.Font = Enum.Font.Gotham
taxNote.Text = "Pembagian resmi Roblox: 60% masuk ke pemilik toples • 10% pajak pemilik map • 30% biaya platform Roblox."
taxNote.TextColor3 = TEXT_MUTED
taxNote.TextSize = 11
taxNote.TextWrapped = true
taxNote.ZIndex = 12
taxNote.Parent = pageGift

local backToListBtn = Instance.new("TextButton")
backToListBtn.Position = UDim2.fromOffset(0, 276)
backToListBtn.Size = UDim2.new(1, 0, 0, 32)
backToListBtn.BackgroundColor3 = BG_CARD
backToListBtn.Font = Enum.Font.GothamBold
backToListBtn.Text = "Lihat Semua Toples Player di Server"
backToListBtn.TextColor3 = SAKURA_PINK
backToListBtn.TextSize = 12
backToListBtn.ZIndex = 12
backToListBtn.Parent = pageGift
addCorner(backToListBtn, 10)

-- =====================================================================
-- PAGE B: OWNER JAR MANAGEMENT (Set Game Pass IDs 15 / 30 / 70 + Move Jar)
-- =====================================================================
local ownerHelp = Instance.new("TextLabel")
ownerHelp.Size = UDim2.new(1, 0, 0, 34)
ownerHelp.BackgroundTransparency = 1
ownerHelp.Font = Enum.Font.Gotham
ownerHelp.Text = "Pasang ID Game Pass milikmu (harga tepat 15, 30, & 70 R$) agar player lain bisa gift Robux langsung ke toplesmu:"
ownerHelp.TextColor3 = TEXT_MUTED
ownerHelp.TextSize = 11
ownerHelp.TextWrapped = true
ownerHelp.TextXAlignment = Enum.TextXAlignment.Left
ownerHelp.ZIndex = 12
ownerHelp.Parent = pageOwner

local passInputs: { [number]: TextBox } = {}
local passStatuses: { [number]: TextLabel } = {}

for idx, info in ipairs(TIER_INFO) do
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(0, 40 + (idx - 1) * 48)
	row.Size = UDim2.new(1, 0, 0, 42)
	row.BackgroundColor3 = BG_CARD
	row.ZIndex = 12
	row.Parent = pageOwner
	addCorner(row, 10)

	local tag = Instance.new("TextLabel")
	tag.Position = UDim2.fromOffset(10, 6)
	tag.Size = UDim2.fromOffset(58, 30)
	tag.BackgroundColor3 = BG_INPUT
	tag.Font = Enum.Font.GothamBlack
	tag.Text = info.badge
	tag.TextColor3 = info.color
	tag.TextSize = 13
	tag.ZIndex = 13
	tag.Parent = row
	addCorner(tag, 8)

	local box = Instance.new("TextBox")
	box.Position = UDim2.fromOffset(76, 6)
	box.Size = UDim2.new(1, -210, 0, 30)
	box.BackgroundColor3 = BG_INPUT
	box.Font = Enum.Font.GothamSemibold
	box.PlaceholderText = "Game Pass ID (" .. info.amount .. " R$)"
	box.PlaceholderColor3 = Color3.fromRGB(115, 105, 118)
	box.Text = ""
	box.TextColor3 = TEXT_MAIN
	box.TextSize = 12
	box.ClearTextOnFocus = false
	box.ZIndex = 13
	box.Parent = row
	addCorner(box, 8)

	local st = Instance.new("TextLabel")
	st.Position = UDim2.new(1, -128, 0, 6)
	st.Size = UDim2.fromOffset(120, 30)
	st.BackgroundTransparency = 1
	st.Font = Enum.Font.GothamBold
	st.Text = "Belum diatur"
	st.TextColor3 = TEXT_MUTED
	st.TextSize = 10
	st.TextWrapped = true
	st.TextXAlignment = Enum.TextXAlignment.Right
	st.ZIndex = 13
	st.Parent = row

	passInputs[info.amount] = box
	passStatuses[info.amount] = st
end

local ownerActionRow = Instance.new("Frame")
ownerActionRow.Position = UDim2.fromOffset(0, 192)
ownerActionRow.Size = UDim2.new(1, 0, 0, 38)
ownerActionRow.BackgroundTransparency = 1
ownerActionRow.ZIndex = 12
ownerActionRow.Parent = pageOwner

local saveBtn = Instance.new("TextButton")
saveBtn.Size = UDim2.new(0.52, -4, 1, 0)
saveBtn.BackgroundColor3 = GOLD_ACCENT
saveBtn.Font = Enum.Font.GothamBold
saveBtn.Text = "Simpan & Verifikasi"
saveBtn.TextColor3 = BG_DARK
saveBtn.TextSize = 13
saveBtn.ZIndex = 13
saveBtn.Parent = ownerActionRow
addCorner(saveBtn, 10)

local moveBtn = Instance.new("TextButton")
moveBtn.Size = UDim2.new(0.48, -4, 1, 0)
moveBtn.Position = UDim2.new(0.52, 4, 0, 0)
moveBtn.BackgroundColor3 = BG_CARD
moveBtn.Font = Enum.Font.GothamBold
moveBtn.Text = "Pindah Toples ke Sini"
moveBtn.TextColor3 = SAKURA_PINK
moveBtn.TextSize = 12
moveBtn.ZIndex = 13
moveBtn.Parent = ownerActionRow
addCorner(moveBtn, 10)
addStroke(moveBtn, SAKURA_PINK, 1.2, 0.35)

local ownerFeedback = Instance.new("TextLabel")
ownerFeedback.Position = UDim2.fromOffset(0, 238)
ownerFeedback.Size = UDim2.new(1, 0, 0, 36)
ownerFeedback.BackgroundTransparency = 1
ownerFeedback.Font = Enum.Font.Gotham
ownerFeedback.Text = "Info: Pembagian otomatis Roblox = 60% kamu terima, 10% pajak pemilik map, 30% biaya Roblox."
ownerFeedback.TextColor3 = TEXT_MUTED
ownerFeedback.TextSize = 11
ownerFeedback.TextWrapped = true
ownerFeedback.ZIndex = 12
ownerFeedback.Parent = pageOwner

-- =====================================================================
-- VIEW SWITCHING & DATA BINDING
-- =====================================================================
local function populateOwnerForm(summary: any)
	if not summary then return end
	headerTitle.Text = "Kelola Toples " .. summary.displayName
	headerSub.Text = string.format("Total diterima: R$ %d  •  Total memberi gift: R$ %d", summary.totalReceived or 0, summary.totalGifted or 0)
	for _, info in ipairs(TIER_INFO) do
		local id = (summary.passes and summary.passes[tostring(info.amount)]) or 0
		passInputs[info.amount].Text = if id > 0 then tostring(id) else ""
		if id > 0 then
			passStatuses[info.amount].Text = "Aktif (" .. info.amount .. " R$)"
			passStatuses[info.amount].TextColor3 = GREEN_OK
		else
			passStatuses[info.amount].Text = "Belum diatur"
			passStatuses[info.amount].TextColor3 = TEXT_MUTED
		end
	end
end

local function openGiftPage(summary: any)
	currentTargetSummary = summary
	modal.Visible = true
	tabBar.Visible = false
	pageOwner.Visible = false
	pageList.Visible = false
	pageGift.Visible = true

	headerTitle.Text = "Gift Robux ke " .. summary.displayName
	headerSub.Text = "Pilih nominal gift untuk dimasukkan ke toplesnya"
	targetNameLbl.Text = summary.displayName .. " (@" .. summary.name .. ")"
	targetTotalLbl.Text = string.format("Total di toples: R$ %d", summary.totalReceived or 0)

	targetAvatar.Image = ""
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(summary.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok and img then targetAvatar.Image = img end
	end)

	for _, info in ipairs(TIER_INFO) do
		local passId = (summary.passes and summary.passes[tostring(info.amount)]) or 0
		local rec = giftButtons[info.amount]
		if passId > 0 then
			rec.statusLbl.Text = "Kirim " .. info.amount .. " R$"
			rec.statusLbl.TextColor3 = GREEN_OK
			rec.btn.BackgroundTransparency = 0
		else
			rec.statusLbl.Text = "Belum dipasang"
			rec.statusLbl.TextColor3 = TEXT_MUTED
			rec.btn.BackgroundTransparency = 0.35
		end
	end
end

local function refreshPlayerList()
	for _, ch in ipairs(pageList:GetChildren()) do
		if ch:IsA("Frame") then ch:Destroy() end
	end
	local ok, jars = pcall(function()
		return GetServerJars:InvokeServer()
	end)
	if not ok or type(jars) ~= "table" then return end

	for _, sum in ipairs(jars) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -6, 0, 56)
		row.BackgroundColor3 = BG_CARD
		row.ZIndex = 12
		row.Parent = pageList
		addCorner(row, 12)

		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(40, 40)
		img.Position = UDim2.fromOffset(8, 8)
		img.BackgroundColor3 = BG_INPUT
		img.BorderSizePixel = 0
		img.ZIndex = 13
		img.Parent = row
		addCorner(img, 20)
		task.spawn(function()
			local okImg, thumb = pcall(function()
				return Players:GetUserThumbnailAsync(sum.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if okImg and thumb and img.Parent then img.Image = thumb end
		end)

		local nm = Instance.new("TextLabel")
		nm.Position = UDim2.fromOffset(56, 8)
		nm.Size = UDim2.new(1, -156, 0, 20)
		nm.BackgroundTransparency = 1
		nm.Font = Enum.Font.GothamBold
		nm.Text = sum.displayName .. (if sum.userId == player.UserId then " (Kamu)" else "")
		nm.TextColor3 = TEXT_MAIN
		nm.TextSize = 13
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.ZIndex = 13
		nm.Parent = row

		local activeCount = 0
		for _, t in ipairs(TIER_INFO) do
			if (sum.passes[tostring(t.amount)] or 0) > 0 then activeCount += 1 end
		end
		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromOffset(56, 29)
		sub.Size = UDim2.new(1, -156, 0, 18)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.Gotham
		sub.Text = string.format("R$ %d diterima • %d/3 tier aktif", sum.totalReceived or 0, activeCount)
		sub.TextColor3 = GOLD_ACCENT
		sub.TextSize = 11
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.ZIndex = 13
		sub.Parent = row

		local actionBtn = Instance.new("TextButton")
		actionBtn.Size = UDim2.fromOffset(88, 32)
		actionBtn.Position = UDim2.new(1, -96, 0.5, -16)
		actionBtn.BackgroundColor3 = if sum.userId == player.UserId then BG_INPUT else GOLD_ACCENT
		actionBtn.Font = Enum.Font.GothamBold
		actionBtn.Text = if sum.userId == player.UserId then "Atur" else "Gift R$"
		actionBtn.TextColor3 = if sum.userId == player.UserId then GOLD_ACCENT else BG_DARK
		actionBtn.TextSize = 12
		actionBtn.ZIndex = 13
		actionBtn.Parent = row
		addCorner(actionBtn, 9)

		actionBtn.MouseButton1Click:Connect(function()
			if sum.userId == player.UserId then
				populateOwnerForm(sum)
				tabBar.Visible = true
				pageGift.Visible = false
				pageList.Visible = false
				pageOwner.Visible = true
				tabMyJar.BackgroundColor3 = BG_CARD
				tabMyJar.TextColor3 = GOLD_ACCENT
				tabPlayers.BackgroundColor3 = BG_INPUT
				tabPlayers.TextColor3 = TEXT_MUTED
			else
				openGiftPage(sum)
			end
		end)
	end
end

local function openOwnerHub(startOnList: boolean?)
	modal.Visible = true
	tabBar.Visible = true
	pageGift.Visible = false

	local ok, jars = pcall(function() return GetServerJars:InvokeServer() end)
	if ok and type(jars) == "table" then
		for _, sum in ipairs(jars) do
			if sum.userId == player.UserId then
				populateOwnerForm(sum)
				break
			end
		end
	end

	if startOnList then
		pageOwner.Visible = false
		pageList.Visible = true
		tabPlayers.BackgroundColor3 = BG_CARD
		tabPlayers.TextColor3 = GOLD_ACCENT
		tabMyJar.BackgroundColor3 = BG_INPUT
		tabMyJar.TextColor3 = TEXT_MUTED
		refreshPlayerList()
	else
		pageList.Visible = false
		pageOwner.Visible = true
		tabMyJar.BackgroundColor3 = BG_CARD
		tabMyJar.TextColor3 = GOLD_ACCENT
		tabPlayers.BackgroundColor3 = BG_INPUT
		tabPlayers.TextColor3 = TEXT_MUTED
	end
end

-- Button Connections
hudBtn.MouseButton1Click:Connect(function()
	if modal.Visible then
		modal.Visible = false
	else
		openOwnerHub(false)
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	modal.Visible = false
end)

tabMyJar.MouseButton1Click:Connect(function()
	openOwnerHub(false)
end)

tabPlayers.MouseButton1Click:Connect(function()
	openOwnerHub(true)
end)

backToListBtn.MouseButton1Click:Connect(function()
	openOwnerHub(true)
end)

saveBtn.MouseButton1Click:Connect(function()
	saveBtn.Text = "Memverifikasi..."
	local payload = {
		["15"] = passInputs[15].Text,
		["30"] = passInputs[30].Text,
		["70"] = passInputs[70].Text,
	}
	local ok, res = pcall(function()
		return SavePassConfig:InvokeServer(payload)
	end)
	saveBtn.Text = "Simpan & Verifikasi"
	if ok and type(res) == "table" then
		if res.summary then
			populateOwnerForm(res.summary)
		end
		if type(res.results) == "table" then
			for _, info in ipairs(TIER_INFO) do
				local msg = res.results[tostring(info.amount)]
				if msg then
					passStatuses[info.amount].Text = msg
					passStatuses[info.amount].TextColor3 = if string.find(msg, "Aktif") then GREEN_OK elseif string.find(msg, "Kosong") then TEXT_MUTED else CORAL_AMBER
				end
			end
		end
		if res.ok then
			ownerFeedback.Text = "Berhasil! Toples Robux kamu sudah aktif & siap menerima gift."
			ownerFeedback.TextColor3 = GREEN_OK
			showToast("Toples Robux kamu berhasil diperbarui!", GREEN_OK)
		else
			ownerFeedback.Text = "Beberapa ID belum valid — pastikan Game Pass milikmu sendiri, On-Sale, & harga tepat 15/30/70 R$."
			ownerFeedback.TextColor3 = CORAL_AMBER
		end
	end
end)

moveBtn.MouseButton1Click:Connect(function()
	MoveMyJar:FireServer()
	modal.Visible = false
	showToast("Toples Robux dipindahkan tepat di depanmu!", SAKURA_PINK)
end)

-- Remote Listeners
OpenTipJarUI.OnClientEvent:Connect(function(summary: any, isOwner: boolean)
	if isOwner then
		populateOwnerForm(summary)
		openOwnerHub(false)
	else
		openGiftPage(summary)
	end
end)

GiftBroadcast.OnClientEvent:Connect(function(payload: any)
	if type(payload) ~= "table" then return end
	if payload.kind == "notice" and payload.text then
		showToast(payload.text, CORAL_AMBER)
	elseif payload.kind == "gift" then
		local msg = string.format("%s baru saja memberi Gift %d R$ ke Toples %s!", payload.buyerName, payload.amount, payload.targetName)
		showToast(msg, GOLD_ACCENT)
		if currentTargetSummary and currentTargetSummary.userId == payload.targetUserId then
			currentTargetSummary.totalReceived = payload.newTotal
			targetTotalLbl.Text = string.format("Total di toples: R$ %d", payload.newTotal)
		end
	end
end)
