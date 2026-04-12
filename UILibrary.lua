-- NeoTerminal UI Library
-- Improved version: scroll support, minimize, dropdowns, progress bar notifications,
-- proper auto-sizing, cleaner architecture, escape-to-cancel keybind, fade transitions.

local Players         = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local LocalPlayer     = Players.LocalPlayer
local PlayerGui       = LocalPlayer:WaitForChild("PlayerGui")

-- ─────────────────────────────── Helpers ───────────────────────────────────

local function tween(obj, t, props)
    TweenService:Create(obj, t, props):Play()
end

local T_FAST  = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local T_MED   = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local T_SLOW  = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Theme = {
    Background  = Color3.fromRGB(8,  8,  16),
    Panel       = Color3.fromRGB(14, 14, 28),
    Raised      = Color3.fromRGB(20, 20, 38),
    Accent      = Color3.fromRGB(0,  255, 140),
    Accent2     = Color3.fromRGB(0,  200, 255),
    Text        = Color3.fromRGB(220, 255, 230),
    SubText     = Color3.fromRGB(110, 150, 130),
    Danger      = Color3.fromRGB(255,  70,  70),
    Border      = Color3.fromRGB(30,  30,  55),
}

local function applyCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 6)
    c.Parent = parent
    return c
end

local function applyStroke(parent, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or Theme.Border
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function applyPadding(parent, all, ...)
    local pad = Instance.new("UIPadding")
    local sides = { all, ... }
    pad.PaddingTop    = UDim.new(0, sides[1] or 0)
    pad.PaddingBottom = UDim.new(0, sides[2] or sides[1] or 0)
    pad.PaddingLeft   = UDim.new(0, sides[3] or sides[1] or 0)
    pad.PaddingRight  = UDim.new(0, sides[4] or sides[1] or 0)
    pad.Parent = parent
    return pad
end

-- Makes `frame` draggable via `handle` (defaults to frame itself)
local function makeDraggable(frame, handle)
    handle = handle or frame
    local dragging, dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging  = true
            dragStart = input.Position
            startPos  = frame.Position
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
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ─────────────────────────────── Library ───────────────────────────────────

local NeoTerminal = {}
NeoTerminal.__index = NeoTerminal

-- ┌─────────────────────────────────────────────────┐
-- │  Window                                         │
-- └─────────────────────────────────────────────────┘
function NeoTerminal:CreateWindow(config)
    config = config or {}
    local self = setmetatable({}, NeoTerminal)
    self.Tabs       = {}
    self.CurrentTab = nil
    self.Minimized  = false

    -- ── ScreenGui ──
    local gui = Instance.new("ScreenGui")
    gui.Name           = "NeoTerminalUI"
    gui.ResetOnSpawn   = false
    gui.IgnoreGuiInset = true
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent         = PlayerGui

    -- ── Main frame ──
    local main = Instance.new("Frame")
    main.Name              = "Main"
    main.Size              = UDim2.new(0, 680, 0, 420)
    main.Position          = UDim2.new(0.5, -340, 0.5, -210)
    main.BackgroundColor3  = Theme.Background
    main.BorderSizePixel   = 0
    main.ClipsDescendants  = true
    main.Parent            = gui
    applyCorner(main, 10)
    applyStroke(main, Theme.Accent, 1)

    -- ── Top bar ──
    local topbar = Instance.new("Frame")
    topbar.Name             = "Topbar"
    topbar.Size             = UDim2.new(1, 0, 0, 42)
    topbar.BackgroundColor3 = Theme.Panel
    topbar.BorderSizePixel  = 0
    topbar.ZIndex           = 5
    topbar.Parent           = main
    applyCorner(topbar, 10)
    applyStroke(topbar, Theme.Accent2, 1)

    -- Accent line at bottom of topbar
    local topLine = Instance.new("Frame")
    topLine.Size             = UDim2.new(1, 0, 0, 1)
    topLine.Position         = UDim2.new(0, 0, 1, -1)
    topLine.BackgroundColor3 = Theme.Accent
    topLine.BorderSizePixel  = 0
    topLine.BackgroundTransparency = 0.6
    topLine.Parent           = topbar

    -- Title
    local titleLbl = Instance.new("TextLabel")
    titleLbl.BackgroundTransparency = 1
    titleLbl.Size              = UDim2.new(0, 280, 0, 22)
    titleLbl.Position          = UDim2.new(0, 12, 0, 4)
    titleLbl.Font              = Enum.Font.Code
    titleLbl.TextXAlignment    = Enum.TextXAlignment.Left
    titleLbl.Text              = config.Title or "NeoTerminal"
    titleLbl.TextColor3        = Theme.Text
    titleLbl.TextSize          = 17
    titleLbl.Parent            = topbar

    -- Subtitle
    local subtitleLbl = Instance.new("TextLabel")
    subtitleLbl.BackgroundTransparency = 1
    subtitleLbl.Size           = UDim2.new(0, 280, 0, 14)
    subtitleLbl.Position       = UDim2.new(0, 12, 0, 25)
    subtitleLbl.Font           = Enum.Font.Code
    subtitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    subtitleLbl.Text           = config.Subtitle or ""
    subtitleLbl.TextColor3     = Theme.SubText
    subtitleLbl.TextSize       = 11
    subtitleLbl.Parent         = topbar

    -- ── Topbar buttons (close, minimize) ──
    local function makeTopBtn(symbol, color, xOffset)
        local btn = Instance.new("TextButton")
        btn.Size                  = UDim2.new(0, 32, 0, 32)
        btn.Position              = UDim2.new(1, xOffset, 0.5, -16)
        btn.BackgroundColor3      = Theme.Raised
        btn.Text                  = symbol
        btn.Font                  = Enum.Font.Code
        btn.TextSize              = 14
        btn.TextColor3            = color
        btn.BorderSizePixel       = 0
        btn.AutoButtonColor       = false
        btn.Parent                = topbar
        applyCorner(btn, 6)
        applyStroke(btn, color, 1)

        btn.MouseEnter:Connect(function()
            tween(btn, T_FAST, { BackgroundColor3 = color })
            tween(btn, T_FAST, { TextColor3 = Theme.Background })
        end)
        btn.MouseLeave:Connect(function()
            tween(btn, T_FAST, { BackgroundColor3 = Theme.Raised })
            tween(btn, T_FAST, { TextColor3 = color })
        end)
        return btn
    end

    local closeBtn = makeTopBtn("✕", Theme.Danger,  -8)
    local minBtn   = makeTopBtn("─", Theme.Accent2, -44)

    closeBtn.MouseButton1Click:Connect(function()
        tween(main, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Size     = UDim2.new(0, 680, 0, 0),
            Position = UDim2.new(0.5, -340, 0.5, 0),
        })
        task.delay(0.25, function() gui:Destroy() end)
    end)

    minBtn.MouseButton1Click:Connect(function()
        self.Minimized = not self.Minimized
        if self.Minimized then
            tween(main, T_MED, { Size = UDim2.new(0, 680, 0, 42) })
        else
            tween(main, T_MED, { Size = UDim2.new(0, 680, 0, 420) })
        end
    end)

    makeDraggable(main, topbar)

    -- ── Left sidebar (tab list) ──
    local sidebar = Instance.new("Frame")
    sidebar.Name             = "Sidebar"
    sidebar.Size             = UDim2.new(0, 155, 1, -42)
    sidebar.Position         = UDim2.new(0, 0, 0, 42)
    sidebar.BackgroundColor3 = Theme.Background
    sidebar.BorderSizePixel  = 0
    sidebar.Parent           = main
    applyStroke(sidebar, Theme.Border, 1)

    local sidebarList = Instance.new("UIListLayout")
    sidebarList.SortOrder        = Enum.SortOrder.LayoutOrder
    sidebarList.Padding          = UDim.new(0, 2)
    sidebarList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    sidebarList.Parent           = sidebar
    applyPadding(sidebar, 6)

    -- ── Right content area (scrollable) ──
    local contentFrame = Instance.new("Frame")
    contentFrame.Name             = "Content"
    contentFrame.Size             = UDim2.new(1, -155, 1, -42)
    contentFrame.Position         = UDim2.new(0, 155, 0, 42)
    contentFrame.BackgroundColor3 = Theme.Panel
    contentFrame.BorderSizePixel  = 0
    contentFrame.ClipsDescendants = true
    contentFrame.Parent           = main
    applyStroke(contentFrame, Theme.Accent2, 1)

    self.Gui     = gui
    self.Main    = main
    self.Sidebar = sidebar
    self.Content = contentFrame

    return self
end

-- ┌─────────────────────────────────────────────────┐
-- │  Tab                                            │
-- └─────────────────────────────────────────────────┘
function NeoTerminal:CreateTab(name, icon)
    local tab = {}
    tab.Name     = name
    tab.Sections = {}

    -- ── Sidebar button ──
    local btn = Instance.new("TextButton")
    btn.Size             = UDim2.new(1, -8, 0, 34)
    btn.BackgroundColor3 = Theme.Panel
    btn.BackgroundTransparency = 1
    btn.BorderSizePixel  = 0
    btn.Text             = (icon and (icon .. "  ") or "") .. name
    btn.Font             = Enum.Font.Code
    btn.TextSize         = 13
    btn.TextColor3       = Theme.SubText
    btn.TextXAlignment   = Enum.TextXAlignment.Left
    btn.AutoButtonColor  = false
    btn.Parent           = self.Sidebar
    applyCorner(btn, 5)
    applyPadding(btn, 0, 0, 10, 8)

    -- Active indicator bar
    local indicator = Instance.new("Frame")
    indicator.Size             = UDim2.new(0, 3, 0.6, 0)
    indicator.Position         = UDim2.new(0, 0, 0.2, 0)
    indicator.BackgroundColor3 = Theme.Accent
    indicator.BorderSizePixel  = 0
    indicator.BackgroundTransparency = 1
    indicator.Parent           = btn
    applyCorner(indicator, 2)

    -- ── Scrolling page ──
    local scroll = Instance.new("ScrollingFrame")
    scroll.Size              = UDim2.new(1, 0, 1, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel   = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = Theme.Accent
    scroll.CanvasSize        = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Visible           = false
    scroll.Parent            = self.Content

    local pageList = Instance.new("UIListLayout")
    pageList.SortOrder    = Enum.SortOrder.LayoutOrder
    pageList.Padding      = UDim.new(0, 8)
    pageList.Parent       = scroll
    applyPadding(scroll, 8)

    tab.Button   = btn
    tab.Scroll   = scroll
    tab.Indicator = indicator

    -- ── Tab switching logic ──
    local function activate()
        if self.CurrentTab == tab then return end

        -- Deactivate old tab
        if self.CurrentTab then
            local old = self.CurrentTab
            tween(old.Scroll, T_FAST, { GroupTransparency = 1 })
            task.delay(0.12, function()
                old.Scroll.Visible = false
                old.Scroll.GroupTransparency = 0
            end)
            tween(old.Button,    T_FAST, { TextColor3 = Theme.SubText })
            tween(old.Button,    T_FAST, { BackgroundTransparency = 1 })
            tween(old.Indicator, T_FAST, { BackgroundTransparency = 1 })
        end

        -- Activate new tab
        self.CurrentTab   = tab
        scroll.Visible    = true
        scroll.GroupTransparency = 1
        tween(scroll, T_MED, { GroupTransparency = 0 })
        tween(btn, T_FAST, { TextColor3 = Theme.Text })
        tween(btn, T_FAST, { BackgroundTransparency = 0.85 })
        tween(indicator, T_FAST, { BackgroundTransparency = 0 })
    end

    btn.MouseButton1Click:Connect(activate)

    -- Mouse hover effect
    btn.MouseEnter:Connect(function()
        if self.CurrentTab ~= tab then
            tween(btn, T_FAST, { TextColor3 = Theme.Text })
        end
    end)
    btn.MouseLeave:Connect(function()
        if self.CurrentTab ~= tab then
            tween(btn, T_FAST, { TextColor3 = Theme.SubText })
        end
    end)

    table.insert(self.Tabs, tab)

    if not self.CurrentTab then
        activate()
    end

    -- ──────────────────────────────────────────────
    -- Section factory
    -- ──────────────────────────────────────────────
    function tab:CreateSection(title)
        local section = {}

        -- Outer card
        local card = Instance.new("Frame")
        card.Name             = "Section_" .. (title or "")
        card.Size             = UDim2.new(1, -16, 0, 0)
        card.AutomaticSize    = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Theme.Background
        card.BorderSizePixel  = 0
        card.Parent           = scroll
        applyCorner(card, 7)
        applyStroke(card, Theme.Border, 1)
        applyPadding(card, 8)

        -- Header
        local header = Instance.new("TextLabel")
        header.BackgroundTransparency = 1
        header.Size           = UDim2.new(1, 0, 0, 20)
        header.Font           = Enum.Font.Code
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Text           = "// " .. (title or "Section")
        header.TextColor3     = Theme.Accent2
        header.TextSize       = 13
        header.Parent         = card

        -- Container for elements
        local container = Instance.new("Frame")
        container.Name          = "Container"
        container.Size          = UDim2.new(1, 0, 0, 0)
        container.AutomaticSize = Enum.AutomaticSize.Y
        container.BackgroundTransparency = 1
        container.Parent        = card

        local contList = Instance.new("UIListLayout")
        contList.SortOrder = Enum.SortOrder.LayoutOrder
        contList.Padding   = UDim.new(0, 5)
        contList.Parent    = container

        -- Spacer so container sits below header
        local spacer = Instance.new("Frame")
        spacer.Size                  = UDim2.new(1, 0, 0, 22)
        spacer.BackgroundTransparency = 1
        spacer.LayoutOrder           = -999
        spacer.Parent                = container

        section.Card      = card
        section.Container = container

        table.insert(tab.Sections, section)

        -- ─── Shared element helpers ───────────────

        local function makeRow(h)
            local row = Instance.new("Frame")
            row.Size              = UDim2.new(1, 0, 0, h or 28)
            row.BackgroundTransparency = 1
            row.Parent            = container
            return row
        end

        local function makeLabel(parent, text, xoff, yoff, w)
            local lbl = Instance.new("TextLabel")
            lbl.BackgroundTransparency = 1
            lbl.Size          = UDim2.new(w or 1, -(xoff or 0), 1, 0)
            lbl.Position      = UDim2.new(0, xoff or 0, 0, yoff or 0)
            lbl.Font          = Enum.Font.Code
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.Text          = text
            lbl.TextColor3    = Theme.Text
            lbl.TextSize      = 13
            lbl.Parent        = parent
            return lbl
        end

        -- ─── Button ──────────────────────────────

        function section:CreateButton(config)
            config = config or {}
            local callback = config.Callback or function() end

            local btn2 = Instance.new("TextButton")
            btn2.Size             = UDim2.new(1, 0, 0, 28)
            btn2.BackgroundColor3 = Theme.Raised
            btn2.BorderSizePixel  = 0
            btn2.Text             = config.Text or "Button"
            btn2.Font             = Enum.Font.Code
            btn2.TextSize         = 13
            btn2.TextColor3       = Theme.Text
            btn2.AutoButtonColor  = false
            btn2.Parent           = container
            applyCorner(btn2, 5)
            applyStroke(btn2, Theme.Accent2, 1)

            btn2.MouseEnter:Connect(function()
                tween(btn2, T_FAST, { BackgroundColor3 = Theme.Accent2 })
                tween(btn2, T_FAST, { TextColor3 = Theme.Background })
            end)
            btn2.MouseLeave:Connect(function()
                tween(btn2, T_FAST, { BackgroundColor3 = Theme.Raised })
                tween(btn2, T_FAST, { TextColor3 = Theme.Text })
            end)
            btn2.MouseButton1Click:Connect(function()
                tween(btn2, T_FAST, { BackgroundColor3 = Theme.Accent })
                task.delay(0.12, function()
                    tween(btn2, T_FAST, { BackgroundColor3 = Theme.Raised })
                    tween(btn2, T_FAST, { TextColor3 = Theme.Text })
                end)
                callback()
            end)

            return btn2
        end

        -- ─── Toggle ──────────────────────────────

        function section:CreateToggle(config)
            config   = config or {}
            local callback = config.Callback or function() end
            local state    = config.Default or false

            local row  = makeRow(28)
            local lbl  = makeLabel(row, config.Text or "Toggle", 0, 0, 1)
            lbl.Size   = UDim2.new(1, -52, 1, 0)

            local track = Instance.new("Frame")
            track.Size             = UDim2.new(0, 42, 0, 22)
            track.Position         = UDim2.new(1, -44, 0.5, -11)
            track.BackgroundColor3 = Theme.Raised
            track.BorderSizePixel  = 0
            track.Parent           = row
            applyCorner(track, 11)
            applyStroke(track, Theme.Border, 1)

            local knob = Instance.new("Frame")
            knob.Size             = UDim2.new(0, 16, 0, 16)
            knob.Position         = UDim2.new(0, 3, 0.5, -8)
            knob.BackgroundColor3 = Theme.SubText
            knob.BorderSizePixel  = 0
            knob.Parent           = track
            applyCorner(knob, 8)

            local function setState(v, silent)
                state = v
                local kx  = v and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
                local kc   = v and Theme.Accent or Theme.SubText
                local trkc = v and Theme.Panel or Theme.Raised
                tween(knob,  T_MED, { Position = kx })
                tween(knob,  T_MED, { BackgroundColor3 = kc })
                tween(track, T_MED, { BackgroundColor3 = trkc })
                if not silent then callback(state) end
            end

            track.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    setState(not state)
                end
            end)

            setState(state, true)

            local api = {}
            function api:Set(v) setState(v) end
            function api:Get() return state end
            return api
        end

        -- ─── Slider ──────────────────────────────

        function section:CreateSlider(config)
            config = config or {}
            local min      = config.Min     or 0
            local max      = config.Max     or 100
            local default  = config.Default or min
            local callback = config.Callback or function() end
            local suffix   = config.Suffix  or ""

            local holder = Instance.new("Frame")
            holder.Size              = UDim2.new(1, 0, 0, 44)
            holder.BackgroundTransparency = 1
            holder.Parent            = container

            local lbl = makeLabel(holder, (config.Text or "Slider") .. "  ", 0, 0, 1)
            lbl.Size      = UDim2.new(1, -60, 0, 18)
            lbl.TextSize  = 13

            local valLbl = Instance.new("TextLabel")
            valLbl.BackgroundTransparency = 1
            valLbl.Size          = UDim2.new(0, 55, 0, 18)
            valLbl.Position      = UDim2.new(1, -55, 0, 0)
            valLbl.Font          = Enum.Font.Code
            valLbl.TextXAlignment = Enum.TextXAlignment.Right
            valLbl.Text          = tostring(default) .. suffix
            valLbl.TextColor3    = Theme.Accent
            valLbl.TextSize      = 13
            valLbl.Parent        = holder

            local track = Instance.new("Frame")
            track.Size             = UDim2.new(1, 0, 0, 8)
            track.Position         = UDim2.new(0, 0, 0, 28)
            track.BackgroundColor3 = Theme.Raised
            track.BorderSizePixel  = 0
            track.Parent           = holder
            applyCorner(track, 4)
            applyStroke(track, Theme.Border, 1)

            local fill = Instance.new("Frame")
            fill.Size             = UDim2.new(0, 0, 1, 0)
            fill.BackgroundColor3 = Theme.Accent
            fill.BorderSizePixel  = 0
            fill.Parent           = track
            applyCorner(fill, 4)

            -- Thumb handle
            local thumb = Instance.new("Frame")
            thumb.Size             = UDim2.new(0, 12, 0, 12)
            thumb.AnchorPoint      = Vector2.new(0.5, 0.5)
            thumb.Position         = UDim2.new(0, 0, 0.5, 0)
            thumb.BackgroundColor3 = Theme.Text
            thumb.BorderSizePixel  = 0
            thumb.ZIndex           = 2
            thumb.Parent           = track
            applyCorner(thumb, 6)

            local dragging = false
            local value    = default

            local function setFromX(x)
                local rel = math.clamp(
                    (x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1
                )
                value = math.floor(min + (max - min) * rel + 0.5)
                tween(fill,  T_FAST, { Size = UDim2.new(rel, 0, 1, 0) })
                tween(thumb, T_FAST, { Position = UDim2.new(rel, 0, 0.5, 0) })
                valLbl.Text = tostring(value) .. suffix
                callback(value)
            end

            track.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = true
                    setFromX(input.Position.X)
                end
            end)
            UserInputService.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    dragging = false
                end
            end)
            UserInputService.InputChanged:Connect(function(input)
                if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
                    setFromX(input.Position.X)
                end
            end)

            -- Init fill
            local initRel = (default - min) / math.max(max - min, 1)
            fill.Size  = UDim2.new(initRel, 0, 1, 0)
            thumb.Position = UDim2.new(initRel, 0, 0.5, 0)

            local api = {}
            function api:Set(v) setFromX(track.AbsolutePosition.X + ((v - min) / (max - min)) * track.AbsoluteSize.X) end
            function api:Get() return value end
            return api
        end

        -- ─── Dropdown ────────────────────────────

        function section:CreateDropdown(config)
            config = config or {}
            local options  = config.Options  or {}
            local callback = config.Callback or function() end
            local selected = config.Default  or options[1] or "None"

            local holder = Instance.new("Frame")
            holder.Size              = UDim2.new(1, 0, 0, 28)
            holder.BackgroundTransparency = 1
            holder.ClipsDescendants  = false
            holder.Parent            = container

            local lbl = makeLabel(holder, config.Text or "Dropdown", 0, 0, 1)
            lbl.Size  = UDim2.new(0.45, 0, 1, 0)

            local dropBtn = Instance.new("TextButton")
            dropBtn.Size             = UDim2.new(0.52, 0, 1, 0)
            dropBtn.Position         = UDim2.new(0.48, 0, 0, 0)
            dropBtn.BackgroundColor3 = Theme.Raised
            dropBtn.BorderSizePixel  = 0
            dropBtn.Text             = selected .. "  ▾"
            dropBtn.Font             = Enum.Font.Code
            dropBtn.TextSize         = 12
            dropBtn.TextColor3       = Theme.Text
            dropBtn.AutoButtonColor  = false
            dropBtn.ClipsDescendants = false
            dropBtn.ZIndex           = 10
            dropBtn.Parent           = holder
            applyCorner(dropBtn, 5)
            applyStroke(dropBtn, Theme.Accent2, 1)

            local open = false
            local menuFrame

            local function closeMenu()
                if menuFrame then
                    tween(menuFrame, T_FAST, { Size = UDim2.new(1, 0, 0, 0) })
                    task.delay(0.12, function()
                        if menuFrame then
                            menuFrame:Destroy()
                            menuFrame = nil
                        end
                    end)
                end
                open = false
            end

            local function openMenu()
                if menuFrame then closeMenu() return end
                open = true

                local itemH = 26
                local totalH = #options * itemH + 4

                menuFrame = Instance.new("Frame")
                menuFrame.Size             = UDim2.new(1, 0, 0, 0)
                menuFrame.Position         = UDim2.new(0, 0, 1, 2)
                menuFrame.BackgroundColor3 = Theme.Panel
                menuFrame.BorderSizePixel  = 0
                menuFrame.ClipsDescendants = true
                menuFrame.ZIndex           = 20
                menuFrame.Parent           = dropBtn
                applyCorner(menuFrame, 5)
                applyStroke(menuFrame, Theme.Accent2, 1)

                local menuList = Instance.new("UIListLayout")
                menuList.SortOrder = Enum.SortOrder.LayoutOrder
                menuList.Parent    = menuFrame
                applyPadding(menuFrame, 2)

                for _, opt in ipairs(options) do
                    local item = Instance.new("TextButton")
                    item.Size             = UDim2.new(1, 0, 0, itemH)
                    item.BackgroundColor3 = Theme.Panel
                    item.BackgroundTransparency = (opt == selected) and 0.6 or 1
                    item.BorderSizePixel  = 0
                    item.Text             = opt
                    item.Font             = Enum.Font.Code
                    item.TextSize         = 12
                    item.TextColor3       = (opt == selected) and Theme.Accent or Theme.Text
                    item.AutoButtonColor  = false
                    item.ZIndex           = 21
                    item.Parent           = menuFrame
                    applyCorner(item, 4)

                    item.MouseEnter:Connect(function()
                        tween(item, T_FAST, { BackgroundTransparency = 0.7 })
                    end)
                    item.MouseLeave:Connect(function()
                        tween(item, T_FAST, { BackgroundTransparency = (opt == selected) and 0.6 or 1 })
                    end)
                    item.MouseButton1Click:Connect(function()
                        selected = opt
                        dropBtn.Text = opt .. "  ▾"
                        callback(opt)
                        closeMenu()
                    end)
                end

                tween(menuFrame, T_MED, { Size = UDim2.new(1, 0, 0, totalH) })
            end

            dropBtn.MouseButton1Click:Connect(function()
                if open then closeMenu() else openMenu() end
            end)

            -- Close menu when clicking elsewhere
            UserInputService.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    task.defer(function()
                        if open and not dropBtn.MouseIsOver then
                            closeMenu()
                        end
                    end)
                end
            end)

            local api = {}
            function api:Set(v)
                selected = v
                dropBtn.Text = v .. "  ▾"
                callback(v)
            end
            function api:Get() return selected end
            return api
        end

        -- ─── Keybind ─────────────────────────────

        function section:CreateKeybind(config)
            config = config or {}
            local callback   = config.Callback or function() end
            local currentKey = config.Default  or Enum.KeyCode.RightControl
            local waiting    = false
            local listenConn

            local row = makeRow(28)
            local lbl = makeLabel(row, config.Text or "Keybind", 0, 0, 1)
            lbl.Size  = UDim2.new(1, -84, 1, 0)

            local btn3 = Instance.new("TextButton")
            btn3.Size             = UDim2.new(0, 80, 0, 24)
            btn3.Position         = UDim2.new(1, -80, 0.5, -12)
            btn3.BackgroundColor3 = Theme.Raised
            btn3.BorderSizePixel  = 0
            btn3.Font             = Enum.Font.Code
            btn3.TextSize         = 12
            btn3.TextColor3       = Theme.Accent2
            btn3.AutoButtonColor  = false
            btn3.Text             = currentKey.Name
            btn3.Parent           = row
            applyCorner(btn3, 5)
            applyStroke(btn3, Theme.Accent2, 1)

            local function cancelWait()
                if waiting then
                    waiting = false
                    if listenConn then listenConn:Disconnect() listenConn = nil end
                    btn3.Text      = currentKey.Name
                    btn3.TextColor3 = Theme.Accent2
                end
            end

            btn3.MouseButton1Click:Connect(function()
                if waiting then cancelWait() return end
                waiting        = true
                btn3.Text      = "[ ... ]"
                btn3.TextColor3 = Theme.Accent

                listenConn = UserInputService.InputBegan:Connect(function(input, gpe)
                    if gpe then return end
                    if input.UserInputType == Enum.UserInputType.Keyboard then
                        if input.KeyCode == Enum.KeyCode.Escape then
                            cancelWait()
                        else
                            currentKey     = input.KeyCode
                            btn3.Text      = currentKey.Name
                            btn3.TextColor3 = Theme.Accent2
                            waiting        = false
                            listenConn:Disconnect()
                            listenConn = nil
                        end
                    end
                end)
            end)

            -- Global trigger
            UserInputService.InputBegan:Connect(function(input, gpe)
                if gpe or waiting then return end
                if input.UserInputType == Enum.UserInputType.Keyboard
                   and input.KeyCode == currentKey then
                    callback()
                end
            end)

            local api = {}
            function api:Get() return currentKey end
            return api
        end

        -- ─── Text Input ──────────────────────────

        function section:CreateTextInput(config)
            config = config or {}
            local callback = config.Callback or function() end

            local holder = Instance.new("Frame")
            holder.Size              = UDim2.new(1, 0, 0, 50)
            holder.BackgroundTransparency = 1
            holder.Parent            = container

            local lbl = makeLabel(holder, config.Text or "Input", 0, 0, 1)
            lbl.Size  = UDim2.new(1, 0, 0, 18)

            local box = Instance.new("TextBox")
            box.Size             = UDim2.new(1, 0, 0, 26)
            box.Position         = UDim2.new(0, 0, 0, 22)
            box.BackgroundColor3 = Theme.Raised
            box.BorderSizePixel  = 0
            box.Font             = Enum.Font.Code
            box.TextSize         = 13
            box.TextColor3       = Theme.Text
            box.PlaceholderText  = config.Placeholder or "..."
            box.PlaceholderColor3 = Theme.SubText
            box.Text             = config.Default or ""
            box.ClearTextOnFocus = config.ClearOnFocus ~= false
            box.Parent           = holder
            applyCorner(box, 5)
            applyStroke(box, Theme.Border, 1)
            applyPadding(box, 0, 0, 6, 6)

            box.Focused:Connect(function()
                tween(box, T_FAST, { BackgroundColor3 = Theme.Panel })
                applyStroke(box, Theme.Accent2, 1)
            end)
            box.FocusLost:Connect(function(enterPressed)
                tween(box, T_FAST, { BackgroundColor3 = Theme.Raised })
                if enterPressed or config.LiveUpdate then
                    callback(box.Text)
                end
            end)

            local api = {}
            function api:Get() return box.Text end
            function api:Set(v) box.Text = v end
            return api
        end

        return section
    end

    return tab
end

-- ┌─────────────────────────────────────────────────┐
-- │  Notification                                   │
-- └─────────────────────────────────────────────────┘
function NeoTerminal:Notify(config)
    config = config or {}
    local title    = config.Title    or "Notification"
    local message  = config.Message  or ""
    local duration = config.Duration or 3
    local ntype    = config.Type     or "info"   -- "info" | "success" | "warning" | "error"

    local accentColor = ({
        info    = Theme.Accent2,
        success = Theme.Accent,
        warning = Color3.fromRGB(255, 200, 60),
        error   = Theme.Danger,
    })[ntype] or Theme.Accent2

    -- Holder anchored to bottom-right
    local holder = self.Gui:FindFirstChild("NeoNotifyHolder")
    if not holder then
        holder = Instance.new("Frame")
        holder.Name                = "NeoNotifyHolder"
        holder.Size                = UDim2.new(0, 280, 1, -20)
        holder.Position            = UDim2.new(1, -290, 0, 10)
        holder.BackgroundTransparency = 1
        holder.Parent              = self.Gui

        local hList = Instance.new("UIListLayout")
        hList.SortOrder          = Enum.SortOrder.LayoutOrder
        hList.VerticalAlignment  = Enum.VerticalAlignment.Bottom
        hList.Padding            = UDim.new(0, 6)
        hList.Parent             = holder
    end

    local card = Instance.new("Frame")
    card.Size             = UDim2.new(1, 0, 0, 68)
    card.BackgroundColor3 = Theme.Panel
    card.BorderSizePixel  = 0
    card.ClipsDescendants = true
    card.BackgroundTransparency = 1
    card.Parent           = holder
    applyCorner(card, 7)
    applyStroke(card, accentColor, 1)

    local stripe = Instance.new("Frame")
    stripe.Size             = UDim2.new(0, 4, 1, 0)
    stripe.BackgroundColor3 = accentColor
    stripe.BorderSizePixel  = 0
    stripe.Parent           = card

    local titleLbl = Instance.new("TextLabel")
    titleLbl.BackgroundTransparency = 1
    titleLbl.Size          = UDim2.new(1, -12, 0, 22)
    titleLbl.Position      = UDim2.new(0, 10, 0, 5)
    titleLbl.Font          = Enum.Font.Code
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Text          = title
    titleLbl.TextColor3    = Theme.Text
    titleLbl.TextSize      = 15
    titleLbl.Parent        = card

    local msgLbl = Instance.new("TextLabel")
    msgLbl.BackgroundTransparency = 1
    msgLbl.Size           = UDim2.new(1, -12, 0, 28)
    msgLbl.Position       = UDim2.new(0, 10, 0, 26)
    msgLbl.Font           = Enum.Font.Code
    msgLbl.TextXAlignment = Enum.TextXAlignment.Left
    msgLbl.TextYAlignment = Enum.TextYAlignment.Top
    msgLbl.TextWrapped    = true
    msgLbl.Text           = message
    msgLbl.TextColor3     = Theme.SubText
    msgLbl.TextSize       = 12
    msgLbl.Parent         = card

    -- Progress bar at bottom
    local progressBar = Instance.new("Frame")
    progressBar.Size             = UDim2.new(1, 0, 0, 3)
    progressBar.Position         = UDim2.new(0, 0, 1, -3)
    progressBar.BackgroundColor3 = accentColor
    progressBar.BackgroundTransparency = 0.4
    progressBar.BorderSizePixel  = 0
    progressBar.Parent           = card

    -- Animate in
    tween(card, T_MED, { BackgroundTransparency = 0 })

    -- Shrink progress bar over duration
    task.spawn(function()
        tween(progressBar, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
            Size = UDim2.new(0, 0, 0, 3)
        })
        task.wait(duration)
        tween(card, T_MED, { BackgroundTransparency = 1 })
        task.wait(0.22)
        card:Destroy()
    end)

    -- Click to dismiss early
    card.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            tween(card, T_FAST, { BackgroundTransparency = 1 })
            task.delay(0.15, function() card:Destroy() end)
        end
    end)
end

-- ─────────────────────────────── Return ────────────────────────────────────
return NeoTerminal


-- ╔══════════════════════════════════════════════════════════╗
-- ║  EXAMPLE USAGE — delete this block in production         ║
-- ╚══════════════════════════════════════════════════════════╝
--[[
local Library = require(path.to.NeoTerminal)
local LocalPlayer = game:GetService("Players").LocalPlayer

local Win = Library:CreateWindow({
    Title    = "NeoTerminal",
    Subtitle = "NeoCyber x TerminalX",
})

local Main = Win:CreateTab("⚡ Main")
local Section = Main:CreateSection("Core Controls")

Section:CreateButton({
    Text = "Print Hello",
    Callback = function()
        print("[NeoTerminal] Hello.")
        Win:Notify({ Title = "Executed", Message = "Button callback fired.", Type = "success", Duration = 3 })
    end
})

Section:CreateToggle({
    Text     = "God Mode",
    Default  = false,
    Callback = function(state)
        print("God Mode:", state)
    end
})

Section:CreateSlider({
    Text     = "WalkSpeed",
    Min      = 16,
    Max      = 200,
    Default  = 16,
    Suffix   = " st/s",
    Callback = function(v)
        local char = LocalPlayer.Character
        if char and char:FindFirstChildOfClass("Humanoid") then
            char:FindFirstChildOfClass("Humanoid").WalkSpeed = v
        end
    end
})

Section:CreateDropdown({
    Text     = "Jump Height",
    Options  = { "Low", "Normal", "High", "Very High" },
    Default  = "Normal",
    Callback = function(opt)
        print("Jump:", opt)
    end
})

Section:CreateKeybind({
    Text     = "Toggle UI",
    Default  = Enum.KeyCode.RightControl,
    Callback = function()
        Win.Main.Visible = not Win.Main.Visible
    end
})

Section:CreateTextInput({
    Text        = "Username Override",
    Placeholder = "Enter username...",
    Callback    = function(txt)
        print("Username:", txt)
    end
})

Win:Notify({
    Title    = "NeoTerminal Loaded",
    Message  = "UI initialized successfully.",
    Type     = "info",
    Duration = 4,
})
]]
