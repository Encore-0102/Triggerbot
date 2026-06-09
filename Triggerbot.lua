-- Создание элементов интерфейса в меню чита
local menu_group = menu.create_group("Advanced Triggerbot")

local ui_enabled = menu_group:add_checkbox("Enable Triggerbot")
local ui_key = menu_group:add_keybind("Triggerbot Key")
local ui_delay = menu_group:add_slider_int("Shot Delay (ms)", 0, 500)
local ui_hitchance = menu_group:add_slider_int("Hitchance (%)", 0, 100)
local ui_team_check = menu_group:add_checkbox("Ignore Teammates")

-- Новые легит-проверки
local ui_flash_check = menu_group:add_checkbox("Anti-Flash Check")
local ui_smoke_check = menu_group:add_checkbox("Anti-Smoke Check")

-- Настройки прострела стен (Autowall)
local ui_autowall = menu_group:add_checkbox("Enable Autowall")
local ui_min_damage = menu_group:add_slider_int("Min Autowall Damage", 1, 100)

-- Таблица для выбора хитбоксов
local ui_hitboxes = menu_group:add_multi_combobox("Target Hitboxes", {"Head", "Chest", "Stomach", "Arms", "Legs"})

-- Переменные для контроля задержки
local last_shot_time = 0
local is_delayed = false

-- Вспомогательная функция для перевода выбранных UI-хитбоксов в ID движка CS2
local function get_target_hitboxes()
    local hitboxes = {}
    if ui_hitboxes:get(1) then table.insert(hitboxes, 0) end -- Head
    if ui_hitboxes:get(2) then -- Chest
        table.insert(hitboxes, 1)
        table.insert(hitboxes, 2)
    end
    if ui_hitboxes:get(3) then table.insert(hitboxes, 3) end -- Stomach
    if ui_hitboxes:get(4) then -- Arms
        table.insert(hitboxes, 4)
        table.insert(hitboxes, 5)
    end
    if ui_hitboxes:get(5) then -- Legs
        table.insert(hitboxes, 6)
        table.insert(hitboxes, 7)
    end
    return hitboxes
end

-- Основная функция обработки
local function on_create_move(cmd)
    if not ui_enabled:get() or not ui_key:get_state() then
        is_delayed = false
        return
    end

    if not engine.is_in_game() then return end
    local local_player = entity_list.get_local_player()
    if not local_player or not local_player:is_alive() then return end

    -- [Проверка 1] Если игрок ослеплен флешкой
    if ui_flash_check:get() then
        -- Проверяем уровень ослепления (высчитывается по длительности/альфе экрана в API софта)
        if local_player:get_flash_alpha() > 50 then
            is_delayed = false
            return
        end
    end

    -- Получаем позицию глаз локального игрока и углы обзора
    local eye_pos = local_player:get_eye_position()
    local view_angles = cmd.viewangles

    -- Перебираем всех игроков на сервере
    local players = entity_list.get_players()
    for i = 1, #players do
        local target = players[i]

        -- Проверка валидности цели
        if target and target:is_player() and target:is_alive() and not target:is_dormant() then
            
            -- Проверка на союзников
            local is_enemy = target:get_team() ~= local_player:get_team()
            if is_enemy or not ui_team_check:get() then
                
                -- Получаем список выбранных хитбоксов для сканирования
                local hitboxes_to_scan = get_target_hitboxes()
                
                for h = 1, #hitboxes_to_scan do
                    local hitbox_id = hitboxes_to_scan[h]
                    local hitbox_pos = target:get_hitbox_position(hitbox_id)
                    
                    if hitbox_pos then
                        -- Проверяем, наведен ли наш прицел математически на этот хитбокс
                        if math.is_aiming_at_point(eye_pos, view_angles, hitbox_pos) then
                            
                            -- Вызываем функцию Autowall/TraceRay чита для симуляции прострела и урона
                            local trace_data = utils.trace_bullet(local_player, eye_pos, hitbox_pos)
                            
                            if trace_data then
                                -- [Проверка 2] Если враг за стеной, но авто-вол выключен — выходим
                                if not trace_data.is_visible and not ui_autowall:get() then
                                    is_delayed = false
                                    return
                                end

                                -- [Проверка 3] Если враг за стеной и авто-вол включен — сверяем урон
                                if not trace_data.is_visible and ui_autowall:get() then
                                    if trace_data.damage < ui_min_damage:get() then
                                        is_delayed = false
                                        return -- Урон слишком мал, не стреляем
                                    end
                                end

                                -- [Проверка 4] Нахождение врага в дыму
                                if ui_smoke_check:get() then
                                    -- Функция API проверяет, пересекает ли линия между точками хоть один дым
                                    if utils.line_goes_through_smoke(eye_pos, hitbox_pos) then
                                        is_delayed = false
                                        return
                                    end
                                end

                                -- [Проверка 5] Проверка шанса попадания (Hitchance)
                                local weapon = local_player:get_active_weapon()
                                if weapon then
                                    if weapon:get_hitchance() < ui_hitchance:get() then 
                                        return 
                                    end
                                end

                                -- Логика задержки выстрела
                                local current_time = global_vars.current_time() * 1000
                                local delay_value = ui_delay:get()

                                if delay_value > 0 then
                                    if not is_delayed then
                                        last_shot_time = current_time
                                        is_delayed = true
                                    end

                                    if current_time - last_shot_time < delay_value then
                                        return
                                    end
                                end

                                -- Производим выстрел сквозь стену или напрямую
                                cmd.buttons = bit.bor(cmd.buttons, 1)
                                is_delayed = false
                                return -- Выстрел сделан, выходим из цикла
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Регистрация функции в основном цикле чита
callbacks.register("create_move", on_create_move)
