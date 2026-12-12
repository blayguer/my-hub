--[[
============================================================================
  MY HUB  ·  loader.lua   (v2 - gallery cards)
----------------------------------------------------------------------------
  واجهة على شكل macOS: sidebar على اليسار + كارتات فيها:
      [ صورة السكريبت ]
      اسم السكريبت
      اسم الماب / اللعبة

  كلشي كيجي من GitHub:
      manifest.lua  ->  قائمة التابات والسكريبتات والصور
      scripts/*.lua ->  كود السكريبت
      thumbs/*.png  ->  الصور (كيتحولو لـ rbxasset محلياً)
============================================================================
]]

local CONFIG = {
	HubName      = "My Hub",
	RawBase      = "https://raw.githubusercontent.com/blayguer/my-hub/main/",
	ManifestFile = "manifest.lua",
	CacheFolder  = "MyHubCache",

	Keybind      = Enum.KeyCode.RightControl,
	WindowWidth  = 940,
	WindowHeight = 620,
}

local Theme = {
	bg        = Color3.fromRGB(30, 30, 32),
	panel     = Color3.fromRGB(42, 42, 46),
	panelOpen = Color3.fromRGB(54, 54, 60),
	sidebar   = Color3.fromRGB(23, 23, 25),
	text      = Color3.fromRGB(245, 245, 247),
	subtext   = Color3.fromRGB(148, 148, 156),
	accent    = Color3.fromRGB(10, 132, 255),
	stroke    = Color3.fromRGB(62, 62, 68),
	red       = Color3.fromRGB(255, 95, 87),
	yellow    = Color3.fromRGB(254, 188, 46),
	green     = Color3.fromRGB(40, 200, 64),
}

local Players     = game:GetService("Players")
local UIS         = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui  = game:GetService("StarterGui")

--// helpers ---------------------------------------------------------------

local function uniq()
	return tostring(os.time()) .. "-" .. tostring(math.random(1000, 9999))
end

local function withBust(url)
	return url .. (url:find("?", 1, true) and "&" or "?") .. "t=" .. uniq()
end

local function isUrl(text)
	return type(text) == "string" and text:match("^https?://") ~= nil
end

local function httpGet(url)
	local ok, response = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(response) == "string" and #response > 0 then
		return response
	end
	return nil, tostring(response)
end

local function cachePath(name)
	return CONFIG.CacheFolder .. "/" .. name
end

local function readCache(name)
	if type(readfile) ~= "function" then
		return nil
	end
	local ok, data = pcall(readfile, cachePath(name))
	if ok and type(data) == "string" and #data > 0 then
		return data
	end
	return nil
end

local function writeCache(name, data)
	if type(writefile) ~= "function" then
		return
	end
	pcall(function()
		if type(makefolder) == "function" then
			makefolder(CONFIG.CacheFolder)
		end
	end)
	pcall(writefile, cachePath(name), data)
end

local function safeName(text)
	return (tostring(text or "file"):gsub("[^%w%-_%.]", "_"))
end

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = tostring(title),
			Text = tostring(text),
			Duration = 5,
		})
	end)
end

local function new(class, props, parent)
	local object = Instance.new(class)
	for key, value in pairs(props or {}) do
		object[key] = value
	end
	if parent then
		object.Parent = parent
	end
	return object
end

local function corner(object, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, object)
end

--// manifest --------------------------------------------------------------

local function parseManifest(body)
	local chunk, compileError = loadstring(body, "@hub_manifest")
	if not chunk then
		return nil, "Manifest syntax error: " .. tostring(compileError)
	end
	local ok, result = pcall(chunk)
	if not ok then
		return nil, "Manifest runtime error: " .. tostring(result)
	end
	if type(result) ~= "table" then
		return nil, "Manifest must return a table"
	end
	return result
end

local function fetchManifest()
	local body, httpError = httpGet(withBust(CONFIG.RawBase .. CONFIG.ManifestFile))
	if not body then
		return nil, httpError
	end
	local parsed, parseError = parseManifest(body)
	if parsed then
		writeCache("manifest.lua", body)
	end
	return parsed, parseError
end

local manifest, manifestError = fetchManifest()
local offline = false

if not manifest then
	local cached = readCache("manifest.lua")
	if cached then
		local parsed = parseManifest(cached)
		if parsed then
			manifest, offline = parsed, true
		end
	end
end

if not manifest then
	manifest = { HubName = CONFIG.HubName, Version = "?", Categories = {} }
	offline = true
end

local VERSION = tostring(manifest.Version or "?")

--// الصور ----------------------------------------------------------------

local imageCache = {}
local imageQueue = {}
local activeDownloads = 0
local MAX_DOWNLOADS = 4

local function buildImageUrl(value)
	if not value or value == "" then
		return nil
	end
	if isUrl(value) then
		return value
	end
	return CONFIG.RawBase .. value
end

local function loadImageAsset(value)
	local url = buildImageUrl(value)
	if not url then
		return nil
	end
	if imageCache[url] ~= nil then
		return imageCache[url] or nil
	end

	local fileName = "img_" .. safeName(VERSION) .. "_" .. safeName(url:match("([^/]+)$") or "img.png")
	local path = cachePath(fileName)

	local function toAsset()
		if type(getcustomasset) ~= "function" then
			return nil
		end
		local ok, asset = pcall(getcustomasset, path)
		if ok and type(asset) == "string" and #asset > 0 then
			return asset
		end
		return nil
	end

	if type(isfile) == "function" and isfile(path) then
		local asset = toAsset()
		if asset then
			imageCache[url] = asset
			return asset
		end
	end

	local bytes, err = httpGet(withBust(url))
	if not bytes then
		imageCache[url] = false
		return nil, err
	end

	writeCache(fileName, bytes)
	local asset = toAsset()
	imageCache[url] = asset or false
	return asset
end

local function pumpImages()
	while activeDownloads < MAX_DOWNLOADS and #imageQueue > 0 do
		local job = table.remove(imageQueue, 1)
		activeDownloads += 1

		task.spawn(function()
			local asset, err = loadImageAsset(job.image)
			activeDownloads -= 1

			if asset and job.label and job.label.Parent then
				job.label.Image = asset
				job.label.ImageTransparency = 0
				if job.fallback and job.fallback.Parent then
					job.fallback.Visible = false
				end
			end

			pumpImages()
		end)
	end
end

--// تشغيل السكريبت --------------------------------------------------------

local function runScript(entry, statusLabel)
	local label = tostring(entry.Name or "Script")
	local cachedName = "script_" .. safeName(label)

	local function setStatus(text, color)
		if statusLabel and statusLabel.Parent then
			statusLabel.Text = text
			statusLabel.TextColor3 = color or Theme.subtext
		end
	end

	task.spawn(function()
		if not entry.Url or entry.Url == "" then
			setStatus("no Url", Theme.red)
			return
		end

		setStatus("loading...", Theme.accent)

		local source, httpError = httpGet(withBust(entry.Url))
		if not source then
			source = readCache(cachedName)
		else
			writeCache(cachedName, source)
		end

		if not source then
			setStatus("download failed", Theme.red)
			notify(label, tostring(httpError or "download failed"))
			return
		end

		local chunk, compileError = loadstring(source, "@" .. safeName(label))
		if not chunk then
			setStatus("syntax error", Theme.red)
			notify(label .. " · syntax error", tostring(compileError))
			return
		end

		local ok, runError = pcall(chunk)
		if not ok then
			setStatus("crashed", Theme.red)
			notify(label .. " · crashed", tostring(runError))
			return
		end

		setStatus(tostring(entry.Map or "ran"), Theme.green)
	end)
end

--// الواجهة ---------------------------------------------------------------

local function getGuiParent()
	local ok, hidden = pcall(function()
		return gethui()
	end)
	if ok and hidden then
		return hidden
	end
	local ok2, playerGui = pcall(function()
		return Players.LocalPlayer:WaitForChild("PlayerGui")
	end)
	if ok2 and playerGui then
		return playerGui
	end
	return game:GetService("CoreGui")
end

local gui = new("ScreenGui", {
	Name = "MyHub",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = true,
	DisplayOrder = 999,
})

pcall(function()
	gui.Parent = getGuiParent()
end)

if not gui.Parent then
	gui.Parent = game:GetService("CoreGui")
end

local main = new("Frame", {
	Name = "Window",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(CONFIG.WindowWidth, CONFIG.WindowHeight),
	BackgroundColor3 = Theme.bg,
	BackgroundTransparency = 0.02,
	BorderSizePixel = 0,
	ClipsDescendants = true,
}, gui)

corner(main, 14)

local stroke = new("UIStroke", {
	Color = Theme.stroke,
	Thickness = 1,
	Transparency = 0.4,
}, main)

-- حجم متكيف مع الشاشات الصغيرة
local function fitScale()
	local viewport = main.AbsoluteSize
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local scale = math.min(1, (size.X - 40) / CONFIG.WindowWidth, (size.Y - 40) / CONFIG.WindowHeight)
	local uiScale = main:FindFirstChildOfClass("UIScale")
	if not uiScale then
		uiScale = new("UIScale", {}, main)
	end
	uiScale.Scale = math.clamp(scale, 0.55, 1)
end

-- شريط العنوان
local topbar = new("Frame", {
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundTransparency = 1,
}, main)

local lights = { Theme.red, Theme.yellow, Theme.green }
for index, color in ipairs(lights) do
	local light = new("Frame", {
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.fromOffset(18 + (index - 1) * 20, 17),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, topbar)
	corner(light, 6)
end

local closeButton = new("TextButton", {
	Size = UDim2.fromOffset(12, 12),
	Position = UDim2.fromOffset(18, 17),
	BackgroundTransparency = 1,
	Text = "",
}, topbar)

local titleLabel = new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = tostring(manifest.HubName or CONFIG.HubName),
	TextSize = 14,
	TextColor3 = Theme.text,
}, topbar)

local subtitleLabel = new("TextLabel", {
	Size = UDim2.fromOffset(200, 20),
	Position = UDim2.new(1, -220, 0.5, -10),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "v" .. VERSION .. (offline and "  ·  cached" or ""),
	TextSize = 12,
	TextColor3 = Theme.subtext,
	TextXAlignment = Enum.TextXAlignment.Right,
}, topbar)

-- الجسم
local body = new("Frame", {
	Size = UDim2.new(1, 0, 1, -46),
	Position = UDim2.fromOffset(0, 46),
	BackgroundTransparency = 1,
}, main)

local sidebar = new("Frame", {
	Size = UDim2.new(0, 196, 1, 0),
	BackgroundColor3 = Theme.sidebar,
	BorderSizePixel = 0,
}, body)

local sidebarList = new("Frame", {
	Size = UDim2.new(1, -16, 1, -70),
	Position = UDim2.fromOffset(8, 8),
	BackgroundTransparency = 1,
}, sidebar)

new("Frame", {
	Size = UDim2.new(0, 1, 1, 0),
	Position = UDim2.new(1, -1, 0, 0),
	BackgroundColor3 = Theme.stroke,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
}, sidebar)

new("UIListLayout", {
	Padding = UDim.new(0, 3),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, sidebarList)

new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, sidebarList)

local versionLabel = new("TextLabel", {
	Size = UDim2.new(1, -24, 0, 18),
	Position = UDim2.new(0, 12, 1, -46),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "github.com/blayguer/my-hub",
	TextSize = 10,
	TextColor3 = Color3.fromRGB(96, 96, 104),
	TextXAlignment = Enum.TextXAlignment.Left,
}, sidebar)

local updateButton = new("TextButton", {
	Size = UDim2.new(1, -24, 0, 24),
	Position = UDim2.new(0, 12, 1, -26),
	BackgroundColor3 = Theme.accent,
	Text = "Check for updates",
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Color3.new(1, 1, 1),
	Visible = false,
	BorderSizePixel = 0,
}, sidebar)
corner(updateButton, 6)

local content = new("Frame", {
	Size = UDim2.new(1, -196, 1, 0),
	Position = UDim2.fromOffset(196, 0),
	BackgroundTransparency = 1,
}, body)

local heading = new("TextLabel", {
	Size = UDim2.new(1, -48, 0, 22),
	Position = UDim2.fromOffset(24, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "All scripts",
	TextSize = 16,
	TextColor3 = Theme.text,
	TextXAlignment = Enum.TextXAlignment.Left,
}, content)

local counter = new("TextLabel", {
	Size = UDim2.new(0, 240, 0, 16),
	Position = UDim2.fromOffset(24, 38),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "",
	TextSize = 11,
	TextColor3 = Theme.subtext,
	TextXAlignment = Enum.TextXAlignment.Left,
}, content)

local scroll = new("ScrollingFrame", {
	Size = UDim2.new(1, -32, 1, -70),
	Position = UDim2.fromOffset(16, 62),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = Theme.stroke,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, content)

new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8) }, scroll)

new("UIGridLayout", {
	CellSize = UDim2.fromOffset(168, 210),
	CellPadding = UDim2.fromOffset(12, 12),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Left,
}, scroll)

--// كارت السكريبت ---------------------------------------------------------

local function createCard(entry, layoutOrder)
	local card = new("Frame", {
		Name = "Card",
		Size = UDim2.fromOffset(168, 210),
		BackgroundColor3 = Theme.panel,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder,
		ClipsDescendants = true,
	}, scroll)

	corner(card, 10)

	local cardStroke = new("UIStroke", {
		Color = Theme.stroke,
		Thickness = 1,
		Transparency = 0.5,
	}, card)

	local thumbHolder = new("Frame", {
		Size = UDim2.new(1, 0, 0, 112),
		BackgroundColor3 = Color3.fromRGB(56, 56, 62),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, card)
	corner(thumbHolder, 8)

	local fallback = new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = string.upper(string.sub(tostring(entry.Name or "?"), 1, 1)),
		TextSize = 34,
		TextColor3 = Color3.fromRGB(120, 120, 128),
	}, thumbHolder)

	local thumb = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
	}, thumbHolder)

	thumbHolder.BackgroundTransparency = 1

	local nameLabel = new("TextLabel", {
		Size = UDim2.new(1, -20, 0, 18),
		Position = UDim2.fromOffset(10, 122),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = tostring(entry.Name or "Script"),
		TextSize = 13,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)

	local mapLabel = new("TextLabel", {
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.fromOffset(10, 141),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = tostring(entry.Map or "Universal"),
		TextSize = 11,
		TextColor3 = Theme.subtext,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)

	local statusLabel = new("TextLabel", {
		Size = UDim2.new(1, -20, 0, 14),
		Position = UDim2.fromOffset(10, 182),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = entry.Description and tostring(entry.Description) or "Click to run",
		TextSize = 10,
		TextColor3 = Theme.subtext,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)

	local click = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 5,
	}, card)

	click.MouseEnter:Connect(function()
		TweenService:Create(cardStroke, TweenInfo.new(0.15), { Color = Theme.accent, Transparency = 0 }):Play()
		TweenService:Create(card, TweenInfo.new(0.15), { BackgroundColor3 = Theme.panelOpen }):Play()
	end)

	click.MouseLeave:Connect(function()
		TweenService:Create(cardStroke, TweenInfo.new(0.15), { Color = Theme.stroke, Transparency = 0.5 }):Play()
		TweenService:Create(card, TweenInfo.new(0.15), { BackgroundColor3 = Theme.panel }):Play()
	end)

	click.MouseButton1Click:Connect(function()
		runScript(entry, statusLabel)
	end)

	if entry.Image and entry.Image ~= "" then
		table.insert(imageQueue, {
			image = entry.Image,
			label = thumb,
			fallback = fallback,
		})
	end

	return card
end

--// التابات ---------------------------------------------------------------

local categories = manifest.Categories or {}
local currentFilter = "All"

local function allScripts()
	local list = {}
	for _, category in ipairs(categories) do
		for _, entry in ipairs(category.Scripts or {}) do
			list[#list + 1] = entry
		end
	end
	return list
end

local function refreshGrid()
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local list
	if currentFilter == "All" then
		list = allScripts()
	else
		for _, category in ipairs(categories) do
			if tostring(category.Name) == currentFilter then
				list = category.Scripts or {}
				break
			end
		end
		list = list or {}
	end

	heading.Text = currentFilter
	counter.Text = #list .. " script" .. (#list == 1 and "" or "s")

	for index, entry in ipairs(list) do
		createCard(entry, index)
	end

	pumpImages()
end

local sidebarItems = {}
local function selectCategory(name)
	currentFilter = name
	for label, frame in pairs(sidebarItems) do
		if label == name then
			frame.BackgroundTransparency = 0
			frame.TextColor3 = Theme.text
		else
			frame.BackgroundTransparency = 1
			frame.TextColor3 = Theme.subtext
		end
	end
	refreshGrid()
end

local function addSidebarItem(name, order)
	local item = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 1,
		Text = "   " .. tostring(name),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = Theme.subtext,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, sidebarList)
	corner(item, 7)

	sidebarItems[name] = item

	item.MouseEnter:Connect(function()
		item.TextColor3 = Theme.text
	end)

	item.MouseLeave:Connect(function()
		if currentFilter ~= name then
			item.TextColor3 = Theme.subtext
		end
	end)

	item.MouseButton1Click:Connect(function()
		for label, button in pairs(sidebarItems) do
			button.TextColor3 = (label == name) and Theme.text or Theme.subtext
		end
		selectCategory(name)
	end)

	return item
end

addSidebarItem("All", 1)
for index, category in ipairs(categories) do
	addSidebarItem(tostring(category.Name or ("Tab " .. index)), index + 1)
end

--// التحديثات -------------------------------------------------------------

local function applyUpdate(newManifest)
	manifest = newManifest
	VERSION = tostring(manifest.Version or "?")
	subtitleLabel.Text = "v" .. VERSION
	categories = manifest.Categories or {}
	refreshGrid()
	notify("My Hub", "Updated to v" .. VERSION)
end

local pendingUpdate = nil

local function checkForUpdates(showResult)
	local fresh, err = fetchManifest()
	if not fresh then
		if showResult then
			notify("Update check failed", tostring(err))
		end
		return
	end

	if tostring(fresh.Version) ~= VERSION then
		pendingUpdate = fresh
		updateButton.Text = "Update to v" .. tostring(fresh.Version)
		updateButton.Visible = true
		if showResult then
			notify("Update available", "v" .. tostring(fresh.Version))
		end
	elseif showResult then
		notify("Up to date", "You are on v" .. VERSION)
	end
end

updateButton.MouseButton1Click:Connect(function()
	if not pendingUpdate then
		return
	end
	local fresh = pendingUpdate
	pendingUpdate = nil
	updateButton.Visible = false
	applyUpdate(fresh)
end)

updateButton.Visible = false

--// السحب والإغلاق --------------------------------------------------------

local dragging = false
local dragStart, startPosition

topbar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPosition = main.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

UIS.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		main.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end
end)

closeButton.MouseButton1Click:Connect(function()
	gui:Destroy()
end)

UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == CONFIG.Keybind then
		main.Visible = not main.Visible
	end
end)

--// التشغيل ---------------------------------------------------------------

selectCategory("All")
fitScale()

task.spawn(function()
	main:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale)
end)

if manifestError then
	notify("Could not reach GitHub", tostring(manifestError) .. (offline and " (using cache)" or ""))
else
	task.spawn(function()
		checkForUpdates(false)
	end)
end

print("[MyHub] loaded v" .. VERSION)
