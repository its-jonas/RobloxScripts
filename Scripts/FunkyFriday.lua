--[[
	Funky Friday Autoplayer
	Credits: Breezipsettings (original bot)
]]

local SCRIPT_URL = "https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/Scripts/FunkyFriday.lua"

local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/refs/heads/main/UILibrary.lua"))()

local core_players       = game:GetService("Players")
local core_run           = game:GetService("RunService")
local core_vinput        = game:GetService("VirtualInputManager")
local TeleportService    = game:GetService("TeleportService")
local HttpService        = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local global_env    = (getgenv and getgenv()) or _G
local active_player = core_players.LocalPlayer
local core_gui      = active_player:WaitForChild("PlayerGui")

local gamename = "Funky Friday"
pcall(function()
	gamename = MarketplaceService:GetProductInfo(game.PlaceId).Name
end)

local DEFAULTS = {
	chances = { Sick = 70, Good = 20, Ok = 7, Bad = 2, Miss = 1 },
	windows = { SickMin = -16, SickMax = -16, Good = 100, Ok = 150, Bad = 200 },
	min_release_delay = 0.060,
	max_release_delay = 0.090,
	max_kps_enabled   = false,
	max_kps           = 15,
	enabled           = true,
}

if type(global_env.__HeadlessFFBot) == "table" and type(global_env.__HeadlessFFBot.Unload) == "function" then
	pcall(function() global_env.__HeadlessFFBot:Unload() end)
end

local bot_state = {
	active          = false,
	enabled         = false,
	connections     = {},
	tracked_notes   = {},
	cached_window   = nil,
	lane_states     = {},
	detected_side   = nil,

	chances = {
		Sick = DEFAULTS.chances.Sick,
		Good = DEFAULTS.chances.Good,
		Ok   = DEFAULTS.chances.Ok,
		Bad  = DEFAULTS.chances.Bad,
		Miss = DEFAULTS.chances.Miss,
	},
	windows = {
		SickMin = DEFAULTS.windows.SickMin,
		SickMax = DEFAULTS.windows.SickMax,
		Good    = DEFAULTS.windows.Good,
		Ok      = DEFAULTS.windows.Ok,
		Bad     = DEFAULTS.windows.Bad,
	},
	min_release_delay = DEFAULTS.min_release_delay,
	max_release_delay = DEFAULTS.max_release_delay,
	max_kps_enabled   = DEFAULTS.max_kps_enabled,
	max_kps           = DEFAULTS.max_kps,

	scroll_speed  = 800,
	speed_samples = {},
}

global_env.__HeadlessFFBot = bot_state

function bot_state:Unload()
	self.active  = false
	self.enabled = false
	for _, conn in ipairs(self.connections) do
		if typeof(conn) == "RBXScriptConnection" then
			pcall(function() conn:Disconnect() end)
		end
	end
	table.clear(self.connections)
	table.clear(self.tracked_notes)
	table.clear(self.lane_states)
	if global_env.__HeadlessFFBot == self then
		global_env.__HeadlessFFBot = nil
	end
end

local function wipe_connections()
	for _, conn in ipairs(self.connections or bot_state.connections) do
		if typeof(conn) == "RBXScriptConnection" then
			pcall(function() conn:Disconnect() end)
		end
	end
	table.clear(bot_state.connections)
	table.clear(bot_state.tracked_notes)
	table.clear(bot_state.lane_states)
end

-- fix wipe_connections (no self)
function wipe_connections()
	for _, conn in ipairs(bot_state.connections) do
		if typeof(conn) == "RBXScriptConnection" then
			pcall(function() conn:Disconnect() end)
		end
	end
	table.clear(bot_state.connections)
	table.clear(bot_state.tracked_notes)
	table.clear(bot_state.lane_states)
end

local function random_release_delay()
	local a, b = bot_state.min_release_delay, bot_state.max_release_delay
	if b < a then a, b = b, a end
	return a + math.random() * (b - a)
end

local function can_press_lane(laneState)
	if not bot_state.max_kps_enabled then return true end
	local kps = bot_state.max_kps
	if kps <= 0 then return false end
	local last = laneState.lastPressTime
	if not last then return true end
	return (os.clock() - last) >= (1 / kps)
end

local function record_lane_press(laneState)
	laneState.lastPressTime = os.clock()
end

local function roll_judgment()
	local c = bot_state.chances
	local total = (c.Sick or 0) + (c.Good or 0) + (c.Ok or 0) + (c.Bad or 0) + (c.Miss or 0)
	if total <= 0 then return "Sick" end
	local r, acc = math.random() * total, 0
	for _, name in ipairs({"Sick", "Good", "Ok", "Bad", "Miss"}) do
		acc = acc + (c[name] or 0)
		if r <= acc then return name end
	end
	return "Sick"
end

local function pick_offset_ms(judgment)
	local w = bot_state.windows
	local sickLo, sickHi = w.SickMin, w.SickMax
	if sickLo > sickHi then sickLo, sickHi = sickHi, sickLo end
	local sickOuter = math.max(math.abs(sickLo), math.abs(sickHi))

	if judgment == "Miss" then
		return nil
	elseif judgment == "Sick" then
		if sickLo == sickHi then return sickLo end
		return sickLo + math.random() * (sickHi - sickLo)
	elseif judgment == "Good" then
		local lo, hi = sickOuter, math.max(w.Good, sickOuter + 1)
		local mag = lo + math.random() * (hi - lo)
		return (math.random() < 0.5) and -mag or mag
	elseif judgment == "Ok" then
		local lo = math.max(w.Good, sickOuter)
		local hi = math.max(w.Ok, lo + 1)
		local mag = lo + math.random() * (hi - lo)
		return (math.random() < 0.5) and -mag or mag
	elseif judgment == "Bad" then
		local lo = math.max(w.Ok, w.Good, sickOuter)
		local hi = math.max(w.Bad, lo + 1)
		local mag = lo + math.random() * (hi - lo)
		return (math.random() < 0.5) and -mag or mag
	end
	return 0
end

local function ms_to_pixels(ms)
	return (ms / 1000) * bot_state.scroll_speed
end

-- Max how far past the receptor a note may still be hittable / tracked
local function max_late_pixels()
	return ms_to_pixels((bot_state.windows.Bad or 200) + 25)
end

local function max_early_pixels()
	local w = bot_state.windows
	local early = math.max(math.abs(w.SickMin or 50), math.abs(w.SickMax or 0), w.Bad or 200)
	return ms_to_pixels(early + 25)
end

local scriptable_input_supported = pcall(function()
	local b = Instance.new("InputBinding")
	b.Type = Enum.InputBindingType.Scriptable
	b:Destroy()
end)

local function locate_lane_keycode(action_instance)
	if not action_instance then return nil end
	for _, d in ipairs(action_instance:GetChildren()) do
		if d:IsA("InputBinding") then
			local k = d.KeyCode
			if k and k ~= Enum.KeyCode.Unknown then return k end
		end
	end
	return nil
end

local script_binding_cache = setmetatable({}, {__mode = "k"})

local function fetch_script_binding(action_instance)
	if not action_instance then return nil end
	local cached = script_binding_cache[action_instance]
	if cached and cached.Parent == action_instance then return cached end
	local b = Instance.new("InputBinding")
	b.Name = "AccurateAutomationBinding"
	b.Type = Enum.InputBindingType.Scriptable
	b.Parent = action_instance
	script_binding_cache[action_instance] = b
	return b
end

local function execute_press(action_instance, receptor)
	if scriptable_input_supported then
		local binding = fetch_script_binding(action_instance)
		if binding then pcall(function() binding:Fire(true) end) end
	elseif core_vinput then
		local kcode = locate_lane_keycode(action_instance)
		if kcode then pcall(function() core_vinput:SendKeyEvent(true, kcode, false, game) end) end
	end
	if receptor and receptor:IsA("GuiObject") then
		pcall(function()
			local pos = receptor.AbsolutePosition + (receptor.AbsoluteSize / 2)
			if core_vinput then
				if core_vinput.SendTouchEvent then
					core_vinput:SendTouchEvent(1, pos, Enum.UserInputState.Begin)
				elseif core_vinput.SendTouchInput then
					core_vinput:SendTouchInput(pos.X, pos.Y, Enum.UserInputState.Begin)
				end
			end
		end)
	end
end

local function execute_release(action_instance, receptor)
	if scriptable_input_supported then
		local binding = fetch_script_binding(action_instance)
		if binding then pcall(function() binding:Fire(false) end) end
	elseif core_vinput then
		local kcode = locate_lane_keycode(action_instance)
		if kcode then pcall(function() core_vinput:SendKeyEvent(false, kcode, false, game) end) end
	end
	if receptor and receptor:IsA("GuiObject") then
		pcall(function()
			local pos = receptor.AbsolutePosition + (receptor.AbsoluteSize / 2)
			if core_vinput then
				if core_vinput.SendTouchEvent then
					core_vinput:SendTouchEvent(1, pos, Enum.UserInputState.End)
				elseif core_vinput.SendTouchInput then
					core_vinput:SendTouchInput(pos.X, pos.Y, Enum.UserInputState.End)
				end
			end
		end)
	end
end

local function evaluate_special_note(note_object)
	if not note_object then return true end
	for _, key in ipairs({"NoteType", "Type", "Name"}) do
		local val = note_object:GetAttribute(key)
		if val then
			local s = string.lower(tostring(val))
			if s:find("death") or s:find("poison") or s:find("ink") or s:find("mechanic") or s:find("pea") then
				return true
			end
		end
	end
	local n = string.lower(note_object.Name)
	if n:find("death") or n:find("poison") or n:find("ink") or n:find("mechanic") then
		return true
	end
	return false
end

-- Reject non-note GUI junk that sometimes appears in Notes folders
local function is_valid_note(note_object)
	if not note_object or not note_object:IsA("GuiObject") then return false end
	if not note_object.Visible then return false end
	if note_object.AbsoluteSize.X <= 1 or note_object.AbsoluteSize.Y <= 1 then return false end
	if evaluate_special_note(note_object) then return false end
	return true
end

local function get_hold_tail(note_object)
	if not note_object then return nil end
	for _, child in ipairs(note_object:GetChildren()) do
		if child:IsA("GuiObject") and (child.ZIndex == 1 or child.Name == "Tail" or child.Name == "Body" or child.Name == "Bar") then
			return child
		end
	end
	local f = note_object:FindFirstChild("Frame")
	if f then
		for _, child in ipairs(f:GetChildren()) do
			if child:IsA("GuiObject") and (child.Name == "Bar" or child.Name == "Tail") then
				return child
			end
		end
	end
	return nil
end

local function is_hold_note(note_object)
	if not note_object then return false end
	if get_hold_tail(note_object) then return true end
	return note_object.AbsoluteSize.Y > note_object.AbsoluteSize.X * 1.5
end

local function detectPlayerSide(fields_container)
	local map = workspace:FindFirstChild("Map")
	local stages = map and map:FindFirstChild("Stages")
	if stages then
		local marker = stages:FindFirstChild(active_player.Name, true)
		if not marker and active_player.DisplayName ~= active_player.Name then
			marker = stages:FindFirstChild(active_player.DisplayName, true)
		end
		local cur = marker and marker.Parent
		while cur and cur ~= stages do
			if cur.Name:find("Left", 1, true) then return "Left" end
			if cur.Name:find("Right", 1, true) then return "Right" end
			cur = cur.Parent
		end
	end
	for _, sideName in ipairs({"Left", "Right"}) do
		local side = fields_container:FindFirstChild(sideName)
		if side and side:FindFirstChild("Inner") then
			local lane1 = side.Inner:FindFirstChild("Lane1")
			if lane1 and lane1:FindFirstChild("Receptor") then return sideName end
		end
	end
	return "Left"
end

local function getLocalField(fields_container)
	local targetSideName = detectPlayerSide(fields_container)
	bot_state.detected_side = targetSideName
	local side = fields_container:FindFirstChild(targetSideName)
	if side and side:FindFirstChild("Inner") then
		local lane1 = side.Inner:FindFirstChild("Lane1")
		if lane1 and lane1:FindFirstChild("Receptor") then return side end
	end
	for _, sideName in ipairs({"Left", "Right"}) do
		local alt = fields_container:FindFirstChild(sideName)
		if alt and alt:FindFirstChild("Inner") then
			local lane1 = alt.Inner:FindFirstChild("Lane1")
			if lane1 and lane1:FindFirstChild("Receptor") then
				bot_state.detected_side = sideName
				return alt
			end
		end
	end
	return nil
end

local function bindSong()
	wipe_connections()
	local window_node   = core_gui:FindFirstChild("Window")
	local game_frame    = window_node and window_node:FindFirstChild("Game")
	local fields_folder = game_frame and game_frame:FindFirstChild("Fields")
	local context_node  = core_gui:FindFirstChild("VSRGContext")
	if not (fields_folder and context_node) then return false end

	local localField = getLocalField(fields_folder)
	if not localField then return false end
	local inner = localField:FindFirstChild("Inner")
	if not inner then return false end

	for lane_index = 1, 12 do
		local lane_name = "Lane" .. tostring(lane_index)
		local lane   = inner:FindFirstChild(lane_name)
		local action = context_node:FindFirstChild(lane_name)
		if lane and action then
			local notesFolder = lane:FindFirstChild("Notes")
			local receptor    = lane:FindFirstChild("Receptor")
			if notesFolder and receptor then
				bot_state.tracked_notes[lane] = { receptor = receptor, action = action, notes = {} }
				bot_state.lane_states[lane] = {
					activeHoldEntry = nil, holdCount = 0, pendingRelease = nil, lastPressTime = nil,
				}
				local function track(child)
					if is_valid_note(child) then
						table.insert(bot_state.tracked_notes[lane].notes, {
							obj = child, hit = false, released = false,
							isHold = is_hold_note(child),
							lastY = child.AbsolutePosition.Y, lastTime = os.clock(),
							judgment = nil, targetOffset = nil,
						})
					end
				end
				table.insert(bot_state.connections, notesFolder.ChildAdded:Connect(track))
				for _, child in ipairs(notesFolder:GetChildren()) do track(child) end
			end
		end
	end
	bot_state.cached_window = window_node
	return true
end

local function sample_speed(entry, noteObj)
	local now, y = os.clock(), noteObj.AbsolutePosition.Y
	if entry.lastY and entry.lastTime and (now - entry.lastTime) > 0.008 then
		local dy, dt = y - entry.lastY, now - entry.lastTime
		-- only sample while note is approaching receptor (moving down, still above-ish)
		if dy > 0 and dt > 0 then
			table.insert(bot_state.speed_samples, dy / dt)
			if #bot_state.speed_samples > 12 then table.remove(bot_state.speed_samples, 1) end
			local sum = 0
			for _, v in ipairs(bot_state.speed_samples) do sum = sum + v end
			bot_state.scroll_speed = math.clamp(sum / #bot_state.speed_samples, 200, 2500)
		end
	end
	entry.lastY, entry.lastTime = y, now
end

local function cancel_pending_release(laneState, action, receptor)
	local pending = laneState.pendingRelease
	if pending then
		pending.cancel = true
		laneState.pendingRelease = nil
		execute_release(action, receptor)
	end
end

local function ensure_judgment(entry)
	if entry.judgment ~= nil then return end
	entry.judgment = roll_judgment()
	entry.targetOffset = pick_offset_ms(entry.judgment)
end

local function should_hit(entry, noteY, receptorY)
	local offsetMs = entry.targetOffset
	if offsetMs == nil then return false end

	local pixelOffset = ms_to_pixels(offsetMs)
	local lateLimit  = max_late_pixels()
	local earlyLimit = max_early_pixels()

	-- Note too far above receptor → not yet
	if noteY < receptorY - earlyLimit then
		return false
	end
	-- Note too far below receptor → never hit (stale)
	if noteY > receptorY + lateLimit then
		return false
	end

	local tol = (offsetMs == 0) and math.max(1, ms_to_pixels(4)) or 0
	return noteY >= (receptorY + pixelOffset - tol)
end

local heartbeatConn
heartbeatConn = core_run.Heartbeat:Connect(function()
	if not bot_state.active or not bot_state.enabled then return end

	local window_node = core_gui:FindFirstChild("Window")
	if window_node ~= bot_state.cached_window then
		bot_state.cached_window = window_node
		if window_node then task.defer(bindSong) end
		return
	end
	if not window_node then return end

	local lateLimit = max_late_pixels()

	for lane, data in pairs(bot_state.tracked_notes) do
		local receptor, action, laneState = data.receptor, data.action, bot_state.lane_states[lane]
		if receptor and receptor.Parent and action and laneState then
			local receptorY, notesList = receptor.AbsolutePosition.Y, data.notes
			for i = #notesList, 1, -1 do
				local entry, noteObj = notesList[i], notesList[i].obj

				-- Drop invalid / gone / special / far-past notes (no press)
				local invalid = (not noteObj)
					or (not noteObj.Parent)
					or (not noteObj.Visible)
					or (not is_valid_note(noteObj) and entry.hit == false)
					or evaluate_special_note(noteObj)

				local noteY = noteObj and noteObj.AbsolutePosition.Y
				local tooFarPast = noteY and (noteY > receptorY + lateLimit)

				if invalid or tooFarPast then
					if laneState.activeHoldEntry == entry then
						laneState.activeHoldEntry = nil
						laneState.holdCount = math.max(0, laneState.holdCount - 1)
						if laneState.holdCount == 0 then execute_release(action, receptor) end
					end
					table.remove(notesList, i)
				else
					sample_speed(entry, noteObj)
					ensure_judgment(entry)

					if entry.judgment == "Miss" or entry.targetOffset == nil then
						-- wait until past window, then drop (handled by tooFarPast)
					elseif not entry.hit then
						if should_hit(entry, noteY, receptorY) and can_press_lane(laneState) then
							if laneState.holdCount == 0 then
								cancel_pending_release(laneState, action, receptor)
							end
							entry.hit = true
							execute_press(action, receptor)
							record_lane_press(laneState)

							if not entry.isHold then
								local delay = random_release_delay()
								local pending = { cancel = false }
								laneState.pendingRelease = pending
								task.spawn(function()
									task.wait(delay)
									if pending.cancel then return end
									if laneState.pendingRelease == pending then laneState.pendingRelease = nil end
									if laneState.holdCount == 0 then execute_release(action, receptor) end
								end)
								table.remove(notesList, i)
							else
								if laneState.activeHoldEntry and laneState.activeHoldEntry ~= entry then
									laneState.activeHoldEntry.released = true
								end
								laneState.activeHoldEntry = entry
								laneState.holdCount = laneState.holdCount + 1
							end
						end
					elseif entry.isHold and laneState.activeHoldEntry == entry then
						local tail = get_hold_tail(noteObj)
						if not tail or not tail.Parent or not tail.Visible
							or (tail.AbsoluteSize.Y <= 0.8 and noteObj.AbsoluteSize.Y <= noteObj.AbsoluteSize.X * 1.3) then
							entry.released = true
							laneState.holdCount = math.max(0, laneState.holdCount - 1)
							if laneState.holdCount == 0 then execute_release(action, receptor) end
							if laneState.activeHoldEntry == entry then laneState.activeHoldEntry = nil end
							table.remove(notesList, i)
						end
					end
				end
			end
		end
	end
end)

-- ════════════════════════════════════════════════════════════
--  Config system
-- ════════════════════════════════════════════════════════════

local CONFIG_FOLDER = "JonasHub_FunkyFriday"
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.json"

local function ensure_folder()
	if isfolder and not isfolder(CONFIG_FOLDER) then
		pcall(makefolder, CONFIG_FOLDER)
	end
end

local function config_path(name)
	return CONFIG_FOLDER .. "/" .. name .. ".json"
end

local function list_configs()
	ensure_folder()
	local names = {}
	if listfiles then
		local ok, files = pcall(listfiles, CONFIG_FOLDER)
		if ok and type(files) == "table" then
			for _, f in ipairs(files) do
				local base = string.match(f, "([^/\\]+)%.json$")
				if base and base ~= "autoload" then
					table.insert(names, base)
				end
			end
		end
	end
	table.sort(names)
	return names
end

local function snapshot_config()
	return {
		chances = {
			Sick = bot_state.chances.Sick,
			Good = bot_state.chances.Good,
			Ok   = bot_state.chances.Ok,
			Bad  = bot_state.chances.Bad,
			Miss = bot_state.chances.Miss,
		},
		windows = {
			SickMin = bot_state.windows.SickMin,
			SickMax = bot_state.windows.SickMax,
			Good    = bot_state.windows.Good,
			Ok      = bot_state.windows.Ok,
			Bad     = bot_state.windows.Bad,
		},
		min_release_delay = bot_state.min_release_delay,
		max_release_delay = bot_state.max_release_delay,
		max_kps_enabled   = bot_state.max_kps_enabled,
		max_kps           = bot_state.max_kps,
		enabled           = bot_state.enabled,
	}
end

local function apply_config(cfg, ui)
	if type(cfg) ~= "table" then return end

	if cfg.chances then
		for k, v in pairs(cfg.chances) do
			if bot_state.chances[k] ~= nil then bot_state.chances[k] = v end
		end
	end
	if cfg.windows then
		for k, v in pairs(cfg.windows) do
			if bot_state.windows[k] ~= nil then bot_state.windows[k] = v end
		end
	end
	if cfg.min_release_delay then bot_state.min_release_delay = cfg.min_release_delay end
	if cfg.max_release_delay then bot_state.max_release_delay = cfg.max_release_delay end
	if cfg.max_kps ~= nil then bot_state.max_kps = cfg.max_kps end
	if cfg.max_kps_enabled ~= nil then bot_state.max_kps_enabled = cfg.max_kps_enabled end

	if ui then
		local F = ui.Flags
		if F.Sick then F.Sick:Set(bot_state.chances.Sick, true) end
		if F.Good then F.Good:Set(bot_state.chances.Good, true) end
		if F.Ok   then F.Ok:Set(bot_state.chances.Ok, true) end
		if F.Bad  then F.Bad:Set(bot_state.chances.Bad, true) end
		if F.Miss then F.Miss:Set(bot_state.chances.Miss, true) end
		if F.MaxKpsEnabled then F.MaxKpsEnabled:Set(bot_state.max_kps_enabled, true) end
		if F.MaxKps then F.MaxKps:Set(bot_state.max_kps, true) end
		if F.SickWindow then F.SickWindow:Set({ bot_state.windows.SickMin, bot_state.windows.SickMax }, true) end
		if F.GoodMax then F.GoodMax:Set(bot_state.windows.Good, true) end
		if F.OkMax   then F.OkMax:Set(bot_state.windows.Ok, true) end
		if F.BadMax  then F.BadMax:Set(bot_state.windows.Bad, true) end
		if F.ReleaseDelay then F.ReleaseDelay:Set({ bot_state.min_release_delay, bot_state.max_release_delay }, true) end
		if F.Enabled and cfg.enabled ~= nil then F.Enabled:Set(cfg.enabled, true) end
	end

	if cfg.enabled ~= nil then
		bot_state.enabled = cfg.enabled
		bot_state.active  = cfg.enabled
		if cfg.enabled then task.defer(bindSong) end
	end
end

local function save_config(name)
	if not name or name == "" then return false, "Empty name" end
	name = string.gsub(name, "[^%w%-%_ ]", "")
	if name == "" then return false, "Invalid name" end
	ensure_folder()
	local data = HttpService:JSONEncode(snapshot_config())
	if writefile then
		local ok, err = pcall(writefile, config_path(name), data)
		return ok, err
	end
	return false, "writefile unavailable"
end

local function load_config(name)
	if not name or name == "" then return nil, "Empty name" end
	if not readfile then return nil, "readfile unavailable" end
	local path = config_path(name)
	if isfile and not isfile(path) then return nil, "Not found" end
	local ok, raw = pcall(readfile, path)
	if not ok then return nil, tostring(raw) end
	local ok2, cfg = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok2 then return nil, "Invalid JSON" end
	return cfg
end

local function delete_config(name)
	if not name or name == "" then return false end
	if delfile then return pcall(delfile, config_path(name)) end
	return false
end

local function read_autoload()
	ensure_folder()
	if not readfile then return { enabled = false, name = "" } end
	if isfile and not isfile(AUTOLOAD_FILE) then return { enabled = false, name = "" } end
	local ok, raw = pcall(readfile, AUTOLOAD_FILE)
	if not ok then return { enabled = false, name = "" } end
	local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok2 or type(data) ~= "table" then return { enabled = false, name = "" } end
	return { enabled = data.enabled == true, name = tostring(data.name or "") }
end

local function write_autoload(enabled, name)
	ensure_folder()
	if not writefile then return false end
	local payload = HttpService:JSONEncode({ enabled = enabled == true, name = tostring(name or "") })
	return pcall(writefile, AUTOLOAD_FILE, payload)
end

local function queue_script_rerun()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not q then return false end
	local source = global_env.FunkyFridayScriptSource
	local url    = global_env.FunkyFridayScriptURL or SCRIPT_URL
	if type(source) == "string" and #source > 80 then
		return pcall(q, source)
	end
	return pcall(q, string.format('loadstring(game:HttpGet(%q))()', url))
end

local function server_hop()
	queue_script_rerun()
	local placeId, jobId = game.PlaceId, game.JobId
	local cursor, servers = "", {}
	for _ = 1, 5 do
		local url = string.format(
			"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
			placeId, cursor ~= "" and ("&cursor=" .. cursor) or ""
		)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if not ok or not body then break end
		local ok2, data = pcall(function() return HttpService:JSONDecode(body) end)
		if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end
		for _, s in ipairs(data.data) do
			if s.id and s.id ~= jobId and (s.playing or 0) < (s.maxPlayers or 1) then
				table.insert(servers, s.id)
			end
		end
		if data.nextPageCursor then cursor = data.nextPageCursor else break end
		if #servers >= 5 then break end
	end
	if #servers == 0 then
		pcall(function() TeleportService:Teleport(placeId, active_player) end)
		return false, "No other servers found"
	end
	local target = servers[math.random(1, #servers)]
	return pcall(function()
		TeleportService:TeleportToPlaceInstance(placeId, target, active_player)
	end)
end

-- ════════════════════════════════════════════════════════════
--  UI
-- ════════════════════════════════════════════════════════════

local Window = Lumen:CreateWindow({
	Title    = "Jonas Hub",
	SubTitle = gamename,
	Keybind  = Enum.KeyCode.LeftControl,
})

local MainTab     = Window:AddTab("Main", "rbxassetid://7733960981")
local SettingsTab = Window:AddTab("Settings", "rbxassetid://7734053499")
local MiscTab     = Window:AddTab("Misc", "rbxassetid://7734055921")

local mainSec = MainTab:AddSection("Auto Player")
local statusLabel = mainSec:AddLabel("Status: Idle")

mainSec:AddToggle("Enabled", {
	Name = "Enable Autoplayer",
	Description = "Turns the auto-player on / off",
	Default = true,
	Callback = function(on)
		bot_state.enabled = on
		bot_state.active  = on
		if on then
			local ok = bindSong()
			if ok then
				statusLabel:Set("Status: Active  ·  Side: " .. (bot_state.detected_side or "?"))
				Window:Notify({ Title = "Autoplayer", Message = "Enabled · Side: " .. (bot_state.detected_side or "Unknown"), Type = "Success", Duration = 3 })
			else
				statusLabel:Set("Status: Waiting for song…")
				Window:Notify({ Title = "Autoplayer", Message = "Waiting for a song to start", Type = "Info", Duration = 3 })
			end
		else
			wipe_connections()
			statusLabel:Set("Status: Disabled")
			Window:Notify({ Title = "Autoplayer", Message = "Disabled", Type = "Warning", Duration = 2 })
		end
	end,
})

mainSec:AddButton({
	Name = "Rebind / Refresh", Description = "Force re-detect lanes & side",
	ButtonText = "Refresh",
	Callback = function()
		if not bot_state.enabled then
			Window:Notify({ Title = "Autoplayer", Message = "Enable the autoplayer first", Type = "Warning" })
			return
		end
		local ok = bindSong()
		if ok then
			statusLabel:Set("Status: Active  ·  Side: " .. (bot_state.detected_side or "?"))
			Window:Notify({ Title = "Autoplayer", Message = "Rebinded · Side: " .. (bot_state.detected_side or "?"), Type = "Success" })
		else
			statusLabel:Set("Status: Waiting for song…")
			Window:Notify({ Title = "Autoplayer", Message = "No active song found", Type = "Error" })
		end
	end,
})

local chanceSec = MainTab:AddSection("Judgment Chances (%)")
local function makeChanceSlider(id, name, default)
	chanceSec:AddSlider(id, {
		Name = name, Min = 0, Max = 100, Default = default, Increment = 1, Suffix = "%",
		Callback = function(v) bot_state.chances[id] = v end,
	})
end
makeChanceSlider("Sick", "Sick Chance", DEFAULTS.chances.Sick)
makeChanceSlider("Good", "Good Chance", DEFAULTS.chances.Good)
makeChanceSlider("Ok",   "Ok Chance",   DEFAULTS.chances.Ok)
makeChanceSlider("Bad",  "Bad Chance",  DEFAULTS.chances.Bad)
makeChanceSlider("Miss", "Miss Chance", DEFAULTS.chances.Miss)

local kpsSec = MainTab:AddSection("KPS Limit (per key)")
kpsSec:AddToggle("MaxKpsEnabled", {
	Name = "Enable Max KPS", Description = "Cap how fast each key can be pressed",
	Default = false, Callback = function(on) bot_state.max_kps_enabled = on end,
})
kpsSec:AddSlider("MaxKps", {
	Name = "Maximum KPS", Description = "Max presses/sec on each individual key",
	Min = 1, Max = 100, Default = 15, Increment = 1, Suffix = " kps",
	Callback = function(v) bot_state.max_kps = v end,
})

local winSec = SettingsTab:AddSection("Judgment Windows (ms)")
winSec:AddRangeSlider("SickWindow", {
	Name = "Sick Window", Description = "Early (neg) → Late (pos). 0–0 = perfect.",
	Min = -50, Max = 50, Default = { DEFAULTS.windows.SickMin, DEFAULTS.windows.SickMax },
	Increment = 1, Suffix = " ms", MinGap = 0,
	Callback = function(lo, hi)
		bot_state.windows.SickMin = lo
		bot_state.windows.SickMax = hi
	end,
})
winSec:AddSlider("GoodMax", {
	Name = "Good Max", Min = 50, Max = 150, Default = DEFAULTS.windows.Good, Increment = 1, Suffix = " ms",
	Callback = function(v) bot_state.windows.Good = v end,
})
winSec:AddSlider("OkMax", {
	Name = "Ok Max", Min = 100, Max = 200, Default = DEFAULTS.windows.Ok, Increment = 1, Suffix = " ms",
	Callback = function(v) bot_state.windows.Ok = v end,
})
winSec:AddSlider("BadMax", {
	Name = "Bad Max", Min = 150, Max = 250, Default = DEFAULTS.windows.Bad, Increment = 1, Suffix = " ms",
	Callback = function(v) bot_state.windows.Bad = v end,
})

local relSec = SettingsTab:AddSection("Release Delay")
relSec:AddRangeSlider("ReleaseDelay", {
	Name = "Release Delay", Description = "Min – Max hold time for non-hold notes",
	Min = 0, Max = 0.5,
	Default = { DEFAULTS.min_release_delay, DEFAULTS.max_release_delay },
	Increment = 0.005, Suffix = " s", MinGap = 0,
	Callback = function(low, high)
		bot_state.min_release_delay = low
		bot_state.max_release_delay = high
	end,
})

local cfgSec = MiscTab:AddSection("Configs")
local savedAutoload = read_autoload()
local configNameInput = cfgSec:AddInput("ConfigName", {
	Name = "Config Name", Placeholder = "my config…", Default = "",
})

local function current_config_name()
	local fromList = Window.Flags.ConfigList and Window.Flags.ConfigList.Value
	if type(fromList) == "string" and fromList ~= "" then return fromList end
	if type(savedAutoload.name) == "string" and savedAutoload.name ~= "" then return savedAutoload.name end
	local typed = configNameInput and configNameInput:Get()
	if type(typed) == "string" then
		typed = string.gsub(typed, "^%s+", ""):gsub("%s+$", "")
		if typed ~= "" then return typed end
	end
	return ""
end

local function persist_autoload(enabled, name)
	if name == nil or name == "" then name = current_config_name() end
	if (name == nil or name == "") and type(savedAutoload.name) == "string" then name = savedAutoload.name end
	enabled = enabled == true
	name = tostring(name or "")
	write_autoload(enabled, name)
	savedAutoload.enabled = enabled
	savedAutoload.name = name
	return enabled, name
end

local configDropdown
local function refresh_config_list(selectName)
	local names = list_configs()
	if configDropdown and configDropdown.Refresh then
		configDropdown:Refresh(names)
		if selectName and selectName ~= "" then configDropdown:Set(selectName, true) end
	end
end

configDropdown = cfgSec:AddDropdown("ConfigList", {
	Name = "Saved Configs",
	Items = list_configs(),
	Default = (savedAutoload.name ~= "" and savedAutoload.name) or nil,
	AllowNone = true,
	Callback = function(value)
		if savedAutoload.enabled and type(value) == "string" and value ~= "" then
			persist_autoload(true, value)
		end
	end,
})

cfgSec:AddToggle("AutoloadEnabled", {
	Name = "Autoload Config",
	Description = "Load the selected config automatically when the script starts",
	Default = savedAutoload.enabled == true,
	Callback = function(on)
		local _, savedName = persist_autoload(on, current_config_name())
		if on then
			if savedName == "" then
				Window:Notify({ Title = "Configs", Message = "Autoload on, but no config selected — pick one and press Set", Type = "Warning", Duration = 4 })
			else
				Window:Notify({ Title = "Configs", Message = "Will autoload \"" .. savedName .. "\"", Type = "Info", Duration = 2 })
			end
		end
	end,
})

cfgSec:AddButton({
	Name = "Set Autoload Config", Description = "Use the currently selected config for autoload",
	ButtonText = "Set",
	Callback = function()
		local name = current_config_name()
		if name == "" then
			Window:Notify({ Title = "Configs", Message = "Select or type a config name first", Type = "Warning" })
			return
		end
		if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(true, true) end
		persist_autoload(true, name)
		Window:Notify({ Title = "Configs", Message = "Autoload set to \"" .. name .. "\"", Type = "Success" })
	end,
})

cfgSec:AddButton({
	Name = "Save Config", ButtonText = "Save",
	Callback = function()
		local name = (configNameInput and configNameInput:Get()) or ""
		name = string.gsub(tostring(name), "^%s+", ""):gsub("%s+$", "")
		if name == "" then name = current_config_name() end
		if name == "" then
			Window:Notify({ Title = "Configs", Message = "Enter a config name first", Type = "Warning" })
			return
		end
		local ok, err = save_config(name)
		if ok then
			refresh_config_list(name)
			if savedAutoload.enabled then persist_autoload(true, name) end
			Window:Notify({ Title = "Configs", Message = "Saved \"" .. name .. "\"", Type = "Success" })
		else
			Window:Notify({ Title = "Configs", Message = "Save failed: " .. tostring(err), Type = "Error" })
		end
	end,
})

cfgSec:AddButton({
	Name = "Load Config", ButtonText = "Load",
	Callback = function()
		local name = current_config_name()
		if name == "" then
			Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" })
			return
		end
		local cfg, err = load_config(name)
		if not cfg then
			Window:Notify({ Title = "Configs", Message = "Load failed: " .. tostring(err), Type = "Error" })
			return
		end
		apply_config(cfg, Window)
		Window:Notify({ Title = "Configs", Message = "Loaded \"" .. name .. "\"", Type = "Success" })
	end,
})

cfgSec:AddButton({
	Name = "Delete Config", ButtonText = "Delete",
	Callback = function()
		local name = current_config_name()
		if name == "" then
			Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" })
			return
		end
		if delete_config(name) then
			if savedAutoload.name == name then
				persist_autoload(false, "")
				if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(false, true) end
			end
			refresh_config_list()
			Window:Notify({ Title = "Configs", Message = "Deleted \"" .. name .. "\"", Type = "Success" })
		else
			Window:Notify({ Title = "Configs", Message = "Delete failed", Type = "Error" })
		end
	end,
})

cfgSec:AddButton({
	Name = "Reset to Defaults", ButtonText = "Reset",
	Callback = function()
		apply_config({
			chances = { Sick = 70, Good = 20, Ok = 7, Bad = 2, Miss = 1 },
			windows = { SickMin = -50, SickMax = 15, Good = 100, Ok = 150, Bad = 200 },
			min_release_delay = DEFAULTS.min_release_delay,
			max_release_delay = DEFAULTS.max_release_delay,
			max_kps_enabled = DEFAULTS.max_kps_enabled,
			max_kps = DEFAULTS.max_kps,
			enabled = DEFAULTS.enabled,
		}, Window)
		Window:Notify({ Title = "Configs", Message = "Reset to defaults", Type = "Success" })
	end,
})

local srvSec = MiscTab:AddSection("Server")
srvSec:AddButton({
	Name = "Rejoin Server", ButtonText = "Rejoin",
	Callback = function()
		queue_script_rerun()
		Window:Notify({ Title = "Server", Message = "Rejoining (script queued)…", Type = "Info", Duration = 2 })
		task.defer(function()
			local ok, err = pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, active_player)
			end)
			if not ok then
				Window:Notify({ Title = "Server", Message = "Rejoin failed: " .. tostring(err), Type = "Error" })
			end
		end)
	end,
})
srvSec:AddButton({
	Name = "Server Hop", ButtonText = "Hop",
	Callback = function()
		Window:Notify({ Title = "Server", Message = "Finding a server (script queued)…", Type = "Info", Duration = 2 })
		task.spawn(function()
			local ok, err = server_hop()
			if not ok then
				Window:Notify({ Title = "Server", Message = tostring(err or "Hop failed"), Type = "Warning" })
			end
		end)
	end,
})

local scriptSec = MiscTab:AddSection("Script")
scriptSec:AddButton({
	Name = "Unload Script", ButtonText = "Unload",
	Callback = function()
		bot_state:Unload()
		if heartbeatConn then heartbeatConn:Disconnect(); heartbeatConn = nil end
		Window:Destroy()
	end,
})

task.defer(function()
	local al = read_autoload()
	if al.enabled then
		if al.name == "" then
			Window:Notify({ Title = "Configs", Message = "Autoload is on but no config name is set", Type = "Warning", Duration = 4 })
		else
			local cfg, err = load_config(al.name)
			if cfg then
				apply_config(cfg, Window)
				Window:Notify({ Title = "Configs", Message = "Autoloaded \"" .. al.name .. "\"", Type = "Success", Duration = 3 })
			else
				Window:Notify({ Title = "Configs", Message = "Autoload failed for \"" .. al.name .. "\": " .. tostring(err), Type = "Error", Duration = 5 })
			end
		end
	end

	if bot_state.enabled then
		bot_state.active = true
		local ok = bindSong()
		if ok then
			statusLabel:Set("Status: Active  ·  Side: " .. (bot_state.detected_side or "?"))
		else
			statusLabel:Set("Status: Waiting for song…")
		end
	else
		statusLabel:Set("Status: Disabled")
	end
end)

Window:Notify({
	Title    = "Jonas Hub",
	Message  = "Loaded · " .. tostring(gamename) .. " · LeftControl to hide",
	Type     = "Success",
	Duration = 4,
})
