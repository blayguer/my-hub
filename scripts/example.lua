--[[
  scripts/example.lua
  سكريبت تجريبي باش تتأكد بأن الـ Hub كيخدم.
  غادي تبدلو بالسكريبتات الحقيقية ديالك.
]]

local StarterGui = game:GetService("StarterGui")

pcall(function()
	StarterGui:SetCore("SendNotification", {
		Title = "My Hub",
		Text = "Example script ran successfully.",
		Duration = 5,
	})
end)

print("[Hub] example script ran at", os.date("%H:%M:%S"))
