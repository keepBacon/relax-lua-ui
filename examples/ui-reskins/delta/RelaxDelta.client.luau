--!nonstrict
-- Relax UI / Delta visual prototype 0.1
-- Native Roblox client UI. Place this LocalScript in StarterPlayerScripts.
-- No executor, injection, remote code retrieval, or arbitrary code execution.
-- Original implementation; design reference: preview.html (V0.3).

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
    panel = Color3.fromHex("#0F0F11"), side = Color3.fromHex("#131315"),
    tile = Color3.fromHex("#17171A"), hover = Color3.fromHex("#1E1E22"),
    active = Color3.fromHex("#26262B"), stroke = Color3.fromHex("#2A2A30"),
    field = Color3.fromHex("#0A0A0C"), text = Color3.fromHex("#EDEDEF"),
    sub = Color3.fromHex("#A3A3AB"), muted = Color3.fromHex("#767680"),
    accent = Color3.fromHex("#F2F2F3"), ink = Color3.fromHex("#0F0F11"),
    green = Color3.fromHex("#78DC96"), warn = Color3.fromHex("#F2C24F"),
    red = Color3.fromHex("#FF7070"),
}
local settings = { motion = true, status = true, font = 14 }
local alive, links = true, {}
local tweens = setmetatable({}, { __mode = "k" })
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
    if t then t:Cancel(); tweens[o] = nil end
end
local function animate(o, duration, props)
    cancel(o)
    if not settings.motion or duration == 0 then
        for k,v in pairs(props) do o[k] = v end
        return
    end
    local t = TweenService:Create(o, TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    tweens[o] = t
    t:Play()
end
local function rect(o, x, y, w, h)
    o.Position = UDim2.fromOffset(math.round(x), math.round(y))
    o.Size = UDim2.fromOffset(math.max(0, math.round(w)), math.max(0, math.round(h)))
end
local function corner(o, r)
    new("UICorner", { CornerRadius = UDim.new(0, r or 7) }, o)
end
local function outline(o, color)
    new("UIStroke", { Color = color or T.stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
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
    b.MouseEnter:Connect(function()
        animate(b, .12, { BackgroundColor3 = primary and T.sub or T.hover })
    end)
    b.MouseLeave:Connect(function() animate(b, .12, { BackgroundColor3 = base }) end)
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
        if o:IsA("GuiObject") then o:Destroy() end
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
local sound = new("Sound", { Name = "RelaxDeltaMusic", Volume = .6 }, SoundService)
local window = frame(root,T.panel,14); outline(window); window.ClipsDescendants = true
local header = frame(window,T.panel)
local border = frame(header,T.stroke)
local logo = frame(header,T.accent,9)
local logoIcon=icon(logo,"brand",T.ink,26); rect(logoIcon,4,4,26,26)
local brand = label(header,"RELAX UI",15,T.text,true)
local subtitle = label(header,"DELTA / INTERFACE",10,T.sub,true)
local version = label(header,"V0.1 NATIVE",10,T.sub,false,true)
local minimize = button(header,"—",nil)
local sidebar = frame(window,T.side)
local navScroll = scroll(sidebar)
local sideRule = frame(sidebar,T.stroke)
local workspace = frame(window); workspace.ClipsDescendants = true
local footer = frame(window,T.panel)
local footRule = frame(footer,T.stroke)
local foot = label(footer,"RELAX UI / DELTA",10,T.sub,true)
local metricsLabel = label(footer,"Ln 1 · 14 px",11,T.sub,false,true)
local modeLabel = label(footer,"NATIVE PREVIEW",10,T.sub,false,true)
modeLabel.TextXAlignment = Enum.TextXAlignment.Right
local launcher = button(root,"",nil,true)
launcher.Visible = false
local launchIcon=icon(launcher,"brand",T.ink,28); rect(launchIcon,10,10,28,28)

local toastBox = frame(root,T.tile,7); outline(toastBox)
toastBox.Visible=false; toastBox.ZIndex=20
local toastText=label(toastBox,"",13,T.text); toastText.TextWrapped=true; toastText.ZIndex=21
toastText.Size=UDim2.new(1,-20,1,0); toastText.Position=UDim2.fromOffset(10,0)
local toastId=0
local function toast(message)
    if not alive then return end
    toastId+=1
    local id=toastId
    toastText.Text=tostring(message); toastBox.Visible=true
    local w=math.min(340,math.max(160,root.AbsoluteSize.X-24))
    rect(toastBox,math.max(8,root.AbsoluteSize.X-w-12),math.max(8,root.AbsoluteSize.Y-58),w,46)
    toastBox.BackgroundTransparency=.18
    animate(toastBox,.16,{BackgroundTransparency=0})
    task.delay(2.4,function()
        if alive and toastId==id then toastBox.Visible=false end
    end)
end

local defs={
    {"editor","编辑器","brand"},{"scripts","本地脚本","file"},{"cloud","云端脚本","cloud"},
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
    local eyebrow=label(p,string.format("WORKSPACE / %02d",index),10,T.sub,true,true)
    local head=label(p,title,19,T.text,true)
    local details=label(p,desc,12,T.sub)
    pages[key]=p
    return p, function(w,h)
        rect(eyebrow,0,0,w,13)
        rect(head,0,14,w,25)
        rect(details,0,39,w,17)
        local short = h < 290
        eyebrow.Visible=not short; details.Visible=not short
        if short then rect(head,0,0,w,25) end
        return short and 32 or 64
    end
end
local go
for i,d in ipairs(defs) do
    local key=d[1]
    local b=new("TextButton",{Text="",AutoButtonColor=false,BackgroundColor3=T.side,BorderSizePixel=0},navScroll)
    corner(b,7)
    local bar=frame(b,T.accent,1); bar.Name="Indicator"; bar.Visible=false
    navs[key]=b; navIcons[key]=icon(b,d[3],T.text,20)
    navLabels[key]=label(b,d[2],13,T.sub)
    b.Activated:Connect(function() go(key) end)
end
local mini = button(navScroll,"",function() go("music") end)
local miniIcon=icon(mini,"music",T.text,20)
local miniTitle=label(mini,"未选择音乐",11,T.sub)

-- Editor: a genuine TextBox, line gutter and independent scroll container.
-- Text remains native, with integer font sizes; no CanvasGroup/UIScale.
local ep,eHead=makePage("editor","编辑器","原生文本编辑 · 多标签页",1)
local newTabBtn=button(ep,"+ 新建",nil)
local tabs=scroll(ep,Enum.ScrollingDirection.X)
local editorPanel=frame(ep,T.field,8); outline(editorPanel); editorPanel.ClipsDescendants=true
local editorScroll=scroll(editorPanel,Enum.ScrollingDirection.XY)
local gutter=label(editorScroll,"1",settings.font,T.muted,false,true)
gutter.TextXAlignment=Enum.TextXAlignment.Right; gutter.TextYAlignment=Enum.TextYAlignment.Top
gutter.TextTruncate=Enum.TextTruncate.None
local code = new("TextBox",{Name="Code",BackgroundTransparency=1,BorderSizePixel=0,Text="",
    MultiLine=true,ClearTextOnFocus=false,TextWrapped=false,TextScaled=false,TextSize=settings.font,
    TextColor3=T.text,Font=Enum.Font.Code,TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top},editorScroll)
local editFoot=label(ep,"Luau · UTF-8",11,T.sub,false,true)
local lineCount=label(ep,"1 line",11,T.sub,false,true); lineCount.TextXAlignment=Enum.TextXAlignment.Right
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
end
local function measure()
    if not alive then return end
    local raw=code.Text
    local lines=string.split(raw,"\n")
    local nums=table.create(#lines)
    local width=0
    local fontSize=settings.font
    local pitch=TextService:GetTextSize("M",fontSize,Enum.Font.Code,Vector2.new(100000,100000)).Y
    pitch=math.max(fontSize,pitch)
    for i,s in ipairs(lines) do
        nums[i]=tostring(i)
        width=math.max(width,TextService:GetTextSize(s,fontSize,Enum.Font.Code,Vector2.new(100000,100000)).X)
    end
    gutter.Text=table.concat(nums,"\n")
    local height=math.max(editorScroll.AbsoluteWindowSize.Y-24,#lines*pitch+18)
    local gw=math.max(38,#tostring(#lines)*fontSize*.65+12)
    rect(gutter,3,9,gw-8,height)
    rect(code,gw+9,9,math.max(editorScroll.AbsoluteWindowSize.X-gw-21,width+28),height)
    editorScroll.CanvasSize=UDim2.fromOffset(gw+math.max(editorScroll.AbsoluteWindowSize.X-gw,width+45),height+19)
    lineCount.Text=tostring(#lines).." lines"; cursorStatus()
end
local function scheduleMeasure()
    if measurePending or not alive then return end
    measurePending=true
    task.defer(function() measurePending=false; if alive then measure() end end)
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
    for i,t in ipairs(state.tabs) do
        local tile=frame(tabs,t.id==state.active and T.active or T.tile,6); outline(tile)
        local w=math.clamp(math.round(TextService:GetTextSize(t.name,12,Enum.Font.GothamMedium,Vector2.new(500,100)).X)+52,100,190)
        rect(tile,x,0,w,34)
        local open=button(tile,t.name,function() state.active=t.id; renderEditor() end)
        open.TextTruncate=Enum.TextTruncate.AtEnd
        rect(open,2,2,w-30,30)
        local close=button(tile,"×",function()
            local was=state.active==t.id
            for j,v in ipairs(state.tabs) do if v.id==t.id then table.remove(state.tabs,j); break end end
            if #state.tabs==0 then addTab(); return end
            if was then state.active=state.tabs[math.max(1,math.min(i,#state.tabs))].id end
            renderEditor()
        end)
        rect(close,w-26,2,24,30)
        x+=w+6
    end
    tabs.CanvasSize=UDim2.fromOffset(x,34)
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
bind(code:GetPropertyChangedSignal("CursorPosition"),cursorStatus)
bind(editorScroll:GetPropertyChangedSignal("AbsoluteWindowSize"),scheduleMeasure)
newTabBtn.Activated:Connect(function() addTab() end)

-- Console only reports actions taken within this preview.
local cp,cHead=makePage("console","控制台","仅展示本地预览状态",4)
local filters=frame(cp)
local logList=scroll(cp); list(logList,3)
local clearLog=button(cp,"清空",nil)
local filterButtons={}
local function drawLogs()
    clearRows(logList)
    for _,e in ipairs(state.logs) do
        if state.filter=="all" or e.kind==state.filter then
            local l=label(logList,e.time.."  "..e.msg,12,T[e.kind] or T.text,false,true)
            l.Size=UDim2.new(1,-7,0,0); l.AutomaticSize=Enum.AutomaticSize.Y
            l.TextWrapped=true; l.TextTruncate=Enum.TextTruncate.None
        end
    end
    task.defer(function()
        if alive then logList.CanvasPosition=Vector2.new(0,math.max(0,logList.AbsoluteCanvasSize.Y-logList.AbsoluteWindowSize.Y)) end
    end)
end
local function log(kind,msg)
    table.insert(state.logs,{kind=kind,msg=tostring(msg),time=os.date("%H:%M:%S")})
    if #state.logs>150 then table.remove(state.logs,1) end
    drawLogs()
end
for i,d in ipairs({{"all","全部"},{"info","信息"},{"warn","警告"},{"red","错误"}}) do
    local b=button(filters,d[2],function()
        state.filter=d[1]
        for k,o in pairs(filterButtons) do o.TextColor3=k==d[1] and T.accent or T.sub end
        drawLogs()
    end)
    rect(b,(i-1)*60,0,54,32); filterButtons[d[1]]=b
end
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
tool("执行 · 预览",function()
    log("info","Preview action: "..(currentTab() and currentTab().name or "").." (no execution)")
    toast("预览按钮：不会执行代码")
end,true)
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

-- Offline cloud page: only original visual search affordance, no network requests.
local cl,clHead=makePage("cloud","云端脚本","保留搜索布局 · 离线预览",3)
local cloudSearch=input(cl,"搜索脚本")
local cloudResult=label(cl,"离线预览：未连接远程脚本服务。",13,T.sub)
cloudResult.TextWrapped=true; cloudResult.TextTruncate=Enum.TextTruncate.None
local function cloudQuery()
    cloudResult.Text="离线预览：未发送查询。\n"..cloudSearch.Text
end
local cloudBtn=button(cl,"搜索",cloudQuery)
cloudSearch.FocusLost:Connect(function(enter) if enter then cloudQuery() end end)

-- Settings; actual values affect native UI.
local se,seHead=makePage("settings","设置","视觉与交互设置",5)
local settingList=scroll(se); list(settingList,7)
local function settingRow(title,desc)
    local row=frame(settingList,T.tile,7); row.Size=UDim2.new(1,-6,0,60); outline(row)
    local a=label(row,title,13,T.text,true); a.Position=UDim2.fromOffset(12,8); a.Size=UDim2.new(1,-130,0,20)
    local b=label(row,desc,11,T.sub); b.Position=UDim2.fromOffset(12,31); b.Size=UDim2.new(1,-130,0,18)
    return row
end
local layout
local function toggle(title,desc,key,changed)
    local row=settingRow(title,desc)
    local b=button(row,settings[key] and "开启" or "关闭",nil)
    b.Position=UDim2.new(1,-86,0,13); b.Size=UDim2.fromOffset(74,34)
    local function refresh()
        b.Text=settings[key] and "开启" or "关闭"
        b.TextColor3=settings[key] and T.accent or T.sub
    end
    b.Activated:Connect(function()
        settings[key]=not settings[key]; refresh()
        if changed then changed(settings[key]) end
    end)
    refresh()
end
toggle("流畅动画","Quint 缓动 / 不缩放文字","motion",function(v)
    if not v then
        for _,p in pairs(pages) do cancel(p); p.Position=UDim2.fromOffset(0,0) end
        cancel(window); if layout then layout() end
    end
end)
toggle("底部状态栏","显示编辑状态与字号","status",function() if layout then layout() end end)
local fontRow=settingRow("编辑器字号","固定整数像素 · 12–20")
local fontVal=label(fontRow,tostring(settings.font),13,T.text,true,true)
fontVal.TextXAlignment=Enum.TextXAlignment.Center; fontVal.Position=UDim2.new(1,-75,0,13); fontVal.Size=UDim2.fromOffset(32,34)
local function setFont(n)
    settings.font=math.clamp(n,12,20)
    fontVal.Text=tostring(settings.font); code.TextSize=settings.font; gutter.TextSize=settings.font
    scheduleMeasure()
end
local fontDown=button(fontRow,"−",function() setFont(settings.font-1) end); fontDown.Position=UDim2.new(1,-107,0,13); fontDown.Size=UDim2.fromOffset(30,34)
local fontUp=button(fontRow,"+",function() setFont(settings.font+1) end); fontUp.Position=UDim2.new(1,-41,0,13); fontUp.Size=UDim2.fromOffset(30,34)
local about=settingRow("Relax UI / Delta","Native UI prototype · 不连接执行环境")
local destroyBtn=button(about,"关闭界面",function() gui:Destroy() end)
destroyBtn.Position=UDim2.new(1,-96,0,13); destroyBtn.Size=UDim2.fromOffset(84,34)

-- Music: official Sound API, user-provided authorized Roblox audio asset IDs.
-- Browser local file access is deliberately not emulated.
local mp,mHead=makePage("music","音乐播放器","添加有权使用的 Roblox 音频资源 ID",6)
local musicScroll=scroll(mp); list(musicScroll,8)
local addRow=frame(musicScroll); addRow.Size=UDim2.new(1,-6,0,36)
local assetBox=input(addRow,"音频资源 ID（数字）"); assetBox.Size=UDim2.new(1,-76,1,0)
local addSong=button(addRow,"添加",nil); addSong.Position=UDim2.new(1,-70,0,0); addSong.Size=UDim2.fromOffset(70,36)
local now=frame(musicScroll,T.tile,9); now.Size=UDim2.new(1,-6,0,136); outline(now)
local art=frame(now,T.active,9); rect(art,12,12,52,52)
local note=icon(art,"music",T.text,26); rect(note,13,13,26,26)
local nowTitle=label(now,"未选择音乐",15,T.text,true); nowTitle.Position=UDim2.fromOffset(76,12); nowTitle.Size=UDim2.new(1,-88,0,25)
local nowSub=label(now,"添加音频资源 ID",11,T.sub); nowSub.Position=UDim2.fromOffset(76,37); nowSub.Size=UDim2.new(1,-88,0,20)
local elapsed=label(now,"0:00",11,T.sub,false,true); rect(elapsed,12,72,44,20)
local duration=label(now,"0:00",11,T.sub,false,true); duration.TextXAlignment=Enum.TextXAlignment.Right; duration.Position=UDim2.new(1,-54,0,72); duration.Size=UDim2.fromOffset(42,20)
local sliderDrag
local function slider(p,position,size,onChange,name)
    local area=new("TextButton",{Text="",AutoButtonColor=false,BackgroundTransparency=1,Position=position,Size=size},p)
    if name then area.Name=name end
    local track=frame(area,T.stroke,2); track.Position=UDim2.new(0,0,.5,-2); track.Size=UDim2.new(1,0,0,4)
    local fill=frame(track,T.accent,2)
    local knob=frame(area,T.accent,3); knob.AnchorPoint=Vector2.new(.5,.5); knob.Size=UDim2.fromOffset(6,14)
    local function set(v)
        v=math.clamp(v,0,1); fill.Size=UDim2.new(v,0,1,0); knob.Position=UDim2.new(v,0,.5,0)
    end
    local function pointer(x)
        local v=math.clamp((x-area.AbsolutePosition.X)/math.max(1,area.AbsoluteSize.X),0,1)
        set(v); onChange(v)
    end
    area.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            sliderDrag={input=i,move=pointer}; pointer(i.Position.X)
        end
    end)
    set(0)
    return set
end
local setSeek=slider(now,UDim2.fromOffset(59,67),UDim2.new(1,-118,0,30),function(v)
    if sound.IsLoaded and sound.TimeLength>0 then sound.TimePosition=v*sound.TimeLength end
end)
local volumeLabel=label(now,"音量",11,T.sub); volumeLabel.Position=UDim2.new(1,-126,0,103); volumeLabel.Size=UDim2.fromOffset(32,24)
local setVolume=slider(now,UDim2.new(1,-86,0,100),UDim2.fromOffset(74,30),function(v) sound.Volume=v end,"VolumeSlider"); setVolume(.6)
local playerControls=frame(now); rect(playerControls,12,99,190,30)
local prev=button(playerControls,"|<",nil); rect(prev,0,0,34,30)
local play=button(playerControls,"播放",nil,true); rect(play,39,0,48,30)
local nextBtn=button(playerControls,">|",nil); rect(nextBtn,92,0,34,30)
local repeatBtn=button(playerControls,"顺序",nil); rect(repeatBtn,131,0,54,30)
local playlistHead=label(musicScroll,"PLAYLIST",10,T.sub,true,true); playlistHead.Size=UDim2.new(1,-6,0,18)
local songs=frame(musicScroll); songs.Size=UDim2.new(1,-6,0,0); songs.AutomaticSize=Enum.AutomaticSize.Y
new("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},songs)
local choose,drawSongs
local function playbackState()
    play.Text=sound.IsPlaying and "暂停" or "播放"
    miniTitle.Text=state.tracks[state.track] and ("音频 "..state.tracks[state.track]) or "未选择音乐"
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
play.Activated:Connect(function()
    if state.track==0 then toast("请先添加音乐"); return end
    if sound.IsPlaying then sound:Pause() else sound:Resume(); if not sound.IsPlaying then sound:Play() end end
    playbackState()
end)
prev.Activated:Connect(function() if state.track>0 then choose(state.track-1,true) end end)
nextBtn.Activated:Connect(function() if state.track>0 then choose(state.track+1,true) end end)
repeatBtn.Activated:Connect(function()
    state.repeatMode=(state.repeatMode+1)%3
    repeatBtn.Text=({"顺序","单曲","随机"})[state.repeatMode+1]
    sound.Looped=state.repeatMode==1
end)
bind(sound.Ended,function()
    if not alive or #state.tracks==0 then return end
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
    rect(tabs,0,y,w,38)
    local bottom=46
    local editHeight=math.max(40,h-y-38-bottom-20)
    rect(editorPanel,0,y+40,w,editHeight); editorScroll.Size=UDim2.fromScale(1,1)
    rect(editFoot,2,y+40+editHeight,w-4,18); rect(lineCount,0,y+40+editHeight,w-2,18)
    rect(tools,0,h-40,w,40)
    local x=0
    for i,b in ipairs(toolbar) do local bw=i==1 and 104 or 56; rect(b,x,0,bw,34); x+=bw+6 end
    tools.CanvasSize=UDim2.fromOffset(x,38)
    scheduleMeasure()
end
pageLayouts.scripts=function(w,h)
    local y=sHead(w,h); rect(localSearch,0,y,w,36); rect(fileList,0,y+44,w,h-y-44)
end
pageLayouts.cloud=function(w,h)
    local y=clHead(w,h); rect(cloudSearch,0,y,w-80,36); rect(cloudBtn,w-72,y,72,36)
    rect(cloudResult,0,y+52,w,70)
end
pageLayouts.console=function(w,h)
    local y=cHead(w,h); rect(clearLog,w-62,0,62,32); rect(filters,0,y,w,34)
    rect(logList,0,y+42,w,h-y-42)
end
pageLayouts.settings=function(w,h)
    local y=seHead(w,h); rect(settingList,0,y,w,h-y)
end
pageLayouts.music=function(w,h)
    local y=mHead(w,h); rect(musicScroll,0,y,w,h-y)
    if w<342 then
        rect(playerControls,12,99,190,30); volumeLabel.Visible=false
        setVolume(sound.Volume)
        -- Volume slider remains visible in wider layouts; narrow layouts use separate row.
        now.Size=UDim2.new(1,-6,0,169)
        volumeLabel.Visible=true; volumeLabel.Position=UDim2.fromOffset(12,135)
        local area=now:FindFirstChild("VolumeSlider")
        if area then area.Position=UDim2.fromOffset(59,132); area.Size=UDim2.new(1,-71,0,30) end
    else
        now.Size=UDim2.new(1,-6,0,136); volumeLabel.Visible=true
        volumeLabel.Position=UDim2.new(1,-126,0,103)
        local area=now:FindFirstChild("VolumeSlider")
        if area then area.Position=UDim2.new(1,-86,0,100); area.Size=UDim2.fromOffset(74,30) end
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
    local short=v.Y<460
    local w=math.min(1120,math.max(0,v.X-(short and 12 or 24)))
    local h=math.min(690,math.max(0,v.Y-(short and 12 or 24)))
    compact=w<760 or short
    local sideW=compact and 54 or 176
    local headH=short and 44 or 58
    local footH=settings.status and 28 or 0
    cancel(window)
    target=positionWindow(w,h)
    rect(window,target.X,target.Y,w,h)
    if minimized then window.Visible=false end
    rect(header,0,0,w,headH); rect(border,0,headH-1,w,1)
    rect(logo,10,math.round((headH-34)/2),34,34)
    rect(brand,54,6,120,20); rect(subtitle,54,24,150,14)
    rect(version,220,0,120,headH); version.Visible=w>=470
    rect(minimize,w-45,math.round((headH-34)/2),34,34)
    rect(sidebar,0,headH,sideW,h-headH-footH)
    rect(sideRule,sideW-1,0,1,h-headH-footH)
    rect(navScroll,0,0,sideW-1,h-headH-footH)
    local itemH=short and 36 or 42
    local y=8
    for _,d in ipairs(defs) do
        local k=d[1]; local b=navs[k]; rect(b,5,y,sideW-11,itemH)
        rect(navIcons[k],compact and math.round((sideW-11-20)/2) or 10,math.round((itemH-20)/2),20,20)
        navLabels[k].Visible=not compact; rect(navLabels[k],40,0,sideW-55,itemH)
        rect(b:FindFirstChild("Indicator"),0,9,2,itemH-18)
        y+=itemH+5
    end
    mini.Visible=not compact
    if not compact then rect(mini,5,y+12,sideW-11,42); rect(miniIcon,9,11,20,20); rect(miniTitle,37,0,sideW-56,42); y+=62 end
    navScroll.CanvasSize=UDim2.fromOffset(0,y+4)
    local pad=short and 10 or 16
    rect(workspace,sideW,headH,w-sideW,h-headH-footH)
    pw=math.max(0,w-sideW-pad*2); ph=math.max(0,h-headH-footH-pad*2)
    for k,p in pairs(pages) do
        cancel(p)
        rect(p,pad,pad,pw,ph)
        if pageLayouts[k] then pageLayouts[k](pw,ph) end
    end
    footer.Visible=settings.status
    rect(footer,0,h-footH,w,footH); rect(footRule,0,0,w,1)
    rect(foot,10,0,140,footH); rect(metricsLabel,compact and 126 or 166,0,126,footH)
    rect(modeLabel,w-132,0,122,footH); modeLabel.Visible=w>385
    rect(launcher,math.max(0,v.X-60),12,48,48)
end
-- Keep a page's margin when sliding in. Replace origin with the current inset.
go=function(key,instant)
    if not pages[key] then return end
    activePage=key
    local pad=root.AbsoluteSize.Y<460 and 10 or 16
    for k,p in pairs(pages) do
        cancel(p); p.Visible=k==key
        p.Position=UDim2.fromOffset(pad,pad)
        if k==key and not instant and settings.motion then
            p.Position=UDim2.fromOffset(pad+12,pad)
            animate(p,.24,{Position=UDim2.fromOffset(pad,pad)})
        end
    end
    for k,b in pairs(navs) do
        animate(b,.12,{BackgroundColor3=k==key and T.active or T.side})
        navLabels[k].TextColor3=k==key and T.text or T.sub
        b:FindFirstChild("Indicator").Visible=k==key
    end
end
local transition=0
local function showWindow(on)
    transition+=1; local id=transition
    minimized=not on; launcher.Visible=not on
    cancel(window)
    if on then
        window.Visible=true
        if settings.motion then
            window.Position=UDim2.fromOffset(target.X,target.Y+12)
            animate(window,.24,{Position=UDim2.fromOffset(target.X,target.Y)})
        else window.Position=UDim2.fromOffset(target.X,target.Y) end
    else
        code:ReleaseFocus()
        if settings.motion then
            animate(window,.18,{Position=UDim2.fromOffset(target.X,target.Y+16)})
            task.delay(.19,function() if alive and transition==id and minimized then window.Visible=false end end)
        else window.Visible=false end
    end
end
minimize.Activated:Connect(function() showWindow(false) end)
launcher.Activated:Connect(function() showWindow(true) end)
header.Active=true
header.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
        if i.Position.X>=minimize.AbsolutePosition.X-4 then return end
        cancel(window); drag={input=i,start=Vector2.new(i.Position.X,i.Position.Y),offset=offset}
    end
end)
bind(UIS.InputChanged,function(i)
    if sliderDrag and (i==sliderDrag.input or (sliderDrag.input.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        sliderDrag.move(i.Position.X)
    elseif drag and (i==drag.input or (drag.input.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
        offset=drag.offset+Vector2.new(i.Position.X,i.Position.Y)-drag.start
        target=positionWindow(window.AbsoluteSize.X,window.AbsoluteSize.Y)
        window.Position=UDim2.fromOffset(target.X,target.Y)
    end
end)
bind(UIS.InputEnded,function(i)
    if sliderDrag and i==sliderDrag.input then sliderDrag=nil end
    if drag and i==drag.input then drag=nil end
end)
bind(UIS.InputBegan,function(i,processed)
    if not processed and i.KeyCode==Enum.KeyCode.RightControl and not UIS:GetFocusedTextBox() then showWindow(minimized) end
end)
bind(root:GetPropertyChangedSignal("AbsoluteSize"),layout)
gui.Destroying:Connect(function()
    alive=false; drag=nil; sliderDrag=nil
    for _,t in pairs(tweens) do t:Cancel() end
    for _,c in ipairs(links) do c:Disconnect() end
    table.clear(links); sound:Stop(); sound:Destroy()
end)

addTab("Untitled 1","-- Relax UI native preview\n-- This editor does not execute code.\n\nprint(\"Hello, world!\")\n")
drawFiles(); drawSongs(); log("info","Relax UI native preview ready")
layout(); go("editor",true)
