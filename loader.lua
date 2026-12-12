--[[
============================================================================
  MY HUB  ·  loader.lua   (v3 - zero config)
----------------------------------------------------------------------------
  ما كايناش لائحة. اللودر كيقرا مجلد scripts/ من GitHub بوحدو:

      scripts/ESP.lua            -> كارت "ESP"        فـ تاب Main
      scripts/Visuals/Box.lua    -> كارت "Box"        فـ تاب Visuals
      thumbs/ESP.png             -> صورة الكارت (اختياري)

  كيفاش تزيد سكريبت:
      GitHub -> scripts -> Add file -> Create new file -> سميتو.lua
      -> لصق الكود -> Commit changes

  وكيفاش تبدل واحد: حلو -> Edit -> Commit. خلاص.
============================================================================
]]

local CONFIG = {
	HubName   = "My Hub",
	Owner     = "blayguer",
	Repo      = "my-hub",
	Branch    = "main",
	ScriptsDir = "scripts",
	ThumbsDir  = "thumbs",
	CacheFolder = "MyHubCache",
	Keybind    = Enum.KeyCode.RightControl,
	WindowWidth = 940,
	WindowHeight = 620,
}

local RawBase = ("https://raw.githubusercontent.com/%s/%s/%s/"):format(CONFIG.Owner, CONFIG.Repo, CONFIG.Branch)
local TreeUrl = ("https://api.github.com/repos/%s/%s/git/trees/%s?recursive=1"):format(CONFIG.Owner, CONFIG.Repo, CONFIG.Branch)

--// قفل: غير هاد الحسابات ينجمو يشغّلو الهب
local ALLOWED_IDS = { 36608060 }

do
	local Players = game:GetService("Players")
	local localPlayer = Players.LocalPlayer
	local allowed = false

	if localPlayer then
		for _, id in ipairs(ALLOWED_IDS) do
			if localPlayer.UserId == id then
				allowed = true
				break
			end
		end
	end

	if not allowed then
		warn("[MyHub] private hub - access denied")
		return
	end
end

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

local Players      = game:GetService("Players")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local StarterGui   = game:GetService("StarterGui")

--// helpers ---------------------------------------------------------------

local function uniq()
	return tostring(os.time()) .. "-" .. tostring(math.random(1000, 9999))
end

local function withBust(url)
	return url .. (url:find("?", 1, true) and "&" or "?") .. "t=" .. uniq()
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

local function prettyName(fileName)
	local base = fileName:gsub("%.lua$", "")
	base = base:gsub("[_%-]+", " ")
	base = base:gsub("^%l", string.upper)
	return base
end

--// قراءة الملفات من GitHub ----------------------------------------------

local function fetchTree()
	local body, httpError = httpGet(withBust(TreeUrl))
	if body then
		local ok, decoded = pcall(function()
			return game:GetService("HttpService"):JSONDecode(body)
		end)
		if ok and decoded and decoded.tree then
			writeCache("tree.json", body)
			return decoded, nil
		end
		return nil, "Bad API response"
	end
	return nil, httpError
end

local function readCachedTree()
	local body = readCache("tree.json")
	if not body then
		return nil
	end
	local ok, decoded = pcall(function()
		return game:GetService("HttpService"):JSONDecode(body)
	end)
	if ok then
		return decoded
	end
	return nil
end

local thumbIndex = {}

local function indexImages(tree)
	thumbIndex = {}
	for _, item in ipairs(tree) do
		if item.type == "blob" and item.path:sub(1, #CONFIG.ThumbsDir + 1) == CONFIG.ThumbsDir .. "/" then
			local fileName = item.path:match("([^/]+)$")
			local base = fileName:gsub("%.[%w]+$", "")
			thumbIndex[base:lower()] = item.path
		end
	end
end

local function collectScripts(tree)
	local categories = {}
	local order = {}

	for _, item in ipairs(tree) do
		if item.type == "blob" and item.path:sub(1, #CONFIG.ScriptsDir + 1) == CONFIG.ScriptsDir .. "/" and item.path:sub(-4) == ".lua" then
			local relative = item.path:sub(#CONFIG.ScriptsDir + 2)
			local category = "Main"
			local fileName = relative

			local slash = relative:find("/", 1, true)
			if slash then
				category = relative:sub(1, slash - 1)
				fileName = relative:sub(slash + 1)
			end

			if not categories[category] then
				categories[category] = {}
				order[#order + 1] = category
			end

			categories[category][#categories[category] + 1] = {
				Name = prettyName(fileName),
				Map = category,
				Path = item.path,
				Url = RawBase .. item.path,
				Image = thumbIndex[fileName:gsub("%.lua$", ""):lower()],
			}
		end
	end

	for _, list in pairs(categories) do
		table.sort(list, function(a, b)
			return a.Name:lower() < b.Name:lower()
		end)
	end

	table.sort(order, function(a, b)
		return a:lower() < b:lower()
	end)

	return categories, order
end

--// الصور ----------------------------------------------------------------

local imageCache = {}
local imageQueue = {}
local activeDownloads = 0
local MAX_DOWNLOADS = 4

local function loadImageAsset(path)
	if not path or path == "" then
		return nil
	end
	local url = RawBase .. path
	if imageCache[url] ~= nil then
		return imageCache[url] or nil
	end

	local fileName = "img_" .. safeName(url:match("([^/]+)$") or "img.png")
	local localPath = cachePath(fileName)

	local function toAsset()
		if type(getcustomasset) ~= "function" then
			return nil
		end
		local ok, asset = pcall(getcustomasset, localPath)
		if ok and type(asset) == "string" and #asset > 0 then
			return asset
		end
		return nil
	end

	if type(isfile) == "function" and isfile(localPath) then
		local asset = toAsset()
		if asset then
			imageCache[url] = asset
			return asset
		end
	end

	local bytes = httpGet(withBust(url))
	if not bytes then
		imageCache[url] = false
		return nil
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
			local asset = loadImageAsset(job.image)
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
	local cachedName = "script_" .. safeName(entry.Name)

	local function setStatus(text, color)
		if statusLabel and statusLabel.Parent then
			statusLabel.Text = text
			statusLabel.TextColor3 = color or Theme.subtext
		end
	end

	task.spawn(function()
		setStatus("loading...", Theme.accent)

		local source = httpGet(withBust(entry.Url))
		if source then
			writeCache(cachedName, source)
		else
			source = readCache(cachedName)
		end

		if not source then
			setStatus("download failed", Theme.red)
			return
		end

		local chunk, compileError = loadstring(source, "@" .. safeName(entry.Name))
		if not chunk then
			setStatus("syntax error", Theme.red)
			notify(entry.Name .. " · syntax error", tostring(compileError))
			return
		end

		local ok, runError = pcall(chunk)
		if not ok then
			setStatus("crashed", Theme.red)
			notify(entry.Name .. " · crashed", tostring(runError))
			return
		end

		setStatus("running", Theme.green)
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

new("UIStroke", {
	Color = Theme.stroke,
	Thickness = 1,
	Transparency = 0.4,
}, main)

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

new("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = CONFIG.HubName,
	TextSize = 14,
	TextColor3 = Theme.text,
}, topbar)

local syncLabel = new("TextLabel", {
	Size = UDim2.fromOffset(260, 20),
	Position = UDim2.new(1, -280, 0.5, -10),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "syncing...",
	TextSize = 11,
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

local footer = new("TextLabel", {
	Size = UDim2.new(1, -24, 0, 32),
	Position = UDim2.new(0, 12, 1, -40),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "scripts/ folder = cards\nAdd a .lua file on GitHub",
	TextSize = 9,
	TextColor3 = Color3.fromRGB(96, 96, 104),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Bottom,
}, sidebar)

local content = new("Frame", {
	Size = UDim2.new(1, -196, 1, 0),
	Position = UDim2.fromOffset(196, 0),
	BackgroundTransparency = 1,
}, body)

local heading = new("TextLabel", {
	Size = UDim2.new(1, -240, 0, 22),
	Position = UDim2.fromOffset(24, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "All",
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

local refreshButton = new("TextButton", {
	Size = UDim2.fromOffset(96, 26),
	Position = UDim2.new(1, -120, 0, 16),
	BackgroundColor3 = Theme.panel,
	Text = "Refresh",
	Font = Enum.Font.GothamMedium,
	TextSize = 11,
	TextColor3 = Theme.text,
	BorderSizePixel = 0,
	AutoButtonColor = false,
}, content)
corner(refreshButton, 7)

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

local emptyLabel = new("TextLabel", {
	Size = UDim2.new(1, -48, 0, 60),
	Position = UDim2.fromOffset(24, 100),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "No scripts yet.\nGitHub -> scripts -> Add file -> Create new file -> name.lua",
	TextSize = 12,
	TextColor3 = Theme.subtext,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextWrapped = true,
	Visible = false,
}, content)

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

	new("TextLabel", {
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

	new("TextLabel", {
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.fromOffset(10, 141),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = tostring(entry.Map or "Main"),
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
		Text = "Click to run",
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

	if entry.Image then
		table.insert(imageQueue, {
			image = entry.Image,
			label = thumb,
			fallback = fallback,
		})
	end

	return card
end

--// بناء التابات والكارتات ------------------------------------------------

local categories = {}
local categoryOrder = {}
local currentFilter = "All"
local syncedAt = "never"

local sidebarItems = {}

local function refreshGrid()
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local list
	if currentFilter == "All" then
		list = {}
		for _, name in ipairs(categoryOrder) do
			for _, entry in ipairs(categories[name]) do
				list[#list + 1] = entry
			end
		end
	else
		list = categories[currentFilter] or {}
	end

	heading.Text = currentFilter
	counter.Text = #list .. " script" .. (#list == 1 and "" or "s") .. "  ·  synced " .. syncedAt
	emptyLabel.Visible = (#list == 0)

	for index, entry in ipairs(list) do
		createCard(entry, index)
	end

	pumpImages()
end

local function selectCategory(name)
	currentFilter = name
	for label, button in pairs(sidebarItems) do
		if label == name then
			button.BackgroundTransparency = 0
			button.TextColor3 = Theme.text
		else
			button.BackgroundTransparency = 1
			button.TextColor3 = Theme.subtext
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
		selectCategory(name)
	end)
end

local function rebuildSidebar()
	for _, item in pairs(sidebarItems) do
		item:Destroy()
	end
	sidebarItems = {}

	addSidebarItem("All", 1)
	for index, name in ipairs(categoryOrder) do
		addSidebarItem(name, index + 1)
	end
end

local function applyTree(tree, offline)
	indexImages(tree)
	categories, categoryOrder = collectScripts(tree)
	syncedAt = os.date("%H:%M")

	rebuildSidebar()

	if not categories[currentFilter] and currentFilter ~= "All" then
		currentFilter = "All"
	end

	selectCategory(currentFilter)

	if offline then
		syncLabel.Text = "offline copy · " .. syncedAt
	else
		syncLabel.Text = "synced " .. syncedAt
	end
end

local function sync()
	syncLabel.Text = "syncing..."
	local tree, err = fetchTree()

	if tree and tree.tree then
		applyTree(tree.tree, false)
		return
	end

	local cached = readCachedTree()
	if cached and cached.tree then
		applyTree(cached.tree, true)
		notify("Using cached list", tostring(err or "GitHub not reachable"))
		return
	end

	syncLabel.Text = "sync failed"
	emptyLabel.Text = "تعذر الاتصال بـ GitHub.\n" .. tostring(err or "")
	emptyLabel.Visible = true
	notify("Sync failed", tostring(err or "unknown error"))
end

refreshButton.MouseEnter:Connect(function()
	refreshButton.BackgroundColor3 = Theme.panelOpen
end)

refreshButton.MouseLeave:Connect(function()
	refreshButton.BackgroundColor3 = Theme.panel
end)

refreshButton.MouseButton1Click:Connect(function()
	sync()
end)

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

local function fitScale()
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local scale = math.min(1, (size.X - 40) / CONFIG.WindowWidth, (size.Y - 40) / CONFIG.WindowHeight)
	local uiScale = main:FindFirstChildOfClass("UIScale")
	if not uiScale then
		uiScale = new("UIScale", {}, main)
	end
	uiScale.Scale = math.clamp(scale, 0.55, 1)
end

fitScale()
main:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScale)

task.spawn(sync)

print("[MyHub] v3 started")
