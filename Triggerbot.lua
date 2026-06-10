-- НАСТРОЙКИ (Меняйте через блокнот)
local CONFIG = {
    enabled = true,
    delay = 60,               -- Задержка перед выстрелом (в миллисекундах)
    trigger_color = 0xFF0000, -- HEX-код цвета врага в ESP (Чисто Красный)
    tolerance = 40,           -- Погрешность цвета (для учета теней на модели)
    key = 0x06                -- Кнопка активации (0x06 — MOUSE5, 0x12 — ALT)
}

-- Проверяем, под каким именем чит предоставляет доступ к FFI
local native_ffi = ffi or ffi_bind or enigma_ffi

if native_ffi then
    -- Объявляем системные функции Windows для работы с экраном и мышью
    native_ffi.cdef[[
        short GetAsyncKeyState(int vKey);
        void mouse_event(unsigned long dwFlags, unsigned long dx, unsigned long dy, unsigned long dwData, unsigned long dwExtraInfo);
        unsigned long GetDC(void* hWnd);
        unsigned long GetPixel(unsigned long hdc, int x, int y);
        int ReleaseDC(void* hWnd, unsigned long hdc);
        int GetSystemMetrics(int nIndex);
    ]]
end

local last_shot_time = 0

-- Основная логика работы триггербота
local function trigger_logic()
    if not CONFIG.enabled or not native_ffi then return end

    -- Проверяем, зажата ли горячая клавиша
    if native_ffi.C.GetAsyncKeyState(CONFIG.key) ~= 0 then
        
        -- Динамически определяем центр экрана игрока
        local screen_w = native_ffi.C.GetSystemMetrics(0) / 2
        local screen_h = native_ffi.C.GetSystemMetrics(1) / 2

        -- Захватываем пиксель строго по центру прицела
        local hdc = native_ffi.C.GetDC(nil)
        local pixel = native_ffi.C.GetPixel(hdc, screen_w, screen_h)
        native_ffi.C.ReleaseDC(nil, hdc)

        -- Разбиваем полученный пиксель на цветовые составляющие RGB
        local r = bit.band(pixel, 0xFF)
        local g = bit.band(bit.rshift(pixel, 8), 0xFF)
        local b = bit.band(bit.rshift(pixel, 16), 0xFF)

        -- Высчитываем целевой цвет из наших настроек
        local target_r = bit.band(bit.rshift(CONFIG.trigger_color, 16), 0xFF)
        local target_g = bit.band(bit.rshift(CONFIG.trigger_color, 8), 0xFF)
        local target_b = bit.band(CONFIG.trigger_color, 0xFF)

        -- Если цвет совпал с цветом заливки врага с учетом погрешности
        if math.abs(r - target_r) <= CONFIG.tolerance and
           math.abs(g - target_g) <= CONFIG.tolerance and
           math.abs(b - target_b) <= CONFIG.tolerance then
            
            -- Проверяем задержку между выстрелами
            local current_time = os.clock() * 1000
            if current_time - last_shot_time > CONFIG.delay then
                -- Посылаем сигнал Windows на моментальный клик мыши
                native_ffi.C.mouse_event(0x0002, 0, 0, 0, 0) -- Нажать
                native_ffi.C.mouse_event(0x0004, 0, 0, 0, 0) -- Отпустить
                last_shot_time = current_time
            end
        end
    end
end

-- ========================================================================
-- УМНАЯ СИСТЕМА АВТО-РЕГИСТРАЦИИ (БЕЗ ОШИБОК)
-- ========================================================================
local is_hooked = false

-- Функция безопасного тестирования стандартных методов регистраций
local function try_hook(table_name, method_name, event_name)
    if is_hooked then return end
    pcall(function()
        if _G[table_name] and _G[table_name][method_name] then
            if event_name then
                _G[table_name][method_name](event_name, trigger_logic)
            else
                _G[table_name][method_name](trigger_logic)
            end
            is_hooked = true
        end
    end)
end

-- Перебираем все возможные варианты глобальных таблиц читов
try_hook("callbacks", "register", "paint")
try_hook("callbacks", "Register", "Draw")
try_hook("callbacks", "add", "paint")
try_hook("callbacks", "add", "render")
try_hook("client", "set_event_callback", "paint")
try_hook("client", "register_callback", "paint")
try_hook("events", "register", "paint")

-- Проверка сложных объектных систем (Fatality / Neverlose стиль)
if not is_hooked then
    pcall(function() if events and events.render and events.render.add then events.render:add(trigger_logic) is_hooked = true end end)
    pcall(function() if events and events.render_view and events.render_view.set then events.render_view:set(trigger_logic) is_hooked = true end end)
    pcall(function() if cheat and cheat.register_callback then cheat.register_callback("paint", trigger_logic) is_hooked = true end end)
end

-- Проверка прямой глобальной функции
if not is_hooked and register_callback then
    pcall(function() register_callback("paint", trigger_logic) is_hooked = true end)
end
