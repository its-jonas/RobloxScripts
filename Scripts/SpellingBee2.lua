local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/UILibrary.lua"))();

if (getgenv().execute) then
    return;
end;

getgenv().execute = true;

local SCRIPT_URL = "https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/SpellingBee2.lua";

-- variables
local marketplace_service = game:GetService("MarketplaceService");
local replicated_storage = game:GetService("ReplicatedStorage");
local sound_service = game:GetService("SoundService");
local players = game:GetService("Players");
local TeleportService = game:GetService("TeleportService");
local HttpService = game:GetService("HttpService");
local local_player = players.LocalPlayer;

local gamename = "Auto Answer";
pcall(function()
    gamename = marketplace_service:GetProductInfo(game.PlaceId).Name;
end);

-- typing spot
local SPOT_X = -49.8849983215332;
local SPOT_Z = -46.16299819946289;
local SPOT_EPSILON = 0.001;

-- default settings
local DEFAULTS = {
    auto_type = true;
    auto_enter = true;
    typo_chance = 0; -- percent, 0-100
    smart_delay = {
        enabled = true;
        delay = {0.04, 0.16};
    };
    type_delay = {1.4, 2};
    enter_delay = 0.1;
    typo_fix_delay = {0.1, 0.3};
};

getgenv().settings = {
    auto_type = DEFAULTS.auto_type;
    auto_enter = DEFAULTS.auto_enter;
    typo_chance = DEFAULTS.typo_chance;
    smart_delay = {
        enabled = DEFAULTS.smart_delay.enabled;
        delay = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] };
    };
    type_delay = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] };
    enter_delay = DEFAULTS.enter_delay;
    typo_fix_delay = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] };
};

-- script variables
local current_word;
local type_token = 0;

-- functions
local remove_number = function(word)
    return word:gsub("%s?%(%d+%)", "");
end;

-- known wrong spellings in the sound names -> the word that should actually be typed
local word_corrections = {
    ["genuis"] = "genius";
    ["hydroeletric"] = "hydroelectric";
    ["yt"] = "youtube";
    ["uncostutional"] = "unconstitutional";
    ["golfish"] = "goldfish";
};

local fix_word = function(word)
    word = remove_number(word);
    local corrected = word_corrections[word:lower()];
    if (corrected) then
        return corrected;
    end;
    return word;
end;

local random_delay = function(min, max)
    return min + math.random() * (max - min);
end;

local get_smart_delay = function()
    local delay = getgenv().settings.smart_delay.delay;
    return random_delay(delay[1], delay[2]);
end;

local key_pause = function()
    if (getgenv().settings.smart_delay.enabled) then
        task.wait(get_smart_delay());
    end;
end;

local get_player_position = function()
    local character = local_player.Character;
    if (not character) then return nil end;
    local root = character:FindFirstChild("HumanoidRootPart");
    if (root) then
        return root.Position;
    end;
    local ok, pivot = pcall(function()
        return character:GetPivot().Position;
    end);
    if (ok) then return pivot end;
    return nil;
end;

local is_at_typing_spot = function()
    local pos = get_player_position();
    if (not pos) then return false end;
    return math.abs(pos.X - SPOT_X) <= SPOT_EPSILON
        and math.abs(pos.Z - SPOT_Z) <= SPOT_EPSILON;
end;

-- qwerty rows, left to right, for horizontal neighbours only
local keyboard_rows = {
    {"q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]"},
    {"a", "s", "d", "f", "g", "h", "j", "k", "l", ";"},
    {"z", "x", "c", "v", "b", "n", "m", ",", ".", "/"},
};

local typo_neighbors = {};
for _, row in ipairs(keyboard_rows) do
    for i, key in ipairs(row) do
        local list = {};
        if (row[i - 1]) then table.insert(list, row[i - 1]) end;
        if (row[i + 1]) then table.insert(list, row[i + 1]) end;
        typo_neighbors[key] = list;
    end;
end;

local get_typo_char = function(char)
    local neighbors = typo_neighbors[char];
    if (not neighbors or #neighbors == 0) then return nil end;
    return neighbors[math.random(1, #neighbors)];
end;

local cancel_typing = function()
    type_token = type_token + 1;
end;

local get_submit_remote = function()
    local remotes = replicated_storage:FindFirstChild("Remotes");
    if (not remotes) then return nil end;
    local remote = remotes:FindFirstChild("SubmitAnswer");
    if (remote) then return remote end;
    local ok, waited = pcall(function()
        return remotes:WaitForChild("SubmitAnswer", 1);
    end);
    if (ok) then return waited end;
    return nil;
end;

local cached_textbox = nil;
local cached_labels = nil;

local get_answer_textbox = function()
    if (cached_textbox and cached_textbox.Parent) then
        return cached_textbox;
    end;
    cached_textbox = nil;

    local player_gui = local_player:FindFirstChild("PlayerGui");
    if (not player_gui) then return nil end;

    local main_gui = player_gui:FindFirstChild("MainGui");
    local answer_frame = main_gui and main_gui:FindFirstChild("AnswerFrame");
    if (answer_frame) then
        local box = answer_frame:FindFirstChildWhichIsA("TextBox", true);
        if (box) then
            cached_textbox = box;
            return box;
        end;
    end;

    for _, d in ipairs(player_gui:GetDescendants()) do
        if (d:IsA("TextBox")) then
            local name = d.Name:lower();
            if (name:find("answer") or name:find("type") or name:find("word") or name:find("input")) then
                cached_textbox = d;
                return d;
            end;
        end;
    end;

    for _, d in ipairs(player_gui:GetDescendants()) do
        if (d:IsA("TextBox")) then
            local visible = d.Visible;
            local p = d.Parent;
            while (visible and p and p ~= player_gui) do
                if (p:IsA("GuiObject") and not p.Visible) then
                    visible = false;
                end;
                p = p.Parent;
            end;
            if (visible) then
                cached_textbox = d;
                return d;
            end;
        end;
    end;

    return nil;
end;

local get_submission_labels = function()
    if (cached_labels and #cached_labels > 0) then
        local alive = true;
        for _, label in ipairs(cached_labels) do
            if (not label.Parent) then
                alive = false;
                break;
            end;
        end;
        if (alive) then return cached_labels end;
    end;

    local labels = {};
    local seen = {};
    local function add(obj)
        if (obj and not seen[obj]) then
            seen[obj] = true;
            table.insert(labels, obj);
        end;
    end;

    local scriptables = workspace:FindFirstChild("Scriptables");
    local board = scriptables and scriptables:FindFirstChild("MainBoard");
    local surface = board and board:FindFirstChild("SurfaceGui");
    if (surface) then
        for _, d in ipairs(surface:GetDescendants()) do
            if ((d:IsA("TextLabel") or d:IsA("TextBox")) and string.find(d.Name, "Submission", 1, true)) then
                add(d);
            end;
        end;
    end;

    for _, d in ipairs(workspace:GetDescendants()) do
        if ((d:IsA("TextLabel") or d:IsA("TextBox")) and string.find(d.Name, "Submission", 1, true)) then
            add(d);
        end;
    end;

    cached_labels = labels;
    return labels;
end;

local set_typed_text = function(text, labels)
    local textbox = get_answer_textbox();
    if (textbox) then
        pcall(function()
            textbox.Text = text;
        end);
    end;
    if (labels) then
        for _, label in ipairs(labels) do
            if (label.Parent) then
                pcall(function()
                    label.Text = text;
                end);
            end;
        end;
    end;
end;

local fire_type = function(submit_remote, text, labels)
    set_typed_text(text, labels);
    pcall(function()
        submit_remote:FireServer("Type", text);
    end);
end;

local input_word = function(word, force)
    if (not word or word == "") then return end;
    if ((not force) and (not getgenv().settings.auto_type)) then return end;
    if (not is_at_typing_spot()) then
        print("not at typing spot, skipping");
        return;
    end;

    type_token = type_token + 1;
    local token = type_token;

    local cancelled = function()
        if (token ~= type_token) then return true end;
        if ((not force) and (not getgenv().settings.auto_type)) then return true end;
        if (not is_at_typing_spot()) then return true end;
        return false;
    end;

    -- delay before typing
    local type_delay = getgenv().settings.type_delay;
    local pre_delay = random_delay(type_delay[1], type_delay[2]);
    print(string.format("[Auto Answer] word=%s | pre-delay=%.2fs", word, pre_delay));
    task.wait(pre_delay);
    if (cancelled()) then return end;

    local submit_remote = get_submit_remote();
    if (not submit_remote) then
        print("SubmitAnswer remote not found");
        return;
    end;

    local labels = get_submission_labels();
    get_answer_textbox();
    set_typed_text("", labels);

    print("word inputted", word);
    local cur = "";
    for i = 1, #word do
        if (cancelled()) then return end;

        local char = word:sub(i, i);
        local lower = char:lower();

        local typo_chance = getgenv().settings.typo_chance or 0;
        local typo_char = nil;
        if (typo_chance > 0 and math.random() * 100 < typo_chance) then
            typo_char = get_typo_char(lower);
        end;

        if (typo_char) then
            fire_type(submit_remote, cur .. typo_char, labels);

            local fix_delay = getgenv().settings.typo_fix_delay;
            task.wait(random_delay(fix_delay[1], fix_delay[2]));
            if (cancelled()) then return end;
        end;

        if (getgenv().settings.smart_delay.enabled) then
            local speed = getgenv().settings.smart_delay.delay;
            task.wait(random_delay(speed[1], speed[2]));
        end;
        if (cancelled()) then return end;

        cur = cur .. char;
        fire_type(submit_remote, cur, labels);
    end;

    -- delay before submitting
    local enter_delay = getgenv().settings.enter_delay;
    if (enter_delay and enter_delay > 0) then
        task.wait(enter_delay);
    end;
    if (cancelled()) then return end;

    set_typed_text(word, labels);

    if (getgenv().settings.auto_enter) then
        pcall(function()
            submit_remote:FireServer("Submit", word);
        end);
    end;
end;

-- word database
local sound_to_word_map = {};

local function load_word_database()
    table.clear(sound_to_word_map);
    local modules = replicated_storage:FindFirstChild("Modules");
    local data = modules and modules:FindFirstChild("Data");
    if (data) then
        for _, v in ipairs(data:GetChildren()) do
            if (v.Name:find("WordData")) then
                local success, word_module = pcall(function()
                    return require(v);
                end);
                if (success and type(word_module) == "table") then
                    for _, difficulty_data in pairs(word_module) do
                        if (type(difficulty_data) == "table") then
                            for _, word_entry in ipairs(difficulty_data) do
                                if (type(word_entry) == "table" and word_entry.id and word_entry.word) then
                                    sound_to_word_map[word_entry.id] = word_entry.word;
                                end;
                            end;
                        end;
                    end;
                end;
            end;
        end;
    end;

    local count = 0;
    for _ in pairs(sound_to_word_map) do
        count = count + 1;
    end;
    return count;
end;

-- config system
local CONFIG_FOLDER = "JonasHub_AutoAnswer";
local AUTOLOAD_FILE = CONFIG_FOLDER .. "/autoload.json";

local function ensure_folder()
    if isfolder and not isfolder(CONFIG_FOLDER) then
        pcall(makefolder, CONFIG_FOLDER);
    end;
end;

local function config_path(name)
    return CONFIG_FOLDER .. "/" .. name .. ".json";
end;

local function list_configs()
    ensure_folder();
    local names = {};
    if listfiles then
        local ok, files = pcall(listfiles, CONFIG_FOLDER);
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local base = string.match(f, "([^/\\]+)%.json$");
                if base and base ~= "autoload" then
                    table.insert(names, base);
                end;
            end;
        end;
    end;
    table.sort(names);
    return names;
end;

local function snapshot_config()
    local s = getgenv().settings;
    return {
        auto_type = s.auto_type,
        auto_enter = s.auto_enter,
        typo_chance = s.typo_chance,
        smart_delay_enabled = s.smart_delay.enabled,
        smart_delay = { s.smart_delay.delay[1], s.smart_delay.delay[2] },
        type_delay = { s.type_delay[1], s.type_delay[2] },
        enter_delay = s.enter_delay,
        typo_fix_delay = { s.typo_fix_delay[1], s.typo_fix_delay[2] },
    };
end;

local function apply_config(cfg, ui)
    if type(cfg) ~= "table" then return end;
    local s = getgenv().settings;

    if cfg.auto_type ~= nil then s.auto_type = cfg.auto_type == true end;
    if cfg.auto_enter ~= nil then s.auto_enter = cfg.auto_enter == true end;
    if cfg.typo_chance ~= nil then s.typo_chance = tonumber(cfg.typo_chance) or s.typo_chance end;
    if cfg.smart_delay_enabled ~= nil then s.smart_delay.enabled = cfg.smart_delay_enabled == true end;
    if type(cfg.smart_delay) == "table" then
        s.smart_delay.delay = {
            tonumber(cfg.smart_delay[1]) or s.smart_delay.delay[1],
            tonumber(cfg.smart_delay[2]) or s.smart_delay.delay[2],
        };
    end;
    if type(cfg.type_delay) == "table" then
        s.type_delay = {
            tonumber(cfg.type_delay[1]) or s.type_delay[1],
            tonumber(cfg.type_delay[2]) or s.type_delay[2],
        };
    end;
    if cfg.enter_delay ~= nil then s.enter_delay = tonumber(cfg.enter_delay) or s.enter_delay end;
    if type(cfg.typo_fix_delay) == "table" then
        s.typo_fix_delay = {
            tonumber(cfg.typo_fix_delay[1]) or s.typo_fix_delay[1],
            tonumber(cfg.typo_fix_delay[2]) or s.typo_fix_delay[2],
        };
    end;

    if ui then
        local F = ui.Flags;
        if F.AutoType then F.AutoType:Set(s.auto_type, true) end;
        if F.AutoEnter then F.AutoEnter:Set(s.auto_enter, true) end;
        if F.SmartDelay then F.SmartDelay:Set(s.smart_delay.enabled, true) end;
        if F.TypingSpeed then F.TypingSpeed:Set(s.smart_delay.delay, true) end;
        if F.DelayBeforeTyping then F.DelayBeforeTyping:Set(s.type_delay, true) end;
        if F.DelayBeforeEnter then F.DelayBeforeEnter:Set(s.enter_delay, true) end;
        if F.TypoChance then F.TypoChance:Set(s.typo_chance, true) end;
        if F.TypoFixDelay then F.TypoFixDelay:Set(s.typo_fix_delay, true) end;
    end;
end;

local function save_config(name)
    if not name or name == "" then return false, "Empty name" end;
    name = string.gsub(name, "[^%w%-%_ ]", "");
    if name == "" then return false, "Invalid name" end;
    ensure_folder();
    local data = HttpService:JSONEncode(snapshot_config());
    if writefile then
        local ok, err = pcall(writefile, config_path(name), data);
        return ok, err;
    end;
    return false, "writefile unavailable";
end;

local function load_config(name)
    if not name or name == "" then return nil, "Empty name" end;
    if not readfile then return nil, "readfile unavailable" end;
    local path = config_path(name);
    if isfile and not isfile(path) then return nil, "Not found" end;
    local ok, raw = pcall(readfile, path);
    if not ok then return nil, tostring(raw) end;
    local ok2, cfg = pcall(function() return HttpService:JSONDecode(raw) end);
    if not ok2 then return nil, "Invalid JSON" end;
    return cfg;
end;

local function delete_config(name)
    if not name or name == "" then return false end;
    if delfile then return pcall(delfile, config_path(name)) end;
    return false;
end;

local function read_autoload()
    ensure_folder();
    if not readfile then return { enabled = false, name = "" } end;
    if isfile and not isfile(AUTOLOAD_FILE) then return { enabled = false, name = "" } end;
    local ok, raw = pcall(readfile, AUTOLOAD_FILE);
    if not ok then return { enabled = false, name = "" } end;
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end);
    if not ok2 or type(data) ~= "table" then return { enabled = false, name = "" } end;
    return { enabled = data.enabled == true, name = tostring(data.name or "") };
end;

local function write_autoload(enabled, name)
    ensure_folder();
    if not writefile then return false end;
    local payload = HttpService:JSONEncode({ enabled = enabled == true, name = tostring(name or "") });
    return pcall(writefile, AUTOLOAD_FILE, payload);
end;

local function queue_script_rerun()
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport);
    if not q then return false end;
    local source = getgenv().AutoAnswerScriptSource;
    local url = getgenv().AutoAnswerScriptURL or SCRIPT_URL;
    if type(source) == "string" and #source > 80 then
        return pcall(q, source);
    end;
    if type(url) == "string" and url ~= "" then
        return pcall(q, string.format('loadstring(game:HttpGet(%q))()', url));
    end;
    return false;
end;

local function server_hop()
    queue_script_rerun();
    local placeId, jobId = game.PlaceId, game.JobId;
    local cursor, servers = "", {};
    for _ = 1, 5 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
            placeId, cursor ~= "" and ("&cursor=" .. cursor) or ""
        );
        local ok, body = pcall(function() return game:HttpGet(url) end);
        if not ok or not body then break end;
        local ok2, data = pcall(function() return HttpService:JSONDecode(body) end);
        if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end;
        for _, s in ipairs(data.data) do
            if s.id and s.id ~= jobId and (s.playing or 0) < (s.maxPlayers or 1) then
                table.insert(servers, s.id);
            end;
        end;
        if data.nextPageCursor then cursor = data.nextPageCursor else break end;
        if #servers >= 5 then break end;
    end;
    if #servers == 0 then
        pcall(function() TeleportService:Teleport(placeId, local_player) end);
        return false, "No other servers found";
    end;
    local target = servers[math.random(1, #servers)];
    return pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId, target, local_player);
    end);
end;

-- ui
local initial_word_count = load_word_database();

local Window = Lumen:CreateWindow({
    Title = "Jonas Hub",
    SubTitle = gamename,
    Keybind = Enum.KeyCode.LeftControl,
});

local Main = Window:AddTab("Auto Typer", "rbxassetid://7733960981");
local MiscTab = Window:AddTab("Misc", "rbxassetid://7734055921");

local Auto = Main:AddSection("Auto Type");
local Timing = Main:AddSection("Timing");
local Typos = Main:AddSection("Typos");
local Manual = Main:AddSection("Manual");

Auto:AddToggle("AutoType", {
    Name = "Auto Type",
    Description = "Automatically answer the detected word",
    Default = DEFAULTS.auto_type,
    Callback = function(on)
        getgenv().settings.auto_type = on;
        if (not on) then
            cancel_typing();
        end;
    end,
});

Auto:AddToggle("AutoEnter", {
    Name = "Auto Enter",
    Description = "Fire Submit after typing the word",
    Default = DEFAULTS.auto_enter,
    Callback = function(on)
        getgenv().settings.auto_enter = on;
    end,
});

local word_label = Auto:AddLabel("Current word: —");
local db_label = Auto:AddLabel("Word database: " .. initial_word_count .. " words");

Auto:AddButton({
    Name = "Reload Word Database",
    Description = "Re-read ReplicatedStorage.Modules.Data WordData modules",
    ButtonText = "Reload",
    Callback = function()
        local count = load_word_database();
        db_label:Set("Word database: " .. count .. " words");
        Window:Notify({ Title = "Auto Typer", Message = "Loaded " .. count .. " words", Type = "Success", Duration = 2 });
    end,
});

Timing:AddToggle("SmartDelay", {
    Name = "Smart Delay",
    Description = "Delay between each step of typing",
    Default = DEFAULTS.smart_delay.enabled,
    Callback = function(on)
        getgenv().settings.smart_delay.enabled = on;
    end,
});

Timing:AddRangeSlider("TypingSpeed", {
    Name = "Typing Speed",
    Description = "Min / max delay between each letter (lower = faster)",
    Min = 0,
    Max = 1,
    Default = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] },
    Increment = 0.01,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.smart_delay.delay = {low, high};
    end,
});

Timing:AddRangeSlider("DelayBeforeTyping", {
    Name = "Delay Before Typing",
    Description = "Min / max wait before typing starts",
    Min = 0,
    Max = 5,
    Default = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] },
    Increment = 0.05,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.type_delay = {low, high};
    end,
});

Timing:AddSlider("DelayBeforeEnter", {
    Name = "Delay Before Enter",
    Description = "Wait after the last letter before firing Submit",
    Min = 0,
    Max = 3,
    Default = DEFAULTS.enter_delay,
    Increment = 0.05,
    Suffix = "s",
    Callback = function(v)
        getgenv().settings.enter_delay = v;
    end,
});

Typos:AddSlider("TypoChance", {
    Name = "Typo Chance",
    Description = "Chance per letter to mistype a neighboring key (auto-fixed)",
    Min = 0,
    Max = 100,
    Default = DEFAULTS.typo_chance,
    Increment = 1,
    Suffix = "%",
    Callback = function(v)
        getgenv().settings.typo_chance = v;
    end,
});

Typos:AddRangeSlider("TypoFixDelay", {
    Name = "Typo Fix Delay",
    Description = "Min / max wait after a typo before fixing it",
    Min = 0,
    Max = 2,
    Default = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] },
    Increment = 0.01,
    MinGap = 0,
    Suffix = "s",
    Callback = function(low, high)
        getgenv().settings.typo_fix_delay = {low, high};
    end,
});

Manual:AddButton({
    Name = "Type Current Word",
    Description = "Type the last detected word again",
    ButtonText = "Type",
    Callback = function()
        if (current_word and current_word ~= "") then
            task.spawn(function()
                input_word(current_word, true);
            end);
        end;
    end,
});

-- misc tab
local cfgSec = MiscTab:AddSection("Configs");
local savedAutoload = read_autoload();
local configNameInput = cfgSec:AddInput("ConfigName", {
    Name = "Config Name", Placeholder = "my config…", Default = "",
});

local function current_config_name()
    local fromList = Window.Flags.ConfigList and Window.Flags.ConfigList.Value;
    if type(fromList) == "string" and fromList ~= "" then return fromList end;
    if type(savedAutoload.name) == "string" and savedAutoload.name ~= "" then return savedAutoload.name end;
    local typed = configNameInput and configNameInput:Get();
    if type(typed) == "string" then
        typed = string.gsub(typed, "^%s+", ""):gsub("%s+$", "");
        if typed ~= "" then return typed end;
    end;
    return "";
end;

local function persist_autoload(enabled, name)
    if name == nil or name == "" then name = current_config_name() end;
    if (name == nil or name == "") and type(savedAutoload.name) == "string" then name = savedAutoload.name end;
    enabled = enabled == true;
    name = tostring(name or "");
    write_autoload(enabled, name);
    savedAutoload.enabled = enabled;
    savedAutoload.name = name;
    return enabled, name;
end;

local configDropdown;
local function refresh_config_list(selectName)
    local names = list_configs();
    if configDropdown and configDropdown.Refresh then
        configDropdown:Refresh(names);
        if selectName and selectName ~= "" then configDropdown:Set(selectName, true) end;
    end;
end;

configDropdown = cfgSec:AddDropdown("ConfigList", {
    Name = "Saved Configs",
    Items = list_configs(),
    Default = (savedAutoload.name ~= "" and savedAutoload.name) or nil,
    AllowNone = true,
    Callback = function(value)
        if savedAutoload.enabled and type(value) == "string" and value ~= "" then
            persist_autoload(true, value);
        end;
    end,
});

cfgSec:AddToggle("AutoloadEnabled", {
    Name = "Autoload Config",
    Description = "Load the selected config automatically when the script starts",
    Default = savedAutoload.enabled == true,
    Callback = function(on)
        local _, savedName = persist_autoload(on, current_config_name());
        if on then
            if savedName == "" then
                Window:Notify({ Title = "Configs", Message = "Autoload on, but no config selected — pick one and press Set", Type = "Warning", Duration = 4 });
            else
                Window:Notify({ Title = "Configs", Message = "Will autoload \"" .. savedName .. "\"", Type = "Info", Duration = 2 });
            end;
        end;
    end,
});

cfgSec:AddButton({
    Name = "Set Autoload Config", Description = "Use the currently selected config for autoload",
    ButtonText = "Set",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select or type a config name first", Type = "Warning" });
            return;
        end;
        if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(true, true) end;
        persist_autoload(true, name);
        Window:Notify({ Title = "Configs", Message = "Autoload set to \"" .. name .. "\"", Type = "Success" });
    end,
});

cfgSec:AddButton({
    Name = "Save Config", ButtonText = "Save",
    Callback = function()
        local name = (configNameInput and configNameInput:Get()) or "";
        name = string.gsub(tostring(name), "^%s+", ""):gsub("%s+$", "");
        if name == "" then name = current_config_name() end;
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Enter a config name first", Type = "Warning" });
            return;
        end;
        local ok, err = save_config(name);
        if ok then
            refresh_config_list(name);
            if savedAutoload.enabled then persist_autoload(true, name) end;
            Window:Notify({ Title = "Configs", Message = "Saved \"" .. name .. "\"", Type = "Success" });
        else
            Window:Notify({ Title = "Configs", Message = "Save failed: " .. tostring(err), Type = "Error" });
        end;
    end,
});

cfgSec:AddButton({
    Name = "Load Config", ButtonText = "Load",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" });
            return;
        end;
        local cfg, err = load_config(name);
        if not cfg then
            Window:Notify({ Title = "Configs", Message = "Load failed: " .. tostring(err), Type = "Error" });
            return;
        end;
        apply_config(cfg, Window);
        Window:Notify({ Title = "Configs", Message = "Loaded \"" .. name .. "\"", Type = "Success" });
    end,
});

cfgSec:AddButton({
    Name = "Delete Config", ButtonText = "Delete",
    Callback = function()
        local name = current_config_name();
        if name == "" then
            Window:Notify({ Title = "Configs", Message = "Select a config first", Type = "Warning" });
            return;
        end;
        if delete_config(name) then
            if savedAutoload.name == name then
                persist_autoload(false, "");
                if Window.Flags.AutoloadEnabled then Window.Flags.AutoloadEnabled:Set(false, true) end;
            end;
            refresh_config_list();
            Window:Notify({ Title = "Configs", Message = "Deleted \"" .. name .. "\"", Type = "Success" });
        else
            Window:Notify({ Title = "Configs", Message = "Delete failed", Type = "Error" });
        end;
    end,
});

cfgSec:AddButton({
    Name = "Reset to Defaults", ButtonText = "Reset",
    Callback = function()
        apply_config({
            auto_type = DEFAULTS.auto_type,
            auto_enter = DEFAULTS.auto_enter,
            typo_chance = DEFAULTS.typo_chance,
            smart_delay_enabled = DEFAULTS.smart_delay.enabled,
            smart_delay = { DEFAULTS.smart_delay.delay[1], DEFAULTS.smart_delay.delay[2] },
            type_delay = { DEFAULTS.type_delay[1], DEFAULTS.type_delay[2] },
            enter_delay = DEFAULTS.enter_delay,
            typo_fix_delay = { DEFAULTS.typo_fix_delay[1], DEFAULTS.typo_fix_delay[2] },
        }, Window);
        Window:Notify({ Title = "Configs", Message = "Reset to defaults", Type = "Success" });
    end,
});

local srvSec = MiscTab:AddSection("Server");
srvSec:AddButton({
    Name = "Rejoin Server", ButtonText = "Rejoin",
    Callback = function()
        local queued = queue_script_rerun();
        Window:Notify({ Title = "Server", Message = queued and "Rejoining (script queued)…" or "Rejoining…", Type = "Info", Duration = 2 });
        task.defer(function()
            local ok, err = pcall(function()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, local_player);
            end);
            if not ok then
                Window:Notify({ Title = "Server", Message = "Rejoin failed: " .. tostring(err), Type = "Error" });
            end;
        end);
    end,
});
srvSec:AddButton({
    Name = "Server Hop", ButtonText = "Hop",
    Callback = function()
        Window:Notify({ Title = "Server", Message = "Finding a server (script queued)…", Type = "Info", Duration = 2 });
        task.spawn(function()
            local ok, err = server_hop();
            if not ok then
                Window:Notify({ Title = "Server", Message = tostring(err or "Hop failed"), Type = "Warning" });
            end;
        end);
    end,
});

local scriptSec = MiscTab:AddSection("Script");
scriptSec:AddButton({
    Name = "Unload Script", ButtonText = "Unload",
    Callback = function()
        Window:Destroy();
    end,
});

-- autoload config on start
task.defer(function()
    local al = read_autoload();
    if al.enabled then
        if al.name == "" then
            Window:Notify({ Title = "Configs", Message = "Autoload is on but no config name is set", Type = "Warning", Duration = 4 });
        else
            local cfg, err = load_config(al.name);
            if cfg then
                apply_config(cfg, Window);
                Window:Notify({ Title = "Configs", Message = "Autoloaded \"" .. al.name .. "\"", Type = "Success", Duration = 3 });
            else
                Window:Notify({ Title = "Configs", Message = "Autoload failed for \"" .. al.name .. "\": " .. tostring(err), Type = "Error", Duration = 5 });
            end;
        end;
    end;
end);

-- watch SoundService for WordSound_Normal (new game's word trigger)
local last_triggered_id = nil;
local last_trigger_time = 0;
local sound_state = setmetatable({}, { __mode = "k" });

task.spawn(function()
    while getgenv().execute do
        local now = os.clock();
        for _, obj in ipairs(sound_service:GetDescendants()) do
            if (not getgenv().execute) then break end;
            if (obj:IsA("Sound") and obj.Name == "WordSound_Normal") then
                local word = sound_to_word_map[obj.SoundId];
                if (obj.IsPlaying and word) then
                    local st = sound_state[obj];
                    local restarted = (not st) or st.id ~= obj.SoundId or (obj.TimePosition + 0.05 < st.pos);
                    if (restarted) then
                        st = { id = obj.SoundId, pos = obj.TimePosition };
                        sound_state[obj] = st;
                        if (obj.SoundId ~= last_triggered_id or (now - last_trigger_time > 1.5)) then
                            last_triggered_id = obj.SoundId;
                            last_trigger_time = now;
                            current_word = fix_word(word);
                            word_label:Set("Current word: " .. current_word);
                            task.spawn(input_word, current_word);
                        end;
                    end;
                    st.pos = obj.TimePosition;
                elseif sound_state[obj] then
                    sound_state[obj] = nil;
                end;
            end;
        end;
        task.wait(0.05);
    end;
end);

local destroy_window = Window.Destroy;
function Window:Destroy()
    getgenv().execute = false;
    cancel_typing();
    destroy_window(self);
end;

Window:Notify({
    Title = "Jonas Hub",
    Message = "Loaded · " .. tostring(gamename) .. " · LeftControl to hide",
    Type = "Success",
    Duration = 4,
});
