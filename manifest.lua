--[[
============================================================================
  manifest.lua   (لائحة السكريبتات ديالك)
----------------------------------------------------------------------------
  هنا كتنظم السكريبتات: كل Category = تاب فـ المنيو،
  و كل Script = زر (Button) داخل ديك التاب.

  باش تزيد سكريبت جديد: زيد بلوك { Name, Description, Url } فـ Scripts.
  باش تحيد واحد: امسح البلوك ديالو.
  من بعد ما تبدل هاد الملف فـ GitHub -> كل الناس كيشوفو التغيير أوتوماتيكياً.
============================================================================
]]

return {
	HubName = "My Hub",
	Version = "1.0.0",                 -- بدلها كل مرة كتدير تحديث (مثلاً 1.0.1)
	Updated = "2026-12-12",

	Categories = {
		{
			Name = "Main",
			Image = "rbxassetid://18821914323",
			Description = "Start here. Add your own scripts to this list.",

			Scripts = {
				{
					Name = "Example Script",
					Description = "A test script. Replace its Url with your own file.",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
				{
					Name = "Example 2",
					Description = "One more button so you can see the layout.",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},

		{
			Name = "Visuals",
			Image = "rbxassetid://10734950309",
			Description = "ESP, boxes, tracers, whatever you have.",

			Scripts = {
				{
					Name = "Example ESP",
					Description = "Points to the example file too - swap the Url.",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},

		{
			Name = "Combat",
			Image = "rbxassetid://10734950309",
			Description = "Your combat scripts go here.",

			Scripts = {
				{
					Name = "Example Combat",
					Description = "Same example file - swap the Url.",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},
	},
}
