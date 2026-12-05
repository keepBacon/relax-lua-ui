-- VTX Loading | standalone client-side visual overlay
-- No backdrop, external assets, RenderStepped loop or RelaxUI dependency.
-- Default: a short visual demo. Pass {Manual = true} for real progress.
-- API: loader:SetProgress(0..1, status), loader:Finish(status), loader:Destroy()
local options = ...
if type(options) ~= "table" then
    options = {}
end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
assert(player, "VTXLoading must run on the client")
local parent = options.Parent or player:WaitForChild("PlayerGui")
local name = "VTXLoadingOverlay"
local existing = parent:FindFirstChild(name)
if existing then
    existing:Destroy()
end

local function new(class, parentInstance, properties)
    local instance = Instance.new(class)
    for key, value in pairs(properties or {}) do
        instance[key] = value
    end
    instance.Parent = parentInstance
    return instance
end

local function frame(parentInstance, size, position, z)
    return new("Frame", parentInstance, {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = size,
        Position = position,
        AnchorPoint = Vector2.new(0.5, 0.5),
        ZIndex = z or 1,
        Active = false,
    })
end

local function round(parentInstance)
    return new("UICorner", parentInstance, {
        CornerRadius = UDim.new(0.5, 0),
    })
end

local function text(parentInstance, value, size, y, height, color, font)
    return new("TextLabel", parentInstance, {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0, y),
        Size = UDim2.new(1, -12, 0, height),
        Text = value,
        TextSize = size,
        TextColor3 = color,
        TextStrokeColor3 = Color3.fromRGB(12, 9, 20),
        TextStrokeTransparency = 0.7,
        Font = font,
        ZIndex = 8,
        Active = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
end

local violet = Color3.fromRGB(172, 133, 255)
local dimViolet = Color3.fromRGB(121, 92, 189)
local gui = new("ScreenGui", parent, {
    Name = name,
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 900,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local group = new("CanvasGroup", gui, {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(380, 304),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    GroupTransparency = 1,
    Active = false,
})
local scale = new("UIScale", group, { Scale = 1 })

local function resize()
    local size = gui.AbsoluteSize
    if size.X > 0 and size.Y > 0 then
        scale.Scale = math.clamp(math.min(size.X / 420, size.Y / 344), 0.25, 1.35)
    end
end
resize()
local resizeConnection = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)

local center = UDim2.new(0.5, 0, 0, 91)
local ringSize = UDim2.fromOffset(148, 148)

local function strokeCircle(parentInstance, diameter, position, color, thickness, transparency, cut, z)
    local circle = frame(parentInstance, UDim2.fromOffset(diameter, diameter), position, z)
    round(circle)
    local stroke = new("UIStroke", circle, {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Color = color,
        Thickness = thickness,
        Transparency = transparency,
    })
    if cut then
        new("UIGradient", stroke, {
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(cut, 0),
                NumberSequenceKeypoint.new(cut + 0.012, 1),
                NumberSequenceKeypoint.new(1, 1),
            }),
        })
    end
    return circle
end

-- A very subtle stationary circular track and two independently rotating arcs.
strokeCircle(group, 148, center, dimViolet, 1, 0.76, nil, 1)
local outer = frame(group, ringSize, center, 3)
outer.Rotation = 10
local middle = UDim2.fromScale(0.5, 0.5)
-- Soft glow simulated with two translucent strokes, not a screen blur.
if options.LowEffects ~= true then
    strokeCircle(outer, 148, middle, violet, 12, 0.96, 0.52, 1)
    strokeCircle(outer, 148, middle, violet, 7, 0.85, 0.52, 2)
end
strokeCircle(outer, 148, middle, violet, 2.6, 0.02, 0.52, 3)

local inner = frame(group, UDim2.fromOffset(122, 122), center, 4)
inner.Rotation = -24
strokeCircle(inner, 122, middle, dimViolet, 1.4, 0.20, 0.40, 1)

local logo = text(group, "V T X", 34, 91, 54, Color3.fromRGB(241, 238, 247), Enum.Font.GothamBold)
local title = text(group, "I N I T I A L I Z I N G", 14, 202, 30, Color3.fromRGB(190, 181, 210), Enum.Font.GothamMedium)
local status = text(group, "Loading modules...", 14, 267, 30, Color3.fromRGB(178, 171, 198), Enum.Font.Code)

local track = new("Frame", group, {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0, 242),
    Size = UDim2.fromOffset(330, 4),
    BackgroundColor3 = Color3.fromRGB(72, 63, 94),
    BackgroundTransparency = 0.48,
    BorderSizePixel = 0,
    ZIndex = 5,
    ClipsDescendants = true,
    Active = false,
})
round(track)
local fill = new("Frame", track, {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    ZIndex = 6,
    Active = false,
})
round(fill)
new("UIGradient", fill, {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(105, 73, 212)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 171, 255)),
    }),
})

local alive = true
local finishing = false
local progress = 0
local motions = {}
local progressTween
local fadeTween
local destroyConnection

local function play(target, info, goals)
    local tween = TweenService:Create(target, info, goals)
    tween:Play()
    return tween
end

local function release(tween)
    if tween then
        tween:Cancel()
        tween:Destroy()
    end
end

local function cleanup(destroyGui)
    if not alive then return end
    alive = false
    resizeConnection:Disconnect()
    if destroyConnection then
        destroyConnection:Disconnect()
    end
    for _, tween in ipairs(motions) do
        release(tween)
    end
    table.clear(motions)
    release(progressTween)
    release(fadeTween)
    progressTween = nil
    fadeTween = nil
    if destroyGui then
        gui:Destroy()
    end
end

destroyConnection = gui.Destroying:Connect(function()
    cleanup(false)
end)

local function loop(target, seconds, goals, reverses)
    local easing = reverses and Enum.EasingStyle.Sine or Enum.EasingStyle.Linear
    table.insert(motions, play(target, TweenInfo.new(seconds, easing, Enum.EasingDirection.InOut, -1, reverses == true), goals))
end

loop(outer, 1.85, { Rotation = outer.Rotation + 360 }, false)
loop(inner, 3.1, { Rotation = inner.Rotation - 360 }, false)
if options.LowEffects ~= true then
    loop(logo, 1.15, { TextTransparency = 0.22 }, true)
end
fadeTween = play(group, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 })

local loader = {}
function loader:SetProgress(value, message)
    if not alive or finishing then return end
    if type(value) ~= "number" or value ~= value then return end
    progress = math.max(progress, math.clamp(value, 0, 1))
    if message ~= nil then status.Text = tostring(message) end
    release(progressTween)
    progressTween = play(fill, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(progress, 0, 1, 0),
    })
end

function loader:Finish(message)
    if not alive or finishing then return end
    self:SetProgress(1, message or "Ready.")
    finishing = true
    title.Text = "R E A D Y"
    task.delay(0.36, function()
        if not alive then return end
        release(fadeTween)
        fadeTween = play(group, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            GroupTransparency = 1,
        })
        task.delay(0.34, function()
            cleanup(true)
        end)
    end)
end

function loader:Destroy()
    cleanup(true)
end

-- Demo mode only. The manual mode never invents progress or auto-closes.
if options.Manual ~= true then
    local duration = tonumber(options.Duration) or 4.5
    if duration ~= duration then duration = 4.5 end
    duration = math.clamp(duration, 1, 30)
    task.spawn(function()
        local phases = {
            {0.12, "Initializing VTX...", 0.18},
            {0.42, "Loading modules...", 0.32},
            {0.72, "Restoring configuration...", 0.24},
            {0.94, "Initializing RelaxUI...", 0.26},
        }
        for _, phase in ipairs(phases) do
            if not alive or finishing then return end
            loader:SetProgress(phase[1], phase[2])
            task.wait(duration * phase[3])
        end
        if alive and not finishing then
            loader:Finish()
        end
    end)
else
    loader:SetProgress(0, "Initializing VTX...")
end

return loader
