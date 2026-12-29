--[[
    AIMBOT + ESP + CHAMS + MENU + LOADING SCREEN + MOBILE BINDS (LocalScript)

    Куда вставить:
        Roblox Studio -> StarterPlayer -> StarterPlayerScripts -> LocalScript

    Управление:
        Аимбот работает всегда, пока включён (режим "Аим всегда" включён по умолчанию).
        RightShift — скрыть/показать меню (на телефоне — фиолетовая кнопка "МЕНЮ").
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

local MENU_W = 640
local MENU_H = 420
local SIDEBAR_W = 150
local HEADER_H = 46
local FOOTER_H = 22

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
	return math.clamp(math.min((vp.X * 0.86) / MENU_W, (vp.Y * 0.74) / MENU_H, 1.45), 0.85, 1.45)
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
	aimMethod = "auto", -- "auto" | "camera" | "mouse" | "body"
	aimFovCircle = true,
	aimFov = 450, -- радиус в пикселях экрана; 450 покрывает большую часть телефона
	aimSmoothness = 12, -- 2..20 (больше = быстрее)
	aimDistance = 1500,
	aimPrediction = 0, -- 0..100

	-- ТРИГГЕР БОТ
	triggerEnabled = false,
	triggerNpcs = true, -- стрелять и по ботам/NPC
	triggerTeamCheck = false,
	triggerVisible = false, -- стрелять только когда цель не за стеной
	triggerMode = "auto", -- "auto" | "mouse" | "activate"
	triggerFov = 60, -- радиус вокруг прицела в пикселях
	triggerDistance = 700,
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
	espIgnoreTeam = true,
	espDistance = 600,

	-- ЧАМСЫ
	chamsEnabled = false,
	chamsPlayers = true,
	chamsNpcs = true,
	chamsColor = "purple", -- "purple" | "red" | "green" | "cyan" | "yellow" | "white" | "team"
	chamsFill = 55, -- 0..100 (100 = плотная заливка)
	chamsOutline = true,
	chamsWalls = true, -- видно сквозь стены
	chamsIgnoreTeam = true,
	chamsSelf = false,
	chamsDistance = 800,

	-- КЛАВИШИ
	aimKey = Enum.UserInputType.MouseButton2, -- удерживать, если "Аим всегда" выключен
	menuKey = Enum.KeyCode.RightShift,
}

local COLORS = {
	bg = Color3.fromRGB(15, 15, 20),
	panel = Color3.fromRGB(25, 25, 34),
	panel2 = Color3.fromRGB(36, 36, 50),
	navActive = Color3.fromRGB(40, 31, 68),
	accent = Color3.fromRGB(124, 92, 255),
	text = Color3.fromRGB(240, 240, 250),
	muted = Color3.fromRGB(138, 138, 160),
	track = Color3.fromRGB(44, 44, 58),
	switchOff = Color3.fromRGB(52, 52, 68),
	bindOn = Color3.fromRGB(46, 200, 120),
	bindOff = Color3.fromRGB(24, 24, 32),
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

--------------------------------------------------------------------------------
-- LOADING SCREEN
--------------------------------------------------------------------------------

local loadingGui = create("ScreenGui", {
	Name = "AimbotLoading",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
})

local loader = create("CanvasGroup", {
	Parent = loadingGui,
	BackgroundColor3 = Color3.fromRGB(10, 10, 14),
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	GroupTransparency = 0,
})

create("TextLabel", {
	Parent = loader,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(320, 52),
	Font = Enum.Font.GothamBlack,
	Text = "AIMBOT",
	TextSize = 40,
	TextColor3 = COLORS.accent,
})

create("TextLabel", {
	Parent = loader,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.475),
	Size = UDim2.fromOffset(320, 24),
	Font = Enum.Font.Gotham,
	Text = "Загрузка интерфейса...",
	TextSize = 14,
	TextColor3 = COLORS.muted,
})

local progressTrack = create("Frame", {
	Parent = loader,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.54),
	Size = UDim2.fromOffset(300, 8),
	BackgroundColor3 = COLORS.panel2,
	BorderSizePixel = 0,
})
create("UICorner", { Parent = progressTrack, CornerRadius = UDim.new(1, 0) })

local progressFill = create("Frame", {
	Parent = progressTrack,
	Size = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = COLORS.accent,
	BorderSizePixel = 0,
})
create("UICorner", { Parent = progressFill, CornerRadius = UDim.new(1, 0) })

local percentLabel = create("TextLabel", {
	Parent = loader,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.6),
	Size = UDim2.fromOffset(300, 24),
	Font = Enum.Font.GothamMedium,
	Text = "0%",
	TextSize = 16,
	TextColor3 = COLORS.text,
})

--------------------------------------------------------------------------------
-- ПЛАВАЮЩИЕ КНОПКИ БИНДОВ
--------------------------------------------------------------------------------

local floatGui = create("ScreenGui", {
	Name = "AimbotBinds",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 60,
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

	-- Круглая кнопка бинда (отличается от квадратной фиолетовой кнопки "МЕНЮ")
	local btn = create("TextButton", {
		Parent = floatGui,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(startX, startY),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = COLORS.bindOff,
		BorderSizePixel = 0,
		Text = "",
		ClipsDescendants = true,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(1, 0) })
	create("UIScale", { Parent = btn, Scale = scale })

	local stroke = create("UIStroke", {
		Parent = btn,
		Color = Color3.fromRGB(82, 82, 108),
		Thickness = 2.5,
		Transparency = 0.35,
	})

	local label = create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBold,
		Text = feature.short,
		TextSize = 11,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	feature.floatBtn = btn
	feature.floatStroke = stroke
	feature.floatLabel = label

	local function applyFloat()
		local active = feature.get()
		btn.BackgroundColor3 = active and COLORS.bindOn or COLORS.bindOff
		btn.BackgroundTransparency = active and 0 or 0.08
		stroke.Color = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(82, 82, 108)
		label.TextColor3 = active and Color3.fromRGB(255, 255, 255) or COLORS.muted
	end
	feature.updateFloat = applyFloat
	applyFloat()

	makeDraggableTap(btn, function()
		feature.set(not feature.get())
	end)
end

--------------------------------------------------------------------------------
-- GUI МЕНЮ
--------------------------------------------------------------------------------

local menuGui = create("ScreenGui", {
	Name = "AimbotMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 50,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
	Enabled = false,
})

local startVP = getViewportSize()
local menuStartX = math.max(8, math.floor((startVP.X - MENU_W * mobileScale) / 2))
local menuStartY = math.max(8, math.floor((startVP.Y - MENU_H * mobileScale) / 2))

local menu = create("Frame", {
	Parent = menuGui,
	Position = UDim2.fromOffset(menuStartX, menuStartY),
	Size = UDim2.fromOffset(MENU_W, MENU_H),
	BackgroundColor3 = COLORS.bg,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Visible = false,
})
create("UICorner", { Parent = menu, CornerRadius = UDim.new(0, 12) })
create("UIStroke", {
	Parent = menu,
	Color = COLORS.panel2,
	Thickness = 1.2,
	Transparency = 0.2,
})
create("UIScale", { Parent = menu, Scale = mobileScale })

-- Кнопка открытия/скрытия меню на телефоне:
-- квадратная с округлыми краями и фиолетовая (в отличие от круглых зелёных биндов)
if isTouchDevice() then
	local menuBtn = create("TextButton", {
		Parent = floatGui,
		AutoButtonColor = false,
		Position = UDim2.new(1, -math.floor(60 * mobileScale + 14), 0, 16),
		Size = UDim2.fromOffset(60, 60),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Text = "",
		ClipsDescendants = true,
	})
	create("UICorner", { Parent = menuBtn, CornerRadius = UDim.new(0, 14) })
	create("UIScale", { Parent = menuBtn, Scale = mobileScale })
	create("UIStroke", {
		Parent = menuBtn,
		Color = Color3.fromRGB(255, 255, 255),
		Thickness = 2,
		Transparency = 0.45,
	})
	create("TextLabel", {
		Parent = menuBtn,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = Enum.Font.GothamBlack,
		Text = "МЕНЮ",
		TextSize = 8,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	makeDraggableTap(menuBtn, function()
		if menuGui.Enabled then
			menu.Visible = not menu.Visible
		end
	end)
end

-- Заголовок (как в референсе: название слева, статус справа)
local titleBar = create("Frame", {
	Parent = menu,
	Size = UDim2.new(1, 0, 0, HEADER_H),
	BackgroundTransparency = 1,
})

create("TextLabel", {
	Parent = titleBar,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(18, 5),
	Size = UDim2.new(1, -240, 0, 20),
	Font = Enum.Font.GothamBold,
	Text = "AIMBOT MENU",
	TextSize = 16,
	TextColor3 = COLORS.text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
})

create("TextLabel", {
	Parent = titleBar,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(18, 24),
	Size = UDim2.new(1, -240, 0, 14),
	Font = Enum.Font.Gotham,
	Text = "v6.0 • Roblox • AIM / TRIGGER / ESP / CHAMS",
	TextSize = 9,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
})

local statusLabel = create("TextLabel", {
	Parent = titleBar,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -48, 0.5, 0),
	Size = UDim2.fromOffset(170, 20),
	Font = Enum.Font.GothamBold,
	Text = "● Игрок найден",
	TextSize = 10,
	TextColor3 = COLORS.accent,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
})

local hideBtn = create("TextButton", {
	Parent = titleBar,
	AutoButtonColor = false,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(26, 26),
	BackgroundColor3 = COLORS.panel,
	BorderSizePixel = 0,
	Text = "—",
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = COLORS.text,
})
create("UICorner", { Parent = hideBtn, CornerRadius = UDim.new(0, 7) })
hideBtn.Activated:Connect(function()
	menu.Visible = false
end)

create("Frame", {
	Parent = menu,
	Position = UDim2.fromOffset(0, HEADER_H - 1),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = COLORS.panel2,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
})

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
			if input.UserInputState == Enum.UserInputState.End then
				menuDragging = false
			end
		end)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if menuDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - menuDragStart
		menu.Position = UDim2.new(menuStartPos.X.Scale, menuStartPos.X.Offset + delta.X, menuStartPos.Y.Scale, menuStartPos.Y.Offset + delta.Y)
	end
end)

--------------------------------------------------------------------------------
-- ЭЛЕМЕНТЫ МЕНЮ
--------------------------------------------------------------------------------

local PAGE_PAD = 14
local ROW_H = 34
local ROW_GAP = 4
local SLIDER_H = 38
local SECTION_H = 24
local HINT_H = 42

local function newPage()
	local page = create("ScrollingFrame", {
		Parent = menu,
		Position = UDim2.fromOffset(SIDEBAR_W, HEADER_H),
		Size = UDim2.fromOffset(MENU_W - SIDEBAR_W, MENU_H - HEADER_H - FOOTER_H),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = COLORS.accent,
		ScrollingEnabled = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		Visible = false,
	})
	return { frame = page, y = 8 }
end

local function takeY(page, height)
	local y = page.y
	page.y += height + ROW_GAP
	return y
end

local function finishPage(page)
	page.frame.CanvasSize = UDim2.new(0, 0, 0, page.y + 12)
end

local function addSection(page, title)
	local y = takeY(page, SECTION_H)
	create("TextLabel", {
		Parent = page.frame,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, 16),
		Font = Enum.Font.GothamBold,
		Text = title,
		TextSize = 10,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	})
	create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y + 19),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, 1),
		BackgroundColor3 = COLORS.panel2,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	})
end

local function addHint(page, text, height)
	local h = height or HINT_H
	local y = takeY(page, h)
	local box = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, h),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = box, CornerRadius = UDim.new(0, 8) })
	create("TextLabel", {
		Parent = box,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 1, -8),
		Font = Enum.Font.Gotham,
		Text = text,
		TextSize = 10,
		TextColor3 = COLORS.muted,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
end

-- Кнопка действия (например, «Проверка камеры»)
local function addButton(page, labelText, buttonText, onClick)
	local y = takeY(page, ROW_H)
	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, ROW_H),
		BackgroundTransparency = 1,
	})

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -150, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local btn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(140, 24),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Text = buttonText,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Color3.fromRGB(255, 255, 255),
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 7) })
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
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = box, CornerRadius = UDim.new(0, 8) })
	create("UIStroke", {
		Parent = box,
		Color = COLORS.panel2,
		Thickness = 1,
		Transparency = 0.3,
	})
	local label = create("TextLabel", {
		Parent = box,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(9, 5),
		Size = UDim2.new(1, -18, 1, -10),
		Font = Enum.Font.Gotham,
		Text = "",
		TextSize = 10,
		TextColor3 = COLORS.text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	return label
end

-- Тумблер: строка + пилюля-переключатель + "БИНД"
local function addToggle(page, labelText, key, short, bindable)
	local y = takeY(page, ROW_H)

	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, ROW_H),
		BackgroundTransparency = 1,
	})

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -104, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local stateBtn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		Position = UDim2.new(1, -38, 0.5, -10),
		Size = UDim2.fromOffset(38, 20),
		BackgroundColor3 = COLORS.switchOff,
		BorderSizePixel = 0,
		Text = "",
	})
	create("UICorner", { Parent = stateBtn, CornerRadius = UDim.new(1, 0) })

	local knob = create("Frame", {
		Parent = stateBtn,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(150, 150, 170),
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })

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
		stateBtn.BackgroundColor3 = active and COLORS.accent or COLORS.switchOff
		knob.Position = active and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		knob.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(150, 150, 170)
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
			Position = UDim2.new(1, -46, 0.5, 0),
			Size = UDim2.fromOffset(46, 22),
			BackgroundColor3 = COLORS.panel,
			BorderSizePixel = 0,
			Text = "БИНД",
			Font = Enum.Font.GothamBold,
			TextSize = 9,
			TextColor3 = COLORS.muted,
		})
		create("UICorner", { Parent = bindBtn, CornerRadius = UDim.new(0, 6) })

		local function applyBind()
			if feature.bind then
				bindBtn.BackgroundColor3 = COLORS.bindOn
				bindBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
				if not feature.floatBtn then
					createFloatingButton(feature)
				end
				feature.floatBtn.Visible = true
				if feature.updateFloat then
					feature.updateFloat()
				end
			else
				bindBtn.BackgroundColor3 = COLORS.panel
				bindBtn.TextColor3 = COLORS.muted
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
		BackgroundTransparency = 1,
	})

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -168, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local btn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(160, 24),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		Text = "",
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COLORS.text,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 7) })

	local index = 1
	for i, option in ipairs(options) do
		if option.value == CONFIG[key] then
			index = i
			break
		end
	end

	local function apply()
		local option = options[index]
		btn.Text = option.text .. "  ›"
		CONFIG[key] = option.value
	end
	apply()

	btn.Activated:Connect(function()
		index = index % #options + 1
		apply()
	end)
end

-- Слайдер как в референсе: подпись, трек с заливкой, значение, "СБРОС"
local function addSlider(page, labelText, min, max, key)
	local defaultValue = CONFIG[key]
	local y = takeY(page, SLIDER_H)

	local row = create("Frame", {
		Parent = page.frame,
		Position = UDim2.fromOffset(PAGE_PAD, y),
		Size = UDim2.new(1, -PAGE_PAD * 2, 0, SLIDER_H),
		BackgroundTransparency = 1,
	})

	create("TextLabel", {
		Parent = row,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(130, SLIDER_H),
		Font = Enum.Font.GothamMedium,
		Text = labelText,
		TextSize = 13,
		TextColor3 = COLORS.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local resetBtn = create("TextButton", {
		Parent = row,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(46, 24),
		BackgroundColor3 = COLORS.panel,
		BorderSizePixel = 0,
		Text = "СБРОС",
		Font = Enum.Font.GothamBold,
		TextSize = 9,
		TextColor3 = COLORS.muted,
	})
	create("UICorner", { Parent = resetBtn, CornerRadius = UDim.new(0, 6) })

	local trackArea = create("Frame", {
		Parent = row,
		Position = UDim2.fromOffset(136, 0),
		Size = UDim2.new(1, -190, 0, SLIDER_H),
		BackgroundTransparency = 1,
	})

	local bar = create("Frame", {
		Parent = trackArea,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundColor3 = COLORS.track,
		BorderSizePixel = 0,
	})
	create("UICorner", { Parent = bar, CornerRadius = UDim.new(1, 0) })

	local fill = create("Frame", {
		Parent = bar,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	create("UICorner", { Parent = fill, CornerRadius = UDim.new(1, 0) })

	local knob = create("Frame", {
		Parent = bar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(5, 24),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		ZIndex = 3,
	})
	create("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })

	local valueLabel = create("TextLabel", {
		Parent = bar,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(78, 16),
		BackgroundColor3 = Color3.fromRGB(12, 12, 18),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = COLORS.text,
		ZIndex = 4,
	})
	create("UICorner", { Parent = valueLabel, CornerRadius = UDim.new(0, 5) })

	local function setValue(v)
		v = math.clamp(v, min, max)
		CONFIG[key] = v
		local alpha = (v - min) / (max - min)
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, 0, 0.5, 0)
		valueLabel.Text = string.format("%d / %d", math.floor(v + 0.5), max)
	end

	local sliderDragging = false
	local function updateFromInput(input)
		local alpha = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		setValue(min + (max - min) * alpha)
	end
	local function startDrag(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDragging = true
			updateFromInput(input)
		end
	end

	trackArea.InputBegan:Connect(startDrag)
	bar.InputBegan:Connect(startDrag)
	fill.InputBegan:Connect(startDrag)
	knob.InputBegan:Connect(startDrag)
	valueLabel.InputBegan:Connect(startDrag)

	UserInputService.InputChanged:Connect(function(input)
		if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromInput(input)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliderDragging = false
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
addSection(aimPage, "ОСНОВНОЕ")
addToggle(aimPage, "Аимбот", "aimbot", "AIM", true)
addToggle(aimPage, "Аим всегда", "aimAlways", "AUTO", true)
addToggle(aimPage, "Аим по ботам/NPC", "aimNpcs", "NPC", true)
addToggle(aimPage, "Крутить тело", "aimRotate", "BODY", true)
addSelector(aimPage, "Цель аима", "targetPart", {
	{ value = "Head", text = "Голова" },
	{ value = "HumanoidRootPart", text = "Корпус" },
})
addSelector(aimPage, "Приоритет", "priority", {
	{ value = "fov", text = "Прицел" },
	{ value = "distance", text = "Дистанция" },
	{ value = "health", text = "Меньше HP" },
})

addSection(aimPage, "ПРОВЕРКИ")
addToggle(aimPage, "Проверять команду", "aimTeamCheck", "TEAM", true)
addToggle(aimPage, "Проверять видимость", "aimVisibleCheck", "VIS", true)

addSection(aimPage, "ПАРАМЕТРЫ")
addToggle(aimPage, "FOV круг", "aimFovCircle", "FOV", true)
addSlider(aimPage, "FOV (радиус)", 40, 2000, "aimFov")
addSlider(aimPage, "Скорость аима", 2, 20, "aimSmoothness")
addSlider(aimPage, "Дистанция", 50, 3000, "aimDistance")
addSlider(aimPage, "Упреждение", 0, 100, "aimPrediction")

addSection(aimPage, "ТРИГГЕР БОТ")
addToggle(aimPage, "Триггер бот", "triggerEnabled", "TRIG", true)
addToggle(aimPage, "Триггер по ботам/NPC", "triggerNpcs", "TNPC", true)
addToggle(aimPage, "Триггер без союзников", "triggerTeamCheck", "TTEAM", true)
addToggle(aimPage, "Триггер только видимых", "triggerVisible", "TVIS", true)
addSelector(aimPage, "Способ выстрела", "triggerMode", {
	{ value = "auto", text = "Авто (мышь / активация)" },
	{ value = "mouse", text = "Мышь (executor)" },
	{ value = "activate", text = "Активация инструмента" },
})
addSlider(aimPage, "FOV триггера", 10, 600, "triggerFov")
addSlider(aimPage, "Дистанция триггера", 50, 2000, "triggerDistance")
addSlider(aimPage, "Задержка (мс)", 40, 500, "triggerCooldown")

addSection(aimPage, "МЕТОД И ДИАГНОСТИКА")
addSelector(aimPage, "Метод аима", "aimMethod", {
	{ value = "auto", text = "Авто" },
	{ value = "camera", text = "Камера" },
	{ value = "mouse", text = "Мышь" },
	{ value = "body", text = "Тело" },
})
addButton(aimPage, "Проверка камеры", "ЗАПУСТИТЬ", function()
	cameraTestRequested = true
end)
aimDiagLabel = addInfoBox(aimPage, 104)
finishPage(aimPage)

-- ESP
addHint(espPage, "ESP показывает выбранные категории: игроков и/или ботов/NPC. Мёртвые тела, тряпки и «призраки» автоматически игнорируются. Выбери элементы и цвет.", 46)
addSection(espPage, "ОСНОВНОЕ")
addToggle(espPage, "ESP", "espEnabled", "ESP", true)
addToggle(espPage, "Показывать игроков", "espPlayers", "PLR", true)
addToggle(espPage, "Показывать ботов/NPC", "espNpcs", "BOT", true)
addToggle(espPage, "ESP без союзников", "espIgnoreTeam", "ALLY", true)
addToggle(espPage, "Только видимых", "espVisible", "VIS", true)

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
	{ value = "team", text = "Команда" },
})
addSelector(espPage, "Трассеры от", "espTracerFrom", {
	{ value = "bottom", text = "Низа экрана" },
	{ value = "center", text = "Центра" },
})

addSection(espPage, "ПАРАМЕТРЫ")
addSlider(espPage, "Дистанция ESP", 50, 2000, "espDistance")
finishPage(espPage)

-- ЧАМСЫ
addHint(chamsPage, "Чамы подсвечивают персонажей. Если ты один в игре — включи «Чамы на себя» или добавь NPC/друга. Мёртвые тела не подсвечиваются.")
addSection(chamsPage, "ОСНОВНОЕ")
addToggle(chamsPage, "Чамы", "chamsEnabled", "CHAMS", true)
addSelector(chamsPage, "Цвет чамсов", "chamsColor", {
	{ value = "purple", text = "Фиолетовый" },
	{ value = "red", text = "Красный" },
	{ value = "green", text = "Зелёный" },
	{ value = "cyan", text = "Голубой" },
	{ value = "yellow", text = "Жёлтый" },
	{ value = "white", text = "Белый" },
	{ value = "team", text = "Команда" },
})
addSlider(chamsPage, "Заливка", 0, 100, "chamsFill")

addSection(chamsPage, "ОФОРМЛЕНИЕ")
addToggle(chamsPage, "Контур", "chamsOutline", "OUT", true)
addToggle(chamsPage, "Сквозь стены", "chamsWalls", "WALL", true)

addSection(chamsPage, "ФИЛЬТРЫ")
addToggle(chamsPage, "Чамы на себя", "chamsSelf", "SELF", true)
addToggle(chamsPage, "Чамы на игроков", "chamsPlayers", "CPLR", true)
addToggle(chamsPage, "Чамы на ботов/NPC", "chamsNpcs", "CNPC", true)
addToggle(chamsPage, "Чамы без союзников", "chamsIgnoreTeam", "CTEAM", true)
addSlider(chamsPage, "Дистанция чамсов", 50, 1500, "chamsDistance")
finishPage(chamsPage)

-- ПОМОЩЬ
local helpPage = newPage()
addSection(helpPage, "КАК ПОЛЬЗОВАТЬСЯ")
addHint(helpPage, "АИМБОТ: включи «Аимбот» во вкладке АИМ. Режим «Аим всегда» уже включён — наведение работает без удержания кнопок. «Аим по ботам/NPC» позволяет наводиться на NPC, если других игроков нет. FOV-круг показывает радиус поиска цели.", 58)
addHint(helpPage, "ТРИГГЕР БОТ: включи «Триггер бот» — скрипт сам нажимает выстрел, когда цель в радиусе «FOV триггера» и на дистанции. «Способ выстрела»: Авто — мышь executor'а или активация инструмента; Мышь — только mouse1click; Активация — Tool:Activate (работает и в Studio). Задержка ограничивает частоту выстрелов.", 70)
addHint(helpPage, "ЕСЛИ АИМ НЕ РАБОТАЕТ: 1) посмотри «Диагностику» внизу вкладки АИМ — там видно, сколько целей, сбрасывает ли игра камеру и срабатывает ли триггер. 2) Нажми «Проверка камеры»: если камера не двигается — игра блокирует управление камерой, выбери метод «Мышь» (если доступен). 3) Увеличь FOV и дистанцию. 4) В пустом плейсе без игроков и NPC цели нет.", 70)
addHint(helpPage, "МЕТОДЫ АИМА: «Авто» — камера (приоритет Last), а если игра её сбрасывает, подключается мышь (mousemoverel). «Камера» — только CFrame камеры. «Мышь» — движение мыши (работает в executor'ах с mousemoverel). «Тело» — поворот персонажа к цели. Мёртвые тела, трупы, тряпки и отдельные куски тел игнорируются.", 70)
addHint(helpPage, "ESP: показывает выбранные категории — игроков и/или ботов/NPC. Можно включить боксы, имена, здоровье, дистанцию, трассеры (от низа или центра), фильтр союзников, «только видимых», цвет и дистанцию.", 58)
addHint(helpPage, "ЧАМСЫ: включи «Чамы» во вкладке ЧАМСЫ. Чтобы проверить в одиночной игре — включи «Чамы на себя». «Сквозь стены» — подсветка видна через препятствия.", 46)
addHint(helpPage, "БИНДЫ: нажми «БИНД» в строке функции — появится круглая кнопка на экране. Перетаскивай её, короткий тап включает/выключает функцию. Квадратная фиолетовая кнопка «МЕНЮ» только открывает и скрывает меню.", 60)
addHint(helpPage, "ТЕЛЕФОН: меню масштабируется автоматически, списки прокручиваются свайпом. Кнопка «МЕНЮ» остаётся на экране, даже когда меню скрыто.", 46)
finishPage(helpPage)

--------------------------------------------------------------------------------
-- БОКОВОЕ МЕНЮ (КАТЕГОРИИ) + ФУТЕР
--------------------------------------------------------------------------------

local tabs = {
	{ id = "aim", text = "АИМ", page = aimPage.frame, button = nil, bar = nil, label = nil },
	{ id = "esp", text = "ESP", page = espPage.frame, button = nil, bar = nil, label = nil },
	{ id = "chams", text = "ЧАМСЫ", page = chamsPage.frame, button = nil, bar = nil, label = nil },
	{ id = "help", text = "ПОМОЩЬ", page = helpPage.frame, button = nil, bar = nil, label = nil },
}

local sideHeight = MENU_H - HEADER_H - FOOTER_H
local sidebar = create("Frame", {
	Parent = menu,
	Position = UDim2.fromOffset(0, HEADER_H),
	Size = UDim2.fromOffset(SIDEBAR_W, sideHeight),
	BackgroundTransparency = 1,
})

create("Frame", {
	Parent = sidebar,
	Position = UDim2.fromOffset(SIDEBAR_W - 1, 0),
	Size = UDim2.fromOffset(1, sideHeight),
	BackgroundColor3 = COLORS.panel2,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
})

local function selectTab(id)
	for _, tab in ipairs(tabs) do
		local active = tab.id == id
		tab.page.Visible = active
		tab.button.BackgroundColor3 = active and COLORS.navActive or COLORS.panel
		tab.button.BackgroundTransparency = active and 0 or 1
		tab.bar.Visible = active
		tab.label.TextColor3 = active and COLORS.text or COLORS.muted
		if active then
			tab.page.CanvasPosition = Vector2.new(0, 0)
		end
	end
end

for i, tab in ipairs(tabs) do
	local btn = create("TextButton", {
		Parent = sidebar,
		AutoButtonColor = false,
		Position = UDim2.fromOffset(10, 12 + (i - 1) * 40),
		Size = UDim2.fromOffset(SIDEBAR_W - 22, 34),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 8) })

	local bar = create("Frame", {
		Parent = btn,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.fromOffset(3, 18),
		BackgroundColor3 = COLORS.accent,
		BorderSizePixel = 0,
		Visible = false,
	})
	create("UICorner", { Parent = bar, CornerRadius = UDim.new(1, 0) })

	local label = create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -16, 1, 0),
		Font = Enum.Font.GothamBold,
		Text = tab.text,
		TextSize = 12,
		TextColor3 = COLORS.muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	tab.button = btn
	tab.bar = bar
	tab.label = label

	btn.Activated:Connect(function()
		selectTab(tab.id)
	end)
end

create("TextLabel", {
	Parent = sidebar,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(10, sideHeight - 46),
	Size = UDim2.fromOffset(SIDEBAR_W - 22, 36),
	Font = Enum.Font.Gotham,
	Text = "«БИНД» — круглая кнопка\nна экране для функции",
	TextSize = 9,
	TextColor3 = COLORS.muted,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
})

selectTab("aim")

-- Футер (подсказка, как в нижней строке референса)
local footer = create("Frame", {
	Parent = menu,
	Position = UDim2.new(0, 0, 1, -FOOTER_H),
	Size = UDim2.fromOffset(MENU_W, FOOTER_H),
	BackgroundTransparency = 1,
})
create("Frame", {
	Parent = footer,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = COLORS.panel2,
	BackgroundTransparency = 0.45,
	BorderSizePixel = 0,
})
create("TextLabel", {
	Parent = footer,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.new(1, -220, 1, 0),
	Font = Enum.Font.Gotham,
	Text = "БИНД — плавающая кнопка • тап — вкл/выкл • перетаскивай",
	TextSize = 9,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
})
create("TextLabel", {
	Parent = footer,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(190, 16),
	Font = Enum.Font.Gotham,
	Text = isTouchDevice() and "Кнопка «МЕНЮ» — свернуть" or "RightShift — меню",
	TextSize = 9,
	TextColor3 = COLORS.muted,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Center,
})

-- Статус в шапке: цель аима, если аимбот включён, иначе наличие игроков/NPC
task.spawn(function()
	while true do
		if CONFIG.aimbot then
			if currentAimTarget then
				statusLabel.Text = "● Цель: " .. currentAimTarget
				statusLabel.TextColor3 = COLORS.accent
			else
				statusLabel.Text = "● Нет цели"
				statusLabel.TextColor3 = COLORS.muted
			end
		else
			local found = #Players:GetPlayers() > 1 or #npcList > 0
			if found then
				statusLabel.Text = "● Игрок найден"
				statusLabel.TextColor3 = COLORS.accent
			else
				statusLabel.Text = "● Игроков нет"
				statusLabel.TextColor3 = COLORS.muted
			end
		end
		task.wait(0.35)
	end
end)

--------------------------------------------------------------------------------
-- FOV КРУГ
--------------------------------------------------------------------------------

local fovGui = create("ScreenGui", {
	Name = "AimbotFov",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 20,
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
	deadfolder = true, debris = true,
}

local deadTargets = {} -- [character] = os.clock() + 5 (чёрный список после смерти)

local function normalizeName(name)
	return tostring(name or ""):lower():gsub("[%s_%-]", "")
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

local function isDeadContainer(character)
	local parent = character.Parent
	while parent and parent ~= Workspace and parent ~= game do
		local n = normalizeName(parent.Name)
		if DEAD_CONTAINER_EXACT[n] then
			return true
		end
		for _, part in ipairs(DEAD_CONTAINER_STRONG) do
			if string.find(n, part, 1, true) then
				return true
			end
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
	if isDeadLikeName(character.Name, otherPlayer ~= nil) or isDeadContainer(character) then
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
		if depth > 2 then
			return
		end
		for _, obj in ipairs(parent:GetChildren()) do
			if isNpcModel(obj) then
				table.insert(list, obj)
			elseif obj:IsA("Folder") or (obj:IsA("Model") and obj:FindFirstChildWhichIsA("BasePart") == nil) then
				-- NPC могут лежать внутри папок или моделей-групп;
				-- обычные модели-декор и контейнеры трупов не сканируем
				local n = normalizeName(obj.Name)
				local skip = DEAD_CONTAINER_EXACT[n]
				if not skip then
					for _, part in ipairs(DEAD_CONTAINER_STRONG) do
						if string.find(n, part, 1, true) then
							skip = true
							break
						end
					end
				end
				if not skip then
					scan(obj, depth + 1, list)
				end
			end
		end
	end

	while true do
		local list = {}
		for _, obj in ipairs(Workspace:GetChildren()) do
			if isNpcModel(obj) then
				table.insert(list, obj)
			elseif obj:IsA("Folder") or (obj:IsA("Model") and obj:FindFirstChildWhichIsA("BasePart") == nil) then
				local n = normalizeName(obj.Name)
				local skip = DEAD_CONTAINER_EXACT[n]
				if not skip then
					for _, part in ipairs(DEAD_CONTAINER_STRONG) do
						if string.find(n, part, 1, true) then
							skip = true
							break
						end
					end
				end
				if not skip then
					scan(obj, 1, list)
				end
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
		task.wait(0.5)
	end
end)

local function collectTargets(includePlayers, includeNpcs, ignoreTeam)
	local targets = {}
	local seen = {}

	local function addCharacter(character, otherPlayer)
		if not character or not character.Parent or seen[character] or character == player.Character then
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
	-- невидимые стены, триггеры) не считаем укрытием и пропускаем их.
	local origin = camPos
	local destination = targetPart.Position
	for _ = 1, 8 do
		local result = Workspace:Raycast(origin, destination - origin, params)
		if not result then
			return true
		end
		if targetCharacter and result.Instance:IsDescendantOf(targetCharacter) then
			return true
		end
		local hit = result.Instance
		if hit:IsA("BasePart") and hit.Transparency >= 0.8 then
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
	DisplayOrder = 10,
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
			if dist <= CONFIG.espDistance and visible then
				local cf, size = character:GetBoundingBox()
				local corners = {
					cf * Vector3.new(-size.X / 2, -size.Y / 2, 0),
					cf * Vector3.new(size.X / 2, -size.Y / 2, 0),
					cf * Vector3.new(-size.X / 2, size.Y / 2, 0),
					cf * Vector3.new(size.X / 2, size.Y / 2, 0),
				}

				local minX, minY = math.huge, math.huge
				local maxX, maxY = -math.huge, -math.huge
				local allOnScreen = true

				for i = 1, 4 do
					local sp, onScreen = cam:WorldToViewportPoint(corners[i])
					if not onScreen or sp.Z <= 0 then
						allOnScreen = false
						break
					end
					minX = math.min(minX, sp.X)
					maxX = math.max(maxX, sp.X)
					minY = math.min(minY, sp.Y)
					maxY = math.max(maxY, sp.Y)
				end

				local width = maxX - minX
				local height = maxY - minY

				if allOnScreen and width >= 2 and height >= 2 then
					used += 1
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
-- ЧАМСЫ (Highlight)
--------------------------------------------------------------------------------

local chamsHighlights = {}

local function updateChams(cam)
	local camPos = cam.CFrame.Position
	local active = {}

	-- Убираем подсветку с удалённых персонажей
	for character, highlight in pairs(chamsHighlights) do
		if not character.Parent or not character:IsDescendantOf(Workspace) then
			highlight:Destroy()
			chamsHighlights[character] = nil
		end
	end

	if CONFIG.chamsEnabled then
		local function getColor(teamColor)
			if CONFIG.chamsColor == "team" then
				return teamColor or CHAMS_COLORS.purple
			end
			return CHAMS_COLORS[CONFIG.chamsColor] or CHAMS_COLORS.purple
		end

		local function showCharacter(character, color)
			local highlight = chamsHighlights[character]
			if not highlight then
				highlight = Instance.new("Highlight")
				highlight.Name = "AimChams"
				highlight.Adornee = character
				highlight.Parent = character
				chamsHighlights[character] = highlight
			end

			highlight.Enabled = true
			highlight.FillColor = color
			highlight.OutlineColor = color:Lerp(Color3.fromRGB(255, 255, 255), 0.45)
			highlight.FillTransparency = 1 - math.clamp(CONFIG.chamsFill / 100, 0, 1)
			highlight.OutlineTransparency = CONFIG.chamsOutline and 0.05 or 1
			highlight.DepthMode = CONFIG.chamsWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
			active[character] = true
		end

		for _, target in ipairs(collectTargets(CONFIG.chamsPlayers, CONFIG.chamsNpcs, CONFIG.chamsIgnoreTeam)) do
			if (target.root.Position - camPos).Magnitude <= CONFIG.chamsDistance then
				showCharacter(target.character, getColor(target.teamColor))
			end
		end

		-- Чамы на себя (удобно проверять в одиночной игре)
		if CONFIG.chamsSelf then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if character and humanoid and humanoid.Health > 0 then
				showCharacter(character, getColor(player.TeamColor.Color))
			end
		end
	end

	for character, highlight in pairs(chamsHighlights) do
		if not active[character] and highlight.Enabled then
			highlight.Enabled = false
		end
	end
end

--------------------------------------------------------------------------------
-- ЛОГИКА АИМБОТА
--------------------------------------------------------------------------------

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

-- mousemoverel из executor'а (Delta и др.), если доступен
local aimMouseFn = nil
do
	local function pick(fn)
		if type(fn) == "function" then
			return fn
		end
		return nil
	end
	local ok, fn = pcall(function()
		return mousemoverel
	end)
	if ok then
		aimMouseFn = pick(fn)
	end
	if not aimMouseFn then
		ok, fn = pcall(function()
			return syn and syn.mousemoverel
		end)
		if ok then
			aimMouseFn = pick(fn)
		end
	end
	if not aimMouseFn then
		ok, fn = pcall(function()
			return getgenv and getgenv().mousemoverel
		end)
		if ok then
			aimMouseFn = pick(fn)
		end
	end
	if not aimMouseFn then
		ok, fn = pcall(function()
			return getglobal and getglobal().mousemoverel
		end)
		if ok then
			aimMouseFn = pick(fn)
		end
	end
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

local AIM_METHOD_NAMES = {
	auto = "Авто",
	camera = "Камера",
	mouse = "Мышь",
	body = "Тело",
}

local TRIGGER_MODE_NAMES = {
	auto = "Авто",
	mouse = "Мышь",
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

-- Дополнительно применяем поворот камеры в RenderStepped: некоторые игры
-- перезаписывают камеру после BindToRenderStep. Повтор того же CFrame безопасен
-- и не даёт камере «отскочить» от цели.
RunService.RenderStepped:Connect(function()
	local cam = Workspace.CurrentCamera
	if not cam or not pendingAimCF then
		return
	end
	if not CONFIG.aimbot or cameraTestActive then
		return
	end
	if os.clock() - pendingAimTime <= 0.1 then
		cam.CFrame = pendingAimCF
	end
end)

local function isCameraBlocked()
	return cameraTestBlocked or cameraBlockScore >= 12
end

local lastTriggerFire = 0
local triggerDiag = { state = "выкл", method = "-", targetName = nil }

local function fireCurrentTool()
	local character = player.Character
	local fired = false
	if not character then
		return false
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") then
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

local function fireMouseClick()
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

local function updateTriggerBot(cam)
	if not CONFIG.triggerEnabled then
		triggerDiag.state = "выкл"
		triggerDiag.method = "-"
		triggerDiag.targetName = nil
		return
	end
	if menu.Visible then
		triggerDiag.state = "меню открыто"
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

	local target = findBestTarget(
		cam,
		CONFIG.triggerNpcs,
		CONFIG.triggerTeamCheck,
		CONFIG.triggerFov,
		CONFIG.triggerDistance,
		CONFIG.triggerVisible,
		"fov",
		nil
	)
	if not target then
		triggerDiag.state = "нет цели"
		triggerDiag.targetName = nil
		triggerDiag.method = "-"
		return
	end

	triggerDiag.targetName = target.name

	local mode = CONFIG.triggerMode
	local used = nil
	if mode == "activate" then
		if fireCurrentTool() then
			used = "активация"
		end
	elseif mode == "mouse" then
		if fireMouseClick() then
			used = "мышь"
		elseif fireCurrentTool() then
			used = "активация"
		end
	else
		if fireMouseClick() then
			used = "мышь"
		elseif fireCurrentTool() then
			used = "активация"
		end
	end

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
	local mouseText = aimMouseFn and "есть" or "нет"
	local methodText = AIM_METHOD_NAMES[CONFIG.aimMethod] or tostring(CONFIG.aimMethod)
	local fireText = fireMouseClickFn and "есть" or (fireMousePressFn and "press" or "нет")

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
			"Аимбот выключен.\nМетод: %s  •  mousemoverel: %s  •  мышь: %s\nТест камеры: %s\nТриггер: %s",
			methodText, mouseText, fireText, testText, triggerText
		)
	else
		local blockedText = isCameraBlocked() and "да" or "нет"
		aimDiagLabel.Text = string.format(
			"Целей: %d  •  в дистанции: %d  •  в FOV: %d  •  прошло проверок: %d\nМетод: %s (%s)  •  камера сбрасывается игрой: %s\nТест камеры: %s  •  mousemoverel: %s  •  мышь: %s\nТриггер: %s",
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
	elseif not CONFIG.aimAlways and not isAimHeld() then
		aimDiag.method = "ожидание кнопки"
		currentAimTarget = nil
		pendingAimCF = nil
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
		else
			currentAimTarget = target.name
			local aimPoint = getAimPoint(target.part)
			local viewport = cam.ViewportSize
			local center = Vector2.new(viewport.X / 2, viewport.Y / 2)

			local blocked = isCameraBlocked()
			local method = CONFIG.aimMethod
			local doCamera, doMouse, doBody = false, false, false
			local usedText = nil

			if method == "mouse" then
				if aimMouseFn then
					doMouse = true
					usedText = "мышь"
				else
					-- mousemoverel нет — используем камеру, чтобы аим не пропадал
					doCamera = true
					usedText = "камера (мышь недоступна)"
				end
			elseif method == "body" then
				doBody = true
				usedText = "тело"
			elseif method == "camera" then
				doCamera = true
				usedText = "камера"
			else
				-- auto: камера (приоритет Last) + мышь, если игра сбрасывает камеру.
				-- Тело автоматически НЕ крутим: в шутерах это ломает управление
				-- и выглядит как «залипший» аимбот.
				doCamera = true
				if blocked and aimMouseFn then
					doMouse = true
					usedText = "камера + мышь"
				else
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
			if doMouse and aimMouseFn then
				mouseScreenPoint = cam:WorldToViewportPoint(aimPoint)
			end

			if doCamera then
				local camPos = cam.CFrame.Position
				if (aimPoint - camPos).Magnitude > 0.05 then
					local desired = CFrame.lookAt(camPos, aimPoint)
					local alpha = math.clamp(CONFIG.aimSmoothness / 20, 0.02, 1)
					local newCF = cam.CFrame:Lerp(desired, alpha)
					cam.CFrame = newCF
					lastAimLook = newCF.LookVector
					aimAppliedLastFrame = true
					pendingAimCF = newCF
					pendingAimTime = os.clock()
				end
			end

			if doMouse and aimMouseFn and mouseScreenPoint and mouseScreenPoint.Z > 0 then
				local dx = mouseScreenPoint.X - center.X
				local dy = mouseScreenPoint.Y - center.Y
				local gain = math.clamp(CONFIG.aimSmoothness / 20, 0.05, 1) * 0.55
				-- ограничиваем шаг, чтобы камеру не дёргало на телефоне
				dx = math.clamp(dx * gain, -250, 250)
				dy = math.clamp(dy * gain, -250, 250)
				pcall(aimMouseFn, dx, dy)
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
		menu.Visible = not menu.Visible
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
	task.wait(0.25)

	menuGui.Enabled = true
	menu.Visible = true

	local fade = TweenService:Create(
		loader,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ GroupTransparency = 1 }
	)
	fade:Play()
	fade.Completed:Wait()
	loadingGui:Destroy()
end)
