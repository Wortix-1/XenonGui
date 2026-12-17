--[[
	Xenon GUI v3
	Куда: StarterPlayer > StarterPlayerScripts > LocalScript

	RightShift (меняется в настройках) - открыть / закрыть
	Закрытие: окно остаётся висеть в мире на том же месте и под тем же углом,
	          потом медленно растворяется. Всё локально, видно только тебе.
	Шестерёнка внизу - настройки самого GUI: палитра цветов, шрифт, картинка на фон (Roblox ID или ссылка на .jpg).
	Для ссылок нужен ещё серверный скрипт XenonImageServer (ServerScriptService) и включённые HTTP Requests.
	Клавиатура: вверх/вниз - модули, влево/вправо - категории, Enter - вкл/выкл.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

---------------------------------------------------------------------
-- НАСТРОЙКИ (большинство меняются прямо в GUI через шестерёнку)
---------------------------------------------------------------------
local CONFIG = {
	ToggleKey     = Enum.KeyCode.RightShift,
	WorldDistance = 7,     -- на каком расстоянии от камеры (studs) окно остаётся в мире
	StayTime      = 3,     -- сколько секунд висит после закрытия
	FadeTime      = 2,     -- как медленно растворяется
	StayInWorld   = true,  -- оставлять окно в мире после закрытия
	BackSide      = true,  -- окно в мире видно и сзади
	KeepColors    = true,  -- окно в мире не тускнеет от света/тумана/эффектов
	Opacity       = 1,     -- плотность фона окна (1 = полностью плотный)
	BgImage       = "",    -- картинка на фон окна: Roblox ID или ссылка на .jpg. Пусто = без картинки
	BgTransparency = 0.5,  -- прозрачность картинки фона (0 = яркая, 1 = невидимая)
	BgScale       = "Crop",-- Crop / Stretch / Fit / Tile
	FontName      = "Gotham",
}

local THEME = {
	Background = Color3.fromRGB(27, 24, 30),
	Panel      = Color3.fromRGB(38, 34, 44),
	Hover      = Color3.fromRGB(36, 31, 42),
	ActiveBg   = Color3.fromRGB(44, 37, 58),
	Accent     = Color3.fromRGB(140, 108, 232),
	Text       = Color3.fromRGB(232, 230, 236),
	TextDim    = Color3.fromRGB(168, 166, 171),
	Font       = Enum.Font.Gotham,
	FontMedium = Enum.Font.GothamMedium,
}

local ACCENTS = {
	Color3.fromRGB(140, 108, 232), -- фиолетовый
	Color3.fromRGB(88, 140, 255),  -- синий
	Color3.fromRGB(232, 96, 170),  -- розовый
	Color3.fromRGB(80, 200, 140),  -- зелёный
	Color3.fromRGB(240, 150, 70),  -- оранжевый
}

---------------------------------------------------------------------
-- ДАННЫЕ
---------------------------------------------------------------------
local function mod(name)
	return { name = name, callback = function(state) print(name, state) end }
end

-- Карточки "Доступные меню" одинаковые во всех вкладках (как в референсе)
local MENUS = {
	{ "Swing Animations", "combat" }, { "Inventory Builder", "player" },
	{ "ESP", "visual" }, { "Аксессуары", "player" },
	{ "Бинды предметов", "gear" }, { "Auto Buy", "player" },
	{ "Мессенджер", "more" },
}

-- Порядок вкладок: 1 Combat, 2 Target, 3 Visual, 4 Line/Grab, 5 Toy/Misc
-- Модули - заглушки (просто print), переименуй под себя.
local function mods(names)
	local t = {}
	for _, n in ipairs(names) do table.insert(t, mod(n)) end
	return t
end

local CATEGORIES = {
	{ name = "Combat", icon = "combat", menus = MENUS, modules = mods({
		"Aim Assist", "Aim Bot", "Anti Bot", "Aura", "Auto Anchor", "Auto Armor",
		"Auto Explosion", "Auto Mace", "Auto Potion", "Auto Soup", "Auto Throw",
		"Auto Totem", "Back Track", "Criticals", "Elytra Target", "Hitboxes", "Knockback Tweaks",
	}) },
	{ name = "Target", icon = "target", menus = MENUS, modules = mods({
		"Target HUD", "Target Info", "Target Lock", "Target Marker", "Target Strafe",
		"Priority", "Sort Mode", "Range Display", "Health Bar", "Damage Numbers",
	}) },
	{ name = "Visual", icon = "visual", menus = MENUS, modules = mods({
		"Ambience", "Arrows", "Block Overlay", "Chams", "Custom Fog", "ESP", "FOV Changer",
		"Fullbright", "Hit Color", "Item Physics", "Nametags", "No Render", "Shaders",
		"Tracers", "Trails", "World Color",
	}) },
	{ name = "Line / Grab", icon = "grab", menus = MENUS, modules = mods({
		"Grab Line", "Grab Range", "Line Color", "Line Style", "Line Width", "Pull Strength",
		"Release Effect", "Rope Physics", "Snap Point", "Throw Power",
	}) },
	{ name = "Toy / Misc", icon = "toy", menus = MENUS, modules = mods({
		"Auto Bot", "Auto Eat", "Auto Leave", "Blink", "Click Through", "Free Camera",
		"Gui Move", "Inventory Utils", "Middle Click", "Toy Spawner", "Toy Trail", "Name Protect",
	}) },
}

---------------------------------------------------------------------
-- ХЕЛПЕРЫ
---------------------------------------------------------------------
local unloadables = {}

local function make(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	-- запоминаем роль шрифта, чтобы потом менять шрифт во всём GUI разом
	if props.Font == THEME.Font then
		obj:SetAttribute("FontRole", "r")
	elseif props.Font == THEME.FontMedium then
		obj:SetAttribute("FontRole", "m")
	end
	obj.Parent = parent
	table.insert(unloadables, obj)
	return obj
end

local function corner(parent, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function tween(obj, props, time)
	TweenService:Create(obj, TweenInfo.new(time or 0.15, Enum.EasingStyle.Quad), props):Play()
end

-- ИКОНКИ как на референсе. {x, y, ширина, высота, заливка, обводка, скругление, поворот}
-- сетка 24x24, центр = 0,0
local ICONS = {
	-- шлем (Combat)
	combat = {
		{0, 0, 15, 18, false, true, 7, 0},
		{0, -1, 12, 2.4, true, false, "pill", 0},
		{0, 4, 2.4, 10, true, false, "pill", 0},
	},
	-- стрелки (Target)
	target = {
		{0, 0, 2.4, 22.4, true, false, "pill", 180},
		{0, 0, 2.4, 22.4, true, false, "pill", 90},
		{-8.5, -1.5, 2.4, 6.64, true, false, "pill", -135},
		{-8.5, 1.5, 2.4, 6.64, true, false, "pill", 135},
		{-1.5, -8.5, 2.4, 6.64, true, false, "pill", 45},
		{1.5, -8.5, 2.4, 6.64, true, false, "pill", 135},
		{1.5, 8.5, 2.4, 6.64, true, false, "pill", -135},
		{-1.5, 8.5, 2.4, 6.64, true, false, "pill", -45},
		{8.5, -1.5, 2.4, 6.64, true, false, "pill", 135},
		{8.5, 1.5, 2.4, 6.64, true, false, "pill", -135},
	},
	-- логотип Xenon: треугольник, крылья, лучи сверху, шипы снизу (снято с референса)
	logo = {
		{-0.0, -8.75, 0.29, 5.68, true, false, nil, 0.1},
		{6.6, -4.87, 1.02, 11.84, true, false, nil, 32.0},
		{-6.59, -4.85, 1.02, 11.81, true, false, nil, -31.9},
		{0.81, -7.1, 0.17, 5.29, true, false, nil, -4.5},
		{-0.83, -7.1, 0.17, 5.19, true, false, nil, 4.3},
		{-3.38, -5.84, 0.26, 6.42, true, false, nil, -18.1},
		{3.38, -5.84, 0.25, 6.42, true, false, nil, 18.1},
		{-2.19, -5.93, 0.16, 2.87, true, false, nil, -11.1},
		{2.18, -5.95, 0.16, 2.82, true, false, nil, 11.0},
		{-4.44, -4.64, 0.21, 4.57, true, false, nil, -29.3},
		{4.44, -4.64, 0.22, 4.57, true, false, nil, 29.3},
		{-8.12, -1.92, 0.75, 9.58, true, false, nil, -48.6},
		{8.14, -1.92, 0.75, 9.55, true, false, nil, 48.6},
		{-8.53, 0.57, 0.64, 7.67, true, false, nil, -66.7},
		{8.55, 0.57, 0.64, 7.63, true, false, nil, 66.6},
		{-8.02, 2.58, 0.57, 5.15, true, false, nil, -82.3},
		{8.02, 2.59, 0.57, 5.15, true, false, nil, 82.4},
		{-7.17, 4.2, 0.42, 2.25, true, false, nil, 82.1},
		{7.19, 4.2, 0.41, 2.28, true, false, nil, -82.0},
		{-3.56, 8.88, 0.16, 1.66, true, false, nil, 30.4},
		{0.0, 9.87, 0.78, 3.33, true, false, nil, 0.4},
		{3.55, 8.84, 0.16, 1.53, true, false, nil, -30.0},
		{3.11, 1.64, 1.62, 13.18, true, false, nil, -30.8},
		{0.0, 6.81, 1.62, 13.53, true, false, nil, 90.0},
		{-3.11, 1.64, 1.62, 13.18, true, false, nil, -149.2},
	},
	-- глаз (Visual)
	visual = {
		{-9.16, -1.33, 2.4, 5.54, true, false, "pill", 32.21},
		{-7.14, -3.7, 2.4, 5.54, true, false, "pill", 48.72},
		{-4.54, -5.39, 2.4, 5.54, true, false, "pill", 65.23},
		{-1.55, -6.27, 2.4, 5.54, true, false, "pill", 81.74},
		{1.55, -6.27, 2.4, 5.54, true, false, "pill", 98.26},
		{4.54, -5.39, 2.4, 5.54, true, false, "pill", 114.77},
		{7.14, -3.7, 2.4, 5.54, true, false, "pill", 131.28},
		{9.16, -1.33, 2.4, 5.54, true, false, "pill", 147.79},
		{-9.16, 1.33, 2.4, 5.54, true, false, "pill", 147.79},
		{-7.14, 3.7, 2.4, 5.54, true, false, "pill", 131.28},
		{-4.54, 5.39, 2.4, 5.54, true, false, "pill", 114.77},
		{-1.55, 6.27, 2.4, 5.54, true, false, "pill", 98.26},
		{1.55, 6.27, 2.4, 5.54, true, false, "pill", 81.74},
		{4.54, 5.39, 2.4, 5.54, true, false, "pill", 65.23},
		{7.14, 3.7, 2.4, 5.54, true, false, "pill", 48.72},
		{9.16, 1.33, 2.4, 5.54, true, false, "pill", 32.21},
		{0, 0, 5, 5, false, true, "pill", 0},
	},
	-- человек в круге (Line / Grab)
	grab = {
		{0, 0, 18, 18, false, true, 9, 0},
		{0, -2.5, 5, 5, false, true, 3, 0},
		{-5, 7, 2.4, 3.4, true, false, "pill", 0},
		{-4, 5.5, 2.4, 5.23, true, false, "pill", 45},
		{0, 4.5, 2.4, 8.4, true, false, "pill", 90},
		{4, 5.5, 2.4, 5.23, true, false, "pill", 135},
		{5, 7, 2.4, 3.4, true, false, "pill", 180},
	},
	-- три точки (Toy / Misc)
	toy = {
		{-7, 0, 3.4, 3.4, true, false, "pill", 0},
		{0, 0, 3.4, 3.4, true, false, "pill", 0},
		{7, 0, 3.4, 3.4, true, false, "pill", 0},
	},
	-- шестерёнка (настройки)
	gear = {
		{-2.13, -8.22, 2.2, 4.94, true, false, "pill", 3.91},
		{0, -9.59, 2.2, 6.28, true, false, "pill", 90},
		{2.13, -8.22, 2.2, 4.94, true, false, "pill", 176.09},
		{3.52, -6.1, 2.2, 5.19, true, false, "pill", 120},
		{6.05, -5.95, 2.2, 4.94, true, false, "pill", 63.91},
		{8.3, -4.79, 2.2, 6.28, true, false, "pill", 150},
		{8.18, -2.26, 2.2, 4.94, true, false, "pill", -123.91},
		{7.04, -0, 2.2, 5.19, true, false, "pill", 180},
		{8.18, 2.26, 2.2, 4.94, true, false, "pill", 123.91},
		{8.3, 4.79, 2.2, 6.28, true, false, "pill", -150},
		{6.05, 5.95, 2.2, 4.94, true, false, "pill", -63.91},
		{3.52, 6.1, 2.2, 5.19, true, false, "pill", -120},
		{2.13, 8.22, 2.2, 4.94, true, false, "pill", -176.09},
		{0, 9.59, 2.2, 6.28, true, false, "pill", -90},
		{-2.13, 8.22, 2.2, 4.94, true, false, "pill", -3.91},
		{-3.52, 6.1, 2.2, 5.19, true, false, "pill", -60},
		{-6.05, 5.95, 2.2, 4.94, true, false, "pill", -116.09},
		{-8.3, 4.79, 2.2, 6.28, true, false, "pill", -30},
		{-8.18, 2.26, 2.2, 4.94, true, false, "pill", 56.09},
		{-7.04, 0, 2.2, 5.19, true, false, "pill", -0},
		{-8.18, -2.26, 2.2, 4.94, true, false, "pill", -56.09},
		{-8.3, -4.79, 2.2, 6.28, true, false, "pill", 30},
		{-6.05, -5.95, 2.2, 4.94, true, false, "pill", 116.09},
		{-3.52, -6.1, 2.2, 5.19, true, false, "pill", 60},
		{0, 0, 6, 6, false, true, "pill", 0},
	},
	-- карточки меню
	player = {
		{0, 0, 22, 22, false, true, 11, 0},
		{0, -3, 6, 6, true, false, 3, 0},
		{0, 5, 12, 4, true, false, 2, 0},
	},
	-- карточка Мессенджер
	more = {
		{-7, 0, 3.4, 3.4, true, false, "pill", 0},
		{0, 0, 3.4, 3.4, true, false, "pill", 0},
		{7, 0, 3.4, 3.4, true, false, "pill", 0},
	},
	-- поиск
	search = {
		{-2, -2, 13, 13, false, true, 7, 0},
		{7, 7, 7, 2, true, false, 1, 45},
	},
}

local function drawIcon(kind, parent, scale)
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 1,
	}, parent)
	if scale then
		make("UIScale", { Scale = scale }, box)
	end
	for _, s in ipairs(ICONS[kind] or ICONS.more) do
		local x, y, w, h, filled, stroke, r, rot = s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8]
		-- Scale вместо Offset, чтобы дробные размеры не обрезались
		local f = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + x / 24, 0.5 + y / 24),
			Size = UDim2.fromScale(w / 24, h / 24),
			BackgroundColor3 = THEME.TextDim,
			BackgroundTransparency = filled and 0 or 1,
			BorderSizePixel = 0,
			Rotation = rot or 0,
		}, box)
		if r == "pill" then
			make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, f)
		elseif r then
			corner(f, r)
		end
		if filled then f:SetAttribute("Filled", true) end
		if stroke then make("UIStroke", { Color = THEME.TextDim, Thickness = 1.8 }, f) end
	end
	return box
end

-- Встроенная картинка логотипа (80x80, только прозрачность, 1 hex-символ = 1 пиксель).
-- Рисуется через EditableImage, поэтому ничего загружать в Roblox не нужно.
local LOGO_SIZE = 80
local LOGO_ALPHA = "0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000110000000000000000000000000000000000000000000000000000000000000000000000000000002200000000000000000000000000000000000000000000000000000000000000000000000000000033000000000000000000000000000000000000000000000000000000000000000000000000000000430000000000000000000000000000000000000000000000000000000000000000000000000000005400000000000000000000000000000000000000000000000030000000000000000000000000001055010000000000000000000000000004000000000000000000a500000000000000000000000000206602000000000000000000000000004a0000000000000000009d0000000000000000000000000020760300000000000000000000000000d90000000000000000008f7000000000000010000000000030770300000000000100000000000006f80000000000000000008fe20000000000003100000000004088040000000000130000000000002ef80000000000000000007ffb000000000000330000000000509905000000000033000000000000bff80000000000000000007fff60000000000015000000000060a906000000000051000000000005fff70000000000000000006fffe1000000000006100000000070aa0700000000016000000000001efff60000000000000000005ffff9000000000005400000000170bb0700000000045000000000009ffff60000000000000000001dffff400000000002800021000170cb081000120008200000000004ffffe200000000000000000003ffffd10000000000a10023000280cc08200032001a00000000001dffff40000000000000000000007ffff80000200000960015000380dd09300051006800000200008ffff800000000000000000000000bffff30002300005b0006000480ee0840006000b50000320003ffffc0000000000000000000000002efffb0000510001d2007100670a90850027002d1000150000cfffe200000000000000000000000004ffff6000360000b7007400770110870047007b0000620006ffff50000000000000002000000000008fffe2000730007c00770086000078007600c7000370002efff900000000000200005900000000000cfffa000290003f305b009601106900b403f300092000afffc000000000009500001fa00000000002efff500085000e801900a409804a009108e000580005fffe20000000000af100000afa10000000005fffd1002c100ae00410702fe20501400ea000b2001efff50000000000afa0000006ffb10000000009fff900098006f3000000bffa0000003f500790009fff90000000001bff60000002effc2000000001cfff4002e201e8000004ffff4000007d102e2004fffd1000000001cfff20000000cfffd2000000003fffd000ab006c00000dffffc00000c600ba001dfff3000000002cfffc000000008ffffd3000000006fff8002f400b20007ffffff70002a004f2008fff7000000002dffff8000000001affffe400000000afff3008e1045002effffffe1005401e9003fffa000000003dffffa100000000006efffe400000001dffb0006500300affffffff90030056000cffd100000004efffe600000000000003cffff500000004fff6000000004ffffffffff4000000006fff400000004efffc300000000000000009ffff600000009ffe10000000cffffffffffc00000002eff900000005ffff910000000000000000005efff70000003fffa0000007fffffeffffff6000000afff20000006fffe60000000000000000000002bfff8000000bfff400002efffff66fffffe100005fffa0000007fffc30000000000018300000000008fff8000004fffd1000afffffd00dfffffa0001dfff4000008fff9000000000048106fa40000000005eff900000dfff9004ffffff4004ffffff4009fffc000009ffe50000000004af6000bffb4000000002bff900006fffd10cfffffa0000bfffffc01dfff600009ffb2000000004bffb00002efffb5000000008ffa0001eff507fffffe200002efffff705ffe1000aff8000000005bfffe2000007fffffc500000005efb1008fb02efffff80000008fffffe20bf8001bfe500000005cfffff70000001aefffffc50000002bfb002e30afffffd10000001dfffff903e200bfb20000005cfffffea10000000026aeffffc61000007f900503ffffff5000000005ffffff305008f70000016cffffea620000000000000159dfffd6100003d5000cfffffb0000000000bfffffc0005d4000016dfffda510000000000000000000148cffe7100017106ffffff200000000002efffff6017200017effc9410000000000000000000000000037cff9200001efffff80000000000008fffffe1000028efc7300000000000000000000220000000000027cd93009fffffd10000000000001dfffff90029dc83000000000001200000000004dda85310000000027603ffffff5000000000000005ffffff30682000000001358add4000000000002dffffeca7421000000cfffffb0000000000000000bfffffc00000012479cdffffd300000000000001affffffffffda8206ffffff300000000000000003ffffff6018adffffffffffb10000000000000000788777778889811efffff80000000000000000008fffffd118988777777787000000000000000000000000000000009fffffd10000000000000000001dfffff90000000000000000000000000000000000000000000003ffffff5000000000000000000005ffffff300000000000000000000000000000000000001358910bfffffc0000000000000000000000bfffffb019854200000000000000000000000000029effff706ffffff300000000000000000000003ffffff606ffffea2000000000000000000000000026cb6201efffff90000000000000000000000009fffffe1015ac620000000000000000000000000000000009fffffe10000000000000000000000001dfffff90000000000000000000000000000000000000003ffffff6000000000000000000000000006ffffff300000000000000000000000000000000000000bfffffc0000000000000000000000000000cfffffb00000000000000000000000000000000000005fffffe300000000000000000000000000002efffff6000000000000000000000000000000000001dfffffd666666666666666666666666666665cfffffd100000000000000000000000000000000009ffffffffffffffffffffffffffffffffffffffffffff90000000000000000000000000000000003ffffffffffffffffffffffffffffffffffffffffffffff300000000000000000000000000000000bffffffffffffffffffffffffffffffffffffffffffffffb00000000000000000000000000000005ffffffffffffffffffffffffffffffffffffffffffffffff6000000000000000000000000000001cdddddddddddddddddddddeddddddddddddddddddddddddddc100000000000000000000000000000111111111111110111111001111001111110111111111111110000000000000000000000000000000000000000000030000003400004300000040000000000000000000000000000000000000000000000000000000006a0000007f4002f8000000a600000000000000000000000000000000000000000000000000000000a10000002f8007f20000001a10000000000000000000000000000000000000000000000000000004400000000cd00cd000000004400000000000000000000000000000000000000000000000000000150000000006f21f7000000000410000000000000000000000000000000000000000000000000000210000000002f66f2000000000120000000000000000000000000000000000000000000000000000000000000000cdcc00000000000000000000000000000000000000000000000000000000000000000000000000007ff700000000000000000000000000000000000000000000000000000000000000000000000000002ff200000000000000000000000000000000000000000000000000000000000000000000000000000cc000000000000000000000000000000000000000000000000000000000000000000000000000000880000000000000000000000000000000000000000000000000000000000000000000000000000002200000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"

local logoEditable = nil
local function getEmbeddedLogo()
	if logoEditable ~= nil then return logoEditable or nil end
	local ok, img = pcall(function()
		local AssetService = game:GetService("AssetService")
		local size = Vector2.new(LOGO_SIZE, LOGO_SIZE)
		local e = AssetService:CreateEditableImage({ Size = size })
		local buf = buffer.create(LOGO_SIZE * LOGO_SIZE * 4)
		local i = 0
		for ch in LOGO_ALPHA:gmatch("%x") do
			buffer.writeu8(buf, i, 255)
			buffer.writeu8(buf, i + 1, 255)
			buffer.writeu8(buf, i + 2, 255)
			buffer.writeu8(buf, i + 3, tonumber(ch, 16) * 17)
			i += 4
		end
		e:WritePixelsBuffer(Vector2.zero, size, buf)
		return e
	end)
	logoEditable = (ok and img) or false
	if not ok then warn("[Xenon] встроенный логотип не загрузился, рисую фигурами:", img) end
	return logoEditable or nil
end

-- Логотип. Порядок: встроенная картинка -> запасной вариант из фигур.
-- Белая картинка перекрашивается в акцентный цвет через ImageColor3.
local function drawLogo(parent, px)
	local k = px / 24
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(px, px),
		BackgroundTransparency = 1,
	}, parent)
	local function imageLabel()
		return make("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ImageColor3 = THEME.Accent,
			ScaleType = Enum.ScaleType.Fit,
		}, box)
	end
	local emb = getEmbeddedLogo()
	if emb then
		local lbl = imageLabel()
		local ok = pcall(function() lbl.ImageContent = Content.fromObject(emb) end)
		if ok then return box end
		lbl:Destroy()
	end
	for _, s in ipairs(ICONS.logo) do
		local w = math.max(2, math.floor(s[3] * k + 0.5))
		local h = math.max(2, math.floor(s[4] * k + 0.5))
		local cx = px / 2 + s[1] * k
		local cy = px / 2 + s[2] * k
		make("Frame", {
			Position = UDim2.fromOffset(math.floor(cx - w / 2 + 0.5), math.floor(cy - h / 2 + 0.5)),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = THEME.Accent,
			BorderSizePixel = 0,
			Rotation = s[8] or 0,
		}, box):SetAttribute("Filled", true)
	end
	return box
end

local function recolor(icon, color, animate)
	for _, d in ipairs(icon:GetDescendants()) do
		if d:IsA("UIStroke") then
			if animate then tween(d, { Color = color }) else d.Color = color end
		elseif d:IsA("Frame") and d:GetAttribute("Filled") then
			if animate then tween(d, { BackgroundColor3 = color }) else d.BackgroundColor3 = color end
		elseif d:IsA("ImageLabel") then
			if animate then tween(d, { ImageColor3 = color }) else d.ImageColor3 = color end
		end
	end
end

---------------------------------------------------------------------
-- ОКНО
---------------------------------------------------------------------
local gui = make("ScreenGui", {
	Name = "CustomGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, player:WaitForChild("PlayerGui"))

local camera = workspace.CurrentCamera
local vp = camera and camera.ViewportSize or Vector2.new(1280, 720)
local WIDTH = math.clamp(vp.X - 50, 640, 975)
local HEIGHT = math.clamp(vp.Y - 30, 420, 635)

local main = make("Frame", {
	Name = "Main",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(WIDTH, HEIGHT),
	BackgroundColor3 = THEME.Background,
	BackgroundTransparency = 1 - CONFIG.Opacity,
	BorderSizePixel = 0,
}, gui)
corner(main, 24)
make("UIStroke", { Color = Color3.fromRGB(48, 44, 54), Thickness = 1 }, main)

-- картинка на фоне окна (под всем остальным)
local bgImage = make("ImageLabel", {
	Name = "BgImage",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = "",
	ImageTransparency = CONFIG.BgTransparency,
	ScaleType = Enum.ScaleType[CONFIG.BgScale],
	TileSize = UDim2.fromOffset(256, 256),
	ZIndex = 0,
	Visible = false,
}, main)
bgImage:SetAttribute("NoTheme", true)
corner(bgImage, 24)

local modal = make("TextButton", {
	Size = UDim2.fromOffset(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	Modal = true,
}, main)

---------------------------------------------------------------------
-- СОСТОЯНИЕ
---------------------------------------------------------------------
local state = "open" -- open | floating | fading | closed
local uiLocked = false
local fxToken = 0
local fxLayer = nil
local basePosition = main.Position

local currentCategory = 1
local selectedModule = nil
local enabled = {}
local moduleBinds = {}
local entries = {}
local settingsOpen = false
local waitingBind = false
local bindButton = nil
local fullUnload
local unloaded = false
local inputConnection
local originalMouseBehavior = UIS.MouseBehavior

---------------------------------------------------------------------
-- МЫШЬ
---------------------------------------------------------------------
local originalMouseIcon = UIS.MouseIconEnabled

local function setMouse(on)
	modal.Visible = on
	pcall(function() RunService:UnbindFromRenderStep("CustomGuiMouse") end)
	if on then
		RunService:BindToRenderStep("CustomGuiMouse", Enum.RenderPriority.Last.Value, function()
			UIS.MouseBehavior = Enum.MouseBehavior.Default
			UIS.MouseIconEnabled = true
		end)
	else
		UIS.MouseIconEnabled = originalMouseIcon
	end
end

---------------------------------------------------------------------
-- ПЕРЕТАСКИВАНИЕ
---------------------------------------------------------------------
local dragBar = make("Frame", {
	Size = UDim2.new(1, 0, 0, 50),
	BackgroundTransparency = 1,
}, main)

do
	local dragging, dragStart, startPos
	dragBar.InputBegan:Connect(function(input)
		if uiLocked then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and not uiLocked and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

---------------------------------------------------------------------
-- ЯЗЫКИ (English / Русский / Українська / Polski)
-- Ключ = исходный русский текст. Переводятся все TextLabel/TextButton/
-- TextBox внутри GUI, включая тексты, которые появятся позже.
---------------------------------------------------------------------
local LANGUAGE_FILE = "XenonLanguage.txt"
local currentLang = "ru"
local LANGS = {
	{ code = "en", label = "English" },
	{ code = "ru", label = "Русский" },
	{ code = "uk", label = "Українська" },
	{ code = "pl", label = "Polski" },
}

local LANG_DICT = {
	["Аксессуары"] = { en = "Accessories", uk = "Аксесуари", pl = "Akcesoria" },
	["Бинды предметов"] = { en = "Item Binds", uk = "Бінди предметів", pl = "Bindy przedmiotów" },
	["Мессенджер"] = { en = "Messenger", uk = "Месенджер", pl = "Komunikator" },
	["Поиск"] = { en = "Search", uk = "Пошук", pl = "Szukaj" },
	["Доступные меню"] = { en = "Available menus", uk = "Доступні меню", pl = "Dostępne menu" },
	["Настройки"] = { en = "Settings", uk = "Налаштування", pl = "Ustawienia" },
	["Акцент"] = { en = "Accent", uk = "Акцент", pl = "Akcent" },
	["Фон окна"] = { en = "Window background", uk = "Фон вікна", pl = "Tło okna" },
	["Панели и карточки"] = { en = "Panels and cards", uk = "Панелі та картки", pl = "Panele i karty" },
	["Наведение"] = { en = "Hover", uk = "Наведення", pl = "Najechanie" },
	["Активная вкладка"] = { en = "Active tab", uk = "Активна вкладка", pl = "Aktywna karta" },
	["Текст"] = { en = "Text", uk = "Текст", pl = "Tekst" },
	["Доп. текст и иконки"] = { en = "Secondary text and icons", uk = "Дод. текст та іконки", pl = "Tekst dodatkowy i ikony" },
	["Вставь Roblox ID или ссылку вида https://.../картинка.jpg"] = { en = "Paste a Roblox ID or a link like https://.../image.jpg", uk = "Встав Roblox ID або посилання виду https://.../картинка.jpg", pl = "Wklej Roblox ID lub link typu https://.../obraz.jpg" },
	["Загружено как декаль (превью 420x420)"] = { en = "Loaded as decal (420x420 preview)", uk = "Завантажено як декаль (прев'ю 420x420)", pl = "Wczytano jako decal (podgląd 420x420)" },
	["Не удалось загрузить картинку"] = { en = "Failed to load image", uk = "Не вдалося завантажити картинку", pl = "Nie udało się wczytać obrazu" },
	["Executor не поддерживает writefile/getcustomasset"] = { en = "Executor does not support writefile/getcustomasset", uk = "Executor не підтримує writefile/getcustomasset", pl = "Executor nie obsługuje writefile/getcustomasset" },
	["Картинка загружена"] = { en = "Image loaded", uk = "Картинку завантажено", pl = "Obraz wczytany" },
	["Загружаю картинку..."] = { en = "Loading image...", uk = "Завантажую картинку...", pl = "Wczytywanie obrazu..." },
	["writefile недоступен"] = { en = "writefile is unavailable", uk = "writefile недоступний", pl = "writefile jest niedostępny" },
	["readfile недоступен"] = { en = "readfile is unavailable", uk = "readfile недоступний", pl = "readfile jest niedostępny" },
	["delfile недоступен"] = { en = "delfile is unavailable", uk = "delfile недоступний", pl = "delfile jest niedostępny" },
	["Автозагрузка уже отключена"] = { en = "Autoload is already off", uk = "Автозавантаження вже вимкнено", pl = "Autoładowanie jest już wyłączone" },
	["Автозагрузка отключена"] = { en = "Autoload disabled", uk = "Автозавантаження вимкнено", pl = "Autoładowanie wyłączone" },
	["Нет сохранённых конфигов"] = { en = "No saved configs", uk = "Немає збережених конфігів", pl = "Brak zapisanych konfiguracji" },
	["Неверный формат конфига"] = { en = "Invalid config format", uk = "Невірний формат конфігу", pl = "Nieprawidłowy format konfiguracji" },
	["Неверный формат темы"] = { en = "Invalid theme format", uk = "Невірний формат теми", pl = "Nieprawidłowy format motywu" },
	["Акцентный цвет"] = { en = "Accent color", uk = "Акцентний колір", pl = "Kolor akcentu" },
	["Логотип, активные пункты, переключатели"] = { en = "Logo, active items, toggles", uk = "Логотип, активні пункти, перемикачі", pl = "Logo, aktywne pozycje, przełączniki" },
	["Клавиша меню"] = { en = "Menu key", uk = "Клавіша меню", pl = "Klawisz menu" },
	["Нажми, потом нажми новую клавишу (Esc - отмена)"] = { en = "Click, then press a new key (Esc - cancel)", uk = "Натисни, потім натисни нову клавішу (Esc - скасувати)", pl = "Kliknij, potem naciśnij nowy klawisz (Esc - anuluj)" },
	["Сбросить этот цвет"] = { en = "Reset this color", uk = "Скинути цей колір", pl = "Resetuj ten kolor" },
	["Сбросить все цвета"] = { en = "Reset all colors", uk = "Скинути всі кольори", pl = "Resetuj wszystkie kolory" },
	["Вид"] = { en = "Appearance", uk = "Вигляд", pl = "Wygląd" },
	["Плотность окна"] = { en = "Window opacity", uk = "Щільність вікна", pl = "Krycie okna" },
	["Насколько непрозрачный фон"] = { en = "How opaque the background is", uk = "Наскільки непрозорий фон", pl = "Jak nieprzezroczyste jest tło" },
	["Шрифт"] = { en = "Font", uk = "Шрифт", pl = "Czcionka" },
	["Меняется во всём GUI сразу"] = { en = "Changes across the whole GUI", uk = "Змінюється в усьому GUI одразу", pl = "Zmienia się w całym GUI" },
	["Цвета"] = { en = "Colors", uk = "Кольори", pl = "Kolory" },
	["Что красим"] = { en = "What to color", uk = "Що фарбуємо", pl = "Co kolorujemy" },
	["Выбери часть GUI, потом цвет ниже"] = { en = "Pick a part of the GUI, then a color below", uk = "Обери частину GUI, потім колір нижче", pl = "Wybierz część GUI, potem kolor poniżej" },
	["Темы"] = { en = "Themes", uk = "Теми", pl = "Motywy" },
	["Загрузить тему"] = { en = "Load theme", uk = "Завантажити тему", pl = "Wczytaj motyw" },
	["Готовые и сохранённые темы"] = { en = "Built-in and saved themes", uk = "Готові та збережені теми", pl = "Gotowe i zapisane motywy" },
	["Имя темы"] = { en = "Theme name", uk = "Назва теми", pl = "Nazwa motywu" },
	["Сохрани текущие цвета как отдельную тему"] = { en = "Save current look as a separate theme", uk = "Збережи поточні кольори як окрему тему", pl = "Zapisz obecny wygląd jako osobny motyw" },
	["например: my_theme"] = { en = "e.g. my_theme", uk = "наприклад: my_theme", pl = "np. my_theme" },
	["Сохранить тему"] = { en = "Save theme", uk = "Зберегти тему", pl = "Zapisz motyw" },
	["Создаёт файл в XenonThemes"] = { en = "Creates a file in XenonThemes", uk = "Створює файл у XenonThemes", pl = "Tworzy plik w XenonThemes" },
	["Сохранить"] = { en = "Save", uk = "Зберегти", pl = "Zapisz" },
	["Сбросить тему"] = { en = "Reset theme", uk = "Скинути тему", pl = "Resetuj motyw" },
	["Вернуть стандартные цвета Xenon"] = { en = "Restore default Xenon colors", uk = "Повернути стандартні кольори Xenon", pl = "Przywróć domyślne kolory Xenon" },
	["Сбросить"] = { en = "Reset", uk = "Скинути", pl = "Resetuj" },
	["Тема сброшена"] = { en = "Theme reset", uk = "Тему скинуто", pl = "Motyw zresetowany" },
	["Конфиги"] = { en = "Configs", uk = "Конфіги", pl = "Konfiguracje" },
	["Загрузить конфиг"] = { en = "Load config", uk = "Завантажити конфіг", pl = "Wczytaj konfigurację" },
	["Выбери файл из XenonConfigs"] = { en = "Pick a file from XenonConfigs", uk = "Обери файл з XenonConfigs", pl = "Wybierz plik z XenonConfigs" },
	["Имя конфига"] = { en = "Config name", uk = "Назва конфігу", pl = "Nazwa konfiguracji" },
	["Файл сохранится в XenonConfigs"] = { en = "File will be saved to XenonConfigs", uk = "Файл збережеться в XenonConfigs", pl = "Plik zostanie zapisany w XenonConfigs" },
	["например: combat"] = { en = "e.g. combat", uk = "наприклад: combat", pl = "np. combat" },
	["Сохранить конфиг"] = { en = "Save config", uk = "Зберегти конфіг", pl = "Zapisz konfigurację" },
	["Сохраняет настройки и тему в JSON"] = { en = "Saves functions and keybinds to JSON", uk = "Зберігає функції та бінди в JSON", pl = "Zapisuje funkcje i bindy do JSON" },
	["Загружает JSON из XenonConfigs"] = { en = "Loads JSON from XenonConfigs", uk = "Завантажує JSON з XenonConfigs", pl = "Wczytuje JSON z XenonConfigs" },
	["Загрузить"] = { en = "Load", uk = "Завантажити", pl = "Wczytaj" },
	["Автозагрузка конфига"] = { en = "Config autoload", uk = "Автозавантаження конфігу", pl = "Autoładowanie konfiguracji" },
	["Загружается при каждом запуске GUI"] = { en = "Loaded on every GUI start", uk = "Завантажується при кожному запуску GUI", pl = "Wczytywana przy każdym uruchomieniu GUI" },
	["ВЫКЛ"] = { en = "OFF", uk = "ВИМК", pl = "WYŁ" },
	["Включить"] = { en = "Enable", uk = "Увімкнути", pl = "Włącz" },
	["Отключить"] = { en = "Disable", uk = "Вимкнути", pl = "Wyłącz" },
	["Картинка на фон"] = { en = "Background image", uk = "Картинка на фон", pl = "Obraz tła" },
	["Roblox ID или ссылка на .jpg. Пусто = убрать"] = { en = "Roblox ID or .jpg link. Empty = remove", uk = "Roblox ID або посилання на .jpg. Порожньо = прибрати", pl = "Roblox ID lub link do .jpg. Puste = usuń" },
	["ID или https://....jpg"] = { en = "ID or https://....jpg", uk = "ID або https://....jpg", pl = "ID lub https://....jpg" },
	["Картинка убрана"] = { en = "Image removed", uk = "Картинку прибрано", pl = "Obraz usunięty" },
	["Прозрачность картинки"] = { en = "Image transparency", uk = "Прозорість картинки", pl = "Przezroczystość obrazu" },
	["Как растянуть"] = { en = "Scale mode", uk = "Як розтягнути", pl = "Tryb skalowania" },
	["Заполнить (обрезать)"] = { en = "Fill (crop)", uk = "Заповнити (обрізати)", pl = "Wypełnij (przytnij)" },
	["Растянуть"] = { en = "Stretch", uk = "Розтягнути", pl = "Rozciągnij" },
	["Вписать целиком"] = { en = "Fit", uk = "Вписати повністю", pl = "Dopasuj" },
	["Плитка"] = { en = "Tile", uk = "Плитка", pl = "Kafelki" },
	["Закрытие"] = { en = "Closing", uk = "Закриття", pl = "Zamykanie" },
	["Оставлять в мире"] = { en = "Leave in world", uk = "Залишати у світі", pl = "Zostaw w świecie" },
	["После закрытия окно висит в воздухе там, где было"] = { en = "After closing, the window floats where it was", uk = "Після закриття вікно висить у повітрі там, де було", pl = "Po zamknięciu okno wisi w miejscu, gdzie było" },
	["Сколько висит"] = { en = "Stay time", uk = "Скільки висить", pl = "Czas wiszenia" },
	["Время исчезновения"] = { en = "Fade time", uk = "Час зникнення", pl = "Czas zanikania" },
	["Видно сзади"] = { en = "Visible from behind", uk = "Видно ззаду", pl = "Widoczne z tyłu" },
	["Окно в мире видно и с обратной стороны"] = { en = "World window is visible from the back too", uk = "Вікно у світі видно і зі зворотного боку", pl = "Okno w świecie widać też od tyłu" },
	["Сохранять цвета"] = { en = "Keep colors", uk = "Зберігати кольори", pl = "Zachowaj kolory" },
	["Свет, туман и эффекты не тускнят окно (рисуется поверх мира)"] = { en = "Light, fog and effects don't dim the window (drawn on top)", uk = "Світло, туман та ефекти не тьмянять вікно (малюється поверх світу)", pl = "Światło, mgła i efekty nie przyciemniają okna (rysowane na wierzchu)" },
	["Полностью выгрузить"] = { en = "Full unload", uk = "Повністю вивантажити", pl = "Pełne wyładowanie" },
	["Удаляет GUI, эффекты и будущие визуалы этого скрипта"] = { en = "Removes the GUI, effects and any visuals of this script", uk = "Видаляє GUI, ефекти та майбутні візуали цього скрипта", pl = "Usuwa GUI, efekty i wszystkie wizualia tego skryptu" },
	["Управление"] = { en = "Controls", uk = "Керування", pl = "Sterowanie" },
	["Точно?"] = { en = "Sure?", uk = "Точно?", pl = "Na pewno?" },
	["Нажми ещё раз для подтверждения"] = { en = "Click again to confirm", uk = "Натисни ще раз для підтвердження", pl = "Kliknij ponownie, aby potwierdzić" },
	["Язык"] = { en = "Language", uk = "Мова", pl = "Język" },
	["Украшение аватарки"] = { en = "Avatar decoration", uk = "Прикраса аватарки", pl = "Dekoracja awatara" },
	["Статус"] = { en = "Status", uk = "Статус", pl = "Status" },
	["Язык всего интерфейса"] = { en = "Language of the whole interface", uk = "Мова всього інтерфейсу", pl = "Język całego interfejsu" },
	["это не JPG"] = { en = "not a JPG", uk = "це не JPG", pl = "to nie JPG" },
	["битый JPG"] = { en = "corrupted JPG", uk = "битий JPG", pl = "uszkodzony JPG" },
	["прогрессивный JPG не поддерживается"] = { en = "progressive JPG is not supported", uk = "прогресивний JPG не підтримується", pl = "progresywny JPG nie jest obsługiwany" },
}

-- Тексты вида "Префикс: значение"
local LANG_PREFIXES = {
	"Открыто меню: ", "Сначала сохрани конфиг: ", "Автозагрузка: ", "Сохранено: ",
	"Конфиг не найден: ", "Ошибка JSON: ", "Загружено: ", "Тема сохранена: ",
	"Тема загружена: ", "Тема не найдена: ", "Ошибка JSON темы: ", "Выбрана тема: ",
	"Выбран конфиг: ", "Не удалось загрузить картинку: ",
}
local PREFIX_DICT = {
	["Открыто меню: "] = { en = "Opened menu: ", uk = "Відкрито меню: ", pl = "Otwarto menu: " },
	["Сначала сохрани конфиг: "] = { en = "Save the config first: ", uk = "Спочатку збережи конфіг: ", pl = "Najpierw zapisz konfigurację: " },
	["Автозагрузка: "] = { en = "Autoload: ", uk = "Автозавантаження: ", pl = "Autoładowanie: " },
	["Сохранено: "] = { en = "Saved: ", uk = "Збережено: ", pl = "Zapisano: " },
	["Конфиг не найден: "] = { en = "Config not found: ", uk = "Конфіг не знайдено: ", pl = "Nie znaleziono konfiguracji: " },
	["Ошибка JSON: "] = { en = "JSON error: ", uk = "Помилка JSON: ", pl = "Błąd JSON: " },
	["Загружено: "] = { en = "Loaded: ", uk = "Завантажено: ", pl = "Wczytano: " },
	["Тема сохранена: "] = { en = "Theme saved: ", uk = "Тему збережено: ", pl = "Zapisano motyw: " },
	["Тема загружена: "] = { en = "Theme loaded: ", uk = "Тему завантажено: ", pl = "Wczytano motyw: " },
	["Тема не найдена: "] = { en = "Theme not found: ", uk = "Тему не знайдено: ", pl = "Nie znaleziono motywu: " },
	["Ошибка JSON темы: "] = { en = "Theme JSON error: ", uk = "Помилка JSON теми: ", pl = "Błąd JSON motywu: " },
	["Выбрана тема: "] = { en = "Theme selected: ", uk = "Обрано тему: ", pl = "Wybrano motyw: " },
	["Выбран конфиг: "] = { en = "Config selected: ", uk = "Обрано конфіг: ", pl = "Wybrano konfigurację: " },
	["Не удалось загрузить картинку: "] = { en = "Failed to load image: ", uk = "Не вдалося завантажити картинку: ", pl = "Nie udało się wczytać obrazu: " },
}

-- Тексты с числами
local LANG_PATTERNS = {
	{
		match = { ru = "^Картинка загружена через EditableImage %((%d+)x(%d+)%)$", en = "^Image loaded via EditableImage %((%d+)x(%d+)%)$", uk = "^Картинку завантажено через EditableImage %((%d+)x(%d+)%)$", pl = "^Obraz wczytany przez EditableImage %((%d+)x(%d+)%)$" },
		fmt = { ru = "Картинка загружена через EditableImage (%sx%s)", en = "Image loaded via EditableImage (%sx%s)", uk = "Картинку завантажено через EditableImage (%sx%s)", pl = "Obraz wczytany przez EditableImage (%sx%s)" },
	},
	{
		match = { ru = "^([%d%.]+) с$", en = "^([%d%.]+) s$", uk = "^([%d%.]+) с$", pl = "^([%d%.]+) s$" },
		fmt = { ru = "%s с", en = "%s s", uk = "%s с", pl = "%s s" },
	},
}

local REVERSE_DICT = {}
for key, tr in pairs(LANG_DICT) do
	REVERSE_DICT[key] = key
	for _, v in pairs(tr) do REVERSE_DICT[v] = REVERSE_DICT[v] or key end
end
local REVERSE_PREFIX = {}
for key, tr in pairs(PREFIX_DICT) do
	REVERSE_PREFIX[key] = key
	for _, v in pairs(tr) do REVERSE_PREFIX[v] = key end
end

local function trKey(key)
	if currentLang == "ru" then return key end
	local tr = LANG_DICT[key]
	return tr and tr[currentLang] or key
end

local function translateText(t)
	if type(t) ~= "string" or t == "" then return nil end
	local key = REVERSE_DICT[t]
	if key then return trKey(key) end
	for prefix, rkey in pairs(REVERSE_PREFIX) do
		if t:sub(1, #prefix) == prefix then
			local p = currentLang == "ru" and rkey or (PREFIX_DICT[rkey][currentLang] or rkey)
			return p .. t:sub(#prefix + 1)
		end
	end
	for _, entry in ipairs(LANG_PATTERNS) do
		for _, pat in pairs(entry.match) do
			local caps = { t:match(pat) }
			if #caps > 0 then
				return entry.fmt[currentLang]:format(table.unpack(caps))
			end
		end
	end
	return nil
end

local L = function(s) return translateText(s) or s end

local langBusy = setmetatable({}, { __mode = "k" })
local function translateObject(obj)
	if langBusy[obj] then return end
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then return end
	langBusy[obj] = true
	if not obj:IsA("TextBox") or not obj:IsFocused() then
		local t = translateText(obj.Text)
		if t and t ~= obj.Text then obj.Text = t end
	end
	if obj:IsA("TextBox") then
		local p = translateText(obj.PlaceholderText)
		if p and p ~= obj.PlaceholderText then obj.PlaceholderText = p end
	end
	langBusy[obj] = nil
end

local function hookTranslation(obj)
	if not (obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")) then return end
	translateObject(obj)
	obj:GetPropertyChangedSignal("Text"):Connect(function() translateObject(obj) end)
	if obj:IsA("TextBox") then
		obj:GetPropertyChangedSignal("PlaceholderText"):Connect(function() translateObject(obj) end)
	end
end

local function translateAll()
	for _, d in ipairs(gui:GetDescendants()) do
		pcall(translateObject, d)
	end
end

local function setLanguage(code, save)
	local valid = false
	for _, l in ipairs(LANGS) do if l.code == code then valid = true end end
	if not valid then code = "ru" end
	currentLang = code
	translateAll()
	if save and type(writefile) == "function" then pcall(writefile, LANGUAGE_FILE, code) end
end

do
	if type(readfile) == "function" and type(isfile) == "function" and isfile(LANGUAGE_FILE) then
		local ok, code = pcall(readfile, LANGUAGE_FILE)
		if ok and type(code) == "string" then
			currentLang = code:match("^%s*(%a+)%s*$") or "ru"
		end
	end
end

---------------------------------------------------------------------
-- ЛЕВАЯ ПАНЕЛЬ
---------------------------------------------------------------------
local rail = make("Frame", {
	Position = UDim2.fromOffset(10, 10),
	Size = UDim2.new(0, 56, 1, -20),
	BackgroundTransparency = 1,
}, main)

local logoHolder = make("Frame", {
	Size = UDim2.fromOffset(56, 44),
	Position = UDim2.fromOffset(0, 6),
	BackgroundTransparency = 1,
}, rail)
local logo = drawLogo(logoHolder, 40)

local railButtons, railIcons = {}, {}

local function railButton(kind, props)
	local b = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = THEME.ActiveBg,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
	}, rail)
	for k, v in pairs(props) do b[k] = v end
	corner(b, 11)
	local icon = drawIcon(kind, b, 0.74)
	return b, icon
end

---------------------------------------------------------------------
-- ШАПКА
---------------------------------------------------------------------
local title = make("TextLabel", {
	Position = UDim2.fromOffset(82, 12),
	Size = UDim2.fromOffset(180, 32),
	BackgroundTransparency = 1,
	Text = "Combat",
	TextColor3 = THEME.Text,
	TextSize = 20,
	Font = THEME.FontMedium,
	TextXAlignment = Enum.TextXAlignment.Left,
}, main)

local guiBrand = make("TextLabel", {
	Position = UDim2.fromOffset(82, 36),
	Size = UDim2.fromOffset(180, 14),
	BackgroundTransparency = 1,
	Text = "XENON GUI",
	TextColor3 = THEME.Accent,
	TextSize = 10,
	Font = THEME.FontMedium,
	TextXAlignment = Enum.TextXAlignment.Left,
}, main)

local searchHolder = make("Frame", {
	Position = UDim2.fromOffset(278, 12),
	Size = UDim2.fromOffset(160, 26),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
}, main)
corner(searchHolder, 8)

local searchIconHolder = make("Frame", {
	Position = UDim2.fromOffset(4, 0),
	Size = UDim2.fromOffset(22, 26),
	BackgroundTransparency = 1,
}, searchHolder)
drawIcon("search", searchIconHolder, 0.5)

local searchBox = make("TextBox", {
	Position = UDim2.fromOffset(26, 0),
	Size = UDim2.new(1, -32, 1, 0),
	BackgroundTransparency = 1,
	PlaceholderText = "Поиск",
	PlaceholderColor3 = THEME.TextDim,
	Text = "",
	TextColor3 = THEME.Text,
	TextSize = 13,
	Font = THEME.Font,
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
}, searchHolder)

local avatar = make("ImageLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 10),
	Size = UDim2.fromOffset(30, 30),
	BackgroundColor3 = THEME.Panel,
	Image = "",
}, main)
corner(avatar, 15)
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
	end)
	if ok then avatar.Image = img end
end)

-- УКРАШЕНИЯ АВАТАРКИ В СТИЛЕ DISCORD (клик по аватарке)
-- Рамки рисуются из UI-элементов, без внешних картинок,
-- поэтому работают в любом executor.
local avatarDecoration = "none"
local avatarStatus = "online"
local decoHolder = nil

local DECORATIONS = {
	{ id = "none",    name = "Нет" },
	{ id = "neon",    name = "Неон" },
	{ id = "rainbow", name = "Радуга" },
	{ id = "gold",    name = "Золото" },
	{ id = "gems",    name = "Кристаллы" },
	{ id = "fire",    name = "Огонь" },
	{ id = "ice",     name = "Лёд" },
	{ id = "galaxy",  name = "Галактика" },
}

local STATUSES = {
	{ id = "online",    color = Color3.fromRGB(35, 165, 90) },
	{ id = "idle",      color = Color3.fromRGB(240, 178, 50) },
	{ id = "dnd",       color = Color3.fromRGB(242, 63, 67) },
	{ id = "invisible", color = Color3.fromRGB(128, 132, 142) },
}

local function seq(...)
	local colors = { ... }
	local kps = {}
	for i, c in ipairs(colors) do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), c))
	end
	return ColorSequence.new(kps)
end

local function decoGradient(id)
	if id == "neon" then return seq(THEME.Accent, Color3.fromRGB(255, 255, 255), THEME.Accent), 90
	elseif id == "rainbow" then
		return seq(Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 200, 60), Color3.fromRGB(80, 230, 120),
			Color3.fromRGB(70, 170, 255), Color3.fromRGB(190, 90, 255), Color3.fromRGB(255, 70, 70)), 180
	elseif id == "gold" then return seq(Color3.fromRGB(255, 236, 150), Color3.fromRGB(196, 140, 40), Color3.fromRGB(255, 220, 110)), 60
	elseif id == "gems" then return seq(Color3.fromRGB(150, 90, 255), Color3.fromRGB(235, 200, 255), Color3.fromRGB(110, 60, 220)), 90
	elseif id == "fire" then return seq(Color3.fromRGB(255, 230, 80), Color3.fromRGB(255, 120, 30), Color3.fromRGB(220, 30, 30)), 200
	elseif id == "ice" then return seq(Color3.fromRGB(230, 250, 255), Color3.fromRGB(110, 200, 255), Color3.fromRGB(60, 120, 230)), 70
	elseif id == "galaxy" then return seq(Color3.fromRGB(30, 20, 90), Color3.fromRGB(200, 80, 255), Color3.fromRGB(60, 200, 255), Color3.fromRGB(30, 20, 90)), 120
	end
end

-- Рисует рамку внутри parent (квадрат), avatarFrac = доля аватарки в рамке.
local function buildDecoration(id, parent, baseZ)
	local root = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.45, 1.45),
		BackgroundTransparency = 1,
		ZIndex = baseZ,
	}, parent)
	if id == "none" then return root end

	local colors, speed = decoGradient(id)

	-- основное кольцо
	local ring = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.8),
		BackgroundTransparency = 1,
		ZIndex = baseZ,
	}, root)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
	local stroke = make("UIStroke", { Thickness = 2.5, Color = Color3.new(1, 1, 1) }, ring)
	local grad = make("UIGradient", { Color = colors }, stroke)

	-- мягкое свечение
	local glow = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.92, 0.92),
		BackgroundTransparency = 1,
		ZIndex = baseZ,
	}, root)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, glow)
	local glowStroke = make("UIStroke", { Thickness = 2, Transparency = 0.6, Color = Color3.new(1, 1, 1) }, glow)
	local glowGrad = make("UIGradient", { Color = colors }, glowStroke)

	-- акценты по кругу
	local accents = {}
	local function accent(angle, size, shape)
		local rad = math.rad(angle)
		local a = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5 + math.cos(rad) * 0.42, 0.5 + math.sin(rad) * 0.42),
			Size = UDim2.fromScale(size, size),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Rotation = shape == "diamond" and 45 or 0,
			ZIndex = baseZ + 1,
		}, root)
		if shape == "dot" then make("UICorner", { CornerRadius = UDim.new(1, 0) }, a)
		else corner(a, 2) end
		make("UIGradient", { Color = colors, Rotation = 45 }, a)
		table.insert(accents, a)
		return a
	end

	if id == "gems" then
		accent(-90, 0.16, "diamond"); accent(90, 0.2, "diamond")
		accent(0, 0.1, "diamond"); accent(180, 0.1, "diamond")
	elseif id == "gold" then
		accent(-90, 0.14, "diamond"); accent(-45, 0.07, "dot"); accent(-135, 0.07, "dot")
	elseif id == "fire" then
		for i = 0, 5 do accent(-90 + i * 60, 0.08, "dot") end
	elseif id == "ice" then
		accent(-90, 0.12, "diamond"); accent(30, 0.08, "diamond"); accent(150, 0.08, "diamond")
	elseif id == "galaxy" then
		for i = 0, 7 do accent(i * 45, i % 2 == 0 and 0.07 or 0.04, "dot") end
	elseif id == "neon" then
		accent(-90, 0.07, "dot"); accent(90, 0.07, "dot")
	end

	-- анимация: вращение градиента и мерцание акцентов
	task.spawn(function()
		local t = 0
		while root.Parent do
			local dt = task.wait()
			t += dt
			grad.Rotation = (grad.Rotation + speed * dt) % 360
			glowGrad.Rotation = (glowGrad.Rotation - speed * 0.6 * dt) % 360
			glowStroke.Transparency = 0.55 + math.sin(t * 2.5) * 0.2
			for i, a in ipairs(accents) do
				a.BackgroundTransparency = 0.15 + (math.sin(t * 3 + i) + 1) * 0.15
			end
		end
	end)
	return root
end

local function statusColor(id)
	for _, s in ipairs(STATUSES) do if s.id == id then return s.color end end
	return STATUSES[1].color
end

local statusDot = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.86, 0.86),
	Size = UDim2.fromOffset(11, 11),
	BackgroundColor3 = statusColor(avatarStatus),
	BorderSizePixel = 0,
	ZIndex = 8,
}, avatar)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, statusDot)
make("UIStroke", { Thickness = 2, Color = THEME.Background }, statusDot)

local function setAvatarStatus(id)
	avatarStatus = id
	tween(statusDot, { BackgroundColor3 = statusColor(id) })
end

local function setAvatarDecoration(id)
	local valid = false
	for _, d in ipairs(DECORATIONS) do if d.id == id then valid = true end end
	avatarDecoration = valid and id or "none"
	if decoHolder then decoHolder:Destroy() end
	decoHolder = buildDecoration(avatarDecoration, avatar, 6)
end
setAvatarDecoration("none")

local avatarButton = make("TextButton", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	ZIndex = 9,
}, avatar)

-- Окно выбора
local COLS, CELL, GAP = 4, 46, 6
local pickerW = COLS * CELL + (COLS - 1) * GAP + 20
local decoPicker = make("Frame", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 48),
	Size = UDim2.fromOffset(pickerW, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = THEME.Panel,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 50,
}, main)
corner(decoPicker, 10)
make("UIStroke", { Thickness = 1, Color = THEME.Hover }, decoPicker)
make("UIPadding", {
	PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10),
	PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
}, decoPicker)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, decoPicker)

local function pickerTitle(text, order)
	make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 14),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = THEME.TextDim,
		TextSize = 11,
		Font = THEME.FontMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 51,
	}, decoPicker)
end

pickerTitle("Украшение аватарки", 1)
local decoGrid = make("Frame", {
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	ZIndex = 51,
}, decoPicker)
make("UIGridLayout", {
	CellSize = UDim2.fromOffset(CELL, CELL),
	CellPadding = UDim2.fromOffset(GAP, GAP),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, decoGrid)

local decoCells = {}
local function refreshDecoCells()
	for id, cell in pairs(decoCells) do
		local stroke = cell:FindFirstChild("SelStroke")
		if stroke then stroke.Transparency = id == avatarDecoration and 0 or 1 end
	end
end

for i, d in ipairs(DECORATIONS) do
	local cell = make("TextButton", {
		LayoutOrder = i,
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.2,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 51,
	}, decoGrid)
	corner(cell, 10)
	make("UIStroke", { Name = "SelStroke", Thickness = 1.5, Color = THEME.Accent, Transparency = 1 }, cell)
	decoCells[d.id] = cell

	-- мини-превью: аватарка + рамка
	local preview = make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = THEME.Panel,
		Image = "",
		ZIndex = 52,
	}, cell)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, preview)
	task.spawn(function()
		repeat task.wait(0.2) until avatar.Image ~= "" or not cell.Parent
		preview.Image = avatar.Image
	end)
	if d.id == "none" then
		make("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 53,
		}, preview)
	else
		buildDecoration(d.id, preview, 53)
	end

	cell.MouseEnter:Connect(function() tween(cell, { BackgroundTransparency = 0 }) end)
	cell.MouseLeave:Connect(function() tween(cell, { BackgroundTransparency = 0.2 }) end)
	cell.MouseButton1Click:Connect(function()
		setAvatarDecoration(d.id)
		refreshDecoCells()
	end)
end

pickerTitle("Статус", 3)
local statusRow = make("Frame", {
	LayoutOrder = 4,
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 1,
	ZIndex = 51,
}, decoPicker)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 8),
	VerticalAlignment = Enum.VerticalAlignment.Center,
}, statusRow)
for _, st in ipairs(STATUSES) do
	local b = make("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.2,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 51,
	}, statusRow)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
	local dot = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = st.color,
		BorderSizePixel = 0,
		ZIndex = 52,
	}, b)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	b.MouseButton1Click:Connect(function() setAvatarStatus(st.id) end)
end

local function setPickerOpen(open)
	if open then
		refreshDecoCells()
		decoPicker.Visible = true
		local scale = decoPicker:FindFirstChildOfClass("UIScale") or make("UIScale", { Scale = 0.9 }, decoPicker)
		scale.Scale = 0.9
		tween(scale, { Scale = 1 }, 0.15)
	else
		decoPicker.Visible = false
	end
end

avatarButton.MouseButton1Click:Connect(function()
	setPickerOpen(not decoPicker.Visible)
end)

make("TextLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -52, 0, 13),
	Size = UDim2.fromOffset(180, 24),
	BackgroundTransparency = 1,
	Text = string.upper(player.DisplayName),
	TextColor3 = THEME.TextDim,
	TextSize = 12,
	Font = THEME.Font,
	TextXAlignment = Enum.TextXAlignment.Right,
}, main)

---------------------------------------------------------------------
-- СПИСОК МОДУЛЕЙ / КАРТОЧКИ / СТРАНИЦА НАСТРОЕК
---------------------------------------------------------------------
local list = make("ScrollingFrame", {
	Position = UDim2.fromOffset(76, 52),
	Size = UDim2.new(0, 186, 1, -64),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	ScrollBarImageColor3 = THEME.Accent,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, main)
make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)

local content = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 135, 0.5, 0),
	Size = UDim2.fromOffset(380, 220),
	BackgroundTransparency = 1,
}, main)

make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	Text = "Доступные меню",
	TextColor3 = THEME.Text,
	TextSize = 17,
	Font = THEME.Font,
}, content)

local grid = make("Frame", {
	Position = UDim2.fromOffset(0, 40),
	Size = UDim2.new(1, 0, 1, -40),
	BackgroundTransparency = 1,
}, content)
make("UIGridLayout", {
	CellSize = UDim2.new(0.5, -5, 0, 36),
	CellPadding = UDim2.fromOffset(10, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, grid)

local settingsPage = make("ScrollingFrame", {
	Position = UDim2.fromOffset(76, 52),
	Size = UDim2.new(1, -92, 1, -64),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 0,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	Visible = false,
}, main)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, settingsPage)

---------------------------------------------------------------------
-- ЛОГИКА МЕНЮ
---------------------------------------------------------------------
local function isEnabled(cat, m)
	return enabled[cat.name] and enabled[cat.name][m.name] or false
end

local function setEnabled(cat, m, value)
	enabled[cat.name] = enabled[cat.name] or {}
	enabled[cat.name][m.name] = value
	if m.callback then task.spawn(m.callback, value) end
end

local function restyleAll()
	local cat = CATEGORIES[currentCategory]
	for _, e in ipairs(entries) do
		local sel = selectedModule == e.mod.name
		local on = isEnabled(cat, e.mod)
		tween(e.btn, {
			BackgroundTransparency = sel and 0.25 or 1,
			TextColor3 = on and THEME.Accent or (sel and THEME.Text or THEME.TextDim),
		})
	end
end

local function buildMenus(cat)
	for _, c in ipairs(grid:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	for i, info in ipairs(cat.menus) do
		local card = make("TextButton", {
			LayoutOrder = i,
			BackgroundColor3 = THEME.Panel,
			BackgroundTransparency = 0.35,
			AutoButtonColor = false,
			Text = info[1],
			TextColor3 = THEME.TextDim,
			TextSize = 13,
			Font = THEME.Font,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, grid)
		corner(card, 8)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12) }, card)

		local iconHolder = make("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -4, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			BackgroundTransparency = 1,
		}, card)
		drawIcon(info[2], iconHolder, 0.55)

		card.MouseEnter:Connect(function()
			tween(card, { BackgroundTransparency = 0.05, TextColor3 = THEME.Text })
		end)
		card.MouseLeave:Connect(function()
			tween(card, { BackgroundTransparency = 0.35, TextColor3 = THEME.TextDim })
		end)
		card.MouseButton1Click:Connect(function()
			if uiLocked then return end
			print("Открыто меню:", info[1]) -- сюда своё действие
		end)
	end
end

local function buildModules()
	local cat = CATEGORIES[currentCategory]
	local query = string.lower(searchBox.Text)

	for _, c in ipairs(list:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	entries = {}

	for i, m in ipairs(cat.modules) do
		if query == "" or string.find(string.lower(m.name), query, 1, true) then
			local btn = make("TextButton", {
				LayoutOrder = i,
				Size = UDim2.new(1, -4, 0, 32),
				BackgroundColor3 = THEME.Hover,
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = m.name,
				TextColor3 = THEME.TextDim,
				TextSize = 14,
				Font = THEME.Font,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, list)
			corner(btn, 8)
			make("UIPadding", { PaddingLeft = UDim.new(0, 10) }, btn)

			btn.MouseEnter:Connect(function()
				if selectedModule ~= m.name then tween(btn, { BackgroundTransparency = 0.5 }) end
			end)
			btn.MouseLeave:Connect(function()
				if selectedModule ~= m.name then tween(btn, { BackgroundTransparency = 1 }) end
			end)
			btn.MouseButton1Click:Connect(function()
				if uiLocked then return end
				selectedModule = m.name
				setEnabled(cat, m, not isEnabled(cat, m))
				restyleAll()
			end)

			table.insert(entries, { btn = btn, mod = m })
		end
	end
	restyleAll()
end

local gearButton, gearIcon

local function refreshRail()
	for i, b in ipairs(railButtons) do
		local active = (not settingsOpen) and i == currentCategory
		tween(b, { BackgroundTransparency = active and 0.1 or 1 })
		recolor(railIcons[i], active and THEME.Accent or THEME.TextDim, true)
	end
	if gearButton then
		tween(gearButton, { BackgroundTransparency = settingsOpen and 0.1 or 0.5 })
		recolor(gearIcon, settingsOpen and THEME.Accent or THEME.TextDim, true)
	end
end

local closeDropdown = function() end -- переопределяется ниже, когда создан список

local function showSettings(on)
	closeDropdown()
	settingsOpen = on
	settingsPage.Visible = on
	list.Visible = not on
	content.Visible = not on
	searchHolder.Visible = not on
	if on then
		title.Text = "Настройки"
		settingsPage.CanvasPosition = Vector2.new(0, 0)
	end
	refreshRail()
end

local switchToken = 0
local function selectCategory(index, instant)
	local wasSettings = settingsOpen
	if settingsOpen then showSettings(false) end
	if index == currentCategory and not instant and not wasSettings then return end
	currentCategory = index
	selectedModule = nil
	title.Text = CATEGORIES[index].name
	refreshRail()

	switchToken += 1
	local my = switchToken
	local function rebuild()
		list.CanvasPosition = Vector2.new(0, 0)
		buildModules()
		buildMenus(CATEGORIES[index])
	end
	if instant then rebuild() return end

	-- как в референсе: старый список тускнеет, новый плавно проявляется
	for _, e in ipairs(entries) do tween(e.btn, { TextTransparency = 0.75 }, 0.1) end
	task.delay(0.1, function()
		if my ~= switchToken then return end
		rebuild()
		for _, e in ipairs(entries) do
			e.btn.TextTransparency = 0.75
			tween(e.btn, { TextTransparency = 0 }, 0.18)
		end
	end)
end

-- кнопки вкладок под логотипом, как в референсе
for i, cat in ipairs(CATEGORIES) do
	local b, icon = railButton(cat.icon, { Position = UDim2.new(0.5, 0, 0, 72 + (i - 1) * 42) })
	b.MouseEnter:Connect(function()
		if settingsOpen or i ~= currentCategory then tween(b, { BackgroundTransparency = 0.6 }) end
	end)
	b.MouseLeave:Connect(function()
		if settingsOpen or i ~= currentCategory then tween(b, { BackgroundTransparency = 1 }) end
	end)
	b.MouseButton1Click:Connect(function()
		if uiLocked then return end
		selectCategory(i)
	end)
	railButtons[i], railIcons[i] = b, icon
end

-- шестерёнка внизу: настройки самого GUI
gearButton, gearIcon = railButton("gear", {
	Position = UDim2.new(0.5, 0, 1, -24),
	BackgroundColor3 = THEME.Panel,
	BackgroundTransparency = 0.5,
})
gearButton.MouseEnter:Connect(function()
	if not settingsOpen then tween(gearButton, { BackgroundTransparency = 0.2 }) end
end)
gearButton.MouseLeave:Connect(function()
	if not settingsOpen then tween(gearButton, { BackgroundTransparency = 0.5 }) end
end)
gearButton.MouseButton1Click:Connect(function()
	if uiLocked then return end
	if settingsOpen then
		selectCategory(currentCategory, true)
	else
		showSettings(true)
	end
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(buildModules)

---------------------------------------------------------------------
-- СТРАНИЦА НАСТРОЕК GUI
---------------------------------------------------------------------
local accentHooks = {}
local function onAccent(fn) table.insert(accentHooks, fn) end

-- ПАЛИТРА: меняет цвет сразу во всём GUI.
-- Ищем все элементы, у которых стоит старый цвет темы, и ставим новый.
-- Элементы с атрибутом NoTheme (образцы цветов, пипетка, картинка фона) не трогаются.
local DEFAULT_THEME = {}
local THEME_KEYS = {
	{ key = "Accent",     name = "Акцент" },
	{ key = "Background", name = "Фон окна" },
	{ key = "Panel",      name = "Панели и карточки" },
	{ key = "Hover",      name = "Наведение" },
	{ key = "ActiveBg",   name = "Активная вкладка" },
	{ key = "Text",       name = "Текст" },
	{ key = "TextDim",    name = "Доп. текст и иконки" },
}
for _, t in ipairs(THEME_KEYS) do DEFAULT_THEME[t.key] = THEME[t.key] end

local function sameColor(a, b)
	return math.abs(a.R - b.R) < 0.002 and math.abs(a.G - b.G) < 0.002 and math.abs(a.B - b.B) < 0.002
end

-- если новый цвет совпал с цветом другого ключа, чуть сдвигаем его, иначе их потом не различить
local function uniqueColor(key, c)
	for _ = 1, 8 do
		local clash = false
		for _, t in ipairs(THEME_KEYS) do
			if t.key ~= key and sameColor(THEME[t.key], c) then clash = true end
		end
		if not clash then return c end
		local r, g, b = math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)
		c = Color3.fromRGB(r, g, b < 255 and b + 1 or b - 1)
	end
	return c
end

local function swapColor(d, prop, old, new)
	if sameColor(d[prop], old) then d[prop] = new end
end

local function setThemeColor(key, c)
	c = uniqueColor(key, c)
	local old = THEME[key]
	if sameColor(old, c) then return end
	THEME[key] = c
	for _, d in ipairs(gui:GetDescendants()) do
		if not d:GetAttribute("NoTheme") then
			if d:IsA("UIStroke") then
				swapColor(d, "Color", old, c)
			elseif d:IsA("GuiObject") then
				swapColor(d, "BackgroundColor3", old, c)
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					swapColor(d, "TextColor3", old, c)
				end
				if d:IsA("TextBox") then swapColor(d, "PlaceholderColor3", old, c) end
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then swapColor(d, "ImageColor3", old, c) end
				if d:IsA("ScrollingFrame") then swapColor(d, "ScrollBarImageColor3", old, c) end
			end
		end
	end
	for _, fn in ipairs(accentHooks) do fn() end
	refreshRail()
	restyleAll()
end

local function setAccent(c)
	setThemeColor("Accent", c)
end

-- ШРИФТ всего GUI
local FONTS = {
	{ name = "Gotham",     r = Enum.Font.Gotham,     m = Enum.Font.GothamMedium },
	{ name = "SourceSans", r = Enum.Font.SourceSans, m = Enum.Font.SourceSansSemibold },
	{ name = "Arial",      r = Enum.Font.Arial,      m = Enum.Font.ArialBold },
	{ name = "Ubuntu",     r = Enum.Font.Ubuntu,     m = Enum.Font.Ubuntu },
}
local function setFont(name)
	for _, f in ipairs(FONTS) do
		if f.name == name then
			CONFIG.FontName = name
			THEME.Font, THEME.FontMedium = f.r, f.m
			for _, d in ipairs(gui:GetDescendants()) do
				local role = d:GetAttribute("FontRole")
				if role == "r" then d.Font = f.r elseif role == "m" then d.Font = f.m end
			end
			return
		end
	end
end

-- КАРТИНКИ ПО ID
-- Roblox НЕ умеет грузить картинки по ссылке из интернета (imgur, discord и т.п.).
-- Принимаем: 123456 / rbxassetid://123456 / ссылку на Roblox (create.roblox.com/... или roblox.com/library/...).
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")

local function parseImageId(text)
	text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return "" end
	if text:match("^rbxassetid://%d+$") or text:match("^rbxthumb://") or text:match("^rbxasset://") then
		return text
	end
	if text:match("^%d+$") then return "rbxassetid://" .. text end
	if text:lower():match("roblox%.com") then
		local id = text:match("/(%d+)")
		if id then return "rbxassetid://" .. id end
	end
	if text:match("^https?://") then
		return text -- ссылка из интернета: качает сервер, декодирует клиент (см. ниже)
	end
	return nil, "Вставь Roblox ID или ссылку вида https://.../картинка.jpg"
end

-- грузим картинку; если это ID декали, а не картинки, пробуем через превью ассета
local function loadImage(label, content, onDone)
	label.Image = content
	if content == "" then if onDone then onDone(true) end return end
	task.spawn(function()
		local status
		pcall(function()
			ContentProvider:PreloadAsync({ label }, function(_, st) status = st end)
		end)
		if status == Enum.AssetFetchStatus.Success then
			if onDone then onDone(true) end
			return
		end
		local id = content:match("^rbxassetid://(%d+)$")
		if id then
			label.Image = "rbxthumb://type=Asset&id=" .. id .. "&w=420&h=420"
			if onDone then onDone(true, "Загружено как декаль (превью 420x420)") end
		else
			if onDone then onDone(false, "Не удалось загрузить картинку") end
		end
	end)
end

---------------------------------------------------------------------
-- КАРТИНКА ПО ССЫЛКЕ (.jpg)
-- В executor-режиме ссылка скачивается напрямую через game:HttpGet,
-- сохраняется через writefile и подключается к ImageLabel через
-- getcustomasset или getsynasset.
---------------------------------------------------------------------
local B64CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64MAP = {}
for i = 1, 64 do B64MAP[string.byte(B64CHARS, i)] = i - 1 end

local function base64ToBuffer(str)
	str = str:gsub("[^%w%+/]", "")
	local n = #str
	local outLen = math.floor(n * 3 / 4)
	local buf = buffer.create(math.max(outLen, 1))
	local o = 0
	for i = 1, n, 4 do
		local a = B64MAP[string.byte(str, i)] or 0
		local b = B64MAP[string.byte(str, i + 1)] or 0
		local c = B64MAP[string.byte(str, i + 2)] or 0
		local d = B64MAP[string.byte(str, i + 3)] or 0
		local v = a * 262144 + b * 4096 + c * 64 + d
		if o < outLen then buffer.writeu8(buf, o, bit32.rshift(v, 16)); o += 1 end
		if o < outLen then buffer.writeu8(buf, o, bit32.band(bit32.rshift(v, 8), 255)); o += 1 end
		if o < outLen then buffer.writeu8(buf, o, bit32.band(v, 255)); o += 1 end
	end
	return buf, outLen
end

local JPEG_ZZ = {
	0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5,
	12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28,
	35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
	58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
}
local JPEG_COS = {}
for x = 0, 7 do
	for u = 0, 7 do
		JPEG_COS[x * 8 + u + 1] = (u == 0 and math.sqrt(0.5) or 1) * math.cos((2 * x + 1) * u * math.pi / 16) / 2
	end
end

-- d: buffer с файлом, n: длина. Возвращает W, H, buffer RGBA
local function decodeJpeg(d, n)
	local function u8(p) return buffer.readu8(d, p) end
	local function u16(p) return buffer.readu8(d, p) * 256 + buffer.readu8(d, p + 1) end
	if n < 4 or u8(0) ~= 0xFF or u8(1) ~= 0xD8 then error("это не JPG", 0) end

	local qt, ht = {}, {}
	local comps, W, H, hmax, vmax, mcux, mcuy
	local restart = 0
	local blk = table.create(64, 0)
	local tmp = table.create(64, 0)

	local function scan(start, sc)
		local p = start
		local bits, nb = 0, 0
		local function bit()
			if nb == 0 then
				local b = 0
				if p < n then
					b = u8(p)
					if b == 0xFF then
						local b2 = (p + 1 < n) and u8(p + 1) or 0
						if b2 == 0 then p += 2 else b = 0 end -- 0xFF00 = байт 0xFF; иначе маркер - отдаём нули
					else
						p += 1
					end
				end
				bits, nb = b, 8
			end
			nb -= 1
			return bit32.band(bit32.rshift(bits, nb), 1)
		end
		local function receive(cnt)
			local v = 0
			for _ = 1, cnt do v = v * 2 + bit() end
			return v
		end
		local function extend(v, cnt)
			if v < bit32.lshift(1, cnt - 1) then return v - bit32.lshift(1, cnt) + 1 end
			return v
		end
		local function huff(t)
			local code = 0
			for l = 1, 16 do
				code = code * 2 + bit()
				local sym = t[l * 65536 + code]
				if sym then return sym end
			end
			error("битый JPG", 0)
		end

		local pred = {}
		for _, c in ipairs(sc) do pred[c.id] = 0 end

		local function block(c, bx, by)
			local q = qt[c.tq]
			for i = 1, 64 do blk[i] = 0 end
			local t = huff(ht[c.td])
			if t > 0 then pred[c.id] += extend(receive(t), t) end
			blk[1] = pred[c.id] * q[1]
			local ac = ht[16 + c.ta]
			local k = 1
			while k < 64 do
				local rs = huff(ac)
				local r, cnt = bit32.rshift(rs, 4), bit32.band(rs, 15)
				if cnt == 0 then
					if r ~= 15 then break end
					k += 16
				else
					k += r
					if k > 63 then break end
					blk[JPEG_ZZ[k + 1] + 1] = extend(receive(cnt), cnt) * q[k + 1]
					k += 1
				end
			end
			-- обратное DCT: строки, потом столбцы
			for y = 0, 7 do
				local row = y * 8
				for x = 0, 7 do
					local cx = x * 8
					local a = 0
					for u = 0, 7 do a += JPEG_COS[cx + u + 1] * blk[row + u + 1] end
					tmp[row + x + 1] = a
				end
			end
			local plane, pw = c.plane, c.pw
			local base = by * 8 * pw + bx * 8
			for x = 0, 7 do
				for y = 0, 7 do
					local cy = y * 8
					local a = 0
					for v = 0, 7 do a += JPEG_COS[cy + v + 1] * tmp[v * 8 + x + 1] end
					buffer.writeu8(plane, base + y * pw + x, math.clamp(math.floor(a + 128.5), 0, 255))
				end
			end
		end

		local single = #sc == 1
		local bw, total
		if single then
			local c = sc[1]
			bw = math.ceil(math.ceil(W * c.h / hmax) / 8)
			total = bw * math.ceil(math.ceil(H * c.v / vmax) / 8)
		else
			total = mcux * mcuy
		end
		for i = 0, total - 1 do
			if restart > 0 and i > 0 and i % restart == 0 then
				nb = 0
				while p + 1 < n and not (u8(p) == 0xFF and u8(p + 1) >= 0xD0 and u8(p + 1) <= 0xD7) do p += 1 end
				p += 2
				for id in pairs(pred) do pred[id] = 0 end
			end
			if single then
				block(sc[1], i % bw, i // bw)
			else
				local mx, my = i % mcux, i // mcux
				for _, c in ipairs(sc) do
					for v = 0, c.v - 1 do
						for h = 0, c.h - 1 do
							block(c, mx * c.h + h, my * c.v + v)
						end
					end
				end
			end
			if i % 32 == 31 then task.wait() end -- не фризим игру
		end
		while p + 1 < n and not (u8(p) == 0xFF and u8(p + 1) ~= 0 and not (u8(p + 1) >= 0xD0 and u8(p + 1) <= 0xD7)) do
			p += 1
		end
		return p
	end

	local pos = 2
	while pos < n do
		while pos < n and u8(pos) ~= 0xFF do pos += 1 end
		while pos < n and u8(pos) == 0xFF do pos += 1 end
		if pos >= n then break end
		local m = u8(pos)
		pos += 1
		if m == 0xD9 then break end
		if not (m == 0xD8 or m == 0x01 or (m >= 0xD0 and m <= 0xD7)) then
			local L = u16(pos)
			local s, e = pos + 2, pos + L
			local nextPos = e
			if m == 0xDB then
				local p = s
				while p < e do
					local pq, tq = bit32.rshift(u8(p), 4), bit32.band(u8(p), 15)
					p += 1
					local t = table.create(64, 0)
					for k = 1, 64 do
						if pq ~= 0 then t[k] = u16(p); p += 2 else t[k] = u8(p); p += 1 end
					end
					qt[tq] = t
				end
			elseif m == 0xC4 then
				local p = s
				while p < e do
					local tc, th = bit32.rshift(u8(p), 4), bit32.band(u8(p), 15)
					p += 1
					local counts = {}
					for l = 1, 16 do counts[l] = u8(p + l - 1) end
					p += 16
					local lookup = {}
					local code = 0
					for l = 1, 16 do
						for _ = 1, counts[l] do
							lookup[l * 65536 + code] = u8(p)
							p += 1
							code += 1
						end
						code *= 2
					end
					ht[tc * 16 + th] = lookup
				end
			elseif m == 0xC0 or m == 0xC1 then
				H, W = u16(s + 1), u16(s + 3)
				local nc = u8(s + 5)
				if nc ~= 1 and nc ~= 3 then error("такой JPG не поддерживается (CMYK)", 0) end
				if W > 1024 or H > 1024 then error("картинка больше 1024px", 0) end
				comps, hmax, vmax = {}, 1, 1
				for i = 0, nc - 1 do
					local q = s + 6 + i * 3
					local c = { id = u8(q), h = bit32.rshift(u8(q + 1), 4), v = bit32.band(u8(q + 1), 15), tq = u8(q + 2) }
					hmax, vmax = math.max(hmax, c.h), math.max(vmax, c.v)
					table.insert(comps, c)
				end
				mcux, mcuy = math.ceil(W / (8 * hmax)), math.ceil(H / (8 * vmax))
				for _, c in ipairs(comps) do
					c.pw = mcux * c.h * 8
					c.plane = buffer.create(c.pw * mcuy * c.v * 8)
				end
			elseif m == 0xC2 or m == 0xC3 or (m >= 0xC5 and m <= 0xC7) or (m >= 0xC9 and m <= 0xCB) or (m >= 0xCD and m <= 0xCF) then
				error("прогрессивный JPG не поддерживается", 0)
			elseif m == 0xDD then
				restart = u16(s)
			elseif m == 0xDA then
				if not comps then error("битый JPG", 0) end
				local ns = u8(s)
				local sc = {}
				for i = 0, ns - 1 do
					local cid, t = u8(s + 1 + i * 2), u8(s + 2 + i * 2)
					for _, c in ipairs(comps) do
						if c.id == cid then
							c.td, c.ta = bit32.rshift(t, 4), bit32.band(t, 15)
							table.insert(sc, c)
						end
					end
				end
				nextPos = scan(e, sc)
			end
			pos = nextPos
		end
	end
	if not comps then error("битый JPG", 0) end

	-- YCbCr -> RGB
	local out = buffer.create(W * H * 4)
	local c1, c2, c3 = comps[1], comps[2], comps[3]
	for y = 0, H - 1 do
		local r1 = (y * c1.v // vmax) * c1.pw
		local r2 = c3 and (y * c2.v // vmax) * c2.pw
		local r3 = c3 and (y * c3.v // vmax) * c3.pw
		for x = 0, W - 1 do
			local Y = buffer.readu8(c1.plane, r1 + (x * c1.h // hmax))
			local r, g, b = Y, Y, Y
			if c3 then
				local cb = buffer.readu8(c2.plane, r2 + (x * c2.h // hmax)) - 128
				local cr = buffer.readu8(c3.plane, r3 + (x * c3.h // hmax)) - 128
				r = Y + 1.402 * cr
				g = Y - 0.344136 * cb - 0.714136 * cr
				b = Y + 1.772 * cb
			end
			local o = (y * W + x) * 4
			buffer.writeu8(out, o, math.clamp(math.floor(r + 0.5), 0, 255))
			buffer.writeu8(out, o + 1, math.clamp(math.floor(g + 0.5), 0, 255))
			buffer.writeu8(out, o + 2, math.clamp(math.floor(b + 0.5), 0, 255))
			buffer.writeu8(out, o + 3, 255)
		end
		if y % 48 == 47 then task.wait() end
	end
	return W, H, out
end

local bgEditable = nil
local bgLoadToken = 0

local function clearBgEditable()
	if bgEditable then
		pcall(function() bgEditable:Destroy() end)
		bgEditable = nil
	end
end

local loadedBgFile = nil

local function clearLoadedBgFile()
	if loadedBgFile and type(delfile) == "function" then
		pcall(delfile, loadedBgFile)
	end
	loadedBgFile = nil
end

local function downloadUrl(url)
	local errors = {}
	local requestFunction = request or http_request or (syn and syn.request)

	local function extractBody(response)
		if type(response) ~= "table" then
			return nil
		end

		for _, key in ipairs({ "Body", "body", "ResponseBody", "responseBody", "Data", "data" }) do
			local value = response[key]
			if type(value) == "string" and #value > 0 then
				return value
			end
			if type(value) == "buffer" and buffer and buffer.tostring then
				local ok, result = pcall(buffer.tostring, value)
				if ok and type(result) == "string" and #result > 0 then
					return result
				end
			end
		end
	end

	local function tryUrl(targetUrl)
		-- Сначала используем HTTP API executor, потому что Real может вернуть
		-- пустой результат через game:HttpGet для некоторых внешних файлов.
		if type(requestFunction) == "function" then
			local ok, response = pcall(requestFunction, {
				Url = targetUrl,
				Method = "GET",
				Headers = {
					["User-Agent"] = "Mozilla/5.0",
					["Accept"] = "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
					["Accept-Encoding"] = "identity",
					["Cache-Control"] = "no-cache",
				},
			})

			if ok and type(response) == "table" then
				local statusCode = tonumber(response.StatusCode or response.status_code or response.status)
				local body = extractBody(response)

				if (not statusCode or statusCode < 400) and body then
					return true, body
				end

				local keys = {}
				for key in pairs(response) do
					table.insert(keys, tostring(key))
				end
				table.sort(keys)
				table.insert(errors, "request " .. targetUrl .. ": HTTP " .. tostring(statusCode or "unknown") .. ", body не найден, keys=" .. table.concat(keys, ","))
			elseif not ok then
				table.insert(errors, "request " .. targetUrl .. ": " .. tostring(response))
			end
		end

		local ok, body = pcall(function()
			return game:HttpGet(targetUrl, true)
		end)

		if ok and type(body) == "string" and #body > 0 then
			return true, body
		end

		table.insert(errors, "game:HttpGet " .. targetUrl .. ": " .. tostring(body))
		return false
	end

	local ok, body = tryUrl(url)
	if ok then
		return true, body
	end

	-- Real иногда возвращает статус 200, но не отдаёт тело большой бинарной
	-- картинки. Пробуем получить уменьшенную JPG-версию через wsrv.nl.
	local encodedUrl = HttpService:UrlEncode(url)
	local proxyUrl = "https://wsrv.nl/?url=" .. encodedUrl .. "&w=256&output=jpg&q=65"
	local proxyOk, proxyBody = tryUrl(proxyUrl)
	if proxyOk then
		return true, proxyBody
	end

	return false, table.concat(errors, " | ")
end

-- Загрузка картинки по ссылке для executor (проверено под Real).
-- Real портит бинарные ответы HTTP (байты картинки приходят битыми),
-- поэтому картинку получаем ТЕКСТОМ в Base64 через wsrv.nl (&encoding=base64),
-- а байты восстанавливаем сами.
-- 1) пробуем getcustomasset с корректными байтами;
-- 2) если не вышло, декодируем JPG и рисуем через EditableImage.
-- Прямая загрузка, как в рабочем примере:
-- game.HttpGet -> writefile -> getcustomasset -> ImageLabel.Image.
local function loadUrlImage(url, onDone)
	bgLoadToken += 1
	local token = bgLoadToken

	if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
		if onDone then onDone(false, "Executor не поддерживает writefile/getcustomasset") end
		return
	end

	task.spawn(function()
		local extension = (url:lower():match("^[^?#]+%.([%w]+)$") or "png"):lower()
		if extension ~= "png" and extension ~= "jpg" and extension ~= "jpeg" and extension ~= "webp" then
			extension = "png"
		end

		-- Как в рабочем скрипте: файл лежит в корне workspace, без прокси.
		local fileName = "XenonBg_" .. HttpService:GenerateGUID(false):gsub("%-", "") .. "." .. extension
		local okDownload, data = pcall(game.HttpGet, game, url)

		if token ~= bgLoadToken then return end
		if not okDownload or type(data) ~= "string" or data == "" then
			if onDone then onDone(false, "Download failed: " .. tostring(data)) end
			return
		end

		local okWrite, writeErr = pcall(writefile, fileName, data)
		if not okWrite then
			if onDone then onDone(false, "File write failed: " .. tostring(writeErr)) end
			return
		end

		if token ~= bgLoadToken then
			if type(delfile) == "function" then pcall(delfile, fileName) end
			return
		end

		local okAsset, assetId = pcall(getcustomasset, fileName)
		if not okAsset or type(assetId) ~= "string" or assetId == "" then
			-- Real может скачать JPG, но не опубликовать его через getcustomasset.
			-- В этом случае используем уже скачанные байты напрямую. Если JPG
			-- progressive, берём его baseline-конверсию через wsrv.nl.
			local decodeData = data
			local proxyUrl = "https://wsrv.nl/?url=" .. HttpService:UrlEncode(url)
				.. "&w=512&h=512&fit=inside&output=jpg&q=85"
			local okProxy, proxyData = pcall(game.HttpGet, game, proxyUrl, true)
			if not okProxy or type(proxyData) ~= "string" or #proxyData == 0 then
				proxyUrl = "https://images.weserv.nl/?url=" .. HttpService:UrlEncode(url)
					.. "&w=512&h=512&fit=inside&output=jpg&q=85"
				okProxy, proxyData = pcall(game.HttpGet, game, proxyUrl, true)
			end
			if okProxy and type(proxyData) == "string" and #proxyData > 0 then
				decodeData = proxyData
			end

			local okDecode, w, h, pixels = pcall(function()
				local buf = buffer.fromstring(decodeData)
				return decodeJpeg(buf, buffer.len(buf))
			end)

			if okDecode then
				local okImg, imgErr = pcall(function()
					local size = Vector2.new(w, h)
					local img = game:GetService("AssetService"):CreateEditableImage({ Size = size })
					img:WritePixelsBuffer(Vector2.zero, size, pixels)
					clearBgEditable()
					clearLoadedBgFile()
					bgEditable = img
					bgImage.Image = ""
					bgImage.ImageContent = Content.fromObject(img)
					bgImage.Visible = true
				end)

				if okImg then
					if type(delfile) == "function" then pcall(delfile, fileName) end
					if onDone then onDone(true, ("Картинка загружена через EditableImage (%dx%d)"):format(w, h)) end
					return
				end

				if type(delfile) == "function" then pcall(delfile, fileName) end
				if onDone then onDone(false, "getcustomasset и EditableImage: " .. tostring(imgErr)) end
				return
			end

			if type(delfile) == "function" then pcall(delfile, fileName) end
			if onDone then onDone(false, "getcustomasset: " .. tostring(assetId) .. "; JPG-декодер: " .. tostring(w)) end
			return
		end

		clearBgEditable()
		clearLoadedBgFile()
		loadedBgFile = fileName
		pcall(function() bgImage.ImageContent = Content.none end)
		bgImage.Image = assetId
		bgImage.Visible = true

		-- Не удаляем файл сразу: Roblox/Real должен успеть загрузить asset.
		task.delay(2, function()
			if loadedBgFile == fileName then
				if type(delfile) == "function" then pcall(delfile, fileName) end
				loadedBgFile = nil
			end
		end)

		if onDone then onDone(true, "Картинка загружена") end
	end)
end

local function applyBackground(content, onDone)
	CONFIG.BgImage = content
	if content:match("^https?://") then
		if onDone then onDone(true, "Загружаю картинку...") end
		loadUrlImage(content, onDone)
		return
	end
	bgLoadToken += 1
	clearBgEditable()
	clearLoadedBgFile()
	bgImage.Visible = content ~= ""
	loadImage(bgImage, content, onDone)
end

---------------------------------------------------------------------
-- КОНФИГИ И ТЕМЫ
---------------------------------------------------------------------
local CONFIG_FOLDER = "XenonConfigs"
local THEME_FOLDER = "XenonThemes"
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.txt"
local activeConfigName = "default"
local activeThemeName = "Xenon Purple"

local THEME_PRESETS = {
	{
		name = "Xenon Purple",
		colors = {
			Background = Color3.fromRGB(27, 24, 30), Panel = Color3.fromRGB(38, 34, 44),
			Hover = Color3.fromRGB(36, 31, 42), ActiveBg = Color3.fromRGB(44, 37, 58),
			Accent = Color3.fromRGB(140, 108, 232), Text = Color3.fromRGB(232, 230, 236),
			TextDim = Color3.fromRGB(168, 166, 171),
		},
	},
	{
		name = "Midnight Blue",
		colors = {
			Background = Color3.fromRGB(16, 22, 34), Panel = Color3.fromRGB(24, 32, 49),
			Hover = Color3.fromRGB(31, 43, 65), ActiveBg = Color3.fromRGB(35, 58, 92),
			Accent = Color3.fromRGB(86, 164, 255), Text = Color3.fromRGB(232, 240, 255),
			TextDim = Color3.fromRGB(155, 174, 202),
		},
	},
	{
		name = "Neon Pink",
		colors = {
			Background = Color3.fromRGB(31, 18, 29), Panel = Color3.fromRGB(48, 25, 45),
			Hover = Color3.fromRGB(66, 31, 59), ActiveBg = Color3.fromRGB(84, 35, 77),
			Accent = Color3.fromRGB(255, 92, 192), Text = Color3.fromRGB(255, 235, 249),
			TextDim = Color3.fromRGB(203, 157, 190),
		},
	},
	{
		name = "Light",
		colors = {
			Background = Color3.fromRGB(239, 239, 244), Panel = Color3.fromRGB(255, 255, 255),
			Hover = Color3.fromRGB(226, 226, 234), ActiveBg = Color3.fromRGB(217, 207, 246),
			Accent = Color3.fromRGB(108, 75, 190), Text = Color3.fromRGB(34, 32, 40),
			TextDim = Color3.fromRGB(105, 103, 113),
		},
	},
}

local function safeConfigName(name)
	name = tostring(name or "default"):gsub("[^%w_%- ]", ""):gsub("%s+", "_")
	if name == "" then name = "default" end
	return name:sub(1, 40)
end

local function colorToHex(c)
	return "#" .. c:ToHex():upper()
end

local function hexToColor(value)
	local h = tostring(value or ""):gsub("#", "")
	if not h:match("^%x%x%x%x%x%x$") then return nil end
	return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16))
end

local function configPath(name)
	return CONFIG_FOLDER .. "/" .. safeConfigName(name) .. ".json"
end

local function getAutoLoadConfig()
	if type(readfile) ~= "function" then return nil end
	local ok, name = pcall(readfile, AUTOLOAD_FILE)
	if not ok or type(name) ~= "string" then return nil end
	name = name:match("^%s*(.-)%s*$")
	if name == "" then return nil end
	return safeConfigName(name)
end

local function setAutoLoadConfig(name)
	if type(writefile) ~= "function" then return false, "writefile недоступен" end
	if type(makefolder) == "function" then pcall(makefolder, CONFIG_FOLDER) end
	name = safeConfigName(name)
	if type(isfile) == "function" and not isfile(configPath(name)) then
		return false, "Сначала сохрани конфиг: " .. name
	end
	local ok, err = pcall(writefile, AUTOLOAD_FILE, name)
	if not ok then return false, tostring(err) end
	return true, "Автозагрузка: " .. name
end

local function clearAutoLoadConfig()
	if type(delfile) ~= "function" then return false, "delfile недоступен" end
	if type(isfile) == "function" and not isfile(AUTOLOAD_FILE) then
		return true, "Автозагрузка уже отключена"
	end
	local ok, err = pcall(delfile, AUTOLOAD_FILE)
	if not ok then return false, tostring(err) end
	return true, "Автозагрузка отключена"
end

local function themePath(name)
	return THEME_FOLDER .. "/" .. safeConfigName(name) .. ".json"
end

local function listJsonNames(folder)
	local result = {}
	if type(listfiles) ~= "function" then return result end
	local ok, files = pcall(listfiles, folder)
	if not ok or type(files) ~= "table" then return result end
	for _, path in ipairs(files) do
		local name = tostring(path):match("([^/\\]+)%.json$")
		if name and name ~= "" then table.insert(result, name) end
	end
	table.sort(result)
	return result
end

local function configOptions()
	local options = {}
	for _, name in ipairs(listJsonNames(CONFIG_FOLDER)) do
		table.insert(options, { label = name, value = name })
	end
	if #options == 0 then
		table.insert(options, { label = "Нет сохранённых конфигов", value = "" })
	end
	return options
end

local function themeOptions()
	local options = {}
	for _, preset in ipairs(THEME_PRESETS) do
		table.insert(options, { label = preset.name, value = preset.name })
	end
	for _, name in ipairs(listJsonNames(THEME_FOLDER)) do
		table.insert(options, { label = "★ " .. name, value = "@" .. name })
	end
	return options
end

local function makeConfigData()
	local data = {
		Version = 1,
		Keybinds = {
			Menu = CONFIG.ToggleKey.Name,
			Modules = moduleBinds,
		},
		Functions = {},
	}
	for _, cat in ipairs(CATEGORIES) do
		data.Functions[cat.name] = {}
		for _, module in ipairs(cat.modules) do
			data.Functions[cat.name][module.name] = isEnabled(cat, module)
		end
	end
	return data
end

local function applyConfigData(data)
	if type(data) ~= "table" then return false, "Неверный формат конфига" end
	local keybinds = type(data.Keybinds) == "table" and data.Keybinds or {}
	local keyName = tostring(keybinds.Menu or data.ToggleKey or "")
	local keyOk, key = pcall(function() return Enum.KeyCode[keyName] end)
	if keyOk and key then CONFIG.ToggleKey = key end

	moduleBinds = type(keybinds.Modules) == "table" and keybinds.Modules or {}
	local functions = type(data.Functions) == "table" and data.Functions or data.Modules
	if type(functions) == "table" then
		for _, cat in ipairs(CATEGORIES) do
			local savedCategory = type(functions[cat.name]) == "table" and functions[cat.name] or {}
			enabled[cat.name] = {}
			for _, module in ipairs(cat.modules) do
				local value = savedCategory[module.name] == true
				enabled[cat.name][module.name] = value
				if module.callback then task.spawn(module.callback, value) end
			end
		end
	end
	if bindButton then bindButton.Text = CONFIG.ToggleKey.Name end
	restyleAll()
	return true
end

local function saveConfig(name)
	if type(writefile) ~= "function" then return false, "writefile недоступен" end
	if type(makefolder) == "function" then pcall(makefolder, CONFIG_FOLDER) end
	name = safeConfigName(name)
	local ok, result = pcall(function()
		writefile(configPath(name), HttpService:JSONEncode(makeConfigData()))
	end)
	if not ok then return false, tostring(result) end
	activeConfigName = name
	return true, "Сохранено: " .. name
end

local function loadConfig(name)
	if type(readfile) ~= "function" then return false, "readfile недоступен" end
	name = safeConfigName(name)
	local ok, raw = pcall(readfile, configPath(name))
	if not ok or type(raw) ~= "string" then return false, "Конфиг не найден: " .. name end
	local okJson, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okJson then return false, "Ошибка JSON: " .. tostring(data) end
	local applied, err = applyConfigData(data)
	if not applied then return false, err end
	activeConfigName = name
	return true, "Загружено: " .. name
end

local function applyThemePreset(name)
	for _, preset in ipairs(THEME_PRESETS) do
		if preset.name == name then
			for _, item in ipairs(THEME_KEYS) do
				local c = preset.colors[item.key]
				if c then setThemeColor(item.key, c) end
			end
			-- Готовые темы не используют пользовательскую картинку фона.
			CONFIG.BgImage = ""
			CONFIG.BgTransparency = 0.5
			CONFIG.BgScale = "Crop"
			CONFIG.FontName = "Gotham"
			CONFIG.Opacity = 1
			setFont(CONFIG.FontName)
			main.BackgroundTransparency = 1 - CONFIG.Opacity
			applyBackground("")
			bgImage.ImageTransparency = CONFIG.BgTransparency
			bgImage.ScaleType = Enum.ScaleType.Crop
			return true
		end
	end
	return false
end

local function makeThemeData()
	local data = {
		Version = 2,
		Colors = {},
		AvatarDecoration = avatarDecoration,
		AvatarStatus = avatarStatus,
		FontName = CONFIG.FontName,
		Opacity = CONFIG.Opacity,
		BgImage = CONFIG.BgImage,
		BgTransparency = CONFIG.BgTransparency,
		BgScale = CONFIG.BgScale,
	}
	for _, item in ipairs(THEME_KEYS) do
		data.Colors[item.key] = colorToHex(THEME[item.key])
	end
	return data
end

local function applyThemeData(data)
	if type(data) ~= "table" or type(data.Colors) ~= "table" then
		return false, "Неверный формат темы"
	end
	for _, item in ipairs(THEME_KEYS) do
		local c = hexToColor(data.Colors[item.key])
		if c then setThemeColor(item.key, c) end
	end
	if type(data.FontName) == "string" then
		CONFIG.FontName = data.FontName
		setFont(CONFIG.FontName)
	end
	if type(data.Opacity) == "number" then
		CONFIG.Opacity = math.clamp(data.Opacity, 0, 1)
		main.BackgroundTransparency = 1 - CONFIG.Opacity
	end
	setAvatarDecoration(type(data.AvatarDecoration) == "string" and data.AvatarDecoration or "none")
	if type(data.AvatarStatus) == "string" then setAvatarStatus(data.AvatarStatus) end

	-- Фон является частью темы. Для старых тем без BgImage используем пустой фон.
	CONFIG.BgImage = type(data.BgImage) == "string" and data.BgImage or ""
	if type(data.BgTransparency) == "number" then
		CONFIG.BgTransparency = math.clamp(data.BgTransparency, 0, 0.95)
	end
	if type(data.BgScale) == "string" then CONFIG.BgScale = data.BgScale end
	bgImage.ImageTransparency = CONFIG.BgTransparency
	bgImage.ScaleType = Enum.ScaleType[CONFIG.BgScale] or Enum.ScaleType.Crop
	if CONFIG.BgImage ~= "" then
		local content = parseImageId(CONFIG.BgImage)
		if content then applyBackground(content) end
	else
		applyBackground("")
	end
	return true
end

local function saveTheme(name)
	if type(writefile) ~= "function" then return false, "writefile недоступен" end
	if type(makefolder) == "function" then pcall(makefolder, THEME_FOLDER) end
	name = safeConfigName(name)
	local ok, result = pcall(function()
		writefile(themePath(name), HttpService:JSONEncode(makeThemeData()))
	end)
	if not ok then return false, tostring(result) end
	activeThemeName = name
	return true, "Тема сохранена: " .. name
end

local function loadTheme(name)
	if tostring(name):sub(1, 1) == "@" then name = tostring(name):sub(2) end
	if applyThemePreset(name) then
		activeThemeName = name
		return true, "Тема загружена: " .. name
	end
	if type(readfile) ~= "function" then return false, "readfile недоступен" end
	local ok, raw = pcall(readfile, themePath(name))
	if not ok or type(raw) ~= "string" then return false, "Тема не найдена: " .. tostring(name) end
	local okJson, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not okJson then return false, "Ошибка JSON темы: " .. tostring(data) end
	local applied, err = applyThemeData(data)
	if not applied then return false, err end
	activeThemeName = name
	return true, "Тема загружена: " .. name
end




local settingsOrder = 0

local function section(text)
	settingsOrder += 1
	make("TextLabel", {
		LayoutOrder = settingsOrder,
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Text = string.upper(text),
		TextColor3 = THEME.TextDim,
		TextSize = 11,
		Font = THEME.FontMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Bottom,
	}, settingsPage)
end

local function settingRow(text, hint)
	settingsOrder += 1
	local row = make("Frame", {
		LayoutOrder = settingsOrder,
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundColor3 = THEME.Panel,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, settingsPage)
	corner(row, 10)
	make("TextLabel", {
		Position = UDim2.fromOffset(14, hint and 7 or 0),
		Size = UDim2.new(1, -220, 0, hint and 20 or 48),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = THEME.Text,
		TextSize = 14,
		Font = THEME.Font,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local hintLabel
	if hint then
		hintLabel = make("TextLabel", {
			Position = UDim2.fromOffset(14, 26),
			Size = UDim2.new(1, -220, 0, 16),
			BackgroundTransparency = 1,
			Text = hint,
			TextColor3 = THEME.TextDim,
			TextSize = 11,
			Font = THEME.Font,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
	end
	row.MouseEnter:Connect(function()
		tween(row, { BackgroundTransparency = 0.1 })
	end)
	row.MouseLeave:Connect(function() tween(row, { BackgroundTransparency = 0.35 }) end)
	return row, hintLabel
end

local OFF_TRACK = Color3.fromRGB(52, 47, 60)

local function addToggle(text, hint, get, set)
	local row = settingRow(text, hint)
	local track = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = OFF_TRACK,
		AutoButtonColor = false,
		Text = "",
	}, row)
	corner(track, 11)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = THEME.TextDim,
		BorderSizePixel = 0,
	}, track)
	corner(knob, 8)

	local function render(anim)
		local on = get()
		local t = { BackgroundColor3 = on and THEME.Accent or OFF_TRACK }
		local k = {
			Position = on and UDim2.new(0, 21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
			BackgroundColor3 = on and Color3.new(1, 1, 1) or THEME.TextDim,
		}
		if anim then
			tween(track, t)
			tween(knob, k)
		else
			for key, v in pairs(t) do track[key] = v end
			for key, v in pairs(k) do knob[key] = v end
		end
	end
	track.MouseButton1Click:Connect(function()
		if uiLocked then return end
		set(not get())
		render(true)
	end)
	onAccent(function() render(false) end)
	render(false)
end

local function addStepper(text, hint, get, set, min, max, step, fmt)
	local row = settingRow(text, hint)
	local box = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(124, 28),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
	}, row)
	corner(box, 8)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = fmt(get()),
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.FontMedium,
	}, box)
	local function btn(txt, x, delta)
		local b = make("TextButton", {
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(30, 28),
			BackgroundTransparency = 1,
			Text = txt,
			TextColor3 = THEME.TextDim,
			TextSize = 17,
			Font = THEME.FontMedium,
			AutoButtonColor = false,
		}, box)
		b.MouseEnter:Connect(function()
			tween(b, { TextColor3 = THEME.Accent })
		end)
		b.MouseLeave:Connect(function() tween(b, { TextColor3 = THEME.TextDim }) end)
		b.MouseButton1Click:Connect(function()
			if uiLocked then return end
			local v = math.clamp(math.floor((get() + delta) / step + 0.5) * step, min, max)
			set(v)
			label.Text = fmt(v)
		end)
	end
	btn("-", 0, -step)
	btn("+", 94, step)
end

local function addAccentPicker()
	local row = settingRow("Акцентный цвет", "Логотип, активные пункты, переключатели")
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(#ACCENTS * 28, 22),
		BackgroundTransparency = 1,
	}, row)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, holder)
	local strokes = {}
	for i, c in ipairs(ACCENTS) do
		local sw = make("TextButton", {
			LayoutOrder = i,
			Size = UDim2.fromOffset(20, 20),
			BackgroundColor3 = c,
			AutoButtonColor = false,
			Text = "",
		}, holder)
		corner(sw, 10)
		sw:SetAttribute("NoTheme", true)
		strokes[i] = {
			make("UIStroke", {
				Color = Color3.new(1, 1, 1),
				Thickness = 2,
				Transparency = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, sw),
			c,
		}
		sw.MouseButton1Click:Connect(function()
			if uiLocked then return end
			setAccent(c)
		end)
	end
	local function render()
		for _, s in ipairs(strokes) do
			s[1].Transparency = (s[2] == THEME.Accent) and 0 or 1
		end
	end
	onAccent(render)
	render()
end

local function addBind()
	local row = settingRow("Клавиша меню", "Нажми, потом нажми новую клавишу (Esc - отмена)")
	bindButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(124, 28),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		AutoButtonColor = false,
		Text = CONFIG.ToggleKey.Name,
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.FontMedium,
	}, row)
	corner(bindButton, 8)
	bindButton.MouseButton1Click:Connect(function()
		if uiLocked then return end
		waitingBind = true
		bindButton.Text = "..."
		bindButton.TextColor3 = THEME.Accent
	end)
end

---------------------------------------------------------------------
-- ВЫПАДАЮЩИЕ СПИСКИ
-- Список рисуется поверх окна (не обрезается страницей настроек).
-- Закрывается: клик мимо, повторный клик по кнопке, прокрутка, выход из настроек, закрытие GUI.
---------------------------------------------------------------------
local dropdownCatcher = make("TextButton", {
	Name = "DropdownCatcher",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 40,
	Visible = false,
}, main)
local dropdownList = nil
local dropdownOwner = nil

closeDropdown = function()
	if dropdownList then dropdownList:Destroy() end
	dropdownList, dropdownOwner = nil, nil
	dropdownCatcher.Visible = false
end
dropdownCatcher.MouseButton1Click:Connect(closeDropdown)
settingsPage:GetPropertyChangedSignal("CanvasPosition"):Connect(closeDropdown)

local DROP_ITEM_H = 28
local DROP_MAX_ITEMS = 6

local function openDropdownList(button, options, current, onPick)
	closeDropdown()
	dropdownOwner = button
	dropdownCatcher.Visible = true
	local n = #options
	local shown = math.min(n, DROP_MAX_ITEMS)
	local h = shown * DROP_ITEM_H + 8
	local rel = button.AbsolutePosition - main.AbsolutePosition
	local y = rel.Y + button.AbsoluteSize.Y + 4
	if y + h > main.AbsoluteSize.Y - 8 then y = rel.Y - h - 4 end -- не влезает вниз - открываем вверх

	local listFrame = make("ScrollingFrame", {
		Position = UDim2.fromOffset(rel.X, y),
		Size = UDim2.fromOffset(button.AbsoluteSize.X, h),
		BackgroundColor3 = THEME.Background,
		BorderSizePixel = 0,
		ScrollBarThickness = n > DROP_MAX_ITEMS and 3 or 0,
		ScrollBarImageColor3 = THEME.Accent,
		CanvasSize = UDim2.fromOffset(0, n * DROP_ITEM_H + 8),
		ZIndex = 41,
	}, main)
	corner(listFrame, 8)
	make("UIStroke", { Color = Color3.fromRGB(60, 55, 68), Thickness = 1 }, listFrame)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4),
	}, listFrame)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
	dropdownList = listFrame

	-- плавное появление
	listFrame.Size = UDim2.fromOffset(button.AbsoluteSize.X, 0)
	tween(listFrame, { Size = UDim2.fromOffset(button.AbsoluteSize.X, h) }, 0.12)

	for i, opt in ipairs(options) do
		local isCur = opt.value == current
		local item = make("TextButton", {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, DROP_ITEM_H),
			BackgroundColor3 = THEME.Hover,
			BackgroundTransparency = isCur and 0.2 or 1,
			AutoButtonColor = false,
			Text = opt.label,
			TextColor3 = isCur and THEME.Accent or THEME.Text,
			TextSize = 13,
			Font = THEME.Font,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 42,
		}, listFrame)
		corner(item, 6)
		make("UIPadding", { PaddingLeft = UDim.new(0, 10) }, item)
		item.MouseEnter:Connect(function()
			if not isCur then tween(item, { BackgroundTransparency = 0.4 }) end
		end)
		item.MouseLeave:Connect(function()
			if not isCur then tween(item, { BackgroundTransparency = 1 }) end
		end)
		item.MouseButton1Click:Connect(function()
			closeDropdown()
			onPick(opt)
		end)
	end
end

-- options = { { label = "Текст", value = что-угодно }, ... }
local function addDropdown(text, hint, options, get, set)
	local row = settingRow(text, hint)
	local btn = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(180, 28),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		AutoButtonColor = false,
		Text = "",
	}, row)
	corner(btn, 8)
	local label = make("TextLabel", {
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -34, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.FontMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, btn)
	local arrow = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = THEME.TextDim,
		TextSize = 14,
		Font = THEME.FontMedium,
	}, btn)

	local function refresh()
		local cur = get()
		local currentOptions = type(options) == "function" and options() or options
		for _, o in ipairs(currentOptions) do
			if o.value == cur then label.Text = o.label end
		end
	end
	btn.MouseButton1Click:Connect(function()
		if uiLocked then return end
		if dropdownOwner == btn then closeDropdown() return end
		tween(arrow, { Rotation = 180 }, 0.12)
		local currentOptions = type(options) == "function" and options() or options
		openDropdownList(btn, currentOptions, get(), function(opt)
			set(opt.value)
			refresh()
		end)
	end)
	dropdownCatcher:GetPropertyChangedSignal("Visible"):Connect(function()
		if not dropdownCatcher.Visible then tween(arrow, { Rotation = 0 }, 0.12) end
	end)
	refresh()
	return { refresh = refresh }
end

-- поле ввода (ID картинки и т.п.). set(text) возвращает ok, сообщение
local function addTextInput(text, hint, placeholder, get, set)
	local row, hintLabel = settingRow(text, hint)
	local box = make("TextBox", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(200, 28),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		Text = get(),
		PlaceholderText = placeholder,
		PlaceholderColor3 = THEME.TextDim,
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.Font,
		ClearTextOnFocus = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	corner(box, 8)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)

	local function showStatus(ok, msg)
		if not hintLabel then return end
		hintLabel.Text = msg or hint
		hintLabel.TextColor3 = ok and THEME.TextDim or Color3.fromRGB(235, 95, 95)
		hintLabel:SetAttribute("NoTheme", not ok or nil)
	end
	box.FocusLost:Connect(function()
		set(box.Text, showStatus)
	end)
	return box
end

local function addActionButton(text, hint, labelText, callback)
	local row, hintLabel = settingRow(text, hint)
	local button = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(170, 28),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		AutoButtonColor = false,
		Text = labelText,
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.FontMedium,
	}, row)
	corner(button, 8)
	button.MouseEnter:Connect(function() tween(button, { BackgroundTransparency = 0 }) end)
	button.MouseLeave:Connect(function() tween(button, { BackgroundTransparency = 0.1 }) end)
	button.MouseButton1Click:Connect(function()
		if uiLocked then return end
		local ok, msg = callback()
		if hintLabel and msg then
			hintLabel.Text = msg
			hintLabel.TextColor3 = ok and THEME.TextDim or Color3.fromRGB(235, 95, 95)
			hintLabel:SetAttribute("NoTheme", not ok or nil)
		end
	end)
	return button
end

-- ПИПЕТКА: квадрат насыщенность/яркость + полоса оттенка + HEX
local pickTarget = "Accent"
local pickerSync = nil

local function addColorPicker()
	settingsOrder += 1
	local row = make("Frame", {
		LayoutOrder = settingsOrder,
		Size = UDim2.new(1, -8, 0, 150),
		BackgroundColor3 = THEME.Panel,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, settingsPage)
	corner(row, 10)

	local h, sat, val = 0, 0, 0

	local sv = make("TextButton", {
		Position = UDim2.fromOffset(14, 12),
		Size = UDim2.fromOffset(220, 126),
		BackgroundColor3 = Color3.new(1, 0, 0),
		AutoButtonColor = false,
		Text = "",
	}, row)
	corner(sv, 8)
	local white = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, sv)
	corner(white, 8)
	make("UIGradient", { Transparency = NumberSequence.new(0, 1) }, white)
	local black = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, sv)
	corner(black, 8)
	make("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90 }, black)
	local svKnob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
	}, sv)
	corner(svKnob, 6)
	make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }, svKnob)

	local hue = make("TextButton", {
		Position = UDim2.fromOffset(246, 12),
		Size = UDim2.fromOffset(16, 126),
		BackgroundColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		Text = "",
	}, row)
	corner(hue, 8)
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1)))
	end
	make("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90 }, hue)
	local hueKnob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 4, 0, 4),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, hue)
	corner(hueKnob, 2)

	local preview = make("Frame", {
		Position = UDim2.fromOffset(280, 14),
		Size = UDim2.fromOffset(44, 44),
		BorderSizePixel = 0,
	}, row)
	corner(preview, 10)

	make("TextLabel", {
		Position = UDim2.fromOffset(336, 14),
		Size = UDim2.fromOffset(200, 20),
		BackgroundTransparency = 1,
		Text = "HEX",
		TextColor3 = THEME.TextDim,
		TextSize = 11,
		Font = THEME.FontMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local hexBox = make("TextBox", {
		Position = UDim2.fromOffset(336, 32),
		Size = UDim2.fromOffset(110, 26),
		BackgroundColor3 = THEME.Background,
		BackgroundTransparency = 0.1,
		Text = "",
		TextColor3 = THEME.Text,
		TextSize = 13,
		Font = THEME.FontMedium,
		ClearTextOnFocus = false,
	}, row)
	corner(hexBox, 7)

	local function smallBtn(txt, x, y, w)
		local b = make("TextButton", {
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 28),
			BackgroundColor3 = THEME.Background,
			BackgroundTransparency = 0.1,
			AutoButtonColor = false,
			Text = txt,
			TextColor3 = THEME.Text,
			TextSize = 12,
			Font = THEME.FontMedium,
		}, row)
		corner(b, 7)
		b.MouseEnter:Connect(function() tween(b, { TextColor3 = THEME.Accent }) end)
		b.MouseLeave:Connect(function() tween(b, { TextColor3 = THEME.Text }) end)
		return b
	end
	local resetOne = smallBtn("Сбросить этот цвет", 280, 74, 166)
	local resetAll = smallBtn("Сбросить все цвета", 280, 110, 166)

	-- служебные элементы пипетки не перекрашиваются палитрой
	for _, d in ipairs({ sv, white, black, svKnob, hue, hueKnob, preview }) do d:SetAttribute("NoTheme", true) end
	for _, d in ipairs(sv:GetDescendants()) do d:SetAttribute("NoTheme", true) end
	for _, d in ipairs(hue:GetDescendants()) do d:SetAttribute("NoTheme", true) end

	local function render()
		local c = Color3.fromHSV(h, sat, val)
		sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svKnob.Position = UDim2.fromScale(sat, 1 - val)
		hueKnob.Position = UDim2.fromScale(0.5, h)
		preview.BackgroundColor3 = c
		if not hexBox:IsFocused() then hexBox.Text = "#" .. c:ToHex():upper() end
	end
	local function apply()
		render()
		setThemeColor(pickTarget, Color3.fromHSV(h, sat, val))
	end
	pickerSync = function()
		h, sat, val = THEME[pickTarget]:ToHSV()
		render()
	end

	local dragging = nil
	-- координаты курсора в той же системе, что и AbsolutePosition (у GUI включён IgnoreGuiInset)
	local function pointer(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			local inset = game:GetService("GuiService"):GetGuiInset()
			return Vector2.new(input.Position.X, input.Position.Y) + inset
		end
		return UIS:GetMouseLocation()
	end
	local function update(pos)
		if dragging == "sv" then
			local rel = (pos - sv.AbsolutePosition) / sv.AbsoluteSize
			sat = math.clamp(rel.X, 0, 1)
			val = 1 - math.clamp(rel.Y, 0, 1)
		elseif dragging == "hue" then
			h = math.clamp((pos.Y - hue.AbsolutePosition.Y) / hue.AbsoluteSize.Y, 0, 0.999)
		end
		apply()
	end
	local function begin(kind)
		return function(input)
			if uiLocked then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = kind
				update(pointer(input))
			end
		end
	end
	sv.InputBegan:Connect(begin("sv"))
	hue.InputBegan:Connect(begin("hue"))
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			update(pointer(input))
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end)

	hexBox.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, (hexBox.Text:gsub("#", "")))
		if ok and c then
			h, sat, val = c:ToHSV()
			apply()
		else
			render()
		end
	end)
	resetOne.MouseButton1Click:Connect(function()
		if uiLocked then return end
		setThemeColor(pickTarget, DEFAULT_THEME[pickTarget])
		pickerSync()
	end)
	resetAll.MouseButton1Click:Connect(function()
		if uiLocked then return end
		for _, t in ipairs(THEME_KEYS) do setThemeColor(t.key, DEFAULT_THEME[t.key]) end
		pickerSync()
	end)
	onAccent(function() if not dragging then pickerSync() end end)
	pickerSync()
end

local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
local function sec(v) return string.format("%.1f с", v) end

section("Вид")
addDropdown("Язык", "Язык всего интерфейса",
	(function()
		local o = {}
		for _, l in ipairs(LANGS) do table.insert(o, { label = l.label, value = l.code }) end
		return o
	end)(),
	function() return currentLang end,
	function(v) setLanguage(v, true) end)
addStepper("Плотность окна", "Насколько непрозрачный фон",
	function() return CONFIG.Opacity end,
	function(v)
		CONFIG.Opacity = v
		tween(main, { BackgroundTransparency = 1 - v })
	end, 0.5, 1, 0.05, pct)
addDropdown("Шрифт", "Меняется во всём GUI сразу",
	(function()
		local t = {}
		for _, f in ipairs(FONTS) do table.insert(t, { label = f.name, value = f.name }) end
		return t
	end)(),
	function() return CONFIG.FontName end,
	function(v) setFont(v) end)

section("Цвета")
addAccentPicker()
addDropdown("Что красим", "Выбери часть GUI, потом цвет ниже",
	(function()
		local t = {}
		for _, k in ipairs(THEME_KEYS) do table.insert(t, { label = k.name, value = k.key }) end
		return t
	end)(),
	function() return pickTarget end,
	function(v) pickTarget = v; if pickerSync then pickerSync() end end)
addColorPicker()

section("Темы")
addDropdown("Загрузить тему", "Готовые и сохранённые темы", themeOptions,
	function() return activeThemeName end,
	function(v) loadTheme(v) end)
addTextInput("Имя темы", "Сохрани текущие цвета как отдельную тему", "например: my_theme", function()
	return activeThemeName
end, function(text, status)
	activeThemeName = safeConfigName(text)
	status(true, "Выбрана тема: " .. activeThemeName)
end)
addActionButton("Сохранить тему", "Создаёт файл в XenonThemes", "Сохранить", function()
	return saveTheme(activeThemeName)
end)
addActionButton("Сбросить тему", "Вернуть стандартные цвета Xenon", "Сбросить", function()
	for _, item in ipairs(THEME_KEYS) do setThemeColor(item.key, DEFAULT_THEME[item.key]) end
	activeThemeName = "Xenon Purple"
	if pickerSync then pickerSync() end
	return true, "Тема сброшена"
end)

section("Конфиги")
addDropdown("Загрузить конфиг", "Выбери файл из XenonConfigs", configOptions,
	function() return activeConfigName end,
	function(v) activeConfigName = v; loadConfig(v) end)
addTextInput("Имя конфига", "Файл сохранится в XenonConfigs", "например: combat", function()
	return activeConfigName
end, function(text, status)
	local name = safeConfigName(text)
	activeConfigName = name
	status(true, "Выбран конфиг: " .. name)
end)
addActionButton("Сохранить конфиг", "Сохраняет настройки и тему в JSON", "Сохранить", function()
	return saveConfig(activeConfigName)
end)
addActionButton("Загрузить конфиг", "Загружает JSON из XenonConfigs", "Загрузить", function()
	return loadConfig(activeConfigName)
end)
do
	-- Строка автозагрузки: справа показывается выбранный конфиг
	-- в том же стиле, что и ник игрока в шапке.
	local row, hintLabel = settingRow("Автозагрузка конфига", "Загружается при каждом запуске GUI")

	local statusLabel = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -196, 0.5, 0),
		Size = UDim2.fromOffset(110, 24),
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = THEME.TextDim,
		TextSize = 12,
		Font = THEME.Font,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)

	local function refreshStatus()
		local name = getAutoLoadConfig()
		statusLabel.Text = name and string.upper(name) or "ВЫКЛ"
	end
	refreshStatus()

	local function smallButton(text, xOffset, callback)
		local b = make("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, xOffset, 0.5, 0),
			Size = UDim2.fromOffset(84, 28),
			BackgroundColor3 = THEME.Background,
			BackgroundTransparency = 0.1,
			AutoButtonColor = false,
			Text = text,
			TextColor3 = THEME.Text,
			TextSize = 13,
			Font = THEME.FontMedium,
		}, row)
		corner(b, 8)
		b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0 }) end)
		b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 0.1 }) end)
		b.MouseButton1Click:Connect(function()
			if uiLocked then return end
			local ok, msg = callback()
			refreshStatus()
			if hintLabel and msg then
				hintLabel.Text = msg
				hintLabel.TextColor3 = ok and THEME.TextDim or Color3.fromRGB(235, 95, 95)
			end
		end)
	end

	smallButton("Включить", -104, function() return setAutoLoadConfig(activeConfigName) end)
	smallButton("Отключить", -14, function() return clearAutoLoadConfig() end)
end

section("Фон окна")
addTextInput("Картинка на фон", "Roblox ID или ссылка на .jpg. Пусто = убрать", "ID или https://....jpg",
	function()
		if CONFIG.BgImage:match("^https?://") then return CONFIG.BgImage end
		return CONFIG.BgImage:match("%d+") or ""
	end,
	function(text, status)
		local content, err = parseImageId(text)
		if not content then status(false, err) return end
		applyBackground(content, function(ok, msg)
			status(ok, msg or (content == "" and "Картинка убрана" or (ok and "Картинка загружена" or nil)))
		end)
	end)
addStepper("Прозрачность картинки", nil,
	function() return CONFIG.BgTransparency end,
	function(v) CONFIG.BgTransparency = v; tween(bgImage, { ImageTransparency = v }) end, 0, 0.95, 0.05, pct)
addDropdown("Как растянуть", nil, {
		{ label = "Заполнить (обрезать)", value = "Crop" },
		{ label = "Растянуть", value = "Stretch" },
		{ label = "Вписать целиком", value = "Fit" },
		{ label = "Плитка", value = "Tile" },
	},
	function() return CONFIG.BgScale end,
	function(v) CONFIG.BgScale = v; bgImage.ScaleType = Enum.ScaleType[v] end)

section("Закрытие")
addToggle("Оставлять в мире", "После закрытия окно висит в воздухе там, где было",
	function() return CONFIG.StayInWorld end, function(v) CONFIG.StayInWorld = v end)
addStepper("Сколько висит", nil,
	function() return CONFIG.StayTime end, function(v) CONFIG.StayTime = v end, 0, 10, 0.5, sec)
addStepper("Время исчезновения", nil,
	function() return CONFIG.FadeTime end, function(v) CONFIG.FadeTime = v end, 0.2, 6, 0.2, sec)
addToggle("Видно сзади", "Окно в мире видно и с обратной стороны",
	function() return CONFIG.BackSide end, function(v) CONFIG.BackSide = v end)
addToggle("Сохранять цвета", "Свет, туман и эффекты не тускнят окно (рисуется поверх мира)",
	function() return CONFIG.KeepColors end, function(v) CONFIG.KeepColors = v end)
do
	-- Первое нажатие: "Точно?", второе в течение 3 секунд: выгрузка.
	local unloadButton
	local confirmToken = 0
	unloadButton = addActionButton("Полностью выгрузить", "Удаляет GUI, эффекты и будущие визуалы этого скрипта", "UNLOAD", function()
		if unloadButton:GetAttribute("Confirm") then
			unloadButton.Text = "..."
			task.spawn(function() if fullUnload then fullUnload() end end)
			return true, nil
		end
		confirmToken += 1
		local token = confirmToken
		unloadButton:SetAttribute("Confirm", true)
		unloadButton.Text = L("Точно?")
		unloadButton.TextColor3 = Color3.fromRGB(235, 95, 95)
		task.delay(3, function()
			if token == confirmToken and unloadButton.Parent then
				unloadButton:SetAttribute("Confirm", nil)
				unloadButton.Text = "UNLOAD"
				unloadButton.TextColor3 = THEME.Text
			end
		end)
		return true, L("Нажми ещё раз для подтверждения")
	end)
end

section("Управление")
addBind()

---------------------------------------------------------------------
-- КЛАВИАТУРНАЯ НАВИГАЦИЯ
---------------------------------------------------------------------
local function moveCursor(dir)
	if #entries == 0 then return end
	local idx = 0
	for i, e in ipairs(entries) do
		if e.mod.name == selectedModule then idx = i end
	end
	idx = math.clamp(idx + dir, 1, #entries)
	selectedModule = entries[idx].mod.name
	restyleAll()

	local btn = entries[idx].btn
	local y = btn.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
	local viewH = list.AbsoluteWindowSize.Y
	if y < list.CanvasPosition.Y then
		list.CanvasPosition = Vector2.new(0, y)
	elseif y + btn.AbsoluteSize.Y > list.CanvasPosition.Y + viewH then
		list.CanvasPosition = Vector2.new(0, y + btn.AbsoluteSize.Y - viewH)
	end
end

local function toggleSelected()
	local cat = CATEGORIES[currentCategory]
	for _, e in ipairs(entries) do
		if e.mod.name == selectedModule then
			setEnabled(cat, e.mod, not isEnabled(cat, e.mod))
			restyleAll()
			return
		end
	end
end

---------------------------------------------------------------------
-- ЗАКРЫТИЕ: окно остаётся висеть в мире, потом медленно растворяется
---------------------------------------------------------------------
local function clearFx()
	if fxLayer then
		fxLayer:Destroy()
		fxLayer = nil
	end
end

local function makeGhost(parent, centered)
	local g = main:Clone()
	for _, d in ipairs(g:GetDescendants()) do
		if d:IsA("GuiButton") then d.Modal = false end
	end
	if centered then
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Rotation = 0
	end
	g.Visible = true
	g.Parent = parent
	return g
end

local function fadeOut(root, time)
	local info = TweenInfo.new(time, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, d in ipairs(all) do
		if d:IsA("GuiObject") then
			TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				TweenService:Create(d, info, { TextTransparency = 1 }):Play()
			elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
				TweenService:Create(d, info, { ImageTransparency = 1 }):Play()
			end
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		end
	end
end

local function closeMenu()
	closeDropdown()
	state = "floating"
	uiLocked = true
	waitingBind = false
	setMouse(false)
	basePosition = main.Position

	fxToken += 1
	local token = fxToken
	clearFx()

	local ghosts = {}

	if CONFIG.StayInWorld then
		local cam = workspace.CurrentCamera
		local W, H = main.AbsoluteSize.X, main.AbsoluteSize.Y
		local center = main.AbsolutePosition + main.AbsoluteSize / 2
		local camCF = cam.CFrame
		local D = CONFIG.WorldDistance
		local spp = 2 * D * math.tan(math.rad(cam.FieldOfView) / 2) / cam.ViewportSize.Y

		local ray = cam:ViewportPointToRay(center.X, center.Y)
		local pos = ray.Origin + ray.Direction * (D / ray.Direction:Dot(camCF.LookVector))
		local panelCF = CFrame.new(pos) * camCF.Rotation * CFrame.Angles(0, 0, -math.rad(main.Rotation))

		local panel = make("Part", {
			Name = "CustomGuiGhost",
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Transparency = 1,
			Size = Vector3.new(W * spp, H * spp, 0.05),
			CFrame = panelCF,
		}, workspace)
		fxLayer = panel

		local faces = { Enum.NormalId.Back }
		if CONFIG.BackSide then table.insert(faces, Enum.NormalId.Front) end
		for _, face in ipairs(faces) do
			local surface = make("SurfaceGui", {
				Face = face,
				SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
				CanvasSize = Vector2.new(W, H),
				LightInfluence = 0,
				Brightness = 1,
				AlwaysOnTop = CONFIG.KeepColors,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				Adornee = panel,
			}, panel)
			table.insert(ghosts, makeGhost(surface, true))
		end
	else
		local g = makeGhost(gui, false)
		fxLayer = g
		table.insert(ghosts, g)
	end

	main.Visible = false

	task.delay(CONFIG.StayTime, function()
		if token ~= fxToken then return end
		state = "fading"
		for _, g in ipairs(ghosts) do fadeOut(g, CONFIG.FadeTime) end
		task.wait(CONFIG.FadeTime + 0.1)
		if token ~= fxToken then return end
		clearFx()
		state = "closed"
	end)
end

local function openMenu()
	fxToken += 1
	clearFx()
	main.Position = basePosition
	main.Visible = true
	uiLocked = false
	state = "open"
	setMouse(true)
end

-- Полная выгрузка текущего запуска скрипта.
-- Все объекты, созданные через make(), регистрируются в unloadables,
-- поэтому сюда попадут и визуалы, добавленные в код позже.
fullUnload = function()
	if unloaded then return end
	unloaded = true
	uiLocked = true
	waitingBind = false
	fxToken += 1

	pcall(closeDropdown)
	pcall(function() RunService:UnbindFromRenderStep("CustomGuiMouse") end)
	pcall(clearFx)

	if inputConnection then
		pcall(function() inputConnection:Disconnect() end)
		inputConnection = nil
	end

	pcall(function()
		UIS.MouseIconEnabled = originalMouseIcon
		UIS.MouseBehavior = originalMouseBehavior
	end)

	-- Плавное исчезновение: окно слегка уменьшается и растворяется.
	local FADE = 0.35
	local info = TweenInfo.new(FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	pcall(function()
		local scale = main:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Parent = main
		TweenService:Create(scale, info, { Scale = 0.9 }):Play()
	end)
	for _, d in ipairs(gui:GetDescendants()) do
		pcall(function()
			local goal = {}
			if d:IsA("GuiObject") then goal.BackgroundTransparency = 1 end
			if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
				goal.TextTransparency = 1
			end
			if d:IsA("ImageLabel") or d:IsA("ImageButton") then goal.ImageTransparency = 1 end
			if d:IsA("UIStroke") then goal.Transparency = 1 end
			if next(goal) then TweenService:Create(d, info, goal):Play() end
		end)
	end
	task.wait(FADE + 0.05)

	-- Сначала уничтожаем корневой GUI, затем остальные зарегистрированные
	-- объекты. Повторное Destroy безопасно обрабатывается через pcall.
	for i = #unloadables, 1, -1 do
		local obj = unloadables[i]
		if obj then pcall(function() obj:Destroy() end) end
		unloadables[i] = nil
	end
end

---------------------------------------------------------------------
-- КЛАВИШИ
---------------------------------------------------------------------
inputConnection = UIS.InputBegan:Connect(function(input, processed)
	if waitingBind and input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode ~= Enum.KeyCode.Escape then
			CONFIG.ToggleKey = input.KeyCode
		end
		waitingBind = false
		if bindButton then
			bindButton.Text = CONFIG.ToggleKey.Name
			bindButton.TextColor3 = THEME.Text
		end
		return
	end

	if input.KeyCode == CONFIG.ToggleKey then
		if state == "open" then closeMenu() else openMenu() end
		return
	end

	if processed or state ~= "open" then return end

	if input.KeyCode == Enum.KeyCode.Down and not settingsOpen then
		moveCursor(1)
	elseif input.KeyCode == Enum.KeyCode.Up and not settingsOpen then
		moveCursor(-1)
	elseif input.KeyCode == Enum.KeyCode.Return and not settingsOpen then
		toggleSelected()
	elseif input.KeyCode == Enum.KeyCode.Right then
		selectCategory(currentCategory % #CATEGORIES + 1)
	elseif input.KeyCode == Enum.KeyCode.Left then
		selectCategory((currentCategory - 2) % #CATEGORIES + 1)
	end
end)

---------------------------------------------------------------------
-- СТАРТ
---------------------------------------------------------------------
currentCategory = 0
selectCategory(1, true)

local autoConfig = getAutoLoadConfig()
local loadedAutoConfig = false
if autoConfig and type(isfile) == "function" and isfile(configPath(autoConfig)) then
	local ok = loadConfig(autoConfig)
	loadedAutoConfig = ok == true
end

-- Theme никогда не загружается автоматически. Фон из темы/конфига
-- появляется только после ручной загрузки соответствующего файла.
if not loadedAutoConfig and CONFIG.BgImage ~= "" then
	local c = parseImageId(CONFIG.BgImage)
	if c then applyBackground(c) end
end
if CONFIG.FontName ~= "Gotham" then setFont(CONFIG.FontName) end

-- Перевод всех текстов, в том числе тех, что появятся позже
for _, d in ipairs(gui:GetDescendants()) do pcall(hookTranslation, d) end
gui.DescendantAdded:Connect(function(d) pcall(hookTranslation, d) end)
setLanguage(currentLang, false)

-- ПЛАВНОЕ ПОЯВЛЕНИЕ ПОСЛЕ ЗАПУСКА
do
	local INTRO = 0.45
	local info = TweenInfo.new(INTRO, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local saved = {}
	local function remember(obj)
		local entry = {}
		if obj:IsA("GuiObject") then entry.BackgroundTransparency = obj.BackgroundTransparency end
		if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
			entry.TextTransparency = obj.TextTransparency
		end
		if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then entry.ImageTransparency = obj.ImageTransparency end
		if obj:IsA("UIStroke") then entry.Transparency = obj.Transparency end
		if next(entry) then
			saved[obj] = entry
			for prop in pairs(entry) do obj[prop] = 1 end
		end
	end
	remember(main)
	for _, d in ipairs(main:GetDescendants()) do pcall(remember, d) end

	local scale = main:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Scale = 0.92
	scale.Parent = main
	local basePos = main.Position
	main.Position = basePos + UDim2.fromOffset(0, 14)

	TweenService:Create(scale, info, { Scale = 1 }):Play()
	TweenService:Create(main, info, { Position = basePos }):Play()
	for obj, entry in pairs(saved) do
		pcall(function() TweenService:Create(obj, info, entry):Play() end)
	end
end

setMouse(true)
