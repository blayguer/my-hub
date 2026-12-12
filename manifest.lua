--[[
============================================================================
  manifest.lua   (v2 - gallery)
----------------------------------------------------------------------------
  كل Category = تاب فـ الـ sidebar.
  كل Script = كارت فـ الـ grid: صورة + اسم + اسم الماب.

  الحقول:
      Name        اسم السكريبت
      Map         اسم الماب / اللعبة (كيبان تحت الاسم)
      Image       مسار الصورة داخل الريبو (مثلاً thumbs/esp.png)
      Description نص صغير فـ الكارت
      Url         رابط الكود الخام
============================================================================
]]

return {
	HubName = "My Hub",
	Version = "2.0.0",
	Updated = "2026-12-12",

	Categories = {
		{
			Name = "Main",
			Scripts = {
				{
					Name = "Example Script",
					Map = "Universal",
					Description = "Test card - press to run",
					Image = "thumbs/example.png",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},

		{
			Name = "Visuals",
			Scripts = {
				{
					Name = "Example ESP",
					Map = "Universal",
					Description = "Swap the Url with your script",
					Image = "thumbs/esp.png",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},

		{
			Name = "Combat",
			Scripts = {
				{
					Name = "Example Combat",
					Map = "Universal",
					Description = "Swap the Url with your script",
					Image = "thumbs/combat.png",
					Url = "https://raw.githubusercontent.com/blayguer/my-hub/main/scripts/example.lua",
				},
			},
		},
	},
}
