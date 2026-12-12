--[[
============================================================================
  MY HUB  ·  install.lua   (هذا هو السطر الوحيد اللي كتعطي للناس)
----------------------------------------------------------------------------
  المستخدم كيلصق هاد الملف مرة واحدة فـ الإعدام (executor).
  هو كيجيب loader.lua من GitHub وكيشغلو.

  ↳ كل التحديثات كتجي من GitHub، المستخدم عمره ما كياخد سكريبت جديد منك.
============================================================================
]]

local LOADER_URL = "https://raw.githubusercontent.com/blayguer/my-hub/main/loader.lua"

local ok, source = pcall(function()
	return game:HttpGet(LOADER_URL .. "?t=" .. tostring(os.time()))
end)

if not ok or type(source) ~= "string" or #source < 10 then
	warn("[Hub] Could not download the loader: " .. tostring(source))
	return
end

local chunk, compileError = loadstring(source, "@hub_loader")
if not chunk then
	warn("[Hub] Loader syntax error: " .. tostring(compileError))
	return
end

local ran, runError = pcall(chunk)
if not ran then
	warn("[Hub] Loader crashed: " .. tostring(runError))
end
