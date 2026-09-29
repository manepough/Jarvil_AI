--[[
    MANES HUB UI LIBRARY  v1.0
    Transparent Saturn Cosmic Hub - standalone ScreenGui framework

    Builds everything through Instance.new. Parents to gethui() / CoreGui when
    allowed, otherwise falls back to Players.LocalPlayer.PlayerGui.

    API
        Library:CreateWindow(title)                          -> Window
        Window:CreateTab(name)                               -> Tab
        Window:SetBackgroundTransparency(value)
        Window:Toggle()
        Window:Destroy()
        Tab:CreateButton(text, callback)                     -> { SetText }
        Tab:CreateToggle(text, default, callback)            -> { Set, Get }
        Tab:CreateSlider(text, min, max, default, callback)  -> { Set, Get }
        Tab:CreateLabel(text)                                -> { SetText }

    Default toggle key: RightShift (hide / show the window)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

--------------------------------------------------------------------------------
-- THEME
--------------------------------------------------------------------------------

local Theme = {
    Background = Color3.fromRGB(6, 12, 30),
    Panel = Color3.fromRGB(10, 20, 46),
    PanelHover = Color3.fromRGB(18, 42, 88),
    Accent = Color3.fromRGB(0, 220, 255),
    AccentDeep = Color3.fromRGB(46, 96, 255),
    AccentPurple = Color3.fromRGB(150, 90, 255),
    Text = Color3.fromRGB(230, 245, 255),
    SubText = Color3.fromRGB(140, 170, 205),
    ToggleOff = Color3.fromRGB(28, 38, 66),
    Danger = Color3.fromRGB(255, 80, 110),
}

local NeonSequence = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Theme.Accent),
    ColorSequenceKeypoint.new(0.5, Theme.AccentDeep),
    ColorSequenceKeypoint.new(1, Theme.Accent),
})

local WINDOW_WIDTH = 640
local WINDOW_HEIGHT = 430
local TOPBAR_HEIGHT = 44
local SIDEBAR_WIDTH = 150

--------------------------------------------------------------------------------
-- HELPERS
--------------------------------------------------------------------------------

local function New(className, props, children)
    local inst = Instance.new(className)
    local parent
    for key, value in pairs(props or {}) do
        if key == "Parent" then
            parent = value
        else
            inst[key] = value
        end
    end
    for _, child in ipairs(children or {}) do
        child.Parent = inst
    end
    if parent then
        inst.Parent = parent
    end
    return inst
end

local function Tween(obj, props, duration, style, direction)
    local tween = TweenService:Create(
        obj,
        TweenInfo.new(duration or 0.2, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
        props
    )
    tween:Play()
    return tween
end

local function AddCorner(parent, radius)
    return New("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function AddStroke(parent, color, thickness, transparency)
    return New("UIStroke", {
        Color = color or Theme.Accent,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
end

local function AddGradient(parent, colors, rotation, transparency)
    return New("UIGradient", {
        Color = colors,
        Rotation = rotation or 0,
        Transparency = transparency,
        Parent = parent,
    })
end

local function SafeCall(callback, ...)
    if type(callback) ~= "function" then
        return
    end
    task.spawn(function(...)
        local ok, err = pcall(callback, ...)
        if not ok then
            warn("[ManesHub] callback error: " .. tostring(err))
        end
    end, ...)
end

local GUI_NAME = "ManesHubUI"

local function RemoveExisting()
    local targets = {}
    pcall(function()
        table.insert(targets, game:GetService("CoreGui"))
    end)
    pcall(function()
        if typeof(gethui) == "function" then
            table.insert(targets, gethui())
        end
    end)
    pcall(function()
        table.insert(targets, LocalPlayer:FindFirstChild("PlayerGui"))
    end)
    for _, target in ipairs(targets) do
        pcall(function()
            local old = target:FindFirstChild(GUI_NAME)
            if old then
                old:Destroy()
            end
        end)
    end
end

local function CreateScreenGui()
    local gui = New("ScreenGui", {
        Name = GUI_NAME,
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        IgnoreGuiInset = true,
        DisplayOrder = 999,
    })

    local parented = false
    pcall(function()
        local target
        if typeof(gethui) == "function" then
            target = gethui()
        end
        target = target or game:GetService("CoreGui")
        gui.Parent = target
        parented = gui.Parent ~= nil
    end)

    if not parented then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
    return gui
end

--------------------------------------------------------------------------------
-- 2D SATURN BACKDROP (used inside the main workspace panel)
--------------------------------------------------------------------------------

local function BuildRingHalf(parent, radiusX, radiusY, tiltDegrees, front, thickness, color, transparency, zIndex, sysW, sysH)
    local tilt = math.rad(tiltDegrees)
    local steps = 30
    local startAngle = front and 0 or math.pi

    local function point(angle)
        local x = radiusX * math.cos(angle)
        local y = radiusY * math.sin(angle)
        return x * math.cos(tilt) - y * math.sin(tilt), x * math.sin(tilt) + y * math.cos(tilt)
    end

    for i = 0, steps - 1 do
        local a1 = startAngle + math.pi * i / steps
        local a2 = startAngle + math.pi * (i + 1) / steps
        local x1, y1 = point(a1)
        local x2, y2 = point(a2)
        local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)

        New("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5 + ((x1 + x2) / 2) / sysW, 0.5 + ((y1 + y2) / 2) / sysH),
            Size = UDim2.fromOffset(math.ceil(length) + 2, thickness),
            Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)),
            BackgroundColor3 = color,
            BackgroundTransparency = transparency,
            BorderSizePixel = 0,
            Image = "",
            ZIndex = zIndex,
            Parent = parent,
        })
    end
end

local function BuildSaturnBackdrop(content)
    local backdrop = New("Frame", {
        Name = "SaturnBackdrop",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        ZIndex = 1,
        Parent = content,
    })

    local rng = Random.new(77)
    for _ = 1, 34 do
        local size = rng:NextInteger(1, 3)
        New("ImageLabel", {
            Size = UDim2.fromOffset(size, size),
            Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
            BackgroundColor3 = Color3.fromRGB(200, 235, 255),
            BackgroundTransparency = rng:NextNumber(0.35, 0.85),
            BorderSizePixel = 0,
            Image = "",
            ZIndex = 1,
            Parent = backdrop,
        }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    end

    local sysW, sysH = 440, 300
    local system = New("Frame", {
        Name = "SaturnSystem",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(sysW, sysH),
        BackgroundTransparency = 1,
        ZIndex = 1,
        Parent = backdrop,
    })

    -- Soft luminous halo behind the planet
    local glow = New("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(250, 250),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
        Image = "",
        ZIndex = 1,
        Parent = system,
    }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    AddGradient(glow, ColorSequence.new(Theme.Accent, Theme.AccentPurple), 45, NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(1, 0.9),
    }))

    -- Back halves of the rings (behind the planet)
    local ringColorA = Color3.fromRGB(190, 245, 255)
    local ringColorB = Color3.fromRGB(120, 200, 255)
    BuildRingHalf(system, 200, 54, -18, false, 6, ringColorA, 0.3, 1, sysW, sysH)
    BuildRingHalf(system, 160, 42, -18, false, 4, ringColorB, 0.4, 1, sysW, sysH)

    -- Planet body
    local planet = New("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(150, 150),
        BackgroundColor3 = Color3.fromRGB(215, 250, 255),
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
        Image = "",
        ZIndex = 2,
        Parent = system,
    }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    AddGradient(planet, ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(170, 235, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 140, 230)),
    }), 55)
    AddStroke(planet, Color3.fromRGB(200, 250, 255), 2, 0.4)

    -- Front halves of the rings (in front of the planet)
    BuildRingHalf(system, 200, 54, -18, true, 6, ringColorA, 0.25, 3, sysW, sysH)
    BuildRingHalf(system, 160, 42, -18, true, 4, ringColorB, 0.35, 3, sysW, sysH)

    return backdrop
end

--------------------------------------------------------------------------------
-- 3D INTRO LOADER
--------------------------------------------------------------------------------

local function BuildLoader(gui, onFinished)
    local rng = Random.new()

    local loader = New("CanvasGroup", {
        Name = "SaturnLoader",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0,
        BorderSizePixel = 0,
        GroupTransparency = 0,
        ZIndex = 100,
        Active = true,
        Parent = gui,
    })

    -- Pure space scene: stars only
    for _ = 1, 110 do
        local size = rng:NextInteger(1, 3)
        New("Frame", {
            Size = UDim2.fromOffset(size, size),
            Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BackgroundTransparency = rng:NextNumber(0.2, 0.85),
            BorderSizePixel = 0,
            Parent = loader,
        }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) })
    end

    local card = New("Frame", {
        Name = "LoaderCard",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(420, 440),
        BackgroundColor3 = Color3.fromRGB(2, 8, 20),
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        Parent = loader,
    })
    AddCorner(card, 12)
    local cardStroke = AddStroke(card, Theme.Accent, 2, 0)
    AddGradient(cardStroke, NeonSequence, 45)

    local viewportHolder = New("Frame", {
        Position = UDim2.fromOffset(20, 20),
        Size = UDim2.new(1, -40, 0, 270),
        BackgroundColor3 = Color3.fromRGB(4, 6, 22),
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = card,
    })
    AddCorner(viewportHolder, 10)
    AddStroke(viewportHolder, Theme.AccentDeep, 1, 0.4)
    AddGradient(viewportHolder, ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(6, 10, 34)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 12, 50)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(4, 20, 44)),
    }), 35)

    local viewport = New("ViewportFrame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Ambient = Color3.fromRGB(140, 140, 170),
        LightColor = Color3.fromRGB(255, 240, 220),
        LightDirection = Vector3.new(-1, -0.6, -1),
        Parent = viewportHolder,
    })

    local camera = New("Camera", { FieldOfView = 40, Parent = viewport })
    camera.CFrame = CFrame.lookAt(Vector3.new(0, 3.5, 19), Vector3.new(0, 0, 0))
    viewport.CurrentCamera = camera

    local function MakePart(props)
        props.Anchored = true
        props.CanCollide = false
        props.CanQuery = false
        props.CanTouch = false
        props.CastShadow = false
        props.Parent = viewport
        return New("Part", props)
    end

    -- Saturn sphere
    local planet = MakePart({
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(6, 6, 6),
        Color = Color3.fromRGB(226, 198, 146),
        Material = Enum.Material.SmoothPlastic,
    })

    -- Cloud bands wrapped around the sphere
    local staticParts = {}
    local bandOffsets = { -1.8, -0.7, 0.5, 1.6 }
    for index, y in ipairs(bandOffsets) do
        local radius = math.sqrt(9 - y * y) + 0.03
        local band = MakePart({
            Shape = Enum.PartType.Cylinder,
            Size = Vector3.new(0.28, radius * 2, radius * 2),
            Color = index % 2 == 0 and Color3.fromRGB(190, 158, 110) or Color3.fromRGB(240, 220, 175),
            Material = Enum.Material.SmoothPlastic,
        })
        table.insert(staticParts, { part = band, offset = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)) })
    end

    -- Storm spot that makes the planet rotation visible
    local stormY = 0.6
    local stormRadius = math.sqrt(9 - stormY * stormY)
    local storm = MakePart({
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(0.9, 0.9, 0.9),
        Color = Color3.fromRGB(170, 112, 82),
        Material = Enum.Material.SmoothPlastic,
    })
    local stormOffset = CFrame.new(stormRadius, stormY, 0)

    -- Layered transparent disc rings
    local ringSpecs = {
        { diameter = 8.2, color = Color3.fromRGB(190, 168, 128), transparency = 0.35, dy = 0 },
        { diameter = 11, color = Color3.fromRGB(218, 198, 160), transparency = 0.55, dy = 0.01 },
        { diameter = 14, color = Color3.fromRGB(170, 195, 225), transparency = 0.75, dy = 0.02 },
    }
    for _, spec in ipairs(ringSpecs) do
        local ring = MakePart({
            Shape = Enum.PartType.Cylinder,
            Size = Vector3.new(0.05, spec.diameter, spec.diameter),
            Color = spec.color,
            Transparency = spec.transparency,
            Material = Enum.Material.SmoothPlastic,
        })
        table.insert(staticParts, { part = ring, offset = CFrame.new(0, spec.dy, 0) * CFrame.Angles(0, 0, math.rad(90)) })
    end

    -- Orbiting rocks on an elliptical path
    local rocks = {}
    for index = 1, 9 do
        local size = rng:NextNumber(0.15, 0.38)
        local rock = MakePart({
            Shape = index % 2 == 0 and Enum.PartType.Ball or Enum.PartType.Block,
            Size = Vector3.new(size, size, size),
            Color = Color3.fromRGB(rng:NextInteger(120, 170), rng:NextInteger(110, 150), rng:NextInteger(95, 130)),
            Material = Enum.Material.Slate,
        })
        table.insert(rocks, {
            part = rock,
            phase = (index / 9) * math.pi * 2,
            speed = rng:NextNumber(0.25, 0.6),
            a = rng:NextNumber(8.2, 9),
            b = rng:NextNumber(4.8, 5.5),
            y = rng:NextNumber(-0.3, 0.3),
        })
    end

    -- Progress bar
    local track = New("Frame", {
        Position = UDim2.fromOffset(20, 310),
        Size = UDim2.new(1, -40, 0, 28),
        BackgroundColor3 = Color3.fromRGB(6, 12, 30),
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = card,
    })
    AddCorner(track, 14)
    AddStroke(track, Theme.Accent, 1.5, 0.05)

    local fill = New("Frame", {
        Size = UDim2.fromScale(0.01, 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    AddCorner(fill, 14)
    local fillGradient = AddGradient(fill, ColorSequence.new({
        ColorSequenceKeypoint.new(0, Theme.AccentDeep),
        ColorSequenceKeypoint.new(0.5, Theme.AccentPurple),
        ColorSequenceKeypoint.new(1, Theme.Accent),
    }), 0)

    local percentLabel = New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "1%",
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = track,
    }, { New("UIPadding", { PaddingRight = UDim.new(0, 12) }) })

    local loadingLabel = New("TextLabel", {
        Position = UDim2.fromOffset(0, 356),
        Size = UDim2.new(1, 0, 0, 50),
        BackgroundTransparency = 1,
        Text = "LOADING",
        TextColor3 = Color3.fromRGB(210, 245, 255),
        Font = Enum.Font.Michroma,
        TextSize = 26,
        Parent = card,
    })
    New("UIStroke", {
        Color = Theme.Accent,
        Thickness = 1.5,
        Transparency = 0.55,
        Parent = loadingLabel,
    })

    -- Animation loop: planet spin, ring and rock orbits
    local alive = true
    local tiltCFrame = CFrame.Angles(0, 0, math.rad(-16))

    task.spawn(function()
        local t = 0
        while alive and loader.Parent do
            local dt = RunService.RenderStepped:Wait()
            t += dt

            local spinCFrame = tiltCFrame * CFrame.Angles(0, t * 0.5, 0)
            planet.CFrame = spinCFrame
            storm.CFrame = spinCFrame * stormOffset

            for _, item in ipairs(staticParts) do
                item.part.CFrame = tiltCFrame * item.offset
            end

            for _, rock in ipairs(rocks) do
                local angle = rock.phase + t * rock.speed
                local position = Vector3.new(
                    rock.a * math.cos(angle),
                    rock.y + 0.4 * math.sin(angle * 2),
                    rock.b * math.sin(angle)
                )
                rock.part.CFrame = tiltCFrame * CFrame.new(position) * CFrame.Angles(t * rock.speed * 3, t, 0)
            end

            fillGradient.Offset = Vector2.new(math.sin(t) * 0.25, 0)
        end
    end)

    -- Loading sequence: random duration between 5 and 10 seconds
    task.spawn(function()
        local duration = rng:NextNumber(5, 10)
        local startTime = os.clock()
        local alpha = 0

        while alpha < 1 and loader.Parent do
            alpha = math.clamp((os.clock() - startTime) / duration, 0, 1)
            -- Monotonic warp so the bar speeds up and slows down naturally
            local warped = math.clamp(alpha + math.sin(alpha * math.pi * 4) * 0.04, 0, 1)
            fill.Size = UDim2.fromScale(math.max(warped, 0.01), 1)
            percentLabel.Text = tostring(math.clamp(math.floor(warped * 100 + 0.5), 1, 100)) .. "%"
            RunService.RenderStepped:Wait()
        end

        if not loader.Parent then
            alive = false
            return
        end

        fill.Size = UDim2.fromScale(1, 1)
        percentLabel.Text = "100%"
        task.wait(0.4)

        local fade = Tween(loader, { GroupTransparency = 1 }, 0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        fade.Completed:Wait()
        alive = false
        loader:Destroy()
        onFinished()
    end)

    return loader
end

--------------------------------------------------------------------------------
-- LIBRARY OBJECTS
--------------------------------------------------------------------------------

local Library = {}
Library.__index = Library
Library.Version = "v1.0"

local Window = {}
Window.__index = Window

local Tab = {}
Tab.__index = Tab

--------------------------------------------------------------------------------
-- TAB: ELEMENT FACTORY HELPERS
--------------------------------------------------------------------------------

local function NextOrder(tab)
    tab._order += 1
    return tab._order
end

local function CreateElementFrame(tab, height)
    local frame = New("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        LayoutOrder = NextOrder(tab),
        Parent = tab.Page,
    })
    AddCorner(frame, 8)
    local stroke = AddStroke(frame, Theme.Accent, 1, 0.55)
    return frame, stroke
end

function Tab:CreateLabel(text)
    local frame = CreateElementFrame(self, 34)
    local label = New("TextLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = tostring(text),
        TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = frame,
    }, { New("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })

    return {
        SetText = function(_, newText)
            label.Text = tostring(newText)
        end,
    }
end

function Tab:CreateButton(text, callback)
    local button = New("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = tostring(text),
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        LayoutOrder = NextOrder(self),
        Parent = self.Page,
    })
    AddCorner(button, 8)
    local stroke = AddStroke(button, Theme.Accent, 1, 0.55)
    AddGradient(button, ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 210, 255)), 90)

    button.MouseEnter:Connect(function()
        Tween(button, { BackgroundColor3 = Theme.PanelHover, BackgroundTransparency = 0.2 }, 0.2)
        Tween(stroke, { Transparency = 0.05 }, 0.2)
    end)
    button.MouseLeave:Connect(function()
        Tween(button, { BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.35 }, 0.2)
        Tween(stroke, { Transparency = 0.55 }, 0.2)
    end)
    button.MouseButton1Click:Connect(function()
        button.BackgroundColor3 = Theme.Accent
        Tween(button, { BackgroundColor3 = Theme.PanelHover }, 0.2)
        SafeCall(callback)
    end)

    return {
        SetText = function(_, newText)
            button.Text = tostring(newText)
        end,
    }
end

function Tab:CreateToggle(text, default, callback)
    local state = default == true
    local frame, stroke = CreateElementFrame(self, 40)

    New("TextLabel", {
        Size = UDim2.new(1, -70, 1, 0),
        BackgroundTransparency = 1,
        Text = tostring(text),
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = frame,
    }, { New("UIPadding", { PaddingLeft = UDim.new(0, 12) }) })

    local trackFrame = New("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(40, 20),
        BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff,
        BorderSizePixel = 0,
        Parent = frame,
    })
    AddCorner(trackFrame, 10)
    AddStroke(trackFrame, Theme.Accent, 1, 0.5)

    local knob = New("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = state and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = trackFrame,
    })
    AddCorner(knob, 7)

    local hit = New("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Parent = frame,
    })

    local function render(animated)
        local duration = animated and 0.2 or 0
        Tween(trackFrame, { BackgroundColor3 = state and Theme.Accent or Theme.ToggleOff }, duration)
        Tween(knob, { Position = state and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, duration)
    end

    hit.MouseEnter:Connect(function()
        Tween(frame, { BackgroundColor3 = Theme.PanelHover }, 0.2)
        Tween(stroke, { Transparency = 0.1 }, 0.2)
    end)
    hit.MouseLeave:Connect(function()
        Tween(frame, { BackgroundColor3 = Theme.Panel }, 0.2)
        Tween(stroke, { Transparency = 0.55 }, 0.2)
    end)
    hit.MouseButton1Click:Connect(function()
        state = not state
        render(true)
        SafeCall(callback, state)
    end)

    return {
        Set = function(_, value)
            state = value == true
            render(true)
            SafeCall(callback, state)
        end,
        Get = function()
            return state
        end,
    }
end

function Tab:CreateSlider(text, min, max, default, callback)
    min = tonumber(min) or 0
    max = tonumber(max) or 100
    if max <= min then
        max = min + 1
    end
    local value = math.clamp(math.floor((tonumber(default) or min) + 0.5), min, max)

    local frame, stroke = CreateElementFrame(self, 58)

    New("TextLabel", {
        Position = UDim2.fromOffset(12, 6),
        Size = UDim2.new(1, -90, 0, 22),
        BackgroundTransparency = 1,
        Text = tostring(text),
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamMedium,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        Parent = frame,
    })

    local valueLabel = New("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 6),
        Size = UDim2.fromOffset(70, 22),
        BackgroundTransparency = 1,
        Text = tostring(value),
        TextColor3 = Theme.Accent,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = frame,
    })

    local track = New("Frame", {
        Position = UDim2.new(0, 12, 0, 39),
        Size = UDim2.new(1, -24, 0, 6),
        BackgroundColor3 = Theme.ToggleOff,
        BorderSizePixel = 0,
        Parent = frame,
    })
    AddCorner(track, 3)

    local function toAlpha(v)
        return (v - min) / (max - min)
    end

    local fill = New("Frame", {
        Size = UDim2.fromScale(toAlpha(value), 1),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    AddCorner(fill, 3)
    AddGradient(fill, ColorSequence.new(Theme.AccentDeep, Theme.Accent), 0)

    local knob = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(toAlpha(value), 0.5),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = track,
    })
    AddCorner(knob, 7)
    AddStroke(knob, Theme.Accent, 2, 0)

    local hit = New("TextButton", {
        Position = UDim2.fromOffset(0, 28),
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Parent = frame,
    })

    local function setValue(newValue, fire)
        newValue = math.clamp(math.floor(newValue + 0.5), min, max)
        if newValue == value and fire ~= "force" then
            return
        end
        value = newValue
        valueLabel.Text = tostring(value)
        Tween(fill, { Size = UDim2.fromScale(toAlpha(value), 1) }, 0.08)
        Tween(knob, { Position = UDim2.fromScale(toAlpha(value), 0.5) }, 0.08)
        if fire then
            SafeCall(callback, value)
        end
    end

    local function updateFromX(x)
        local alpha = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        setValue(min + (max - min) * alpha, true)
    end

    local dragging = false

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromX(input.Position.X)
        end
    end)
    hit.MouseEnter:Connect(function()
        Tween(stroke, { Transparency = 0.1 }, 0.2)
    end)
    hit.MouseLeave:Connect(function()
        Tween(stroke, { Transparency = 0.55 }, 0.2)
    end)

    table.insert(self._window._connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromX(input.Position.X)
        end
    end))
    table.insert(self._window._connections, UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    return {
        Set = function(_, newValue)
            setValue(tonumber(newValue) or value, true)
        end,
        Get = function()
            return value
        end,
    }
end

function Tab:_setActive(state)
    self.Active = state
    self.Page.Visible = state
    Tween(self.Button, {
        BackgroundTransparency = state and 0.72 or 1,
        TextColor3 = state and Theme.Accent or Theme.SubText,
    }, 0.2)
    Tween(self.Indicator, { BackgroundTransparency = state and 0 or 1 }, 0.2)
end

--------------------------------------------------------------------------------
-- WINDOW METHODS
--------------------------------------------------------------------------------

function Window:SelectTab(tab)
    if self.ActiveTab == tab then
        return
    end
    if self.ActiveTab then
        self.ActiveTab:_setActive(false)
    end
    self.ActiveTab = tab
    tab:_setActive(true)
end

function Window:CreateTab(name)
    name = tostring(name or "Tab")

    local tab = setmetatable({
        Name = name,
        Active = false,
        _order = 0,
        _window = self,
    }, Tab)

    tab.Button = New("TextButton", {
        Name = name,
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Text = string.upper(name),
        TextColor3 = Theme.SubText,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        LayoutOrder = #self.Tabs + 1,
        Parent = self._tabList,
    })

    tab.Indicator = New("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        Size = UDim2.new(0, 3, 0.6, 0),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = tab.Button,
    })
    AddCorner(tab.Indicator, 2)

    tab.Page = New("ScrollingFrame", {
        Name = name .. "Page",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        Visible = false,
        ZIndex = 5,
        Parent = self._content,
    }, {
        New("UIListLayout", {
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
        New("UIPadding", {
            PaddingTop = UDim.new(0, 12),
            PaddingBottom = UDim.new(0, 12),
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 14),
        }),
    })

    tab.Button.MouseEnter:Connect(function()
        if not tab.Active then
            Tween(tab.Button, { TextColor3 = Theme.Text, BackgroundTransparency = 0.88 }, 0.2)
        end
    end)
    tab.Button.MouseLeave:Connect(function()
        if not tab.Active then
            Tween(tab.Button, { TextColor3 = Theme.SubText, BackgroundTransparency = 1 }, 0.2)
        end
    end)
    tab.Button.MouseButton1Click:Connect(function()
        self:SelectTab(tab)
    end)

    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then
        self:SelectTab(tab)
    end

    return tab
end

function Window:SetBackgroundTransparency(value)
    value = math.clamp(tonumber(value) or 0.5, 0, 0.95)
    Tween(self.Main, { BackgroundTransparency = value }, 0.2)
end

function Window:Toggle()
    if self.Loaded and self.Main then
        self.Main.Visible = not self.Main.Visible
    end
end

function Window:Destroy()
    for _, connection in ipairs(self._connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    self._connections = {}
    if self.Gui then
        self.Gui:Destroy()
    end
end

--------------------------------------------------------------------------------
-- LIBRARY: CREATE WINDOW
--------------------------------------------------------------------------------

function Library:CreateWindow(title)
    title = tostring(title or "Manes Hub")

    RemoveExisting()
    local gui = CreateScreenGui()
    local connections = {}

    local main = New("CanvasGroup", {
        Name = "Main",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT),
        BackgroundColor3 = Theme.Background,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        Visible = false,
        Active = true,
        Parent = gui,
    })
    AddCorner(main, 12)
    local mainStroke = AddStroke(main, Theme.Accent, 1.5, 0)
    local mainStrokeGradient = AddGradient(mainStroke, NeonSequence, 45)

    local window = setmetatable({
        Gui = gui,
        Main = main,
        Tabs = {},
        ActiveTab = nil,
        Loaded = false,
        _connections = connections,
    }, Window)

    -- Top bar
    local topbar = New("Frame", {
        Name = "Topbar",
        Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.6,
        BorderSizePixel = 0,
        Parent = main,
    })
    New("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Parent = topbar,
    })

    local titleHolder = New("Frame", {
        Size = UDim2.new(0, 320, 1, 0),
        BackgroundTransparency = 1,
        Parent = topbar,
    }, {
        New("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 8),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
        New("UIPadding", { PaddingLeft = UDim.new(0, 16) }),
    })
    New("TextLabel", {
        AutomaticSize = Enum.AutomaticSize.XY,
        BackgroundTransparency = 1,
        Text = string.upper(title),
        TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        LayoutOrder = 1,
        Parent = titleHolder,
    })
    New("TextLabel", {
        AutomaticSize = Enum.AutomaticSize.XY,
        BackgroundTransparency = 1,
        Text = Library.Version,
        TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        LayoutOrder = 2,
        Parent = titleHolder,
    })

    local controls = New("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -8, 0, 0),
        Size = UDim2.new(0, 70, 1, 0),
        BackgroundTransparency = 1,
        Parent = topbar,
    }, {
        New("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
    })

    local function ControlButton(text, order, hoverColor)
        local btn = New("TextButton", {
            Size = UDim2.fromOffset(28, 28),
            BackgroundColor3 = Theme.Panel,
            BackgroundTransparency = 0.4,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = text,
            TextColor3 = Theme.Text,
            Font = Enum.Font.GothamBold,
            TextSize = 15,
            LayoutOrder = order,
            Parent = controls,
        })
        AddCorner(btn, 8)
        AddStroke(btn, Theme.Accent, 1, 0.5)
        btn.MouseEnter:Connect(function()
            Tween(btn, { BackgroundColor3 = hoverColor, BackgroundTransparency = 0.1 }, 0.2)
        end)
        btn.MouseLeave:Connect(function()
            Tween(btn, { BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.4 }, 0.2)
        end)
        return btn
    end

    local minimizeButton = ControlButton("-", 1, Theme.PanelHover)
    local closeButton = ControlButton("X", 2, Theme.Danger)

    -- Body
    local body = New("Frame", {
        Name = "Body",
        Position = UDim2.fromOffset(0, TOPBAR_HEIGHT + 1),
        Size = UDim2.new(1, 0, 1, -(TOPBAR_HEIGHT + 1)),
        BackgroundTransparency = 1,
        Parent = main,
    })

    -- Vertical left sidebar
    local sidebar = New("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.6,
        BorderSizePixel = 0,
        Parent = body,
    })
    New("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Parent = sidebar,
    })
    local tabList = New("Frame", {
        Size = UDim2.new(1, -1, 1, 0),
        BackgroundTransparency = 1,
        Parent = sidebar,
    }, {
        New("UIListLayout", {
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
        }),
        New("UIPadding", { PaddingTop = UDim.new(0, 10) }),
    })

    -- Large main right panel
    local content = New("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(SIDEBAR_WIDTH + 8, 8),
        Size = UDim2.new(1, -(SIDEBAR_WIDTH + 16), 1, -16),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.65,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = body,
    })
    AddCorner(content, 10)
    local contentStroke = AddStroke(content, Theme.Accent, 1, 0.2)
    AddGradient(contentStroke, NeonSequence, -45)

    BuildSaturnBackdrop(content)

    window._tabList = tabList
    window._content = content

    -- Dragging (top bar and sidebar act as the drag handles)
    local dragging = false
    local dragStart, startPosition

    local function beginDrag(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPosition = main.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end

    topbar.InputBegan:Connect(beginDrag)
    sidebar.InputBegan:Connect(beginDrag)

    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            Tween(main, {
                Position = UDim2.new(
                    startPosition.X.Scale, startPosition.X.Offset + delta.X,
                    startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
                ),
            }, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        end
    end))

    -- Minimize and close
    local minimized = false
    minimizeButton.MouseButton1Click:Connect(function()
        minimized = not minimized
        if minimized then
            local tween = Tween(main, { Size = UDim2.fromOffset(WINDOW_WIDTH, TOPBAR_HEIGHT + 1) }, 0.25, Enum.EasingStyle.Quint)
            tween.Completed:Connect(function()
                if minimized then
                    body.Visible = false
                end
            end)
        else
            body.Visible = true
            Tween(main, { Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT) }, 0.25, Enum.EasingStyle.Quint)
        end
    end)

    closeButton.MouseButton1Click:Connect(function()
        local tween = Tween(main, { GroupTransparency = 1 }, 0.25, Enum.EasingStyle.Quint)
        tween.Completed:Connect(function()
            window:Destroy()
        end)
    end)

    -- Show / hide keybind
    table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then
            window:Toggle()
        end
    end))

    -- Animated neon border
    task.spawn(function()
        local rotation = 0
        while main.Parent do
            rotation = (rotation + RunService.Heartbeat:Wait() * 40) % 360
            mainStrokeGradient.Rotation = rotation
        end
    end)

    -- Intro sequence, then reveal the dashboard
    BuildLoader(gui, function()
        if not main.Parent then
            return
        end
        window.Loaded = true
        main.Visible = true
        Tween(main, { GroupTransparency = 0 }, 0.4, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    end)

    return window
end

--------------------------------------------------------------------------------
-- EXAMPLE USAGE
-- Set RUN_EXAMPLE to false when you paste your own window and tab code.
--------------------------------------------------------------------------------

local RUN_EXAMPLE = true

if RUN_EXAMPLE then
    local window = Library:CreateWindow("Manes Hub")

    local overview = window:CreateTab("Overview")
    overview:CreateLabel("Welcome to Manes Hub. Press RightShift to hide or show this window.")
    overview:CreateButton("Print Status", function()
        print("[ManesHub] Interface is running.")
    end)

    local scripts = window:CreateTab("Scripts")
    scripts:CreateButton("Run Demo Action A", function()
        print("[ManesHub] Demo action A executed.")
    end)
    scripts:CreateToggle("Demo Toggle", false, function(state)
        print("[ManesHub] Demo toggle state:", state)
    end)
    scripts:CreateSlider("Demo Slider", 0, 100, 30, function(value)
        print("[ManesHub] Demo slider value:", value)
    end)

    local settings = window:CreateTab("Settings")
    settings:CreateSlider("Window Transparency (percent)", 0, 90, 50, function(value)
        window:SetBackgroundTransparency(value / 100)
    end)
    settings:CreateButton("Destroy Interface", function()
        window:Destroy()
    end)

    local inventory = window:CreateTab("Inventory")
    inventory:CreateLabel("Inventory is empty.")
    inventory:CreateButton("Refresh Inventory", function()
        print("[ManesHub] Inventory refreshed.")
    end)
end

return Library
