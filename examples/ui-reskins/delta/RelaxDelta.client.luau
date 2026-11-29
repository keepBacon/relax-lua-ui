--!nonstrict
-- Relax UI / Delta native prototype 0.4 — Studio diagnostics and functional local tools
-- Native Roblox client UI. Place this LocalScript in StarterPlayerScripts.
-- No executor, injection, remote code retrieval, or arbitrary code execution.
-- Original implementation; visual references: preview.html (V0.3), Volt, Better Delta UI, DeltaCustomizationModule.
-- User-provided references inform layout only. No third-party implementation code is embedded.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
assert(player, "RelaxDelta must run as a LocalScript")
local parent = player:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("RelaxDeltaPreview")
if old then old:Destroy() end

local T = {
    panel = Color3.fromHex("#101012"), side = Color3.fromHex("#131315"),
    tile = Color3.fromHex("#1A1A1D"), hover = Color3.fromHex("#222225"),
    active = Color3.fromHex("#29292D"), stroke = Color3.fromHex("#303035"),
    field = Color3.fromHex("#0B0B0D"), text = Color3.fromHex("#EFEFF1"),
    sub = Color3.fromHex("#AAAAB1"), muted = Color3.fromHex("#85858F"),
    header = Color3.fromHex("#151517"), strip = Color3.fromHex("#171719"),
    rule = Color3.fromHex("#252528"), focused = Color3.fromHex("#68686F"),
    accent = Color3.fromHex("#F2F2F3"), ink = Color3.fromHex("#0F0F11"),
    green = Color3.fromHex("#78DC96"), warn = Color3.fromHex("#F2C24F"),
    red = Color3.fromHex("#FF7070"),
}
local settings = { motion = true, status = true, font = 14, performance = true, captureLogs = true }
local alive, links = true, {}
local tweens = setmetatable({}, { __mode = "k" })
local V = { touch = UIS.TouchEnabled and not UIS.MouseEnabled } -- Visual controller state.
V.guiService = game:GetService("GuiService")
V.logService = game:GetService("LogService")
local Diagnostics = { frameCount=0, frameTime=0, fps=nil, frameMs=nil, memory=nil, ping=nil, elapsed=0, started=os.clock() }
Diagnostics.stats=game:GetService("Stats")
-- The diagnostic engine uses only supported client APIs and fixed, authored actions.
function Diagnostics.readOptional(fn)
    local ok,value=pcall(fn)
    if ok and type(value)=="number" and value==value and value>=0 and value<math.huge then return value end
    return nil
end
function Diagnostics.sample()
    Diagnostics.memory=Diagnostics.readOptional(function() return Diagnostics.stats:GetTotalMemoryUsageMb() end)
    Diagnostics.ping=Diagnostics.readOptional(function() return player:GetNetworkPing()*1000 end)
end
function Diagnostics.resetFrames()
    Diagnostics.frameCount=0; Diagnostics.frameTime=0; Diagnostics.elapsed=0
    Diagnostics.fps=nil; Diagnostics.frameMs=nil
end
function Diagnostics.format(value,pattern)
    if value==nil then return "N/A" end
    return string.format(pattern,value)
end
function Diagnostics.snapshot()
    return {fps=Diagnostics.fps,frameMs=Diagnostics.frameMs,memory=Diagnostics.memory,ping=Diagnostics.ping,
        uptime=math.max(0,os.clock()-Diagnostics.started)}
end
local function new(class, props, p)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    o.Parent = p
    return o
end
local function bind(signal, fn)
    local connection = signal:Connect(fn)
    table.insert(links, connection)
    return connection
end
local function cancel(o)
    local t = tweens[o]
    if t then
        tweens[o] = nil
        t:Cancel()
        t:Destroy()
    end
end
local function animate(o, duration, props)
    cancel(o)
    if not settings.motion or duration == 0 then
        for k,v in pairs(props) do o[k] = v end
        return
    end
    local t = TweenService:Create(o, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    tweens[o] = t
    t.Completed:Connect(function()
        if tweens[o] == t then
            tweens[o] = nil
            t:Destroy()
        end
    end)
    t:Play()
end
-- One lightweight native veil per transition instead of rewriting hundreds
-- of descendant alphas each frame. Text is always rendered by native controls.
function V.stopFade()
    local f=V.fadeState
    if not f then return end
    V.fadeState=nil
    if f.connection then f.connection:Disconnect() end
    f.tween:Cancel()
    f.tween:Destroy()
    f.veil:Destroy()
end
function V.fade(target, from, to, seconds, done)
    V.stopFade()
    if not settings.motion then if done then done() end; return end
    local veil=new("Frame",{Name="TransitionVeil",BackgroundColor3=T.panel,
        BackgroundTransparency=from,BorderSizePixel=0,Active=false,
        Interactable=false,Size=UDim2.fromScale(1,1),ZIndex=100},target)
    local radius=target:FindFirstChildOfClass("UICorner")
    if radius then new("UICorner",{CornerRadius=radius.CornerRadius},veil) end
    local tween=TweenService:Create(veil,TweenInfo.new(seconds,Enum.EasingStyle.Quint,
        Enum.EasingDirection.Out),{BackgroundTransparency=to})
    local f={veil=veil,tween=tween}
    V.fadeState=f
    f.connection=tween.Completed:Connect(function(playback)
        if V.fadeState~=f then return end
        V.stopFade()
        if playback==Enum.PlaybackState.Completed and done and alive then done() end
    end)
    tween:Play()
end
local function rect(o, x, y, w, h)
    o.Position = UDim2.fromOffset(math.round(x), math.round(y))
    o.Size = UDim2.fromOffset(math.max(0, math.round(w)), math.max(0, math.round(h)))
end
local function corner(o, r)
    new("UICorner", { CornerRadius = UDim.new(0, r or 7) }, o)
end
local function outline(o, color)
    return new("UIStroke", { Color = color or T.stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function frame(p, color, r)
    local o = new("Frame", { BackgroundColor3 = color or T.panel, BorderSizePixel = 0,
        BackgroundTransparency = color and 0 or 1 }, p)
    if r then corner(o, r) end
    return o
end
local function label(p, text, size, color, bold, mono)
    return new("TextLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Text = text or "",
        TextColor3 = color or T.text, TextSize = size or 13, TextScaled = false,
        Font = mono and Enum.Font.Code or (bold and Enum.Font.GothamBold or Enum.Font.GothamMedium),
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd }, p)
end
local function button(p, text, cb, primary)
    local base = primary and T.accent or T.tile
    local b = new("TextButton", { AutoButtonColor = false, BackgroundColor3 = base, BorderSizePixel = 0,
        Text = text, TextColor3 = primary and T.ink or T.text, Font = Enum.Font.GothamMedium,
        TextSize = 13, TextScaled = false }, p)
    corner(b, 7); outline(b)
    local function resting()
        return b:GetAttribute("Selected") and T.active or base
    end
    local hovered=false
    b.MouseEnter:Connect(function()
        hovered=true
        animate(b, .14, { BackgroundColor3 = primary and T.sub or T.hover })
    end)
    b.MouseLeave:Connect(function()
        hovered=false; animate(b, .14, { BackgroundColor3 = resting() })
    end)
    b.MouseButton1Down:Connect(function()
        animate(b,.08,{BackgroundColor3=primary and T.muted or T.active})
    end)
    b.MouseButton1Up:Connect(function()
        animate(b,.14,{BackgroundColor3=hovered and (primary and T.sub or T.hover) or resting()})
    end)
    if cb then b.Activated:Connect(cb) end
    return b
end
local function input(p, placeholder)
    local b = new("TextBox", { BackgroundColor3 = T.field, BorderSizePixel = 0, Text = "",
        PlaceholderText = placeholder or "", PlaceholderColor3 = T.muted,
        TextColor3 = T.text, TextSize = 13, TextScaled = false,
        Font = Enum.Font.GothamMedium, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left }, p)
    corner(b, 7); outline(b)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
    return b
end
local function scroll(p, direction)
    return new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0,
        CanvasSize = UDim2.new(), ScrollBarThickness = 4,
        ScrollBarImageColor3 = T.muted, ScrollingDirection = direction or Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.None, ClipsDescendants = true }, p)
end
local function list(p, gap)
    local l = new("UIListLayout", { Padding = UDim.new(0, gap or 8),
        SortOrder = Enum.SortOrder.LayoutOrder }, p)
    p.AutomaticCanvasSize = Enum.AutomaticSize.Y
    return l
end
local function clearRows(p)
    for _, o in ipairs(p:GetChildren()) do
        if o:IsA("GuiObject") then
            for _,child in ipairs(o:GetDescendants()) do cancel(child) end
            cancel(o); o:Destroy()
        end
    end
end
local function line(p, x1,y1,x2,y2,color,width)
    local dx,dy = x2-x1,y2-y1
    local f = frame(p, color, 1)
    f.AnchorPoint = Vector2.new(.5,.5)
    f.Position = UDim2.fromOffset((x1+x2)/2,(y1+y2)/2)
    f.Size = UDim2.fromOffset(math.sqrt(dx*dx+dy*dy),width or 2)
    f.Rotation = math.deg(math.atan2(dy,dx))
    return f
end
-- Vector-like icons built from small native Frames; no external image downloads.
local function icon(p, name, color, size)
    local s = size or 22
    local c = frame(p)
    c.Size = UDim2.fromOffset(s,s)
    local function l(x1,y1,x2,y2)
        line(c,x1*s/24,y1*s/24,x2*s/24,y2*s/24,color, math.max(1,math.round(s/12)))
    end
    if name == "brand" then
        local box = frame(c,nil,3); rect(box,3,3,s-6,s-6); outline(box,color)
        l(7,8,11,12); l(11,12,7,16); l(13,16,17,16)
    elseif name == "file" then
        l(6,3,14,3); l(14,3,19,8); l(19,8,19,21); l(19,21,6,21); l(6,21,6,3)
        l(14,3,14,8); l(14,8,19,8); l(8,11,11,14); l(11,14,8,17); l(13,17,16,17)
    elseif name == "play" then
        l(7,5,19,12); l(19,12,7,19); l(7,19,7,5)
    elseif name == "pause" then
        l(9,5,9,19); l(15,5,15,19)
    elseif name == "prev" then
        l(6,5,6,19); l(18,5,9,12); l(9,12,18,19); l(18,19,18,5)
    elseif name == "next" then
        l(18,5,18,19); l(6,5,15,12); l(15,12,6,19); l(6,19,6,5)
    elseif name == "terminal" then
        l(4,6,10,12); l(10,12,4,18); l(13,18,21,18)
    elseif name == "cloud" then
        l(4,17,4,11); l(4,11,8,8); l(8,8,10,4); l(10,4,16,4)
        l(16,4,19,9); l(19,9,22,12); l(22,12,20,17); l(20,17,4,17)
    elseif name == "settings" then
        for _, v in ipairs({{5,9},{12,15},{19,7}}) do l(v[1],3,v[1],21); l(v[1]-3,v[2],v[1]+3,v[2]) end
    elseif name == "music" then
        l(9,19,9,5); l(9,5,20,3); l(20,3,20,17)
        local a=frame(c,color,8); rect(a,3*s/24,16*s/24,7*s/24,6*s/24)
        local b=frame(c,color,8); rect(b,14*s/24,14*s/24,7*s/24,6*s/24)
    end
    return c
end

local gui = new("ScreenGui", { Name = "RelaxDeltaPreview", ResetOnSpawn = false,
    IgnoreGuiInset = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 20 }, parent)
local root = frame(gui); root.Size = UDim2.fromScale(1,1)
pcall(function() gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets end)
root.ClipsDescendants=false
local sound = new("Sound", { Name = "RelaxDeltaMusic", Volume = .6 }, SoundService)
local window = frame(root,T.panel,16); outline(window,Color3.fromHex("#36363A")); window.ClipsDescendants = true
local header = frame(window,T.header)
local border = frame(header,T.stroke)
local logo = frame(header,T.accent,9)
local logoIcon=icon(logo,"brand",T.ink,26); rect(logoIcon,4,4,26,26)
local brand = label(header,"RELAX UI",15,T.text,true)
local subtitle = label(header,"DELTA / INTERFACE",10,T.sub,true)
local version = label(header,"V0.4",10,T.sub,false,true)
V.versionBg=frame(header,T.tile,4); outline(V.versionBg); version.Parent=V.versionBg; version.TextXAlignment=Enum.TextXAlignment.Center
V.statusDot=frame(header,T.sub,4)
V.statusText=label(header,"原生 UI 预览",11,T.sub)
V.sheen=frame(header,Color3.fromHex("#FFFFFF")); V.sheen.BackgroundTransparency=.93
local minimize = button(header,"—",nil)
local sidebar = frame(window,T.side)
local navScroll = scroll(sidebar); navScroll.ScrollBarThickness=2
sidebar.ClipsDescendants=true
local sideRule = frame(sidebar,T.stroke)
local workspace = frame(window); workspace.ClipsDescendants = true
local footer = frame(window,T.header)
local footRule = frame(footer,T.stroke)
local foot = label(footer,"RELAX UI / DELTA",10,T.sub,true)
local metricsLabel = label(footer,"Ln 1 · 14 px",11,T.sub,false,true)
local modeLabel = label(footer,"LOCAL UI",10,T.sub,false,true)
modeLabel.TextXAlignment = Enum.TextXAlignment.Right
local launcher = button(root,"",nil,true)
launcher.Visible = false
local launchIcon=icon(launcher,"brand",T.ink,28); rect(launchIcon,10,10,28,28)

local toastBox = frame(root,T.tile,7); outline(toastBox)
toastBox.Visible=false; toastBox.ZIndex=20
V.toastSlit=frame(toastBox,T.accent,1); V.toastSlit.ZIndex=21; V.toastSlit.Size=UDim2.new(0,2,1,-12); V.toastSlit.Position=UDim2.fromOffset(0,6)
local toastText=label(toastBox,"",13,T.text); toastText.TextWrapped=true; toastText.ZIndex=21
toastText.Size=UDim2.new(1,-20,1,0); toastText.Position=UDim2.fromOffset(10,0)
local toastId=0
local function toast(message)
    if not alive then return end
    toastId+=1
    local id=toastId
    toastText.Text=tostring(message); toastBox.Visible=true
    local w=math.min(340,math.max(160,root.AbsoluteSize.X-24))
    local x,y=math.max(8,root.AbsoluteSize.X-w-12),math.max(8,root.AbsoluteSize.Y-58)
    rect(toastBox,x,y+(settings.motion and 8 or 0),w,46)
    toastBox.BackgroundTransparency=settings.motion and .5 or 0
    toastText.TextTransparency=settings.motion and .6 or 0
    animate(toastBox,.18,{Position=UDim2.fromOffset(x,y),BackgroundTransparency=0})
    animate(toastText,.18,{TextTransparency=0})
    task.delay(2.4,function()
        if not alive or toastId~=id then return end
        animate(toastBox,.18,{Position=UDim2.fromOffset(x,y+8),BackgroundTransparency=1})
        animate(toastText,.18,{TextTransparency=1})
        task.delay(settings.motion and .18 or 0,function()
            if alive and toastId==id then toastBox.Visible=false end
        end)
    end)
end

local defs={
    {"editor","编辑器","brand"},{"scripts","本地脚本","file"},{"cloud","调试工具","settings"},
    {"console","控制台","terminal"},{"settings","设置","settings"},{"music","音乐播放器","music"}
}
local pages, navs, navLabels = {}, {}, {}
local navIcons = {}
local activePage="editor"
local pageLayouts={}
local state={tabs={},active=0,nextId=0,files={},logs={},filter="all",tracks={},track=0,repeatMode=0}
local pw,ph=0,0
local compact=false
local function makePage(key,title,desc,index)
    local p=frame(workspace); p.Name=key; p.Visible=key=="editor"; p.ClipsDescendants=true
    local eyebrow=label(p,string.format("%s / %02d",key=="settings" and "PREFERENCES" or key=="music" and "MEDIA" or "WORKSPACE",index),9,T.muted,true,true)
    local head=label(p,title,22,T.text,true)
    local details=label(p,desc,12,T.sub)
    pages[key]=p
    return p, function(w,h)
        local short = h < 265 or V.shortLayout
        head.TextSize=short and 17 or (compact and 19 or 22)
        rect(eyebrow,0,0,w,13)
        rect(head,0,17,w,29)
        rect(details,0,47,w,17)
        eyebrow.Visible=not short; details.Visible=not short
        if short then rect(head,0,0,w,25) end
        return short and 30 or 66
    end
end
local go
V.workLabel=label(navScroll,"WORKSPACE",10,T.muted,true,true)
V.mediaLabel=label(navScroll,"MEDIA",10,T.muted,true,true)
for i,d in ipairs(defs) do
    local key=d[1]
    local b=new("TextButton",{Text="",AutoButtonColor=false,BackgroundColor3=T.side,BorderSizePixel=0},navScroll)
    corner(b,7)
    local bar=frame(b,T.accent,1); bar.Name="Indicator"; bar.Visible=false
    navs[key]=b; navIcons[key]=icon(b,d[3],T.text,20)
    navLabels[key]=label(b,d[2],13,T.sub)
    b.MouseEnter:Connect(function()
        if activePage~=key then animate(b,.14,{BackgroundColor3=T.hover}) end
    end)
    b.MouseLeave:Connect(function()
        animate(b,.14,{BackgroundColor3=activePage==key and T.active or T.side})
    end)
    b.Activated:Connect(function() go(key) end)
end
local mini = frame(sidebar,T.strip,9); outline(mini)
V.miniCover=button(mini,"",function() go("music") end)
local miniIcon=icon(V.miniCover,"music",T.text,20)
local miniTitle=label(mini,"未选择音乐",12,T.text,true)
V.miniState=label(mini,"本地播放",11,T.sub)
V.miniPlay=button(mini,"",function() if V.togglePlayback then V.togglePlayback() end end)
V.miniPlay.BackgroundTransparency=1; V.miniPlay:FindFirstChildOfClass("UIStroke").Transparency=1
V.miniPlayIcon=icon(V.miniPlay,"play",T.text,16); rect(V.miniPlayIcon,5,7,16,16)
V.miniPauseIcon=icon(V.miniPlay,"pause",T.text,16); rect(V.miniPauseIcon,5,7,16,16); V.miniPauseIcon.Visible=false

-- Editor: a genuine TextBox, line gutter and independent scroll container.
-- Text remains native, with integer font sizes; no CanvasGroup/UIScale.
local ep,eHead=makePage("editor","编辑器","原生文本编辑 · 多标签页",1)
local newTabBtn=button(ep,"+ 新建",nil)
local tabs=scroll(ep,Enum.ScrollingDirection.X)
local editorPanel=frame(ep,T.field,10); V.editorStroke=outline(editorPanel); editorPanel.ClipsDescendants=true
V.tabStrip=frame(editorPanel,T.strip)
tabs.Parent=V.tabStrip
V.tabRule=frame(V.tabStrip,T.stroke)
V.editorMeta=label(V.tabStrip,"LUAU",10,T.muted,false,true)
V.editorMeta.TextXAlignment=Enum.TextXAlignment.Right
V.editorArea=frame(editorPanel)
V.gutterWrap=frame(V.editorArea); V.gutterWrap.ClipsDescendants=true
V.gutterRule=frame(V.gutterWrap,T.rule)
local editorScroll=scroll(V.editorArea,Enum.ScrollingDirection.XY)
editorScroll.ScrollBarThickness=3
editorScroll.VerticalScrollBarInset=Enum.ScrollBarInset.None
editorScroll.HorizontalScrollBarInset=Enum.ScrollBarInset.None
editorScroll.ElasticBehavior=Enum.ElasticBehavior.Never
V.editorArea.ClipsDescendants=true
local gutter=label(V.gutterWrap,"1",settings.font,T.muted,false,true)
gutter.TextXAlignment=Enum.TextXAlignment.Right; gutter.TextYAlignment=Enum.TextYAlignment.Top
gutter.TextTruncate=Enum.TextTruncate.None; gutter.TextWrapped=false; gutter.LineHeight=1.2
local code = new("TextBox",{Name="Code",BackgroundTransparency=1,BorderSizePixel=0,Text="",
    MultiLine=true,ClearTextOnFocus=false,TextWrapped=false,TextScaled=false,TextSize=settings.font,
    TextColor3=T.text,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top,LineHeight=1.2,RichText=false,
    TextEditable=true,AutoLocalize=false,TextStrokeTransparency=1},editorScroll)
V.probeOne=label(V.editorArea,"M",settings.font,T.text,false,true)
V.probeTwo=label(V.editorArea,"M\nM",settings.font,T.text,false,true)
for _,probe in ipairs({V.probeOne,V.probeTwo}) do
    probe.Position=UDim2.fromOffset(0,0); probe.Size=UDim2.fromOffset(180,100)
    probe.TextTransparency=1; probe.TextWrapped=false; probe.TextTruncate=Enum.TextTruncate.None
    probe.TextYAlignment=Enum.TextYAlignment.Top; probe.LineHeight=code.LineHeight
    probe.Active=false; probe.Interactable=false
end
V.editorBottom=frame(editorPanel,T.header)
V.editorFootRule=frame(V.editorBottom,T.rule)
local editFoot=label(V.editorBottom,"Luau · UTF-8",10,T.sub,false,true)
local lineCount=label(V.editorBottom,"1 line",10,T.sub,false,true); lineCount.TextXAlignment=Enum.TextXAlignment.Right
code.Focused:Connect(function() animate(V.editorStroke,.14,{Color=T.focused}) end)
code.FocusLost:Connect(function() animate(V.editorStroke,.14,{Color=T.stroke}) end)
local tools=scroll(ep,Enum.ScrollingDirection.X)
tools.ScrollBarThickness=2
local toolbar={}
local codeChanging=false
local measurePending=false
local function currentTab()
    for _,t in ipairs(state.tabs) do if t.id==state.active then return t end end
end
local function cursorStatus()
    local cursor=code.CursorPosition
    local prefix=cursor>0 and string.sub(code.Text,1,cursor-1) or ""
    local _,n=prefix:gsub("\n","")
    metricsLabel.Text=string.format("Ln %d · %d px",n+1,settings.font)
    return n,prefix:match("([^\n]*)$") or ""
end
function V.keyboardOverlap()
    if not code:IsFocused() then return 0 end
    local ok,overlap=pcall(function()
        if not UIS.OnScreenKeyboardVisible then return 0 end
        local top=UIS.OnScreenKeyboardPosition.Y
        if not gui.IgnoreGuiInset then top-=V.guiService:GetGuiInset().Y end
        if top<=0 then return 0 end
        return math.clamp(editorScroll.AbsolutePosition.Y+editorScroll.AbsoluteSize.Y-top,0,editorScroll.AbsoluteSize.Y)
    end)
    return ok and overlap or 0
end
function V.followCaret()
    if not alive or not code:IsFocused() or code.CursorPosition<1 then return end
    local line,prefix=cursorStatus()
    local visible=editorScroll.AbsoluteSize
    if visible.X<=0 or visible.Y<=0 then return end
    local pitch=V.pitch or math.ceil(settings.font*1.4)
    local px=TextService:GetTextSize(prefix,settings.font,Enum.Font.Code,Vector2.new(100000,10000)).X
    local padding=V.codePad or 12
    local x=padding+px
    local y=padding+line*pitch
    local usableY=math.max(20,visible.Y-V.keyboardOverlap())
    local cv=editorScroll.CanvasPosition
    local nextX,nextY=cv.X,cv.Y
    if x<cv.X+padding then nextX=x-padding
    elseif x>cv.X+visible.X-24 then nextX=x-visible.X+24 end
    if y<cv.Y+padding then nextY=y-padding
    elseif y+pitch>cv.Y+usableY-12 then nextY=y+pitch-usableY+12 end
    local extent=editorScroll.CanvasSize
    editorScroll.CanvasPosition=Vector2.new(
        math.round(math.clamp(nextX,0,math.max(0,extent.X.Offset-visible.X))),
        math.round(math.clamp(nextY,0,math.max(0,extent.Y.Offset-visible.Y))))
end
local function measure()
    if not alive then return end
    local area=V.editorArea.AbsoluteSize
    if area.X<8 or area.Y<8 then return end
    local raw=code.Text
    local fontSize=settings.font
    local limit=Vector2.new(100000,100000)
    local one=V.probeOne.TextBounds.Y
    local pitch=V.probeTwo.TextBounds.Y-one
    if one<=0 then one=TextService:GetTextSize("M",fontSize,Enum.Font.Code,limit).Y end
    if pitch<=1 then
        local two=TextService:GetTextSize("M\nM",fontSize,Enum.Font.Code,limit).Y
        pitch=math.max(fontSize,two-one)*code.LineHeight
    end
    V.pitch=math.max(fontSize,pitch)
    if V.measuredText~=raw or V.measuredFont~=fontSize then
        local count=1
        for _ in raw:gmatch("\n") do count+=1 end
        if V.lineCount~=count then
            local nums=table.create(count)
            for i=1,count do nums[i]=tostring(i) end
            gutter.Text=table.concat(nums,"\n"); V.lineCount=count
        end
        -- One native text measurement per changed document, rather than one per line.
        V.measuredText=raw; V.measuredFont=fontSize
        V.measuredWidth=TextService:GetTextSize(raw,fontSize,Enum.Font.Code,limit).X
    end
    local count=V.lineCount or 1
    local gw=math.max(compact and 36 or 46,math.round(#tostring(count)*fontSize*.65+12))
    local viewW=math.max(0,math.floor(area.X-gw))
    local viewH=math.max(0,math.floor(area.Y))
    local pad=V.shortLayout and 9 or 12
    V.codePad=pad
    rect(V.gutterWrap,0,0,gw,viewH)
    rect(V.gutterRule,gw-1,0,1,viewH)
    rect(editorScroll,gw,0,viewW,viewH)
    local contentW=math.ceil(math.max(0,V.measuredWidth or 0))
    local contentH=math.ceil(one+math.max(0,count-1)*V.pitch)
    local overlap=math.ceil(V.keyboardOverlap())
    local canvasW=math.max(viewW,contentW+pad*2+4)
    local canvasH=math.max(viewH,contentH+pad*2+overlap+4)
    rect(code,pad,pad,math.max(0,canvasW-pad*2),math.max(0,canvasH-pad*2-overlap))
    rect(gutter,3,pad-math.round(editorScroll.CanvasPosition.Y),gw-12,math.max(contentH+4,viewH))
    editorScroll.CanvasSize=UDim2.fromOffset(canvasW,canvasH)
    local overflowX=canvasW>viewW+1
    local overflowY=canvasH>viewH+1
    editorScroll.ScrollingEnabled=overflowX or overflowY
    editorScroll.ScrollBarImageTransparency=(overflowX or overflowY) and .32 or 1
    editorScroll.ScrollingDirection=overflowX and (overflowY and Enum.ScrollingDirection.XY or Enum.ScrollingDirection.X) or Enum.ScrollingDirection.Y
    local cv=editorScroll.CanvasPosition
    local cx,cy=math.clamp(cv.X,0,math.max(0,canvasW-viewW)),math.clamp(cv.Y,0,math.max(0,canvasH-viewH))
    if cv.X~=cx or cv.Y~=cy then editorScroll.CanvasPosition=Vector2.new(cx,cy) end
    lineCount.Text=tostring(count).." lines"; cursorStatus()
end
local function scheduleMeasure()
    if measurePending or not alive then return end
    measurePending=true
    task.defer(function()
        measurePending=false
        if alive then measure(); V.followCaret() end
    end)
end
local renderTabs,renderEditor,drawFiles
local function addTab(name,text)
    if #state.tabs>=40 then toast("最多 40 个标签页"); return end
    state.nextId+=1
    local t={id=state.nextId,name=name or ("Untitled "..state.nextId),text=text or ""}
    table.insert(state.tabs,t); state.active=t.id
    renderEditor()
end
renderTabs=function()
    clearRows(tabs)
    local x=0
    local th=V.tabHeight or 34
    for i,t in ipairs(state.tabs) do
        local tile=frame(tabs,t.id==state.active and T.field or T.strip,6)
        if t.id==state.active then outline(tile); local top=frame(tile,T.accent); top.Position=UDim2.fromOffset(7,0); top.Size=UDim2.new(1,-14,0,1) end
        local w=math.clamp(math.round(TextService:GetTextSize(t.name,12,Enum.Font.GothamMedium,Vector2.new(500,100)).X)+52,100,190)
        rect(tile,x,0,w,th)
        local open=button(tile,t.name,function() state.active=t.id; renderEditor() end)
        open.TextTruncate=Enum.TextTruncate.AtEnd
        open.BackgroundTransparency=1; open:FindFirstChildOfClass("UIStroke").Transparency=1
        rect(open,2,1,w-30,th-2)
        local close=button(tile,"×",function()
            local was=state.active==t.id
            for j,v in ipairs(state.tabs) do if v.id==t.id then table.remove(state.tabs,j); break end end
            if #state.tabs==0 then addTab(); return end
            if was then state.active=state.tabs[math.max(1,math.min(i,#state.tabs))].id end
            renderEditor()
        end)
        close.BackgroundTransparency=1; close.TextColor3=T.sub; close:FindFirstChildOfClass("UIStroke").Transparency=1
        rect(close,w-26,1,24,th-2)
        x+=w+6
    end
    tabs.CanvasSize=UDim2.fromOffset(x,th)
end
renderEditor=function()
    local t=currentTab()
    if not t then return end
    codeChanging=true; code.Text=t.text; codeChanging=false
    editorScroll.CanvasPosition=Vector2.zero
    renderTabs(); scheduleMeasure()
end
bind(code:GetPropertyChangedSignal("Text"),function()
    if codeChanging then return end
    if #code.Text>100000 then
        codeChanging=true
        local cut=100000
        while cut>0 and not utf8.len(string.sub(code.Text,1,cut)) do cut-=1 end
        code.Text=string.sub(code.Text,1,cut)
        codeChanging=false
        toast("编辑器预览最多 100000 字节")
    end
    local t=currentTab(); if t then t.text=code.Text end
    scheduleMeasure()
end)
bind(code:GetPropertyChangedSignal("CursorPosition"),function() cursorStatus(); V.followCaret() end)
bind(code.Focused,scheduleMeasure); bind(code.FocusLost,scheduleMeasure)
bind(V.probeOne:GetPropertyChangedSignal("TextBounds"),scheduleMeasure)
bind(V.probeTwo:GetPropertyChangedSignal("TextBounds"),scheduleMeasure)
for _,prop in ipairs({"OnScreenKeyboardVisible","OnScreenKeyboardPosition","OnScreenKeyboardSize"}) do
    pcall(function() bind(UIS:GetPropertyChangedSignal(prop),scheduleMeasure) end)
end
bind(V.editorArea:GetPropertyChangedSignal("AbsoluteSize"),scheduleMeasure)
bind(editorScroll:GetPropertyChangedSignal("CanvasPosition"),function()
    gutter.Position=UDim2.fromOffset(3,(V.codePad or 12)-math.round(editorScroll.CanvasPosition.Y))
end)
newTabBtn.Activated:Connect(function() addTab() end)

-- Local console: bounded buffer, search, severity, pause capture, and follow mode.
local cp,cHead=makePage("console","控制台","真实 Roblox 客户端日志 · 仅在本地查看",4)
local filters=scroll(cp,Enum.ScrollingDirection.X); filters.ScrollBarThickness=2
V.consolePanel=frame(cp,T.field,8); outline(V.consolePanel)
local logList=scroll(V.consolePanel); list(logList,3)
local clearLog=button(cp,"清空",nil)
local filterButtons={}
V.consoleSearch=input(cp,"搜索日志内容")
V.captureButton=button(cp,"暂停采集",nil)
V.followButton=button(filters,"跟随",nil)
V.followButton:SetAttribute("Selected",true)
V.followButton.BackgroundColor3=T.active
V.followLogs=true
V.logSequence=0
V.logDirty=true
V.consoleCount=label(V.consolePanel,"",10,T.sub,false,true)
V.consoleCount.TextXAlignment=Enum.TextXAlignment.Right
local function drawLogs()
    if not alive then return end
    V.logDirty=false
    local oldY=logList.CanvasPosition.Y
    clearRows(logList)
    local query=string.lower(V.consoleSearch.Text)
    local count=0
    for _,e in ipairs(state.logs) do
        if (state.filter=="all" or e.kind==state.filter)
            and (query=="" or string.find(string.lower(e.msg),query,1,true)) then
            count+=1
            local row=frame(logList)
            row.Size=UDim2.new(1,-7,0,0)
            row.AutomaticSize=Enum.AutomaticSize.Y
            row.LayoutOrder=e.id
            local l=label(row,e.time.."  "..e.msg,12,T[e.kind] or T.text,false,true)
            l.Size=UDim2.new(1,0,0,0); l.AutomaticSize=Enum.AutomaticSize.Y
            l.TextWrapped=true; l.TextTruncate=Enum.TextTruncate.None
            l.TextYAlignment=Enum.TextYAlignment.Top; l.RichText=false
        end
    end
    if count==0 then
        local empty=label(logList,"没有匹配的日志",12,T.sub)
        empty.Size=UDim2.new(1,-7,0,32)
    end
    V.consoleCount.Text=string.format("%d / %d  ·  %s",count,#state.logs,settings.captureLogs and "LIVE" or "PAUSED")
    task.defer(function()
        if not alive then return end
        local maxY=math.max(0,logList.AbsoluteCanvasSize.Y-logList.AbsoluteWindowSize.Y)
        logList.CanvasPosition=Vector2.new(0,V.followLogs and maxY or math.min(oldY,maxY))
    end)
end
function Diagnostics.trim(text,limit)
    text=tostring(text)
    if #text<=limit then return text end
    local stop=limit
    while stop>0 and string.byte(text,stop+1) and bit32.band(string.byte(text,stop+1),192)==128 do stop-=1 end
    return text:sub(1,stop).."…"
end
local function log(kind,msg)
    if not alive then return end
    V.logSequence+=1
    table.insert(state.logs,{kind=kind,msg=Diagnostics.trim(msg,2048),time=os.date("%H:%M:%S"),id=V.logSequence})
    if #state.logs>300 then table.remove(state.logs,1) end
    V.logDirty=true
    if V.logPending then return end
    V.logPending=true
    task.delay(.18,function()
        V.logPending=false
        if alive and activePage=="console" and V.logDirty then drawLogs() end
    end)
end
V.drawLogs=drawLogs
bind(V.logService.MessageOut,function(message,kind)
    if not settings.captureLogs then return end
    local level=kind==Enum.MessageType.MessageWarning and "warn" or kind==Enum.MessageType.MessageError and "red" or "info"
    log(level,message)
end)
for i,d in ipairs({{"all","全部"},{"info","信息"},{"warn","警告"},{"red","错误"}}) do
    local b=button(filters,d[2],function()
        state.filter=d[1]
        for k,o in pairs(filterButtons) do
            o:SetAttribute("Selected",k==d[1]); o.TextColor3=k==d[1] and T.accent or T.sub
            animate(o,.14,{BackgroundColor3=k==d[1] and T.active or T.tile})
        end
        drawLogs()
    end)
    rect(b,(i-1)*60,0,54,32); filterButtons[d[1]]=b
    b:SetAttribute("Selected",d[1]=="all"); b.BackgroundColor3=d[1]=="all" and T.active or T.tile
    b.TextColor3=d[1]=="all" and T.text or T.sub
end
rect(V.followButton,240,0,64,32)
V.followButton.Activated:Connect(function()
    V.followLogs=not V.followLogs
    V.followButton:SetAttribute("Selected",V.followLogs)
    V.followButton.Text=V.followLogs and "跟随" or "固定"
    animate(V.followButton,.14,{BackgroundColor3=V.followLogs and T.active or T.tile})
    if V.followLogs then drawLogs() end
end)
function V.setCapture(on)
    settings.captureLogs=on==true
    V.captureButton.Text=settings.captureLogs and "暂停采集" or "恢复采集"
    if activePage=="console" then drawLogs() end
    if V.refreshDiagnosticTools then V.refreshDiagnosticTools() end
end
V.captureButton.Activated:Connect(function() V.setCapture(not settings.captureLogs) end)
bind(V.consoleSearch:GetPropertyChangedSignal("Text"),function()
    if activePage=="console" then drawLogs() end
end)
clearLog.Activated:Connect(function() table.clear(state.logs); drawLogs() end)


-- Local script library is session-only text storage, never executed.
local sp,sHead=makePage("scripts","本地脚本","本次会话中保存和管理文本",2)
local localSearch=input(sp,"搜索文件名")
local fileList=scroll(sp); list(fileList,5)
drawFiles=function()
    clearRows(fileList)
    local query=string.lower(localSearch.Text)
    local matches=0
    for _,f in ipairs(state.files) do
        if query=="" or string.find(string.lower(f.name),query,1,true) then
            matches+=1
            local row=frame(fileList,T.tile,7); row.Size=UDim2.new(1,-6,0,52); outline(row)
            local ic=icon(row,"file",T.sub,22); rect(ic,10,15,22,22)
            local name=label(row,f.name,13,T.text,true); name.Position=UDim2.fromOffset(41,5); name.Size=UDim2.new(1,-170,0,22)
            local sub=label(row,tostring(#f.text).." bytes · 会话",10,T.sub); sub.Position=UDim2.fromOffset(41,27); sub.Size=UDim2.new(1,-170,0,17)
            local open=button(row,"打开",function() addTab(f.name,f.text); go("editor") end)
            open.Position=UDim2.new(1,-116,0,10); open.Size=UDim2.fromOffset(52,32)
            local del=button(row,"删除",function()
                for i,v in ipairs(state.files) do if v==f then table.remove(state.files,i); break end end
                drawFiles()
            end)
            del.Position=UDim2.new(1,-58,0,10); del.Size=UDim2.fromOffset(50,32)
        end
    end
    if matches==0 then
        local l=label(fileList,"暂无匹配的本地脚本",13,T.sub)
        l.Size=UDim2.new(1,-6,0,52); l.TextXAlignment=Enum.TextXAlignment.Center
    end
end
bind(localSearch:GetPropertyChangedSignal("Text"),drawFiles)
local function save()
    local t=currentTab(); if not t then return end
    local name=t.name
    if not name:match("%.lua[u]?$") then name..=".lua" end
    for _,f in ipairs(state.files) do
        if f.name==name then f.text=t.text; drawFiles(); toast("已更新 "..name); return end
    end
    if #state.files>=100 then toast("会话文件上限为 100"); return end
    table.insert(state.files,{name=name,text=t.text})
    drawFiles(); log("info","Saved "..name); toast("已保存 "..name)
end
local function tool(text,fn,primary)
    local b=button(tools,text,fn,primary)
    table.insert(toolbar,b)
end
tool("调试工具",function() go("cloud") end,true)
tool("清空",function() code.Text=""; toast("已清空") end)
tool("粘贴",function() code:CaptureFocus(); toast("请使用系统粘贴操作") end)
tool("复制",function()
    code:CaptureFocus()
    task.defer(function()
        if alive and code:IsFocused() then
            code.CursorPosition=#code.Text+1; code.SelectionStart=1
            toast("已选中文本，请使用系统复制操作")
        end
    end)
end)
tool("保存",save)

-- Functional diagnostic catalog, with a fixed list of read-only local tools.
-- No user-entered source or remote module is interpreted or executed.
local cl,clHead=makePage("cloud","调试工具","客户端性能与已登记的诊断工具",3)
local cloudSearch=input(cl,"搜索诊断工具")
V.diagnosticList=scroll(cl); list(V.diagnosticList,7)
V.metricPanel=frame(V.diagnosticList,T.strip,9); outline(V.metricPanel)
V.metricPanel.LayoutOrder=1; V.metricPanel.Size=UDim2.new(1,-6,0,100)
V.metricTitle=label(V.metricPanel,"CLIENT PERFORMANCE",10,T.sub,true,true)
V.metricTitle.Position=UDim2.fromOffset(12,7); V.metricTitle.Size=UDim2.new(1,-24,0,17)
V.metricValues={}
for i,title in ipairs({"FPS","帧时间","内存","网络延迟¹"}) do
    local tile=frame(V.metricPanel)
    local value=label(tile,"N/A",20,T.text,true,true)
    local name=label(tile,title,10,T.sub)
    V.metricValues[i]={tile=tile,value=value,name=name}
end
V.metricNote=label(V.metricPanel,"¹ 单程估计 · N/A 表示当前环境未提供数据",10,T.sub)
V.metricNote.Position=UDim2.fromOffset(12,80); V.metricNote.Size=UDim2.new(1,-24,0,16)
V.toolRows=frame(V.diagnosticList); V.toolRows.LayoutOrder=2
V.toolRows.Size=UDim2.new(1,-6,0,0); V.toolRows.AutomaticSize=Enum.AutomaticSize.Y
new("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},V.toolRows)
function V.renderMetrics()
    local snapshot=Diagnostics.snapshot()
    local values={
        Diagnostics.format(snapshot.fps,"%.0f"),
        Diagnostics.format(snapshot.frameMs,"%.1f ms"),
        Diagnostics.format(snapshot.memory,"%.0f MB"),
        Diagnostics.format(snapshot.ping,"%.0f ms")
    }
    for i,v in ipairs(V.metricValues) do v.value.Text=values[i] end
    if settings.performance and snapshot.fps then
        modeLabel.Text=string.format("%.0f FPS",snapshot.fps)
    else modeLabel.Text="LOCAL UI" end
end
function V.setPerformance(on)
    settings.performance=on==true
    Diagnostics.resetFrames()
    Diagnostics.memory=nil; Diagnostics.ping=nil
    V.renderMetrics()
    if V.refreshDiagnosticTools then V.refreshDiagnosticTools() end
end
Diagnostics.actions={
    {
        title="性能快照",description="记录 FPS、帧时间、客户端内存及网络延迟",
        run=function()
            Diagnostics.sample()
            V.renderMetrics()
            local s=Diagnostics.snapshot()
            return "FPS "..Diagnostics.format(s.fps,"%.1f")
                .." | Frame "..Diagnostics.format(s.frameMs,"%.2f ms")
                .." | Memory "..Diagnostics.format(s.memory,"%.1f MB")
                .." | One-way ping "..Diagnostics.format(s.ping,"%.1f ms")
        end
    },{
        title="视口检查",description="读取安全区域、窗口和设备输入尺寸",
        run=function()
            local viewport=root.AbsoluteSize
            local win=window.AbsoluteSize
            return string.format("Viewport %.0fx%.0f | Window %.0fx%.0f | Touch %s",
                viewport.X,viewport.Y,win.X,win.Y,tostring(UIS.TouchEnabled))
        end
    },{
        title="界面组件检查",description="统计本界面的组件数量，不扫描其他界面",
        run=function()
            local total,labels,buttons=0,0,0
            for _,o in ipairs(gui:GetDescendants()) do
                if o:IsA("GuiObject") then total+=1 end
                if o:IsA("TextLabel") or o:IsA("TextBox") then labels+=1 end
                if o:IsA("GuiButton") then buttons+=1 end
            end
            return string.format("Relax UI nodes: %d | Text: %d | Buttons: %d",total,labels,buttons)
        end
    },{
        title="会话检查",description="统计当前界面运行时间、标签、文件和音乐",
        run=function()
            return string.format("Uptime %.0fs | Tabs %d | Session files %d | Tracks %d",
                os.clock()-Diagnostics.started,#state.tabs,#state.files,#state.tracks)
        end
    },{
        title="性能监测",description="开启或停止本地实时采样",
        status=function() return settings.performance and "停用" or "启用" end,
        run=function()
            V.setPerformance(not settings.performance)
            return settings.performance and "Performance sampling enabled" or "Performance sampling disabled"
        end
    },{
        title="日志采集",description="控制客户端日志是否进入本地控制台",
        status=function() return settings.captureLogs and "停用" or "启用" end,
        run=function()
            V.setCapture(not settings.captureLogs)
            return settings.captureLogs and "Log capture enabled" or "Log capture paused"
        end
    }
}
function V.refreshDiagnosticTools()
    if not alive then return end
    clearRows(V.toolRows)
    local query=string.lower(cloudSearch.Text)
    local n=0
    for i,action in ipairs(Diagnostics.actions) do
        local match=query=="" or string.find(string.lower(action.title.." "..action.description),query,1,true)
        if match then
            n+=1
            local row=frame(V.toolRows,T.tile,7); outline(row); row.LayoutOrder=i
            row.Size=UDim2.new(1,0,0,60)
            local title=label(row,action.title,13,T.text,true)
            title.Position=UDim2.fromOffset(12,7); title.Size=UDim2.new(1,-106,0,21)
            local desc=label(row,action.description,11,T.sub)
            desc.Position=UDim2.fromOffset(12,31); desc.Size=UDim2.new(1,-106,0,20)
            local run=button(row,action.status and action.status() or "检查",function()
                local ok,result=pcall(action.run)
                log(ok and "info" or "red",action.title..": "..tostring(result))
                toast(ok and "已完成 · 结果见控制台" or "检查失败 · 详情见控制台")
                V.refreshDiagnosticTools()
            end)
            run.Position=UDim2.new(1,-77,0,13); run.Size=UDim2.fromOffset(65,34)
        end
    end
    if n==0 then
        local empty=label(V.toolRows,"没有匹配的诊断工具",12,T.sub)
        empty.Size=UDim2.new(1,0,0,40)
    end
end
bind(cloudSearch:GetPropertyChangedSignal("Text"),V.refreshDiagnosticTools)
bind(RunService.RenderStepped,function(dt)
    if not settings.performance or not alive or dt<=0 then return end
    Diagnostics.frameCount+=1
    Diagnostics.frameTime+=dt
    Diagnostics.elapsed+=dt
    if Diagnostics.elapsed<.75 then return end
    if Diagnostics.frameTime>0 then
        Diagnostics.fps=Diagnostics.frameCount/Diagnostics.frameTime
        Diagnostics.frameMs=1000*Diagnostics.frameTime/Diagnostics.frameCount
    end
    Diagnostics.frameCount=0; Diagnostics.frameTime=0; Diagnostics.elapsed=0
    Diagnostics.sample()
    V.renderMetrics()
end)


-- Settings; actual values affect native UI.
local se,seHead=makePage("settings","设置","视觉与交互设置",5)
local settingList=scroll(se); list(settingList,4)
V.settingOrder=0
function V.groupHeading(title)
    V.settingOrder+=1
    local row=frame(settingList); row.Size=UDim2.new(1,-6,0,24); row.LayoutOrder=V.settingOrder
    local l=label(row,title,10,T.sub,true,true)
    local width=math.round(TextService:GetTextSize(title,10,Enum.Font.Code,Vector2.new(500,100)).X)+16
    rect(l,4,0,width,24)
    local rule=frame(row,T.rule); rule.Position=UDim2.fromOffset(width+7,12); rule.Size=UDim2.new(1,-width-11,0,1)
end
V.groupHeading("APPEARANCE")
local function settingRow(title,desc)
    V.settingOrder+=1
    local row=frame(settingList); row.Size=UDim2.new(1,-6,0,58); row.LayoutOrder=V.settingOrder
    local rule=frame(row,T.rule); rule.Position=UDim2.new(0,0,1,-1); rule.Size=UDim2.new(1,0,0,1)
    local a=label(row,title,13,T.text,true); a.Position=UDim2.fromOffset(4,8); a.Size=UDim2.new(1,-130,0,20)
    local b=label(row,desc,11,T.sub); b.Position=UDim2.fromOffset(4,30); b.Size=UDim2.new(1,-130,0,18)
    return row
end
local layout
local function toggle(title,desc,key,changed)
    local row=settingRow(title,desc)
    local hit=new("TextButton",{Name=key.."Switch",Text="",AutoButtonColor=false,BackgroundTransparency=1,
        Position=UDim2.new(1,-66,0,7),Size=UDim2.fromOffset(60,44)},row)
    local track=frame(hit,T.field,10); outline(track); rect(track,10,12,34,20)
    local knob=frame(track,T.muted,7); rect(knob,3,3,14,14)
    local function refresh(instant)
        local on=settings[key]
        animate(track,instant and 0 or .15,{BackgroundColor3=on and T.accent or T.field})
        animate(knob,instant and 0 or .15,{Position=UDim2.fromOffset(on and 17 or 3,3),
            BackgroundColor3=on and T.ink or T.muted})
        hit:SetAttribute("Checked",on)
    end
    hit.Activated:Connect(function()
        settings[key]=not settings[key]; refresh(false)
        if changed then changed(settings[key]) end
    end)
    refresh(true)
end
toggle("流畅动画","Quint 缓动 / 不缩放文字","motion",function(v)
    if not v then
        V.stopFade()
        for _,p in pairs(pages) do cancel(p) end
        cancel(window); if layout then layout() end
    end
end)
toggle("底部状态栏","显示编辑状态与字号","status",function() if layout then layout() end end)
local fontRow=settingRow("编辑器字号","固定整数像素 · 12–20")
local fontVal=label(fontRow,tostring(settings.font),13,T.text,true,true)
fontVal.TextXAlignment=Enum.TextXAlignment.Center; fontVal.Position=UDim2.new(1,-36,0,12); fontVal.Size=UDim2.fromOffset(32,34)
local function setFont(n)
    settings.font=math.clamp(math.round(n),12,20)
    fontVal.Text=tostring(settings.font); code.TextSize=settings.font; gutter.TextSize=settings.font
    V.probeOne.TextSize=settings.font; V.probeTwo.TextSize=settings.font
    scheduleMeasure()
end
V.groupHeading("ABOUT")
local about=settingRow("Relax UI / Delta","V0.4 · Studio 本地诊断界面")
local destroyBtn=button(about,"关闭界面",function() gui:Destroy() end)
destroyBtn.Position=UDim2.new(1,-96,0,13); destroyBtn.Size=UDim2.fromOffset(84,34)

-- Music: official Sound API, user-provided authorized Roblox audio asset IDs.
-- Browser local file access is deliberately not emulated.
local mp,mHead=makePage("music","音乐播放器","添加有权使用的 Roblox 音频资源 ID",6)
local musicScroll=scroll(mp); list(musicScroll,8)
local addRow=frame(musicScroll); addRow.Size=UDim2.new(1,-6,0,36)
local assetBox=input(addRow,"音频资源 ID（数字）"); assetBox.Size=UDim2.new(1,-76,1,0)
local addSong=button(addRow,"添加",nil); addSong.Position=UDim2.new(1,-70,0,0); addSong.Size=UDim2.fromOffset(70,36)
local now=frame(musicScroll,T.strip,12); now.Size=UDim2.new(1,-6,0,180); outline(now)
local art=frame(now,T.active,12); outline(art,Color3.fromHex("#55555F"))
new("UIGradient",{Color=ColorSequence.new(Color3.fromHex("#44444C"),Color3.fromHex("#151519")),Rotation=45},art)
V.rings={}
for i=1,2 do local ring=frame(art,nil,100); local stroke=outline(ring,T.text); stroke.Transparency=i==1 and .86 or .92; V.rings[i]=ring end
local note=icon(art,"music",T.text,30)
V.trackKicker=label(now,"NOW PLAYING",9,T.sub,true,true)
local nowTitle=label(now,"未选择音乐",15,T.text,true); nowTitle.Position=UDim2.fromOffset(76,12); nowTitle.Size=UDim2.new(1,-88,0,25)
local nowSub=label(now,"添加音频资源 ID",11,T.sub); nowSub.Position=UDim2.fromOffset(76,37); nowSub.Size=UDim2.new(1,-88,0,20)
local elapsed=label(now,"0:00",11,T.sub,false,true); rect(elapsed,12,72,44,20)
local duration=label(now,"0:00",11,T.sub,false,true); duration.TextXAlignment=Enum.TextXAlignment.Right; duration.Position=UDim2.new(1,-54,0,72); duration.Size=UDim2.fromOffset(42,20)
local sliderDrag
local function slider(p,position,size,onChange,name,steps)
    local area=new("TextButton",{Text="",AutoButtonColor=false,BackgroundTransparency=1,Position=position,Size=size},p)
    if name then area.Name=name end
    local track=frame(area,T.stroke,2); track.Position=UDim2.new(0,0,.5,-2); track.Size=UDim2.new(1,0,0,4)
    local fill=frame(track,T.accent,2)
    local knob=frame(area,T.accent,3); knob.AnchorPoint=Vector2.new(.5,.5); knob.Size=UDim2.fromOffset(6,14)
    local function set(v)
        v=math.clamp(v,0,1); if steps then v=math.round(v*steps)/steps end
        local px=math.round(v*area.AbsoluteSize.X)
        fill.Size=UDim2.fromOffset(px,4); knob.Position=UDim2.new(0,px,.5,0)
        area:SetAttribute("Fraction",v)
        return v
    end
    local function pointer(x)
        local v=math.clamp((x-area.AbsolutePosition.X)/math.max(1,area.AbsoluteSize.X),0,1)
        onChange(set(v))
    end
    area.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            sliderDrag={input=i,move=pointer}; pointer(i.Position.X)
        end
    end)
    area:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() set(area:GetAttribute("Fraction") or 0) end)
    set(0)
    return set
end
V.fontSet=slider(fontRow,UDim2.new(1,-121,0,13),UDim2.fromOffset(76,32),function(v) setFont(12+math.round(v*8)) end,"FontSlider",8)
V.fontSet((settings.font-12)/8)
local setSeek=slider(now,UDim2.fromOffset(59,67),UDim2.new(1,-118,0,30),function(v)
    if sound.IsLoaded and sound.TimeLength>0 then sound.TimePosition=v*sound.TimeLength end
end,"SeekSlider")
local volumeLabel=label(now,"音量",11,T.sub); volumeLabel.Position=UDim2.new(1,-126,0,103); volumeLabel.Size=UDim2.fromOffset(32,24)
local setVolume=slider(now,UDim2.new(1,-86,0,100),UDim2.fromOffset(74,30),function(v) sound.Volume=v end,"VolumeSlider"); setVolume(.6)
local playerControls=frame(now); rect(playerControls,12,99,190,30)
local prev=button(playerControls,"",nil); V.prevIcon=icon(prev,"prev",T.text,18)
local play=button(playerControls,"",nil,true); play:FindFirstChildOfClass("UICorner").CornerRadius=UDim.new(1,0)
V.playIcon=icon(play,"play",T.ink,20); V.pauseIcon=icon(play,"pause",T.ink,20); V.pauseIcon.Visible=false
local nextBtn=button(playerControls,"",nil); V.nextIcon=icon(nextBtn,"next",T.text,18)
local repeatBtn=button(playerControls,"顺序",nil)
local playlistHead=label(musicScroll,"PLAYLIST",10,T.sub,true,true); playlistHead.Size=UDim2.new(1,-6,0,18)
V.playlistRule=frame(playlistHead,T.rule); V.playlistRule.Position=UDim2.fromOffset(67,9); V.playlistRule.Size=UDim2.new(1,-67,0,1)
local songs=frame(musicScroll); songs.Size=UDim2.new(1,-6,0,0); songs.AutomaticSize=Enum.AutomaticSize.Y
new("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},songs)
local choose,drawSongs
local function playbackState()
    local playing=sound.IsPlaying
    V.playIcon.Visible=not playing; V.pauseIcon.Visible=playing
    V.miniPlayIcon.Visible=not playing; V.miniPauseIcon.Visible=playing
    miniTitle.Text=state.tracks[state.track] and ("音频 "..state.tracks[state.track]) or "未选择音乐"
    V.miniState.Text=playing and "正在播放" or (state.track==0 and "本地播放" or "已暂停")
end
drawSongs=function()
    clearRows(songs)
    for i,id in ipairs(state.tracks) do
        local row=frame(songs,T.tile,7); row.Size=UDim2.new(1,0,0,42); outline(row)
        local l=label(row,"音频 "..id,12,T.text,false,true); l.Position=UDim2.fromOffset(12,0); l.Size=UDim2.new(1,-100,1,0)
        local b=button(row,i==state.track and "当前" or "播放",function() choose(i,true) end)
        b.Position=UDim2.new(1,-66,0,5); b.Size=UDim2.fromOffset(58,32)
    end
    if #state.tracks==0 then
        local l=label(songs,"播放列表为空",12,T.sub); l.Size=UDim2.new(1,0,0,32)
    end
end
choose=function(i,start)
    if #state.tracks==0 then toast("请先添加音乐"); return end
    state.track=(i-1)%#state.tracks+1
    local id=state.tracks[state.track]
    V.paused=false
    sound:Stop(); sound.SoundId="rbxassetid://"..id
    nowTitle.Text="音频 "..id; nowSub.Text=string.format("Roblox audio · %d/%d",state.track,#state.tracks)
    setSeek(0); drawSongs()
    if start then
        sound:Play()
        local expected=sound.SoundId
        task.delay(8,function()
            if alive and sound.SoundId==expected and not sound.IsLoaded then
                toast("音频未加载，请检查资源权限或 ID")
            end
        end)
    end
    playbackState()
end
addSong.Activated:Connect(function()
    local id=assetBox.Text:match("^%s*(%d+)%s*$")
    if not id or #id>18 or id:match("^0+$") then toast("请输入有效的数字资源 ID"); return end
    if #state.tracks>=100 then toast("播放列表最多 100 首"); return end
    if table.find(state.tracks,id) then toast("已经在播放列表中"); return end
    table.insert(state.tracks,id); assetBox.Text=""
    if state.track==0 then choose(1,false) else drawSongs() end
end)
function V.togglePlayback()
    if state.track==0 then toast("请先添加音乐"); return end
    if sound.IsPlaying then
        sound:Pause(); V.paused=true
    elseif V.paused then
        V.paused=false; sound:Resume()
    else
        sound:Play()
        local expected=sound.SoundId
        task.delay(8,function()
            if alive and sound.SoundId==expected and not sound.IsLoaded then toast("音频未加载，请检查资源权限或 ID") end
        end)
    end
    playbackState()
end
play.Activated:Connect(V.togglePlayback)
prev.Activated:Connect(function() if state.track>0 then choose(state.track-1,true) end end)
nextBtn.Activated:Connect(function() if state.track>0 then choose(state.track+1,true) end end)
repeatBtn.Activated:Connect(function()
    state.repeatMode=(state.repeatMode+1)%3
    repeatBtn.Text=({"顺序","单曲","随机"})[state.repeatMode+1]
    sound.Looped=state.repeatMode==1
end)
bind(sound.Ended,function()
    if not alive or #state.tracks==0 then return end
    V.paused=false
    if state.repeatMode==2 then choose(math.random(1,#state.tracks),true)
    elseif state.repeatMode==0 and state.track<#state.tracks then choose(state.track+1,true)
    else playbackState() end
end)
local function formatTime(t)
    t=math.max(0,math.floor(t or 0)); return string.format("%d:%02d",math.floor(t/60),t%60)
end
local tick=0
bind(RunService.Heartbeat,function(dt)
    tick+=dt
    if tick<.15 then return end
    tick=0
    elapsed.Text=formatTime(sound.TimePosition); duration.Text=formatTime(sound.TimeLength)
    if not sliderDrag then setSeek(sound.TimeLength>0 and sound.TimePosition/sound.TimeLength or 0) end
    playbackState()
end)

-- Layout follows the live safe-area dimensions, with integer final offsets.
pageLayouts.editor=function(w,h)
    local y=eHead(w,h); rect(newTabBtn,w-78,0,78,32)
    local short=h<265 or V.shortLayout
    local toolH=short and 34 or 40
    local panelH=math.max(0,h-y-toolH-7)
    local tabH=short and 31 or 41
    local footH=panelH<100 and 0 or (short and 21 or 27)
    rect(editorPanel,0,y,w,panelH)
    rect(V.tabStrip,0,0,w,tabH); rect(V.tabRule,0,tabH-1,w,1)
    local metaW=compact and 0 or 54
    V.editorMeta.Visible=metaW>0; rect(V.editorMeta,w-metaW-8,0,metaW,tabH)
    rect(tabs,7,short and 2 or 5,w-metaW-14,tabH-(short and 3 or 7))
    local nextTabHeight=short and 27 or 34
    if V.tabHeight~=nextTabHeight then V.tabHeight=nextTabHeight; renderTabs() end
    rect(V.editorArea,0,tabH,w,panelH-tabH-footH)
    V.editorBottom.Visible=footH>0
    rect(V.editorBottom,0,panelH-footH,w,footH); rect(V.editorFootRule,0,0,w,1)
    rect(editFoot,10,0,w-20,footH); rect(lineCount,10,0,w-20,footH)
    rect(tools,0,h-toolH,w,toolH)
    local x=0
    for i,b in ipairs(toolbar) do local bw=i==1 and (compact and 100 or 110) or 56; rect(b,x,0,bw,toolH-4); x+=bw+6 end
    tools.CanvasSize=UDim2.fromOffset(x,toolH)
    scheduleMeasure()
end
pageLayouts.scripts=function(w,h)
    local y=sHead(w,h); rect(localSearch,0,y,w,36); rect(fileList,0,y+44,w,h-y-44)
end
pageLayouts.cloud=function(w,h)
    local y=clHead(w,h)
    rect(cloudSearch,0,y,w,34)
    rect(V.diagnosticList,0,y+41,w,h-y-41)
    local columns=w>=480 and 4 or 2
    local rows=math.ceil(4/columns)
    local tileW=math.max(0,math.floor((w-30)/columns))
    local tileH=48
    local panelH=29+rows*tileH+24
    V.metricPanel.Size=UDim2.new(1,-6,0,panelH)
    for i,item in ipairs(V.metricValues) do
        local row=math.floor((i-1)/columns); local column=(i-1)%columns
        rect(item.tile,12+column*tileW,28+row*tileH,tileW-3,tileH)
        rect(item.name,0,0,tileW-6,15)
        item.value.TextSize=columns==2 and 18 or 20
        rect(item.value,0,16,tileW-6,28)
    end
    rect(V.metricNote,12,panelH-20,w-30,16)
end
pageLayouts.console=function(w,h)
    local y=cHead(w,h)
    local short=h<200
    rect(clearLog,w-58,0,58,30)
    rect(V.captureButton,w-154,0,90,30)
    if w>=465 then
        rect(filters,0,y,310,34)
        rect(V.consoleSearch,318,y,w-318,32)
        y+=40
    else
        rect(filters,0,y,w,34); y+=37
        rect(V.consoleSearch,0,y,w,30); y+=35
    end
    filters.CanvasSize=UDim2.fromOffset(306,34)
    filters.ScrollingEnabled=filters.AbsoluteSize.X<306
    filters.ScrollBarImageTransparency=filters.ScrollingEnabled and .35 or 1
    rect(V.consolePanel,0,y,w,h-y)
    V.consoleCount.Visible=not short
    rect(V.consoleCount,8,2,w-16,18)
    local top=short and 7 or 22
    logList.Position=UDim2.fromOffset(8,top); logList.Size=UDim2.new(1,-16,1,-top-7)
end
pageLayouts.settings=function(w,h)
    local y=seHead(w,h); rect(settingList,0,y,w,h-y)
end
pageLayouts.music=function(w,h)
    local y=mHead(w,h); rect(musicScroll,0,y,w,h-y)
    local short=h<265 or V.shortLayout
    local narrow=w<390
    local album=short and 55 or (compact and 72 or 96)
    local pad=short and 9 or 15
    rect(art,pad,pad,album,album)
    for i,ring in ipairs(V.rings) do
        local inset=math.round(album*(i==1 and .13 or .24))
        rect(ring,inset,inset,album-inset*2,album-inset*2)
    end
    rect(note,(album-30)/2,(album-30)/2,30,30)
    local titleX=pad+album+13
    rect(V.trackKicker,titleX,pad+1,w-titleX-20,14)
    rect(nowTitle,titleX,pad+17,w-titleX-20,24)
    nowTitle.TextSize=compact and 15 or 17
    rect(nowSub,titleX,pad+39,w-titleX-20,20)
    local progressY=pad+album+9
    rect(elapsed,pad,progressY+4,43,20)
    rect(duration,w-6-pad-43,progressY+4,43,20)
    local seek=now:FindFirstChild("SeekSlider")
    rect(seek,pad+46,progressY,w-6-pad*2-92,28)
    local controlsY=progressY+32
    local playSize=short and 35 or 44
    local ctrlH=playSize
    rect(playerControls,pad,controlsY,math.min(190,w-2*pad-6),ctrlH)
    rect(prev,0,(ctrlH-34)/2,34,34); rect(V.prevIcon,8,8,18,18)
    rect(play,39,0,playSize,playSize)
    rect(V.playIcon,(playSize-20)/2,(playSize-20)/2,20,20)
    rect(V.pauseIcon,(playSize-20)/2,(playSize-20)/2,20,20)
    rect(nextBtn,44+playSize,(ctrlH-34)/2,34,34); rect(V.nextIcon,8,8,18,18)
    rect(repeatBtn,83+playSize,(ctrlH-34)/2,54,34)
    local area=now:FindFirstChild("VolumeSlider")
    if narrow then
        local volumeY=controlsY+ctrlH+6
        rect(volumeLabel,pad,volumeY+3,32,24)
        rect(area,pad+42,volumeY,w-6-pad*2-42,30)
        now.Size=UDim2.new(1,-6,0,volumeY+30+pad)
    else
        rect(volumeLabel,w-6-pad-118,controlsY+(ctrlH-24)/2,32,24)
        rect(area,w-6-pad-78,controlsY+(ctrlH-30)/2,78,30)
        now.Size=UDim2.new(1,-6,0,controlsY+ctrlH+pad)
    end
end

local minimized=false
local drag
local offset=Vector2.zero
local target=Vector2.zero
local function positionWindow(w,h)
    local v=root.AbsoluteSize
    return Vector2.new(math.round(math.clamp((v.X-w)/2+offset.X,0,math.max(0,v.X-w))),
        math.round(math.clamp((v.Y-h)/2+offset.Y,0,math.max(0,v.Y-h))))
end
layout=function()
    if not alive then return end
    local v=root.AbsoluteSize
    if v.X<=0 or v.Y<=0 then return end
    V.stopFade()
    local landscape=v.X>v.Y*1.35
    local touch=V.touch or (UIS.TouchEnabled and v.Y<740)
    local edge=touch and 8 or 12
    local availW,availH=math.max(0,v.X-edge*2),math.max(0,v.Y-edge*2)
    -- Use viewport fractions on phones and a cap on desktop, not a fixed reference canvas.
    local w=math.min(1080,availW,math.max(math.min(availW,400),math.round(v.X*(touch and .88 or .86))))
    local h=math.min(650,availH,math.max(math.min(availH,330),math.round(v.Y*(touch and .87 or .86))))
    local short=h<400 or (touch and landscape and h<550)
    V.shortLayout=short
    compact=w<690
    local labels=w>=600
    local sideW=labels and (short and 132 or 172) or 50
    local headH=short and 43 or 56
    local footH=settings.status and (short and 24 or 30) or 0
    local bodyH=math.max(0,h-headH-footH)
    V.navLabelsVisible=labels
    cancel(window)
    target=positionWindow(w,h)
    rect(window,target.X,target.Y,w,h)
    if minimized then window.Visible=false end
    rect(header,0,0,w,headH); rect(border,0,headH-1,w,1); rect(V.sheen,1,0,w-2,1)
    local logoSize=short and 29 or (compact and 31 or 36)
    rect(logo,10,(headH-logoSize)/2,logoSize,logoSize)
    rect(logoIcon,(logoSize-26)/2,(logoSize-26)/2,26,26)
    brand.TextSize=compact and 12 or 14
    subtitle.Visible=not short and w>440
    rect(brand,logoSize+20,subtitle.Visible and 10 or 0,110,subtitle.Visible and 20 or headH)
    rect(subtitle,logoSize+20,31,145,14)
    V.versionBg.Visible=not short and w>=610; rect(V.versionBg,190,(headH-21)/2,48,21); rect(version,0,0,48,21)
    V.statusDot.Visible=not short and w>=610; V.statusText.Visible=V.statusDot.Visible
    rect(V.statusDot,w-169,(headH-6)/2,6,6); rect(V.statusText,w-156,0,100,headH)
    rect(minimize,w-45,math.round((headH-34)/2),34,34)
    rect(sidebar,0,headH,sideW,bodyH)
    rect(sideRule,sideW-1,0,1,bodyH)
    local miniH=bodyH>=180 and (labels and 44 or 40) or 0
    local navH=math.max(0,bodyH-miniH-(miniH>0 and 8 or 0))
    rect(navScroll,0,0,sideW-1,navH)
    local itemH=short and 34 or 41
    local gap=short and 2 or 4
    local y=short and 4 or 10
    V.workLabel.Visible=labels and not short; V.mediaLabel.Visible=labels and not short
    if V.workLabel.Visible then rect(V.workLabel,12,y,sideW-22,16); y+=22 end
    for i,d in ipairs(defs) do
        if i==6 and V.mediaLabel.Visible then y+=6; rect(V.mediaLabel,12,y,sideW-22,16); y+=21 end
        local k=d[1]; local b=navs[k]; rect(b,5,y,sideW-11,itemH)
        rect(navIcons[k],labels and 8 or (sideW-11-20)/2,(itemH-20)/2,20,20)
        navLabels[k].Visible=labels
        navLabels[k].TextSize=short and 12 or 13
        rect(navLabels[k],34,0,sideW-46,itemH)
        rect(b:FindFirstChild("Indicator"),0,7,2,itemH-14)
        y+=itemH+gap
    end
    navScroll.CanvasSize=UDim2.fromOffset(0,math.max(navH,y+2))
    navScroll.ScrollingEnabled=y+2>navH
    navScroll.ScrollBarImageTransparency=navScroll.ScrollingEnabled and .35 or 1
    mini.Visible=miniH>0
    if mini.Visible then
        rect(mini,5,bodyH-miniH-4,sideW-11,miniH)
        rect(V.miniCover,labels and 5 or 3,5,30,30); rect(miniIcon,5,5,20,20)
        local wideMini=labels and sideW>=155
        miniTitle.Visible=labels; V.miniState.Visible=wideMini
        V.miniPlay.Visible=wideMini
        rect(miniTitle,40,wideMini and 5 or 0,sideW-(wideMini and 87 or 53),wideMini and 17 or miniH)
        rect(V.miniState,40,23,sideW-87,14)
        rect(V.miniPlay,sideW-43,7,26,30)
    end
    local padX=short and 10 or (compact and 12 or 20)
    local padY=short and 8 or (compact and 12 or 18)
    V.pageX=padX; V.pageY=padY
    rect(workspace,sideW,headH,w-sideW,bodyH)
    pw=math.max(0,w-sideW-padX*2); ph=math.max(0,h-headH-footH-padY-(short and 8 or 16))
    for k,p in pairs(pages) do
        cancel(p)
        rect(p,padX,padY,pw,ph)
        if pageLayouts[k] then pageLayouts[k](pw,ph) end
    end
    footer.Visible=settings.status
    rect(footer,0,h-footH,w,footH); rect(footRule,0,0,w,1)
    rect(foot,10,0,118,footH); rect(metricsLabel,compact and 115 or 140,0,120,footH)
    rect(modeLabel,w-105,0,95,footH); modeLabel.Visible=w>400
    local lp=V.launchPos or Vector2.new(v.X-62,math.max(8,v.Y*.28))
    V.launchPos=Vector2.new(math.clamp(lp.X,0,math.max(0,v.X-44)),math.clamp(lp.Y,0,math.max(0,v.Y-44)))
    rect(launcher,V.launchPos.X,V.launchPos.Y,44,44)
    rect(launchIcon,8,8,28,28)
end
-- Keep a page's margin when sliding in. Replace origin with the current inset.
go=function(key,instant)
    if not pages[key] or (key==activePage and not instant) then return end
    V.stopFade()
    code:ReleaseFocus()
    activePage=key
    if key=="console" and V.drawLogs then V.drawLogs() end
    if key=="cloud" and V.refreshDiagnosticTools then V.refreshDiagnosticTools(); V.renderMetrics() end
    local px,py=V.pageX or 10,V.pageY or 8
    for k,p in pairs(pages) do
        cancel(p); p.Visible=k==key
        p.Position=UDim2.fromOffset(px,py)
        if k==key and not instant and settings.motion then
            p.Position=UDim2.fromOffset(px+12,py)
            animate(p,.28,{Position=UDim2.fromOffset(px,py)})
            V.fade(p,.65,1,.24)
        end
    end
    for k,b in pairs(navs) do
        animate(b,instant and 0 or .14,{BackgroundColor3=k==key and T.active or T.side})
        navLabels[k].TextColor3=k==key and T.text or T.sub
        b:FindFirstChild("Indicator").Visible=k==key
    end
end
local transition=0
local function showWindow(on)
    transition+=1; local id=transition
    V.stopFade()
    minimized=not on; launcher.Visible=not on
    cancel(window)
    if on then
        window.Visible=true
        if settings.motion then
            window.Position=UDim2.fromOffset(target.X,target.Y+18)
            animate(window,.28,{Position=UDim2.fromOffset(target.X,target.Y)})
            V.fade(window,.35,1,.28)
        else window.Position=UDim2.fromOffset(target.X,target.Y) end
    else
        code:ReleaseFocus()
        if settings.motion then
            animate(window,.18,{Position=UDim2.fromOffset(target.X,target.Y+18)})
            V.fade(window,1,.15,.18,function()
                if alive and transition==id and minimized then window.Visible=false end
            end)
        else window.Visible=false end
    end
end
minimize.Activated:Connect(function() showWindow(false) end)
launcher.Activated:Connect(function()
    if not V.launchMoved then showWindow(true) end
end)
launcher.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        V.launchMoved=false
        V.launchDrag={input=i,start=Vector2.new(i.Position.X,i.Position.Y),origin=V.launchPos or Vector2.zero}
    end
end)
header.Active=true
header.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        if i.Position.X>=minimize.AbsolutePosition.X-4 then return end
        if minimized then return end
        V.stopFade(); cancel(window); drag={input=i,start=Vector2.new(i.Position.X,i.Position.Y),offset=offset}
    end
end)
bind(UIS.InputChanged,function(i)
    local ld=V.launchDrag
    if ld and (i==ld.input or (ld.input.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        local delta=Vector2.new(i.Position.X,i.Position.Y)-ld.start
        if delta.Magnitude>7 then V.launchMoved=true end
        if V.launchMoved then
            local vp=root.AbsoluteSize; local p=ld.origin+delta
            V.launchPos=Vector2.new(math.round(math.clamp(p.X,0,math.max(0,vp.X-44))),math.round(math.clamp(p.Y,0,math.max(0,vp.Y-44))))
            launcher.Position=UDim2.fromOffset(V.launchPos.X,V.launchPos.Y)
        end
    elseif sliderDrag and (i==sliderDrag.input or (sliderDrag.input.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        sliderDrag.move(i.Position.X)
    elseif drag and (i==drag.input or (drag.input.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        offset=drag.offset+Vector2.new(i.Position.X,i.Position.Y)-drag.start
        target=positionWindow(window.AbsoluteSize.X,window.AbsoluteSize.Y)
        window.Position=UDim2.fromOffset(target.X,target.Y)
    end
end)
bind(UIS.InputEnded,function(i)
    if V.launchDrag and i==V.launchDrag.input then
        V.launchDrag=nil
        task.delay(.15,function() if alive and not V.launchDrag then V.launchMoved=false end end)
    end
    if sliderDrag and i==sliderDrag.input then sliderDrag=nil end
    if drag and i==drag.input then drag=nil end
end)
bind(UIS.InputBegan,function(i,processed)
    if not processed and i.KeyCode==Enum.KeyCode.RightControl and not UIS:GetFocusedTextBox() then showWindow(minimized) end
end)
bind(root:GetPropertyChangedSignal("AbsoluteSize"),layout)
gui.Destroying:Connect(function()
    alive=false; drag=nil; sliderDrag=nil; V.launchDrag=nil
    V.stopFade()
    for o in pairs(tweens) do cancel(o) end
    for _,c in ipairs(links) do c:Disconnect() end
    table.clear(links); sound:Stop(); sound:Destroy()
end)

addTab("Untitled 1","")
drawFiles(); drawSongs(); V.refreshDiagnosticTools(); V.renderMetrics(); log("info","Relax UI native 0.4 ready")
layout(); go("editor",true)
