-- Однострочный загрузчик (как loadstring(game:HttpGet("..."))()).
-- Работает там, где доступны loadstring и game:HttpGet (executor).
-- Запускай только в СВОЕЙ игре/плейсе.
loadstring(game:HttpGet("https://raw.githubusercontent.com/Derokim/roblox-aimbot-menu/main/roblox_aimbot_menu.lua?t=" .. os.time()))()
