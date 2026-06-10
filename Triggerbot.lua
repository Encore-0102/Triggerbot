-- УНИВЕРСАЛЬНЫЙ ФОНОВЫЙ ТРИГГЕРБОТ
-- Работает по принципу сканирования изменения цвета в центре экрана

local CONFIG = {
    enabled = true,
    delay = 50,          -- Задержка перед выстрелом (в миллисекундах)
    trigger_color = {r = 255, g = 0, b = 0}, -- Цвет, на который реагирует (например, красный силуэт врага)
    tolerance = 30       -- Погрешность в оттенках цвета
}

-- Инициализация системных библиотек, которые всегда есть в Windows/Lua環境
local ffi = require("ffi")
ffi.cdef[[
    short GetAsyncKeyState(int vKey);
    void mouse_event(unsigned long dwFlags, unsigned long dx, unsigned long dy, unsigned long dwData, unsigned long dwExtraInfo);
    unsigned long GetDC(void* hWnd);
    unsigned long GetPixel(unsigned long hdc, int x, int y);
    int ReleaseDC(void* hWnd, unsigned long hdc);
    int GetSystemMetrics(int nIndex);
]]

local user32 = ffi.load("user32")
local gdi32 = ffi.load("gdi32")

-- Получаем разрешение экрана
local screen_x = user32.GetSystemMetrics(0) / 2
local screen_y = user32.GetSystemMetrics(1) / 2

local last_shot = 0

-- Функция клика мыши (имитация нажатия ЛКМ на уровне Windows)
local function click_mouse()
    user32.mouse_event(0x0002, 0, 0, 0, 0) -- Нажать ЛКМ
    os.execute("choice /t 1 /d y /n > nul") -- Микро-задержка средствами OS
    user32.mouse_event(0x0004, 0, 0, 0, 0) -- Отпустить ЛКМ
end

-- Главная функция, которая должна работать в бесконечном цикле софта
local function main_loop()
    if not CONFIG.enabled then return end

    -- Проверяем зажатие кнопки MOUSE5 (код 0x06) или смените на свою
    -- 0x12 - это ALT, 0x10 - SHIFT, 0x06 - боковая мыши
    if user32.GetAsyncKeyState(0x06) ~= 0 then
        
        local hdc = user32.GetDC(nil)
        local pixel = gdi32.GetPixel(hdc, screen_x, screen_y)
        user32.ReleaseDC(nil, hdc)

        -- Извлекаем RGB из полученного пикселя
        local r = bit.band(pixel, 0x000000FF)
        local g = bit.band(bit.rshift(pixel, 8), 0x000000FF)
        local b = bit.band(bit.rshift(pixel, 16), 0x000000FF)

        -- Проверяем совпадение цвета с цветом противника (нужно включить заливку или обводку врагов в чите)
        if math.abs(r - CONFIG.trigger_color.r) <= CONFIG.tolerance and
           math.abs(g - CONFIG.trigger_color.g) <= CONFIG.tolerance and
           math.abs(b - CONFIG.trigger_color.b) <= CONFIG.tolerance then
            
            -- Проверка задержки
            if os.clock() - last_shot > (CONFIG.delay / 1000) then
                click_mouse()
                last_shot = os.clock()
            end
        end
    end
end

-- Регистрируем функцию в самый базовый доступный колбэк отрисовки кадра
-- "frame", "paint" или "present" есть в любом чите без исключения
callbacks.register("paint", main_loop)
