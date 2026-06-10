-- НАСТРОЙКИ (Меняйте через блокнот)
local CONFIG = {
    enabled = true,
    delay = 60,               -- Задержка перед выстрелом (в миллисекундах)
    trigger_color = 0xFF0000, -- HEX-код цвета врага в ESP (в данном случае Чисто Красный)
    tolerance = 40,           -- Погрешность цвета (если моделька с тенями)
    key = 0x06                -- Кнопка активации (0x06 — MOUSE5, 0x12 — ALT)
}

-- Проверяем, как софт назвал глобальный FFI
local native_ffi = ffi or ffi_bind or enigma_ffi

if native_ffi then
    -- Если FFI доступен глобально, объявляем функции Windows напрямую через него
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

local function trigger_logic()
    if not CONFIG.enabled or not native_ffi then return end

    -- Проверка удержания кнопки мыши/клавиатуры
    if native_ffi.C.GetAsyncKeyState(CONFIG.key) ~= 0 then
        
        -- Высчитываем центр экрана динамически
        local screen_w = native_ffi.C.GetSystemMetrics(0) / 2
        local screen_h = native_ffi.C.GetSystemMetrics(1) / 2

        -- Захватываем контекст экрана и берем цвет центрального пикселя
        local hdc = native_ffi.C.GetDC(nil)
        local pixel = native_ffi.C.GetPixel(hdc, screen_w, screen_h)
        native_ffi.C.ReleaseDC(nil, hdc)

        -- Делим пиксель на RGB компоненты
        local r = bit.band(pixel, 0xFF)
        local g = bit.band(bit.rshift(pixel, 8), 0xFF)
        local b = bit.band(bit.rshift(pixel, 16), 0xFF)

        -- Целевые цвета из конфига
        local target_r = bit.band(bit.rshift(CONFIG.trigger_color, 16), 0xFF)
        local target_g = bit.band(bit.rshift(CONFIG.trigger_color, 8), 0xFF)
        local target_b = bit.band(CONFIG.trigger_color, 0xFF)

        -- Сравниваем, совпадает ли цвет в прицеле с цветом модельки
        if math.abs(r - target_r) <= CONFIG.tolerance and
           math.abs(g - target_g) <= CONFIG.tolerance and
           math.abs(b - target_b) <= CONFIG.tolerance then
            
            -- Проверка задержки перед выстрелом
            local current_time = os.clock() * 1000
            if current_time - last_shot_time > CONFIG.delay then
                -- Эмуляция клика мышки (0x0002 - зажать, 0x0004 - отпустить)
                native_ffi.C.mouse_event(0x0002, 0, 0, 0, 0)
                native_ffi.C.mouse_event(0x0004, 0, 0, 0, 0)
                last_shot_time = current_time
            end
        end
    end
end

-- Регистрируем функцию в базовый поток отрисовки
if callbacks and callbacks.register then
    callbacks.register("paint", trigger_logic)
else
    -- Если колбэки софта называются по-другому
    render.register(trigger_logic)
end
