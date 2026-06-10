-- НАСТРОЙКИ СКРИПТА (Изменяйте значения здесь через Блокнот)
local CONFIG = {
    enabled = true,            -- true — включен, false — выключен
    key = 0x06,                -- Код кнопки (0x06 — MOUSE5, 0x12 — ALT)
    delay = 80,                -- Задержка перед выстрелом в миллисекундах (ms)
    ignore_teammates = true    -- true — не стрелять по своим
}

local last_shot_time = 0
local is_delayed = false

local function on_create_move(cmd)
    if not CONFIG.enabled then return end

    -- Проверка зажатия клавиши через стандартный интерфейс ввода софта
    if not input.is_key_down(CONFIG.key) then
        is_delayed = false
        return
    end

    if not engine.is_in_game() then return end
    
    local local_player = entity_list.get_local_player()
    if not local_player or not local_player:is_alive() then return end

    -- Используем базовую трассировку луча из глаз игрока (работает везде)
    local trace = local_player:get_eye_trace()
    if not trace or not trace.entity then 
        is_delayed = false
        return 
    end

    local target = trace.entity

    -- Проверяем, что перед нами живой игрок
    if not target:is_player() or not target:is_alive() then
        is_delayed = false
        return
    end

    -- Проверка на команду
    if CONFIG.ignore_teammates and target:get_team() == local_player:get_team() then
        is_delayed = false
        return
    end

    -- Логика задержки выстрела
    local current_time = global_vars.current_time() * 1000
    local delay_value = CONFIG.delay

    if delay_value > 0 then
        if not is_delayed then
            last_shot_time = current_time
            is_delayed = true
        end

        if current_time - last_shot_time < delay_value then
            return
        end
    end

    -- Имитируем нажатие выстрела (IN_ATTACK)
    cmd.buttons = bit.bor(cmd.buttons, 1)
    is_delayed = false
end

callbacks.register("create_move", on_create_move)
