--[[
    ╔══════════════════════════════════════════╗
    ║           JonasUI  v2.0                  ║
    ║   Dark & Sleek Roblox UI Library         ║
    ║   Inspired by Rayfield — Built for you   ║
    ╚══════════════════════════════════════════╝

    USAGE EXAMPLE:
    ──────────────
    local JonasUI = loadstring(game:HttpGet("YOUR_RAW_URL_HERE"))()

    local Window = JonasUI:CreateWindow({
        Title       = "My Script",
        SubTitle    = "by Jonas",
        TabWidth    = 150,
        Keybind     = Enum.KeyCode.LeftControl,
    })

    local Tab = Window:AddTab("Main", "rbxassetid://7733960981")

    local Section = Tab:AddSection("Movement")

    Section:AddSlider("WalkSpeed", {
        Min     = 0,
        Max     = 100,
        Default = 16,
        Label   = "Walk Speed",
        Callback = function(val)
            game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = val
        end,
    })

    Section:AddToggle("GodMode", {
        Label   = "God Mode",
        Sub     = "Infinite health",
        Default = false,
        Callback = function(state)
            print("God Mode:", state)
        end,
    })

    Section:AddButton("Teleport to Spawn", function()
        game.Players.LocalPlayer.Character:MoveTo(Vector3.new(0,5,0))
    end)

    JonasUI:Notify({
        Title   = "JonasUI Loaded",
        Message = "Press LCtrl to toggle the menu.",
        Type    = "Success",
        Duration = 5,
    })
]]

-- ============================================================
--  Services
-- ============================================================
local Players        = game:GetService("Players")
local TweenService   = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService     = game:GetService("RunService")
local CoreGui        = game:GetService("CoreGui")

local LocalPlayer    = Players.LocalPlayer
local Mouse          = LocalPlayer:GetMouse()

-- ============================================================
--  Theme
-- ============================================================
local Theme = {
    Background    = Color3.fromRGB(15,  15,  17),
    Surface       = Color3.fromRGB(23,  23,  26),
    Surface2      = Color3.fromRGB(30,  30,  35),
    Surface3      = Color3.fromRGB(38,  38,  45),
    Border        = Color3.fromRGB(46,  46,  56),
    Accent        = Color3.fromRGB(232, 69,  10),
    AccentLight   = Color3.fromRGB(255, 107, 53),
    Text          = Color3.fromRGB(240, 240, 240),
    TextMuted     = Color3.fromRGB(122, 122, 142),
    TextDim       = Color3.fromRGB(80,  80,  95),
    White         = Color3.fromRGB(255, 255, 255),
    Success       = Color3.fromRGB(34,  197, 94),
    Warning       = Color3.fromRGB(245, 158, 11),
    Error         = Color3.fromRGB(239, 68,  68),
    Info          = Color3.fromRGB(232, 69,  10),
}

-- ============================================================
--  Utility helpers
-- ============================================================
local function tween(obj, props, duration, style, direction)
    duration  = duration  or 0.2
    style     = style     or Enum.EasingStyle.Quart
    direction = direction or Enum.EasingDirection.Out
    TweenService:Create(obj, TweenInfo.new(duration, style, direction), props):Play()
end

local function create(class, props, children)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do
        obj[k] = v
    end
    for _, child in ipairs(children or {}) do
        child.Parent = obj
    end
    return obj
end

local function makeCorner(radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius or 8) })
end

local function makeStroke(color, thickness, transparency)
    return create("UIStroke", {
        Color        = color or Theme.Border,
        Thickness    = thickness or 1,
        Transparency = transparency or 0,
    })
end

local function makePadding(t, b, l, r)
    return create("UIPadding", {
        PaddingTop    = UDim.new(0, t or 8),
        PaddingBottom = UDim.new(0, b or 8),
        PaddingLeft   = UDim.new(0, l or 10),
        PaddingRight  = UDim.new(0, r or 10),
    })
end

local function makeGradient(c0, c1, rotation)
    return create("UIGradient", {
        Color    = ColorSequence.new(c0 or Theme.Accent, c1 or Theme.AccentLight),
        Rotation = rotation or 90,
    })
end

-- ============================================================
--  Library
-- ============================================================
local JonasUI = {}
JonasUI.__index = JonasUI

local Library = setmetatable({}, JonasUI)
Library._windows     = {}
Library._notifHolder = nil
Library._open        = true

-- ============================================================
--  Notification System
-- ============================================================

-- Creates a standalone ScreenGui just for notifications.
-- Called automatically the first time Notify() is used,
-- so you never need to call CreateWindow() first.
function Library:_ensureNotifGui()
    if self._notifHolder then return end

    local gui = create("ScreenGui", {
        Name           = "JonasUI_Notifs",
        ResetOnSpawn   = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        Parent         = (RunService:IsStudio() and LocalPlayer:WaitForChild("PlayerGui")) or CoreGui,
    })
    self._notifGui = gui
    self:_setupNotifications(gui)
end

function Library:_setupNotifications(screenGui)
    local holder = create("Frame", {
        Name             = "NotificationHolder",
        Size             = UDim2.new(0, 300, 1, 0),
        Position         = UDim2.new(1, -316, 0, 0),
        BackgroundTransparency = 1,
        AnchorPoint      = Vector2.new(0, 0),
        Parent           = screenGui,
    })
    create("UIListLayout", {
        SortOrder        = Enum.SortOrder.LayoutOrder,
        VerticalAlignment= Enum.VerticalAlignment.Bottom,
        Padding          = UDim.new(0, 8),
        Parent           = holder,
    })
    create("UIPadding", {
        PaddingBottom = UDim.new(0, 16),
        PaddingRight  = UDim.new(0, 0),
        Parent        = holder,
    })
    self._notifHolder = holder
end

function Library:Notify(options)
    options = options or {}
    local title    = options.Title    or "Notification"
    local message  = options.Message  or ""
    local ntype    = options.Type     or "Info"
    local duration = options.Duration or 4

    local typeColors = {
        Success = Theme.Success,
        Warning = Theme.Warning,
        Error   = Theme.Error,
        Info    = Theme.Accent,
    }
    local barColor = typeColors[ntype] or Theme.Accent

    -- Auto-create the notif GUI if it doesn't exist yet
    self:_ensureNotifGui()

    local card = create("Frame", {
        Name             = "Notif",
        Size             = UDim2.new(1, 0, 0, 64),
        BackgroundColor3 = Theme.Surface,
        ClipsDescendants = true,
        LayoutOrder      = tick(),
        Parent           = self._notifHolder,
    }, { makeCorner(10), makeStroke(Theme.Border, 1) })

    -- left accent bar
    create("Frame", {
        Size             = UDim2.new(0, 3, 1, 0),
        BackgroundColor3 = barColor,
        BorderSizePixel  = 0,
        Parent           = card,
    }, { makeCorner(2) })

    -- content
    local content = create("Frame", {
        Size             = UDim2.new(1, -16, 1, 0),
        Position         = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1,
        Parent           = card,
    })
    create("TextLabel", {
        Size             = UDim2.new(1, -8, 0, 18),
        Position         = UDim2.new(0, 0, 0, 10),
        BackgroundTransparency = 1,
        Text             = title,
        TextColor3       = Theme.Text,
        TextSize         = 13,
        Font             = Enum.Font.GothamBold,
        TextXAlignment   = Enum.TextXAlignment.Left,
        Parent           = content,
    })
    create("TextLabel", {
        Size             = UDim2.new(1, -8, 0, 28),
        Position         = UDim2.new(0, 0, 0, 30),
        BackgroundTransparency = 1,
        Text             = message,
        TextColor3       = Theme.TextMuted,
        TextSize         = 11,
        Font             = Enum.Font.Gotham,
        TextXAlignment   = Enum.TextXAlignment.Left,
        TextWrapped      = true,
        Parent           = content,
    })

    -- timer bar
    local timerBar = create("Frame", {
        Size             = UDim2.new(1, 0, 0, 2),
        Position         = UDim2.new(0, 0, 1, -2),
        BackgroundColor3 = barColor,
        BackgroundTransparency = 0.5,
        BorderSizePixel  = 0,
        Parent           = card,
    })

    -- slide in
    card.Position = UDim2.new(1, 20, 0, 0)
    tween(card, { Position = UDim2.new(0, 0, 0, 0) }, 0.35, Enum.EasingStyle.Back)

    -- timer bar shrink
    tween(timerBar, { Size = UDim2.new(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)

    -- dismiss
    task.delay(duration, function()
        tween(card, { Position = UDim2.new(1, 20, 0, 0) }, 0.25)
        task.wait(0.3)
        card:Destroy()
    end)
end

-- ============================================================
--  Window
-- ============================================================
function Library:CreateWindow(options)
    options = options or {}
    local title    = options.Title    or "JonasUI"
    local subtitle = options.SubTitle or "v2.0"
    local keybind  = options.Keybind  or Enum.KeyCode.LeftControl
    local tabWidth = options.TabWidth or 150

    -- Screen GUI
    local screenGui = create("ScreenGui", {
        Name             = "JonasUI",
        ResetOnSpawn     = false,
        ZIndexBehavior   = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset   = true,
        Parent           = (RunService:IsStudio() and LocalPlayer:WaitForChild("PlayerGui")) or CoreGui,
    })

    -- If Notify() was already called standalone, move the notif holder
    -- into this ScreenGui so everything lives in one place.
    -- Otherwise set it up fresh.
    if self._notifHolder and self._notifGui then
        self._notifHolder.Parent = screenGui
        self._notifGui:Destroy()
        self._notifGui = nil
    else
        self:_setupNotifications(screenGui)
    end

    -- Root window frame
    local root = create("Frame", {
        Name             = "Window",
        Size             = UDim2.new(0, 580, 0, 440),
        Position         = UDim2.new(0.5, -290, 0.5, -220),
        BackgroundColor3 = Theme.Surface,
        ClipsDescendants = false,
        Parent           = screenGui,
    }, { makeCorner(14), makeStroke(Theme.Border, 1) })

    -- Drop shadow
    create("ImageLabel", {
        Name             = "Shadow",
        Size             = UDim2.new(1, 40, 1, 40),
        Position         = UDim2.new(0, -20, 0, -10),
        BackgroundTransparency = 1,
        Image            = "rbxassetid://6014261993",
        ImageColor3      = Color3.fromRGB(0, 0, 0),
        ImageTransparency = 0.5,
        ScaleType        = Enum.ScaleType.Slice,
        SliceCenter      = Rect.new(49, 49, 450, 450),
        ZIndex           = 0,
        Parent           = root,
    })

    -- ── Title bar ──────────────────────────────────────────
    local titleBar = create("Frame", {
        Name             = "TitleBar",
        Size             = UDim2.new(1, 0, 0, 48),
        BackgroundColor3 = Theme.Background,
        Parent           = root,
    }, { makeCorner(14) })

    -- fix bottom corners of title bar
    create("Frame", {
        Size             = UDim2.new(1, 0, 0, 14),
        Position         = UDim2.new(0, 0, 1, -14),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel  = 0,
        Parent           = titleBar,
    })

    -- Logo area
    local logoFrame = create("Frame", {
        Size             = UDim2.new(0, tabWidth, 1, 0),
        BackgroundTransparency = 1,
        Parent           = titleBar,
    })

    local logoIcon = create("Frame", {
        Size             = UDim2.new(0, 30, 0, 30),
        Position         = UDim2.new(0, 12, 0.5, -15),
        BackgroundColor3 = Theme.Accent,
        Parent           = logoFrame,
    }, { makeCorner(8) })
    makeGradient(Theme.Accent, Theme.AccentLight, 135).Parent = logoIcon

    create("TextLabel", {
        Size             = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text             = "J",
        TextColor3       = Theme.White,
        TextSize         = 15,
        Font             = Enum.Font.GothamBold,
        Parent           = logoIcon,
    })

    create("TextLabel", {
        Size             = UDim2.new(0, tabWidth - 60, 0, 18),
        Position         = UDim2.new(0, 50, 0.5, -18),
        BackgroundTransparency = 1,
        Text             = title,
        TextColor3       = Theme.Text,
        TextSize         = 14,
        Font             = Enum.Font.GothamBold,
        TextXAlignment   = Enum.TextXAlignment.Left,
        Parent           = logoFrame,
    })
    create("TextLabel", {
        Size             = UDim2.new(0, tabWidth - 60, 0, 14),
        Position         = UDim2.new(0, 50, 0.5, 2),
        BackgroundTransparency = 1,
        Text             = subtitle,
        TextColor3       = Theme.TextMuted,
        TextSize         = 10,
        Font             = Enum.Font.Gotham,
        TextXAlignment   = Enum.TextXAlignment.Left,
        Parent           = logoFrame,
    })

    -- Separator
    create("Frame", {
        Size             = UDim2.new(0, 1, 0.6, 0),
        Position         = UDim2.new(0, tabWidth, 0.2, 0),
        BackgroundColor3 = Theme.Border,
        BorderSizePixel  = 0,
        Parent           = titleBar,
    })

    -- Tab buttons row in title bar
    local tabButtonHolder = create("Frame", {
        Name             = "TabButtons",
        Size             = UDim2.new(1, -(tabWidth + 80), 1, 0),
        Position         = UDim2.new(0, tabWidth + 8, 0, 0),
        BackgroundTransparency = 1,
        Parent           = titleBar,
    })
    create("UIListLayout", {
        FillDirection    = Enum.FillDirection.Horizontal,
        SortOrder        = Enum.SortOrder.LayoutOrder,
        Padding          = UDim.new(0, 4),
        VerticalAlignment= Enum.VerticalAlignment.Center,
        Parent           = tabButtonHolder,
    })
    create("UIPadding", { PaddingLeft = UDim.new(0, 4), Parent = tabButtonHolder })

    -- Window controls
    local controls = create("Frame", {
        Size             = UDim2.new(0, 72, 1, 0),
        Position         = UDim2.new(1, -72, 0, 0),
        BackgroundTransparency = 1,
        Parent           = titleBar,
    })
    create("UIListLayout", {
        FillDirection    = Enum.FillDirection.Horizontal,
        SortOrder        = Enum.SortOrder.LayoutOrder,
        Padding          = UDim.new(0, 6),
        VerticalAlignment= Enum.VerticalAlignment.Center,
        HorizontalAlignment = Enum.HorizontalAlignment.Center,
        Parent           = controls,
    })

    local function makeCtrlBtn(color, callback)
        local btn = create("TextButton", {
            Size             = UDim2.new(0, 12, 0, 12),
            BackgroundColor3 = color,
            Text             = "",
            AutoButtonColor  = false,
            Parent           = controls,
        }, { makeCorner(6) })
        btn.MouseButton1Click:Connect(callback)
        return btn
    end

    -- Minimize
    makeCtrlBtn(Color3.fromRGB(245, 166, 35), function()
        local body = root:FindFirstChild("Body")
        if body then
            body.Visible = not body.Visible
        end
    end)
    -- Maximize (placeholder)
    makeCtrlBtn(Color3.fromRGB(39, 201, 63), function() end)
    -- Close
    makeCtrlBtn(Color3.fromRGB(255, 95, 87), function()
        tween(root, { Size = UDim2.new(0, 580, 0, 0) }, 0.2)
        task.wait(0.22)
        root.Visible = false
        Library._open = false
        Library:Notify({ Title = title .. " Closed", Message = "Press " .. tostring(keybind.Name) .. " to reopen.", Type = "Warning", Duration = 4 })
    end)

    -- ── Body (sidebar + content) ───────────────────────────
    local body = create("Frame", {
        Name             = "Body",
        Size             = UDim2.new(1, 0, 1, -82),
        Position         = UDim2.new(0, 0, 0, 48),
        BackgroundTransparency = 1,
        Parent           = root,
    })

    -- Sidebar
    local sidebar = create("ScrollingFrame", {
        Name             = "Sidebar",
        Size             = UDim2.new(0, tabWidth, 1, 0),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel  = 0,
        ScrollBarThickness = 0,
        CanvasSize       = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent           = body,
    })
    create("UIListLayout", {
        SortOrder        = Enum.SortOrder.LayoutOrder,
        Padding          = UDim.new(0, 2),
        Parent           = sidebar,
    })
    create("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = sidebar })

    -- Content area
    local contentHolder = create("Frame", {
        Name             = "ContentHolder",
        Size             = UDim2.new(1, -tabWidth, 1, 0),
        Position         = UDim2.new(0, tabWidth, 0, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent           = body,
    })

    -- Separator between sidebar and content
    create("Frame", {
        Size             = UDim2.new(0, 1, 1, 0),
        Position         = UDim2.new(0, tabWidth, 0, 0),
        BackgroundColor3 = Theme.Border,
        BorderSizePixel  = 0,
        Parent           = body,
    })

    -- ── Footer ─────────────────────────────────────────────
    local footer = create("Frame", {
        Name             = "Footer",
        Size             = UDim2.new(1, 0, 0, 34),
        Position         = UDim2.new(0, 0, 1, -34),
        BackgroundColor3 = Theme.Background,
        Parent           = root,
    }, { makeCorner(14) })

    create("Frame", {
        Size             = UDim2.new(1, 0, 0, 14),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel  = 0,
        Parent           = footer,
    })

    create("TextLabel", {
        Size             = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text             = "Press  " .. tostring(keybind.Name) .. "  to toggle  •  " .. title .. " by Jonas",
        TextColor3       = Theme.TextMuted,
        TextSize         = 11,
        Font             = Enum.Font.Gotham,
        Parent           = footer,
    })

    -- top accent line on root
    local accentLine = create("Frame", {
        Size             = UDim2.new(1, -80, 0, 2),
        Position         = UDim2.new(0, 40, 0, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel  = 0,
        ZIndex           = 10,
        Parent           = root,
    }, { makeCorner(2) })
    makeGradient(Theme.Accent, Theme.AccentLight, 0).Parent = accentLine

    -- ── Drag logic ─────────────────────────────────────────
    local dragging, dragStart, startPos
    titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging  = true
            dragStart = input.Position
            startPos  = root.Position
        end
    end)
    titleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            root.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)

    -- ── Keybind toggle ─────────────────────────────────────
    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        if input.KeyCode == keybind then
            Library._open = not Library._open
            root.Visible  = Library._open
            if Library._open then
                tween(root, { Size = UDim2.new(0, 580, 0, 440) }, 0.25, Enum.EasingStyle.Back)
            end
        end
    end)

    -- ── Window object ──────────────────────────────────────
    local Window = {
        _root            = root,
        _tabButtonHolder = tabButtonHolder,
        _contentHolder   = contentHolder,
        _sidebar         = sidebar,
        _activeTab       = nil,
        _tabs            = {},
    }

    function Window:AddTab(name)
        local tab = {
            _sections = {},
            _name     = name,
            _window   = self,
        }

        -- Tab button in top bar
        local btn = create("TextButton", {
            Size             = UDim2.new(0, 0, 0, 28),
            AutomaticSize    = Enum.AutomaticSize.X,
            BackgroundColor3 = Theme.Surface2,
            BackgroundTransparency = 1,
            Text             = name,
            TextColor3       = Theme.TextMuted,
            TextSize         = 12,
            Font             = Enum.Font.GothamSemibold,
            AutoButtonColor  = false,
            LayoutOrder      = #self._tabs + 1,
            Parent           = self._tabButtonHolder,
        }, { makeCorner(6) })
        makePadding(0, 0, 10, 10).Parent = btn

        -- Sidebar section label for this tab
        local sideLabel = create("TextLabel", {
            Size             = UDim2.new(1, 0, 0, 24),
            BackgroundTransparency = 1,
            Text             = string.upper(name),
            TextColor3       = Theme.TextDim,
            TextSize         = 9,
            Font             = Enum.Font.GothamBold,
            TextXAlignment   = Enum.TextXAlignment.Left,
            LayoutOrder      = (#self._tabs) * 100,
            Parent           = sidebar,
        }, { makePadding(6, 2, 16, 8) })

        -- Content scroll frame for this tab
        local contentScroll = create("ScrollingFrame", {
            Size             = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Border,
            CanvasSize       = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible          = false,
            Parent           = contentHolder,
        })
        create("UIListLayout", {
            SortOrder  = Enum.SortOrder.LayoutOrder,
            Padding    = UDim.new(0, 6),
            Parent     = contentScroll,
        })
        create("UIPadding", {
            PaddingTop    = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 10),
            PaddingLeft   = UDim.new(0, 10),
            PaddingRight  = UDim.new(0, 10),
            Parent        = contentScroll,
        })

        tab._btn     = btn
        tab._content = contentScroll
        tab._label   = sideLabel

        local function activate()
            -- deactivate others
            for _, t in ipairs(self._tabs) do
                t._content.Visible        = false
                t._btn.BackgroundTransparency = 1
                t._btn.TextColor3         = Theme.TextMuted
            end
            -- activate this
            contentScroll.Visible        = true
            btn.BackgroundTransparency   = 0
            btn.TextColor3               = Theme.Text
            self._activeTab              = tab
        end

        btn.MouseButton1Click:Connect(activate)

        table.insert(self._tabs, tab)

        -- auto-activate first tab
        if #self._tabs == 1 then activate() end

        -- ── Section ───────────────────────────────────────────
        function tab:AddSection(sectionName)
            local section = { _items = {} }

            local order = (#self._sections + 1) * 10

            -- Sidebar item
            local sideItem = create("TextButton", {
                Size             = UDim2.new(1, 0, 0, 32),
                BackgroundColor3 = Theme.Accent,
                BackgroundTransparency = 1,
                Text             = sectionName,
                TextColor3       = Theme.TextMuted,
                TextSize         = 12,
                Font             = Enum.Font.Gotham,
                TextXAlignment   = Enum.TextXAlignment.Left,
                AutoButtonColor  = false,
                LayoutOrder      = order,
                Parent           = sidebar,
            }, { makePadding(0, 0, 16, 8) })

            -- left accent bar (hidden by default)
            local sideAccent = create("Frame", {
                Size             = UDim2.new(0, 2, 0.6, 0),
                Position         = UDim2.new(0, 0, 0.2, 0),
                BackgroundColor3 = Theme.Accent,
                BorderSizePixel  = 0,
                Visible          = false,
                Parent           = sideItem,
            }, { makeCorner(2) })

            -- Section card in content
            local card = create("Frame", {
                Size             = UDim2.new(1, 0, 0, 0),
                AutomaticSize    = Enum.AutomaticSize.Y,
                BackgroundColor3 = Theme.Surface2,
                LayoutOrder      = order,
                Parent           = contentScroll,
            }, { makeCorner(10), makeStroke(Theme.Border) })

            -- Top accent line on card
            local cardAccent = create("Frame", {
                Size             = UDim2.new(1, -20, 0, 2),
                Position         = UDim2.new(0, 10, 0, 0),
                BackgroundColor3 = Theme.Accent,
                BorderSizePixel  = 0,
                Parent           = card,
            }, { makeCorner(2) })
            makeGradient(Theme.Accent, Theme.AccentLight, 0).Parent = cardAccent

            -- Section title
            create("TextLabel", {
                Size             = UDim2.new(1, -20, 0, 28),
                Position         = UDim2.new(0, 10, 0, 4),
                BackgroundTransparency = 1,
                Text             = string.upper(sectionName),
                TextColor3       = Theme.TextMuted,
                TextSize         = 9,
                Font             = Enum.Font.GothamBold,
                TextXAlignment   = Enum.TextXAlignment.Left,
                Parent           = card,
            })

            local itemHolder = create("Frame", {
                Size             = UDim2.new(1, -16, 0, 0),
                AutomaticSize    = Enum.AutomaticSize.Y,
                Position         = UDim2.new(0, 8, 0, 30),
                BackgroundTransparency = 1,
                Parent           = card,
            })
            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding   = UDim.new(0, 4),
                Parent    = itemHolder,
            })
            create("UIPadding", { PaddingBottom = UDim.new(0, 8), Parent = itemHolder })

            -- sidebar navigation to this section
            sideItem.MouseButton1Click:Connect(function()
                -- deselect all sidebar items
                for _, ch in ipairs(sidebar:GetChildren()) do
                    if ch:IsA("TextButton") then
                        ch.TextColor3 = Theme.TextMuted
                        local acc = ch:FindFirstChild("Frame")
                        if acc then acc.Visible = false end
                    end
                end
                sideItem.TextColor3 = Theme.AccentLight
                sideAccent.Visible  = true
                -- scroll to card
                local yPos = card.AbsolutePosition.Y - contentScroll.AbsolutePosition.Y + contentScroll.CanvasPosition.Y
                tween(contentScroll, { CanvasPosition = Vector2.new(0, math.max(0, yPos - 10)) }, 0.25)
                -- switch to correct tab
                activate()
            end)

            table.insert(self._sections, section)

            -- ──────────────────────────────────────────────────
            --  Component builders
            -- ──────────────────────────────────────────────────

            local function rowFrame(order2)
                return create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 0),
                    AutomaticSize    = Enum.AutomaticSize.Y,
                    BackgroundColor3 = Theme.Surface3,
                    LayoutOrder      = order2 or #section._items,
                    Parent           = itemHolder,
                }, { makeCorner(7), makeStroke(Theme.Border, 1) })
            end

            -- ── Toggle ────────────────────────────────────────
            function section:AddToggle(id, opts)
                opts = opts or {}
                local label    = opts.Label    or id
                local sublabel = opts.Sub      or ""
                local default  = opts.Default  or false
                local callback = opts.Callback or function() end
                local value    = default

                local row = rowFrame()
                row.Size  = UDim2.new(1, 0, 0, 46)

                create("TextLabel", {
                    Size             = UDim2.new(1, -60, 0, 18),
                    Position         = UDim2.new(0, 10, 0, 8),
                    BackgroundTransparency = 1,
                    Text             = label,
                    TextColor3       = Theme.Text,
                    TextSize         = 13,
                    Font             = Enum.Font.GothamSemibold,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    Parent           = row,
                })
                if sublabel ~= "" then
                    create("TextLabel", {
                        Size             = UDim2.new(1, -60, 0, 14),
                        Position         = UDim2.new(0, 10, 0, 26),
                        BackgroundTransparency = 1,
                        Text             = sublabel,
                        TextColor3       = Theme.TextMuted,
                        TextSize         = 10,
                        Font             = Enum.Font.Gotham,
                        TextXAlignment   = Enum.TextXAlignment.Left,
                        Parent           = row,
                    })
                end

                local track = create("Frame", {
                    Size             = UDim2.new(0, 40, 0, 22),
                    Position         = UDim2.new(1, -50, 0.5, -11),
                    BackgroundColor3 = value and Theme.Accent or Theme.Surface,
                    Parent           = row,
                }, { makeCorner(11), makeStroke(Theme.Border) })

                local thumb = create("Frame", {
                    Size             = UDim2.new(0, 16, 0, 16),
                    Position         = value and UDim2.new(0, 20, 0.5, -8) or UDim2.new(0, 2, 0.5, -8),
                    BackgroundColor3 = Theme.White,
                    Parent           = track,
                }, { makeCorner(8) })

                local function setToggle(state, silent)
                    value = state
                    tween(track, { BackgroundColor3 = state and Theme.Accent or Theme.Surface3 }, 0.18)
                    tween(thumb, { Position = state and UDim2.new(0, 20, 0.5, -8) or UDim2.new(0, 2, 0.5, -8) }, 0.18)
                    if not silent then callback(state) end
                end

                local btn = create("TextButton", {
                    Size             = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 1,
                    Text             = "",
                    Parent           = row,
                })
                btn.MouseButton1Click:Connect(function() setToggle(not value) end)
                setToggle(default, true)

                table.insert(section._items, { id = id, type = "Toggle", get = function() return value end, set = setToggle })
                return { Set = setToggle, Get = function() return value end }
            end

            -- ── Slider ────────────────────────────────────────
            function section:AddSlider(id, opts)
                opts = opts or {}
                local label    = opts.Label    or id
                local min      = opts.Min      or 0
                local max      = opts.Max      or 100
                local default  = opts.Default  or min
                local suffix   = opts.Suffix   or ""
                local callback = opts.Callback or function() end
                local value    = default

                local row = rowFrame()
                row.Size  = UDim2.new(1, 0, 0, 52)

                local header = create("Frame", {
                    Size             = UDim2.new(1, -16, 0, 20),
                    Position         = UDim2.new(0, 8, 0, 8),
                    BackgroundTransparency = 1,
                    Parent           = row,
                })
                create("TextLabel", {
                    Size             = UDim2.new(0.7, 0, 1, 0),
                    BackgroundTransparency = 1,
                    Text             = label,
                    TextColor3       = Theme.Text,
                    TextSize         = 12,
                    Font             = Enum.Font.GothamSemibold,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    Parent           = header,
                })
                local valLabel = create("TextLabel", {
                    Size             = UDim2.new(0.3, 0, 1, 0),
                    Position         = UDim2.new(0.7, 0, 0, 0),
                    BackgroundTransparency = 1,
                    Text             = tostring(default) .. suffix,
                    TextColor3       = Theme.AccentLight,
                    TextSize         = 12,
                    Font             = Enum.Font.GothamBold,
                    TextXAlignment   = Enum.TextXAlignment.Right,
                    Parent           = header,
                })

                local track = create("Frame", {
                    Size             = UDim2.new(1, -16, 0, 4),
                    Position         = UDim2.new(0, 8, 0, 34),
                    BackgroundColor3 = Theme.Surface,
                    Parent           = row,
                }, { makeCorner(2) })

                local fill = create("Frame", {
                    Size             = UDim2.new((default - min) / (max - min), 0, 1, 0),
                    BackgroundColor3 = Theme.Accent,
                    Parent           = track,
                }, { makeCorner(2) })
                makeGradient(Theme.Accent, Theme.AccentLight, 0).Parent = fill

                local thumb2 = create("Frame", {
                    Size             = UDim2.new(0, 14, 0, 14),
                    AnchorPoint      = Vector2.new(0.5, 0.5),
                    Position         = UDim2.new((default - min) / (max - min), 0, 0.5, 0),
                    BackgroundColor3 = Theme.White,
                    Parent           = track,
                }, { makeCorner(7) })

                local sliding = false
                local function updateSlider(x)
                    local trackX    = track.AbsolutePosition.X
                    local trackW    = track.AbsoluteSize.X
                    local pct       = math.clamp((x - trackX) / trackW, 0, 1)
                    value           = math.round(min + pct * (max - min))
                    valLabel.Text   = tostring(value) .. suffix
                    tween(fill,   { Size = UDim2.new(pct, 0, 1, 0) }, 0.05)
                    tween(thumb2, { Position = UDim2.new(pct, 0, 0.5, 0) }, 0.05)
                    callback(value)
                end

                track.InputBegan:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                        sliding = true
                        updateSlider(inp.Position.X)
                    end
                end)
                UserInputService.InputChanged:Connect(function(inp)
                    if sliding and inp.UserInputType == Enum.UserInputType.MouseMovement then
                        updateSlider(inp.Position.X)
                    end
                end)
                UserInputService.InputEnded:Connect(function(inp)
                    if inp.UserInputType == Enum.UserInputType.MouseButton1 then
                        sliding = false
                    end
                end)

                table.insert(section._items, { id = id, type = "Slider" })
                return { Get = function() return value end }
            end

            -- ── Button ────────────────────────────────────────
            function section:AddButton(label, callback, style)
                callback = callback or function() end
                style    = style    or "Primary"

                local row = rowFrame()
                row.Size  = UDim2.new(1, 0, 0, 38)
                row.BackgroundTransparency = 1
                row:ClearAllChildren()

                local bgColor = (style == "Primary") and Theme.Accent or Theme.Surface3
                local btn = create("TextButton", {
                    Size             = UDim2.new(1, 0, 1, 0),
                    BackgroundColor3 = bgColor,
                    Text             = label,
                    TextColor3       = (style == "Primary") and Theme.White or Theme.Text,
                    TextSize         = 13,
                    Font             = Enum.Font.GothamSemibold,
                    AutoButtonColor  = false,
                    Parent           = row,
                }, { makeCorner(7), makeStroke(Theme.Border) })

                if style == "Primary" then
                    makeGradient(Theme.Accent, Theme.AccentLight, 135).Parent = btn
                end

                btn.MouseEnter:Connect(function()
                    tween(btn, { BackgroundColor3 = (style == "Primary") and Theme.AccentLight or Theme.Surface }, 0.12)
                end)
                btn.MouseLeave:Connect(function()
                    tween(btn, { BackgroundColor3 = bgColor }, 0.12)
                end)
                btn.MouseButton1Down:Connect(function()
                    tween(btn, { Size = UDim2.new(0.97, 0, 0.9, 0), Position = UDim2.new(0.015, 0, 0.05, 0) }, 0.08)
                end)
                btn.MouseButton1Up:Connect(function()
                    tween(btn, { Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0) }, 0.1)
                    callback()
                end)

                table.insert(section._items, { type = "Button" })
                return btn
            end

            -- ── TextInput ─────────────────────────────────────
            function section:AddInput(id, opts)
                opts = opts or {}
                local label      = opts.Label       or id
                local placeholder= opts.Placeholder or "Type here..."
                local callback   = opts.Callback    or function() end

                local row = rowFrame()
                row.Size  = UDim2.new(1, 0, 0, 58)

                create("TextLabel", {
                    Size             = UDim2.new(1, -16, 0, 16),
                    Position         = UDim2.new(0, 8, 0, 6),
                    BackgroundTransparency = 1,
                    Text             = label,
                    TextColor3       = Theme.TextMuted,
                    TextSize         = 10,
                    Font             = Enum.Font.GothamBold,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    Parent           = row,
                })

                local box = create("TextBox", {
                    Size             = UDim2.new(1, -16, 0, 28),
                    Position         = UDim2.new(0, 8, 0, 24),
                    BackgroundColor3 = Theme.Surface,
                    PlaceholderText  = placeholder,
                    PlaceholderColor3= Theme.TextDim,
                    Text             = "",
                    TextColor3       = Theme.Text,
                    TextSize         = 12,
                    Font             = Enum.Font.Gotham,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    ClearTextOnFocus = false,
                    Parent           = row,
                }, { makeCorner(6), makeStroke(Theme.Border), makePadding(0, 0, 8, 8) })

                box.Focused:Connect(function()
                    tween(box:FindFirstChildOfClass("UIStroke"), { Color = Theme.Accent }, 0.15)
                end)
                box.FocusLost:Connect(function(enter)
                    tween(box:FindFirstChildOfClass("UIStroke"), { Color = Theme.Border }, 0.15)
                    if enter then callback(box.Text) end
                end)

                table.insert(section._items, { id = id, type = "Input" })
                return { Get = function() return box.Text end, Set = function(v) box.Text = v end }
            end

            -- ── Dropdown ──────────────────────────────────────
            function section:AddDropdown(id, opts)
                opts = opts or {}
                local label    = opts.Label    or id
                local items    = opts.Items    or {}
                local default  = opts.Default  or (items[1] or "Select...")
                local callback = opts.Callback or function() end
                local selected = default
                local open     = false

                local container = create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 0),
                    AutomaticSize    = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    LayoutOrder      = #section._items,
                    Parent           = itemHolder,
                })
                create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = container })

                local row = create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 38),
                    BackgroundColor3 = Theme.Surface3,
                    LayoutOrder      = 1,
                    Parent           = container,
                }, { makeCorner(7), makeStroke(Theme.Border) })

                create("TextLabel", {
                    Size             = UDim2.new(0.5, 0, 1, 0),
                    Position         = UDim2.new(0, 10, 0, 0),
                    BackgroundTransparency = 1,
                    Text             = label,
                    TextColor3       = Theme.Text,
                    TextSize         = 12,
                    Font             = Enum.Font.GothamSemibold,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    Parent           = row,
                })

                local selLabel = create("TextLabel", {
                    Size             = UDim2.new(0.45, -28, 1, 0),
                    Position         = UDim2.new(0.5, 0, 0, 0),
                    BackgroundTransparency = 1,
                    Text             = selected,
                    TextColor3       = Theme.AccentLight,
                    TextSize         = 12,
                    Font             = Enum.Font.Gotham,
                    TextXAlignment   = Enum.TextXAlignment.Right,
                    Parent           = row,
                })

                local arrow = create("TextLabel", {
                    Size             = UDim2.new(0, 20, 1, 0),
                    Position         = UDim2.new(1, -24, 0, 0),
                    BackgroundTransparency = 1,
                    Text             = "v",
                    TextColor3       = Theme.TextMuted,
                    TextSize         = 10,
                    Font             = Enum.Font.GothamBold,
                    Parent           = row,
                })

                local dropFrame = create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 0),
                    BackgroundColor3 = Theme.Surface,
                    ClipsDescendants = true,
                    LayoutOrder      = 2,
                    Visible          = false,
                    Parent           = container,
                }, { makeCorner(7), makeStroke(Theme.Border) })

                local dropList = create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 0),
                    AutomaticSize    = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    Parent           = dropFrame,
                })
                create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = dropList })
                create("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = dropList })

                for i, item in ipairs(items) do
                    local opt = create("TextButton", {
                        Size             = UDim2.new(1, 0, 0, 28),
                        BackgroundColor3 = Theme.Surface2,
                        BackgroundTransparency = 1,
                        Text             = item,
                        TextColor3       = Theme.TextMuted,
                        TextSize         = 12,
                        Font             = Enum.Font.Gotham,
                        AutoButtonColor  = false,
                        LayoutOrder      = i,
                        Parent           = dropList,
                    }, { makeCorner(5) })
                    opt.MouseEnter:Connect(function() tween(opt, { BackgroundTransparency = 0, TextColor3 = Theme.Text }, 0.1) end)
                    opt.MouseLeave:Connect(function() tween(opt, { BackgroundTransparency = 1, TextColor3 = Theme.TextMuted }, 0.1) end)
                    opt.MouseButton1Click:Connect(function()
                        selected       = item
                        selLabel.Text  = item
                        open           = false
                        dropFrame.Visible = false
                        tween(arrow, { Rotation = 0 }, 0.15)
                        callback(item)
                    end)
                end

                local totalH = #items * 30 + 8

                local function toggleDrop()
                    open = not open
                    if open then
                        dropFrame.Visible = true
                        dropFrame.Size    = UDim2.new(1, 0, 0, 0)
                        tween(dropFrame, { Size = UDim2.new(1, 0, 0, totalH) }, 0.2, Enum.EasingStyle.Quart)
                        tween(arrow, { Rotation = 180 }, 0.18)
                    else
                        tween(dropFrame, { Size = UDim2.new(1, 0, 0, 0) }, 0.18)
                        tween(arrow, { Rotation = 0 }, 0.15)
                        task.delay(0.2, function() if not open then dropFrame.Visible = false end end)
                    end
                end

                create("TextButton", {
                    Size             = UDim2.new(1, 0, 1, 0),
                    BackgroundTransparency = 1,
                    Text             = "",
                    Parent           = row,
                }).MouseButton1Click:Connect(toggleDrop)

                table.insert(section._items, { id = id, type = "Dropdown" })
                return { Get = function() return selected end }
            end

            -- ── Label ─────────────────────────────────────────
            function section:AddLabel(text)
                create("TextLabel", {
                    Size             = UDim2.new(1, -16, 0, 24),
                    BackgroundTransparency = 1,
                    Text             = text,
                    TextColor3       = Theme.TextMuted,
                    TextSize         = 11,
                    Font             = Enum.Font.Gotham,
                    TextXAlignment   = Enum.TextXAlignment.Left,
                    TextWrapped      = true,
                    LayoutOrder      = #section._items,
                    Parent           = itemHolder,
                })
            end

            -- ── Separator ─────────────────────────────────────
            function section:AddSeparator()
                create("Frame", {
                    Size             = UDim2.new(1, 0, 0, 1),
                    BackgroundColor3 = Theme.Border,
                    BorderSizePixel  = 0,
                    LayoutOrder      = #section._items,
                    Parent           = itemHolder,
                })
            end

            return section
        end -- AddSection

        return tab
    end -- AddTab

    table.insert(Library._windows, Window)
    return Window
end -- CreateWindow

-- ============================================================
--  Return library
-- ============================================================
return Library
