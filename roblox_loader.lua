--[[
    УНИВЕРСАЛЬНЫЙ ЗАГРУЗЧИК (v7.2)

    ВАРИАНТ 1 — СВОЯ ИГРА (Roblox Studio, рекомендуется):
        1. Основной код (roblox_aimbot_menu.lua) вставь в ModuleScript
           с именем "AimbotMain".
        2. Положи ModuleScript "AimbotMain" и этот LocalScript "AimbotLoader"
           в StarterPlayer -> StarterPlayerScripts.
        3. Опубликуй игру. Игроки всегда получают версию ModuleScript из
           опубликованной игры — это и есть автообновление: поменял модуль,
           опубликовал игру, у всех новая версия. Loader трогать не нужно.

    ВАРИАНТ 2 — ОТДЕЛЬНЫЙ ОПУБЛИКОВАННЫЙ МОДУЛЬ:
        Загрузи основной скрипт как ModuleScript на Roblox (создай Asset),
        впиши его ID в MODULE_ASSET_ID ниже. Тогда один и тот же модуль можно
        подключать из разных своих плейсов, а обновление модуля обновляет
        скрипт везде.

    ВАРИАНТ 3 — УДАЛЁННАЯ ЗАГРУЗКА ЧЕРЕЗ loadstring (executor):
        Залей roblox_aimbot_menu.lua в свой репозиторий (GitHub raw и т.п.),
        вставь ссылку в REMOTE_URL и запусти этот файл как один скрипт.
        Это тот же принцип, что loadstring(game:HttpGet("..."))().
        В обычном Roblox Studio loadstring/HttpGet недоступны, поэтому там
        используется вариант 1 или 2.
        Используй только в СВОЕЙ игре/плейсе: в чужих играх это нарушает
        правила Roblox.
]]

local CONFIG = {
	-- Прямая ссылка на исходник roblox_aimbot_menu.lua (raw). Нужна только для варианта 3.
	REMOTE_URL = "https://raw.githubusercontent.com/Derokim/roblox-aimbot-menu/main/roblox_aimbot_menu.lua",

	-- ID опубликованного ModuleScript (вариант 2). 0 = выключено.
	MODULE_ASSET_ID = 0,

	-- Имя ModuleScript рядом с загрузчиком (вариант 1).
	LOCAL_MODULE_NAME = "AimbotMain",
}

local function log(message)
	warn("[AimbotLoader] " .. tostring(message))
end

-- Вариант 3: удалённая загрузка (только там, где есть loadstring + HttpGet)
local function tryRemote()
	local url = CONFIG.REMOTE_URL
	if type(url) ~= "string" or url == "" or url:find("ВАШ_НИК", 1, true) then
		return false
	end

	local okL, compile = pcall(function()
		return loadstring
	end)
	if not okL or type(compile) ~= "function" then
		return false
	end

	local okHttp, httpGet = pcall(function()
		return game.HttpGet
	end)
	local okHttpAsync, httpGetAsync = pcall(function()
		return game.HttpGetAsync
	end)

	local hasHttpGet = okHttp and type(httpGet) == "function"
	local hasHttpGetAsync = okHttpAsync and type(httpGetAsync) == "function"
	if not hasHttpGet and not hasHttpGetAsync then
		return false
	end

	-- Метка времени, чтобы не получить старую версию из кеша
	local finalUrl = url
	local okTime, now = pcall(os.time)
	if okTime then
		finalUrl = url .. (url:find("?", 1, true) and "&" or "?") .. "t=" .. tostring(now)
	end

	log("Загрузка основного скрипта по сети...")
	local ok, source = false, nil

	-- Пробуем разные варианты: HttpGet с nocache, HttpGet без него, HttpGetAsync
	if hasHttpGet then
		ok, source = pcall(function()
			return game:HttpGet(finalUrl, true)
		end)
		if not ok or type(source) ~= "string" or #source == 0 then
			ok, source = pcall(function()
				return game:HttpGet(finalUrl)
			end)
		end
	end
	if (not ok or type(source) ~= "string" or #source == 0) and hasHttpGetAsync then
		local ok2, source2 = pcall(function()
			return game:HttpGetAsync(finalUrl)
		end)
		if ok2 then
			ok, source = true, source2
		elseif not ok then
			source = source2
		end
	end
	if not ok then
		log("Ошибка сети: " .. tostring(source))
		return false
	end
	if type(source) ~= "string" or #source < 64 then
		log("Сервер вернул пустой или слишком короткий ответ.")
		return false
	end
	if source:find("^%s*<") then
		log("По ссылке вернулся HTML, а не Lua. Проверь raw-ссылку.")
		return false
	end

	local chunk, compileErr = compile(source, "=AimbotRemote")
	if not chunk then
		log("Ошибка компиляции: " .. tostring(compileErr))
		return false
	end

	local runOk, runErr = pcall(chunk)
	if not runOk then
		log("Ошибка при запуске: " .. tostring(runErr))
		return false
	end
	return true
end

-- Вариант 2: опубликованный ModuleScript по ID
local function tryPublishedModule()
	local id = CONFIG.MODULE_ASSET_ID
	if type(id) ~= "number" or id <= 0 then
		return false
	end
	log("Загрузка ModuleScript по ID " .. tostring(id) .. "...")
	local ok, err = pcall(require, id)
	if not ok then
		log("Не удалось загрузить модуль по ID: " .. tostring(err))
		return false
	end
	return true
end

-- Вариант 1: ModuleScript рядом с загрузчиком
local function tryLocalModule()
	local ok, loaded = pcall(function()
		if typeof(script) ~= "Instance" then
			return false
		end
		local parent = script.Parent
		if not parent then
			return false
		end
		local mod = parent:FindFirstChild(CONFIG.LOCAL_MODULE_NAME)
		if not mod or not mod:IsA("ModuleScript") then
			return false
		end
		require(mod)
		return true
	end)
	if ok and loaded then
		return true
	end
	if not ok then
		log("Ошибка локального ModuleScript: " .. tostring(loaded))
	end
	return false
end

if tryRemote() then
	return
end
if tryPublishedModule() then
	return
end
if tryLocalModule() then
	return
end

log("Основной скрипт не запущен. Положи ModuleScript «" .. CONFIG.LOCAL_MODULE_NAME
	.. "» рядом с загрузчиком или укажи REMOTE_URL / MODULE_ASSET_ID.")
