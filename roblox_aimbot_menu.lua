--[[
    AIMBOT + ESP + CHAMS + MENU + LOADING SCREEN + MOBILE BINDS (LocalScript)
    v7.3 — мобильный триггер без PC-ввода: на телефоне «Авто» больше не
           отправляет мышь/VIM-клики (они ломали TouchGui), а использует
           Tool:Activate / кнопку огня / безопасный Touch. Плавный аим,
           адаптивный экран загрузки и ультра-премиум меню из v7.2.
    v7.2 — триггер не блокирует джойстик (защита активных касаний), плавный
           стабильный аим на низкой/средней скорости, адаптивный экран загрузки
           без обрезки, ультра-премиум меню с RTX-свечением и 3D-деталями.
    v7.1 — триггер по прицелу, исправлены чужие/свои цели в ESP/чамсах,
           режимы скорости аима.
    v7.0 — Scriptable-камера для Rivals, триггер через все способы ввода,
           ESP сквозь стены, чамы Highlight + 3D-боксы, премиум-меню и 3D-кристалл.

    Куда вставить:
        Roblox Studio -> StarterPlayer -> StarterPlayerScripts -> LocalScript

    Управление:
        Аимбот работает всегда, пока включён (режим "Аим всегда" включён по умолчанию).
        RightShift — скрыть/показать меню (на телефоне — фиолетовый 3D-кристалл).
        "БИНД" в строке — появляется круглая плавающая кнопка функции.
        Плавающую кнопку можно перетаскивать, тап — включить/выключить.

    ESP и чамы работают на ДРУГИХ игроках и NPC (не на тебе).
    Если ты один в игре — включи "Чамы на себя" или добавь NPC/друзей.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

--------------------------------------------------------------------------------
-- РАЗМЕРЫ И АДАПТАЦИЯ ПОД ТЕЛЕФОН
--------------------------------------------------------------------------------

local MENU_W = 664
local MENU_H = 456
local SIDEBAR_W = 168
local HEADER_H = 60
local FOOTER_H = 28

local function getViewportSize()
	local cam = Workspace.CurrentCamera
	return (cam and cam.ViewportSize) or Vector2.new(1280, 720)
end

local function isTouchDevice()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function getMobileScale()
	if not isTouchDevice() then
		return 1
	end
	local vp = getViewportSize()
	return math.clamp(math.min((vp.X * 0.88) / MENU_W, (vp.Y * 0.76) / MENU_H, 1.4), 0.8, 1.4)
end

local mobileScale = getMobileScale()
local npcList = {} -- обновляется в фоне (см. раздел "ОБЩИЙ СПИСОК ЦЕЛЕЙ")
local currentAimTarget = nil

-- Диагностика аимбота и проверка камеры (используется в интерфейсе и в главном цикле)
local aimDiag = { total = 0, inDistance = 0, inFov = 0, passed = 0, method = "-" }
local aimDiagLabel = nil
local aimDiagLastUpdate = 0
local cameraTestRequested = false
local cameraTestActive = false
local cameraTestStart = 0
local cameraTestBase = nil
local cameraTestLastLook = nil
local cameraTestGood = 0
local cameraTestBad = 0
local cameraTestBlocked = false
local cameraTestResult = "не проверялась"

--------------------------------------------------------------------------------
-- НАСТРОЙКИ
--------------------------------------------------------------------------------

local CONFIG = {
	-- АИМ
	aimbot = false,
	aimAlways = true,
	aimRotate = false,
	targetPart = "Head", -- "Head" или "HumanoidRootPart"
	priority = "fov", -- "fov" | "distance" | "health"
	aimTeamCheck = false,
	aimVisibleCheck = false,
	aimNpcs = true, -- аимить NPC (полезно в плейсах без других игроков)
	aimMethod = "auto", -- "auto" | "scriptable" | "camera" | "mouse" | "body"
	aimFovCircle = true,
	aimFov = 450, -- радиус в пикселях экрана; 450 покрывает большую часть телефона
	aimSpeed = "high", -- "verylow" | "low" | "medium" | "high" | "max"
	aimSmoothness = 12, -- оставлено для совместимости
	aimDistance = 3000,
	aimPrediction = 0, -- 0..100

	-- ТРИГГЕР БОТ
	triggerEnabled = false,
	triggerNpcs = true, -- стрелять и по ботам/NPC
	triggerTeamCheck = false,
	triggerVisible = false, -- стрелять только когда цель не за стеной
	triggerMode = "auto", -- "auto" | "mouse" | "vim" | "touch" | "virtualuser" | "activate"
	triggerFov = 14, -- радиус вокруг центра прицела в пикселях (стрельба по прицелу)
	triggerDistance = 1500,
	triggerCooldown = 110, -- мс между выстрелами

	-- ESP
	espEnabled = false,
	espPlayers = true, -- показывать игроков
	espNpcs = true, -- показывать ботов/NPC
	espBoxes = true,
	espNames = true,
	espHealth = true,
	espDistances = true,
	espTracers = false,
	espTracerFrom = "bottom", -- "bottom" | "center"
	espColor = "purple", -- "purple" | "red" | "green" | "cyan" | "yellow" | "white" | "team"
	espVisible = false, -- только видимые (без стен)
	espIgnoreTeam = false,
	espDistance = 3000,

	-- ЧАМСЫ
	chamsEnabled = false,
	chamsPlayers = true,
	chamsNpcs = true,
	chamsColor = "purple", -- "purple" | "red" | "green" | "cyan" | "yellow" | "white" | "team"
	chamsFill = 55, -- 0..100 (100 = плотная заливка)
	chamsOutline = true,
	chamsWalls = true, -- видно сквозь стены
	chamsBoxes = true, -- объёмные боксы на частях (работают даже если Highlight не отображается)
	chamsIgnoreTeam = false,
	chamsSelf = false,
	chamsDistance = 2000,

	-- КЛАВИШИ
	aimKey = Enum.UserInputType.MouseButton2, -- удерживать, если "Аим всегда" выключен
	menuKey = Enum.KeyCode.RightShift,
}

local COLORS = {
	bg = Color3.fromRGB(9, 9, 15),
	bg2 = Color3.fromRGB(14, 13, 24),
	panel = Color3.fromRGB(20, 19, 32),
	panel2 = Color3.fromRGB(29, 27, 46),
	panel3 = Color3.fromRGB(40, 37, 62),
	navActive = Color3.fromRGB(45, 34, 86),
	accent = Color3.fromRGB(139, 108, 255),
	accent2 = Color3.fromRGB(190, 156, 255),
	accentDeep = Color3.fromRGB(89, 56, 218),
	pink = Color3.fromRGB(208, 134, 255),
	text = Color3.fromRGB(245, 244, 255),
	muted = Color3.fromRGB(150, 148, 178),
	muted2 = Color3.fromRGB(99, 97, 126),
	track = Color3.fromRGB(37, 35, 57),
	switchOff = Color3.fromRGB(45, 43, 67),
	bindOn = Color3.fromRGB(40, 202, 130),
	bindOff = Color3.fromRGB(19, 19, 30),
	success = Color3.fromRGB(72, 230, 150),
	danger = Color3.fromRGB(255, 95, 120),
}

local CHAMS_COLORS = {
	purple = Color3.fromRGB(124, 92, 255),
	red = Color3.fromRGB(255, 75, 75),
	green = Color3.fromRGB(70, 230, 110),
	cyan = Color3.fromRGB(60, 210, 255),
	yellow = Color3.fromRGB(255, 220, 70),
	white = Color3.fromRGB(245, 245, 255),
}

local function create(className, props)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

-- Объёмный кристалл из слоёв: свечение, тёмная грань-толщина, основной
-- бриллиант с градиентом, внутренняя площадка, линии огранки и блик.
local function buildCrystal(parent, size, withGlow)
	local root = create("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})

	local glow = nil
	if withGlow then
		glow = create("Frame", {
			Parent = root,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(math.floor(size * 1.32), math.floor(size * 1.32)),
			BackgroundColor3 = COLORS.accent,
			BackgroundTransparency = 0.84,
			BorderSizePixel = 0,
		})
		create("UICorner", { Parent = glow, CornerRadius = UDim.new(1, 0) })
		create("UIStroke", {
			Parent = glow,
			Color = COLORS.accent2,
			Thickness = math.max(1, size * 0.045),
			Transparency = 0.78,
		})
	end

	local diamondSize = math.floor(size * 0.66)
	local thickness = create("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.floor(size * 0.06), 0.5, math.floor(size * 0.07)),
		Size = UDim2.fromOffset(diamondSize, diamondSize),
		BackgroundColor3 = Color3.fromRGB(44, 22, 108),
		BorderSizePixel = 0,
		Rotation = 45,
	})
	create("UICorner", { Parent = thickness, CornerRadius = UDim.new(0, math.max(4, math.floor(size * 0.11))) })
	create("UIGradient", {
		Parent = thickness,
		Rotation = 50,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(92, 58, 200)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 20, 104)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 10, 52)),
		}),
	})

	local gem = create("Frame", {
		Parent = root,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, -math.floor(size * 0.02), 0.5, -math.floor(size * 0.03)),
		Size = UDim2.fromOffset(diamondSize, diamondSize),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Rotation = 45,
		ClipsDescendants = true,
	})
	create("UICorner", { Parent = gem, CornerRadius = UDim.new(0, math.max(4, math.floor(size * 0.11))) })
	create("UIGradient", {
		Parent = gem,
		Rotation = 52,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(247, 244, 255)),
			ColorSequenceKeypoint.new(0.16, Color3.fromRGB(205, 186, 255)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(145, 112, 255)),
			ColorSequenceKeypoint.new(0.63, Color3.fromRGB(99, 62, 232)),
			ColorSequenceKeypoint.new(0.84, Color3.fromRGB(56, 30, 142)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(25, 13, 72)),
		}),
	})
	create("UIStroke", {
		Parent = gem,
		Color = Color3.fromRGB(235, 226, 255),
		Thickness = math.max(1, size * 0.025),
		Transparency = 0.28,
	})

	-- линии огранки (в локальных осях ромба идут по диагоналям)
	for _, rot in ipairs({ 45, -45 }) do
		create("Frame", {
			Parent = gem,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1.45, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.62,
			BorderSizePixel = 0,
			Rotation = rot,
		})
	end

	-- внутренняя площадка (table facet)
	local tableFacet = create("Frame", {
		Parent = gem,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.46, 0.46),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = tableFacet, CornerRadius = UDim.new(0, math.max(2, math.floor(size * 0.04))) })
	create("UIStroke", {
		Parent = tableFacet,
		Color = Color3.fromRGB(245, 240, 255),
		Thickness = 1,
		Transparency = 0.36,
	})

	-- глянцевый блик в верхней грани
	local shine = create("Frame", {
		Parent = gem,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.27, 0.25),
		Size = UDim2.fromScale(0.34, 0.13),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.24,
		BorderSizePixel = 0,
		Rotation = -12,
	})
	create("UICorner", { Parent = shine, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = shine,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	return { root = root, gem = gem, glow = glow, shine = shine }
end

--------------------------------------------------------------------------------
-- LOADING SCREEN (полноэкранный, адаптивный, без обрезки по краям)
--------------------------------------------------------------------------------

local loadingGui, loader, loaderCrystal, progressFill, percentLabel, loadStatus
do
loadingGui = create("ScreenGui", {
	Name = "AimbotLoading",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})
pcall(function()
	loadingGui.ScreenInsets = Enum.ScreenInsets.None
end)
pcall(function()
	loadingGui.ClipToDeviceSafeArea = false
end)

loader = create("CanvasGroup", {
	Parent = loadingGui,
	AnchorPoint = Vector2.new(0, 0),
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	GroupTransparency = 0,
	ClipsDescendants = false,
})
create("UIGradient", {
	Parent = loader,
	Rotation = 118,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 12, 31)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(8, 8, 17)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 4, 9)),
	}),
})

-- мягкие световые пятна (mock-RTX bloom)
local function addSoftOrb(parent, posScale, diameter, color, opacity)
	for i = 3, 1, -1 do
		local k = i / 3
		local orb = create("Frame", {
			Parent = parent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(posScale[1], posScale[2]),
			Size = UDim2.fromOffset(math.floor(diameter * (0.55 + k * 0.55)), math.floor(diameter * (0.55 + k * 0.55))),
			BackgroundColor3 = color,
			BackgroundTransparency = 1 - opacity * (0.22 + (1 - k) * 0.35),
			BorderSizePixel = 0,
		})
		create("UICorner", { Parent = orb, CornerRadius = UDim.new(1, 0) })
	end
end

addSoftOrb(loader, { 0.18, 0.16 }, 720, COLORS.accent, 0.55)
addSoftOrb(loader, { 0.86, 0.86 }, 640, COLORS.pink, 0.35)
addSoftOrb(loader, { 0.68, 0.12 }, 420, Color3.fromRGB(72, 176, 255), 0.22)

-- тонкая сетка на фоне
local loadGrid = create("Frame", {
	Parent = loader,
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 1,
})
for i = 1, 11 do
	create("Frame", {
		Parent = loadGrid,
		Position = UDim2.fromScale(i / 12, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = Color3.fromRGB(150, 130, 255),
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
	})
end
for i = 1, 7 do
	create("Frame", {
		Parent = loadGrid,
		Position = UDim2.fromScale(0, i / 8),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.fromRGB(150, 130, 255),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
	})
end

-- виньетка по краям
local vignetteLeft = create("Frame", {
	Parent = loader,
	Size = UDim2.new(0.3, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 2,
})
create("UIGradient", {
	Parent = vignetteLeft,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	}),
})
local vignetteRight = create("Frame", {
	Parent = loader,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0.3, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 2,
})
create("UIGradient", {
	Parent = vignetteRight,
	Rotation = 180,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	}),
})

-- адаптивный контент: масштабируется под любой экран и не режется
local loadVP = getViewportSize()
local loadScale = math.clamp(math.min(loadVP.X / 1280, loadVP.Y / 720), 0.35, 1.35)
local loadContent = create("Frame", {
	Parent = loader,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(640, 520),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = false,
	ZIndex = 3,
})
create("UIScale", { Parent = loadContent, Scale = loadScale })

local loaderRing1 = create("Frame", {
	Parent = loadContent,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.27),
	Size = UDim2.fromOffset(170, 170),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Rotation = 0,
})
create("UICorner", { Parent = loaderRing1, CornerRadius = UDim.new(1, 0) })
create("UIStroke", {
	Parent = loaderRing1,
	Color = COLORS.accent2,
	Thickness = 1.2,
	Transparency = 0.58,
})
local loaderRing2 = create("Frame", {
	Parent = loadContent,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.27),
	Size = UDim2.fromOffset(214, 214),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Rotation = 22,
})
create("UICorner", { Parent = loaderRing2, CornerRadius = UDim.new(1, 0) })
create("UIStroke", {
	Parent = loaderRing2,
	Color = Color3.fromRGB(112, 204, 255),
	Thickness = 1,
	Transparency = 0.78,
})

loaderCrystal = buildCrystal(loadContent, 112, true)
loaderCrystal.root.Position = UDim2.fromScale(0.5, 0.27)
loaderCrystal.root.Size = UDim2.fromOffset(112, 112)

-- искры вокруг кристалла
local loaderSparkles = {}
for i, spec in ipairs({
	{ 0.31, 0.16, 8, COLORS.accent2 },
	{ 0.69, 0.21, 6, COLORS.pink },
	{ 0.64, 0.39, 5, Color3.fromRGB(120, 210, 255) },
	{ 0.34, 0.40, 4, Color3.fromRGB(255, 255, 255) },
}) do
	local spark = create("Frame", {
		Parent = loadContent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(spec[1], spec[2]),
		Size = UDim2.fromOffset(spec[3], spec[3]),
		BackgroundColor3 = spec[4],
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Rotation = 45,
		ZIndex = 5,
	})
	create("UICorner", { Parent = spark, CornerRadius = UDim.new(0, 1) })
	table.insert(loaderSparkles, { frame = spark, base = spec[3], phase = i * 1.7 })
end

local loadTitle = create("TextLabel", {
	Parent = loadContent,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.475),
	Size = UDim2.fromOffset(440, 58),
	Font = Enum.Font.GothamBlack,
	Text = "AIMBOT",
	TextSize = 46,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	ZIndex = 4,
})
create("UIGradient", {
	Parent = loadTitle,
	Rotation = 0,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 246, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(204, 178, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(139, 108, 255)),
	}),
})

create("TextLabel", {
	Parent = loadContent,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.535),
	Size = UDim2.fromOffset(440, 22),
	Font = Enum.Font.GothamBold,
	Text = "P R I V A T E   S U I T E   •   v 7 . 3",
	TextSize = 10,
	TextColor3 = COLORS.muted,
	ZIndex = 4,
})

loadStatus = create("TextLabel", {
	Parent = loadContent,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.60),
	Size = UDim2.fromOffset(420, 24),
	Font = Enum.Font.Gotham,
	Text = "Загрузка интерфейса...",
	TextSize = 13,
	TextColor3 = Color3.fromRGB(186, 182, 214),
	ZIndex = 4,
})

local progressTrack = create("Frame", {
	Parent = loadContent,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.675),
	Size = UDim2.fromOffset(380, 8),
	BackgroundColor3 = COLORS.panel2,
	BorderSizePixel = 0,
	ZIndex = 4,
})
create("UICorner", { Parent = progressTrack, CornerRadius = UDim.new(1, 0) })
create("UIStroke", {
	Parent = progressTrack,
	Color = COLORS.panel3,
	Thickness = 1,
	Transparency = 0.4,
})

progressFill = create("Frame", {
	Parent = progressTrack,
	Size = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ZIndex = 5,
})
create("UICorner", { Parent = progressFill, CornerRadius = UDim.new(1, 0) })
create("UIGradient", {
	Parent = progressFill,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, COLORS.accentDeep),
		ColorSequenceKeypoint.new(0.55, COLORS.accent),
		ColorSequenceKeypoint.new(1, COLORS.accent2),
	}),
})
local progressShine = create("Frame", {
	Parent = progressFill,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -18, 0.5, 0),
	Size = UDim2.fromOffset(28, 8),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	ZIndex = 6,
})
create("UIGradient", {
	Parent = progressShine,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
})

percentLabel = create("TextLabel", {
	Parent = loadContent,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.725),
	Size = UDim2.fromOffset(300, 26),
	Font = Enum.Font.GothamBold,
	Text = "0%",
	TextSize = 15,
	TextColor3 = COLORS.accent2,
	ZIndex = 4,
})

-- нижняя полоска с модулями
local loadChips = create("Frame", {
	Parent = loadContent,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.845),
	Size = UDim2.fromOffset(460, 24),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ZIndex = 4,
})
local chipNames = { "AIM", "TRIGGER", "ESP", "CHAMS" }
for i, name in ipairs(chipNames) do
	local chip = create("Frame", {
		Parent = loadChips,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new((i - 0.5) / #chipNames, 0, 0.5, 0),
		Size = UDim2.fromOffset(92, 22),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = chip, CornerRadius = UDim.new(1, 0) })
	create("UIStroke", { Parent = chip, Color = COLORS.panel3, Thickness = 1, Transparency = 0.45 })
	create("TextLabel", {
		Parent = chip,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = name,
		TextSize = 8,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
	})
end

create("TextLabel", {
	Parent = loadContent,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.93),
	Size = UDim2.fromOffset(420, 18),
	Font = Enum.Font.Gotham,
	Text = "Запуск защищённого интерфейса",
	TextSize = 9,
	TextColor3 = COLORS.muted2,
	ZIndex = 4,
})
end

--------------------------------------------------------------------------------
-- ПЛАВАЮЩИЕ КНОПКИ БИНДОВ
--------------------------------------------------------------------------------

local floatGui = create("ScreenGui", {
	Name = "AimbotBinds",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 10001,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local FEATURES = {} -- key -> feature
local floatOffset = 0

-- Перетаскивание пальцем/мышью + тап
local function makeDraggableTap(btn, onTap)
	local activeInput = nil
	local pressPos = nil
	local startPos = nil
	local moved = false

	local function finishPress(input)
		if activeInput ~= input then
			return
		end
		activeInput = nil
		if not moved and onTap then
			onTap()
		end
	end

	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activeInput = input
			pressPos = input.Position
			startPos = btn.Position
			moved = false

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					finishPress(input)
				end
			end)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if activeInput == nil then
			return
		end
		local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement and activeInput.UserInputType == Enum.UserInputType.MouseButton1
		local isTouchMove = input.UserInputType == Enum.UserInputType.Touch and activeInput.UserInputType == Enum.UserInputType.Touch
		if input == activeInput or isMouseMove or isTouchMove then
			local delta = input.Position - pressPos
			if not moved and delta.Magnitude > 8 then
				moved = true
			end
			if moved then
				btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if activeInput ~= nil then
			if input == activeInput or (input.UserInputType == Enum.UserInputType.Touch and activeInput.UserInputType == Enum.UserInputType.Touch) then
				finishPress(activeInput)
			end
		end
	end)
end

local function createFloatingButton(feature)
	local vp = getViewportSize()
	local scale = mobileScale
	local step = 64 * scale
	local startYBase = 96
	local maxRows = math.max(1, math.floor((vp.Y - startYBase - 16) / step))
	local slot = floatOffset
	floatOffset += 1
	local col = math.floor(slot / maxRows)
	local row = slot % maxRows

	local menuRight = (vp.X + MENU_W * scale) / 2
	local naturalBase = menuRight + 16
	local maxBase = vp.X - step - 56 * scale - 8
	local baseX = math.max(8, math.min(naturalBase, maxBase))

	local startX = baseX + col * step
	local startY = startYBase + row * step

	-- Круглая плавающая кнопка бинда: тёмное стекло / изумруд при активации
	local btn = create("TextButton", {
		Parent = floatGui,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(startX, startY),
		Size = UDim2.fromOffset(58, 58),
		BackgroundColor3 = COLORS.bindOff,
		BorderSizePixel = 0,
		Text = "",
		ClipsDescendants = true,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(1, 0) })
	create("UIScale", { Parent = btn, Scale = scale })

	local gradient = create("UIGradient", {
		Parent = btn,
		Rotation = 90,
		Enabled = false,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(84, 238, 166)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(38, 198, 124)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 136, 88)),
		}),
	})

	local glow = create("Frame", {
		Parent = btn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.74, 0.74),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 1,
	})
	create("UICorner", { Parent = glow, CornerRadius = UDim.new(1, 0) })

	local stroke = create("UIStroke", {
		Parent = btn,
		Color = Color3.fromRGB(74, 72, 102),
		Thickness = 2.2,
		Transparency = 0.32,
	})

	local label = create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = feature.short,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		TextStrokeTransparency = 0.75,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
	})

	feature.floatBtn = btn
	feature.floatStroke = stroke
	feature.floatLabel = label

	local function applyFloat()
		local active = feature.get()
		btn.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.bindOff
		btn.BackgroundTransparency = active and 0 or 0.04
		gradient.Enabled = active
		stroke.Color = active and Color3.fromRGB(225, 255, 240) or Color3.fromRGB(74, 72, 102)
		stroke.Transparency = active and 0.18 or 0.32
		label.TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
	end
	feature.updateFloat = applyFloat
	applyFloat()

	makeDraggableTap(btn, function()
		feature.set(not feature.get())
	end)
end

--------------------------------------------------------------------------------
-- ПРЕМИУМ-ГРАФИКА: СТЕКЛО, СВЕЧЕНИЕ, ФАКТУРА
--------------------------------------------------------------------------------

local function addSoftGlow(parent, pos, diameter, color, opacity, zIndex)
	for i = 3, 1, -1 do
		local k = i / 3
		local d = math.floor(diameter * (0.5 + 0.5 * k))
		local orb = create("Frame", {
			Parent = parent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(pos[1], pos[2]),
			Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = color,
			BackgroundTransparency = 1 - opacity * (0.16 + (1 - k) * 0.3),
			BorderSizePixel = 0,
			ZIndex = zIndex or 0,
		})
		create("UICorner", { Parent = orb, CornerRadius = UDim.new(1, 0) })
	end
end

local function addGlassCard(frame, withAccent)
	-- мягкий стеклянный градиент и блик по верхней кромке
	create("UIGradient", {
		Parent = frame,
		Rotation = 118,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(236, 232, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(198, 188, 255)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.12),
			NumberSequenceKeypoint.new(1, 0.24),
		}),
	})
	local topSheen = create("Frame", {
		Parent = frame,
		Position = UDim2.new(0, 9, 0, 0),
		Size = UDim2.new(1, -18, 0, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		ZIndex = 1,
	})
	create("UIGradient", {
		Parent = topSheen,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	local bottomLine = create("Frame", {
		Parent = frame,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(1, -14, 0, 1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 1,
	})
	create("UIGradient", {
		Parent = bottomLine,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	if withAccent then
		local sideGlow = create("Frame", {
			Parent = frame,
			Position = UDim2.fromOffset(0, 8),
			Size = UDim2.new(0, 2, 1, -16),
			BackgroundColor3 = COLORS.accent,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			ZIndex = 2,
		})
		create("UICorner", { Parent = sideGlow, CornerRadius = UDim.new(1, 0) })
		create("UIGradient", {
			Parent = sideGlow,
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.35, 0),
				NumberSequenceKeypoint.new(0.7, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		})
	end
end

--------------------------------------------------------------------------------
-- GUI МЕНЮ
--------------------------------------------------------------------------------

local menuGui = create("ScreenGui", {
	Name = "AimbotMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 10000,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
	Enabled = false,
})

local startVP = getViewportSize()
local menuStartX = math.max(8, math.floor((startVP.X - MENU_W * mobileScale) / 2))
local menuStartY = math.max(8, math.floor((startVP.Y - MENU_H * mobileScale) / 2))
local MENU_SHADOW_DX, MENU_SHADOW_DY = 6, 10

local menuShadow = create("Frame", {
	Parent = menuGui,
	Position = UDim2.fromOffset(menuStartX + MENU_SHADOW_DX, menuStartY + MENU_SHADOW_DY),
	Size = UDim2.fromOffset(MENU_W, MENU_H),
	BackgroundColor3 = Color3.fromRGB(0, 0, 0),
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
	Visible = false,
})
create("UICorner", { Parent = menuShadow, CornerRadius = UDim.new(0, 18) })
create("UIScale", { Parent = menuShadow, Scale = mobileScale })

local menu = create("Frame", {
	Parent = menuGui,
	Position = UDim2.fromOffset(menuStartX, menuStartY),
	Size = UDim2.fromOffset(MENU_W, MENU_H),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Visible = false,
})
create("UICorner", { Parent = menu, CornerRadius = UDim.new(0, 16) })
create("UIGradient", {
	Parent = menu,
	Rotation = 90,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 13, 27)),
		ColorSequenceKeypoint.new(0.48, Color3.fromRGB(10, 10, 18)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(7, 7, 13)),
	}),
})
create("UIStroke", {
	Parent = menu,
	Color = Color3.fromRGB(79, 68, 128),
	Thickness = 1.4,
	Transparency = 0.25,
})
local menuScaleObj = create("UIScale", { Parent = menu, Scale = mobileScale })

-- верхнее мягкое фиолетовое свечение
local menuGlow = create("Frame", {
	Parent = menu,
	Size = UDim2.new(1, 0, 0, 140),
	BackgroundColor3 = COLORS.accent,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	ZIndex = 0,
})
create("UIGradient", {
	Parent = menuGlow,
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82),
		NumberSequenceKeypoint.new(0.55, 0.93),
		NumberSequenceKeypoint.new(1, 1),
	}),
})

-- Фон меню: тонкая техно-сетка, цветные RTX-пятна и световая кромка.
-- Всё лежит под контентом (ZIndex 0-1) и обрезается скруглением меню.
do
	local grid = create("Frame", {
		Parent = menu,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
	})
	for i = 1, 13 do
		create("Frame", {
			Parent = grid,
			Position = UDim2.fromScale(i / 14, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = Color3.fromRGB(144, 126, 255),
			BackgroundTransparency = 0.955,
			BorderSizePixel = 0,
			ZIndex = 0,
		})
	end
	for i = 1, 8 do
		create("Frame", {
			Parent = grid,
			Position = UDim2.fromScale(0, i / 9),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.fromRGB(144, 126, 255),
			BackgroundTransparency = 0.96,
			BorderSizePixel = 0,
			ZIndex = 0,
		})
	end

	addSoftGlow(menu, { 0.72, 0.06 }, 360, COLORS.accent, 0.34, 1)
	addSoftGlow(menu, { 0.96, 0.72 }, 300, COLORS.pink, 0.22, 1)
	addSoftGlow(menu, { 0.12, 1.02 }, 260, Color3.fromRGB(52, 164, 255), 0.14, 1)

	local topLine = create("Frame", {
		Parent = menu,
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UIGradient", {
		Parent = topLine,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accentDeep),
			ColorSequenceKeypoint.new(0.42, COLORS.accent2),
			ColorSequenceKeypoint.new(0.72, COLORS.pink),
			ColorSequenceKeypoint.new(1, COLORS.accentDeep),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 0.35),
		}),
	})

	local cornerShine = create("Frame", {
		Parent = menu,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.2, 0.02),
		Size = UDim2.new(0.75, 0, 0, 170),
		BackgroundColor3 = Color3.fromRGB(210, 190, 255),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Rotation = -9,
		ZIndex = 1,
	})
	create("UIGradient", {
		Parent = cornerShine,
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.5, 0.977),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

local menuOpenTween = nil
function setMenuVisible(shown)
	menuOpenTween = nil
	if shown then
		menu.Visible = true
		menuShadow.Visible = true
		menuScaleObj.Scale = mobileScale * 0.94
		local tween = TweenService:Create(
			menuScaleObj,
			TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = mobileScale }
		)
		menuOpenTween = tween
		tween:Play()
	else
		menu.Visible = false
		menuShadow.Visible = false
	end
end

-- Кнопка открытия/скрытия меню: объёмный фиолетовый кристалл (вместо квадрата)
local menuCrystal = nil
do
	local crystalBtn = create("TextButton", {
		Parent = floatGui,
		AutoButtonColor = false,
		Position = UDim2.new(1, -math.floor(72 * mobileScale + 14), 0, 16),
		Size = UDim2.fromOffset(72, 82),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		ClipsDescendants = false,
	})
	create("UIScale", { Parent = crystalBtn, Scale = mobileScale })

	local crystalHalo = create("Frame", {
		Parent = crystalBtn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.39),
		Size = UDim2.fromOffset(76, 76),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = crystalHalo, CornerRadius = UDim.new(1, 0) })

	local crystalRing = create("Frame", {
		Parent = crystalBtn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.39),
		Size = UDim2.fromOffset(64, 64),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Rotation = 45,
	})
	create("UICorner", { Parent = crystalRing, CornerRadius = UDim.new(1, 0) })
	create("UIStroke", {
		Parent = crystalRing,
		Color = COLORS.accent2,
		Thickness = 1,
		Transparency = 0.55,
	})

	menuCrystal = buildCrystal(crystalBtn, 62, true)
	menuCrystal.root.Position = UDim2.fromScale(0.5, 0.39)
	menuCrystal.root.Size = UDim2.fromOffset(62, 62)

	local labelPill = create("Frame", {
		Parent = crystalBtn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(56, 15),
		BackgroundColor3 = COLORS.panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = labelPill, CornerRadius = UDim.new(1, 0) })
	create("UIStroke", { Parent = labelPill, Color = COLORS.accent, Thickness = 1, Transparency = 0.62 })

	local menuBtnLabel = create("TextLabel", {
		Parent = labelPill,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = "МЕНЮ",
		TextSize = 8,
		TextColor3 = Color3.fromRGB(235, 230, 255),
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		TextStrokeTransparency = 0.45,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
	})

	makeDraggableTap(crystalBtn, function()
		if menuGui.Enabled then
			setMenuVisible(not menu.Visible)
		end
	end)
end

-- Шапка: бренд, статус, кнопка сворачивания
local titleBar = create("Frame", {
	Parent = menu,
	Size = UDim2.new(1, 0, 0, HEADER_H),
	BackgroundTransparency = 1,
	ZIndex = 2,
})

local brandCrystal = buildCrystal(titleBar, 38, true)
brandCrystal.root.AnchorPoint = Vector2.new(0, 0)
brandCrystal.root.Position = UDim2.fromOffset(14, 11)
brandCrystal.root.Size = UDim2.fromOffset(38, 38)
brandCrystal.gem.Rotation = 45

do
	local brandText = create("TextLabel", {
		Parent = titleBar,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(59, 9),
		Size = UDim2.fromOffset(150, 24),
		Font = Enum.Font.GothamBlack,
		Text = "AIMBOT",
		TextSize = 19,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})
	create("UIGradient", {
		Parent = brandText,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(224, 210, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(157, 126, 255)),
		}),
	})
	create("TextLabel", {
		Parent = titleBar,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(60, 31),
		Size = UDim2.fromOffset(300, 16),
		Font = Enum.Font.GothamMedium,
		Text = "P R I V A T E   S U I T E   •   v 7 . 3",
		TextSize = 8,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})
end

local proBadge = create("Frame", {
	Parent = titleBar,
	Position = UDim2.fromOffset(137, 15),
	Size = UDim2.fromOffset(36, 14),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	ZIndex = 4,
})
create("UICorner", { Parent = proBadge, CornerRadius = UDim.new(0, 5) })
create("UIGradient", {
	Parent = proBadge,
	Rotation = 35,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, COLORS.accentDeep),
		ColorSequenceKeypoint.new(1, COLORS.accent2),
	}),
})
create("UIStroke", { Parent = proBadge, Color = Color3.fromRGB(236, 226, 255), Thickness = 1, Transparency = 0.35 })
create("TextLabel", {
	Parent = proBadge,
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamBlack,
	Text = "PRO",
	TextSize = 7,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 5,
})

local statusPill = create("Frame", {
	Parent = titleBar,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -50, 0.5, 0),
	Size = UDim2.fromOffset(190, 28),
	BackgroundColor3 = COLORS.panel2,
	BackgroundTransparency = 0.18,
	BorderSizePixel = 0,
	ZIndex = 4,
})
create("UICorner", { Parent = statusPill, CornerRadius = UDim.new(1, 0) })
create("UIGradient", {
	Parent = statusPill,
	Rotation = 20,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(184, 168, 255)),
	}),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 0.32),
	}),
})
create("UIStroke", { Parent = statusPill, Color = COLORS.accent, Thickness = 1, Transparency = 0.62 })

local statusHalo = create("Frame", {
	Parent = statusPill,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Size = UDim2.fromOffset(20, 20),
	BackgroundColor3 = COLORS.accent,
	BackgroundTransparency = 0.8,
	BorderSizePixel = 0,
	ZIndex = 4,
})
create("UICorner", { Parent = statusHalo, CornerRadius = UDim.new(1, 0) })

local statusDot = create("Frame", {
	Parent = statusPill,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 11, 0.5, 0),
	Size = UDim2.fromOffset(7, 7),
	BackgroundColor3 = COLORS.success,
	BorderSizePixel = 0,
	ZIndex = 5,
})
create("UICorner", { Parent = statusDot, CornerRadius = UDim.new(1, 0) })
create("UIStroke", { Parent = statusDot, Color = Color3.fromRGB(255, 255, 255), Thickness = 1, Transparency = 0.55 })

local statusLabel = create("TextLabel", {
	Parent = statusPill,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(28, 0),
	Size = UDim2.new(1, -38, 1, 0),
	Font = Enum.Font.GothamBold,
	Text = "Игрок найден",
	TextSize = 9,
	TextColor3 = COLORS.accent2,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 5,
})

local hideBtn = create("TextButton", {
	Parent = titleBar,
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = COLORS.panel2,
	BorderSizePixel = 0,
	Text = "—",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = COLORS.muted,
	ZIndex = 4,
})
create("UICorner", { Parent = hideBtn, CornerRadius = UDim.new(0, 9) })
create("UIGradient", {
	Parent = hideBtn,
	Rotation = 90,
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 0.25),
	}),
})
create("UIStroke", { Parent = hideBtn, Color = COLORS.panel3, Thickness = 1, Transparency = 0.45 })
hideBtn.MouseEnter:Connect(function()
	TweenService:Create(hideBtn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.navActive }):Play()
	hideBtn.TextColor3 = COLORS.text
end)
hideBtn.MouseLeave:Connect(function()
	TweenService:Create(hideBtn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.panel2 }):Play()
	hideBtn.TextColor3 = COLORS.muted
end)
hideBtn.Activated:Connect(function()
	setMenuVisible(false)
end)

do
	local headerLine = create("Frame", {
		Parent = menu,
		Position = UDim2.fromOffset(0, HEADER_H - 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UIGradient", {
		Parent = headerLine,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accentDeep),
			ColorSequenceKeypoint.new(0.45, COLORS.accent2),
			ColorSequenceKeypoint.new(0.7, COLORS.pink),
			ColorSequenceKeypoint.new(1, COLORS.accentDeep),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.58),
			NumberSequenceKeypoint.new(0.5, 0.22),
			NumberSequenceKeypoint.new(1, 0.62),
		}),
	})
end

-- Перетаскивание меню за заголовок
local menuDragging = false
local menuDragStart = nil
local menuStartPos = nil

titleBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		menuDragging = true
		menuDragStart = input.Position
		menuStartPos = menu.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
				menuDragging = false
			end
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if menuDragging and menuDragStart and menuStartPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - menuDragStart
		local nx = menuStartPos.X.Offset + delta.X
		local ny = menuStartPos.Y.Offset + delta.Y
		menu.Position = UDim2.new(menuStartPos.X.Scale, nx, menuStartPos.Y.Scale, ny)
		menuShadow.Position = UDim2.new(menuStartPos.X.Scale, nx + MENU_SHADOW_DX, menuStartPos.Y.Scale, ny + MENU_SHADOW_DY)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		menuDragging = false
	end
end)

--------------------------------------------------------------------------------
-- ЭЛЕМЕНТЫ МЕНЮ (премиум-стиль)
--------------------------------------------------------------------------------

local PAGE_PAD = 16
local ROW_H = 44
local ROW_GAP = 7
local SLIDER_H = 58
local SECTION_H = 30
local HINT_GAP = 6

local function newPage()
	local page = create("ScrollingFrame", {
		Parent = menu,
		Position = UDim2.fromOffset(SIDEBAR_W, HEADER_H),
		Size = UDim2.fromOffset(MENU_W - SIDEBAR_W, MENU_H - HEADER_H - FOOTER_H),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COLORS.accent,
		ScrollingEnabled = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		Visible = false,
		ZIndex = 2,
	})
	return { frame = page, y = 10 }
end

local function takeY(page, height, gap)
	local y = page.y
	page.y = page.y + height + (gap or ROW_GAP)
	return y
end

local function finishPage(page)
	page.frame.CanvasSize = UDim2.new(0, 0, 0, page.y + 14)
end

local function bindHover(frame, normalColor, hoverColor, stroke, strokeHover)
	local info = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	frame.MouseEnter:Connect(function()
		TweenService:Create(frame, info, { BackgroundColor3 = hoverColor }):Play()
		if stroke and strokeHover then
			TweenService:Create(stroke, info, { Color = strokeHover }):Play()
		end
	end)
	frame.MouseLeave:Connect(function()
		TweenService:Create(frame, info, { BackgroundColor3 = normalColor }):Play()
		if stroke and strokeHover then
			TweenService:Create(stroke, info, { Color = COLORS.panel3 }):Play()
		end
	end)
end

local function addSection(page, title)
	local y = takeY(page, SECTION_H, 2)
	local marker = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD + 1, y + 8),
		Size = UDim2.fromOffset(3, 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = marker, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = marker,
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accent2),
			ColorSequenceKeypoint.new(1, COLORS.accentDeep),
		}),
	})
	local markerGlow = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD - 2, y + 5),
		Size = UDim2.fromOffset(9, 20),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = markerGlow, CornerRadius = UDim.new(1, 0) })
	create("TextLabel", {
		Parent = page.frame,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PAGE_PAD + 12, y + 3),
		Size = UDim2.new(1, -PAGE_PAD * 2 - 12, 0, 22),
		Font = Enum.Font.GothamBold,
		Text = title,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(190, 182, 228),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})
	local divider = create("Frame", {
		Parent = page.frame,
		Position = UDim2.new(0, PAGE_PAD, 0, y + 27),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, 1),
		BackgroundColor3 = COLORS.panel3,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UIGradient", {
		Parent = divider,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

local function addHint(page, text, height)
	local h = height or 52
	local y = takeY(page, h, HINT_GAP)
	local box = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, h),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = box, CornerRadius = UDim.new(0, 11) })
	create("UIStroke", { Parent = box, Color = COLORS.panel3, Thickness = 1, Transparency = 0.5 })
	addGlassCard(box, false)
	local accentBar = create("Frame", {
		Parent = box,
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.fromOffset(3, math.max(10, h - 20)),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = accentBar, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = accentBar,
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accent2),
			ColorSequenceKeypoint.new(1, COLORS.accentDeep),
		}),
	})
	create("TextLabel", {
		Parent = box,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 5),
		Size = UDim2.new(1, -26, 1, -10),
		Font = Enum.Font.Gotham,
		Text = text,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(166, 163, 194),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})
end

-- Кнопка действия (например, «Проверка камеры»)
local function addButton(page, labelText, buttonText, onClick)
	local y = takeY(page, ROW_H + 2)
	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, ROW_H + 2),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = row, CornerRadius = UDim.new(0, 11) })
	local rowStroke = create("UIStroke", { Parent = row, Color = COLORS.panel3, Thickness = 1, Transparency = 0.55 })
	bindHover(row, COLORS.panel, COLORS.panel2, rowStroke, COLORS.accent)
	addGlassCard(row, true)

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(13, 0),
		Size = UDim2.new(1, -178, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local btn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(150, 30),
		BackgroundColor3 = COLORS.accentDeep,
		BorderSizePixel = 0,
		Text = buttonText,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		ZIndex = 4,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 8) })
	create("UIGradient", {
		Parent = btn,
		Rotation = 20,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(236, 226, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 170, 255)),
		}),
	})
	create("UIStroke", { Parent = btn, Color = Color3.fromRGB(214, 198, 255), Thickness = 1, Transparency = 0.25 })
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.accent }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.accentDeep }):Play()
	end)
	btn.Activated:Connect(function()
		if onClick then
			onClick()
		end
	end)
	return btn
end

-- Информационный блок с изменяемым текстом (диагностика)
local function addInfoBox(page, height)
	local y = takeY(page, height)
	local box = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, height),
		BackgroundColor3 = Color3.fromRGB(13, 12, 23),
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = box, CornerRadius = UDim.new(0, 11) })
	create("UIStroke", { Parent = box, Color = COLORS.panel3, Thickness = 1, Transparency = 0.4 })
	addGlassCard(box, false)
	local glowLine = create("Frame", {
		Parent = box,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.fromOffset(64, 2),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = glowLine, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = glowLine,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accent2),
			ColorSequenceKeypoint.new(1, COLORS.accentDeep),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
	local label = create("TextLabel", {
		Parent = box,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(11, 9),
		Size = UDim2.new(1, -22, 1, -16),
		Font = Enum.Font.GothamMedium,
		Text = "",
		TextSize = 9,
		TextColor3 = Color3.fromRGB(200, 196, 226),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.25,
		ZIndex = 4,
	})
	return label
end

-- Тумблер: карточка + фиолетовая пилюля + «БИНД»
local function addToggle(page, labelText, key, short, bindable)
	local y = takeY(page, ROW_H)

	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, ROW_H),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = row, CornerRadius = UDim.new(0, 11) })
	local rowStroke = create("UIStroke", { Parent = row, Color = COLORS.panel3, Thickness = 1, Transparency = 0.55 })
	bindHover(row, COLORS.panel, COLORS.panel2, rowStroke, COLORS.accent)
	addGlassCard(row, true)

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(13, 0),
		Size = bindable and UDim2.new(1, -126, 1, 0) or UDim2.new(1, -68, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local stateBtn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(42, 22),
		BackgroundColor3 = COLORS.switchOff,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 4,
	})
	create("UICorner", { Parent = stateBtn, CornerRadius = UDim.new(1, 0) })
	local stateGradient = create("UIGradient", {
		Parent = stateBtn,
		Rotation = 25,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accentDeep),
			ColorSequenceKeypoint.new(0.55, COLORS.accent),
			ColorSequenceKeypoint.new(1, COLORS.accent2),
		}),
		Enabled = false,
	})
	local stateStroke = create("UIStroke", {
		Parent = stateBtn,
		Color = COLORS.panel3,
		Thickness = 1,
		Transparency = 0.5,
	})

	local knob = create("Frame", {
		Parent = stateBtn,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Color3.fromRGB(160, 158, 184),
		BorderSizePixel = 0,
		ZIndex = 5,
	})
	create("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = knob,
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(208, 200, 236)),
		}),
	})
	create("UIStroke", { Parent = knob, Color = Color3.fromRGB(255, 255, 255), Thickness = 1, Transparency = 0.35 })
	local knobHalo = create("Frame", {
		Parent = stateBtn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 11, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = COLORS.accent2,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = knobHalo, CornerRadius = UDim.new(1, 0) })

	local feature = {
		id = key,
		label = labelText,
		short = short,
		bind = false,
		get = function()
			return CONFIG[key]
		end,
	}
	FEATURES[key] = feature

	local function applyState()
		local active = CONFIG[key]
		local info = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(stateBtn, info, { BackgroundColor3 = active and COLORS.accent or COLORS.switchOff }):Play()
		TweenService:Create(knob, info, {
			Position = active and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(160, 158, 184),
		}):Play()
		TweenService:Create(knobHalo, info, {
			Position = active and UDim2.new(1, -11, 0.5, 0) or UDim2.new(0, 11, 0.5, 0),
			BackgroundTransparency = active and 0.68 or 0.9,
		}):Play()
		stateGradient.Enabled = active
		stateStroke.Color = active and Color3.fromRGB(226, 214, 255) or COLORS.panel3
		stateStroke.Transparency = active and 0.25 or 0.5
		if feature.updateFloat then
			feature.updateFloat()
		end
	end

	local function setValue(v)
		CONFIG[key] = v
		applyState()
	end

	feature.set = setValue
	feature.refresh = applyState

	stateBtn.Activated:Connect(function()
		setValue(not CONFIG[key])
	end)

	if bindable then
		local bindBtn = create("TextButton", {
			Parent = row,
			AutoButtonColor = false,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -62, 0.5, 0),
			Size = UDim2.fromOffset(46, 24),
			BackgroundColor3 = COLORS.panel2,
			BorderSizePixel = 0,
			Text = "БИНД",
			Font = Enum.Font.GothamBold,
			TextSize = 8,
			TextColor3 = COLORS.muted,
			ZIndex = 4,
		})
		create("UICorner", { Parent = bindBtn, CornerRadius = UDim.new(0, 7) })
		local bindStroke = create("UIStroke", { Parent = bindBtn, Color = COLORS.panel3, Thickness = 1, Transparency = 0.45 })

		local function applyBind()
			if feature.bind then
				bindBtn.BackgroundColor3 = COLORS.bindOn
				bindBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				bindStroke.Color = COLORS.success
				bindStroke.Transparency = 0.25
				if not feature.floatBtn then
					createFloatingButton(feature)
				end
				feature.floatBtn.Visible = true
				if feature.updateFloat then
					feature.updateFloat()
				end
			else
				bindBtn.BackgroundColor3 = COLORS.panel2
				bindBtn.TextColor3 = COLORS.muted
				bindStroke.Color = COLORS.panel3
				bindStroke.Transparency = 0.45
				if feature.floatBtn then
					feature.floatBtn.Visible = false
				end
			end
		end

		bindBtn.Activated:Connect(function()
			feature.bind = not feature.bind
			applyBind()
		end)
	end

	applyState()
end

-- Селектор (переключение по клику)
local function addSelector(page, labelText, key, options)
	local y = takeY(page, ROW_H)

	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, ROW_H),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = row, CornerRadius = UDim.new(0, 11) })
	local rowStroke = create("UIStroke", { Parent = row, Color = COLORS.panel3, Thickness = 1, Transparency = 0.55 })
	bindHover(row, COLORS.panel, COLORS.panel2, rowStroke, COLORS.accent)
	addGlassCard(row, true)

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(13, 0),
		Size = UDim2.new(1, -188, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local btn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(174, 28),
		BackgroundColor3 = COLORS.panel2,
		BorderSizePixel = 0,
		Text = "",
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = COLORS.text,
		ZIndex = 4,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 8) })
	create("UIGradient", {
		Parent = btn,
		Rotation = 20,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 204, 255)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04),
			NumberSequenceKeypoint.new(1, 0.28),
		}),
	})
	local btnStroke = create("UIStroke", { Parent = btn, Color = COLORS.panel3, Thickness = 1, Transparency = 0.35 })
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.navActive }):Play()
		btnStroke.Color = COLORS.accent
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.panel2 }):Play()
		btnStroke.Color = COLORS.panel3
	end)

	local index = 1
	for i, option in ipairs(options) do
		if option.value == CONFIG[key] then
			index = i
			break
		end
	end

	local function apply()
		local option = options[index]
		btn.Text = option.text .. "   ›"
		CONFIG[key] = option.value
	end
	apply()

	btn.Activated:Connect(function()
		index = index % #options + 1
		apply()
	end)
end

-- Слайдер: подпись, значение, «СБРОС», фиолетовый трек с круглым ползунком
local function addSlider(page, labelText, min, max, key, unit)
	local defaultValue = CONFIG[key]
	local y = takeY(page, SLIDER_H)

	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, SLIDER_H),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = row, CornerRadius = UDim.new(0, 11) })
	local rowStroke = create("UIStroke", { Parent = row, Color = COLORS.panel3, Thickness = 1, Transparency = 0.55 })
	bindHover(row, COLORS.panel, COLORS.panel2, rowStroke, COLORS.accent)
	addGlassCard(row, true)

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(13, 7),
		Size = UDim2.new(1, -210, 0, 18),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local valueLabel = create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -68, 0, 7),
		Size = UDim2.fromOffset(92, 18),
		Font = Enum.Font.GothamBold,
		Text = "",
		TextSize = 11,
		TextColor3 = COLORS.accent2,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	local resetBtn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 7),
		Size = UDim2.fromOffset(46, 20),
		BackgroundColor3 = COLORS.panel2,
		BorderSizePixel = 0,
		Text = "СБРОС",
		Font = Enum.Font.GothamBold,
		TextSize = 8,
		TextColor3 = COLORS.muted,
		ZIndex = 4,
	})
	create("UICorner", { Parent = resetBtn, CornerRadius = UDim.new(0, 6) })
	local resetStroke = create("UIStroke", { Parent = resetBtn, Color = COLORS.panel3, Thickness = 1, Transparency = 0.5 })
	resetBtn.MouseEnter:Connect(function()
		resetBtn.BackgroundColor3 = COLORS.navActive
		resetBtn.TextColor3 = COLORS.accent2
		resetStroke.Color = COLORS.accent
	end)
	resetBtn.MouseLeave:Connect(function()
		resetBtn.BackgroundColor3 = COLORS.panel2
		resetBtn.TextColor3 = COLORS.muted
		resetStroke.Color = COLORS.panel3
	end)

	local trackArea = create("Frame", {
		Parent = row,
		Position = UDim2.fromOffset(13, 30),
		Size = UDim2.new(1, -26, 0, 22),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Active = true,
	})

	local bar = create("Frame", {
		Parent = trackArea,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 8),
		BackgroundColor3 = COLORS.track,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = bar, CornerRadius = UDim.new(1, 0) })
	create("UIStroke", { Parent = bar, Color = COLORS.panel3, Thickness = 1, Transparency = 0.5 })
	create("UIGradient", {
		Parent = bar,
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 0.35),
		}),
	})

	local fill = create("Frame", {
		Parent = bar,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 5,
	})
	create("UICorner", { Parent = fill, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = fill,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, COLORS.accentDeep),
			ColorSequenceKeypoint.new(0.55, COLORS.accent),
			ColorSequenceKeypoint.new(1, COLORS.accent2),
		}),
	})

	local knob = create("Frame", {
		Parent = bar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	create("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })
	create("UIStroke", { Parent = knob, Color = COLORS.accent2, Thickness = 2, Transparency = 0.25 })
	local knobHalo = create("Frame", {
		Parent = knob,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.85, 1.85),
		BackgroundColor3 = COLORS.accent2,
		BackgroundTransparency = 0.78,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = knobHalo, CornerRadius = UDim.new(1, 0) })
	local knobCore = create("Frame", {
		Parent = knob,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.45, 0.45),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		ZIndex = 7,
	})
	create("UICorner", { Parent = knobCore, CornerRadius = UDim.new(1, 0) })

	local function setValue(v)
		v = math.clamp(v, min, max)
		CONFIG[key] = v
		local alpha = (v - min) / (max - min)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = string.format("%d%s", math.floor(v + 0.5), unit or "")
	end

	local function updateFromInput(input)
		local alpha = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		setValue(min + (max - min) * alpha)
	end

	local sliderDragging = false
	local sliderInput = nil
	local function startDrag(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDragging = true
			sliderInput = input
			updateFromInput(input)
		end
	end

	trackArea.InputBegan:Connect(startDrag)
	bar.InputBegan:Connect(startDrag)
	fill.InputBegan:Connect(startDrag)
	knob.InputBegan:Connect(startDrag)

	UserInputService.InputChanged:Connect(function(input)
		if sliderDragging and (input == sliderInput or input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromInput(input)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if sliderDragging and (input == sliderInput or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			sliderDragging = false
			sliderInput = nil
		end
	end)

	resetBtn.Activated:Connect(function()
		setValue(defaultValue)
	end)

	setValue(defaultValue)
end

--------------------------------------------------------------------------------
-- СТРАНИЦЫ МЕНЮ
--------------------------------------------------------------------------------

local aimPage = newPage()
local espPage = newPage()
local chamsPage = newPage()

-- АИМ
addSection(aimPage, "БОЕВОЙ МОДУЛЬ")
addToggle(aimPage, "Аимбот", "aimbot", "AIM", true)
addToggle(aimPage, "Аим всегда", "aimAlways", "AUTO", true)
addToggle(aimPage, "Аим по ботам / NPC", "aimNpcs", "NPC", true)
addToggle(aimPage, "Поворот тела", "aimRotate", "BODY", true)
addSelector(aimPage, "Цель аима", "targetPart", {
	{ value = "Head", text = "Голова" },
	{ value = "HumanoidRootPart", text = "Корпус" },
})
addSelector(aimPage, "Приоритет", "priority", {
	{ value = "fov", text = "Ближе к прицелу" },
	{ value = "distance", text = "Ближе по дистанции" },
	{ value = "health", text = "Меньше HP" },
})

addSection(aimPage, "ПРОВЕРКИ ЦЕЛИ")
addToggle(aimPage, "Не аимить союзников", "aimTeamCheck", "TEAM", true)
addToggle(aimPage, "Только в зоне видимости", "aimVisibleCheck", "VIS", true)

addSection(aimPage, "НАВЕДЕНИЕ")
addToggle(aimPage, "FOV круг", "aimFovCircle", "FOV", true)
addSlider(aimPage, "FOV (радиус)", 40, 3000, "aimFov", " px")
addSelector(aimPage, "Скорость аима", "aimSpeed", {
	{ value = "verylow", text = "Очень низкая" },
	{ value = "low", text = "Низкая" },
	{ value = "medium", text = "Средняя" },
	{ value = "high", text = "Высокая" },
	{ value = "max", text = "Максимальная" },
})
addSlider(aimPage, "Дистанция аима", 50, 8000, "aimDistance", " м")
addSlider(aimPage, "Упреждение", 0, 100, "aimPrediction", "%")

addSection(aimPage, "ТРИГГЕР БОТ")
addToggle(aimPage, "Триггер бот", "triggerEnabled", "TRIG", true)
addToggle(aimPage, "Стрелять по ботам / NPC", "triggerNpcs", "TNPC", true)
addToggle(aimPage, "Не стрелять по союзникам", "triggerTeamCheck", "TTEAM", true)
addToggle(aimPage, "Только в зоне видимости", "triggerVisible", "TVIS", true)
addSelector(aimPage, "Способ выстрела", "triggerMode", {
	{ value = "auto", text = "Авто (мобильный / ПК)" },
	{ value = "mouse", text = "Мышь executor" },
	{ value = "vim", text = "VIM (вирт. клик)" },
	{ value = "touch", text = "Touch (моб. кнопка)" },
	{ value = "virtualuser", text = "VirtualUser" },
	{ value = "activate", text = "Tool:Activate" },
})
addSlider(aimPage, "Радиус прицела (триггер)", 2, 80, "triggerFov", " px")
addSlider(aimPage, "Дистанция триггера", 50, 4000, "triggerDistance", " м")
addSlider(aimPage, "Задержка выстрела", 40, 500, "triggerCooldown", " мс")

addSection(aimPage, "МЕТОД И ДИАГНОСТИКА")
addSelector(aimPage, "Метод аима", "aimMethod", {
	{ value = "auto", text = "Авто (умный)" },
	{ value = "scriptable", text = "Scriptable (фикс камеры)" },
	{ value = "camera", text = "Камера (CFrame)" },
	{ value = "mouse", text = "Мышь (эмуляция)" },
	{ value = "body", text = "Тело" },
})
addButton(aimPage, "Проверка камеры", "ЗАПУСТИТЬ", function()
	cameraTestRequested = true
end)
aimDiagLabel = addInfoBox(aimPage, 112)
finishPage(aimPage)

-- ESP
addHint(espPage, "ESP рисует поверх игры и виден сквозь стены. «Только в зоне видимости» выключено по умолчанию — если включить, цели за укрытием будут скрыты. Мёртвые тела и обломки игнорируются.", 54)
addSection(espPage, "ОСНОВНОЕ")
addToggle(espPage, "ESP", "espEnabled", "ESP", true)
addToggle(espPage, "Показывать игроков", "espPlayers", "PLR", true)
addToggle(espPage, "Показывать ботов / NPC", "espNpcs", "BOT", true)
addToggle(espPage, "Не показывать союзников", "espIgnoreTeam", "ALLY", true)
addToggle(espPage, "Только в зоне видимости", "espVisible", "VIS", true)

addSection(espPage, "ЭЛЕМЕНТЫ")
addToggle(espPage, "Боксы", "espBoxes", "BOX", true)
addToggle(espPage, "Имена", "espNames", "NAME", true)
addToggle(espPage, "Здоровье", "espHealth", "HP", true)
addToggle(espPage, "Дистанция", "espDistances", "DIST", true)
addToggle(espPage, "Трассеры", "espTracers", "LINE", true)

addSection(espPage, "ОФОРМЛЕНИЕ")
addSelector(espPage, "Цвет ESP", "espColor", {
	{ value = "purple", text = "Фиолетовый" },
	{ value = "red", text = "Красный" },
	{ value = "green", text = "Зелёный" },
	{ value = "cyan", text = "Голубой" },
	{ value = "yellow", text = "Жёлтый" },
	{ value = "white", text = "Белый" },
	{ value = "team", text = "Цвет команды" },
})
addSelector(espPage, "Трассеры от", "espTracerFrom", {
	{ value = "bottom", text = "Низа экрана" },
	{ value = "center", text = "Центра" },
})

addSection(espPage, "ПАРАМЕТРЫ")
addSlider(espPage, "Дистанция ESP", 50, 8000, "espDistance", " м")
finishPage(espPage)

-- ЧАМСЫ
addHint(chamsPage, "Чамы подсвечивают модель: заливка Highlight + объёмные 3D-боксы на частях (резервный слой). Если ты один в игре — включи «Чамы на себя». Мёртвые тела не подсвечиваются.", 54)
addSection(chamsPage, "ОСНОВНОЕ")
addToggle(chamsPage, "Чамы", "chamsEnabled", "CHAMS", true)
addSelector(chamsPage, "Цвет чамсов", "chamsColor", {
	{ value = "purple", text = "Фиолетовый" },
	{ value = "red", text = "Красный" },
	{ value = "green", text = "Зелёный" },
	{ value = "cyan", text = "Голубой" },
	{ value = "yellow", text = "Жёлтый" },
	{ value = "white", text = "Белый" },
	{ value = "team", text = "Цвет команды" },
})
addSlider(chamsPage, "Заливка", 0, 100, "chamsFill", "%")

addSection(chamsPage, "ОФОРМЛЕНИЕ")
addToggle(chamsPage, "Контур", "chamsOutline", "OUT", true)
addToggle(chamsPage, "Сквозь стены", "chamsWalls", "WALL", true)
addToggle(chamsPage, "3D-боксы (резерв)", "chamsBoxes", "CBOX", true)

addSection(chamsPage, "ФИЛЬТРЫ")
addToggle(chamsPage, "Чамы на себя", "chamsSelf", "SELF", true)
addToggle(chamsPage, "Чамы на игроков", "chamsPlayers", "CPLR", true)
addToggle(chamsPage, "Чамы на ботов / NPC", "chamsNpcs", "CNPC", true)
addToggle(chamsPage, "Не показывать союзников", "chamsIgnoreTeam", "CTEAM", true)
addSlider(chamsPage, "Дистанция чамсов", 50, 6000, "chamsDistance", " м")
finishPage(chamsPage)

-- ПОМОЩЬ
local helpPage = newPage()
addSection(helpPage, "КАК ПОЛЬЗОВАТЬСЯ")
addHint(helpPage, "АИМБОТ: включи «Аимбот» во вкладке АИМ. «Аим всегда» уже включён — наведение работает без удержания кнопок. В режиме «Авто» скрипт сам переводит камеру в Scriptable и удерживает CFrame, поэтому аим работает даже в играх со своей камерой (Rivals и подобных).", 72)
addHint(helpPage, "ТРИГГЕР БОТ: стреляет только когда противник реально под прицелом (в радиусе «Радиус прицела», по умолчанию 14 px от центра). На телефоне «Авто» не использует PC-мышь/VIM (они ломают джойстик): сначала Tool:Activate, затем кнопка огня через firesignal/getconnections, затем безопасный Touch с уникальным id. На ПК «Авто» работает через мышь executor'а/VIM.", 86)
addHint(helpPage, "ЕСЛИ АИМ НЕ РАБОТАЕТ: 1) открой диагностику внизу вкладки АИМ — там видно количество целей, метод, доступные способы ввода и статус триггера; 2) выбери метод «Scriptable (фикс камеры)»; 3) нажми «Проверка камеры»; 4) увеличь FOV и дистанцию; 5) в пустом плейсе без игроков и NPC цели нет.", 82)
addHint(helpPage, "МЕТОДЫ АИМА: «Авто» — Scriptable-камера для игр с собственной камерой; «Scriptable» — принудительно; «Камера» — обычный CFrame; «Мышь» — эмуляция движения мыши; «Тело» — поворот персонажа. Скорость аима выбирается режимом: Очень низкая / Низкая / Средняя / Высокая / Максимальная.", 72)
addHint(helpPage, "ESP: рисует боксы, имена, здоровье, дистанцию и трассеры поверх игры. По умолчанию видно сквозь стены; «Только в зоне видимости» скрывает цели за укрытиями. Работает для игроков и NPC.", 54)
addHint(helpPage, "ЧАМСЫ: включи «Чамы». Для проверки в одиночной игре включи «Чамы на себя». «Сквозь стены» делает подсветку видимой через препятствия, «3D-боксы» — резервный слой, если Highlight не отображается.", 54)
addHint(helpPage, "БИНДЫ: нажми «БИНД» в строке функции — появится круглая кнопка. Тап — вкл/выкл, перетаскивание — переместить. Фиолетовый кристалл в правом верхнем углу открывает и сворачивает меню.", 54)
addHint(helpPage, "ТЕЛЕФОН: меню масштабируется автоматически, списки прокручиваются свайпом. Кристалл меню остаётся на экране, даже когда меню скрыто.", 46)
finishPage(helpPage)

--------------------------------------------------------------------------------
-- БОКОВОЕ МЕНЮ (КАТЕГОРИИ) + ФУТЕР
--------------------------------------------------------------------------------

local tabs = {
	{ id = "aim", text = "АИМ", icon = "A", page = aimPage.frame, button = nil, bar = nil, label = nil, badge = nil, badgeLabel = nil, active = false },
	{ id = "esp", text = "ESP", icon = "E", page = espPage.frame, button = nil, bar = nil, label = nil, badge = nil, badgeLabel = nil, active = false },
	{ id = "chams", text = "ЧАМСЫ", icon = "C", page = chamsPage.frame, button = nil, bar = nil, label = nil, badge = nil, badgeLabel = nil, active = false },
	{ id = "help", text = "ПОМОЩЬ", icon = "?", page = helpPage.frame, button = nil, bar = nil, label = nil, badge = nil, badgeLabel = nil, active = false },
}

local sideHeight = MENU_H - HEADER_H - FOOTER_H

local sideBg = create("Frame", {
	Parent = menu,
	Position = UDim2.fromOffset(0, HEADER_H),
	Size = UDim2.fromOffset(SIDEBAR_W - 1, sideHeight),
	BackgroundColor3 = Color3.fromRGB(12, 11, 22),
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	ZIndex = 1,
})
create("UIGradient", {
	Parent = sideBg,
	Rotation = 90,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 20, 46)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(14, 13, 27)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(9, 9, 18)),
	}),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(1, 0.28),
	}),
})
addSoftGlow(sideBg, { 0.2, 0.06 }, 190, COLORS.accent, 0.26, 1)
addSoftGlow(sideBg, { 0.85, 0.94 }, 170, Color3.fromRGB(86, 170, 255), 0.14, 1)

local sidebar = create("Frame", {
	Parent = menu,
	Position = UDim2.fromOffset(0, HEADER_H),
	Size = UDim2.fromOffset(SIDEBAR_W, sideHeight),
	BackgroundTransparency = 1,
	ZIndex = 2,
})

do
	local sideDivider = create("Frame", {
		Parent = sidebar,
		Position = UDim2.fromOffset(SIDEBAR_W - 1, 0),
		Size = UDim2.fromOffset(1, sideHeight),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
	})
	create("UIGradient", {
		Parent = sideDivider,
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.35, 0.58),
			NumberSequenceKeypoint.new(0.75, 0.8),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})
end

create("TextLabel", {
	Parent = sidebar,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(18, 11),
	Size = UDim2.fromOffset(120, 14),
	Font = Enum.Font.GothamBold,
	Text = "Н А В И Г А Ц И Я",
	TextSize = 8,
	TextColor3 = COLORS.muted2,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
})

local function selectTab(id)
	for _, tab in ipairs(tabs) do
		local active = tab.id == id
		tab.active = active
		tab.page.Visible = active
		tab.button.BackgroundColor3 = active and COLORS.navActive or COLORS.panel
		tab.button.BackgroundTransparency = active and 0.06 or 1
		tab.buttonStroke.Color = active and COLORS.accent2 or COLORS.panel3
		tab.buttonStroke.Transparency = active and 0.4 or 1
		if tab.gradient then
			tab.gradient.Enabled = active
		end
		if tab.glow then
			tab.glow.Visible = active
		end
		tab.bar.Visible = active
		tab.label.TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
		tab.badge.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.panel2
		tab.badgeLabel.TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
		if active then
			tab.page.CanvasPosition = Vector2.new(0, 0)
		end
	end
end

for i, tab in ipairs(tabs) do
	local btn = create("TextButton", {
		Parent = sidebar,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(11, 34 + (i - 1) * 44),
		Size = UDim2.fromOffset(SIDEBAR_W - 22, 38),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		ZIndex = 3,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 10) })
	local btnGradient = create("UIGradient", {
		Parent = btn,
		Rotation = 25,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(230, 220, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 160, 255)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0.25),
		}),
		Enabled = false,
	})
	local btnStroke = create("UIStroke", { Parent = btn, Color = COLORS.panel3, Thickness = 1, Transparency = 1 })

	local tabGlow = create("Frame", {
		Parent = btn,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 34, 0.5, 0),
		Size = UDim2.fromOffset(58, 38),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	})
	create("UICorner", { Parent = tabGlow, CornerRadius = UDim.new(1, 0) })

	local bar = create("Frame", {
		Parent = btn,
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.fromOffset(3, 18),
		BackgroundColor3 = COLORS.accent2,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
	})
	create("UICorner", { Parent = bar, CornerRadius = UDim.new(1, 0) })
	create("UIGradient", {
		Parent = bar,
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, COLORS.accent),
		}),
	})

	local badge = create("Frame", {
		Parent = btn,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = COLORS.panel2,
		BorderSizePixel = 0,
		ZIndex = 4,
	})
	create("UICorner", { Parent = badge, CornerRadius = UDim.new(0, 7) })
	create("UIGradient", {
		Parent = badge,
		Rotation = 35,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 158, 255)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0.25),
		}),
	})

	local badgeLabel = create("TextLabel", {
		Parent = badge,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBlack,
		Text = tab.icon,
		TextSize = 10,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
	})

	local label = create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(43, 0),
		Size = UDim2.new(1, -43, 1, 0),
		Font = Enum.Font.GothamBold,
		Text = tab.text,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	})

	tab.button = btn
	tab.buttonStroke = btnStroke
	tab.gradient = btnGradient
	tab.glow = tabGlow
	tab.bar = bar
	tab.label = label
	tab.badge = badge
	tab.badgeLabel = badgeLabel

	btn.MouseEnter:Connect(function()
		if not tab.active then
			btn.BackgroundColor3 = COLORS.panel
			btn.BackgroundTransparency = 0.45
			btnStroke.Color = COLORS.panel3
			btnStroke.Transparency = 0.4
		end
	end)
	btn.MouseLeave:Connect(function()
		if not tab.active then
			btn.BackgroundTransparency = 1
			btnStroke.Transparency = 1
		end
	end)

	btn.Activated:Connect(function()
		selectTab(tab.id)
	end)
end

-- нижняя подсказка в сайдбаре
local sideTip = create("Frame", {
	Parent = sidebar,
	Position = UDim2.fromOffset(11, sideHeight - 86),
	Size = UDim2.fromOffset(SIDEBAR_W - 22, 74),
	BackgroundColor3 = COLORS.panel,
	BackgroundTransparency = 0.12,
	BorderSizePixel = 0,
	ZIndex = 3,
})
create("UICorner", { Parent = sideTip, CornerRadius = UDim.new(0, 10) })
create("UIStroke", { Parent = sideTip, Color = COLORS.accent, Thickness = 1, Transparency = 0.72 })
addGlassCard(sideTip, false)
create("TextLabel", {
	Parent = sideTip,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(10, 7),
	Size = UDim2.new(1, -20, 0, 14),
	Font = Enum.Font.GothamBold,
	Text = "Б И Н Д Ы",
	TextSize = 8,
	TextColor3 = COLORS.accent2,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4,
})
create("TextLabel", {
	Parent = sideTip,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(10, 22),
	Size = UDim2.new(1, -20, 1, -28),
	Font = Enum.Font.Gotham,
	Text = "Круглая кнопка на экране: тап — вкл/выкл, перетаскивание — переместить.",
	TextSize = 8,
	TextColor3 = COLORS.muted,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 4,
})

selectTab("aim")

-- Футер
local footer = create("Frame", {
	Parent = menu,
	Position = UDim2.new(0, 0, 1, -FOOTER_H),
	Size = UDim2.fromOffset(MENU_W, FOOTER_H),
	BackgroundTransparency = 1,
	ZIndex = 3,
})
do
	local footerLine = create("Frame", {
		Parent = footer,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
	})
	create("UIGradient", {
		Parent = footerLine,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.45, 0.35),
			NumberSequenceKeypoint.new(0.75, 0.55),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
	})
end
create("TextLabel", {
	Parent = footer,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(18, 0),
	Size = UDim2.new(1, -290, 1, 0),
	Font = Enum.Font.GothamBold,
	Text = "AIMBOT SUITE  •  v7.3",
	TextSize = 8,
	TextColor3 = COLORS.muted2,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
})
create("TextLabel", {
	Parent = footer,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.fromOffset(260, 16),
	Font = Enum.Font.Gotham,
	Text = isTouchDevice() and "Кристалл меню — свернуть / открыть" or "RightShift — открыть / скрыть меню",
	TextSize = 8,
	TextColor3 = COLORS.muted2,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
})

-- Статус в шапке: цель аима или наличие игроков/NPC
task.spawn(function()
	while true do
		if CONFIG.aimbot then
			if currentAimTarget then
				local shortName = tostring(currentAimTarget)
				if #shortName > 17 then
					shortName = string.sub(shortName, 1, 16) .. "…"
				end
				statusLabel.Text = "Цель: " .. shortName
				statusLabel.TextColor3 = COLORS.accent2
				statusDot.BackgroundColor3 = COLORS.accent2
			else
				statusLabel.Text = "Нет цели"
				statusLabel.TextColor3 = COLORS.muted
				statusDot.BackgroundColor3 = COLORS.muted
			end
		else
			local found = #Players:GetPlayers() > 1 or #npcList > 0
			if found then
				statusLabel.Text = "Игрок найден"
				statusLabel.TextColor3 = COLORS.success
				statusDot.BackgroundColor3 = COLORS.success
			else
				statusLabel.Text = "Игроков нет"
				statusLabel.TextColor3 = COLORS.muted
				statusDot.BackgroundColor3 = COLORS.muted
			end
		end
		task.wait(0.35)
	end
end)

-- лёгкая анимация кристаллов (парение и пульсация свечения)
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	if menuCrystal and menuCrystal.root and menuCrystal.root.Parent then
		menuCrystal.root.Rotation = math.sin(t * 1.35) * 5
		if menuCrystal.glow then
			menuCrystal.glow.BackgroundTransparency = 0.82 + math.sin(t * 2.6) * 0.05
			menuCrystal.glow.UIStroke.Transparency = 0.76 + math.sin(t * 2.6) * 0.06
		end
		if menuCrystal.shine then
			menuCrystal.shine.BackgroundTransparency = 0.24 + math.sin(t * 2.0) * 0.07
		end
	end
	if loaderCrystal and loaderCrystal.root and loaderCrystal.root.Parent then
		loaderCrystal.root.Rotation = math.sin(t * 1.15) * 6
		loaderCrystal.root.Position = UDim2.new(0.5, 0, 0.27, math.sin(t * 1.6) * 4)
		if loaderCrystal.glow then
			loaderCrystal.glow.BackgroundTransparency = 0.8 + math.sin(t * 2.4) * 0.05
			if loaderCrystal.glow.UIStroke then
				loaderCrystal.glow.UIStroke.Transparency = 0.74 + math.sin(t * 2.4) * 0.07
			end
		end
		if loaderCrystal.shine then
			loaderCrystal.shine.BackgroundTransparency = 0.24 + math.sin(t * 2.0) * 0.08
		end
	end
end)

--------------------------------------------------------------------------------
-- FOV КРУГ
--------------------------------------------------------------------------------

local fovGui = create("ScreenGui", {
	Name = "AimbotFov",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 9998,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local fovCircle = create("Frame", {
	Parent = fovGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(280, 280),
	Visible = false,
})
create("UICorner", { Parent = fovCircle, CornerRadius = UDim.new(1, 0) })
create("UIStroke", {
	Parent = fovCircle,
	Color = COLORS.accent,
	Thickness = 1.5,
	Transparency = 0.35,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
})

--------------------------------------------------------------------------------
-- ОБЩИЙ СПИСОК ЦЕЛЕЙ (ИГРОКИ + БОТЫ/NPC) ДЛЯ ESP, ЧАМСОВ И АИМА
--------------------------------------------------------------------------------

-- Модели мёртвых тел/тряпок/«призраков», которые некоторые игры оставляют в Workspace.
-- Их нельзя брать в цели: иначе аимбот «залипает» на трупе и не реагирует на живых.
local DEAD_STRONG = {
	"deadbody", "deadbodies", "deadplayer", "deadnpc", "deadmodel",
	"corpse", "cadaver", "ragdoll", "ragdolled", "bodypart", "dismember",
	"severed", "мертв", "труп",
}
local DEAD_EXACT = {
	dead = true, body = true, corpse = true, ragdoll = true, ghost = true,
	specter = true, spectre = true, remains = true, skeleton = true,
	bodypart = true, bodyparts = true, torso = true, limb = true, arm = true,
	leg = true, head = true, piece = true, chunk = true,
}
local DEAD_CONTAINER_STRONG = {
	"deadbody", "deadbodies", "deadplayers", "deadnpcs", "corpse", "ragdoll", "graveyard",
}
local DEAD_CONTAINER_EXACT = {
	dead = true, corpses = true, ragdolls = true, spectators = true, ghosts = true,
	deadfolder = true,
}

local deadTargets = {} -- [character] = os.clock() + 5 (чёрный список после смерти)

local function normalizeName(name)
	return tostring(name or ""):lower():gsub("[%s_%-]", "")
end

-- Модели, которые принадлежат локальному игроку/камере (viewmodel оружия,
-- руки от первого лица, клон собственного персонажа). Их нельзя показывать
-- в ESP/чамсах и брать в цели.
local function isViewmodelLike(model)
	if not model then
		return false
	end
	local n = normalizeName(model.Name)
	for _, kw in ipairs({ "viewmodel", "firstperson", "fparms", "fphands", "armsmodel", "hands", "weaponmodel" }) do
		if string.find(n, kw, 1, true) then
			return true
		end
	end
	local parent = model.Parent
	while parent and parent ~= Workspace and parent ~= game do
		local pn = normalizeName(parent.Name)
		if string.find(pn, "viewmodel", 1, true) or string.find(pn, "firstperson", 1, true) then
			return true
		end
		parent = parent.Parent
	end
	return false
end

local function isLocalOwned(character)
	if not character then
		return false
	end
	local localChar = player.Character
	if localChar and localChar ~= character then
		local ok1, a = pcall(function()
			return character:IsDescendantOf(localChar)
		end)
		local ok2, b = pcall(function()
			return localChar:IsDescendantOf(character)
		end)
		if (ok1 and a) or (ok2 and b) then
			return true
		end
	end
	if localChar and character == localChar then
		return true
	end
	local cam = Workspace.CurrentCamera
	if cam then
		local ok, d = pcall(function()
			return character == cam or character:IsDescendantOf(cam)
		end)
		if ok and d then
			return true
		end
	end
	local okP, who = pcall(function()
		return Players:GetPlayerFromCharacter(character)
	end)
	if okP and who == player then
		return true
	end
	if isViewmodelLike(character) then
		return true
	end
	local n = normalizeName(character.Name)
	if n ~= "" and (n == normalizeName(player.Name) or n == normalizeName(player.DisplayName)) then
		return true
	end
	return false
end

local function isDeadLikeName(name, isPlayer)
	local n = normalizeName(name)
	if DEAD_EXACT[n] then
		return true
	end
	for _, part in ipairs(DEAD_STRONG) do
		if string.find(n, part, 1, true) then
			return true
		end
	end
	if not isPlayer then
		-- у NPC/ботов отсекаем «призраков» и обломки
		for _, part in ipairs({ "ghost", "specter", "spectre", "phantom", "wraith" }) do
			if string.find(n, part, 1, true) then
				return true
			end
		end
	end
	return false
end

local function isDeadContainerName(name)
	local n = normalizeName(name)
	if DEAD_CONTAINER_EXACT[n] then
		return true
	end
	for _, part in ipairs(DEAD_CONTAINER_STRONG) do
		if string.find(n, part, 1, true) then
			return true
		end
	end
	return false
end

local function isDeadContainer(character)
	local parent = character.Parent
	while parent and parent ~= Workspace and parent ~= game do
		if isDeadContainerName(parent.Name) then
			return true
		end
		parent = parent.Parent
	end
	return false
end

local function markDead(character)
	if character then
		deadTargets[character] = os.clock() + 5
		currentAimTarget = nil
	end
end

local function isCharacterDead(character, humanoid, otherPlayer)
	if not character or not character.Parent or not character:IsDescendantOf(Workspace) then
		return true
	end
	local expires = deadTargets[character]
	if expires then
		if os.clock() < expires then
			return true
		end
		deadTargets[character] = nil
	end
	-- Имя трупа/обломка. У настоящего игрока имя персонажа обычно совпадает
	-- с ником; если игра переименовала модель в DeadBody/Ragdoll — отсекаем.
	if isDeadLikeName(character.Name, otherPlayer ~= nil) then
		if otherPlayer == nil or normalizeName(character.Name) ~= normalizeName(otherPlayer.Name) then
			return true
		end
	end
	-- Для настоящих игроков (Player.Character) не отсекаем по папкам и
	-- атрибутам: некоторые игры кладут живых персонажей в странные контейнеры
	-- или выставляют свои атрибуты. Хватает имени, здоровья и состояния.
	if otherPlayer == nil then
		if isDeadContainer(character) then
			return true
		end
		-- Некоторые игры помечают трупы атрибутами
		for _, attr in ipairs({ "Dead", "IsDead" }) do
			local ok, v = pcall(function()
				return character:GetAttribute(attr)
			end)
			if ok and v == true then
				return true
			end
		end
		for _, attr in ipairs({ "Alive", "IsAlive" }) do
			local ok, v = pcall(function()
				return character:GetAttribute(attr)
			end)
			if ok and v == false then
				return true
			end
		end
	end
	if humanoid then
		if humanoid.Health <= 0 or humanoid.MaxHealth <= 0 then
			return true
		end
		local ok, state = pcall(function()
			return humanoid:GetState()
		end)
		if ok and state == Enum.HumanoidStateType.Dead then
			return true
		end
	end
	return false
end

local function getCharacterRoot(character, humanoid)
	local root = character:FindFirstChild("HumanoidRootPart")
		or (humanoid and humanoid.RootPart)
		or character.PrimaryPart
		or character:FindFirstChildWhichIsA("BasePart")
		or character:FindFirstChild("HumanoidRootPart", true)
		or character:FindFirstChildWhichIsA("BasePart", true)
	if root and root:IsA("BasePart") and root:IsDescendantOf(character) then
		return root
	end
	return nil
end

local function hasHeadOrTorso(model)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return true
	end
	for _, partName in ipairs({ "UpperTorso", "Torso", "LowerTorso" }) do
		local part = model:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			return true
		end
	end
	return false
end

local function isNpcModel(obj)
	if not obj or not obj:IsA("Model") or not obj.Parent then
		return false
	end
	if isLocalOwned(obj) or isViewmodelLike(obj) then
		return false
	end
	if obj == player.Character or Players:GetPlayerFromCharacter(obj) then
		return false
	end
	-- не часть другого персонажа/игрока
	local parent = obj.Parent
	while parent and parent ~= Workspace and parent ~= game do
		if parent:IsA("Model") and (parent:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(parent)) then
			return false
		end
		parent = parent.Parent
	end
	local humanoid = obj:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Parent ~= obj then
		return false
	end
	if isCharacterDead(obj, humanoid, nil) then
		return false
	end
	if not getCharacterRoot(obj, humanoid) then
		return false
	end
	-- настоящий персонаж имеет голову/торс и несколько частей; отдельные куски
	-- тела и обломки — нет
	if not hasHeadOrTorso(obj) then
		return false
	end
	local basePartCount = 0
	for _, desc in ipairs(obj:GetDescendants()) do
		if desc:IsA("BasePart") then
			basePartCount = basePartCount + 1
			if basePartCount >= 3 then
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	local function scan(parent, depth, list)
		if depth > 4 then
			return
		end
		for _, obj in ipairs(parent:GetChildren()) do
			if obj:IsA("Model") then
				if isNpcModel(obj) then
					table.insert(list, obj)
				elseif obj:FindFirstChildOfClass("Humanoid") == nil and not isDeadContainerName(obj.Name) then
					-- Персонажи могут лежать внутри моделей-групп/арен.
					scan(obj, depth + 1, list)
				end
			elseif obj:IsA("Folder") and not isDeadContainerName(obj.Name) then
				scan(obj, depth + 1, list)
			end
		end
	end

	while true do
		local list = {}
		for _, obj in ipairs(Workspace:GetChildren()) do
			if obj:IsA("Model") then
				if isNpcModel(obj) then
					table.insert(list, obj)
				elseif obj:FindFirstChildOfClass("Humanoid") == nil and not isDeadContainerName(obj.Name) then
					scan(obj, 1, list)
				end
			elseif obj:IsA("Folder") and not isDeadContainerName(obj.Name) then
				scan(obj, 1, list)
			end
		end
		npcList = list
		-- чистим старый чёрный список
		local now = os.clock()
		for character, expires in pairs(deadTargets) do
			if now >= expires or not character.Parent then
				deadTargets[character] = nil
			end
		end
		task.wait(0.75)
	end
end)

local function collectTargets(includePlayers, includeNpcs, ignoreTeam)
	local targets = {}
	local seen = {}

	local function addCharacter(character, otherPlayer)
		if not character or not character.Parent or seen[character] or character == player.Character then
			return
		end
		if isLocalOwned(character) then
			return
		end
		if otherPlayer and otherPlayer.Character ~= character then
			return
		end
		if Players:GetPlayerFromCharacter(character) == nil and otherPlayer == nil then
			-- для NPC дополнительная проверка на настоящий живой персонаж
			if not isNpcModel(character) then
				return
			end
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if isCharacterDead(character, humanoid, otherPlayer) then
			if humanoid or not otherPlayer then
				markDead(character)
			end
			return
		end
		if not otherPlayer and not humanoid then
			return
		end
		-- У некоторых игр персонажи без Humanoid или с нестандартными именами частей:
		-- берём HumanoidRootPart / PrimaryPart / первую BasePart.
		local root = getCharacterRoot(character, humanoid)
		if not root then
			return
		end
		if ignoreTeam and otherPlayer and otherPlayer.Team ~= nil and player.Team ~= nil and otherPlayer.Team == player.Team then
			return
		end
		seen[character] = true
		table.insert(targets, {
			character = character,
			humanoid = humanoid,
			root = root,
			name = otherPlayer and otherPlayer.DisplayName or character.Name,
			teamColor = otherPlayer and otherPlayer.TeamColor.Color or nil,
			isPlayer = otherPlayer ~= nil,
			player = otherPlayer,
		})
	end

	if includePlayers then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				addCharacter(other.Character, other)
			end
		end
	end

	if includeNpcs then
		for _, model in ipairs(npcList) do
			addCharacter(model, nil)
		end
	end

	return targets
end

local function isVisible(camPos, targetPart, targetCharacter)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local ignoreList = {}
	if targetCharacter then
		table.insert(ignoreList, targetCharacter)
	end
	if player.Character then
		table.insert(ignoreList, player.Character)
	end
	params.FilterDescendantsInstances = ignoreList

	-- Несколько лучей подряд: прозрачные/невидимые препятствия (стёкла,
	-- невидимые стены, триггеры, кусты) не считаем укрытием и пропускаем их.
	local origin = camPos
	local destination = targetPart.Position
	if (destination - origin).Magnitude < 0.01 then
		return true
	end
	for _ = 1, 12 do
		local result = Workspace:Raycast(origin, destination - origin, params)
		if not result then
			return true
		end
		if targetCharacter and result.Instance:IsDescendantOf(targetCharacter) then
			return true
		end
		local hit = result.Instance
		if hit and hit:IsA("BasePart") and (hit.Transparency >= 0.6 or hit.Name == "InvisibleWall" or hit.Name == "Barrier") then
			table.insert(ignoreList, hit)
			-- RaycastParams копирует таблицу внутрь себя, поэтому назначаем заново
			params.FilterDescendantsInstances = ignoreList
		else
			return false
		end
	end
	return false
end

--------------------------------------------------------------------------------
-- ESP
--------------------------------------------------------------------------------

local espGui = create("ScreenGui", {
	Name = "AimbotESP",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 9999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local espRoot = create("Frame", {
	Parent = espGui,
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Active = false,
})

local espPool = {}

local function newESPObject()
	local container = create("Frame", {
		Parent = espRoot,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Active = false,
	})

	local box = create("Frame", {
		Parent = container,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	})
	local boxStroke = create("UIStroke", {
		Parent = box,
		Color = COLORS.accent,
		Thickness = 1.4,
		Transparency = 0.1,
	})

	local healthBg = create("Frame", {
		Parent = container,
		BackgroundColor3 = Color3.fromRGB(12, 12, 16),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	})
	local healthFill = create("Frame", {
		Parent = healthBg,
		BackgroundColor3 = Color3.fromRGB(60, 230, 90),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromScale(0, 0),
		ZIndex = 3,
	})

	local nameLabel = create("TextLabel", {
		Parent = container,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(240, 18),
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = COLORS.text,
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 2,
	})

	local distLabel = create("TextLabel", {
		Parent = container,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(160, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = Color3.fromRGB(220, 220, 235),
		TextStrokeColor3 = Color3.fromRGB(0, 0, 0),
		TextStrokeTransparency = 0.4,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 2,
	})

	local tracer = create("Frame", {
		Parent = container,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = COLORS.accent,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
	})

	return {
		container = container,
		box = box,
		boxStroke = boxStroke,
		healthBg = healthBg,
		healthFill = healthFill,
		nameLabel = nameLabel,
		distLabel = distLabel,
		tracer = tracer,
	}
end

local function updateESP(cam)
	local used = 0

	if CONFIG.espEnabled then
		local viewport = cam.ViewportSize
		local camPos = cam.CFrame.Position
		local bottomCenter = Vector2.new(viewport.X / 2, viewport.Y)
		local centerPoint = Vector2.new(viewport.X / 2, viewport.Y / 2)
		local tracerStart = CONFIG.espTracerFrom == "center" and centerPoint or bottomCenter

		for _, target in ipairs(collectTargets(CONFIG.espPlayers, CONFIG.espNpcs, CONFIG.espIgnoreTeam)) do
			local character = target.character
			local humanoid = target.humanoid
			local root = target.root
			local dist = (root.Position - camPos).Magnitude

			local espColor = COLORS.accent
			if CONFIG.espColor == "team" then
				espColor = target.teamColor or COLORS.accent
			else
				espColor = CHAMS_COLORS[CONFIG.espColor] or COLORS.accent
			end

			local visible = (not CONFIG.espVisible) or isVisible(camPos, root, character)
			local rootSp = cam:WorldToViewportPoint(root.Position)
			-- не рисуем свой viewmodel/себя, цели вплотную к камере и позади неё
			if dist <= CONFIG.espDistance and dist >= 1.5 and visible and rootSp.Z > 0.05 and not isLocalOwned(character) then
				local cf, size = character:GetBoundingBox()
				-- страховка от гигантского bounding box (например, из-за
				-- детали оружия/аксессуара в модели)
				size = Vector3.new(
					math.clamp(size.X, 1, 30),
					math.clamp(size.Y, 1, 30),
					math.clamp(size.Z, 1, 30)
				)
				local half = size * 0.5
				local corners = {
					cf * Vector3.new(-half.X, -half.Y, -half.Z),
					cf * Vector3.new(half.X, -half.Y, -half.Z),
					cf * Vector3.new(-half.X, half.Y, -half.Z),
					cf * Vector3.new(half.X, half.Y, -half.Z),
					cf * Vector3.new(-half.X, -half.Y, half.Z),
					cf * Vector3.new(half.X, -half.Y, half.Z),
					cf * Vector3.new(-half.X, half.Y, half.Z),
					cf * Vector3.new(half.X, half.Y, half.Z),
				}

				local minX, minY = math.huge, math.huge
				local maxX, maxY = -math.huge, -math.huge
				local projected = 0

				-- Проецируем все 8 углов бокса (а не только по rootSp.Z):
				-- крупная модель может быть видна, даже если её центр
				-- проецируется за камеру/за экран.
				for i = 1, 8 do
					local sp = cam:WorldToViewportPoint(corners[i])
					if sp.Z > 0.15 then
						projected = projected + 1
						minX = math.min(minX, sp.X)
						maxX = math.max(maxX, sp.X)
						minY = math.min(minY, sp.Y)
						maxY = math.max(maxY, sp.Y)
					end
				end

				-- Не требуем, чтобы все углы были на экране: цель у края или
				-- частично за экраном тоже должна показываться. Но полностью
				-- заэкранные цели не рисуем.
				local onScreenPartially = projected > 0
					and maxX >= 0 and minX <= viewport.X
					and maxY >= 0 and minY <= viewport.Y

				if onScreenPartially then
					minX = math.clamp(minX, 0, viewport.X)
					maxX = math.clamp(maxX, 0, viewport.X)
					minY = math.clamp(minY, 0, viewport.Y)
					maxY = math.clamp(maxY, 0, viewport.Y)
				end

				local width = maxX - minX
				local height = maxY - minY

				-- не даём одному боксу перекрыть почти весь экран
				local notGiant = width <= viewport.X * 0.85 and height <= viewport.Y * 0.95

				if onScreenPartially and notGiant and width >= 2 and height >= 2 then
					used = used + 1
					if not espPool[used] then
						espPool[used] = newESPObject()
					end
					local obj = espPool[used]
					obj.container.Visible = true
					obj.boxStroke.Color = espColor
					obj.tracer.BackgroundColor3 = espColor

					local centerX = (minX + maxX) / 2

					-- Бокс
					obj.box.Visible = CONFIG.espBoxes
					if CONFIG.espBoxes then
						obj.box.Position = UDim2.fromOffset(minX, minY)
						obj.box.Size = UDim2.fromOffset(width, height)
					end

					-- Здоровье
					obj.healthBg.Visible = CONFIG.espHealth and humanoid ~= nil
					if obj.healthBg.Visible then
						local frac = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
						obj.healthBg.Position = UDim2.fromOffset(minX - 7, minY)
						obj.healthBg.Size = UDim2.fromOffset(4, height)
						obj.healthFill.Size = UDim2.new(1, 0, frac, 0)
						obj.healthFill.Position = UDim2.new(0, 0, 1 - frac, 0)
						obj.healthFill.BackgroundColor3 = Color3.fromRGB(
							math.floor(255 * (1 - frac)),
							math.floor(220 * frac),
							70
						)
					end

					-- Имя
					obj.nameLabel.Visible = CONFIG.espNames
					if CONFIG.espNames then
						obj.nameLabel.Text = target.name
						obj.nameLabel.Position = UDim2.fromOffset(centerX, minY - 3)
					end

					-- Дистанция
					obj.distLabel.Visible = CONFIG.espDistances
					if CONFIG.espDistances then
						obj.distLabel.Text = string.format("%d ст.", math.floor(dist + 0.5))
						obj.distLabel.Position = UDim2.fromOffset(centerX, maxY + 3)
					end

					-- Трассер
					obj.tracer.Visible = CONFIG.espTracers
					if CONFIG.espTracers then
						local targetPoint = Vector2.new(centerX, maxY)
						local delta = targetPoint - tracerStart
						local length = delta.Magnitude
						if length > 1 then
							obj.tracer.Position = UDim2.fromOffset(
								(tracerStart.X + targetPoint.X) / 2,
								(tracerStart.Y + targetPoint.Y) / 2
							)
							obj.tracer.Size = UDim2.fromOffset(length, 2)
							obj.tracer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
						else
							obj.tracer.Visible = false
						end
					end
				end
			end
		end
	end

	for i = used + 1, #espPool do
		espPool[i].container.Visible = false
	end
end

--------------------------------------------------------------------------------
-- ЧАМСЫ (Highlight + BoxHandleAdornment)
--------------------------------------------------------------------------------

local chamsHighlights = {}
local chamsBoxes = {} -- [character] = { [part] = BoxHandleAdornment }
local chamsFolder = nil

local function ensureChamsFolder()
	if chamsFolder and chamsFolder.Parent then
		return chamsFolder
	end
	chamsFolder = create("Folder", {
		Name = "AimbotChams_" .. tostring(math.random(100000, 999999)),
		Parent = Workspace,
	})
	return chamsFolder
end

chamsFolder = ensureChamsFolder()

local function destroyCharacterChams(character)
	local highlight = chamsHighlights[character]
	if highlight then
		pcall(function()
			highlight:Destroy()
		end)
		chamsHighlights[character] = nil
	end
	local boxes = chamsBoxes[character]
	if boxes then
		for _, box in pairs(boxes) do
			pcall(function()
				box:Destroy()
			end)
		end
		chamsBoxes[character] = nil
	end
end

local function clearBoxLayers(character)
	local boxes = chamsBoxes[character]
	if boxes then
		for _, box in pairs(boxes) do
			pcall(function()
				box:Destroy()
			end)
		end
		chamsBoxes[character] = nil
	end
end

local function updateChams(cam)
	local camPos = cam.CFrame.Position
	local active = {}

	local folder = ensureChamsFolder()

	for character in pairs(chamsHighlights) do
		local ok, alive = pcall(function()
			return character.Parent ~= nil and character:IsDescendantOf(Workspace)
		end)
		if not ok or not alive then
			destroyCharacterChams(character)
		end
	end
	for character in pairs(chamsBoxes) do
		local ok, alive = pcall(function()
			return character.Parent ~= nil and character:IsDescendantOf(Workspace)
		end)
		if not ok or not alive then
			destroyCharacterChams(character)
		end
	end

	if CONFIG.chamsEnabled then
		local function getColor(teamColor)
			if CONFIG.chamsColor == "team" then
				return teamColor or CHAMS_COLORS.purple
			end
			return CHAMS_COLORS[CONFIG.chamsColor] or CHAMS_COLORS.purple
		end

		local function showCharacter(character, color, allowLocal)
			if not character or not character.Parent then
				return
			end
			if not allowLocal and isLocalOwned(character) then
				return
			end
			local fill = math.clamp(CONFIG.chamsFill / 100, 0, 1)

			-- Highlight: заливка + контур, видно сквозь стены при AlwaysOnTop.
			-- Родитель — отдельная папка в Workspace, чтобы не трогать персонажа.
			local highlight = chamsHighlights[character]
			if not highlight or not highlight.Parent then
				local okCreate, created = pcall(function()
					local h = Instance.new("Highlight")
					h.Name = "AimChams"
					h.Adornee = character
					h.Parent = folder
					return h
				end)
				if okCreate and created then
					highlight = created
					chamsHighlights[character] = highlight
				end
			end

			if highlight then
				highlight.Enabled = true
				highlight.Adornee = character
				highlight.FillColor = color
				highlight.OutlineColor = color:Lerp(Color3.fromRGB(255, 255, 255), 0.45)
				highlight.FillTransparency = 1 - fill
				highlight.OutlineTransparency = CONFIG.chamsOutline and 0.05 or 1
				highlight.DepthMode = CONFIG.chamsWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
			end

			-- BoxHandleAdornment на каждой части: надёжный запасной слой,
			-- если Highlight не отображается из-за лимита/настроек игры.
			if CONFIG.chamsBoxes then
				local boxes = chamsBoxes[character]
				if not boxes then
					boxes = {}
					chamsBoxes[character] = boxes
				end
				local seenParts = {}
				local boxTransparency = math.clamp(0.72 - fill * 0.45, 0.1, 0.85)
				for _, desc in ipairs(character:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 1 and desc.Size.Magnitude > 0.15 then
						seenParts[desc] = true
						local box = boxes[desc]
						if not box or not box.Parent then
							box = nil
							local okBox, createdBox = pcall(function()
								local b = Instance.new("BoxHandleAdornment")
								b.Name = "AimChamBox"
								b.Adornee = desc
								b.AlwaysOnTop = CONFIG.chamsWalls
								b.Color3 = color
								b.Transparency = boxTransparency
								b.Size = desc.Size + Vector3.new(0.06, 0.06, 0.06)
								b.Parent = folder
								return b
							end)
							if okBox and createdBox then
								box = createdBox
								boxes[desc] = box
							end
						end
						if box and box.Parent then
							box.Adornee = desc
							box.AlwaysOnTop = CONFIG.chamsWalls
							box.Color3 = color
							box.Transparency = boxTransparency
							box.Size = desc.Size + Vector3.new(0.06, 0.06, 0.06)
						end
					end
				end
				for part, box in pairs(boxes) do
					if not seenParts[part] or not box.Parent then
						pcall(function()
							box:Destroy()
						end)
						boxes[part] = nil
					end
				end
			else
				clearBoxLayers(character)
			end

			active[character] = true
		end

		for _, target in ipairs(collectTargets(CONFIG.chamsPlayers, CONFIG.chamsNpcs, CONFIG.chamsIgnoreTeam)) do
			if (target.root.Position - camPos).Magnitude <= CONFIG.chamsDistance then
				showCharacter(target.character, getColor(target.teamColor), false)
			end
		end

		-- Чамы на себя (удобно проверять в одиночной игре)
		if CONFIG.chamsSelf then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if character and humanoid and humanoid.Health > 0 then
				showCharacter(character, getColor(player.TeamColor.Color), true)
			end
		end
	end

	for character, highlight in pairs(chamsHighlights) do
		if not active[character] then
			if highlight.Enabled then
				highlight.Enabled = false
			end
			clearBoxLayers(character)
		end
	end
	for character in pairs(chamsBoxes) do
		if not active[character] then
			destroyCharacterChams(character)
		end
	end
end

--------------------------------------------------------------------------------
-- ЛОГИКА АИМБОТА
--------------------------------------------------------------------------------

local AIM_SPEED_ALPHA = {
	verylow = 0.14,
	low = 0.28,
	medium = 0.45,
	high = 0.62,
	max = 0.9,
}

local function getAimAlpha()
	return AIM_SPEED_ALPHA[CONFIG.aimSpeed] or 0.62
end

local function isAimHeld()
	if typeof(CONFIG.aimKey) ~= "EnumItem" then
		return false
	end
	if CONFIG.aimKey.EnumType == Enum.UserInputType then
		return UserInputService:IsMouseButtonPressed(CONFIG.aimKey)
	end
	return UserInputService:IsKeyDown(CONFIG.aimKey)
end

local function getAimPoint(part)
	local pos = part.Position
	if CONFIG.aimPrediction > 0 then
		pos = pos + part.AssemblyLinearVelocity * (CONFIG.aimPrediction / 100) * 0.1
	end
	return pos
end

-- Сервисы виртуального ввода (в executor'е доступны даже без глобальных функций)
local VIM = nil
do
	local ok, svc = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if ok then
		VIM = svc
	end
end

local VirtualUserSvc = nil
do
	local ok, svc = pcall(function()
		return game:GetService("VirtualUser")
	end)
	if ok then
		VirtualUserSvc = svc
	end
end

local virtualInput = nil
do
	local ok, vi = pcall(function()
		if UserInputService.CreateVirtualInput then
			return UserInputService:CreateVirtualInput()
		end
		return nil
	end)
	if ok then
		virtualInput = vi
	end
end

-- mousemoverel из executor'а (Delta и др.), если доступен
local aimMouseFn = nil
do
	local function pick(fn)
		if type(fn) == "function" then
			return fn
		end
		return nil
	end
	local sources = {
		function() return mousemoverel end,
		function() return syn and syn.mousemoverel end,
		function() return getgenv and getgenv().mousemoverel end,
		function() return getglobal and getglobal().mousemoverel end,
	}
	for _, getter in ipairs(sources) do
		local ok, fn = pcall(getter)
		if ok then
			aimMouseFn = pick(fn)
			if aimMouseFn then
				break
			end
		end
	end
end

-- Все доступные способы относительного движения мыши
local mouseDeltaBackends = {}
do
	if aimMouseFn then
		table.insert(mouseDeltaBackends, { name = "mousemoverel", fn = aimMouseFn })
	end

	local vimDelta = nil
	if VIM then
		pcall(function()
			local fn = VIM.SendMouseMoveDeltaEvent
			if type(fn) == "function" then
				vimDelta = fn
			end
		end)
	end
	if vimDelta then
		table.insert(mouseDeltaBackends, {
			name = "VIM",
			fn = function(dx, dy)
				local ok = pcall(vimDelta, VIM, dx, dy, game)
				if not ok then
					local ok2 = pcall(vimDelta, VIM, dx, dy, playerGui)
					if not ok2 then
						error("VIM delta failed")
					end
				end
			end,
		})
	end

	if virtualInput then
		local viDelta = nil
		pcall(function()
			viDelta = virtualInput.SendMouseDelta
		end)
		if type(viDelta) == "function" then
			table.insert(mouseDeltaBackends, {
				name = "VirtualInput",
				fn = function(dx, dy)
					viDelta(virtualInput, Vector2.new(dx, dy))
				end,
			})
		end
	end
end

local function hasMouseDelta()
	return #mouseDeltaBackends > 0
end

local function mouseBackendNames()
	local names = {}
	for _, backend in ipairs(mouseDeltaBackends) do
		table.insert(names, backend.name)
	end
	return #names > 0 and table.concat(names, "/") or "нет"
end

local function sendMouseDelta(dx, dy)
	for _, backend in ipairs(mouseDeltaBackends) do
		local ok = pcall(backend.fn, dx, dy)
		if ok then
			return backend.name
		end
	end
	return nil
end

-- Функции выстрела из executor'а (Delta, ExLoader и др.)
local fireMouseClickFn = nil
local fireMousePressFn = nil
local fireMouseReleaseFn = nil
do
	local function probe(getter)
		local ok, fn = pcall(getter)
		if ok and type(fn) == "function" then
			return fn
		end
		return nil
	end

	local sources = {
		function() return mouse1click end,
		function() return syn and syn.mouse1click end,
		function() return getgenv and getgenv().mouse1click end,
		function() return getglobal and getglobal().mouse1click end,
	}
	for _, getter in ipairs(sources) do
		fireMouseClickFn = probe(getter)
		if fireMouseClickFn then
			break
		end
	end

	local pressSources = {
		function() return mouse1press end,
		function() return syn and syn.mouse1press end,
		function() return getgenv and getgenv().mouse1press end,
	}
	local releaseSources = {
		function() return mouse1release end,
		function() return syn and syn.mouse1release end,
		function() return getgenv and getgenv().mouse1release end,
	}
	for _, getter in ipairs(pressSources) do
		fireMousePressFn = probe(getter)
		if fireMousePressFn then
			break
		end
	end
	for _, getter in ipairs(releaseSources) do
		fireMouseReleaseFn = probe(getter)
		if fireMouseReleaseFn then
			break
		end
	end
end

local vimClickFn = nil
if VIM then
	pcall(function()
		local fn = VIM.SendMouseButtonEvent
		if type(fn) == "function" then
			vimClickFn = fn
		end
	end)
end

local virtualUserClickFn = nil
if VirtualUserSvc then
	pcall(function()
		local fn = VirtualUserSvc.ClickButton1
		if type(fn) == "function" then
			virtualUserClickFn = fn
		end
	end)
end

local virtualInputClickFn = nil
local virtualInputTouchFn = nil
if virtualInput then
	pcall(function()
		local fn = virtualInput.SendMouseButton
		if type(fn) == "function" then
			virtualInputClickFn = fn
		end
	end)
	pcall(function()
		local fn = virtualInput.SendTouch
		if type(fn) == "function" then
			virtualInputTouchFn = fn
		end
	end)
end

local vimTouchFn = nil
if VIM then
	pcall(function()
		local fn = VIM.SendTouchEvent
		if type(fn) == "function" then
			vimTouchFn = fn
		end
	end)
end

local AIM_METHOD_NAMES = {
	auto = "Авто",
	camera = "Камера",
	mouse = "Мышь",
	body = "Тело",
	scriptable = "Scriptable",
}

local TRIGGER_MODE_NAMES = {
	auto = "Авто",
	mouse = "Мышь",
	vim = "VIM",
	touch = "Touch",
	virtualuser = "VirtualUser",
	activate = "Активация",
}

local function validateTarget(t, part)
	local character = t.character
	if not character or not character.Parent or not character:IsDescendantOf(Workspace) then
		return false
	end
	if t.player and t.player.Character ~= character then
		return false
	end
	if not part or not part:IsA("BasePart") or not part:IsDescendantOf(character) then
		return false
	end
	if isCharacterDead(character, t.humanoid, t.player) then
		markDead(character)
		return false
	end
	return true
end

local function findBestTarget(cam, includeNpcs, ignoreTeam, fov, maxDistance, visibleCheck, priority, diag)
	local viewport = cam.ViewportSize
	local center = Vector2.new(viewport.X / 2, viewport.Y / 2)
	local camPos = cam.CFrame.Position

	local bestTarget = nil
	local bestScore = math.huge

	if diag then
		diag.total = 0
		diag.inDistance = 0
		diag.inFov = 0
		diag.passed = 0
	end

	local targets = collectTargets(true, includeNpcs, ignoreTeam)
	if diag then
		diag.total = #targets
	end

	for _, t in ipairs(targets) do
		local character = t.character
		local part = character:FindFirstChild(CONFIG.targetPart)
		if not (part and part:IsA("BasePart") and part:IsDescendantOf(character)) then
			part = t.root
		end

		if validateTarget(t, part) then
			local distance3D = (part.Position - camPos).Magnitude

			if distance3D <= maxDistance then
				if diag then
					diag.inDistance = diag.inDistance + 1
				end
				local aimPoint = getAimPoint(part)
				local screenPoint = cam:WorldToViewportPoint(aimPoint)

				-- Z > 0 — цель перед камерой; onScreen не требуем,
				-- чтобы FOV-радиус работал и у краёв экрана.
				if screenPoint.Z > 0 then
					local dist2D = (Vector2.new(screenPoint.X, screenPoint.Y) - center).Magnitude

					if dist2D <= fov then
						if diag then
							diag.inFov = diag.inFov + 1
						end
						if not visibleCheck or isVisible(camPos, part, character) then
							if diag then
								diag.passed = diag.passed + 1
							end
							local score
							if priority == "distance" then
								score = distance3D
							elseif priority == "health" then
								score = (t.humanoid and t.humanoid.Health) or 100
							else
								score = dist2D
							end

							if score < bestScore then
								bestTarget = {
									part = part,
									character = character,
									humanoid = t.humanoid,
									name = t.name,
									score = score,
									isPlayer = t.isPlayer,
									player = t.player,
								}
								bestScore = score
							end
						end
					end
				end
			end
		end
	end

	return bestTarget
end

--------------------------------------------------------------------------------
-- ГЛАВНЫЙ ЦИКЛ
--------------------------------------------------------------------------------

-- BindToRenderStep в самом конце кадра (Last = 2000):
-- наведение применяется ПОСЛЕ стандартной камеры Roblox и камеры игры.
local AIM_BIND_NAME = "AimbotCamera_" .. tostring(math.random(100000, 999999))

-- Состояние камеры/методов
local lastAimLook = nil
local aimAppliedLastFrame = false
local cameraBlockScore = 0
local pendingAimCF = nil
local pendingAimTime = 0
local aimCurrentCF = nil
local lastAimFrameTime = nil

-- Принудительный Scriptable-режим камеры (для игр, которые перезаписывают
-- CFrame камеры каждый кадр). Позиция камеры следует за персонажем через
-- сохранённое смещение, а взгляд направляется на цель.
local scriptableActive = false
local savedCameraType = nil
local scriptableOffset = nil
local lastAimTargetTime = 0

local function getLocalRoot()
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return getCharacterRoot(character, humanoid)
end

local function activateScriptableCamera(cam)
	if not cam then
		return false
	end
	if scriptableActive then
		return true
	end
	local okType, oldType = pcall(function()
		return cam.CameraType
	end)
	savedCameraType = (okType and oldType ~= Enum.CameraType.Scriptable) and oldType or Enum.CameraType.Custom
	scriptableOffset = nil
	local root = getLocalRoot()
	if root then
		-- храним смещение камеры от корпуса в мировых координатах, чтобы
		-- камера не крутилась вокруг персонажа при повороте его модели
		local okOff, off = pcall(function()
			return cam.CFrame.Position - root.Position
		end)
		if okOff and off then
			scriptableOffset = off
		end
	end
	local okSet = pcall(function()
		cam.CameraType = Enum.CameraType.Scriptable
	end)
	if not okSet then
		savedCameraType = nil
		scriptableOffset = nil
		return false
	end
	scriptableActive = true
	aimCurrentCF = cam.CFrame
	lastAimFrameTime = os.clock()
	return true
end

local function releaseScriptableCamera(cam)
	if not scriptableActive then
		return
	end
	scriptableActive = false
	scriptableOffset = nil
	pendingAimCF = nil
	aimCurrentCF = nil
	lastAimFrameTime = nil
	if cam and savedCameraType ~= nil then
		pcall(function()
			if cam.CameraType == Enum.CameraType.Scriptable then
				cam.CameraType = savedCameraType
			end
		end)
	end
	savedCameraType = nil
end

local function reapplyPendingCamera()
	local cam = Workspace.CurrentCamera
	if not cam or not pendingAimCF then
		return
	end
	if not CONFIG.aimbot or cameraTestActive then
		return
	end
	if scriptableActive then
		pcall(function()
			if cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CameraType = Enum.CameraType.Scriptable
			end
		end)
	end
	if os.clock() - pendingAimTime <= 0.1 then
		cam.CFrame = pendingAimCF
	end
end

-- Дополнительно применяем поворот камеры в RenderStepped и Heartbeat:
-- некоторые игры перезаписывают камеру после BindToRenderStep. Повтор того же
-- CFrame безопасен и не даёт камере «отскочить» от цели.
RunService.RenderStepped:Connect(reapplyPendingCamera)
RunService.Heartbeat:Connect(reapplyPendingCamera)

local lastWarnAt = {}
local function safeCall(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		local now = os.clock()
		if (lastWarnAt[label] or 0) + 4 < now then
			lastWarnAt[label] = now
			warn("[Aimbot] " .. label .. ": " .. tostring(err))
		end
	end
	return ok
end

local function isCameraBlocked()
	return cameraTestBlocked or cameraBlockScore >= 6
end

local lastTriggerFire = 0
local triggerDiag = { state = "выкл", method = "-", targetName = nil }
local TrigSafe = {}

do
	-- firesignal / getconnections из executor'а: активация кнопки огня без
	-- инъекций ввода, поэтому TouchGui и джойстик не затрагиваются.
	local firesignalFn = nil
	local getconnectionsFn = nil
	local function pick(getter)
		local ok, fn = pcall(getter)
		if ok and type(fn) == "function" then
			return fn
		end
		return nil
	end
	for _, getter in ipairs({
		function() return firesignal end,
		function() return getgenv and getgenv().firesignal end,
		function() return getglobal and getglobal().firesignal end,
	}) do
		firesignalFn = pick(getter)
		if firesignalFn then break end
	end
	for _, getter in ipairs({
		function() return getconnections end,
		function() return getgenv and getgenv().getconnections end,
		function() return getglobal and getglobal().getconnections end,
	}) do
		getconnectionsFn = pick(getter)
		if getconnectionsFn then break end
	end

	local function getSignalConnections(signal)
		if not getconnectionsFn or not signal then
			return nil
		end
		local ok, conns = pcall(getconnectionsFn, signal)
		if ok and type(conns) == "table" then
			return conns
		end
		return nil
	end

	local function invokeSignalConnections(conns)
		if not conns then
			return false
		end
		local fired = false
		for _, conn in ipairs(conns) do
			local okFn, fn = pcall(function()
				return conn.Function
			end)
			if not okFn or type(fn) ~= "function" then
				okFn, fn = pcall(function()
					return conn.func
				end)
			end
			if okFn and type(fn) == "function" then
				pcall(fn)
				fired = true
			end
		end
		return fired
	end

	local function fireGuiButton(btn)
		if not btn or not btn.Parent then
			return false
		end
		local connsA = getSignalConnections(btn.Activated)
		local connsC = getSignalConnections(btn.MouseButton1Click)
		local hasA = connsA == nil or #connsA > 0
		local hasC = connsC == nil or #connsC > 0
		if not hasA and not hasC then
			return false
		end
		if firesignalFn then
			if hasA then
				local ok = pcall(firesignalFn, btn.Activated)
				if ok then
					return true
				end
			end
			if hasC then
				local ok = pcall(firesignalFn, btn.MouseButton1Click)
				if ok then
					return true
				end
			end
		end
		if invokeSignalConnections(connsA) then
			return true
		end
		if invokeSignalConnections(connsC) then
			return true
		end
		return false
	end

	local function toolHasActivatedHandler(tool)
		local conns = getSignalConnections(tool.Activated)
		if conns == nil then
			return true
		end
		return #conns > 0
	end

	local function fireCurrentTool()
		local character = player.Character
		local fired = false
		if not character then
			return false
		end
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Tool") and toolHasActivatedHandler(child) then
				local ok = pcall(function()
					child:Activate()
				end)
				if ok then
					fired = true
				end
			end
		end
		return fired
	end

	-- Отслеживаем активные касания экрана: пока палец на джойстике, никаких
	-- синтетических кликов мыши/VIM (на всякий случай, для ручных режимов).
	local activeTouches = {}
	local function releaseTrackedTouch(input)
		activeTouches[input] = nil
	end
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			activeTouches[input] = true
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					releaseTrackedTouch(input)
				end
			end)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			releaseTrackedTouch(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and (input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel) then
			releaseTrackedTouch(input)
		end
	end)

	TrigSafe.isTouchActive = function()
		return next(activeTouches) ~= nil
	end
	TrigSafe.fireCurrentTool = fireCurrentTool
	TrigSafe.fireGuiButton = fireGuiButton
end

local function getClickPosition()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if menu and menu.Visible then
		-- при открытом меню кликаем в угол, чтобы не нажать кнопки меню
		return Vector2.new(math.max(4, vp.X - 8), math.max(4, vp.Y - 8))
	end
	return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function clickExecutor()
	if fireMouseClickFn then
		local ok = pcall(fireMouseClickFn)
		if ok then
			return true
		end
	end
	if fireMousePressFn then
		local ok = pcall(fireMousePressFn)
		if ok then
			if fireMouseReleaseFn then
				task.delay(0.03, function()
					pcall(fireMouseReleaseFn)
				end)
			end
			return true
		end
	end
	return false
end

local function clickVim(pos)
	if not vimClickFn then
		return false
	end
	local gui = game
	local downOk = pcall(vimClickFn, VIM, pos.X, pos.Y, 0, true, gui, 0)
	if not downOk then
		gui = playerGui
		downOk = pcall(vimClickFn, VIM, pos.X, pos.Y, 0, true, gui, 0)
	end
	if downOk then
		pcall(vimClickFn, VIM, pos.X, pos.Y, 0, false, gui, 0)
		return true
	end
	return false
end

local function clickVirtualUser(pos)
	if not virtualUserClickFn then
		return false
	end
	return pcall(virtualUserClickFn, VirtualUserSvc, pos)
end

local function clickVirtualInput(pos)
	if not virtualInput then
		return false
	end
	local sent = false
	if virtualInputClickFn then
		local ok1 = pcall(virtualInputClickFn, virtualInput, pos, Enum.UserInputType.MouseButton1, true, 0)
		local ok2 = pcall(virtualInputClickFn, virtualInput, pos, Enum.UserInputType.MouseButton1, false, 0)
		sent = sent or ok1 or ok2
	end
	return sent
end

local TOUCH_INJECT_ID = 97

local function clickVirtualInputTouch(pos)
	if not virtualInput or not virtualInputTouchFn then
		return false
	end
	local ok1 = pcall(virtualInputTouchFn, virtualInput, TOUCH_INJECT_ID, Enum.UserInputState.Begin, pos)
	if ok1 then
		task.delay(0.03, function()
			pcall(virtualInputTouchFn, virtualInput, TOUCH_INJECT_ID, Enum.UserInputState.End, pos)
		end)
		return true
	end
	return false
end

local touchButtonCache = nil
local touchButtonCheck = 0

local function findTouchFireButton()
	local now = os.clock()
	if touchButtonCache and touchButtonCache.Parent and now - touchButtonCheck < 1 then
		return touchButtonCache
	end
	touchButtonCheck = now
	touchButtonCache = nil
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local roots = {}
	if touchGui then
		table.insert(roots, touchGui)
	end
	-- некоторые игры рисуют свои мобильные кнопки огня прямо в PlayerGui
	for _, child in ipairs(playerGui:GetChildren()) do
		if child ~= touchGui and child:IsA("ScreenGui") and not string.find(child.Name, "Aimbot", 1, true) then
			table.insert(roots, child)
		end
	end
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("GuiButton") and d.Visible then
				local okSize, absSize = pcall(function()
					return d.AbsoluteSize
				end)
				if (not okSize) or (absSize.X > 4 and absSize.Y > 4) then
					local n = string.lower(d.Name)
					if string.find(n, "fire", 1, true)
						or string.find(n, "shoot", 1, true)
						or string.find(n, "attack", 1, true)
						or string.find(n, "weapon", 1, true)
						or string.find(n, "gun", 1, true)
						or string.find(n, "trigger", 1, true) then
						touchButtonCache = d
						return d
					end
				end
			end
		end
	end
	return nil
end

local function clickTouch()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local touchPos = Vector2.new(vp.X * 0.82, vp.Y * 0.72)
	local btn = findTouchFireButton()
	if btn then
		touchPos = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
	end
	if vimTouchFn then
		local ok1 = pcall(vimTouchFn, VIM, TOUCH_INJECT_ID, Enum.UserInputState.Begin, touchPos.X, touchPos.Y)
		if ok1 then
			-- отпускаем отдельным касанием с уникальным id, чтобы не
			-- конфликтовать с пальцем на джойстике
			task.delay(0.03, function()
				pcall(vimTouchFn, VIM, TOUCH_INJECT_ID, Enum.UserInputState.End, touchPos.X, touchPos.Y)
			end)
			return true
		end
	end
	if clickVirtualInputTouch(touchPos) then
		return true
	end
	return false
end

do
	local function safeActivateFallback()
		if TrigSafe.fireCurrentTool() then
			return "активация"
		end
		return nil
	end

	local function isMobileDevice()
		return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	end

	-- Мобильный выстрел без PC-мыши: Tool:Activate -> кнопка огня через
	-- firesignal/getconnections -> безопасный Touch с уникальным id.
	local function mobileFireFallback()
		if TrigSafe.fireCurrentTool() then
			return "активация"
		end
		local btn = findTouchFireButton()
		if btn and TrigSafe.fireGuiButton(btn) then
			return "кнопка"
		end
		if clickTouch() then
			return "Touch"
		end
		return nil
	end

	TrigSafe.safeActivateFallback = safeActivateFallback
	TrigSafe.isMobileDevice = isMobileDevice
	TrigSafe.mobileFireFallback = mobileFireFallback
end

local function fireByMode(mode, pos)
	if mode == "activate" then
		return TrigSafe.fireCurrentTool() and "активация" or nil
	end
	if mode == "touch" then
		return clickTouch() and "Touch" or nil
	end
	-- Любые синтетические клики (мышь/VIM/VirtualUser) опасны, пока палец
	-- пользователя на экране: на Android они перехватывают сенсор и блокируют
	-- джойстик. В этот момент разрешаем только Tool:Activate.
	if TrigSafe.isTouchActive() then
		return TrigSafe.safeActivateFallback()
	end
	if mode == "vim" then
		return clickVim(pos) and "VIM" or nil
	end
	if mode == "virtualuser" then
		return clickVirtualUser(pos) and "VirtualUser" or nil
	end
	if mode == "mouse" then
		if clickExecutor() then
			return "мышь"
		end
		if clickVim(pos) then
			return "VIM"
		end
		return nil
	end
	-- auto: на телефоне PC-ввод (mouse1click / VIM MouseButtonEvent) ломает
	-- TouchGui и блокирует джойстик, поэтому там он не используется вообще.
	if TrigSafe.isMobileDevice() then
		return TrigSafe.mobileFireFallback()
	end
	-- auto на ПК: строго один способ за выстрел — родной клик executor'а,
	-- затем VIM, и только потом Tool:Activate.
	if clickExecutor() then
		return "мышь"
	end
	if clickVim(pos) then
		return "VIM"
	end
	return TrigSafe.safeActivateFallback()
end

-- Триггер стреляет только когда противник реально под прицелом:
-- проверяем близость к центру экрана любой видимой части тела.
local function findTriggerTarget(cam, includeNpcs, ignoreTeam, radius, maxDistance, visibleCheck)
	local viewport = cam.ViewportSize
	local center = Vector2.new(viewport.X / 2, viewport.Y / 2)
	local camPos = cam.CFrame.Position
	local best = nil
	local bestScreenDist = math.huge

	for _, t in ipairs(collectTargets(true, includeNpcs, ignoreTeam)) do
		local character = t.character
		if (t.root.Position - camPos).Magnitude <= maxDistance then
			local minDist = math.huge
			local bestPart = nil
			local rootSp = cam:WorldToViewportPoint(t.root.Position)
			if rootSp.Z > 0 then
				for _, desc in ipairs(character:GetDescendants()) do
					if desc:IsA("BasePart") and desc.Transparency < 0.95 and desc.Size.Magnitude > 0.1 then
						local sp = cam:WorldToViewportPoint(desc.Position)
						if sp.Z > 0 then
							local d2 = (Vector2.new(sp.X, sp.Y) - center).Magnitude
							if d2 < minDist then
								minDist = d2
								bestPart = desc
							end
						end
					end
				end
			end
			if bestPart and minDist <= radius then
				if (not visibleCheck) or isVisible(camPos, bestPart, character) then
					if minDist < bestScreenDist then
						bestScreenDist = minDist
						best = {
							part = bestPart,
							character = character,
							humanoid = t.humanoid,
							name = t.name,
							score = minDist,
							isPlayer = t.isPlayer,
							player = t.player,
						}
					end
				end
			end
		end
	end

	return best
end

local function updateTriggerBot(cam)
	if not CONFIG.triggerEnabled then
		triggerDiag.state = "выкл"
		triggerDiag.method = "-"
		triggerDiag.targetName = nil
		return
	end
	if cameraTestActive then
		triggerDiag.state = "тест камеры"
		return
	end

	local now = os.clock()
	local cooldown = math.clamp(CONFIG.triggerCooldown / 1000, 0.03, 1)
	if now - lastTriggerFire < cooldown then
		triggerDiag.state = "перезарядка"
		return
	end

	local localCharacter = player.Character
	local localHumanoid = localCharacter and localCharacter:FindFirstChildOfClass("Humanoid")
	if localHumanoid then
		local dead = localHumanoid.Health <= 0
		if not dead then
			local ok, state = pcall(function()
				return localHumanoid:GetState()
			end)
			dead = ok and state == Enum.HumanoidStateType.Dead
		end
		if dead then
			triggerDiag.state = "игрок мёртв"
			triggerDiag.targetName = nil
			return
		end
	end

	local target = findTriggerTarget(
		cam,
		CONFIG.triggerNpcs,
		CONFIG.triggerTeamCheck,
		CONFIG.triggerFov,
		CONFIG.triggerDistance,
		CONFIG.triggerVisible
	)
	if not target then
		triggerDiag.state = "нет цели"
		triggerDiag.targetName = nil
		triggerDiag.method = "-"
		return
	end

	triggerDiag.targetName = target.name

	local pos = getClickPosition()
	local used = fireByMode(CONFIG.triggerMode, pos)

	if used then
		lastTriggerFire = now
		triggerDiag.state = "ВЫСТРЕЛ"
		triggerDiag.method = used
	else
		triggerDiag.state = "нет способа стрельбы"
		triggerDiag.method = "-"
	end
end

local function updateDiagLabel()
	if not aimDiagLabel then
		return
	end
	local testText = cameraTestActive and "идёт..." or cameraTestResult
	local mouseText = mouseBackendNames()
	local methodText = AIM_METHOD_NAMES[CONFIG.aimMethod] or tostring(CONFIG.aimMethod)
	local fireFlags = {}
	if vimClickFn then table.insert(fireFlags, "VIM") end
	if fireMouseClickFn or fireMousePressFn then table.insert(fireFlags, "мышь") end
	if vimTouchFn or virtualInputTouchFn then table.insert(fireFlags, "Touch") end
	if virtualUserClickFn then table.insert(fireFlags, "VU") end
	if virtualInputClickFn then table.insert(fireFlags, "VI") end
	local fireText = #fireFlags > 0 and table.concat(fireFlags, "/") or "нет"

	local triggerText
	if not CONFIG.triggerEnabled then
		triggerText = "выкл"
	else
		triggerText = triggerDiag.state
		if triggerDiag.method ~= "-" then
			triggerText = triggerText .. " (" .. triggerDiag.method .. ")"
		end
		if triggerDiag.targetName then
			triggerText = triggerText .. " → " .. triggerDiag.targetName
		end
	end

	if not CONFIG.aimbot then
		aimDiagLabel.Text = string.format(
			"Аимбот выключен.\nМетод: %s  •  ввод мыши: %s\nТест камеры: %s  •  выстрел: %s\nТриггер: %s",
			methodText, mouseText, testText, fireText, triggerText
		)
	else
		local blockedText = isCameraBlocked() and "да" or "нет"
		aimDiagLabel.Text = string.format(
			"Целей: %d  •  в дистанции: %d  •  в FOV: %d  •  прошло проверок: %d\nМетод: %s (%s)  •  камера сбрасывается игрой: %s\nТест камеры: %s  •  ввод мыши: %s\nВыстрел: %s  •  Триггер: %s",
			aimDiag.total, aimDiag.inDistance, aimDiag.inFov, aimDiag.passed,
			methodText, aimDiag.method, blockedText, testText, mouseText, fireText, triggerText
		)
	end
end

RunService:BindToRenderStep(AIM_BIND_NAME, Enum.RenderPriority.Last.Value, function()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	-- 0) Запуск проверки камеры по кнопке
	if cameraTestRequested then
		cameraTestRequested = false
		releaseScriptableCamera(cam)
		cameraTestActive = true
		cameraTestStart = os.clock()
		cameraTestBase = cam.CFrame
		cameraTestLastLook = nil
		cameraTestGood = 0
		cameraTestBad = 0
		cameraTestResult = "идёт..."
		aimAppliedLastFrame = false
		lastAimLook = nil
		cameraBlockScore = 0
		currentAimTarget = nil
		pendingAimCF = nil
	end

	-- 1) Проверяем, не перезаписала ли игра камеру после нашего прошлого кадра
	if cameraTestActive and cameraTestLastLook then
		if cam.CFrame.LookVector:Dot(cameraTestLastLook) >= math.cos(math.rad(6)) then
			cameraTestGood = cameraTestGood + 1
		else
			cameraTestBad = cameraTestBad + 1
		end
	end

	if aimAppliedLastFrame and lastAimLook and CONFIG.aimbot then
		if cam.CFrame.LookVector:Dot(lastAimLook) < math.cos(math.rad(18)) then
			-- камера, которую мы поставили в прошлом кадре, была сброшена
			cameraBlockScore = math.min(cameraBlockScore + 1, 20)
		else
			cameraBlockScore = math.max(cameraBlockScore - 1, 0)
		end
	else
		-- Пока идёт наведение через мышь/тело, счётчик не уменьшаем,
		-- иначе «Авто» каждые пару кадров снова пробовал бы камеру.
		local idle = (not CONFIG.aimbot)
			or aimDiag.method == "нет цели"
			or aimDiag.method == "выключен"
			or aimDiag.method == "ожидание кнопки"
		if idle then
			cameraBlockScore = math.max(cameraBlockScore - 2, 0)
		end
	end
	aimAppliedLastFrame = false
	lastAimLook = nil

	currentAimTarget = nil

	-- FOV круг
	local showCircle = CONFIG.aimbot and CONFIG.aimFovCircle
	fovCircle.Visible = showCircle
	if showCircle then
		local viewport = cam.ViewportSize
		fovCircle.Size = UDim2.fromOffset(CONFIG.aimFov * 2, CONFIG.aimFov * 2)
		fovCircle.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
	end

	-- ESP
	updateESP(cam)

	-- Чамы
	updateChams(cam)

	-- 2) Тест камеры: плавно поворачиваем камеру влево-вправо и возвращаем назад
	if cameraTestActive then
		local elapsed = os.clock() - cameraTestStart
		local testDuration = 1.8
		if elapsed >= testDuration then
			cameraTestActive = false
			cameraTestLastLook = nil
			if cameraTestBad <= 2 and cameraTestGood >= 3 then
				cameraTestBlocked = false
				cameraTestResult = "камера ОК"
			else
				cameraTestBlocked = true
				cameraTestResult = "БЛОКИРУЕТСЯ игрой"
			end
			-- возвращаем только поворот, позицию камеры не трогаем
			if cameraTestBase then
				cam.CFrame = CFrame.new(cam.CFrame.Position) * cameraTestBase.Rotation
			end
			print(string.format(
				"[Aimbot] Проверка камеры: %s (кадров ОК: %d, сбросов: %d)",
				cameraTestResult, cameraTestGood, cameraTestBad
			))
			cameraTestBase = nil
		else
			local yaw = math.rad(32) * math.sin((elapsed / testDuration) * math.pi * 2)
			local cf = cameraTestBase * CFrame.Angles(0, yaw, 0)
			cam.CFrame = cf
			cameraTestLastLook = cf.LookVector
			updateDiagLabel()
			return
		end
	end

	-- 3) Аим
	if not CONFIG.aimbot then
		aimDiag.method = "выключен"
		currentAimTarget = nil
		pendingAimCF = nil
		releaseScriptableCamera(cam)
	elseif not CONFIG.aimAlways and not isAimHeld() then
		aimDiag.method = "ожидание кнопки"
		currentAimTarget = nil
		pendingAimCF = nil
		releaseScriptableCamera(cam)
	else
		local target = findBestTarget(
			cam,
			CONFIG.aimNpcs,
			CONFIG.aimTeamCheck,
			CONFIG.aimFov,
			CONFIG.aimDistance,
			CONFIG.aimVisibleCheck,
			CONFIG.priority,
			aimDiag
		)
		if not target then
			aimDiag.method = "нет цели"
			currentAimTarget = nil
			pendingAimCF = nil
			if scriptableActive and os.clock() - lastAimTargetTime > 0.3 then
				releaseScriptableCamera(cam)
			end
		else
			lastAimTargetTime = os.clock()
			currentAimTarget = target.name
			local aimPoint = getAimPoint(target.part)
			local viewport = cam.ViewportSize
			local center = Vector2.new(viewport.X / 2, viewport.Y / 2)

			local blocked = isCameraBlocked()
			local method = CONFIG.aimMethod
			local doCamera, doMouse, doBody = false, false, false
			local usedText = nil

			if method == "mouse" then
				if hasMouseDelta() then
					doMouse = true
					usedText = "мышь"
				else
					-- нет эмуляции мыши — используем камеру, чтобы аим не пропадал
					doCamera = true
					usedText = "камера (мышь недоступна)"
				end
			elseif method == "body" then
				doBody = true
				usedText = "тело"
			elseif method == "camera" then
				releaseScriptableCamera(cam)
				doCamera = true
				usedText = "камера"
			elseif method == "auto" or method == "scriptable" then
				-- Scriptable-камера: игра больше не может перезаписать наш
				-- CFrame (Rivals и подобные). Камера следует за корпусом
				-- через сохранённое смещение, взгляд направлен на цель.
				if activateScriptableCamera(cam) then
					doCamera = true
					usedText = "scriptable"
				else
					doCamera = true
					usedText = "камера"
				end
			end

			if CONFIG.aimRotate then
				doBody = true
			end

			aimDiag.method = usedText or method

			-- Для мыши считаем смещение ДО поворота камеры (важно, если игра
			-- сбрасывает нашу камеру: тогда мышь двигает настоящую камеру игры).
			local mouseScreenPoint = nil
			if doMouse then
				mouseScreenPoint = cam:WorldToViewportPoint(aimPoint)
			end

			if doCamera then
				local camPos = cam.CFrame.Position
				local baseRotation = cam.CFrame.Rotation
				if scriptableActive then
					local root = getLocalRoot()
					if root and scriptableOffset then
						local okBase, basePos = pcall(function()
							return root.Position + scriptableOffset
						end)
						if okBase and basePos then
							camPos = basePos
						end
					end
					-- Собственное состояние поворота камеры: не читаем cam.CFrame,
					-- которую игра может перезаписать между кадрами. Иначе на
					-- низкой/средней скорости наведение дёргалось/срывалось.
					if aimCurrentCF then
						baseRotation = aimCurrentCF.Rotation
					end
				end
				if (aimPoint - camPos).Magnitude > 0.05 then
					local desired = CFrame.lookAt(camPos, aimPoint)
					local nowT = os.clock()
					local dt = math.clamp(nowT - (lastAimFrameTime or nowT), 1 / 240, 1 / 15)
					lastAimFrameTime = nowT
					local alpha = math.clamp(getAimAlpha(), 0.02, 1)
					local frameAlpha = 1 - (1 - alpha) ^ (dt * 60)
					local baseCF
					if scriptableActive then
						baseCF = CFrame.new(camPos) * baseRotation
					else
						baseCF = cam.CFrame
					end
					local newCF = baseCF:Lerp(desired, frameAlpha)
					aimCurrentCF = newCF
					cam.CFrame = newCF
					lastAimLook = newCF.LookVector
					aimAppliedLastFrame = true
					pendingAimCF = newCF
					pendingAimTime = nowT
				end
			end

			if doMouse and mouseScreenPoint and mouseScreenPoint.Z > 0 then
				local dx = mouseScreenPoint.X - center.X
				local dy = mouseScreenPoint.Y - center.Y
				local gain = math.clamp(getAimAlpha(), 0.05, 1) * 0.55
				-- ограничиваем шаг, чтобы камеру не дёргало на телефоне
				dx = math.clamp(dx * gain, -250, 250)
				dy = math.clamp(dy * gain, -250, 250)
				sendMouseDelta(dx, dy)
			end

			if doBody then
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					local flatTarget = Vector3.new(aimPoint.X, root.Position.Y, aimPoint.Z)
					if (flatTarget - root.Position).Magnitude > 0.1 then
						pcall(function()
							root.CFrame = CFrame.lookAt(root.Position, flatTarget)
						end)
					end
				end
			end
		end
	end

	-- 3.5) Триггер бот (работает и отдельно от аимбота)
	updateTriggerBot(cam)

	-- 4) Диагностика в меню (не чаще 4 раз в секунду)
	local now = os.clock()
	if now - aimDiagLastUpdate >= 0.25 then
		aimDiagLastUpdate = now
		updateDiagLabel()
	end
end)

--------------------------------------------------------------------------------
-- ПЕРЕКЛЮЧЕНИЕ МЕНЮ
--------------------------------------------------------------------------------

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == CONFIG.menuKey then
		setMenuVisible(not menu.Visible)
	end
end)

--------------------------------------------------------------------------------
-- ЗАВЕРШЕНИЕ ЗАГРУЗКИ
--------------------------------------------------------------------------------

task.spawn(function()
	local duration = 2.4
	local elapsed = 0

	while elapsed < duration do
		local dt = task.wait(1 / 60)
		elapsed += dt
		local p = math.clamp(elapsed / duration, 0, 1)
		local eased = 1 - (1 - p) ^ 2
		progressFill.Size = UDim2.new(eased, 0, 1, 0)
		percentLabel.Text = string.format("%d%%", math.floor(eased * 100))
	end

	progressFill.Size = UDim2.new(1, 0, 1, 0)
	percentLabel.Text = "100%"
	loadStatus.Text = "Готово"
	task.wait(0.25)

	menuGui.Enabled = true
	setMenuVisible(true)

	local fade = TweenService:Create(
		loader,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ GroupTransparency = 1 }
	)
	fade:Play()
	fade.Completed:Wait()
	loadingGui:Destroy()
end)
