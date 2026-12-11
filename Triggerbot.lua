-- АВТОНОМНЫЙ ТРИГГЕРБОТ ДЛЯ ENIGMA (БЕЗ КОЛБЭКОВ)
-- Работает в независимом бесконечном цикле

local CONFIG = {
    enabled = true,
    delay = 60,               -- Задержка перед выстрелом в миллисекундах (ms)
    trigger_color = 0xFF0000, -- HEX-код цвета ESP Chams (Чисто Красный)
    tolerance = 50,           -- Погрешность цвета для учета теней/освещения в игре
    key = 0x12                -- Кнопка активации (0x06 — MOUSE5, 0x12 — ALT, 0x01 — ЛКМ)
}

-- Глобальный перехват FFI
local native_ffi = ffi or ffi_bind or enigma_ffi or (enigma and enigma.ffi)

if native_ffi then
    native_ffi.cdef[[
        short GetAsyncKeyState(int vKey);
        void mouse_event(unsigned long dwFlags, unsigned long dx, unsigned long dy, unsigned long dwData, unsigned long dwExtraInfo);
        unsigned long GetDC(void* hWnd);
        unsigned long GetPixel(unsigned long hdc, int x, int y);
        int ReleaseDC(void* hWnd, unsigned long hdc);
        int GetSystemMetrics(int nIndex);
        void Sleep(unsigned long dwMilliseconds);
    ]]
    print("[TriggerBot] Автономный режим запущен успешно!")
else
    print("[TriggerBot] Критическая ошибка: FFI недоступен.")
    return
end

local last_shot_time = 0

-- Запускаем бесконечный цикл, который не зависит от функций чита
while CONFIG.enabled and native_ffi do
    -- Задержка в 1 миллисекунду, чтобы скрипт не нагружал процессор на 100%
    native_ffi.C.Sleep(1)

    -- Проверяем, зажата ли кнопка активации
    if native_ffi.C.GetAsyncKeyState(CONFIG.key) ~= 0 then
        
        -- Вычисляем центр экрана
        local screen_w = native_ffi.C.GetSystemMetrics(0) / 2
        local screen_h = native_ffi.C.GetSystemMetrics(1) / 2

        -- Берем цвет пикселя в прицеле
        local hdc = native_ffi.C.GetDC(nil)
        local pixel = native_ffi.C.GetPixel(hdc, screen_w, screen_h)
        native_ffi.C.ReleaseDC(nil, hdc)

        -- Делим на RGB компоненты
        local r = bit.band(pixel, 0xFF)
        local g = bit.band(bit.rshift(pixel, 8), 0xFF)
        local b = bit.band(bit.rshift(pixel, 16), 0xFF)

        -- Целевые цвета из настроек (Красный)
        local target_r = bit.band(bit.rshift(CONFIG.trigger_color, 16), 0xFF)
        local target_g = bit.band(bit.rshift(CONFIG.trigger_color, 8), 0xFF)
        local target_b = bit.band(CONFIG.trigger_color, 0xFF)

        -- Если цвет в прицеле совпал с цветом Chams врага
        if math.abs(r - target_r) <= CONFIG.tolerance and
           math.abs(g - target_g) <= CONFIG.tolerance and
           math.abs(b - target_b) <= CONFIG.tolerance then
            
            -- Проверяем задержку перед выстрелом
            local current_time = os.clock() * 1000
            if current_time - last_shot_time > CONFIG.delay then
                -- Клик мыши средствами Windows
                native_ffi.C.mouse_event(0x0002, 0, 0, 0, 0) -- Нажать
                native_ffi.C.mouse_event(0x0004, 0, 0, 0, 0) -- Отпустить
                last_shot_time = current_time
            end
        end
    end
end
