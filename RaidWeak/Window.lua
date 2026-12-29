local _,R=...
local main,detail,edit,status,pageNum,none,options,findBtn
local dayButton,periodButton,nativeButton,dayMenu,periodMenu,shield
local dayOrder={0,1,2,3,4,5,6,7,8,11,10}
local function closeMenus()
    if shield then shield:Hide();dayMenu:Hide();periodMenu:Hide() end
end
local intent,intentTabs,dock,nameLabel,jobLabel=1,{}
local raid,day,slot,page,style=1,0,-1,1,0
local styleTabs,fonts={},{}
local choose,resize,arrangeEdit
local outlined={}
local function setSize(l,n)
    local flags=(outlined[l] and R.db.theme=="light") and "OUTLINE" or ""
    l:SetFont(STANDARD_TEXT_FONT,n,flags)
end
local function track(l,size)
    local base=size or 12
    fonts[l]=base
    setSize(l,math.min(18,math.max(10,R.db.size+base-12)))
end
local pages,perPage=1,9
local raidTabs,dayTabs,periodTabs,lines={},{},{},{}
local accent={.26,.90,.73}
local white,dim,gold={.93,.96,.98},{.63,.69,.75},{1,.8,.46}
local dark,light={.052,.062,.076},{.093,.107,.128}
local alternate={.072,.085,.10}
local classInk={.93,.96,.98}
local border,fill,menuBorder={.31,.36,.40},{.105,.125,.145},{.27,.31,.35}
local daylight={
    [dark]={.795,.82,.845}, [light]={.73,.77,.80}, [alternate]={.835,.858,.88},
    [white]={.066,.116,.165}, [dim]={.15,.22,.28},
    [menuBorder]={.46,.53,.59},
    [border]={.425,.485,.545}, [fill]={.86,.875,.89}
}
local selected={.59,.66,.71}
local function isLight() return R.db.theme=="light" end
local function tone(key) return isLight() and daylight[key] or key end
local paints={}
local function onTheme(fn)
    paints[#paints+1]=fn
    fn()
end
local function paintTexture(t,key,alpha)
    onTheme(function()
        local c=tone(key)
        t:SetColorTexture(c[1],c[2],c[3],alpha or 1)
    end)
end
-- Class, gold and user-selected accent hues are independent of the theme.
local function applyInk(l,key)
    local outline=isLight() and (key==classInk or key==gold or key==accent)
    if outline~=(outlined[l] or false) then
        outlined[l]=outline
        if l.GetFont then
            local _,size=l:GetFont()
            if size then setSize(l,size) else track(l,fonts[l]) end
        else track(l,fonts[l]) end
    end
    l:SetTextColor(unpack(tone(key)))
end
local function paintText(l,key)
    local shadow=l.GetShadowColor and l.SetShadowColor and {l:GetShadowColor()}
    onTheme(function()
        applyInk(l,key)
        if shadow and #shadow==4 then
            if isLight() then l:SetShadowColor(0,0,0,0) else l:SetShadowColor(unpack(shadow)) end
        end
    end)
end
local function block(f,x,y,w,h,tint,alpha)
    local t=f:CreateTexture(nil,"BACKGROUND")
    t:SetPoint("TOPLEFT",x,-y);t:SetSize(w,h)
    paintTexture(t,tint,alpha)
    return t
end
-- Draw inputs above the panel background with a thin, contrasting border.
local function field(f,x,y,w,h)
    for i,layer in ipairs({"BORDER","ARTWORK"}) do
        local t=f:CreateTexture(nil,layer)
        t:SetPoint("TOPLEFT",x+i-1,-y-i+1)
        t:SetSize(w-2*(i-1),h-2*(i-1))
        paintTexture(t,i==1 and border or fill)
    end
end
local function label(f,text,x,y,w,h,size,tint,align)
    local l=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    l:SetPoint("TOPLEFT",x,-y);l:SetSize(w,h)
    track(l,size)
    l:SetJustifyH(align or "LEFT");l:SetWordWrap(false)
    paintText(l,tint or white);l:SetText(text)
    return l
end
local function area(kind,parent,x,y,w,h)
    local f=CreateFrame(kind,nil,parent)
    f:SetPoint("TOPLEFT",x,-y);f:SetSize(w,h)
    return f
end
local function button(parent,title,x,y,w,h,click,styled)
    local b=area("Button",parent,x,y,w,h)
    local eu=EllesmereUI
    if styled and eu and eu.MakeStyledButton and eu.WB_COLOURS then
        local ok,_,_,l=pcall(eu.MakeStyledButton,b,title,12,eu.WB_COLOURS,click)
        if ok and l and l.SetFont then
            track(l,12);b.caption=l
            -- Leave the external skin intact. Its native button handles input.
            local face=area("Frame",b,0,0,w,h)
            face:EnableMouse(false)
            face:SetFrameLevel(b:GetFrameLevel()+3)
            block(face,0,0,w,h,light)
            local caption=label(face,title,0,0,w,h,12,white,"CENTER")
            b:HookScript("OnEnter",function() applyInk(caption,accent) end)
            b:HookScript("OnLeave",function() applyInk(caption,white) end)
            onTheme(function() if isLight() then face:Show() else face:Hide() end end)
            b:SetScript("OnClick",click);return b
        end
    end
    local bg=block(b,0,0,w,h,light)
    local stripe=block(b,0,h-2,w,2,accent)
    local cap=label(b,title,0,0,w,h,12,white,"CENTER")
    b.caption=cap
    function b:Paint(on,text)
        self.selected=on
        if text and (text~=self.lastCaption or self.lastSize~=R.db.size) then
            self.lastCaption,self.lastSize=text,R.db.size
            cap:SetText(text)
            if cap.GetUnboundedStringWidth then
                setSize(cap,R.db.size)
                local full=cap:GetUnboundedStringWidth()
                if full>w-4 then
                    setSize(cap,math.max(10,math.floor(R.db.size*(w-4)/full)))
                end
            end
        end
        if on then
            if isLight() then bg:SetColorTexture(selected[1],selected[2],selected[3],1)
            else bg:SetColorTexture(accent[1]*.19,accent[2]*.19,accent[3]*.19,1) end
            applyInk(cap,accent);stripe:Show()
        else
            local c=tone(light)
            bg:SetColorTexture(c[1],c[2],c[3],1)
            applyInk(cap,white);stripe:Hide()
        end
    end
    b:Paint(false)
    b:SetScript("OnClick",click)
    b:SetScript("OnEnter",function() applyInk(cap,accent) end)
    b:SetScript("OnLeave",function() b:Paint(b.selected) end)
    return b
end
local function menuEntry(parent,y,title,click)
    local b=button(parent,title,4,y,260,31,click)
    b.caption:ClearAllPoints()
    b.caption:SetPoint("TOPLEFT",b,"TOPLEFT",12,0)
    b.caption:SetSize(172,31);b.caption:SetJustifyH("LEFT")
    b.count=label(b,"",186,0,62,31,12,dim,"RIGHT")
    for _,rect in ipairs({{0,0,260,1},{0,30,260,1},{0,1,1,29},{259,1,1,29}}) do
        local t=b:CreateTexture(nil,"BORDER")
        t:SetPoint("TOPLEFT",rect[1],-rect[2]);t:SetSize(rect[3],rect[4])
        paintTexture(t,menuBorder)
    end
    function b:Update(on,n)
        self:Paint(on)
        self.count:SetText("["..(n or 0).."]")
        applyInk(self.count,on and accent or dim)
    end
    return b
end
-- A single clamped parent keeps both panels on screen at every UI scale.
local function layout(pair)
    local width=pair and 1354 or 850
    local scale=math.min(1,(UIParent:GetWidth()-12)/width,(UIParent:GetHeight()-12)/700)
    dock:SetSize(width,700)
    dock:SetScale(scale)
end
local function panel(name,w,h)
    local f=CreateFrame("Frame",name,dock)
    f:Hide();f:SetFrameStrata("DIALOG");f:SetSize(w,h);f:EnableMouse(true);f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart",function() dock:StartMoving() end)
    f:SetScript("OnDragStop",function() dock:StopMovingOrSizing() end)
    block(f,0,0,w,h,dark,.99);block(f,0,0,w,2,accent);block(f,0,44,w,1,light)
    button(f,"×",w-40,9,26,26,function() f:Hide() end)
    UISpecialFrames[#UISpecialFrames+1]=name
    return f
end

local function makeDetail()
    local f=panel("RaidWeakPost",494,551)
    detail=f
    f:SetPoint("TOPLEFT",main,"TOPRIGHT",10,0)
    f:SetScript("OnShow",function() layout(true) end)
    f.title=label(f,"",16,6,426,33,15,accent)
    f.name=label(f,"",16,48,462,28,14,classInk)
    label(f,"모집글",16,79,120,24,12,dim)
    f.hint=label(f,"",130,79,347,24,12,gold,"RIGHT")
    field(f,16,108,462,161)
    local scroll=area("ScrollFrame",f,26,117,404,143)
    local child=CreateFrame("Frame",nil,scroll);child:SetSize(404,143)
    scroll:SetScrollChild(child)
    local body=label(child,"",0,0,401,0,13)
    body:SetJustifyV("TOP");body:SetWordWrap(true);body:SetSpacing(3)
    if body.SetNonSpaceWrap then body:SetNonSpaceWrap(true) end
    local function move(delta)
        local y=scroll:GetVerticalScroll()-delta*46
        scroll:SetVerticalScroll(math.max(0,math.min(y,child:GetHeight()-143)))
    end
    scroll:EnableMouseWheel(true);scroll:SetScript("OnMouseWheel",function(_,d) move(d) end)
    button(f,"▲",439,116,30,30,function() move(1) end)
    button(f,"▼",439,231,30,30,function() move(-1) end)
    f.jobTitle=label(f,"모집 직업",16,274,380,22,12,dim)
    field(f,16,298,462,32)
    f.jobs=label(f,"",26,299,442,30,12,classInk)
    f.jobs:SetWordWrap(true)
    label(f,"구하지 않는 직업",16,335,440,22,12,dim)
    field(f,16,359,462,32)
    f.excluded=label(f,"",26,360,442,30,12,classInk)
    f.excluded:SetWordWrap(true)
    label(f,"분배 규칙",16,396,320,22,12,dim)
    field(f,16,420,462,33)
    f.rule=label(f,"",26,421,442,31,12,gold)
    local bar=area("Frame",f,16,458,462,33)
    label(bar,"분류 보정",0,0,90,33,12,dim)
    field(bar,94,0,290,33)
    local input=area("EditBox",bar,101,1,276,31)
    input:SetAutoFocus(false);track(input);paintText(input,white)
    local function apply()
        input:ClearFocus()
        local new=R.Correct(f.key,input:GetText())
        if new then
            style=0
            choose(new.raid,new.day,new.slot)
            f:Display(new);f:Show()
        end
    end
    input:SetScript("OnEnterPressed",apply)
    input:SetScript("OnEscapePressed",function() input:ClearFocus() end)
    f:SetScript("OnHide",function() input:ClearFocus();layout(false) end)
    button(bar,"적용",390,0,72,33,apply,true)
    button(f,"저장된 내용 전송",16,496,227,39,function() R.Whisper(f.key,true) end,true)
    button(f,"귓속말",251,496,227,39,function() R.Whisper(f.key,false) end,true)
    function f:Display(row)
        local at=row.display
        self.title:SetText(R.raids[row.raid].."  /  "..row.dayName.."  /  "..at)
        self.name:SetText((row.intent==3 and "작성자   " or row.intent==2 and "지원자   " or "공대장   ")..R.LeaderText(row))
        self.jobTitle:SetText(row.intent==2 and "지원 직업" or "모집 직업")
        local a={}
        if row.chat then a[#a+1]=(isLight() and "|cff005b50" or "|cff6bdfbe").."[파티찾기 채널]|r\n"..row.chat.text end
        if row.lfg then a[#a+1]=(isLight() and "|cff224c92" or "|cff8dbdfb").."[내장 파티찾기]|r\n"..row.lfg.text end
        local text=table.concat(a,"\n\n")
        if row.lfg then
            bar:Show()
            if self.key~=row.key or self.lastID~=row.lfg.id then input:SetText(row.lfg.manual or "") end
            self.lastID=row.lfg.id
            self.hint:SetText(row.lfg.locked and "보호된 글 포함 · 아래에서 분류 보정 가능" or "")
        else bar:Hide();self.hint:SetText("") end
        if self.key~=row.key or self.raw~=text or self.font~=R.db.size then
            body:SetText(text)
            child:SetHeight(math.max(143,body:GetStringHeight()+10))
            scroll:SetVerticalScroll(0)
        end
        self.raw,self.key,self.font=text,row.key,R.db.size
        for _,entry in ipairs({{self.jobs,R.ClassText(row.jobs)},{self.excluded,R.ClassText(row.excluded)},{self.rule,R.RuleText(row.rule)}}) do
            local font,value=entry[1],entry[2]
            font:SetText(value~="" and value or "—")
            local n=R.db.size
            setSize(font,n)
            if font.GetUnboundedStringWidth then
                while n>10 and ((font==self.rule and font:GetUnboundedStringWidth()>font:GetWidth()) or font:GetStringHeight()>font:GetHeight()) do
                    n=n-1;setSize(font,n)
                end
            end
        end
    end
end
local function showPost(row)
    if not detail then makeDetail() end
    detail:Display(row);detail:Show();detail:Raise()
end
local function clickLine(b,which)
    local down=b.pressedKey
    b.pressedKey=nil
    if not b.key or (down and down~=b.key) then return end
    local row=R.Lookup(b.key)
    if not row then return end
    if IsControlKeyDown() then R.Whisper(b.key,which=="LeftButton")
    elseif which=="LeftButton" then showPost(row) end
end
local function closePost() if detail then detail:Hide() end end
local function fits(label)
    if label.IsTruncated and label:IsTruncated() then return false end
    local measure=label.GetUnboundedStringWidth or label.GetStringWidth
    return measure(label)<=label:GetWidth()
end
-- Only clip the list label. The original name remains the whisper target.
local function fitLeader(label,row,text)
    local width=label:GetWidth()
    if label.lastName==text and label.nameSize==R.db.size and
       label.nameWidth==width and label.nameTheme==R.db.theme then return end
    label.lastName,label.nameSize,label.nameWidth,label.nameTheme=text,R.db.size,width,R.db.theme
    label:SetText(text)
    if fits(label) or R.Locked(row.leader) then return end
    local ends={}
    for stop in row.leader:gmatch("[%z\1-\127\194-\244][\128-\191]*()") do ends[#ends+1]=stop-1 end
    local low,high=0,#ends
    while low<high do
        local mid=math.floor((low+high+1)/2)
        label:SetText(R.LeaderText(row,row.leader:sub(1,ends[mid])))
        if fits(label) then low=mid else high=mid-1 end
    end
    label:SetText(R.LeaderText(row,row.leader:sub(1,ends[low] or 0)))
end
-- Keep whole coloured job tokens and reserve room for the ellipsis.
local function fitJobs(label,text)
    if fits(label) then return end
    local lastGood="..."
    for stop in text:gmatch("|r()") do
        local candidate=text:sub(1,stop-1).."..."
        label:SetText(candidate)
        if not fits(label) then break end
        lastGood=candidate
    end
    label:SetText(lastGood)
end
local function draw()
    if not main or not main:IsShown() then return end
    local rows,counts,days,periods,types,totals=R.Select(raid,day,slot,style,intent)
    for i=1,2 do intentTabs[i]:Paint(day~=9 and intent==i,R.intents[i].."   "..totals[i]) end
    nameLabel:SetText(day==9 and "작성자" or intent==2 and "지원자" or "공대장")
    jobLabel:SetText(day==9 and "직업·특성" or intent==2 and "지원 직업" or "모집 직업")
    styleTabs[0]:Paint(day~=9 and style==0,"전체   "..(types[0] or 0))
    for i=1,3 do styleTabs[i]:Paint(day~=9 and style==i,R.styles[i].."   "..types[i]) end
    for i,b in ipairs(raidTabs) do b:Paint(i==raid,R.raids[i].."   "..counts[i]) end
    for _,i in ipairs(dayOrder) do
        dayTabs[i]:Update(i==day,days[i])
    end
    for i=-1,4 do
        periodTabs[i]:Update(i==slot,periods[i])
    end
    nativeButton:Paint(day==9,"인게임 파티찾기  "..(days[9] or 0))
    dayButton:Paint(day~=9,"요일     "..(day==9 and "선택" or R.days[day] or "전체").."     ▼")
    local disabled=day==9 or day==11
    if disabled then
        periodButton:Disable()
        periodButton:Paint(false,"시간대     —")
        if isLight() then periodButton.caption:SetTextColor(.33,.40,.46) else periodButton.caption:SetTextColor(.45,.48,.53) end
    else
        periodButton:Enable()
        periodButton:Paint(true,"시간대     "..(R.periods[slot] or (slot==0 and "시간 미정" or "전체")).."     ▼")
    end
    pages=math.max(1,math.ceil(#rows/perPage));page=math.max(1,math.min(pages,page))
    pageNum:SetText(page.." / "..pages)
    if #rows==0 then
        none:SetText(day==9 and "인게임 등록글이 없어. 새로고침을 눌러 줘." or "선택한 조건에 맞는 채팅 글이 없어. 요일이나 시간대를 바꿔 봐.")
        if day==9 and R.statusTime and GetTime()-R.statusTime<12 then none:SetText(R.status) end
        none:Show()
    else none:Hide() end
    for i,b in ipairs(lines) do
        local r=rows[(page-1)*perPage+i]
        b.key=r and r.key
        if r then
            local texts={r.rule.firstRun,R.LeaderText(r),r.rule.raidType or "-",r.dayName,r.display,r.rule.duration or "-",R.ClassText(r.jobs,true),R.RuleText(r.rule,true),r.source..(r.lfg and r.lfg.locked and " *" or "")}
            for j,l in ipairs(b.cells) do
                if j==2 then fitLeader(l,r,texts[j]) else l:SetText(texts[j]) end
                if j==7 then
                    fitJobs(l,texts[j])
                elseif j~=2 and l.GetUnboundedStringWidth then
                    local base=R.db.size
                    setSize(l,base)
                    local full=l:GetUnboundedStringWidth()
                    if full>l:GetWidth() then
                        setSize(l,math.max(10,math.floor(base*l:GetWidth()/full)))
                    end
                end
            end
            b:Show()
        else b:Hide() end
    end
    status:SetText(date("%H:%M"))
    if detail and detail:IsShown() then
        local row=R.Lookup(detail.key)
        if row then detail:Display(row) else detail:Hide() end
    end
end
local queued
function R.Invalidate()
    if queued or not main or not main:IsShown() then return end
    queued=true
    C_Timer.After(.2,function() queued=nil;draw() end)
end
function choose(r,d,t)
    closeMenus();closePost();options:Hide()
    raid,day,slot,page=r or raid,d or day,t or slot,1
    if day==9 then style=0;slot=0 elseif day==11 then slot=-1 end
    draw()
end
local function defaults()
    intent,style=1,0
    choose(1,0,-1)
end
local function menu(x,width,count)
    local h=8+count*32
    local m=area("Frame",main,x,205,width,h)
    m:SetFrameLevel(main:GetFrameLevel()+22)
    m:EnableMouse(true)
    field(m,0,0,width,h)
    m:Hide()
    return m
end
local function toggleMenu(m)
    local open=m:IsShown()
    closeMenus();options:Hide()
    if not open then shield:Show();m:Show() end
end
local function turn(step)
    page=page+step;draw()
end
-- Colours are still loaded from character settings, without a theme selector.
function R.RefreshTheme()
    for _,paint in ipairs(paints) do paint() end
    draw()
end
local function createToolbar()
    local title=label(main,"Raid Weak",16,5,126,34,18,accent)
    local version=label(main,"0.9.8",126,7,72,31,12,dim)
    local function alignVersion()
        version:ClearAllPoints()
        version:SetPoint("TOPLEFT",main,"TOPLEFT",22+math.ceil(title:GetStringWidth()),-7)
    end
    alignVersion()
    button(main,"기본값 전환",451,7,136,30,defaults)
    button(main,"옵션",595,7,80,30,function()
        closeMenus()
        if options:IsShown() then options:Hide() else options:Show() end
    end,true)
    findBtn=button(main,"새로고침",683,7,117,30,R.Search,true)
    local function tooltip(self)
        GameTooltip:SetOwner(self,"ANCHOR_BOTTOM")
        GameTooltip:SetText("인게임 파티찾기를 새로고침 합니다.",1,1,1)
        GameTooltip:Show()
    end
    local function untooltip() GameTooltip:Hide() end
    if findBtn.HookScript then
        findBtn:HookScript("OnEnter",tooltip);findBtn:HookScript("OnLeave",untooltip)
    else
        findBtn:SetScript("OnEnter",tooltip);findBtn:SetScript("OnLeave",untooltip)
    end
    options=area("Frame",main,439,44,236,44)
    options:SetFrameLevel(main:GetFrameLevel()+15);options:EnableMouse(true)
    field(options,0,0,236,44)
    label(options,"글자 크기",10,6,88,32,12,white)
    local sizeLabel=label(options,R.db.size.." pt",133,6,60,32,12,accent,"CENTER")
    resize=function(delta)
        R.db.size=math.max(10,math.min(18,R.db.size+delta))
        for l,base in pairs(fonts) do track(l,base) end
        sizeLabel:SetText(R.db.size.." pt")
        alignVersion();arrangeEdit();draw()
    end
    button(options,"−",100,6,32,32,function() resize(-1) end)
    button(options,"+",194,6,32,32,function() resize(1) end)
    options:Hide()
end
local function create()
    R.db.size=math.max(10,math.min(18,math.floor(tonumber(R.db.size) or 12)))
    if EllesmereUI and EllesmereUI.GetAccentColor then
        local ok,r,g,b=pcall(EllesmereUI.GetAccentColor)
        if ok and type(r)=="number" and type(g)=="number" and type(b)=="number" then accent[1],accent[2],accent[3]=r,g,b end
    end
    dock=CreateFrame("Frame","RaidWeakDock",UIParent)
    dock:SetFrameStrata("DIALOG");dock:SetMovable(true);dock:SetClampedToScreen(true)
    dock:SetPoint("CENTER");layout(false)
    dock:RegisterEvent("DISPLAY_SIZE_CHANGED");dock:RegisterEvent("UI_SCALE_CHANGED")
    dock:SetScript("OnEvent",function() layout(detail and detail:IsShown()) end)
    main=panel("RaidWeakBoard",850,700)
    main:SetPoint("TOPLEFT",dock,"TOPLEFT",0,0)
    main:SetScript("OnHide",function() closeMenus();closePost();edit:ClearFocus();options:Hide() end)
    createToolbar()
    for i=1,2 do
        intentTabs[i]=button(main,"",16+(i-1)*411,52,407,33,function()
            intent=i
            choose(nil,day==9 and 0 or day,day==9 and -1 or slot)
        end)
    end
    for i=1,3 do
        raidTabs[i]=button(main,"",16+(i-1)*274,91,270,34,function() choose(i) end)
    end
    for pos,i in ipairs({0,2,1,3}) do
        styleTabs[i]=button(main,"",16+(pos-1)*206,131,200,33,function()
            style=i
            choose(nil,day==9 and 0 or day,day==9 and -1 or slot)
        end)
    end
    dayButton=button(main,"",16,170,268,33,function() toggleMenu(dayMenu) end)
    periodButton=button(main,"",291,170,268,33,function()
        if day~=9 and day~=11 then toggleMenu(periodMenu) end
    end)
    nativeButton=button(main,"",566,170,268,33,function()
        if day==9 then choose(nil,0,-1) else choose(nil,9,0) end
    end)
    shield=area("Button",main,0,204,850,496)
    shield:SetFrameLevel(main:GetFrameLevel()+19)
    shield:SetScript("OnClick",closeMenus)
    shield:EnableMouseWheel(true);shield:SetScript("OnMouseWheel",closeMenus)
    shield:Hide()
    dayMenu=menu(16,268,#dayOrder)
    periodMenu=menu(291,268,6)
    for pos,i in ipairs(dayOrder) do
        dayTabs[i]=menuEntry(dayMenu,4+(pos-1)*32,R.days[i] or "전체",function() choose(nil,i,-1) end)
    end
    for i=-1,4 do
        periodTabs[i]=menuEntry(periodMenu,4+(i+1)*32,R.periods[i] or (i==0 and "시간 미정" or "전체"),function() choose(nil,day,i) end)
    end
    local columns={{"초행",4,40},{"공대장",50,164},{"유형",220,60},{"요일",286,58},{"출발",350,80},
        {"탐수",436,55},{"모집 직업",497,130},{"분배",633,114},{"출처",753,62}}
    for i,col in ipairs(columns) do
        local l=label(main,col[1],16+col[2],206,col[3],34,12,dim,i==1 and "CENTER" or "LEFT")
        if i==2 then nameLabel=l elseif i==7 then jobLabel=l end
    end
    none=label(main,"",16,372,818,64,13,dim,"CENTER")
    none:SetWordWrap(true)
    local list=area("Frame",main,16,240,818,360)
    list:EnableMouseWheel(true);list:SetScript("OnMouseWheel",function(_,d) turn(d>0 and -1 or 1) end)
    for i=1,perPage do
        local b=area("Button",list,0,(i-1)*40,818,39);lines[i]=b
        block(b,0,0,818,39,i%2==1 and light or alternate)
        local hi=b:CreateTexture(nil,"HIGHLIGHT");hi:SetAllPoints();paintTexture(hi,accent,.13)
        b.cells={}
        for j,col in ipairs(columns) do
            local ink=(j==2 or j==7) and classInk or (j==8 and gold or (j==9 and dim or white))
            b.cells[j]=label(b,"",col[2],0,col[3],39,12,ink,j==1 and "CENTER" or "LEFT")
        end
        b.cells[2]:SetWordWrap(false)
        if b.cells[2].SetMaxLines then b.cells[2]:SetMaxLines(1) end
        b.cells[7]:SetWordWrap(false)
        b:SetScript("OnMouseDown",function(self) self.pressedKey=self.key end)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp");b:SetScript("OnClick",clickLine)
    end
    status=label(main,"",17,598,455,32,12,dim)
    local elapsed=0
    main:SetScript("OnUpdate",function(_,delta)
        elapsed=elapsed+delta
        if elapsed>=1 then
            elapsed=0;status:SetText(date("%H:%M"))
            if R.nextExpiry and time()>=R.nextExpiry then R.Expire();draw() end
        end
    end)
    label(main,"* 보호된 글 포함",475,598,164,32,12,dim,"RIGHT")
    button(main,"<",644,598,36,32,function() turn(-1) end)
    pageNum=label(main,"",683,598,110,32,12,white,"CENTER")
    button(main,">",798,598,36,32,function() turn(1) end)
    block(main,0,636,850,1,light)
    local caption=label(main,"보낼 귓속말 내용",16,648,178,40,12)
    local box=area("Frame",main,120,649,340,38)
    block(box,0,0,340,38,light);block(box,0,37,340,1,accent,.5)
    arrangeEdit=function()
        box:ClearAllPoints();box:SetPoint("TOPLEFT",main,"TOPLEFT",16+math.ceil(caption:GetStringWidth())+6,-649)
    end
    arrangeEdit()
    edit=area("EditBox",box,8,1,324,36)
    edit:SetAutoFocus(false);track(edit);paintText(edit,white)
    edit:SetText(R.db.whisper or "");edit:SetCursorPosition(0)
    edit:SetScript("OnTextChanged",function(self) R.db.whisper=self:GetText() end)
    edit:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    label(main,"Ctrl + 좌클릭   저장 내용 전송",534,642,307,25,12,dim)
    label(main,"Ctrl + 우클릭   귓속말 창 열기",534,668,307,25,12,dim)
end
function R.FocusMessage() edit:SetFocus() end
function R.Toggle()
    if not main then create() end
    if main:IsShown() then main:Hide();return end
    R.Expire();R.CheckChannels()
    main:Show()
    draw()
    R.RequestOnOpen()
end
SLASH_RAIDWEAK1="/raidweak"
SLASH_RAIDWEAK2="/공대모집"
SlashCmdList.RAIDWEAK=function(arg)
    if R.Compact(arg or "")=="진단" then R.Diagnose() else R.Toggle() end
end
