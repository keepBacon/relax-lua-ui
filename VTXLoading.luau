-- VTX Loading | standalone client-side visual overlay
-- V2: transparent backdrop, angular neon gradients, five palettes, embedded logo.
-- No external image downloads or RenderStepped loops.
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

-- Rounded, built-in Nunito family; no external font download.
local function text(parentInstance, value, size, y, height, color, weight)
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
        TextStrokeTransparency = 0.92,
        FontFace = Font.fromName("Nunito", weight or Enum.FontWeight.Regular),
        ZIndex = 8,
        Active = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
end

-- Each run samples a single palette; the original logo stays silver.
local C = Color3.fromRGB
local palettes = {
    {Name = "Amethyst", Dark = C(101, 64, 211), Mid = C(156, 112, 248), Light = C(213, 180, 255)},
    {Name = "Electric", Dark = C(32, 92, 210), Mid = C(68, 157, 255), Light = C(169, 221, 255)},
    {Name = "Jade", Dark = C(10, 145, 122), Mid = C(37, 222, 176), Light = C(169, 255, 220)},
    {Name = "Rose", Dark = C(192, 44, 95), Mid = C(250, 83, 145), Light = C(255, 186, 215)},
    {Name = "Amber", Dark = C(183, 102, 20), Mid = C(255, 177, 65), Light = C(255, 231, 161)},
}
local theme = palettes[Random.new():NextInteger(1, #palettes)]
for _, candidate in ipairs(palettes) do
    if options.Theme == candidate.Name then
        theme = candidate
        break
    end
end
local editableImages = {}
local white = Color3.new(1, 1, 1)
local darkTrack = C(21, 20, 29):Lerp(theme.Dark, 0.20)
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
local middle = UDim2.fromScale(0.5, 0.5)
local ringSize = UDim2.fromOffset(184, 184)

-- RGBA image backend: official EditableImage first; optional local PNG assets
-- when the client provides a local custom-asset API.
local AssetService = game:GetService("AssetService")
local nativeSupported = nil
local customAsset = getcustomasset or getsynasset
local canCustom = type(customAsset) == "function" and type(writefile) == "function"

local function be32(n)
    return string.char(bit32.extract(n,24,8), bit32.extract(n,16,8), bit32.extract(n,8,8), bit32.extract(n,0,8))
end
local crcTable = nil
local function crc32(s)
    if not crcTable then
        crcTable = {}
        for i = 0, 255 do
            local v = i
            for _ = 1, 8 do
                v = bit32.bxor(bit32.rshift(v, 1), bit32.band(v, 1) ~= 0 and 0xEDB88320 or 0)
            end
            crcTable[i] = v
        end
    end
    local v = 0xFFFFFFFF
    for i = 1, #s do
        v = bit32.bxor(bit32.rshift(v, 8), crcTable[bit32.band(bit32.bxor(v, string.byte(s, i)), 255)])
    end
    return bit32.bxor(v, 0xFFFFFFFF)
end
local function chunk(kind, data)
    local combined = kind .. data
    return be32(#data) .. combined .. be32(crc32(combined))
end
local function encodePng(pixels, w, h)
    local rows = table.create(h)
    for y = 0, h - 1 do
        rows[y + 1] = "\0" .. buffer.readstring(pixels, y * w * 4, w * 4)
    end
    local data = table.concat(rows)
    local parts = { string.char(0x78, 0x01) }
    for i = 1, #data, 65535 do
        local n = math.min(65535, #data - i + 1)
        local inverse = 65535 - n
        table.insert(parts, string.char(i + n > #data and 1 or 0, n % 256, math.floor(n / 256), inverse % 256, math.floor(inverse / 256)))
        table.insert(parts, string.sub(data, i, i + n - 1))
    end
    local a, b = 1, 0
    for i = 1, #data do
        a = (a + string.byte(data, i)) % 65521
        b = (b + a) % 65521
    end
    table.insert(parts, be32(b * 65536 + a))
    return string.char(137,80,78,71,13,10,26,10)
        .. chunk("IHDR", be32(w) .. be32(h) .. string.char(8,6,0,0,0))
        .. chunk("IDAT", table.concat(parts))
        .. chunk("IEND", "")
end
local function imageLabel(parentInstance, size, pos, z)
    return new("ImageLabel", parentInstance, {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = pos,
        Size = size,
        BackgroundTransparency = 1,
        ImageColor3 = white,
        ImageTransparency = 0,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = z,
        Active = false,
    })
end
local function texture(parentInstance, size, pos, z, pixels, w, h, key)
    local image = imageLabel(parentInstance, size, pos, z)
    if nativeSupported ~= false then
        local editable
        local ok = pcall(function()
            local dims = Vector2.new(w, h)
            editable = AssetService:CreateEditableImage({Size = dims})
            assert(editable, "EditableImage allocation failed")
            editable:WritePixelsBuffer(Vector2.zero, dims, pixels)
            image.ImageContent = Content.fromObject(editable)
        end)
        if ok then
            nativeSupported = true
            table.insert(editableImages, editable)
            return image
        end
        if editable then pcall(function() editable:Destroy() end) end
        if nativeSupported == nil then nativeSupported = false end
    end
    if canCustom then
        local ok = pcall(function()
            local path = "VTXLoader_v2_" .. key .. ".png"
            if type(isfile) ~= "function" or not isfile(path) then
                writefile(path, encodePng(pixels, w, h))
            end
            image.Image = customAsset(path)
            assert(image.Image ~= "", "Custom asset unavailable")
        end)
        if ok then return image end
    end
    image:Destroy()
    return nil
end

-- Bake a true angular color gradient and antialiased radial glow into one
-- texture per arc. Only the ImageLabel Rotation is animated afterwards.
local function arcColor(t)
    if t < 0.56 then
        return theme.Dark:Lerp(theme.Mid, t / 0.56)
    end
    return theme.Mid:Lerp(theme.Light, (t - 0.56) / 0.44)
end
local function makeArc(radius, thickness, degrees, innerArc)
    local n = 224
    local k = n / 184
    local r = radius * k
    local half = thickness * k / 2
    local span = math.rad(degrees)
    local start = math.rad(100)
    local pixels = buffer.create(n * n * 4)
    local glow = options.LowEffects ~= true and (innerArc and 0.11 or 0.29) or 0
    local sigma = (innerArc and 2.2 or 4.4) * k
    for y = 0, n - 1 do
        local dy = y + 0.5 - n / 2
        for x = 0, n - 1 do
            local dx = x + 0.5 - n / 2
            local distance = math.abs(math.sqrt(dx * dx + dy * dy) - r)
            if distance < half + sigma * 3.2 then
                local theta = (math.atan2(dy, dx) - start) % (2 * math.pi)
                local u = math.clamp(theta / span, 0, 1)
                local angularDistance = theta <= span and math.min(theta, span - theta) or -math.min(theta - span, 2 * math.pi - theta)
                local edge = angularDistance * r
                local sdf = edge >= 0 and distance or math.sqrt(distance * distance + edge * edge)
                local core = math.clamp(half + 0.65 - sdf, 0, 1)
                local halo = glow * math.exp(-0.5 * (math.max(0, sdf - half) / sigma)^2)
                local alpha = core * (innerArc and 0.86 or 0.98) + halo * (1 - core)
                if alpha > 0.003 then
                    if theta > span and theta > (2 * math.pi + span) / 2 then u = 0 end
                    local tint = arcColor(u)
                    if innerArc then tint = tint:Lerp(theme.Dark, 0.32) end
                    local highlight = math.clamp(1 - distance / math.max(half, 1), 0, 1) * core * (innerArc and 0.07 or 0.22)
                    tint = tint:Lerp(white, highlight)
                    local i = (y * n + x) * 4
                    buffer.writeu8(pixels, i, math.floor(tint.R * 255 + 0.5))
                    buffer.writeu8(pixels, i+1, math.floor(tint.G * 255 + 0.5))
                    buffer.writeu8(pixels, i+2, math.floor(tint.B * 255 + 0.5))
                    buffer.writeu8(pixels, i+3, math.floor(math.clamp(alpha,0,1)*255+0.5))
                end
            end
        end
    end
    return pixels, n
end

-- The stationary track is a true circular outline, independent of both arcs.
local trackCircle = frame(group, UDim2.fromOffset(148,148), center, 1)
round(trackCircle)
new("UIStroke", trackCircle, {
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    Color = theme.Dark:Lerp(C(130,130,145), 0.40),
    Thickness = 1,
    Transparency = 0.66,
})

-- Native geometry fallback preserves angular gradients on restricted clients.
local function segmentArc(parentInstance, radius, thickness, degrees, innerArc)
    local count = innerArc and 40 or 48
    local step = math.rad(degrees) / count
    local length = 2 * radius * math.sin(step / 2) + 0.7
    for i = 0, count - 1 do
        local t = (i + 0.5) / count
        local a = math.rad(100) + (i + 0.5) * step
        local part = frame(parentInstance, UDim2.fromOffset(length, thickness), UDim2.new(0.5, math.cos(a)*radius, 0.5, math.sin(a)*radius), 2)
        part.Rotation = math.deg(a) + 90
        part.BackgroundColor3 = arcColor(t)
        part.BackgroundTransparency = innerArc and 0.20 or 0.02
        round(part)
    end
end
local function arc(parentInstance, radius, thickness, degrees, innerArc)
    local f = frame(parentInstance, ringSize, center, innerArc and 4 or 3)
    local pixels, n = makeArc(radius, thickness, degrees, innerArc)
    local key = theme.Name .. (innerArc and "_inner" or "_outer") .. (options.LowEffects == true and "_low" or "_full")
    if not texture(f, ringSize, middle, 2, pixels, n, n, key) then
        segmentArc(f, radius, thickness, degrees, innerArc)
    end
    return f
end
local outer = arc(group, 74, 2.7, 180, false)
local inner = arc(group, 61, 1.45, 154, true)
outer.Rotation = 0
inner.Rotation = -12

-- The exact supplied logo is cropped and resized to 160x128 with alpha,
-- then packed as a 256-color RGBA palette + indices, compressed with Zstd.
local LOGO_PACK = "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"
local logo
if type(options.LogoAsset) == "string" and options.LogoAsset ~= "" then
    logo = imageLabel(group, UDim2.fromOffset(87,70), center, 8)
    logo.Image = options.LogoAsset
else
    local ok, pixels = pcall(function()
        local encoding = game:GetService("EncodingService")
        local packed = encoding:Base64Decode(buffer.fromstring(LOGO_PACK))
        assert(encoding:GetDecompressedBufferSize(packed, Enum.CompressionAlgorithm.Zstd) == 21504, "Unexpected logo size")
        local decoded = encoding:DecompressBuffer(packed, Enum.CompressionAlgorithm.Zstd)
        assert(buffer.len(decoded) == 21504, "Invalid logo")
        local rgba = buffer.create(160 * 128 * 4)
        for i = 0, 160 * 128 - 1 do
            local paletteIndex = buffer.readu8(decoded, 1024 + i)
            buffer.writeu32(rgba, i*4, buffer.readu32(decoded, paletteIndex*4))
        end
        return rgba
    end)
    if ok then
        logo = texture(group, UDim2.fromOffset(87,70), center, 8, pixels, 160, 128, "logo")
    end
end
local logoProperty = "ImageTransparency"
if not logo then
    warn("[VTXLoading] Image backend unavailable; using text fallback. Pass LogoAsset for a Roblox asset ID.")
    logo = text(group, "VTX", 34, 91, 54, C(241,238,247), Enum.FontWeight.Bold)
    logoProperty = "TextTransparency"
end

local title = text(group, "Initializing", 20, 202, 32, Color3.fromRGB(238, 235, 245), Enum.FontWeight.SemiBold)
local status = text(group, "Loading modules...", 14, 267, 28, Color3.fromRGB(195, 191, 207), Enum.FontWeight.Regular)

local track = new("Frame", group, {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0, 242),
    Size = UDim2.fromOffset(330, 4),
    BackgroundColor3 = darkTrack,
    BackgroundTransparency = 0.30,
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
        ColorSequenceKeypoint.new(0, theme.Dark),
        ColorSequenceKeypoint.new(0.42, theme.Mid),
        ColorSequenceKeypoint.new(0.78, theme.Mid:Lerp(theme.Light, 0.62)),
        ColorSequenceKeypoint.new(1, theme.Light),
    }),
})

-- One moving gradient across the full filled length; soft highlight below
-- the main track follows the same true progress, not an independent animation.
local glowTrack = frame(group, UDim2.fromOffset(330, 10), UDim2.new(0.5,0,0,242), 4)
local barGlow = new("Frame", glowTrack, {
    Size = UDim2.new(0,0,1,0),
    BackgroundColor3 = white,
    BackgroundTransparency = options.LowEffects == true and 1 or 0.89,
    BorderSizePixel = 0,
    ZIndex = 4,
    Active = false,
})
round(barGlow)
new("UIGradient", barGlow, {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,theme.Dark),
        ColorSequenceKeypoint.new(0.5,theme.Mid),
        ColorSequenceKeypoint.new(1,theme.Light),
    }),
})
local glowTween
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
    release(glowTween)
    release(fadeTween)
    for _, image in ipairs(editableImages) do
        pcall(function() image:Destroy() end)
    end
    table.clear(editableImages)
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
    loop(logo, 1.35, { [logoProperty] = 0.12 }, true)
end
fadeTween = play(group, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 })

local loader = { Theme = theme.Name }
function loader:SetProgress(value, message)
    if not alive or finishing then return end
    if type(value) ~= "number" or value ~= value then return end
    progress = math.max(progress, math.clamp(value, 0, 1))
    if message ~= nil then status.Text = tostring(message) end
    release(progressTween)
    release(glowTween)
    local info = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local goals = { Size = UDim2.new(progress, 0, 1, 0) }
    progressTween = play(fill, info, goals)
    if options.LowEffects ~= true then
        glowTween = play(barGlow, info, goals)
    end
end

function loader:Finish(message)
    if not alive or finishing then return end
    self:SetProgress(1, message or "Ready.")
    finishing = true
    title.Text = "Ready"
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
