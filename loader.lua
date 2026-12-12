--[[
============================================================================
  MY HUB  ·  loader.lua
----------------------------------------------------------------------------
  هاد الملف كيشتغل عند المستخدم. كلشي كيجيبو من GitHub:

      install.lua  ->  loader.lua  ->  manifest.lua  ->  scripts/<name>.lua
                                                   ->  Maclib (UI library)

  طريقة التحديث:
      بدل الملفات فـ GitHub -> Commit -> كل الناس كياخدو الجديد
      فـ المرة الجاية اللي كيشغلو فيها install.lua.
============================================================================
]]

local CONFIG = {
	HubName      = "My Hub",
	-- ⚠️ بدل هاد السطر بالرابط ديال الريبو ديالك (خاصو يسالي بـ /main/)
	RawBase      = "https://raw.githubusercontent.com/blayguer/my-hub/main/",

	ManifestFile = "manifest.lua",
	CacheFolder  = "MyHubCache",

	Keybind      = Enum.KeyCode.RightControl,
	WindowSize   = UDim2.fromOffset(880, 640),
	ShowUserInfo = true,
	AcrylicBlur  = true,

	MaclibUrl    = "https://github.com/biggaboy212/Maclib/releases/latest/download/maclib.txt",
}

--// صغار المساعدين ---------------------------------------------------------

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
	return (tostring(text or "script"):gsub("[^%w%-_]", "_"))
end

--// اللائحة (manifest) -----------------------------------------------------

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

--// المكتبة + النافذة ------------------------------------------------------

local MaclibChunk, maclibError = loadstring(game:HttpGet(CONFIG.MaclibUrl), "@maclib")
if not MaclibChunk then
	warn("[Hub] Could not load Maclib: " .. tostring(maclibError))
	return
end

local MacLib = MaclibChunk()

local Window = MacLib:Window({
	Title = manifest.HubName or CONFIG.HubName,
	Subtitle = "v" .. tostring(manifest.Version or "?") .. (offline and "  ·  cached" or ""),
	Size = CONFIG.WindowSize,
	DragStyle = 1,
	DisabledWindowControls = {},
	ShowUserInfo = CONFIG.ShowUserInfo,
	Keybind = CONFIG.Keybind,
	AcrylicBlur = CONFIG.AcrylicBlur,
})

local TabGroup = Window:TabGroup()

--// تشغيل السكريبتات -------------------------------------------------------

local function runScript(entry, button)
	local label = tostring(entry.Name or "Script")
	local cachedName = "script_" .. safeName(label)

	local function setLabel(text)
		pcall(function()
			button:UpdateName(text)
		end)
	end

	task.spawn(function()
		if not entry.Url or entry.Url == "" then
			Window:Notify({
				Title = label,
				Description = "No Url set for this script in manifest.lua.",
				Lifetime = 6,
			})
			return
		end

		setLabel(label .. "   ·   loading...")

		local source, httpError = httpGet(withBust(entry.Url))
		if source then
			writeCache(cachedName, source)
		else
			source = readCache(cachedName)
		end

		if not source then
			setLabel(label)
			Window:Notify({
				Title = "Download failed",
				Description = tostring(httpError or "unknown error"),
				Lifetime = 7,
			})
			return
		end

		local chunk, compileError = loadstring(source, "@" .. safeName(label))
		if not chunk then
			setLabel(label)
			Window:Notify({
				Title = label .. " · syntax error",
				Description = tostring(compileError),
				Lifetime = 8,
			})
			return
		end

		local ok, runError = pcall(chunk)
		if not ok then
			Window:Notify({
				Title = label .. " · crashed",
				Description = tostring(runError),
				Lifetime = 8,
			})
		end

		setLabel(label)
	end)
end

--// تحديثات ---------------------------------------------------------------

local function checkForUpdates(silent)
	local fresh, err = fetchManifest()
	if not fresh then
		if not silent then
			Window:Notify({
				Title = "Update check failed",
				Description = tostring(err),
				Lifetime = 6,
			})
		end
		return
	end

	if tostring(fresh.Version) ~= tostring(manifest.Version) then
		Window:Dialog({
			Title = "Update available",
			Description = "Version " .. tostring(fresh.Version)
				.. " is on GitHub (you have " .. tostring(manifest.Version) .. ").",
			Buttons = {
				{
					Name = "Restart now",
					Callback = function()
						Window:Unload()
						task.wait(0.2)
						local source = httpGet(withBust(CONFIG.RawBase .. "install.lua"))
						if source then
							local fn = loadstring(source, "@hub_install")
							if fn then
								pcall(fn)
							end
						end
					end,
				},
				{ Name = "Later" },
			},
		})
	elseif not silent then
		Window:Notify({
			Title = "Up to date",
			Description = "You are running the latest version (" .. tostring(manifest.Version) .. ").",
			Lifetime = 5,
		})
	end
end

local function restartHub()
	Window:Unload()
	task.wait(0.2)
	local source = httpGet(withBust(CONFIG.RawBase .. "install.lua"))
	if not source then
		warn("[Hub] restart failed: could not download install.lua")
		return
	end
	local fn = loadstring(source, "@hub_install")
	if not fn then
		warn("[Hub] restart failed: install.lua syntax error")
		return
	end
	pcall(fn)
end

--// التابات ----------------------------------------------------------------

local HomeTab = TabGroup:Tab({ Name = "Home", Image = "rbxassetid://18821914323" })

do
	local left = HomeTab:Section({ Side = "Left" })
	local right = HomeTab:Section({ Side = "Right" })

	left:Paragraph({
		Header = manifest.HubName or CONFIG.HubName,
		Body = "Version " .. tostring(manifest.Version or "?")
			.. (manifest.Updated and ("  ·  updated " .. tostring(manifest.Updated)) or "")
			.. (offline and "\nRunning from cache - GitHub was not reachable." or ""),
	})

	left:Button({
		Name = "Check for updates",
		Callback = function()
			checkForUpdates(false)
		end,
	}, "home_check")

	left:Button({
		Name = "Restart hub (apply update)",
		Callback = restartHub,
	}, "home_restart")

	left:Button({
		Name = "Clear cache",
		Callback = function()
			local removed = 0
			if type(listfiles) == "function" and type(delfile) == "function" then
				local ok, files = pcall(listfiles, CONFIG.CacheFolder)
				if ok and type(files) == "table" then
					for _, file in ipairs(files) do
						if pcall(delfile, file) then
							removed += 1
						end
					end
				end
			end
			Window:Notify({
				Title = "Cache",
				Description = removed > 0 and ("Removed " .. removed .. " cached file(s).") or "Nothing to clear.",
				Lifetime = 4,
			})
		end,
	}, "home_clear")

	right:Paragraph({
		Header = "How updates work",
		Body = "The loader and the script list live on GitHub. Change them there and every user gets the new version next time they run the hub - they never re-copy anything.",
	})

	right:Label({
		Text = "Source: " .. CONFIG.RawBase,
	})
end

--// تابات السكريبتات -------------------------------------------------------

local function buildCategory(category)
	local scripts = category.Scripts or {}
	if #scripts == 0 then
		return
	end

	local tab = TabGroup:Tab({
		Name = tostring(category.Name or "Tab"),
		Image = category.Image,
	})

	local left = tab:Section({ Side = "Left" })
	local right = #scripts > 6 and tab:Section({ Side = "Right" }) or nil

	if category.Description then
		left:Paragraph({
			Header = tostring(category.Name or "Scripts"),
			Body = tostring(category.Description),
		})
	end

	local half = math.ceil(#scripts / 2)

	for index, entry in ipairs(scripts) do
		local section = left
		if right and index > half then
			section = right
		end

		local button
		button = section:Button({
			Name = tostring(entry.Name or ("Script " .. index)),
			Callback = function()
				runScript(entry, button)
			end,
		}, "flag_" .. safeName(category.Name) .. "_" .. index .. "_" .. safeName(entry.Name))

		if entry.Description then
			section:SubLabel({ Text = tostring(entry.Description) })
		end
	end
end

for _, category in ipairs(manifest.Categories or {}) do
	pcall(buildCategory, category)
end

--// الإعدادات --------------------------------------------------------------

local SettingsTab = TabGroup:Tab({ Name = "Settings", Image = "rbxassetid://10734950309" })

do
	local right = SettingsTab:Section({ Side = "Right" })

	right:Paragraph({
		Header = "Hub",
		Body = "Configs are saved locally with the buttons on the left. Keybind: Right Control.",
	})

	right:Button({
		Name = "Restart hub",
		Callback = restartHub,
	}, "settings_restart")

	right:Button({
		Name = "Check for updates",
		Callback = function()
			checkForUpdates(false)
		end,
	}, "settings_check")

	SettingsTab:InsertConfigSection("Left")
end

--// Global settings (أيقونة الكرة الأرضية فـ العنوان) -----------------------

Window:GlobalSetting({
	Name = "UI Blur",
	Default = Window:GetAcrylicBlurState(),
	Callback = function(state)
		Window:SetAcrylicBlurState(state)
	end,
})

Window:GlobalSetting({
	Name = "Notifications",
	Default = Window:GetNotificationsState(),
	Callback = function(state)
		Window:SetNotificationsState(state)
	end,
})

--// التشغيل ---------------------------------------------------------------

MacLib:SetFolder(CONFIG.HubName)
MacLib:LoadAutoLoadConfig()

HomeTab:Select()

if manifestError then
	Window:Notify({
		Title = "Could not reach GitHub",
		Description = tostring(manifestError) .. (offline and "\nUsing the cached copy." or ""),
		Lifetime = 9,
	})
else
	task.spawn(function()
		checkForUpdates(true)
	end)
end

if CONFIG.RawBase:find("USERNAME", 1, true) or CONFIG.RawBase:find("/REPO/", 1, true) then
	Window:Notify({
		Title = "Setup needed",
		Description = "Edit RawBase in loader.lua with your GitHub repository URL.",
		Lifetime = 10,
	})
end
