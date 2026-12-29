local _, R = ...
R.raids={"하이잘 산","지하굴","오닉시아"}
R.intents={"구인","구직"}
R.styles={"트라이","올킬","학원"}
R.days={"월","화","수","목","금","토","일","오늘","인게임 파티찾기","요일 미정","모출"}
R.periods={"오전 06–11","오후 12–17","저녁 18–23","야간 00–05"}

function R.Locked(text)
    return text and text:find("|K.-|k")~=nil
end
function R.Readable(text)
    return (text:gsub("|K.-|k"," "):gsub("||K.-||k"," "))
end
local function normalize(text)
    local t=text:gsub("\226\128[\139-\143]",""):gsub("\239\187\191",""):gsub("\194\160"," "):gsub("\226\128[\128-\138]"," ")
    t=t:gsub("（","("):gsub("）",")"):gsub("，",","):gsub("、",","):gsub("／","/"):gsub("：",":")
    return (t:gsub("\239\188([\144-\153])",function(v) return string.char(v:byte()-96) end))
end
function R.Plain(text)
    text=normalize(text):gsub("|cn[%w_]+:",""):gsub("|n"," "):gsub("【","["):gsub("】","]")
    return (text:gsub("|T.-|t"," "):gsub("|A.-|a"," "):gsub("|H.-|h(.-)|h","%1")
        :gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("{rt%d}"," "):gsub("　"," "))
end
function R.Compact(text)
    return (text:lower():gsub("%s+",""))
end
local function has(text,s) return text:find(s,1,true)~=nil end
function R.RaidFlags(text)
    local x=R.Compact(text):gsub("[%[%]()._%-]","")
    return has(x,"하이잘") or has(x,"하이쟐") or has(x,"하잘") or has(x,"hyjal"),has(x,"지하굴") or has(x,"지굴") or has(x,"지하심굴") or has(x,"신굴") or has(x,"지하10인") or has(x,"barrowdeeps") or has(x,"barrowdens") or has(x,"심굴"),has(x,"오닉") or has(x,"onyxia")
end

-- Parse characters rather than bytes when a Korean weekday is abbreviated.
local ids={}
for i=1,7 do ids[R.days[i]]=i end
local function chars(s)
    local t={}
    for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t+1]=c end
    return t
end
local function boundary(c)
    return not c or c:match("^%s$") or c:match("^%p$") or c=="ㆍ" or c=="·" or c=="~"
end
local function dayList(text,s)
    local days,marks={},{}
    local function mark(d,i)
        days[d]=true;marks[#marks+1]={d,i}
    end
    local raw=text:gsub("공대"," "):gsub("정규"," "):gsub("평일"," "):gsub("주말"," "):gsub("공팟"," "):gsub("일%s*요%s*일","일요일"):gsub("오%s*늘"," 오늘 "):gsub("금일"," 금일 "):gsub("매%s*주"," ")
    local tokens=chars(raw)
    local function nextChar(i)
        while tokens[i] and tokens[i]:match("%s") do i=i+1 end
        return i
    end
    local i=1
    while i<=#tokens do
        local n=ids[tokens[i]]
        local j=nextChar(i+1)
        local k=nextChar(j+1)
        local prev=tokens[i-1]
        if n and tokens[j]=="요" and tokens[k]=="일" then
            mark(n,i);i=k+1
        elseif n and tokens[j]=="요" and (boundary(tokens[j+1]) or (tokens[j+1] or ""):match("%d")) then
            mark(n,i);i=j+1
        elseif n and (boundary(prev) or prev=="주" or prev=="산" or prev=="굴" or prev=="잘" or prev=="아" or prev=="닉") then
            local z=i
            while ids[tokens[z+1]] do z=z+1 end
            local after=tokens[z+1]
            if boundary(after) or (after or ""):match("%d") or after=="오" or after=="저" or after=="밤" or after=="새" or after=="출" or after=="팟" or after=="반" or after=="모" or after=="트" or after=="학" or after=="올" then
                if not (z==i+1 and n==5 and tokens[z]=="일") then
                    for t=i,z do mark(ids[tokens[t]],t) end
                end
                i=z+1
            else i=i+1 end
        else i=i+1 end
    end
    if not next(days) then
        if has(s,"모출") then days[11]=true
        elseif has(s,"오늘") or has(s,"금일") then days[8]=true
        else days[10]=true end
    end
    local parts={}
    if #marks>1 then
        for j,p in ipairs(marks) do
            local last=marks[j+1] and (marks[j+1][2]-1) or #tokens
            parts[#parts+1]={day=p[1],text=table.concat(tokens,"",p[2],last)}
        end
    end
    return days,parts
end

local function numbers(text)
    -- Keep adjacent numbers separated: "100/10 20시", "20시30 100/10".
    local separated=text:gsub("(%d+)%s+(%d+)",function(a,b)
        return a..((#a==1 and #b==1) and "" or "!")..b
    end)
    return R.Compact(separated)
end
local meridians={"오전","오후","저녁","새벽","밤","아침","낮","am","pm"}
local function clock(s)
    s=s:gsub("저녘","저녁")
    s=s:gsub("：",":"):gsub("(%d%d?)시부터","%1시"):gsub("(%d%d?)~%d%d?시","%1시"):gsub("(%d%d?)%-%d%d?시","%1시"):gsub("시간","기간"):gsub("시작","개시점"):gsub("시드","분배")
    local best,hour,minute,alternate
    local function check(pos,h,m,explicit,compact)
        local padded=h:sub(1,1)=="0"
        h,m=tonumber(h),tonumber(m or "0")
        if not h or h>24 or not m or m>=60 or (h==24 and m~=0) then return end
        if (s:sub(pos-1,pos-1)):match("%d") then return end
        local mark=explicit
        if not mark then
            for _,word in ipairs(meridians) do
                if pos>#word and s:sub(pos-#word,pos-1)==word then mark=word;break end
            end
        end
        local dual=not mark and not padded and not compact and h>=1 and h<=12
        if mark=="오후" or mark=="저녁" or mark=="밤" or mark=="낮" or mark=="pm" then
            if h<12 then h=h+12 elseif h==12 and mark=="밤" then h=0 end
        elseif (mark=="오전" or mark=="새벽" or mark=="am") and h==12 then h=0 end
        if not best or pos<best then best,hour,minute,alternate=pos,h%24,m,dual and (h+12)%24 or nil end
    end
    local function suffixMark(rest)
        return rest:match("^(am)") or rest:match("^(pm)") or rest:match("^%(?(오전)") or rest:match("^%(?(오후)")
    end
    for pos,h,m,last in s:gmatch("()(%d%d?):(%d%d)()") do check(pos,h,m,suffixMark(s:sub(last))) end
    for pos,h,last in s:gmatch("()(%d%d?)시()") do
        local rest=s:sub(last)
        local m=not rest:match("^%d+[/%-]%d") and (rest:match("^(%d%d?)분") or rest:match("^(%d%d)%f[%D]") or (rest:match("^반") and "30")) or nil
        if not rest:match("^점") then check(pos,h,m,suffixMark(rest:gsub("^%d+분",""):gsub("^반",""))) end
    end
    for pos,h,m,last in s:gmatch("()(%d%d)(%d%d)()") do
        local suffix=s:sub(last)
        local before=s:sub(1,pos-1)
        if not before:match("[/%d]$") and not suffix:match("^[%d/]") and
           (suffix:match("^출") or suffix:match("^모") or suffix:match("^시") or suffix:match("^분") or
            ((m=="00" or m=="30" or m=="15" or m=="45") and not suffix:match("^골") and
             (tonumber(h)>=6 or before:match("오전$") or before:match("새벽$")))) then
            check(pos,h,m,nil,true)
        end
    end
    for pos,h,m in s:gmatch("()(%d%d?)%.(%d%d)출") do check(pos,h,m) end
    for pos,h in s:gmatch("()(%d%d?)출") do check(pos,h) end
    for _,word in ipairs(meridians) do
        for pos,h,tail in s:gmatch(word.."()(%d%d?)()") do
            local suffix=s:sub(tail)
            if not suffix:match("^%d") and not suffix:match("^시") and not suffix:match("^:") and not suffix:match("^인") then
                check(pos,h,suffix:match("^반") and "30",word)
            end
        end
    end
    for _,v in ipairs({{"자정",0},{"정오",12}}) do
        local pos=s:find(v[1],1,true)
        if pos and (not best or pos<best) then best,hour,minute,alternate=pos,v[2],0,nil end
    end
    if not hour then return 0,"시간 미정" end
    local function period(h) return h<6 and 4 or math.floor(h/6) end
    -- Keep both normalized times for filtering. Only the printed label
    -- uses the author's ambiguous hour, including half hours and minutes.
    local display
    if alternate then
        local raw=s:sub(best)
        display=raw:match("^%d%d?:%d%d") or raw:match("^%d%d?%.%d%d")
            or (raw:match("^%d%d?시반") and hour.."시 반")
            or raw:match("^%d%d?시%d%d?분")
            or (minute>0 and raw:match("^%d%d?시%d%d"))
            or hour.."시"
    end
    return period(hour),string.format("%02d:%02d",hour,minute),alternate and period(alternate),alternate and string.format("%02d:%02d",alternate,minute),display
end

local function rule(s)
    local a,b
    local q=s:gsub("：",":"):gsub("%d%d?:%d%d","!"):gsub("%d%d?시%d%d분","!"):gsub("골드","골"):gsub("(%d),(%d%d%d)","%1%2"):gsub("골/","/"):gsub("／","/")
    local explicit=has(q,"골팟") or has(q,"골드팟") or has(q,"골파티")
    if explicit or has(q,"-") then
        -- Keep date and hour ranges out of the gold price pair.
        q=q:gsub("골%-","-"):gsub("–","-"):gsub("－","-")
        q=q:gsub("(%d+)%-(%d+)()",function(x,y,pos)
            local suffix=q:sub(pos)
            if tonumber(x)>=(explicit and 20 or 30) and tonumber(x)>tonumber(y) and not suffix:match("^시")
                and not suffix:match("^탐") and not suffix:match("^일") and not suffix:match("^인") then
                return x.."/"..y
            end
            return x.."-"..y
        end)
    end
    for pos,v,w,last in q:gmatch("()(%d+)/(%d+)()") do
        local before=q:sub(pos-1,pos-1)
        -- A slash may start the next field. Only an unlabelled third
        -- number makes this a numeric sequence rather than a price pair.
        local suffix=q:sub(last)
        local third=suffix:match("^/%d") and not (suffix:match("^/%d+탐") or suffix:match("^/%d+시") or suffix:match("^/%d+인"))
        if not before:match("%d") and not q:sub(1,pos-1):match("%d/$") and not third and not suffix:match("^명") and not suffix:match("^인")
            and tonumber(w)>0 and tonumber(v)>tonumber(w) and (explicit or (tonumber(v)>=10 and (tonumber(v)>12 or (tonumber(v)==10 and tonumber(w)==5)))) then
            a,b=v,w;break
        end
    end
    if not a then
        a=q:match("시작가[:=]?(%d+)") or q:match("시작[:=]?(%d+)")
        b=q:match("레이스가[:=]?(%d+)") or q:match("레이스[:=]?(%d+)")
    end
    if explicit or (a and b) then return "골팟",a,b end
    if has(q,"주특입저득주") or has(q,"주특저득") or has(q,"주특입저득") then return "주특입저득주" end
    if has(q,"저득주") then return "저득주" end
    if has(q,"주팟") or has(q,"주사위") then return "주팟" end
    return "룰 미기재"
end

-- Each spec has its own ID and inherits its parent class colour.
local classes={
 {"WARRIOR","전사","전","c69b6d","전사"},
 {"PALADIN","성기사","기","f48cba","성기사 기사"},
 {"HUNTER","사냥꾼","냥","aad372","사냥꾼 냥꾼"},
 {"ROGUE","도적","도","fff468","도적"},
 {"PRIEST","사제","사","f0f0f0","사제"},
 {"SHAMAN","주술사","술","0070dd","주술사 술사"},
 {"MAGE","마법사","법","3fc7eb","마법사 법사"},
 {"WARLOCK","흑마법사","흑","9482c9","흑마법사 흑마술사 흑마"},
 {"DRUID","드루이드","드","ff7c0a","드루이드 드루"},
 {"TANK","탱커","탱","ff4545","탱커 메인탱 메인탱커 멘탱 부탱 서브탱"},
 {"HEALER","힐러","힐","ff4545","힐러"},
 {"MELEE","근딜","근딜","ff4545","근딜 근접딜러 근거리딜러 근거리딜 근접딜"},
 {"RANGED","원딜","원딜","ff4545","원딜 원거리딜러 원거리딜"},
 {"DAMAGE","딜러","딜","ff4545","딜러"}
}
R.classes=classes
local specs={
 {1,"방어","방전 전탱 탱전 방특 방특전사 탱전사"},{1,"분노","분전 분무 분무전사"},{1,"무기","무전"},
 {2,"보호","보기 보호기사 탱기사 탱성기사"},{2,"신성","신기 신성기사 힐기사 힐성기사 힐기"},{2,"징벌","징기 징벌기사"},
 {3,"야수","야냥 야수냥꾼"},{3,"사격","격냥 사격냥꾼"},{3,"생존","생냥 생존냥꾼"},
 {4,"전투","전투돚 전투도적"},{4,"암살","암살돚 암살도적"},{4,"잠행","잠행돚 잠행도적 잠행"},
 {5,"암흑","암사"},{5,"신성","신사"},{5,"수양","수사"},
 {6,"정기","정술 정기술사"},{6,"고양","고술 고양술사"},{6,"복원","복술 복원술사 힐술 힐술사 힐주술사"},
 {7,"비전","비법 비전법사"},{7,"화염","화법 화염법사"},{7,"냉기","냉법 냉기법사"},
 {8,"고통","고흑 고통흑마"},{8,"파괴","파흑 파괴흑마"},{8,"악마","악흑 악마흑마"},
 {9,"야성","야드 야탱 곰탱 야딜 야성드루"},{9,"회복","회드 회복드루 힐드 힐드루 힐드루이드"},{9,"조화","조드 조화드루"}
}
-- A role alone does not establish a particular talent build.
local hybrids={
    {1,"딜전사","딜전","딜전 전딜 전사딜"},
    {2,"딜기사","딜기","딜기 딜기사 딜성기사"},
    {9,"딜드루","딜드","딜드 딜드루 딜드루이드"},
    {9,"탱드루","탱드","탱드 탱드루 탱드루이드"},
    {5,"힐사","힐사","힐사 힐사제"},
    {6,"딜술사","딜술","딜술 딜술사 딜주술사"}
}
-- Display names do not replace full class identifiers used for matching.
local classLabels={"전사","기사","냥꾼","도적","사제","술사","법사","흑마","드루"}
local terms,initials,order={},{},{}
local reversed={}
local function addTerms(id,names)
    for word in names:gmatch("%S+") do
        terms[#terms+1]={word,id,table.concat(chars(word),"%s*")}
    end
end
for i=1,14 do
    local c=classes[i]
    initials[c[3]]=i
    if i<=9 then c.short=c[1]=="MAGE" and "법" or chars(c[2])[1];c.detail=classLabels[i] end
    order[#order+1]=i
    addTerms(i,c[5])
    for _,v in ipairs(specs) do
        if v[1]==i then
            local id=#classes+1
            local alias=v[3]:match("^%S+")
            classes[id]={c[1],v[2],chars(v[2])[1],c[4],nil,i,choice=#chars(alias)==2 and alias or v[2]}
            order[#order+1]=id
            addTerms(id,v[2]..c[2].." "..v[3])
            reversed[#reversed+1]={c[2],v[2],v[2]..c[2]}
        end
    end
    for _,v in ipairs(hybrids) do
        if v[1]==i then
            local id=#classes+1
            classes[id]={c[1],v[2],v[3],c[4],nil,i,choice=v[3]}
            order[#order+1]=id
            addTerms(id,v[4])
        end
    end
end
-- Preserve single-letter input aliases separately from display labels.
initials["근"],initials["원"]=12,13
local swaps={}
for _,role in ipairs({"탱","딜","힐"}) do
    swaps[role]={}
    for _,base in ipairs({"탱","딜","힐","근딜","원딜"}) do
        if role~=base then
            local id=#classes+1
            local caption=role.."스왑"..base
            classes[id]={"ROLE",caption,caption,"ff4545"}
            order[#order+1]=id
            swaps[role][base]=id
        end
    end
end
table.sort(terms,function(a,b) return #a[1]>#b[1] end)

-- Extract swap phrases first, so a preceding class cannot steal the next
-- role (e.g. "신기 딜스왑전사") and "전 딜" does not become a separate spec.
local roles={T={"탱",10},H={"힐",11},D={"딜",14}}
local function scanSwaps(words,mark)
    for code,role in pairs(roles) do words=words:gsub(role[1].."%s*스왑","\002"..code.."\003") end
    while true do
        local first,last,code=words:find("\002([THD])\003")
        if not first then break end
        local left,right=words:sub(1,first-1),words:sub(last+1)
        local prefix=left:match("[%(%[]%s*$")
        local head=left:gsub("[%(%[]%s*$",""):gsub("%s+$","")
        local rest=right:gsub("^%s*가능하신",""):gsub("^%s*가능한",""):gsub("^%s*가능",""):gsub("^[%s%(:%-]+","")
        local id
        if not prefix then
            for _,v in ipairs(terms) do
                local n=rest:match("^"..v[3].."()")
                if n then id=v[2];right=rest:sub(n);break end
            end
        end
        if not id and (prefix or not (rest:match("^딜") or rest:match("^힐") or rest:match("^탱"))) then
            for _,v in ipairs(terms) do
                local n=head:match("()"..v[3].."$")
                if n then id=v[2];left=head:sub(1,n-1);break end
            end
        end
        local role=roles[code][1]
        if not id and not prefix then
            for _,base in ipairs({"딜","탱","힐"}) do
                if rest:sub(1,#base)==base then
                    id=initials[base]
                    right=rest:sub(#base+1)
                    break
                end
            end
        end
        right=right:gsub("^[%s%)%]]+","")
        local combined=id and swaps[role][classes[id][3]]
        if combined and id>=10 and id<=14 then mark(combined,right)
        else mark(id or roles[code][2],right,role) end
        words=left.." / "..right
    end
    return words
end
local function jobGroup(text)
    local wanted,excluded={},{}
    local function mark(id,tail,swap)
        tail=tail:gsub("^[%s%(%[<:=]*","")
        if tail:match("^x") or tail:match("^구함x") or tail:match("^제외") or tail:match("^마감")
            or tail:match("^완료") or tail:match("^풀") or tail:match("^닫") then
            excluded[id]=swap or true;wanted[id]=nil
        elseif not excluded[id] then wanted[id]=swap or wanted[id] or true end
    end
    local words=text:lower():gsub("Ｘ","x"):gsub("ｘ","x"):gsub("×","x"):gsub("❌","x")
    words=words:gsub("골%s*드"," "):gsub("오%s*전"," "):gsub("상세보기"," "):gsub("링크보기"," ")
    for _,v in ipairs(reversed) do
        if has(words,v[1]) and has(words,v[2]) then words=words:gsub(v[1].."%s*%(%s*"..v[2].."%s*%)",v[3]) end
    end
    if has(words,"스왑") then words=scanSwaps(words,mark) end
    local flat=R.Compact(words)
    -- Consume longer words first so 흑마법사 never implies 마법사.
    for _,v in ipairs(terms) do
        if has(flat,v[1]) then
            local pos=1
            while true do
                local a,b=words:find(v[3],pos)
                if not a then break end
                mark(v[2],words:sub(b+1))
                pos=b+1
            end
            words=words:gsub(v[3]," / ")
        end
    end
    words=words:gsub("출발"," "):gsub("출"," "):gsub("시"," "):gsub("분"," "):gsub("모집"," "):gsub("구인"," "):gsub("구함"," "):gsub("구해요"," ")
    local single,group={},false
    for token,last in words:gmatch("([^%s%p%dx]+)()") do
        local list=chars(token)
        local ok=#list<=10
        for _,v in ipairs(list) do if not initials[v] then ok=false;break end end
        if ok then
            local tail=words:sub(last)
            for _,v in ipairs(list) do
                if #list>1 or v=="탱" or v=="딜" or v=="힐" or v=="냥" or v=="흑" or v=="법" or v=="술" or v=="도" or v=="드"
                    or tail:match("^%s*[%(%[]?%s*x") then
                    mark(initials[v],tail);group=true
                else single[initials[v]]=tail end
            end
        end
    end
    local first=next(single)
    if group or (first and next(single,first)) then
        for id,tail in pairs(single) do mark(id,tail) end
    end
    for id,c in ipairs(classes) do
        if c[6] then
            if excluded[c[6]] then wanted[id]=nil end
            if wanted[id] and wanted[c[6]]==true then wanted[c[6]]=nil end
        end
    end
    return wanted,excluded
end
-- Only neighbouring alternatives share an "or". Other jobs keep their
-- normal detail labels even if they are on the same line.
local function jobs(text)
    text=text:lower():gsub("스%s*왑","스왑"):gsub("스왚","스왑"):gsub("솹","스왑"):gsub("스왑%s*가능한","스왑")
    for _,v in ipairs({"힐","탱","딜"}) do
        text=text:gsub(v.."%s*샵",v.."스왑"):gsub(v.."%s*삽",v.."스왑")
    end
    if not text:find("%f[%a]or%f[%A]") then return jobGroup(text) end
    text=text:gsub("%f[%a]or%f[%A]","\001"):gsub("%s*\001%s*","\001")
    local flat=R.Compact(text)
    for _,term in ipairs(terms) do
        if has(flat,term[1]) then
            text=text:gsub("("..term[3]..")()",function(word,last)
                if text:sub(last,last+5)=="스왑" then return word end
                return term[1]
            end)
        end
    end
    text=text:gsub("스왑%s*가능%s*","스왑"):gsub("스왑%s+","스왑")
    for _,role in ipairs({"탱","힐","딜"}) do text=text:gsub(role.."%s+스왑",role.."스왑") end
    local w,x={},{}
    local function push(target,field,group)
        if next(group) then
            target[field]=target[field] or {}
            table.insert(target[field],group)
        end
    end
    local function normal(chunk)
        if chunk:match("[^%s%p]") then
            local a,b=jobGroup(chunk)
            push(w,"groups",a);push(x,"groups",b)
        end
    end
    local cursor=1
    for pos,expr,last in text:gmatch("()([^%s,;/+|]*\001[^%s,;/+|]*)()") do
        normal(text:sub(cursor,pos-1))
        local choices,skipped={},{}
        for part in expr:gmatch("[^\001]+") do
            -- Single-syllable healer shorthand is only meaningful in alternatives.
            part=part:gsub("^복([%dx]*)$","복술%1"):gsub("^회([%dx]*)$","회드%1")
            local a,b=jobGroup(part)
            push(choices,"alts",a);push(skipped,"alts",b)
        end
        push(w,"groups",choices);push(x,"groups",skipped)
        cursor=last
    end
    normal(text:sub(cursor))
    return w,x
end
-- Apply the same class/role colours in both themes.
local classFiles={}
for i=1,9 do classFiles[classes[i][1]]=true end
local function rgbFor(c)
    if not classFiles[c[1]] then return c[4] end
    local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[c[1]]
    if color and color.r and color.g and color.b then
        return string.format("%02x%02x%02x",math.floor(color.r*255+.5),math.floor(color.g*255+.5),math.floor(color.b*255+.5))
    end
    return c[4]
end
function R.LeaderText(row,name)
    name=name or row.leader
    for i=1,9 do
        local c=classes[i]
        if c[1]==row.class then return "|cff"..rgbFor(c)..name.."|r" end
    end
    return name
end
function R.ClassText(list,short,choice)
    local out={}
    if list and list.groups then
        for _,group in ipairs(list.groups) do out[#out+1]=R.ClassText(group,short) end
        return table.concat(out,short and " " or "  ")
    end
    if list and list.alts then
        for _,group in ipairs(list.alts) do out[#out+1]=R.ClassText(group,short,#list.alts>1) end
        return table.concat(out,short and "," or "or")
    end
    for _,i in ipairs(order) do
        local c=classes[i]
        if list and list[i] then
            local rgb=rgbFor(c)
            local title=short and (c.short or c[3]) or (choice and c.choice) or c.detail or c[2]
            if type(list[i])=="string" then
                if i>=10 and i<=14 then title=list[i].."스왑"
                else title=title.."("..list[i].."스왑)" end
            end
            out[#out+1]="|cff"..rgb..title.."|r"
        end
    end
    return #out>0 and table.concat(out,short and (#out>8 and "" or " ") or "  ") or (short and "—" or "")
end
local function keywords(text)
    return (R.Compact(R.Plain(R.Readable(text))):gsub("[%p]",""):gsub("·",""):gsub("ㆍ",""):gsub("…",""))
end
function R.IsQuest(text)
    local k=keywords(text)
    return has(k,"퀘스트") or has(k,"퀘팟") or has(k,"입장퀘") or has(k,"잡는퀘")
        or has(k,"오닉퀘") or has(k,"오닉시아퀘")
end
-- Source must already identify a raid, either in chat or by activity ID.
local function classifyIntent(s)
    if has(s,"들어갑니다") or has(s,"들어갈게요") or has(s,"참가합니다") or has(s,"지원합니다") or has(s,"갑니당") or has(s,"갑니닷") or has(s,"구직") or has(s,"갑니다") or has(s,"자리구") or has(s,"공대구함") or has(s,"공대구해") or has(s,"공대구합니다") or has(s,"레이드팀구")
        or has(s,"팟구해") or has(s,"팟구함") or has(s,"팟구합니다") or has(s,"참여희망") then return 2 end
    local before=s:match("^(.-)찾습니다") or s:match("^(.-)찾아요") or s:match("^(.-)찾아봅니다")
    if before then
        local subject=before:gsub("을$",""):gsub("를$","")
        for _,word in ipairs({"자리","공대","공격대","파티","팟","팀","길드","곳","막공","정공","반고정","고정"}) do
            if subject:sub(-#word)==word then return 2 end
        end
        if subject:match("%d+분$") or subject:match("%d+명$") or subject:match("한분$") or subject:match("두분$")
            or subject:match("가실분$") or subject:match("공대원$") or subject:match("신청자$") then return 1 end
        subject=subject:gsub("님$","")
        for _,term in ipairs(terms) do
            if subject:sub(-#term[1])==term[1] then return 1 end
        end
        if subject:match("탱$") or subject:match("딜$") or subject:match("힐$") then return 1 end
        if not has(s,"모집") and not has(s,"구인") and not has(s,"모십니다") then return 2 end
    end
    if has(s,"구인") or has(s,"모집") or has(s,"모십니다") then return 1 end
    if has(s,"찾아봅니다")
        or has(s,"가요") or has(s,"갈게요") or has(s,"가고싶") or has(s,"갈곳") then return 2 end
    return 1
end
-- Filter web addresses before WoW's link label markup is removed.
local domains={}
for t in ("com net org kr co io gg me gl ly to dev app tv xyz info link site cc so page club live us be cn jp ai sh gd pro biz online shop ru de uk eu io lol im"):gmatch("%a+") do domains[t]=true end
function R.HasURL(text)
    local s=R.Readable(text):lower():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("。","."):gsub("．","."):gsub("：",":"):gsub("／","/")
    if s:match("https?%s*:%s*/") or s:match("hxxps?://") or s:match("ftp://") or s:match("www%.%w")
        or s:match("|hurl:") or s:match("%d+%.%d+%.%d+%.%d+") or s:match("[%w%-]+%.[a-z][a-z]+/") then return true end
    for token in s:gmatch("[%w%-]+%.([a-z]+)%f[^a-z]") do if domains[token] then return true end end
    return false
end
local function raidType(s)
    if has(s,"길드") or has(s,"길공") then return "길공" end
    if has(s,"반고정") then return "반고정" end
    if has(s,"막공") then return "막공" end
    if has(s,"정공") or has(s,"고정") or has(s,"정규공대") then return "정공" end
end
local function duration(s)
    s=s:gsub("반고정","!")
    local value=s:match("(%d+%.%d+)탐") or s:match("(%d+[~%-]%d+)탐") or s:match("(%d+탐반)") or s:match("(%d+)탐")
    if value then return value:match("탐반$") and value or value.."탐" end
end
local function firstRun(s)
    s=s:gsub("Ｘ","x"):gsub("ｘ","x"):gsub("×","x"):gsub("❌","x")
    if has(s,"초행x") or has(s,"초행가능x") or has(s,"초행불가") then return "X" end
    return has(s,"초행가능") and "O" or "-"
end
function R.Parse(text)
    text=R.Plain(R.Readable(text))
    local s=R.Compact(text)
    local numeric=numbers(text)
    local slot,when,altSlot,altWhen,display=clock(numeric)
    local kind,open,raise=rule(numeric)
    local days,parts=dayList(text,s)
    local times,carry={},nil
    for i=#parts,1,-1 do
        local sub,at,other,second,label=clock(numbers(parts[i].text))
        if sub~=0 then carry={slot=sub,when=at,altSlot=other,altWhen=second,display=label} end
        times[parts[i].day]=carry
    end
    local styles={has(s,"트라이") or has(s,"헤딩"),has(s,"올킬"),has(s,"학원")}
    local wanted,excluded=jobs(text)
    local k=keywords(text)
    return {intent=classifyIntent(k),firstRun=firstRun(k),display=display,duration=duration(numeric),raidType=raidType(s),styles=styles,days=days,times=times,slot=slot,when=when,altSlot=altSlot,altWhen=altWhen,kind=kind,open=open,raise=raise,jobs=wanted,excluded=excluded}
end
function R.RuleText(p,short)
    if p.kind=="룰 미기재" then return "-" end
    if p.kind=="골팟" then
        if p.open and p.raise then
            if short then return "골팟 "..p.open.."/"..p.raise end
            return "골팟    시작가 "..p.open.."골드    레이스 "..p.raise.."골드"
        end
        if short then return "골팟 "..(p.open or "-").."/"..(p.raise or "-") end
        return "골팟    시작가 "..(p.open and p.open.."골드" or "-").."    레이스 "..(p.raise and p.raise.."골드" or "-")
    end
    return p.kind
end
