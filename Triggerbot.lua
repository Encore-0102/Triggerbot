local ui_enabled = menu.add_checkbox("Advanced Triggerbot", "Enable Triggerbot")
local ui_key = menu.add_keybind("Advanced Triggerbot", "Triggerbot Key")
local ui_delay = menu.add_slider_int("Advanced Triggerbot", "Shot Delay (ms)", 0, 500)
local ui_hitchance = menu.add_slider_int("Advanced Triggerbot", "Hitchance (%)", 0, 100)
local ui_team_check = menu.add_checkbox("Advanced Triggerbot", "Ignore Teammates")

local ui_flash_check = menu.add_checkbox("Advanced Triggerbot", "Anti-Flash Check")
local ui_smoke_check = menu.add_checkbox("Advanced Triggerbot", "Anti-Smoke Check")

local ui_autowall = menu.add_checkbox("Advanced Triggerbot", "Enable Autowall")
local ui_min_damage = menu.add_slider_int("Advanced Triggerbot", "Min Autowall Damage", 1, 100)

local ui_hitboxes = menu.add_multi_combobox("Advanced Triggerbot", "Target Hitboxes", {"Head", "Chest", "Stomach", "Arms", "Legs"})

local last_shot_time = 0
local is_delayed = false

local function get_target_hitboxes()
    local hitboxes = {}
    if ui_hitboxes:get(1) then table.insert(hitboxes, 0) end 
    if ui_hitboxes:get(2) then 
        table.insert(hitboxes, 1)
        table.insert(hitboxes, 2)
    end
    if ui_hitboxes:get(3) then table.insert(hitboxes, 3) end 
    if ui_hitboxes:get(4) then 
        table.insert(hitboxes, 4)
        table.insert(hitboxes, 5)
    end
    if ui_hitboxes:get(5) then 
        table.insert(hitboxes, 6)
        table.insert(hitboxes, 7)
    end
    return hitboxes
end

local function on_create_move(cmd)
    if not ui_enabled:get() or not ui_key:get_state() then
        is_delayed = false
        return
    end

    if not engine.is_in_game() then return end
    local local_player = entity_list.get_local_player()
    if not local_player or not local_player:is_alive() then return end

    if ui_flash_check:get() then
        if local_player:get_flash_alpha() > 50 then
            is_delayed = false
            return
        end
    end

    local eye_pos = local_player:get_eye_position()
    local view_angles = cmd.viewangles

    local players = entity_list.get_players()
    for i = 1, #players do
        local target = players[i]

        if target and target:is_player() and target:is_alive() and not target:is_dormant() then
            
            local is_enemy = target:get_team() ~= local_player:get_team()
            if is_enemy or not ui_team_check:get() then
                
                local hitboxes_to_scan = get_target_hitboxes()
                
                for h = 1, #hitboxes_to_scan do
                    local hitbox_id = hitboxes_to_scan[h]
                    local hitbox_pos = target:get_hitbox_position(hitbox_id)
                    
                    if hitbox_pos then
                        if math.is_aiming_at_point(eye_pos, view_angles, hitbox_pos) then
                            
                            local trace_data = utils.trace_bullet(local_player, eye_pos, hitbox_pos)
                            
                            if trace_data then
                                if not trace_data.is_visible and not ui_autowall:get() then
                                    is_delayed = false
                                    return
                                end

                                if not trace_data.is_visible and ui_autowall:get() then
                                    if trace_data.damage < ui_min_damage:get() then
                                        is_delayed = false
                                        return 
                                    end
                                end

                                if ui_smoke_check:get() then
                                    if utils.line_goes_through_smoke(eye_pos, hitbox_pos) then
                                        is_delayed = false
                                        return
                                    end
                                end

                                local weapon = local_player:get_active_weapon()
                                if weapon then
                                    if weapon:get_hitchance() < ui_hitchance:get() then 
                                        return 
                                    end
                                end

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

callbacks.register("create_move", on_create_move)
