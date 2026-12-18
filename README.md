# Xenon GUI v3 (UI Library)

Полноценная UI-библиотека для Roblox с 3D-эффектом растворения окна в мире, настройками темы, шрифтов, фона, локализацией и сохранением конфигов.

## Подключение (`loadstring`)

```lua
local Xenon = loadstring(game:HttpGet("https://raw.githubusercontent.com/Wortix-1/XenonGui/main/xenon_gui.lua"))()

local Window = Xenon:CreateWindow({
    ToggleKey = Enum.KeyCode.RightShift
})

local Combat = Window:AddTab("Combat", "combat")
Combat:AddToggle("Aim Assist", false, function(state)
    print("Aim Assist:", state)
end)

Combat:AddButton("Reset", function()
    print("Button clicked!")
end)

local Visual = Window:AddTab("Visual", "visual")
Visual:AddToggle("ESP", false, function(state)
    print("ESP:", state)
end)
```

## API

- `Xenon:CreateWindow({ ToggleKey = Enum.KeyCode.RightShift })` — создаёт окно и возвращает `Window`.
- `Window:AddTab(name, icon)` — добавляет вкладку (`"combat"`, `"target"`, `"visual"`, `"grab"`, `"toy"`) и возвращает `Tab`.
- `Tab:AddToggle(name, default, callback)` — добавляет переключаемый модуль.
- `Tab:AddButton(name, callback)` — добавляет кнопку-действие.
- `Window:Toggle()` / `Window:Open()` / `Window:Close()` / `Window:Destroy()` — управление окном.

## Управление
- **RightShift** (меняется в настройках) — открыть / закрыть окно.
- **Стрелки вверх / вниз** — навигация по модулям.
- **Стрелки влево / вправо** — переключение вкладок.
- **Enter** — включить / выключить модуль.
- **Шестерёнка внизу** — настройки GUI (цвета, шрифт, фон по Roblox ID или `.jpg` ссылке).
