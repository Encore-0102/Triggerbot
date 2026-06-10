-- ДЕБАГ-ВЕРСИЯ ТРИГГЕРБОТА
-- Этот скрипт будет выводить логи в консоль софта, чтобы мы поняли, что идет не так

local CONFIG = {
    enabled = true,
    delay = 50,               -- Задержка (мс)
    trigger_color = 0xFF0000, -- Ищем ЧИСТО КРАСНЫЙ цвет (заливка врагов в ESP)
    tolerance = 60,           -- Повысили погрешность, чтобы ловить даже слабые оттенки красного
    key = 0x06                -- Кнопка активации: 0x06 — это MOUSE5 (боковая мыши). 
                              -- Если хочешь протестировать на Левую Кнопку Мыши, поменяй на 0x01
}

-- Проверяем доступность FFI в Enigma
local native_ffi = ffi or ffi_bind or enigma_ffi or (enigma and enigma.ffi)

if native_ffi then
    print("[TriggerBot] УСПЕХ: Система FFI успешно перехвачена софтом!")
    native_ffi.cdef[[
        short GetAsyncKeyState(int vKey);
        void mouse_event(unsigned long dwFlags, unsigned long dx, unsigned long dy, unsigned long dwData, unsigned long dwExtraInfo);
        unsigned long GetDC(void* hWnd);
        unsigned long GetPixel(unsigned long hdc, int x, int y);
        int ReleaseDC(void* hWnd, unsigned long hdc);
        int GetSystemMetrics(int nIndex);
    ]]
else
    print("[TriggerBot] ОШИБКА: Чит полностью заблокировал FFI. Этот метод не сработает.")
end

local last_shot_time = 0

-- Основная логика, которая должна крутиться каждый кадр
local function trigger_logic()
    if not CONFIG.enabled or not native_ffi then return end
    
    -- Раз в сто кадров пишем в консоль, чтобы доказать, что скрипт НЕ спит и работает
    if math.random(1, 150) == 75 then
        print("[TriggerBot] Цикл работает. Зажми выбранную кнопку (MOUSE5)...")
    end

    -- Проверяем, нажата ли кнопка активации
    if native_ffi.C.GetAsyncKeyState(CONFIG.key) ~= 0 then
        
        -- Берем разрешение экрана
        local screen_w = native_ffi.C.GetSystemMetrics(0) / 2
        local screen_h = native_ffi.C.GetSystemMetrics(1) / 2

        -- Сканируем пиксель строго по центру экрана
        local hdc = native_ffi.C.GetDC(nil)
        local pixel = native_ffi.C.GetPixel(hdc, screen_w, screen_h)
        native_ffi.C.ReleaseDC(nil, hdc)

        -- Переводим пиксель в понятный RGB
        local r = bit.band(pixel, 0xFF)
        local g = bit.band(bit.rshift(pixel, 8), 0xFF)
        local b = bit.band(bit.rshift(pixel, 16), 0xFF)

        -- ВАЖНО: Выводим в консоль цвет, который сейчас видит твой прицел!
        print(string.format("[TriggerBot] Кнопка зажата! Цвет в прицеле -> R: %d, G: %d, B: %d", r, g, b))

        -- Раскладываем наш целевой красный цвет
        local target_r = bit.band(bit.rshift(CONFIG.trigger_color, 16), 0xFF)
        local target_g = bit.band(bit.rshift(CONFIG.trigger_color, 8), 0xFF)
        local target_b = bit.band(CONFIG.trigger_color, 0xFF)

        -- Проверяем совпадение цветов
        if math.abs(r - target_r) <= CONFIG.tolerance and
           math.abs(g - target_g) <= CONFIG.tolerance and
           math.abs(b - target_b) <= CONFIG.tolerance then
            
            local current_time = os.clock() * 1000
            if current_time - last_shot_time > CONFIG.delay then
                print("[TriggerBot] МИШЕНЬ ОБНАРУЖЕНА! Посылаю команду выстрела!")
                native_ffi.C.mouse_event(0x0002, 0, 0, 0, 0) -- Нажать ЛКМ
                native_ffi.C.mouse_event(0x0004, 0, 0, 0, 0) -- Отпустить ЛКМ
                last_shot_time = current_time
            end
        end
    end
end

-- Система подбора хуков под Enigma
local is_hooked = false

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
            print(string.format("[TriggerBot] Подключено к игре через метод: %s.%s", table_name, method_name))
        end
    end)
end

-- Пробуем стандартные каналы связи
try_hook("callbacks", "register", "paint")
try_hook("enigma", "register_callback", "paint")
try_hook("enigma", "register", "paint")
try_hook("callbacks", "Register", "Draw")
try_hook("client", "set_event_callback", "paint")
try_hook("events", "register", "paint")

if not is_hooked then
    print("[TriggerBot] КРИТИЧЕСКАЯ ОШИБКА: Не удалось связать скрипт с кадрами игры. Enigma использует другой колбэк.")
end
