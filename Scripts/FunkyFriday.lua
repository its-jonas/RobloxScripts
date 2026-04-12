-- Funky Friday
-- Jonas Hub | Fully Rewritten for JonasUI v2.0

local JonasUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/UILibrary.lua"))()

-- Services
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local gamename = MarketplaceService:GetProductInfo(game.PlaceId).Name

-- Globals
_G.auto = false
_G.Delay = 0
_G.Mode = "Static"
local Side = nil

local key1, key2, key3, key4, key5, key6, key7, key8, key9

-- Window
local Window = JonasUI:CreateWindow({
    Title = "Jonas Hub",
    SubTitle = gamename,
    Keybind = Enum.KeyCode.LeftControl,
    TabWidth = 150,
})

-- Tabs
local HomeTab = Window:AddTab("Home")
local MainTab = Window:AddTab("Main")

-- HOME TAB
local HomeSection = HomeTab:AddSection("General")

-- Timer Label
local TimerLabel = HomeSection:AddLabel("Time: 00:00:00")

local startTime = os.time()
task.spawn(function()
    while true do
        local elapsed = os.difftime(os.time(), startTime)
        local h = math.floor(elapsed / 3600)
        local m = math.floor((elapsed % 3600) / 60)
        local s = elapsed % 60
        TimerLabel.Set(string.format("Time: %02d:%02d:%02d", h, m, s))
        task.wait(1)
    end
end)

-- Discord Button
HomeSection:AddButton("Discord Server", function()
    setclipboard("https://discord.gg/44PHnFKxq5")
    JonasUI:Notify({
        Title = "Jonas Hub",
        Message = "Copied Successfully",
        Type = "Success",
        Duration = 3,
    })
end)

-- MAIN TAB
local MainSection = MainTab:AddSection("Main")
local AdjustSection = MainTab:AddSection("Adjustments")

---------------------------------------------------------------------
-- AUTOPLAY LOGIC
---------------------------------------------------------------------

local function setupColumns(side)
    local columns = {}
    pcall(function()
        local ap = player.PlayerGui.Window.Game.Fields[side].Inner
        for i = 1, 9 do
            local lane = ap["Lane" .. i]
            if lane then
                columns[i] = lane.Notes
            end
        end
    end)
    return columns
end

local function autoplay()
    while _G.auto do
        pcall(function()
            local columns = setupColumns(Side)
            local tracked = {}
            local threshold = 0.4 + 1e-9 + _G.Delay

            local keymap = { key1, key2, key3, key4, key5, key6, key7, key8, key9 }

            -- Helper: release a held note
            local function releaseHeld(col, note)
                VirtualInputManager:SendKeyEvent(false, keymap[col], false, game)
                tracked[col][note] = nil
            end

            -- Helper: detect hold notes
            local function isHold(note)
                return #note:GetChildren() == 2
            end

            -- Initialize tracking
            for col, folder in pairs(columns) do
                tracked[col] = {}
                for _, note in ipairs(folder:GetChildren()) do
                    if note:IsA("GuiObject") and note.Position.Y.Scale > threshold then
                        tracked[col][note] = true
                        VirtualInputManager:SendKeyEvent(true, keymap[col], false, game)
                    end
                end
            end

            -- Main loop
            while _G.auto do
                for col, folder in pairs(columns) do
                    for _, note in ipairs(folder:GetChildren()) do
                        if note:IsA("GuiObject")
                            and not tracked[col][note]
                            and note.Position.Y.Scale > threshold
                        then
                            -- NEW FIX:
                            -- If a hold note is currently held, release it BEFORE hitting the new note
                            for heldNote in pairs(tracked[col]) do
                                if isHold(heldNote) then
                                    releaseHeld(col, heldNote)
                                end
                            end

                            -- Hit the new note
                            tracked[col][note] = true
                            VirtualInputManager:SendKeyEvent(true, keymap[col], false, game)

                            -- If it's a hold note, track until release
                            if isHold(note) then
                                coroutine.wrap(function()
                                    while note.Parent
                                        and note.Position.Y.Scale > threshold
                                        and _G.auto
                                    do
                                        RunService.Heartbeat:Wait()
                                    end
                                    releaseHeld(col, note)
                                end)()
                            end
                        end
                    end

                    -- Cleanup released notes
                    for note in pairs(tracked[col]) do
                        if not note:IsDescendantOf(folder)
                            or note.Position.Y.Scale <= threshold
                        then
                            releaseHeld(col, note)
                        end
                    end
                end

                RunService.Heartbeat:Wait()
            end
        end)
    end
end

local function StartAuto()
    if _G.auto then return end
    _G.auto = true
    coroutine.wrap(autoplay)()
end

local function StopAuto()
    _G.auto = false
end

---------------------------------------------------------------------
-- AUTO PLAYER TOGGLE
---------------------------------------------------------------------

local AutoToggle = MainSection:AddToggle("AutoPlayer", {
    Label = "Auto Player",
    Sub = "Automatically Hit Notes (toggle while in song)",
    Default = false,
    Callback = function(state)
        if state then StartAuto() else StopAuto() end
    end,
})

-- MENU OPEN/CLOSE BEHAVIOR
GuiService.MenuOpened:Connect(function()
    if _G.auto then
        _G.Toggled = true
        StopAuto()
        AutoToggle.Set(false)
    end
end)

GuiService.MenuClosed:Connect(function()
    if _G.Toggled then
        _G.Toggled = false
        StartAuto()
        AutoToggle.Set(true)
    end
end)

---------------------------------------------------------------------
-- DOWN SCROLL NOTE
---------------------------------------------------------------------

AdjustSection:AddSeparator()
AdjustSection:AddLabel("Use DownScroll")

---------------------------------------------------------------------
-- DELAY MODE
---------------------------------------------------------------------

AdjustSection:AddDropdown("DelayMode", {
    Label = "Delay Mode",
    Items = { "Static", "Random" },
    Default = "Static",
    Callback = function(v)
        _G.Mode = v
    end,
})

---------------------------------------------------------------------
-- DELAY SLIDER
---------------------------------------------------------------------

AdjustSection:AddSlider("NoteDelay", {
    Label = "Note ms Delay",
    Min = -0.4,
    Max = 0.4,
    Default = 0,
    Suffix = "ms",
    Callback = function(Value)
        if _G.Mode == "Static" then
            _G.Delay = Value
            pcall(function()
                local gui = player.PlayerGui.GameGui.Windows.Configuration.Frame.Body.Content.Settings.Entries.ScrollingFrame.DownScroll.Toggle.Inner
                if gui.BackgroundColor3 == Color3.fromRGB(85, 255, 85) then
                    _G.Delay = -_G.Delay
                else
                    _G.Delay = -_G.Delay
                end
            end)
        else
            task.spawn(function()
                while _G.Mode == "Random" do
                    _G.Delay = math.random() * Value
                    task.wait()
                end
            end)
        end
    end,
})

---------------------------------------------------------------------
-- INSERT KEYBIND (NO UI ELEMENT)
---------------------------------------------------------------------

UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.Insert then
        local new = not _G.auto
        if new then StartAuto() else StopAuto() end
        AutoToggle.Set(new)
    end
end)

---------------------------------------------------------------------
-- UI TOOL
---------------------------------------------------------------------

local backpack = player:WaitForChild("Backpack")
local old = backpack:FindFirstChild("Ui")
if old then old:Destroy() end

local tool = Instance.new("Tool")
tool.Name = "Ui"
tool.RequiresHandle = false
tool.TextureId = "rbxassetid://135519282079256"
tool.Parent = backpack

tool.Activated:Connect(function()
    Window:Toggle()
end)

---------------------------------------------------------------------
-- ANTI AFK
---------------------------------------------------------------------

Players.LocalPlayer.Idled:Connect(function()
    VirtualUser:CaptureController()
    VirtualUser:ClickButton2(Vector2.new())
end)

---------------------------------------------------------------------
-- SIDE DETECTION
---------------------------------------------------------------------

local function CheckSide()
    pcall(function()
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return end

        local leftDist = math.huge
        local rightDist = math.huge

        for _, stage in pairs(workspace.Map.Stages:GetChildren()) do
            if stage:FindFirstChild("Teams") then
                local pads = stage.Teams
                local left = pads:FindFirstChild("Left")
                local right = pads:FindFirstChild("Right")

                if left then
                    local d = (root.Position - left.Position).Magnitude
                    if d <= 5 and d < leftDist then leftDist = d end
                end

                if right then
                    local d = (root.Position - right.Position).Magnitude
                    if d <= 5 and d < rightDist then rightDist = d end
                end
            end
        end

        if leftDist < rightDist then
            Side = "Left"
        elseif rightDist < leftDist then
            Side = "Right"
        end
    end)
end

---------------------------------------------------------------------
-- MAIN LOOP
---------------------------------------------------------------------

task.spawn(function()
    while true do
        pcall(function()
            local gui = player.PlayerGui
            if gui.GameGui.Windows.SongSelector.Visible then
                CheckSide()
            end

            if Side then
                local fields = gui.Window.Game.Fields[Side].Inner
                key1 = Enum.KeyCode[fields["Lane1"].Labels.Label.Text.text]
                key2 = Enum.KeyCode[fields["Lane2"].Labels.Label.Text.text]
                key3 = Enum.KeyCode[fields["Lane3"].Labels.Label.Text.text]
                key4 = Enum.KeyCode[fields["Lane4"].Labels.Label.Text.text]
                key5 = Enum.KeyCode[fields["Lane5"].Labels.Label.Text.text]
                key6 = Enum.KeyCode[fields["Lane6"].Labels.Label.Text.text]
                key7 = Enum.KeyCode[fields["Lane7"].Labels.Label.Text.text]
                key8 = Enum.KeyCode[fields["Lane8"].Labels.Label.Text.text]
                key9 = Enum.KeyCode[fields["Lane9"].Labels.Label.Text.text]
            end
        end)
        task.wait()
    end
end)

---------------------------------------------------------------------
-- FINAL NOTIFY
---------------------------------------------------------------------

JonasUI:Notify({
    Title = "Jonas Hub",
    Message = "Loaded! Press LCtrl to toggle UI, Insert to toggle Auto Player.",
    Type = "Success",
    Duration = 5,
})
