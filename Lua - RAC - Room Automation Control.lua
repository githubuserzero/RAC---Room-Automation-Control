-- RAC - Room Automation Control
-- Overview for Room/Sensor temp/gas composition and pressure
-- includes warnings for "bad" gases in atmosphere
-- AirCon & Filtration automation for powersaving
-- Vent settings overview for mode/pressure
-- easy setup through dropdowns to choose devices
-- 30.03.2026 - added light version of LC - Light Control  

local surfaces = {
    main = ss.ui.surface("main"),
    devices = ss.ui.surface("devices"),
    settings = ss.ui.surface("settings"),
}

local s = surfaces.main
local view = "main"
local screen = s:size()
local W = screen.w
local H = screen.h
local tick = 0
local elapsed = 0

-- =============== CONSTANTS ===============
local LT              = ic.enums.LogicType
local LST             = ic.enums.LogicSlotType
local LBM             = ic.enums.LogicBatchMethod
local hash            = ic.hash
local batch_read      = ic.batch_read
local batch_write     = ic.batch_write
local batch_read_name      = ic.batch_read_name
local batch_write_name     = ic.batch_write_name
local batch_read_slot_name = ic.batch_read_slot_name

-- =============== States ===============
local oxygen_level = 33
local nitrogen_level = 33
local carbon_dioxide_level = 33
local nitrous_level = 33
local pol_level = 33
local methane_level = 33
local temp_room = 33
local press_room = 33
local temp_room_raw = 273.15
local get_press = 0

-- Warnings
local no2_visible = "false"
local pol_visible = "false"
local methane_visible = "false"
local h2_visible = "false"
local n2h4_visible = "false"
local he_visible = "false"
local hcl_visible = "false"
local sil_visible = "false"
local ozone_visible = "false"
local h2_level = 0
local n2h4_level = 0
local he_level = 0
local hcl_level = 0
local sil_level = 0
local ozone_level = 0

local button_visible_auto = "false"
local button_visible_off = "false"
local button_visible_on = "false"

local COLOR_DEVICE_MISSING = "#2b0f0f"


-- Memory allocation sheet
-- 0 = debug
-- 1 = sounds
-- 2 = warning lights
-- 3 = filtration/aircon pipe safety
-- 4 =
-- 5 =
-- 6 =
-- 7 =
-- 8 =
-- 9 =
-- 10 =
-- 10 - 19 = Prefabs / Namehashes
-- 20 = Filtration On/Off, Auto
-- 21 = AirCon Powersafemode
-- 22 = Vent 1 Mode
-- 23 = Vent 2 Mode
-- 32 = Gas Sensor Prefab
-- 33 = Gas Sensor Namehash
-- 34 = Warning Lights Prefab
-- 35 = Warning Lights Namehash

local MEM_DEBUG = 0
local MEM_SOUNDS = 1
local MEM_WARNING_LIGHTS = 2

local MEM_PREFAB_VENT1 = 10
local MEM_NAMEHASH_VENT1 = 11
local MEM_PREFAB_VENT2 = 12
local MEM_NAMEHASH_VENT2 = 13
local MEM_PREFAB_AIRCON = 14
local MEM_NAMEHASH_AIRCON = 15
local MEM_PREFAB_FILTER = 16
local MEM_NAMEHASH_FILTER = 17
local MEM_FILTER_MODE = 20
local MEM_AIRCON_MODE = 21
local MEM_VENT1_MODE = 22
local MEM_VENT2_MODE = 23
local MEM_PREFAB_SENSOR = 32
local MEM_NAMEHASH_SENSOR = 33
local MEM_PREFAB_LIGHTS = 34
local MEM_NAMEHASH_LIGHTS = 35

-- Light Automation Persistent Memory (Starting at 100)
local MEM_LIGHT_BASE = 100 -- 100-139 for 20 Light Prefab/Namehash pairs
local MEM_OCCUPANCY_PREFAB = 140
local MEM_OCCUPANCY_NAMEHASH = 141
local MEM_LIGHT_DELAY_ON = 142
local MEM_LIGHT_DELAY_OFF = 143
local MEM_LIGHT_ROW_DELAY = 144
local MEM_LIGHT_MODE = 145 -- 0: Random, 1: Ascending, 2: Descending

local settings_dropdown_selected = {
    sensor = 0,
    lights = 0,
    vent1 = 0,
    vent2 = 0,
    aircon = 0,
    filter = 0,
}

local settings_dropdown_open = {
    sensor = "false",
    lights = "false",
    vent1 = "false",
    vent2 = "false",
    aircon = "false",
    filter = "false",
    occupancy = "false",
}

-- Light Settings Tab Logic
local settings_active_tab = "devices" -- devices, light1, light2, light_config
for i = 1, 20 do
    settings_dropdown_open["light" .. i] = "false"
end

-- Light Automation State
local L_STATE = { IDLE = 0, WAIT_ON = 1, LIGHTING_ON = 2, ACTIVE = 3, WAIT_OFF = 4, LIGHTING_OFF = 5 }
local light_auto = {
    state = L_STATE.IDLE,
    timer = 0,
    sequence = {},
    seq_index = 0,
    last_sensor_val = 0,
}

local aircon_prefabs = {
    [hash("StructureAirConditioner")] = true,
    [hash("StructureAirConditionerMirrored")] = true,
}

local filtration_prefabs = {
    [hash("StructureFiltration")] = true,
    [hash("StructureFiltrationMirrored")] = true,
}

local vent_prefabs = {
    [hash("StructurePoweredVentLarge")] = true,
    [hash("StructurePoweredVent")] = true,
    [hash("StructureActiveVent")] = true,
}

local sensor_prefabs = {
    [hash("StructureGasSensor")] = true,
}

local warning_light_prefabs = {
    [hash("StructureFlashingLight")] = true,
}

local light_prefabs = {
    [hash("StructureSpotlight")] = true,
    [hash("StructureWallLight")] = true,
    [hash("StructureDiode")] = true,
    [hash("StructureLightLong")] = true,
    [hash("StructureLightLongAngled")] = true,
    [hash("StructureLightLongWide")] = true,
    [hash("StructureDiodeSlide")] = true,
    [hash("StructureWallLightBattery")] = true,
    [hash("StructureLightRound")] = true,
    [hash("StructureLightRoundAngled")] = true,
    [hash("StructureLightRoundSmall")] = true,
    [hash("StructureGlowLight")] = true,
    [hash("StructureGlowLight2")] = true,
    [hash("StructureGlowLightSmall")] = true,
    [hash("StructureGrowLight")] = true,
    [hash("StructureGrowlightLarge")] = true,
}

local occupancy_sensor_prefabs = {
    [hash("StructureOccupancySensor")] = true,
}
local currenttime = 0

ui_needs_rebuild = {
    main = true,
    devices = true,
    settings = true,
}
last_rendered_view = nil
ui_handles = {
    main = {},
    devices = {},
    settings = {},
}

function remember_ui_handle(view_name, id, handle)
    if ui_handles[view_name] == nil then
        ui_handles[view_name] = {}
    end
    ui_handles[view_name][id] = handle
end

function set_ui_props(view_name, id, props)
    local bucket = ui_handles[view_name]
    if bucket == nil then return end
    local handle = bucket[id]
    if handle == nil then return end
    handle:set_props(props)
end

function set_ui_style(view_name, id, style)
    local bucket = ui_handles[view_name]
    if bucket == nil then return end
    local handle = bucket[id]
    if handle == nil then return end
    handle:set_style(style)
end

-- =============== MEM Functions ===============
local function write(address, value)
    mem_write(address, value)
end

local function read(address)
    return mem_read(address) or 0
end

local function selected_prefab(mem_slot)
    local prefab = tonumber(read(mem_slot)) or 0
    if prefab == 0 then return nil end
    return prefab
end

local function selected_namehash(mem_slot)
    local namehash = tonumber(read(mem_slot)) or 0
    if namehash == 0 then return nil end
    return namehash
end

local function selected_hash_pair(prefab_mem_slot, namehash_mem_slot)
    local prefab = selected_prefab(prefab_mem_slot)
    local namehash = selected_namehash(namehash_mem_slot)
    if prefab == nil or namehash == nil then return nil, nil end
    return prefab, namehash
end

local function has_hash_pair(prefab, namehash)
    return (tonumber(prefab) or 0) ~= 0 and (tonumber(namehash) or 0) ~= 0
end

local function set_named_on(prefab, namehash, value)
    if not has_hash_pair(prefab, namehash) then return false end
    batch_write_name(prefab, namehash, LT.On, value)
    return true
end

local function set_warning_lights(value)
    local prefab, namehash = selected_hash_pair(MEM_PREFAB_LIGHTS, MEM_NAMEHASH_LIGHTS)
    if prefab == nil or namehash == nil then return false end
    batch_write_name(prefab, namehash, LT.On, value)
    return true
end

local function reset_sensor_values()
    oxygen_level = 0
    nitrogen_level = 0
    carbon_dioxide_level = 0
    nitrous_level = 0
    pol_level = 0
    methane_level = 0
    temp_room = nil
    press_room = nil
    temp_room_raw = 273.15
    get_press = 0
end

local function device_list_safe()
    local ok, devices = pcall(device_list)
    if not ok or type(devices) ~= "table" then return {} end
    return devices
end

local function read_gas_ratio_pct(prefab, namehash, logic_name)
    local logic_type = LT[logic_name]
    if logic_type == nil then return 0 end
    return (batch_read_name(prefab, namehash, logic_type, LBM.Average) or 0) * 100
end

-- =============== Logs & util functions ===============
local function time()
    gt = util.game_time()
    gtH = math.floor(gt / 3600)
    gtM = math.floor((gt % 3600) / 60)
    gtS = math.floor(gtM / 60)
    return gtH, gtM, gtS
end

local function log_action(message)
    time()
    print("[RoomControl] H" .. gtH .. " : M" .. gtM .. " | " .. tostring(message))
end

function request_view(name)
    local desired = name or "main"
    if surfaces[desired] == nil then
        desired = "main"
    end
    set_view(desired)
end

local function fmt(v, decimals)
    if v == nil then return "--" end
    decimals = decimals or 1
    return string.format("%." .. decimals .. "f", v)
end

-- =============== Check button state ===============
local function checkbuttons()
    DEBUGSTATE = read(0)
    debugvalue = (DEBUGSTATE == 1)
    SOUNDS = read(1)
    soundvalue = (SOUNDS == 1)
    WARNINGLIGHTS = read(2)
    lightvalue = (WARNINGLIGHTS == 1)
    return DEBUGSTATE, debugvalue, SOUNDS, soundvalue, WARNINGLIGHTS, lightvalue
end

-- FIXME
function serialize()
    local state = {
        view = view,
    }

    local ok, json = pcall(util.json.encode, state)
    if not ok then
        return nil
    end

    return json
end

function deserialize(blob)
    if type(blob) ~= "string" or blob == "" then
        return
    end

    local ok, decoded = pcall(util.json.decode, blob)
    if not ok or type(decoded) ~= "table" then
        return
    end

    if type(decoded.view) == "string" then view = decoded.view end

    if type(set_view) == "function" then
        pcall(function() set_view(view) end)
    end
end

-- =============== Fetch all needed data ===============
local function get_hash_data()
    prefab_sensor = read(MEM_PREFAB_SENSOR)
    namehash_sensor = read(MEM_NAMEHASH_SENSOR)

    prefab_lights = read(MEM_PREFAB_LIGHTS)
    namehash_lights = read(MEM_NAMEHASH_LIGHTS)

    prefab_vent1 = read(MEM_PREFAB_VENT1)
    namehash_vent1 = read(MEM_NAMEHASH_VENT1)
    prefab_1_name = (prefab_vent1 ~= 0 and prefab_vent1 ~= nil) and prefab_name(prefab_vent1) or "Not Set"

    prefab_vent2 = read(MEM_PREFAB_VENT2)
    namehash_vent2 = read(MEM_NAMEHASH_VENT2)
    prefab_2_name = (prefab_vent2 ~= 0 and prefab_vent2 ~= nil) and prefab_name(prefab_vent2) or "Not Set"

    prefab_aircon = read(MEM_PREFAB_AIRCON)
    namehash_aircon = read(MEM_NAMEHASH_AIRCON)
    prefab_3_name = (prefab_aircon ~= 0 and prefab_aircon ~= nil) and prefab_name(prefab_aircon) or "Not Set"

    prefab_filter = read(MEM_PREFAB_FILTER)
    namehash_filter = read(MEM_NAMEHASH_FILTER)
    prefab_4_name = (prefab_filter ~= 0 and prefab_filter ~= nil) and prefab_name(prefab_filter) or "Not Set"

    return prefab_sensor, namehash_sensor, prefab_lights, namehash_lights, prefab_vent1, namehash_vent1, prefab_1_name, prefab_vent2, namehash_vent2, prefab_2_name, prefab_aircon, namehash_aircon, prefab_3_name, prefab_filter, namehash_filter, prefab_4_name
end

local function get_sensordata()
    if not has_hash_pair(prefab_sensor, namehash_sensor) then
        reset_sensor_values()
        no2_visible = "false"
        methane_visible = "false"
        pol_visible = "false"
        h2_visible = "false"
        n2h4_visible = "false"
        he_visible = "false"
        hcl_visible = "false"
        sil_visible = "false"
        ozone_visible = "false"
        -- Reset new gas levels
        methane_level = 0
        h2_level = 0
        n2h4_level = 0
        he_level = 0
        hcl_level = 0
        sil_level = 0
        ozone_level = 0
        return oxygen_level, nitrogen_level, carbon_dioxide_level, nitrous_level, pol_level, methane_level, temp_room, press_room, temp_room_raw, get_press
    end

    local ratio_oxy = batch_read_name(prefab_sensor, namehash_sensor, LT.RatioOxygen, LBM.Average)
    oxygen_level = ratio_oxy * 100
    local ratio_nitro = batch_read_name(prefab_sensor, namehash_sensor, LT.RatioNitrogen, LBM.Average)
    nitrogen_level = ratio_nitro * 100
    local ratio_co2 = batch_read_name(prefab_sensor, namehash_sensor, LT.RatioCarbonDioxide, LBM.Average)
    carbon_dioxide_level = ratio_co2 * 100
    local ratio_no2 = batch_read_name(prefab_sensor, namehash_sensor, LT.RatioNitrousOxide, LBM.Average)
    nitrous_level = ratio_no2 * 100
    methane_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioMethane")
    local ratio_pol = batch_read_name(prefab_sensor, namehash_sensor, LT.RatioPollutant, LBM.Average)
    pol_level = ratio_pol * 100
    h2_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioHydrogen")
    n2h4_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioHydrazine")
    he_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioHelium")
    hcl_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioHydrochloricAcid")
    sil_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioSilanol")
    ozone_level = read_gas_ratio_pct(prefab_sensor, namehash_sensor, "RatioOzone")
    
    local get_temp = batch_read_name(prefab_sensor, namehash_sensor, LT.Temperature, LBM.Average)
    temp_room_raw = get_temp
    temp_room = fmt(util.temp(temp_room_raw, K, C))

    local get_press_raw = batch_read_name(prefab_sensor, namehash_sensor, LT.Pressure, LBM.Average)
    get_press = get_press_raw
    press_room = fmt(get_press)

    return oxygen_level, nitrogen_level, carbon_dioxide_level, nitrous_level, pol_level, methane_level, temp_room, press_room, temp_room_raw, get_press, h2_level, n2h4_level, he_level, hcl_level, sil_level, ozone_level
end

-- Checking for X, methane or NO2 and set warning text & color
local function check_warning()
    if nitrous_level > 0 then
        no2_visible = "true"
    elseif nitrous_level == 0 then
        no2_visible = "false"
    end
    if pol_level > 0 then
        pol_visible = "true"
    elseif pol_level == 0 then
        pol_visible = "false"
    end
    
    -- Check new gases
    if methane_level > 0 then
        methane_visible = "true"
    else
        methane_visible = "false"
    end
    if h2_level > 0 then
        h2_visible = "true"
    else
        h2_visible = "false"
    end
    if n2h4_level > 0 then
        n2h4_visible = "true"
    else
        n2h4_visible = "false"
    end
    if he_level > 0 then
        he_visible = "true"
    else
        he_visible = "false"
    end
    if hcl_level > 0 then
        hcl_visible = "true"
    else
        hcl_visible = "false"
    end
    if sil_level > 0 then
        sil_visible = "true"
    else
        sil_visible = "false"
    end
    if ozone_level > 0 then
        ozone_visible = "true"
    else
        ozone_visible = "false"
    end

    local has_warning = nitrous_level > 0 or methane_level > 0 or pol_level > 0 or 
                        h2_level > 0 or n2h4_level > 0 or he_level > 0 or 
                        hcl_level > 0 or sil_level > 0 or ozone_level > 0

    -- Play sounds if Alerts toggle true or flashlights when flashlights true
    if has_warning then
        if SOUNDS == 1 then
            ss.play_sound(ss.sounds.alerts.Warning)
        end
        if WARNINGLIGHTS == 1 then
            set_warning_lights(1)
        end
    else
        if SOUNDS == 1 then
            ss.stop_all_sounds()
        end
        if WARNINGLIGHTS == 1 then
            set_warning_lights(0)
        end
    end

    return methane_visible, pol_visible, no2_visible
end

-- Check current temp and set color depending on it
-- with k to c conversation
local function tempcolor(value)
    local valuec = value - 273.15
    if valuec >= 44 then return "#e60000" end
    if valuec >= 30 then return "#ffbe3b" end
    if valuec >= 15 then return "#00aaff" end
    return "#140cff"
end
-- without conversation
local function tempsettingcolor(value)
    if value == nil then return "#666666" end
    if value >= 44 then return "#e60000" end
    if value >= 30 then return "#ffbe3b" end
    if value >= 15 then return "#00aaff" end
    return "#140cff"
end

-- percent color filtration
local function pctcolor(value)
    if value == nil then return "#666666" end
    if value >= 90 then return "#13e600" end
    if value >= 65 then return "#ffbe3b" end
    if value >= 35 then return "#ff8c00" end
    return "#ff0c0c"
end

-- Check current press and set color depending on it
local function pressc(valuec)
    if valuec == nil then return "#666666" end
    if valuec >= 50 then return "#13e600" end
    if valuec >= 30 then return "#ffbe3b" end
    if valuec >= 5 then return "#bf5f00" end
    return "#ff0c0c"
end

-- Read AirCon stuff
local function read_aircon()
    if not has_hash_pair(prefab_aircon, namehash_aircon) then
        temp_setting = nil
        op_temp_eff = 0
        temp_diff_eff = 0
        press_eff = 0
        aircon_button_visible_auto = "#222020"
        aircon_button_visible_off = "#222020"
        aircon_button_visible_on = "#222020"
        aircon_color = COLOR_DEVICE_MISSING
        return temp_setting, op_temp_eff, temp_diff_eff, press_eff, aircon_button_visible_auto, aircon_button_visible_off, aircon_button_visible_on, aircon_color
    end

    local read_temp_setting = batch_read_name(prefab_aircon, namehash_aircon, LT.Setting, LBM.Average)
    local read_op_temp_eff = batch_read_name(prefab_aircon, namehash_aircon, LT.OperationalTemperatureEfficiency, LBM.Average)
    local read_temp_diff_eff = batch_read_name(prefab_aircon, namehash_aircon, LT.TemperatureDifferentialEfficiency, LBM.Average)
    local read_press_eff = batch_read_name(prefab_aircon, namehash_aircon, LT.PressureEfficiency, LBM.Average)

    temp_setting = read_temp_setting - 273.15
    op_temp_eff = read_op_temp_eff * 100
    temp_diff_eff = read_temp_diff_eff * 100
    press_eff = read_press_eff * 100

    local read_onoff_state_aircon = read(21)
    local temp_setting_auto_minus = temp_setting - 2
    local temp_setting_auto_plus = temp_setting + 2
    
    if read_onoff_state_aircon == 2 then
        aircon_button_visible_auto = "#33a22b"
        aircon_button_visible_off = "#222020"
        aircon_button_visible_on = "#222020"

        if has_hash_pair(prefab_sensor, namehash_sensor) and tonumber(temp_room) ~= nil and tonumber(temp_room) > temp_setting_auto_plus then
            batch_write_name(prefab_aircon, namehash_aircon, LT.On, 1)
            batch_write_name(prefab_aircon, namehash_aircon, LT.Mode, 1)
        elseif has_hash_pair(prefab_sensor, namehash_sensor) and tonumber(temp_room) ~= nil and tonumber(temp_room) < temp_setting_auto_minus then
            batch_write_name(prefab_aircon, namehash_aircon, LT.On, 1)
            batch_write_name(prefab_aircon, namehash_aircon, LT.Mode, 1)
        elseif has_hash_pair(prefab_sensor, namehash_sensor) then
            batch_write_name(prefab_aircon, namehash_aircon, LT.On, 0)
        end

    elseif read_onoff_state_aircon == 1 then
        aircon_button_visible_auto = "#222020"
        aircon_button_visible_off = "#222020"
        aircon_button_visible_on = "#33a22b"
        if has_hash_pair(prefab_aircon, namehash_aircon) then
            batch_write_name(prefab_aircon, namehash_aircon, LT.On, 1)
            batch_write_name(prefab_aircon, namehash_aircon, LT.Mode, 1)
        end
    else
        aircon_button_visible_auto = "#222020"
        aircon_button_visible_off = "#33a22b"
        aircon_button_visible_on = "#222020"
        if has_hash_pair(prefab_aircon, namehash_aircon) then
            batch_write_name(prefab_aircon, namehash_aircon, LT.On, 0)
        end
    end

    if has_hash_pair(prefab_aircon, namehash_aircon) then
        local read_state = batch_read_name(prefab_aircon, namehash_aircon, LT.On, LBM.Average)
        if read_state == 1 then
            aircon_color = "#33a22b"
        else aircon_color = "#b61a1a" end
    end

    return temp_setting, op_temp_eff, temp_diff_eff, press_eff, aircon_button_visible_auto, aircon_button_visible_off, aircon_button_visible_on, aircon_color
end
-- Write temperature setting for aircon
local function write_temp(v)
    if not has_hash_pair(prefab_aircon, namehash_aircon) then return end
    local cur_setting = batch_read_name(prefab_aircon, namehash_aircon, LT.Setting, LBM.Average)
    local value = cur_setting + v
    batch_write_name(prefab_aircon, namehash_aircon, LT.Setting, value)
end

local function write_temp_value(v)
    if not has_hash_pair(prefab_aircon, namehash_aircon) then return end
    local value = v + 273.15
    batch_write_name(prefab_aircon, namehash_aircon, LT.Setting, value)
end

-- Read slot status from filtration / set button color state and, if pipe safety true, set on/off pressure levels
local function read_filter()
    if not has_hash_pair(prefab_filter, namehash_filter) then
        read_slot1 = 0
        read_slot2 = 0
        button_visible_auto = "#222020"
        button_visible_off = "#222020"
        button_visible_on = "#222020"
        filter_color = COLOR_DEVICE_MISSING
        return read_slot1, read_slot2, button_visible_on, button_visible_off, button_visible_auto, filter_color
    end

    read_slot1 = batch_read_slot_name(prefab_filter, namehash_filter, 0, LST.Quantity, LBM.Average)
    read_slot2 = batch_read_slot_name(prefab_filter, namehash_filter, 1, LST.Quantity, LBM.Average)
    local read_outpress = batch_read_name(prefab_filter, namehash_filter, LT.PressureOutput, LBM.Average)

    local read_onoff_state = read(20)

    if read_onoff_state == 2 then
        button_visible_auto = "#33a22b"
        button_visible_off = "#222020"
        button_visible_on = "#222020"
        if not has_hash_pair(prefab_sensor, namehash_sensor) then
            -- No selected sensor: keep auto selected, but do not control filtration.
        elseif methane_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif pol_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif nitrous_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif h2_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif n2h4_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif he_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif hcl_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif sil_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        elseif ozone_level > 0 then
            if has_hash_pair(prefab_filter, namehash_filter) then
                if read_outpress > 30000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
                elseif read_outpress < 20000 then
                    batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
                end
            end
        else
            if has_hash_pair(prefab_filter, namehash_filter) then
                batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
            end
        end
    elseif read_onoff_state == 1 then
        button_visible_auto = "#222020"
        button_visible_off = "#222020"
        button_visible_on = "#33a22b"
        if has_hash_pair(prefab_filter, namehash_filter) then
            if read_outpress > 30000 then
                batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
            elseif read_outpress < 20000 then
                batch_write_name(prefab_filter, namehash_filter, LT.On, 1)
            end
        end
    else
        button_visible_auto = "#222020"
        button_visible_off = "#33a22b"
        button_visible_on = "#222020"
        if has_hash_pair(prefab_filter, namehash_filter) then
            batch_write_name(prefab_filter, namehash_filter, LT.On, 0)
        end
    end

    if has_hash_pair(prefab_filter, namehash_filter) then
        local read_state = batch_read_name(prefab_filter, namehash_filter, LT.On, LBM.Average)
        if read_state == 1 then
            filter_color = "#33a22b"
        else filter_color = "#b61a1a" end
    end

    return read_slot1, read_slot2, button_visible_on, button_visible_off, button_visible_auto, filter_color
end

-- Read and set vent settings/mode
local function read_vents()
    if has_hash_pair(prefab_vent1, namehash_vent1) then
        vent1_setting_current_internal = batch_read_name(prefab_vent1, namehash_vent1, LT.PressureInternal, LBM.Average)
        vent1_setting_current_external = batch_read_name(prefab_vent1, namehash_vent1, LT.PressureExternal, LBM.Average)
        vent1_setting_current_mode = batch_read_name(prefab_vent1, namehash_vent1, LT.Mode, LBM.Average)
        vent1_setting_current_state = batch_read_name(prefab_vent1, namehash_vent1, LT.On, LBM.Average)
    else
        vent1_setting_current_internal = nil
        vent1_setting_current_external = nil
        vent1_setting_current_mode = 0
        vent1_setting_current_state = 0
        vent1_color = COLOR_DEVICE_MISSING
        vent1_button_visible_auto = "#222020"
    end

    local read_onoff_state_vent1 = read(22)

    if has_hash_pair(prefab_vent1, namehash_vent1) and read_onoff_state_vent1 == 1 then
        vent1_button_visible_off = "#222020"
        vent1_button_visible_on = "#33a22b"
        batch_write_name(prefab_vent1, namehash_vent1, LT.Mode, 1)
    elseif has_hash_pair(prefab_vent1, namehash_vent1) then
        vent1_button_visible_off = "#33a22b"
        vent1_button_visible_on = "#222020"
        batch_write_name(prefab_vent1, namehash_vent1, LT.Mode, 0)
    else
        vent1_button_visible_off = "#222020"
        vent1_button_visible_on = "#222020"
    end

    if vent1_setting_current_state == 1 then
        vent1_color = "#33a22b"
        vent1_button_visible_auto = "#33a22b"
    elseif vent1_setting_current_state == 0 then
        vent1_color = "#b61a1a"
        vent1_button_visible_auto = "#222020"
    else
        vent1_color = COLOR_DEVICE_MISSING
        vent1_button_visible_auto = "#222020"
    end

    if has_hash_pair(prefab_vent2, namehash_vent2) then
        vent2_setting_current_internal = batch_read_name(prefab_vent2, namehash_vent2, LT.PressureInternal, LBM.Average)
        vent2_setting_current_external = batch_read_name(prefab_vent2, namehash_vent2, LT.PressureExternal, LBM.Average)
        vent2_setting_current_mode = batch_read_name(prefab_vent2, namehash_vent2, LT.Mode, LBM.Average)
        vent2_setting_current_state = batch_read_name(prefab_vent2, namehash_vent2, LT.On, LBM.Average)
    else
        vent2_setting_current_internal = nil
        vent2_setting_current_external = nil
        vent2_setting_current_mode = 0
        vent2_setting_current_state = 0
        vent2_color = COLOR_DEVICE_MISSING
        vent2_button_visible_auto = "#222020"
    end

    local read_onoff_state_vent2 = read(23)

    if has_hash_pair(prefab_vent2, namehash_vent2) and read_onoff_state_vent2 == 1 then
        vent2_button_visible_off = "#222020"
        vent2_button_visible_on = "#33a22b"
        batch_write_name(prefab_vent2, namehash_vent2, LT.Mode, 1)
    elseif has_hash_pair(prefab_vent2, namehash_vent2) then
        vent2_button_visible_off = "#33a22b"
        vent2_button_visible_on = "#222020"
        batch_write_name(prefab_vent2, namehash_vent2, LT.Mode, 0)
    else
        vent2_button_visible_off = "#222020"
        vent2_button_visible_on = "#222020"
    end

    if vent2_setting_current_state == 1 then
        vent2_color = "#33a22b"
        vent2_button_visible_auto = "#33a22b"
    elseif vent2_setting_current_state == 0 then
        vent2_color = "#b61a1a"
        vent2_button_visible_auto = "#222020"
    else
        vent2_color = COLOR_DEVICE_MISSING
        vent2_button_visible_auto = "#222020"
    end

    return vent1_setting_current_internal, vent1_setting_current_external, vent1_setting_current_mode, vent1_setting_current_state, vent1_button_visible_off, vent1_button_visible_on, vent1_color, vent1_button_visible_auto, vent2_setting_current_internal, vent2_setting_current_external, vent2_setting_current_mode, vent2_setting_current_state, vent2_button_visible_off, vent2_button_visible_on, vent2_color, vent2_button_visible_auto
end

-- =============== Light Automation Logic ===============
local function get_configured_light_indices()
    local indices = {}
    for i = 1, 20 do
        local mem_p = MEM_LIGHT_BASE + (i - 1) * 2
        local mem_n = mem_p + 1
        if has_hash_pair(read(mem_p), read(mem_n)) then
            table.insert(indices, i)
        end
    end
    return indices
end

local function shuffle(t)
    local n = #t
    while n > 1 do
        local k = math.random(n)
        t[n], t[k] = t[k], t[n]
        n = n - 1
    end
    return t
end

local function generate_light_sequence(mode, indices)
    if mode == 0 then -- Random
        return shuffle(indices)
    elseif mode == 1 then -- Ascending
        table.sort(indices)
        return indices
    elseif mode == 2 then -- Descending
        table.sort(indices, function(a, b) return a > b end)
        return indices
    end
    return indices
end

local function set_light_index_state(idx, state)
    local mem_p = MEM_LIGHT_BASE + (idx - 1) * 2
    local mem_n = mem_p + 1
    set_named_on(read(mem_p), read(mem_n), state)
end

local function run_light_automation()
    local occ_p, occ_n = selected_hash_pair(MEM_OCCUPANCY_PREFAB, MEM_OCCUPANCY_NAMEHASH)
    if occ_p == nil or occ_n == nil then return end

    -- Throttled sensor check (every 5 ticks)
    if tick % 5 == 0 then
        light_auto.last_sensor_val = (batch_read_name(occ_p, occ_n, LT.Activate, LBM.Average) or 0)
    end
    local current_occ = light_auto.last_sensor_val > 0

    -- State Transitions
    if light_auto.state == L_STATE.IDLE then
        if current_occ then
            light_auto.state = L_STATE.WAIT_ON
            light_auto.timer = read(MEM_LIGHT_DELAY_ON)
            log_action("Lights: WaitOn started (" .. light_auto.timer .. " ticks)")
        end
    elseif light_auto.state == L_STATE.WAIT_ON then
        if not current_occ then
            light_auto.state = L_STATE.IDLE
            log_action("Lights: WaitOn cancelled (no occupancy)")
        else
            light_auto.timer = light_auto.timer - 1
            if light_auto.timer <= 0 then
                local indices = get_configured_light_indices()
                if #indices > 0 then
                    light_auto.sequence = generate_light_sequence(read(MEM_LIGHT_MODE), indices)
                    light_auto.seq_index = 1
                    light_auto.timer = 0
                    light_auto.state = L_STATE.LIGHTING_ON
                    log_action("Lights: LightingOn sequence started")
                else
                    light_auto.state = L_STATE.ACTIVE
                end
            end
        end
    elseif light_auto.state == L_STATE.LIGHTING_ON then
        if light_auto.timer <= 0 then
            local idx = light_auto.sequence[light_auto.seq_index]
            set_light_index_state(idx, 1)
            light_auto.seq_index = light_auto.seq_index + 1
            light_auto.timer = read(MEM_LIGHT_ROW_DELAY)
            if light_auto.seq_index > #light_auto.sequence then
                light_auto.state = L_STATE.ACTIVE
                log_action("Lights: LightingOn complete")
            end
        else
            light_auto.timer = light_auto.timer - 1
        end
    elseif light_auto.state == L_STATE.ACTIVE then
        if not current_occ then
            light_auto.state = L_STATE.WAIT_OFF
            light_auto.timer = read(MEM_LIGHT_DELAY_OFF)
            log_action("Lights: WaitOff started (" .. light_auto.timer .. " ticks)")
        end
    elseif light_auto.state == L_STATE.WAIT_OFF then
        if current_occ then
            light_auto.state = L_STATE.ACTIVE
            log_action("Lights: WaitOff cancelled (occupancy detected)")
        else
            light_auto.timer = light_auto.timer - 1
            if light_auto.timer <= 0 then
                local indices = get_configured_light_indices()
                if #indices > 0 then
                    light_auto.sequence = generate_light_sequence(read(MEM_LIGHT_MODE), indices)
                    light_auto.seq_index = 1
                    light_auto.timer = 0
                    light_auto.state = L_STATE.LIGHTING_OFF
                    log_action("Lights: LightingOff sequence started")
                else
                    light_auto.state = L_STATE.IDLE
                end
            end
        end
    elseif light_auto.state == L_STATE.LIGHTING_OFF then
        if light_auto.timer <= 0 then
            local idx = light_auto.sequence[light_auto.seq_index]
            set_light_index_state(idx, 0)
            light_auto.seq_index = light_auto.seq_index + 1
            light_auto.timer = read(MEM_LIGHT_ROW_DELAY)
            if light_auto.seq_index > #light_auto.sequence then
                light_auto.state = L_STATE.IDLE
                log_action("Lights: LightingOff complete")
            end
        else
            light_auto.timer = light_auto.timer - 1
        end
    end
end

-- =============== UI Rendering ===============
local function render_header()
    local header = s:element({
        id = "header_bg",
        type = "panel",
        rect = { unit = "px", x = 0, y = 0, w = W, h = 30 },
        style = { bg = "#1A1A2E" }
    })

    header:element({
        id = "title",
        type = "label",
        rect = { unit = "px", x = 20, y = 5, w = 350, h = 20 },
        props = { text = "ROOM AUTOMATION CONTROL" },
        style = { font_size = 18, color = "#00FFAA", align = "left" }
    })
end

local function render_nav_tabs_full()
    local tabs = { { id = "nav_main", text = "STATUS", view = "main" },
            { id = "nav_devices",   text = "DEVICES",   view = "devices" },
            { id = "nav_settings", text = "SETTINGS", view = "settings" } }

    local tab_w = math.floor((W - 10) / 3)
    local tab_y = 40
    for i, tab in ipairs(tabs) do
        local is_active = (view == tab.view)
        s:element({
            id = tab.id,
            type = "button",
            rect = { unit = "px", x = (i - 1) * tab_w + 10, y = tab_y, w = tab_w - 5, h = 40 },
            props = { text = tab.text },
            style = { bg = is_active and "#6844aa" or "#333344", text = "#FFFFFF", font_size = 14, gradient = "#160f51", gradient_dir = "vertical" },
            on_click = function(playerName)
                request_view(tab.view)
            end
        })
    end
end

local function render_nav_tabs()
    local tabs = { { id = "nav_main", text = "STATUS", view = "main" },
            { id = "nav_settings", text = "SETTINGS", view = "settings" } }

    local tab_w = math.floor((W - 10) / 2)
    local tab_y = 40
    for i, tab in ipairs(tabs) do
        local is_active = (view == tab.view)
        s:element({
            id = tab.id,
            type = "button",
            rect = { unit = "px", x = (i - 1) * tab_w + 10, y = tab_y, w = tab_w - 5, h = 40 },
            props = { text = tab.text },
            style = { bg = is_active and "#6844aa" or "#333344", text = "#FFFFFF", font_size = 14 },
            on_click = function(playerName)
                request_view(tab.view)
            end
        })
    end
end

local function render_main_view()
    local content_y = 110 -- Below header + tabs
    -- Left column - Gas composition
    -- Using ss.ui.icons.gas convenience enum for icon names

    -- Oxygen
    s:element({
        id = "1temp_label",
        type = "label",
        rect = { unit = "px", x = 75, y = content_y + 15, w = 130, h = 20 },
        props = { text = "Gas Composition" },
        style = { font_size = 11, color = "#666666", align = "center" }
    })
    s:element({
        id = "o2_icon",
        type = "icon",
        rect = { unit = "px", x = 20, y = content_y + 35, w = 25, h = 25 },
        props = { name = ss.ui.icons.gas.Oxygen, icon_type = "gas" },
    })
    remember_ui_handle("main", "o2_bar", s:element({
        id = "o2_bar",
        type = "progress",
        rect = { unit = "px", x = 47, y = content_y + 35, w = 195, h = 25 },
        props = { value = tostring(oxygen_level), max = "100" },
        style = { bg = "#222222", fill = "#eae4db" }
    }))
    remember_ui_handle("main", "o2_pct", s:element({
        id = "o2_pct",
        type = "label",
        rect = { unit = "px", x = 250, y = content_y + 35, w = 60, h = 25 },
        props = { text = string.format("%.1f%%", oxygen_level) },
        style = { font_size = 14, color = oxygen_level > 25 and "#33ff3d" or "#ff0000", align = "left" }
    }))
    -- Nitrogen
    s:element({
        id = "n2_icon",
        type = "icon",
        rect = { unit = "px", x = 20, y = content_y + 65, w = 25, h = 25 },
        props = { name = ss.ui.icons.gas.Nitrogen, icon_type = "gas" },
    })
    remember_ui_handle("main", "n2_bar", s:element({
        id = "n2_bar",
        type = "progress",
        rect = { unit = "px", x = 47, y = content_y + 65, w = 195, h = 25 },
        props = { value = tostring(nitrogen_level), max = "100" },
        style = { bg = "#222222", fill = "#6200c3" }
    }))
    remember_ui_handle("main", "n2_pct", s:element({
        id = "n2_pct",
        type = "label",
        rect = { unit = "px", x = 250, y = content_y + 65, w = 60, h = 25 },
        props = { text = string.format("%.1f%%", nitrogen_level) },
        style = { font_size = 14, color = nitrogen_level > 50 and "#33ff3d" or "#ff0000", align = "left" }
    }))
    -- CarbonDioxide
    s:element({
        id = "co2_icon",
        type = "icon",
        rect = { unit = "px", x = 20, y = content_y + 95, w = 25, h = 25 },
        props = { name = ss.ui.icons.gas.CarbonDioxide, icon_type = "gas" },
        style = { tint = "#686868" }
    })
    remember_ui_handle("main", "co2_bar", s:element({
        id = "co2_bar",
        type = "progress",
        rect = { unit = "px", x = 47, y = content_y + 95, w = 195, h = 25 },
        props = { value = tostring(carbon_dioxide_level), max = "100" },
        style = { bg = "#222222", fill = "#686868" }
    }))
    remember_ui_handle("main", "co2_pct", s:element({
        id = "co2_pct",
        type = "label",
        rect = { unit = "px", x = 250, y = content_y + 95, w = 60, h = 25 },
        props = { text = string.format("%.1f%%", carbon_dioxide_level) },
        style = { font_size = 14, color = carbon_dioxide_level < 5 and "#33ff3d" or "#ff0000", align = "left" }
    }))

    -- Nitrous Warning
    remember_ui_handle("main", "no2_icon", s:element({
        id = "no2_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 125, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.NitrousOxide, icon_type = "gas", visible = no2_visible },
    }))
    remember_ui_handle("main", "no2_warning", s:element({
        id = "no2_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 120, w = 250, h = 25 },
        props = { text = "WARNING! - NitrousOxide Detected", visible = no2_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    -- Pollutant warning 
    remember_ui_handle("main", "pol_icon", s:element({
        id = "pol_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 145, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Pollutant, icon_type = "gas", visible = pol_visible },
    }))
    remember_ui_handle("main", "pol_warning", s:element({
        id = "pol_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 140, w = 250, h = 25 },
        props = { text = "WARNING! - Pollutant Detected", visible = pol_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Methane warning 
    remember_ui_handle("main", "ch4_icon", s:element({
        id = "ch4_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 165, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Methane, icon_type = "gas", visible = methane_visible },
    }))
    remember_ui_handle("main", "ch4_warning", s:element({
        id = "ch4_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 160, w = 250, h = 25 },
        props = { text = "WARNING! - Methane Detected", visible = methane_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Hydrogen warning 
    remember_ui_handle("main", "h2_icon", s:element({
        id = "h2_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 185, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Hydrogen, icon_type = "gas", visible = h2_visible },
    }))
    remember_ui_handle("main", "h2_warning", s:element({
        id = "h2_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 180, w = 250, h = 25 },
        props = { text = "WARNING! - Hydrogen Detected", visible = h2_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Hydrazine warning 
    remember_ui_handle("main", "n2h4_icon", s:element({
        id = "n2h4_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 205, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Hydrazine, icon_type = "gas", visible = n2h4_visible },
    }))
    remember_ui_handle("main", "n2h4_warning", s:element({
        id = "n2h4_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 200, w = 250, h = 25 },
        props = { text = "WARNING! - Hydrazine Detected", visible = n2h4_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Helium warning 
    remember_ui_handle("main", "he_icon", s:element({
        id = "he_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 225, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Helium, icon_type = "gas", visible = he_visible },
    }))
    remember_ui_handle("main", "he_warning", s:element({
        id = "he_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 220, w = 250, h = 25 },
        props = { text = "WARNING! - Helium Detected", visible = he_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Ozone warning 
    remember_ui_handle("main", "o3_icon", s:element({
        id = "o3_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 245, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Ozone, icon_type = "gas", visible = ozone_visible },
    }))
    remember_ui_handle("main", "o3_warning", s:element({
        id = "o3_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 240, w = 250, h = 25 },
        props = { text = "WARNING! - Ozone Detected", visible = ozone_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    -- Silanol warning 
    remember_ui_handle("main", "sil_icon", s:element({
        id = "sil_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 265, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.Silanol, icon_type = "gas", visible = sil_visible },
    }))
    remember_ui_handle("main", "sil_warning", s:element({
        id = "sil_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 260, w = 250, h = 25 },
        props = { text = "WARNING! - Silanol Detected", visible = sil_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))
    
    
    -- Hydrochloric Acid warning 
    remember_ui_handle("main", "hcl_icon", s:element({
        id = "hcl_icon",
        type = "icon",
        rect = { unit = "px", x = 25, y = content_y + 285, w = 15, h = 15 },
        props = { name = ss.ui.icons.gas.HydrochloricAcid, icon_type = "gas", visible = hcl_visible },
    }))
    remember_ui_handle("main", "hcl_warning", s:element({
        id = "hcl_warning",
        type = "label",
        rect = { unit = "px", x = 50, y = content_y + 280, w = 350, h = 25 },
        props = { text = "WARNING! - Hydrochloric Acid Detected", visible = hcl_visible },
        style = { font_size = 14, color = "#9c0000", align = "left" }
    }))


    -- Right column - Room Temp
    local right_x = W - 150
    s:element({
        id = "temp_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 140, h = 110 },
        style = { bg = "#1A1A2E" }
    })
    -- Border around temp panel
    remember_ui_handle("main", "temp_border", s:element({
        id = "temp_border",
        type = "border",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 140, h = 110 },
        style = { color = tempcolor(temp_room_raw), thickness = 1 }
    }))
    s:element({
        id = "temp_label",
        type = "label",
        rect = { unit = "px", x = right_x + 5, y = content_y + 25, w = 130, h = 20 },
        props = { text = "ROOM TEMP" },
        style = { font_size = 11, color = "#666666", align = "center" }
    })
    remember_ui_handle("main", "temp_value", s:element({
        id = "temp_value",
        type = "label",
        rect = { unit = "px", x = right_x + 5, y = content_y + 55, w = 130, h = 50 },
        props = { text = fmt(temp_room) .. " °C" },
        style = { font_size = 28, color = tempcolor(temp_room_raw), align = "center" }
    }))
    -- Pressure panel
    s:element({
        id = "press_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 150, w = 140, h = 110 },
        style = { bg = "#1A1A2E" }
    })
    -- Border around pressure panel
    remember_ui_handle("main", "press_border", s:element({
        id = "press_border",
        type = "border",
        rect = { unit = "px", x = right_x, y = content_y + 150, w = 140, h = 110 },
        style = { color = pressc(get_press), thickness = 1 }
    }))
    s:element({
        id = "press_label",
        type = "label",
        rect = { unit = "px", x = right_x + 5, y = content_y + 155, w = 130, h = 20 },
        props = { text = "ROOM PRESS" },
        style = { font_size = 11, color = "#666666", align = "center" }
    })
    remember_ui_handle("main", "press_value", s:element({
        id = "press_value",
        type = "label",
        rect = { unit = "px", x = right_x + 5, y = content_y + 185, w = 130, h = 50 },
        props = { text = fmt(press_room) .. " kPa" },
        style = { font_size = 28, color = pressc(get_press), align = "center" }
    }))
end

function update_main_view()
    get_hash_data()
    get_sensordata()
    check_warning()
    read_filter()

    set_ui_props("main", "o2_bar", { value = tostring(oxygen_level), max = "100" })
    set_ui_props("main", "o2_pct", { text = string.format("%.1f%%", oxygen_level) })
    set_ui_style("main", "o2_pct", { color = oxygen_level > 25 and "#33ff3d" or "#ff0000" })

    set_ui_props("main", "n2_bar", { value = tostring(nitrogen_level), max = "100" })
    set_ui_props("main", "n2_pct", { text = string.format("%.1f%%", nitrogen_level) })
    set_ui_style("main", "n2_pct", { color = nitrogen_level > 50 and "#33ff3d" or "#ff0000" })

    set_ui_props("main", "co2_bar", { value = tostring(carbon_dioxide_level), max = "100" })
    set_ui_props("main", "co2_pct", { text = string.format("%.1f%%", carbon_dioxide_level) })
    set_ui_style("main", "co2_pct", { color = carbon_dioxide_level < 5 and "#33ff3d" or "#ff0000" })

    set_ui_props("main", "no2_icon", { visible = no2_visible })
    set_ui_props("main", "no2_warning", { visible = no2_visible })
    set_ui_props("main", "pol_icon", { visible = pol_visible })
    set_ui_props("main", "pol_warning", { visible = pol_visible })
    set_ui_props("main", "ch4_icon", { visible = methane_visible })
    set_ui_props("main", "ch4_warning", { visible = methane_visible })
    set_ui_props("main", "h2_icon", { visible = h2_visible })
    set_ui_props("main", "h2_warning", { visible = h2_visible })
    set_ui_props("main", "n2h4_icon", { visible = n2h4_visible })
    set_ui_props("main", "n2h4_warning", { visible = n2h4_visible })
    set_ui_props("main", "he_icon", { visible = he_visible })
    set_ui_props("main", "he_warning", { visible = he_visible })
    set_ui_props("main", "o3_icon", { visible = ozone_visible })
    set_ui_props("main", "o3_warning", { visible = ozone_visible })
    set_ui_props("main", "sil_icon", { visible = sil_visible })
    set_ui_props("main", "sil_warning", { visible = sil_visible })
    set_ui_props("main", "hcl_icon", { visible = hcl_visible })
    set_ui_props("main", "hcl_warning", { visible = hcl_visible })

    set_ui_style("main", "temp_border", { color = tempcolor(temp_room_raw), thickness = 1 })
    set_ui_props("main", "temp_value", { text = fmt(temp_room) .. " °C" })
    set_ui_style("main", "temp_value", { color = tempcolor(temp_room_raw) })

    set_ui_style("main", "press_border", { color = pressc(get_press), thickness = 1 })
    set_ui_props("main", "press_value", { text = fmt(press_room) .. " kPa" })
    set_ui_style("main", "press_value", { color = pressc(get_press) })
end

local function render_device_view()
    local content_y = 110 -- Below header + tabs
    local right_x = 20

    -- Right column - AirCon control
    s:element({
        id = "aircon_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 200, h = 100 },
        style = { bg = "#1A1A2E" }
    })
    s:element({
        id = "aircon_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 25, w = 130, h = 15 },
        props = { text = "AirCon" },
        style = { font_size = 11, color = aircon_color, align = "center" }
    })
    local right_x = right_x + 10
    -- AirCon Settings
    s:element({
        id = "aircon_temp_label",
        type = "label",
        rect = { unit = "px", x = right_x + 10, y = content_y + 43, w = 100, h = 15 },
        props = { text = "Current setting: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "aircon_value",
        type = "label",
        rect = { unit = "px", x = right_x + 100, y = content_y + 43, w = 60, h = 15 },
        props = { text = fmt(temp_setting) .. " °C" },
        style = { font_size = 11, color = tempsettingcolor(temp_setting), align = "left" }
    })
    -- AirCon Settings - Textfield/Buttons
    --Textfield
    s:element({
        id = "airconsettings_button_panel_bg1",
        type = "panel",
        rect = { unit = "px", x = right_x + 10, y = content_y + 60, w = 84, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "radial" }
    })
    s:element({
        id = "aircon_setting_value",
        type = "textinput",
        rect = { unit = "px", x = right_x + 12, y = content_y + 62, w = 80, h = 15 },
        props = { title = "Enter new °C value", placeholder = "Enter new °C value" },
        style = { bg = "#25272489", text = "#FFFFFF", font_size = 5, placeholder_color = "#9a2424" },
        on_change = function(v)
            write_temp_value(v)
            render()
        end
    })
    -- + Button
    s:element({
        id = "airconsettings_button_panel_bg2",
        type = "panel",
        rect = { unit = "px", x = right_x + 98, y = content_y + 60, w = 34, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "vertical" }
    })
    s:element({
        id = "aircon_setting_plus",
        type = "button",
        rect = { unit = "px", x = right_x + 100, y = content_y + 62, w = 30, h = 15 },
        props = { text = "+1 °C" },
        style = { bg = "#268409", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write_temp(1)
            render()
        end
    })
    -- - Button
    s:element({
        id = "airconsettings_button_panel_bg3",
        type = "panel",
        rect = { unit = "px", x = right_x + 136, y = content_y + 60, w = 34, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "vertical" }
    })
    s:element({
        id = "aircon_setting_minus",
        type = "button",
        rect = { unit = "px", x = right_x + 138, y = content_y + 62, w = 30, h = 15 },
        props = { text = "-1 °C" },
        style = { bg = "#880404", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write_temp(-1)
            render()
        end
    })
    -- OP Efficiency
    s:element({
        id = "aircon_opeffi_label1",
        type = "label",
        rect = { unit = "px", x = right_x + 10, y = content_y + 82, w = 40, h = 15 },
        props = { text = "OP Effi: " },
        style = { font_size = 10, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "aircon_opeffi_label2",
        type = "label",
        rect = { unit = "px", x = right_x + 50, y = content_y + 82, w = 60, h = 15 },
        props = { text = fmt(op_temp_eff) .. " %" },
        style = { font_size = 10, color = pctcolor(op_temp_eff), align = "left" }
    })
    -- Temp Effi
    s:element({
        id = "aircon_tempeffi_label1",
        type = "label",
        rect = { unit = "px", x = right_x + 90, y = content_y + 82, w = 50, h = 15 },
        props = { text = "Temp Effi: " },
        style = { font_size = 10, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "aircon_tempeffi_label2",
        type = "label",
        rect = { unit = "px", x = right_x + 145, y = content_y + 82, w = 40, h = 15 },
        props = { text = fmt(temp_diff_eff) .. " %" },
        style = { font_size = 10, color = pctcolor(temp_diff_eff), align = "left" }
    })
    -- Press Effi
    s:element({
        id = "aircon_press_label_effi1",
        type = "label",
        rect = { unit = "px", x = right_x + 10, y = content_y + 99, w = 55, h = 15 },
        props = { text = "Press Effi: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "aircon_press_label_effi2",
        type = "label",
        rect = { unit = "px", x = right_x + 70, y = content_y + 99, w = 40, h = 15 },
        props = { text = fmt(press_eff) .. " %" },
        style = { font_size = 11, color = pctcolor(press_eff), align = "left" }
    })

    -- Right column - Filtration control
    local content_y = content_y + 120
    local right_x = right_x -10
    s:element({
        id = "filter_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 200, h = 75 },
        style = { bg = "#1A1A2E" }
    })
    s:element({
        id = "filter_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 25, w = 130, h = 15 },
        props = { text = "Filtration" },
        style = { font_size = 11, color = filter_color, align = "center" }
    })
    -- Filtration Settings - On/Off/Auto Buttons
    s:element({
        id = "filter_active_panel1",
        type = "panel",
        rect = { unit = "px", x = right_x + 28, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = button_visible_on, gradient_dir = "radial" }
    })
    s:element({
        id = "filter_setting_ON",
        type = "button",
        rect = { unit = "px", x = right_x + 30, y = content_y + 45, w = 40, h = 20 },
        props = { text = "ON" },
        style = { bg = "#268409", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(20, 1) -- 20 = Filtration 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })
    s:element({
        id = "filter_active_panel2",
        type = "panel",
        rect = { unit = "px", x = right_x + 78, y = content_y + 43, w = 44, h = 24 },
        probs = { visible = button_visible_off },
        style = { bg = "#454546", gradient = button_visible_off, gradient_dir = "radial" }
    })
    s:element({
        id = "filter_setting_OFF",
        type = "button",
        rect = { unit = "px", x = right_x + 80, y = content_y + 45, w = 40, h = 20 },
        props = { text = "OFF" },
        style = { bg = "#880404", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(20, 0) -- 20 = Filtration 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })
    s:element({
        id = "filter_active_panel3",
        type = "panel",
        rect = { unit = "px", x = right_x + 128, y = content_y + 43, w = 44, h = 24 },
        probs = { visible = false },
        style = { bg = "#454546", gradient = button_visible_auto, gradient_dir = "radial" }
    })
    s:element({
        id = "filter_setting_AUTO",
        type = "button",
        rect = { unit = "px", x = right_x + 130, y = content_y + 45, w = 40, h = 20 },
        props = { text = "AUTO" },
        style = { bg = "#02a4a2", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(20, 2) -- 20 = Filtration 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })
    -- Slot 0 & 1 readings
    s:element({
        id = "filter_slot0_label1",
        type = "label",
        rect = { unit = "px", x = right_x + 25, y = content_y + 75, w = 40, h = 15 },
        props = { text = "Slot 1: " },
        style = { font_size = 10, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "filter_slot0_label2",
        type = "label",
        rect = { unit = "px", x = right_x + 55, y = content_y + 75, w = 60, h = 15 },
        props = { text = fmt(read_slot1) .. " %" },
        style = { font_size = 10, color = pctcolor(read_slot1), align = "left" }
    })
    s:element({
        id = "filter_slot1_label1",
        type = "label",
        rect = { unit = "px", x = right_x + 105, y = content_y + 75, w = 50, h = 15 },
        props = { text = "Slot 2: " },
        style = { font_size = 10, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "filter_slot1_label2",
        type = "label",
        rect = { unit = "px", x = right_x + 136, y = content_y + 75, w = 40, h = 15 },
        props = { text = fmt(read_slot2) .. " %" },
        style = { font_size = 10, color = pctcolor(read_slot2), align = "left" }
    })

    -- Aircon Automatic Settings
    local content_y = content_y + 95

    s:element({
        id = "aircon_auto_button_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 200, h = 60 },
        style = { bg = "#1A1A2E" }
    })
    s:element({
        id = "aircon_auto_button_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 25, w = 130, h = 15 },
        props = { text = "AirCon Powersafe" },
        style = { font_size = 11, color = aircon_color, align = "center" }
    })
    
    s:element({
        id = "aircon_auto_panel1",
        type = "panel",
        rect = { unit = "px", x = right_x + 28, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = aircon_button_visible_on, gradient_dir = "radial" }
    })
    s:element({
        id = "aircon_auto_setting_ON",
        type = "button",
        rect = { unit = "px", x = right_x + 30, y = content_y + 45, w = 40, h = 20 },
        props = { text = "ON" },
        style = { bg = "#268409", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(21, 1) -- 21 = AirCon Powersafemode 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })
    s:element({
        id = "aircon_auto_active_panel2",
        type = "panel",
        rect = { unit = "px", x = right_x + 78, y = content_y + 43, w = 44, h = 24 },
        probs = { visible = button_visible_off },
        style = { bg = "#454546", gradient = aircon_button_visible_off, gradient_dir = "radial" }
    })
    s:element({
        id = "aircon_auto_setting_OFF",
        type = "button",
        rect = { unit = "px", x = right_x + 80, y = content_y + 45, w = 40, h = 20 },
        props = { text = "OFF" },
        style = { bg = "#880404", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(21, 0) -- 21 = AirCon Powersafemode 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })
    s:element({
        id = "aircon_auto_active_panel3",
        type = "panel",
        rect = { unit = "px", x = right_x + 128, y = content_y + 43, w = 44, h = 24 },
        probs = { visible = false },
        style = { bg = "#454546", gradient = aircon_button_visible_auto, gradient_dir = "radial" }
    })
    s:element({
        id = "aircon_auto_setting_AUTO",
        type = "button",
        rect = { unit = "px", x = right_x + 130, y = content_y + 45, w = 40, h = 20 },
        props = { text = "AUTO" },
        style = { bg = "#02a4a2", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(21, 2) -- 21 = AirCon Powersafemode 1 = On / 0 = Off / 2 = Auto
            render()
        end
    })

    -- Left Column
    local content_y = 110
    local right_x = W - 220

    -- Vent Settings
    s:element({
        id = "vent_button_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y + 20, w = 200, h = 300 },
        style = { bg = "#1A1A2E" }
    })
    s:element({
        id = "vent_button_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 25, w = 130, h = 15 },
        props = { text = "Vent Settings" },
        style = { font_size = 11, color = "#747474", align = "center" }
    })
    s:element({
        id = "vent1_button_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 40, w = 130, h = 15 },
        props = { text = "Vent 1" },
        style = { font_size = 11, color = vent1_color, align = "center" }
    })
    
    -- Vent Textfield internal
    -- Internal Press label
    s:element({
        id = "vent_intern_setting_label",
        type = "label",
        rect = { unit = "px", x = right_x + 20, y = content_y + 55, w = 70, h = 15 },
        props = { text = "Press Intern: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "vent_intern_setting_value_current",
        type = "label",
        rect = { unit = "px", x = right_x + 95, y = content_y + 55, w = 90, h = 15 },
        props = { text = fmt(vent1_setting_current_internal) .. " kPa" },
        style = { font_size = 11, color = pressc(vent1_setting_current_internal), align = "left" }
    })
    -- Internal press textfield
    s:element({
        id = "vent_intern_button_panel_bg1",
        type = "panel",
        rect = { unit = "px", x = right_x + 20, y = content_y + 72, w = 124, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "radial" }
    })
    s:element({
        id = "vent_intern_setting_value",
        type = "textinput",
        rect = { unit = "px", x = right_x + 22, y = content_y + 74, w = 120, h = 15 },
        props = { title = "Enter new pressure value...", placeholder = "Enter new pressure value..." },
        style = { bg = "#25272489", text = "#FFFFFF", font_size = 7, placeholder_color = "#9a2424" },
        on_change = function(v)
            if not has_hash_pair(prefab_vent1, namehash_vent1) then return end
            batch_write_name(prefab_vent1, namehash_vent1, LT.PressureInternal, v)
            render()
        end
    })

    -- External Press label
    s:element({
        id = "vent_extern_setting_label",
        type = "label",
        rect = { unit = "px", x = right_x + 20, y = content_y + 100, w = 75, h = 15 },
        props = { text = "Press Extern: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "vent_extern_setting_value_current",
        type = "label",
        rect = { unit = "px", x = right_x + 98, y = content_y + 100, w = 90, h = 15 },
        props = { text = fmt(vent1_setting_current_external) .. " kPa" },
        style = { font_size = 11, color = pressc(vent1_setting_current_external), align = "left" }
    })
    -- External press textfield
    s:element({
        id = "vent_extern_button_panel_bg1",
        type = "panel",
        rect = { unit = "px", x = right_x + 20, y = content_y + 117, w = 124, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "radial" }
    })
    s:element({
        id = "vent_extern_setting_value",
        type = "textinput",
        rect = { unit = "px", x = right_x + 22, y = content_y + 119, w = 120, h = 15 },
        props = { title = "Enter new pressure value...", placeholder = "Enter new pressure value..." },
        style = { bg = "#25272489", text = "#FFFFFF", font_size = 7, placeholder_color = "#9a2424" },
        on_change = function(v)
            if not has_hash_pair(prefab_vent1, namehash_vent1) then return end
            batch_write_name(prefab_vent1, namehash_vent1, LT.PressureExternal, v)
            render()
        end
    })


    local content_y = content_y + 105
    local right_x = right_x - 5
    -- Inward button
    s:element({
        id = "vent_panel1",
        type = "panel",
        rect = { unit = "px", x = right_x + 28, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = vent1_button_visible_on, gradient_dir = "radial" }
    })
    s:element({
        id = "vent1_setting_IN",
        type = "button",
        rect = { unit = "px", x = right_x + 30, y = content_y + 45, w = 40, h = 20 },
        props = { text = "IN" },
        style = { bg = "#880404", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(22, 1) -- 22 = Vent1 Mode 1 / Inward
            if not has_hash_pair(prefab_vent1, namehash_vent1) then return end
            batch_write_name(prefab_vent1, namehash_vent1, LT.Mode, 1)
            render()
        end
    })
    -- Outward button
    s:element({
        id = "vent1_active_panel2",
        type = "panel",
        rect = { unit = "px", x = right_x + 78, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = vent1_button_visible_off, gradient_dir = "radial" }
    })
    s:element({
        id = "vent1_setting_OUT",
        type = "button",
        rect = { unit = "px", x = right_x + 80, y = content_y + 45, w = 40, h = 20 },
        props = { text = "OUT" },
        style = { bg = "#0b3ccf", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(22, 0) -- 22 = Vent1 Mode 0 / Outward
            if not has_hash_pair(prefab_vent1, namehash_vent1) then return end
            batch_write_name(prefab_vent1, namehash_vent1, LT.Mode, 0)
            render()
        end
    })
    -- on/off button
    s:element({
        id = "vent1_active_panel3",
        type = "panel",
        rect = { unit = "px", x = right_x + 128, y = content_y + 43, w = 54, h = 24 },
        style = { bg = "#454546", gradient = vent1_button_visible_auto, gradient_dir = "radial" }
    })
    s:element({
        id = "vent1_setting_ONOFF",
        type = "button",
        rect = { unit = "px", x = right_x + 130, y = content_y + 45, w = 50, h = 20 },
        props = { text = "ON / OFF" },
        style = { bg = "#268409", text = "#FFFFFF", font_size = 10, gradient = "#880404", gradient_dir = "horizontal" },
        on_click = function()
            if not has_hash_pair(prefab_vent1, namehash_vent1) then return end
            if vent1_setting_current_state == 1 then
                batch_write_name(prefab_vent1, namehash_vent1, LT.On, 0)
                render()
            else
                batch_write_name(prefab_vent1, namehash_vent1, LT.On, 1)
                render()
            end
        end
    })

    s:element({
        id = "vent1-2_line",
        type = "line",
        props = { x1 = right_x + 10, y1 = content_y + 73, x2 = right_x + 200, y2 = content_y + 73 },
        style = { color = "#747474", thickness = 1 }

    })

    local content_y = content_y + 35
    local right_x = right_x + 5
    s:element({
        id = "vent2_button_label",
        type = "label",
        rect = { unit = "px", x = right_x + 35, y = content_y + 40, w = 130, h = 15 },
        props = { text = "Vent 2" },
        style = { font_size = 11, color = vent2_color, align = "center" }
    })
    
    -- Vent Textfield internal
    -- Internal Press label
    s:element({
        id = "vent2_intern_setting_label",
        type = "label",
        rect = { unit = "px", x = right_x + 20, y = content_y + 55, w = 70, h = 15 },
        props = { text = "Press Intern: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "vent2_intern_setting_value_current",
        type = "label",
        rect = { unit = "px", x = right_x + 95, y = content_y + 55, w = 90, h = 15 },
        props = { text = fmt(vent2_setting_current_internal) .. " kPa" },
        style = { font_size = 11, color = pressc(vent2_setting_current_internal), align = "left" }
    })
    -- Internal press textfield
    s:element({
        id = "vent2_intern_button_panel_bg1",
        type = "panel",
        rect = { unit = "px", x = right_x + 20, y = content_y + 72, w = 124, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "radial" }
    })
    s:element({
        id = "vent2_intern_setting_value",
        type = "textinput",
        rect = { unit = "px", x = right_x + 22, y = content_y + 74, w = 120, h = 15 },
        props = { title = "Enter new pressure value...", placeholder = "Enter new pressure value..." },
        style = { bg = "#25272489", text = "#FFFFFF", font_size = 7, placeholder_color = "#9a2424" },
        on_change = function(v)
            if not has_hash_pair(prefab_vent2, namehash_vent2) then return end
            batch_write_name(prefab_vent2, namehash_vent2, LT.PressureInternal, v)
            render()
        end
    })

    -- External Press label
    s:element({
        id = "vent2_extern_setting_label",
        type = "label",
        rect = { unit = "px", x = right_x + 20, y = content_y + 100, w = 75, h = 15 },
        props = { text = "Press Extern: " },
        style = { font_size = 11, color = "#94A3B8", align = "left" }
    })
    s:element({
        id = "vent2_extern_setting_value_current",
        type = "label",
        rect = { unit = "px", x = right_x + 98, y = content_y + 100, w = 90, h = 15 },
        props = { text = fmt(vent2_setting_current_external) .. " kPa" },
        style = { font_size = 11, color = pressc(vent2_setting_current_external), align = "left" }
    })
    -- External press textfield
    s:element({
        id = "vent2_extern_button_panel_bg1",
        type = "panel",
        rect = { unit = "px", x = right_x + 20, y = content_y + 117, w = 124, h = 19 },
        style = { bg = "#454546", gradient = "#222020", gradient_dir = "radial" }
    })
    s:element({
        id = "vent2_extern_setting_value",
        type = "textinput",
        rect = { unit = "px", x = right_x + 22, y = content_y + 119, w = 120, h = 15 },
        props = { title = "Enter new pressure value...", placeholder = "Enter new pressure value..." },
        style = { bg = "#25272489", text = "#FFFFFF", font_size = 7, placeholder_color = "#9a2424" },
        on_change = function(v)
            if not has_hash_pair(prefab_vent2, namehash_vent2) then return end
            batch_write_name(prefab_vent2, namehash_vent2, LT.PressureExternal, v)
            render()
        end
    })


    local content_y = content_y + 105
    local right_x = right_x - 5
    -- Inward button
    s:element({
        id = "vent_panel2",
        type = "panel",
        rect = { unit = "px", x = right_x + 28, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = vent2_button_visible_on, gradient_dir = "radial" }
    })
    s:element({
        id = "vent2_setting_IN",
        type = "button",
        rect = { unit = "px", x = right_x + 30, y = content_y + 45, w = 40, h = 20 },
        props = { text = "IN" },
        style = { bg = "#880404", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(23, 1) -- 23 = Vent2 Mode 1 / Inward
            if not has_hash_pair(prefab_vent2, namehash_vent2) then return end
            batch_write_name(prefab_vent2, namehash_vent2, LT.Mode, 1)
            render()
        end
    })
    -- Outward button
    s:element({
        id = "vent2_active_panel2",
        type = "panel",
        rect = { unit = "px", x = right_x + 78, y = content_y + 43, w = 44, h = 24 },
        style = { bg = "#454546", gradient = vent2_button_visible_off, gradient_dir = "radial" }
    })
    s:element({
        id = "vent2_setting_OUT",
        type = "button",
        rect = { unit = "px", x = right_x + 80, y = content_y + 45, w = 40, h = 20 },
        props = { text = "OUT" },
        style = { bg = "#0b3ccf", text = "#FFFFFF", font_size = 10, gradient = "#222020", gradient_dir = "vertical" },
        on_click = function()
            write(23, 0) -- 23 = Vent2 Mode 0 / Outward
            if not has_hash_pair(prefab_vent2, namehash_vent2) then return end
            batch_write_name(prefab_vent2, namehash_vent2, LT.Mode, 0)
            render()
        end
    })
    -- on/off button
    s:element({
        id = "vent2_active_panel3",
        type = "panel",
        rect = { unit = "px", x = right_x + 128, y = content_y + 43, w = 54, h = 24 },
        style = { bg = "#454546", gradient = vent2_button_visible_auto, gradient_dir = "radial" }
    })
    s:element({
        id = "vent2_setting_ONOFF",
        type = "button",
        rect = { unit = "px", x = right_x + 130, y = content_y + 45, w = 50, h = 20 },
        props = { text = "ON / OFF" },
        style = { bg = "#268409", text = "#FFFFFF", font_size = 10, gradient = "#880404", gradient_dir = "horizontal" },
        on_click = function()
            if not has_hash_pair(prefab_vent2, namehash_vent2) then return end
            if vent2_setting_current_state == 1 then
                batch_write_name(prefab_vent2, namehash_vent2, LT.On, 0)
                render()
            else
                batch_write_name(prefab_vent2, namehash_vent2, LT.On, 1)
                render()
            end
        end
    })
end

local function render_settings_view()
    -- Subtab Navigation
    local tab_w = (W - 20) / 4
    local tab_x = 10
    local tab_y = 85
    local tabs = {
        { id = "devices", label = "Devices" },
        { id = "light1", label = "Light I" },
        { id = "light2", label = "Light II" },
        { id = "light_config", label = "Light Config" }
    }

    for i, tab in ipairs(tabs) do
        local is_active = settings_active_tab == tab.id
        s:element({
            id = "set_tab_" .. tab.id .. "_bg",
            type = "panel",
            rect = { unit = "px", x = tab_x + (i - 1) * tab_w, y = tab_y, w = tab_w - 2, h = 25 },
            style = { bg = is_active and "#4C1D95" or "#1F2937", gradient = is_active and "#6D28D9" or "#374151", gradient_dir = "vertical" }
        })
        s:element({
            id = "set_tab_" .. tab.id,
            type = "button",
            rect = { unit = "px", x = tab_x + (i - 1) * tab_w + 1, y = tab_y + 1, w = tab_w - 4, h = 23 },
            props = { text = tab.label },
            style = { bg = "transparent", text = is_active and "#FFFFFF" or "#9CA3AF", font_size = 10 },
            on_click = function()
                settings_active_tab = tab.id
                render()
            end
        })
    end

    local content_y = tab_y + 35
    local panel_w, panel_h = W - 20, H - content_y - 25
    s:element({
        id = "settings_content_panel",
        type = "panel",
        rect = { unit = "px", x = 10, y = content_y, w = panel_w, h = panel_h },
        style = { bg = "#0F172A" }
    })

    local function build_device_options(predicate)
        local options = { "Select" }
        local candidates = {}
        for i, dev in ipairs(device_list_safe()) do
            if predicate == nil or predicate(dev) then
                local label = tostring((dev and dev.display_name) or ("Device " .. tostring(i)))
                label = label:gsub("|", "/")
                table.insert(options, label)
                table.insert(candidates, dev)
            end
        end
        if #options == 1 then
            table.insert(options, "No devices found")
        end
        return options, candidates
    end

    local function write_selected_device(index, candidates, mem_prefab, mem_namehash)
        if index == 0 then
            write(mem_prefab, 0)
            write(mem_namehash, 0)
            return
        end
        local picked = candidates[index]
        if picked ~= nil then
            write(mem_prefab, tonumber(picked.prefab_hash) or 0)
            write(mem_namehash, tonumber(picked.name_hash) or 0)
        end
    end

    local function selected_index_from_saved(candidates, mem_prefab, mem_namehash)
        local saved_prefab = tonumber(read(mem_prefab)) or 0
        local saved_namehash = tonumber(read(mem_namehash)) or 0
        if saved_prefab == 0 or saved_namehash == 0 then return 0 end
        for i, dev in ipairs(candidates) do
            local ph = tonumber(dev and dev.prefab_hash) or 0
            local nh = tonumber(dev and dev.name_hash) or 0
            if ph == saved_prefab and nh == saved_namehash then
                return i
            end
        end
        return 0
    end

    local vent_filter = function(dev)
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        return vent_prefabs[prefab_hash] == true
    end

    local aircon_filter = function(dev)
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        return aircon_prefabs[prefab_hash] == true
    end

    local filtration_filter = function(dev)
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        return filtration_prefabs[prefab_hash] == true
    end

    local sensor_filter = function(dev)
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        return sensor_prefabs[prefab_hash] == true
    end

    local lights_filter = function(dev)
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        return warning_light_prefabs[prefab_hash] == true
    end

    local dropdown_defs = {
        { id = "cfg_sensor", key = "sensor", label = "Gas Sensor", mem_prefab = MEM_PREFAB_SENSOR, mem_namehash = MEM_NAMEHASH_SENSOR, filter = sensor_filter },
        { id = "cfg_lights", key = "lights", label = "Warning Lights", mem_prefab = MEM_PREFAB_LIGHTS, mem_namehash = MEM_NAMEHASH_LIGHTS, filter = lights_filter },
        { id = "cfg_vent1", key = "vent1", label = "Vent 1", mem_prefab = MEM_PREFAB_VENT1, mem_namehash = MEM_NAMEHASH_VENT1, filter = vent_filter },
        { id = "cfg_vent2", key = "vent2", label = "Vent 2", mem_prefab = MEM_PREFAB_VENT2, mem_namehash = MEM_NAMEHASH_VENT2, filter = vent_filter },
        { id = "cfg_aircon", key = "aircon", label = "AirCon", mem_prefab = MEM_PREFAB_AIRCON, mem_namehash = MEM_NAMEHASH_AIRCON, filter = aircon_filter },
        { id = "cfg_filter", key = "filter", label = "Filtration", mem_prefab = MEM_PREFAB_FILTER, mem_namehash = MEM_NAMEHASH_FILTER, filter = filtration_filter },
    }

    if settings_active_tab == "devices" then
        s:element({
            id = "settings_devices_title",
            type = "label",
            rect = { unit = "px", x = 20, y = content_y + 10, w = 220, h = 20 },
            props = { text = "Device Selection" },
            style = { font_size = 12, color = "#22D3EE", align = "left" }
        })

        local label_x = 20
        local dropdown_x = 130
        local dropdown_w = 230
        local row_h = 28
        local y_start = content_y + 35

        for i, def in ipairs(dropdown_defs) do
            local row_y = y_start + (i - 1) * row_h
            local options, candidates = build_device_options(def.filter)
            local selected_index = selected_index_from_saved(candidates, def.mem_prefab, def.mem_namehash)
            settings_dropdown_selected[def.key] = selected_index

            s:element({
                id = def.id .. "_label",
                type = "label",
                rect = { unit = "px", x = label_x, y = row_y + 4, w = 120, h = 18 },
                props = { text = def.label },
                style = { font_size = 10, color = "#94A3B8", align = "left" }
            })

            s:element({
                id = def.id .. "_dropdown",
                type = "select",
                rect = { unit = "px", x = dropdown_x, y = row_y, w = dropdown_w, h = 20 },
                props = {
                    options = table.concat(options, "|"),
                    selected = settings_dropdown_selected[def.key],
                    open = settings_dropdown_open[def.key],
                },
                on_toggle = function()
                    settings_dropdown_open[def.key] = settings_dropdown_open[def.key] == "true" and "false" or "true"
                    render()
                end,
                on_change = function(option_index)
                    settings_dropdown_selected[def.key] = tonumber(option_index) or 0
                    write_selected_device(settings_dropdown_selected[def.key], candidates, def.mem_prefab, def.mem_namehash)
                    settings_dropdown_open[def.key] = "false"
                    render()
                end
            })
        end

        local toggle_y = y_start + (#dropdown_defs * row_h) + 10
        -- Alerts Toggle
        s:element({ id = "sound_label_btn", type = "label", rect = { unit = "px", x = 20, y = toggle_y, w = 100, h = 20 }, props = { text = "Alerts" }, style = { font_size = 10, color = "#94A3B8" } })
        s:element({
            id = "sound_toggle", type = "toggle", rect = { unit = "px", x = 110, y = toggle_y, w = 50, h = 20 }, props = { value = soundvalue and "true" or "false" },
            on_click = function()
                soundvalue = not soundvalue
                write(MEM_SOUNDS, soundvalue and 1 or 0)
                if not soundvalue then ss.stop_all_sounds() end
                render()
            end
        })

        -- Flashlights Toggle
        s:element({ id = "flash_label_btn", type = "label", rect = { unit = "px", x = 200, y = toggle_y, w = 100, h = 20 }, props = { text = "Flashlights" }, style = { font_size = 10, color = "#94A3B8" } })
        s:element({
            id = "flash_toggle", type = "toggle", rect = { unit = "px", x = 290, y = toggle_y, w = 50, h = 20 }, props = { value = lightvalue and "true" or "false" },
            on_click = function()
                lightvalue = not lightvalue
                write(MEM_WARNING_LIGHTS, lightvalue and 1 or 0)
                if not lightvalue then set_warning_lights(0) end
                render()
            end
        })

    elseif settings_active_tab == "light1" or settings_active_tab == "light2" then
        local start_idx = settings_active_tab == "light1" and 1 or 11
        local end_idx = start_idx + 9
        
        s:element({
            id = "settings_lights_title",
            type = "label",
            rect = { unit = "px", x = 20, y = content_y + 10, w = 220, h = 20 },
            props = { text = "Configure " .. (settings_active_tab == "light1" and "Lights 1-10" or "Lights 11-20") },
            style = { font_size = 12, color = "#A855F7", align = "left" }
        })

        local label_x = 20
        local dropdown_x = 130
        local dropdown_w = 230
        local row_h = 24
        local y_start = content_y + 35

        for i = start_idx, end_idx do
            local row_y = y_start + (i - start_idx) * row_h
            local key = "light" .. i
            local mem_p = MEM_LIGHT_BASE + (i - 1) * 2
            local mem_n = mem_p + 1

            -- Combined Filter: Prefab + Name contains index
            local filter = function(dev)
                local ph = tonumber(dev and dev.prefab_hash) or 0
                if not light_prefabs[ph] then return false end
                local name = tostring(dev and dev.display_name or "")
                return name:find(tostring(i), 1, true) ~= nil
            end

            local options, candidates = build_device_options(filter)
            local selected_index = selected_index_from_saved(candidates, mem_p, mem_n)
            settings_dropdown_selected[key] = selected_index

            s:element({
                id = "set_light_L" .. i,
                type = "label",
                rect = { unit = "px", x = label_x, y = row_y + 3, w = 120, h = 16 },
                props = { text = "Light " .. i },
                style = { font_size = 9, color = "#94A3B8", align = "left" }
            })

            s:element({
                id = "set_light_D" .. i,
                type = "select",
                rect = { unit = "px", x = dropdown_x, y = row_y, w = dropdown_w, h = 18 },
                props = {
                    options = table.concat(options, "|"),
                    selected = settings_dropdown_selected[key],
                    open = settings_dropdown_open[key],
                },
                on_toggle = function()
                    settings_dropdown_open[key] = settings_dropdown_open[key] == "true" and "false" or "true"
                    render()
                end,
                on_change = function(option_index)
                    settings_dropdown_selected[key] = tonumber(option_index) or 0
                    write_selected_device(settings_dropdown_selected[key], candidates, mem_p, mem_n)
                    settings_dropdown_open[key] = "false"
                    render()
                end
            })
        end
    elseif settings_active_tab == "light_config" then
        s:element({
            id = "settings_config_title",
            type = "label",
            rect = { unit = "px", x = 20, y = content_y + 10, w = 220, h = 20 },
            props = { text = "Automation Configuration" },
            style = { font_size = 11, color = "#10B981", align = "left" }
        })

        local label_x = 20
        local input_x = 160
        local input_w = 60
        local y_start = content_y + 35
        local row_h = 28

        -- Text Inputs for Delays
        local config_fields = {
            { id = "cfg_on_delay", label = "Turn On Delay (ticks)", mem = MEM_LIGHT_DELAY_ON },
            { id = "cfg_off_delay", label = "Turn Off Delay (ticks)", mem = MEM_LIGHT_DELAY_OFF },
            { id = "cfg_row_delay", label = "Row Delay (ticks)", mem = MEM_LIGHT_ROW_DELAY }
        }

        for i, field in ipairs(config_fields) do
            local ry = y_start + (i - 1) * row_h
            s:element({ id = field.id .. "_l", type = "label", rect = { unit = "px", x = label_x, y = ry + 4, w = 130, h = 18 }, props = { text = field.label }, style = { font_size = 10, color = "#94A3B8" } })
            
            local val = read(field.mem)
            s:element({ id = field.id .. "_bg", type = "panel", rect = { unit = "px", x = input_x, y = ry, w = input_w, h = 20 }, style = { bg = "#1E293B" } })
            s:element({
                id = field.id .. "_in",
                type = "textinput",
                rect = { unit = "px", x = input_x + 2, y = ry + 2, w = input_w - 4, h = 16 },
                props = { value = tostring(val) },
                style = { bg = "transparent", text = "#FFFFFF", font_size = 9 },
                on_change = function(v)
                    local num = tonumber(v) or 0
                        write(field.mem, num)
                        render()
                end
            })
        end

        -- Sequence Mode Dropdown
        local mode_y = y_start + (3 * row_h)
        s:element({ id = "cfg_mode_l", type = "label", rect = { unit = "px", x = label_x, y = mode_y + 4, w = 130, h = 18 }, props = { text = "Sequence Mode" }, style = { font_size = 10, color = "#94A3B8" } })
        
        local mode_options = { "Random", "Ascending", "Descending" }
        local current_mode = read(MEM_LIGHT_MODE)
        s:element({
            id = "cfg_mode_drop",
            type = "select",
            rect = { unit = "px", x = input_x, y = mode_y, w = 110, h = 20 },
            props = {
                options = table.concat(mode_options, "|"),
                selected = current_mode + 1,
                open = settings_dropdown_open["light_mode"] or "false",
            },
            on_toggle = function()
                settings_dropdown_open["light_mode"] = settings_dropdown_open["light_mode"] == "true" and "false" or "true"
                render()
            end,
            on_change = function(idx)
                write(MEM_LIGHT_MODE, tonumber(idx) - 1)
                settings_dropdown_open["light_mode"] = "false"
                render()
            end
        })

        -- Occupancy Sensor Dropdown
        local occ_y = mode_y + row_h
        s:element({ id = "cfg_occ_l", type = "label", rect = { unit = "px", x = label_x, y = occ_y + 4, w = 130, h = 18 }, props = { text = "Occupancy Sensor" }, style = { font_size = 10, color = "#94A3B8" } })
        
        local occ_filter = function(dev)
            local ph = tonumber(dev and dev.prefab_hash) or 0
            return (occupancy_sensor_prefabs or {})[ph] == true
        end
        local o_opts, o_cands = build_device_options(occ_filter)
        local o_sel = selected_index_from_saved(o_cands, MEM_OCCUPANCY_PREFAB, MEM_OCCUPANCY_NAMEHASH)
        
        s:element({
            id = "cfg_occ_drop",
            type = "select",
            rect = { unit = "px", x = input_x, y = occ_y, w = 230, h = 20 },
            props = {
                options = table.concat(o_opts, "|"),
                selected = o_sel,
                open = settings_dropdown_open["occupancy"],
            },
            on_toggle = function()
                settings_dropdown_open["occupancy"] = settings_dropdown_open["occupancy"] == "true" and "false" or "true"
                render()
            end,
            on_change = function(idx)
                write_selected_device(tonumber(idx), o_cands, MEM_OCCUPANCY_PREFAB, MEM_OCCUPANCY_NAMEHASH)
                settings_dropdown_open["occupancy"] = "false"
                render()
            end
        })
    end


end

local function render_footer()
    local right_x = 0
    local content_y = 437
    s:element({
        id = "footer_panel",
        type = "panel",
        rect = { unit = "px", x = right_x, y = content_y, w = 450, h = 20 },
        style = { bg = "#1A1A2E" }
    })
    remember_ui_handle(view, "footer_left", s:element({
        id = "footer_left",
        type = "label",
        rect = { unit = "px", x = right_x + 20, y = content_y, w = 130, h = 20 },
        props = { text = string.format("Tick %.0f | ELAPSED %dh %02dm", elapsed, gtH, gtM) },
        style = { font_size = 8, color = "#94A3B8", align = "left" }
    }))
    remember_ui_handle(view, "footer_right", s:element({
        id = "footer_right",
        type = "label",
        rect = { unit = "px", x = right_x + 370, y = content_y, w = 200, h = 20 },
        props = { text = "Current Time: " .. currenttime},
        style = { font_size = 8, color = "#94A3B8", align = "left" }
    }))
end

function update_footer()
    set_ui_props(view, "footer_left", { text = string.format("Tick %.0f | ELAPSED %dh %02dm", elapsed, gtH, gtM) })
    set_ui_props(view, "footer_right", { text = "Current Time: " .. currenttime })
end

-- =============== Render UI ===============
function render()
    local desired = view or "main"
    if surfaces[desired] == nil then
        desired = "main"
    end
    s = surfaces[desired]

    s:clear()

    -- Background (full screen)
    s:element({
        id = "bg",
        type = "panel",
        rect = { unit = "px", x = 0, y = 0, w = W, h = H },
        style = { bg = "#0D0D1A" }
    })
    render_header()
    get_hash_data()
    render_nav_tabs_full()

    
    checkbuttons()

    -- Keep automation active on every tab, not only where specific widgets are rendered.
    get_hash_data()
    get_sensordata()
    check_warning()
    read_filter()
    read_aircon()
    read_vents()

    if view == "main" then
        render_main_view()
    elseif view == "devices" then
        render_device_view()
    elseif view == "settings" then
        render_settings_view()
    end
    render_footer()
    s:commit()
end

function set_view(name)
    local desired = name or "main"
    if surfaces[desired] == nil then
        desired = "main"
    end
    local previous = view
    view = desired
    s = surfaces[desired]
    ss.ui.activate(desired)
    if previous ~= view then
        log_action("[DEBUG] View: " .. view)
    end
    render()
end

-- Initial render
log_action("RAC - Room Automation Control: Boot finished")
set_view(view)

-- ==================== Loop ====================
while true do
    tick = tick + 1
    elapsed = elapsed + 1

    -- Automation logic run every tick
    run_light_automation()

    -- render every 8 ticks
    if tick % 8 == 0 then
        currenttime = util.clock_time()
        render()
    end

    ic.yield()
end
