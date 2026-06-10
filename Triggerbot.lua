-- НАСТРОЙКИ СКРИПТА (Изменяйте значения здесь через Блокнот)
local CONFIG = {
    enabled = true,            -- true — скрипт включен, false — выключен
    key = 0x06,                -- Код кнопки активации (0x06 — это боковая кнопка мыши MOUSE5, 0x12 — ALT, 0x01 — ЛКМ)
    delay = 80,                -- Задержка перед выстрелом в миллисекундах (ms)
    hitchance = 50,            -- Минимальный шанс попадания (от 0 до 100)
    ignore_teammates = true,   -- true — не стрелять по своим, false — стрелять по всем
    
    anti_flash = true,         -- true — не стрелять, если вы ослеплены флешкой
    anti_smoke = true,         -- true — не стрелять, если враг находится внутри или за дымом
    
    autowall = true,           -- true — автоматически стрелять сквозь простреливаемые стены
    min_damage = 20,           -- Минимальный урон для прострела сквозь стену
    
    -- Выбор хитбоксов для стрельбы (true — включен, false — выключен)
    hitboxes = {
        head = true,
        chest = true,
        stomach = true,
        arms = false,
        legs = false
    }
}

-- Переменные для контроля задержки
local last_shot_time = 0
local is_delayed = false

-- Вспомогательная функция для перевода таблицы настроек в ID хитбоксов движка
local function get_target_hitboxes()
    local hitboxes = {}
    if CONFIG.hitboxes.head then table.insert(hitboxes, 0) end 
    if CONFIG.hitboxes.chest then 
        table.insert(hitboxes, 1)
        table.insert(hitboxes, 2)
    end
    if CONFIG.hitboxes.stomach then table.insert(hitboxes, 3) end 
    if CONFIG.hitboxes.arms then 
        table.insert(hitboxes, 4)
        table.insert(hitboxes, 5)
    end
    if CONFIG.hitboxes.legs then 
        table.insert(hitboxes, 6)
        table.insert(hitboxes, 7)
    end
    return hitboxes
end

-- Основная функция обработки
local function on_create_move(cmd)
    -- Проверяем, активен ли скрипт в конфигурации
    if not CONFIG.enabled then return end

    -- Проверка нажатия горячей клавиши (используем встроенный объект ввода input)
    if not input.is_key_down(CONFIG.key) then
        is_delayed = false
        return
    end

    -- Проверка нахождения в игре и состояния персонажа
    if not engine.is_in_game() then return end
    local local_player = entity_list.get_local_player()
    if not local_player or not local_player:is_alive() then return end

    -- Проверка на ослепление флешкой
    if CONFIG.anti_flash then
        if local_player:get_flash_alpha() > 50 then
            is_delayed = false
            return
        end
    end

    local eye_pos = local_player:get_eye_position()
    local view_angles = cmd.viewangles

    -- Получаем список игроков на сервере
    local players = entity_list.get_players()
    for i = 1, #players do
        local target = players[i]

        if target and target:is_player() and target:is_alive() and not target:is_dormant() then
            
            local is_enemy = target:get_team() ~= local_player:get_team()
            if is_enemy or not CONFIG.ignore_teammates then
                
                local hitboxes_to_scan = get_target_hitboxes()
                
                for h = 1, #hitboxes_to_scan do
                    local hitbox_id = hitboxes_to_scan[h]
                    local hitbox_pos = target:get_hitbox_position(hitbox_id)
                    
                    if hitbox_pos then
                        -- Математическая проверка наведения прицела на точку хитбокса
                        if math.is_aiming_at_point(eye_pos, view_angles, hitbox_pos) then
                            
                            -- Трассировка пули для определения видимости и урона
                            local trace_data = utils.trace_bullet(local_player, eye_pos, hitbox_pos)
                            
                            if trace_data then
                                -- Если враг за стеной, а прострел выключен
                                if not trace_data.is_visible and not CONFIG.autowall then
                                    is_delayed = false
                                    return
                                end

                                -- Проверка минимального урона при авто-простреле
                                if not trace_data.is_visible and CONFIG.autowall then
                                    if trace_data.damage < CONFIG.min_damage then
                                        is_delayed = false
                                        return 
                                    end
                                end

                                -- Проверка наведения через дым
                                if CONFIG.anti_smoke then
                                    if utils.line_goes_through_smoke(eye_pos, hitbox_pos) then
                                        is_delayed = false
                                        return
                                    end
                                end

                                -- Проверка шанса попадания (Hitchance) оружия
                                local weapon = local_player:get_active_weapon()
                                if weapon then
                                    if weapon:get_hitchance() < CONFIG.hitchance then 
                                        return 
                                    end
                                end

                                -- Вычисление задержки перед выстрелом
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

                                -- Добавление команды выстрела в структуру движения
                                cmd.buttons = bit.bor(cmd.buttons, 1)
                                is_delayed = false
                                return 
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Регистрация функции в цикле обработки движений
callbacks.register("create_move", on_create_move)
