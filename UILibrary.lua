--[[
    NeoTerminal UI Library
    Style: NeoCyber x TerminalX
    Single-file, executor-ready
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local NeoTerminal = {}
NeoTerminal.__index = NeoTerminal

local function tween(obj, info, props)
    TweenService:Create(obj, info, props):Play()
end

local Theme = {
    Background = Color3.fromRGB(5, 5, 10),
    Panel = Color3.fromRGB(10, 10, 20),
    Accent = Color3.fromRGB(0, 255, 140),
    Accent2 = Color3.fromRGB(0, 200, 255),
    Text = Color3.fromRGB(220, 255, 230),
    SubText = Color3.fromRGB(120, 160, 140),
    Danger = Color3.fromRGB(255, 70, 70)
}

local function createStroke(parent, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function createCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = parent
    return c
end

local function makeDraggable(frame, dragHandle)
    dragHandle = dragHandle or frame
    local dragging, dragStart, startPos

    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- WINDOW
function NeoTerminal:CreateWindow(config)
    config = config or {}
    local self = setmetatable({}, NeoTerminal)

    self.Title = config.Title or "NeoTerminal"
    self.Subtitle = config.Subtitle or "Executor UI"
    self.Tabs = {}
    self.CurrentTab = nil

    local gui = Instance.new("ScreenGui")
    gui.Name = "NeoTerminalUI"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = PlayerGui

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 650, 0, 400)
    main.Position = UDim2.new(0.5, -325, 0.5, -200)
    main.BackgroundColor3 = Theme.Background
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Parent = gui
    createCorner(main, 10)
    createStroke(main, Theme.Accent, 1)

    local glow = Instance.new("ImageLabel")
    glow.BackgroundTransparency = 1
    glow.Image = "rbxassetid://5028857084"
    glow.ImageColor3 = Theme.Accent
    glow.ImageTransparency = 0.7
    glow.Size = UDim2.new(1.5, 0, 1.5, 0)
    glow.Position = UDim2.new(-0.25, 0, -0.25, 0)
    glow.ZIndex = 0
    glow.Parent = main

    local topbar = Instance.new("Frame")
    topbar.Size = UDim2.new(1, 0, 0, 40)
    topbar.BackgroundColor3 = Theme.Panel
    topbar.BorderSizePixel = 0
    topbar.Parent = main
    createCorner(topbar, 10)
    createStroke(topbar, Theme.Accent2, 1)

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Size = UDim2.new(0, 200, 1, 0)
    title.Position = UDim2.new(0, 10, 0, 0)
    title.Font = Enum.Font.Code
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = self.Title
    title.TextColor3 = Theme.Text
    title.TextSize = 18
    title.Parent = topbar

    local subtitle = Instance.new("TextLabel")
    subtitle.BackgroundTransparency = 1
    subtitle.Size = UDim2.new(0, 200, 1, 0)
    subtitle.Position = UDim2.new(0, 12, 0, 18)
    subtitle.Font = Enum.Font.Code
    subtitle.TextXAlignment = Enum.TextXAlignment.Left
    subtitle.Text = self.Subtitle
    subtitle.TextColor3 = Theme.SubText
    subtitle.TextSize = 12
    subtitle.Parent = topbar

    local close = Instance.new("TextButton")
    close.Size = UDim2.new(0, 40, 1, 0)
    close.Position = UDim2.new(1, -45, 0, 0)
    close.BackgroundTransparency = 1
    close.Text = "X"
    close.Font = Enum.Font.Code
    close.TextSize = 18
    close.TextColor3 = Theme.Danger
    close.Parent = topbar

    close.MouseButton1Click:Connect(function()
        tween(main, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Size = UDim2.new(0, 650, 0, 0),
            Position = UDim2.new(0.5, -325, 0.5, 0)
        })
        task.wait(0.25)
        gui:Destroy()
    end)

    makeDraggable(main, topbar)

    local left = Instance.new("Frame")
    left.Size = UDim2.new(0, 150, 1, -40)
    left.Position = UDim2.new(0, 0, 0, 40)
    left.BackgroundColor3 = Theme.Background
    left.BorderSizePixel = 0
    left.Parent = main
    createStroke(left, Theme.Accent, 1)

    local leftList = Instance.new("UIListLayout")
    leftList.SortOrder = Enum.SortOrder.LayoutOrder
    leftList.Padding = UDim.new(0, 4)
    leftList.Parent = left

    local right = Instance.new("Frame")
    right.Size = UDim2.new(1, -150, 1, -40)
    right.Position = UDim2.new(0, 150, 0, 40)
    right.BackgroundColor3 = Theme.Panel
    right.BorderSizePixel = 0
    right.ClipsDescendants = true
    right.Parent = main
    createCorner(right, 8)
    createStroke(right, Theme.Accent2, 1)

    self.Gui = gui
    self.Main = main
    self.Left = left
    self.Right = right

    return self
end

-- TAB
function NeoTerminal:CreateTab(name)
    local tab = {}
    tab.Name = name
    tab.Sections = {}

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = Theme.Background
    btn.BorderSizePixel = 0
    btn.Text = "> " .. name
    btn.Font = Enum.Font.Code
    btn.TextSize = 14
    btn.TextColor3 = Theme.SubText
    btn.Parent = self.Left

    local underline = Instance.new("Frame")
    underline.Size = UDim2.new(0, 0, 0, 2)
    underline.Position = UDim2.new(0, 0, 1, -2)
    underline.BackgroundColor3 = Theme.Accent
    underline.BorderSizePixel = 0
    underline.Parent = btn

    local page = Instance.new("Frame")
    page.Size = UDim2.new(1, -10, 1, -10)
    page.Position = UDim2.new(0, 5, 0, 5)
    page.BackgroundTransparency = 1
    page.Visible = false
    page.Parent = self.Right

    local list = Instance.new("UIListLayout")
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Padding = UDim.new(0, 6)
    list.Parent = page

    tab.Button = btn
    tab.Page = page

    btn.MouseButton1Click:Connect(function()
        if self.CurrentTab == tab then return end

        for _, t in ipairs(self.Tabs) do
            t.Page.Visible = false
            tween(t.Button, TweenInfo.new(0.15), {BackgroundColor3 = Theme.Background})
            tween(t.Button, TweenInfo.new(0.15), {TextColor3 = Theme.SubText})
            tween(t.Button:FindFirstChildOfClass("Frame"), TweenInfo.new(0.15), {Size = UDim2.new(0, 0, 0, 2)})
        end

        tab.Page.Visible = true
        self.CurrentTab = tab

        tween(btn, TweenInfo.new(0.15), {BackgroundColor3 = Theme.Panel})
        tween(btn, TweenInfo.new(0.15), {TextColor3 = Theme.Text})
        tween(underline, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.new(1, 0, 0, 2)
        })
    end)

    table.insert(self.Tabs, tab)

    if not self.CurrentTab then
        btn.MouseButton1Click:Fire()
    end

    function tab:CreateSection(title)
        local section = {}
        section.Elements = {}

        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(1, -10, 0, 40)
        frame.BackgroundColor3 = Theme.Background
        frame.BorderSizePixel = 0
        frame.Parent = page
        createCorner(frame, 6)
        createStroke(frame, Theme.Accent, 1)

        local header = Instance.new("TextLabel")
        header.BackgroundTransparency = 1
        header.Size = UDim2.new(1, -10, 0, 18)
        header.Position = UDim2.new(0, 8, 0, 4)
        header.Font = Enum.Font.Code
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Text = "// " .. (title or "Section")
        header.TextColor3 = Theme.Accent2
        header.TextSize = 14
        header.Parent = frame

        local container = Instance.new("Frame")
        container.Size = UDim2.new(1, -16, 0, 18)
        container.Position = UDim2.new(0, 8, 0, 22)
        container.BackgroundTransparency = 1
        container.Parent = frame

        local list = Instance.new("UIListLayout")
        list.SortOrder = Enum.SortOrder.LayoutOrder
        list.Padding = UDim.new(0, 4)
        list.Parent = container

        section.Frame = frame
        section.Container = container

        table.insert(tab.Sections, section)

        local function updateHeight()
            local total = 26
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Frame") or child:IsA("TextButton") then
                    total = total + child.AbsoluteSize.Y + 4
                end
            end
            frame.Size = UDim2.new(1, -10, 0, total)
        end

        container.ChildAdded:Connect(updateHeight)
        task.defer(updateHeight)

        function section:CreateButton(config)
            config = config or {}
            local text = config.Text or "Button"
            local callback = config.Callback or function() end

            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, 0, 0, 24)
            btn.BackgroundColor3 = Theme.Panel
            btn.BorderSizePixel = 0
            btn.Text = text
            btn.Font = Enum.Font.Code
            btn.TextSize = 14
            btn.TextColor3 = Theme.Text
            btn.Parent = container
            createCorner(btn, 4)
            createStroke(btn, Theme.Accent2, 1)

            btn.MouseButton1Click:Connect(function()
                tween(btn, TweenInfo.new(0.08), {BackgroundColor3 = Theme.Accent})
                task.wait(0.08)
                tween(btn, TweenInfo.new(0.15), {BackgroundColor3 = Theme.Panel})
                callback()
            end)
        end

        function section:CreateToggle(config)
            config = config or {}
            local text = config.Text or "Toggle"
            local default = config.Default or false
            local callback = config.Callback or function() end

            local holder = Instance.new("Frame")
            holder.Size = UDim2.new(1, 0, 0, 24)
            holder.BackgroundTransparency = 1
            holder.Parent = container

            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, -40, 1, 0)
            label.Position = UDim2.new(0, 0, 0, 0)
            label.Font = Enum.Font.Code
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.Text = text
            label.TextColor3 = Theme.Text
            label.TextSize = 14
            label.Parent = holder

            local box = Instance.new("TextButton")
            box.Size = UDim2.new(0, 28, 0, 18)
            box.Position = UDim2.new(1, -30, 0.5, -9)
            box.BackgroundColor3 = Theme.Panel
            box.BorderSizePixel = 0
            box.Text = ""
            box.Parent = holder
            createCorner(box, 4)
            createStroke(box, Theme.Accent2, 1)

            local fill = Instance.new("Frame")
            fill.Size = UDim2.new(0, 0, 1, 0)
            fill.Position = UDim2.new(0, 0, 0, 0)
            fill.BackgroundColor3 = Theme.Accent
            fill.BorderSizePixel = 0
            fill.Parent = box
            createCorner(fill, 4)

            local state = default

            local function setState(v)
                state = v
                tween(fill, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                    Size = v and UDim2.new(1, 0, 1, 0) or UDim2.new(0, 0, 1, 0)
                })
                callback(state)
            end

            box.MouseButton1Click:Connect(function()
                setState(not state)
            end)

            setState(default)
        end

        function section:CreateSlider(config)
            config = config or {}
            local text = config.Text or "Slider"
            local min = config.Min or 0
            local max = config.Max or 100
            local default = config.Default or min
            local callback = config.Callback or function() end

            local holder = Instance.new("Frame")
            holder.Size = UDim2.new(1, 0, 0, 40)
            holder.BackgroundTransparency = 1
            holder.Parent = container

            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, 0, 0, 18)
            label.Position = UDim2.new(0, 0, 0, 0)
            label.Font = Enum.Font.Code
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.Text = text .. " [" .. tostring(default) .. "]"
            label.TextColor3 = Theme.Text
            label.TextSize = 14
            label.Parent = holder

            local bar = Instance.new("Frame")
            bar.Size = UDim2.new(1, -10, 0, 10)
            bar.Position = UDim2.new(0, 0, 0, 24)
            bar.BackgroundColor3 = Theme.Panel
            bar.BorderSizePixel = 0
            bar.Parent = holder
            createCorner(bar, 4)
            createStroke(bar, Theme.Accent2, 1)

            local fill = Instance.new("Frame")
            fill.Size = UDim2.new(0, 0, 1, 0)
            fill.BackgroundColor3 = Theme.Accent
            fill.BorderSizePixel = 0
            fill.Parent = bar
            createCorner(fill, 4)

            local dragging = false
            local value = default

            local function setValueFromX(x)
                local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
                local v = math.floor(min + (max - min) * rel + 0.5)
                value = v
                tween(fill, TweenInfo.new(0.08), {Size = UDim2.new(rel, 0, 1, 0)})
                label.Text = text .. " [" .. tostring(v) .. "]"
                callback(v)
            end

            bar.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = true
                    setValueFromX(input.Position.X)
                end
            end)

            UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = false
                end
            end)

            UserInputService.InputChanged:Connect(function(input)
                if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                    setValueFromX(input.Position.X)
                end
            end)

            local relDefault = (default - min) / (max - min)
            fill.Size = UDim2.new(relDefault, 0, 1, 0)
        end

        function section:CreateKeybind(config)
            config = config or {}
            local text = config.Text or "Keybind"
            local default = config.Default or Enum.KeyCode.RightControl
            local callback = config.Callback or function() end

            local holder = Instance.new("Frame")
            holder.Size = UDim2.new(1, 0, 0, 24)
            holder.BackgroundTransparency = 1
            holder.Parent = container

            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.new(1, -80, 1, 0)
            label.Position = UDim2.new(0, 0, 0, 0)
            label.Font = Enum.Font.Code
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.Text = text
            label.TextColor3 = Theme.Text
            label.TextSize = 14
            label.Parent = holder

            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(0, 70, 1, 0)
            btn.Position = UDim2.new(1, -70, 0, 0)
            btn.BackgroundColor3 = Theme.Panel
            btn.BorderSizePixel = 0
            btn.Font = Enum.Font.Code
            btn.TextSize = 14
            btn.TextColor3 = Theme.Accent2
            btn.Parent = holder
            createCorner(btn, 4)
            createStroke(btn, Theme.Accent2, 1)

            local currentKey = default
            btn.Text = default.Name

            local waiting = false

            btn.MouseButton1Click:Connect(function()
                if waiting then return end
                waiting = true
                btn.Text = "..."
                local conn
                conn = UserInputService.InputBegan:Connect(function(input, gpe)
                    if gpe then return end
                    if input.UserInputType == Enum.UserInputType.Keyboard then
                        currentKey = input.KeyCode
                        btn.Text = currentKey.Name
                        waiting = false
                        conn:Disconnect()
                    end
                end)
            end)

            UserInputService.InputBegan:Connect(function(input, gpe)
                if gpe then return end
                if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == currentKey then
                    callback()
                end
            end)
        end

        return section
    end

    return tab
end

-- NOTIFICATION
function NeoTerminal:Notify(config)
    config = config or {}
    local title = config.Title or "Notification"
    local message = config.Message or ""
    local duration = config.Duration or 3

    local holder = self.Gui:FindFirstChild("NeoTerminal_NotifyHolder")
    if not holder then
        holder = Instance.new("Frame")
        holder.Name = "NeoTerminal_NotifyHolder"
        holder.Size = UDim2.new(0, 260, 1, -60)
        holder.Position = UDim2.new(1, -270, 0, 50)
        holder.BackgroundTransparency = 1
        holder.Parent = self.Gui

        local list = Instance.new("UIListLayout")
        list.SortOrder = Enum.SortOrder.LayoutOrder
        list.Padding = UDim.new(0, 6)
        list.VerticalAlignment = Enum.VerticalAlignment.Top
        list.Parent = holder
    end

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 60)
    frame.BackgroundColor3 = Theme.Panel
    frame.BorderSizePixel = 0
    frame.ClipsDescendants = true
    frame.Parent = holder
    createCorner(frame, 6)
    createStroke(frame, Theme.Accent2, 1)

    local glow = Instance.new("Frame")
    glow.Size = UDim2.new(0, 4, 1, 0)
    glow.BackgroundColor3 = Theme.Accent
    glow.BorderSizePixel = 0
    glow.Parent = frame

    local t = Instance.new("TextLabel")
    t.BackgroundTransparency = 1
    t.Size = UDim2.new(1, -10, 0, 20)
    t.Position = UDim2.new(0, 8, 0, 4)
    t.Font = Enum.Font.Code
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.Text = title
    t.TextColor3 = Theme.Text
    t.TextSize = 16
    t.Parent = frame

    local m = Instance.new("TextLabel")
    m.BackgroundTransparency = 1
    m.Size = UDim2.new(1, -10, 0, 30)
    m.Position = UDim2.new(0, 8, 0, 24)
    m.Font = Enum.Font.Code
    m.TextXAlignment = Enum.TextXAlignment.Left
    m.TextYAlignment = Enum.TextYAlignment.Top
    m.TextWrapped = true
    m.Text = message
    m.TextColor3 = Theme.SubText
    m.TextSize = 13
    m.Parent = frame

    frame.BackgroundTransparency = 1
    glow.Size = UDim2.new(0, 0, 1, 0)
    tween(frame, TweenInfo.new(0.2), {BackgroundTransparency = 0})
    tween(glow, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 4, 1, 0)
    })

    task.spawn(function()
        task.wait(duration)
        tween(frame, TweenInfo.new(0.2), {BackgroundTransparency = 1})
        task.wait(0.2)
        frame:Destroy()
    end)
end

-- RETURN LIBRARY
local Library = NeoTerminal

-- Example usage (you can delete this block if you want)
do
    local Window = Library:CreateWindow({
        Title = "NeoTerminal",
        Subtitle = "NeoCyber x TerminalX"
    })

    local MainTab = Window:CreateTab("Main")
    local Section = MainTab:CreateSection("Core Controls")

    Section:CreateButton({
        Text = "Print Hello",
        Callback = function()
            print("[NeoTerminal] Hello, Silly.")
            Window:Notify({
                Title = "Executed",
                Message = "You clicked the Hello button.",
                Duration = 3
            })
        end
    })

    Section:CreateToggle({
        Text = "God Mode (fake)",
        Default = false,
        Callback = function(state)
            print("God Mode:", state)
        end
    })

    Section:CreateSlider({
        Text = "WalkSpeed",
        Min = 16,
        Max = 200,
        Default = 16,
        Callback = function(value)
            local char = LocalPlayer.Character
            if char and char:FindFirstChildOfClass("Humanoid") then
                char:FindFirstChildOfClass("Humanoid").WalkSpeed = value
            end
        end
    })

    Section:CreateKeybind({
        Text = "Toggle UI",
        Default = Enum.KeyCode.RightControl,
        Callback = function()
            Window.Main.Visible = not Window.Main.Visible
        end
    })

    Window:Notify({
        Title = "NeoTerminal Loaded",
        Message = "Custom NeoCyber x TerminalX UI initialized.",
        Duration = 4
    })
end

return Library
