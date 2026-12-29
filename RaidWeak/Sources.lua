local addon,R=...
local bus=CreateFrame("Frame")
R.status="파티찾기 채널 수신 대기 중"
local function refresh(msg)
    if msg then R.status=msg;R.statusTime=GetTime() end
    if R.Invalidate then R.Invalidate() end
end
local function safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    if type(v)=="table" and canaccesstable and not canaccesstable(v) then return nil end
    return v
end
local function str(v)
    if type(safe(v))=="string" then return v:match("^%s*(.-)%s*$") end
    return ""
end
local function api(name,...)
    local fn=C_LFGList and C_LFGList[name]
    if fn then
        local ok,v,w=pcall(fn,...)
        if ok then return safe(v),safe(w) end
    end
end
local function fullname(name,extra)
    name=str(name)
    if name=="" then return "" end
    local main,realm=name:match("^(.-)%-(.+)$")
    if realm and GetNormalizedRealmName and realm==GetNormalizedRealmName() then name=main end
    if str(extra)~="" and not name:find(" ",1,true) and not name:find("-",1,true) then
        name=name.." "..str(extra)
    end
    return name
end
-- Listen to the player's 파티찾기 channel without changing chat preferences.
local targetName="파티찾기"
local joined,known,disabled,displayed
local zoneKey=26 -- LookingForGroup in this client, not the user's local channel number
local stats={version="0.9.8",direct=0,window=0,duplicates=0,byNumber=0,byZone=0,chatErrors=0,
    party=0,blocked=0,hits=0,seek=0,day=0,clock=0,empty=0,protected=0,errors=0,
    channels={},zoneCount=0}
R.stats=stats
local function label(v)
    local raw=R.Plain(str(v)):gsub("^%[",""):gsub("%]$",""):gsub("^%d+[%.:]%s*","")
    return R.Compact(raw:match("^(.-)%s+%-%s+") or raw)
end
local function positive(v)
    local n=tonumber(safe(v))
    if n and n>0 then return n end
end
local function assignedWindow()
    if not GetChatWindowChannels then return end
    local any=false
    for f=1,(NUM_CHAT_WINDOWS or 10) do
        local record={pcall(GetChatWindowChannels,f)}
        if record[1] then
            any=true
            for j=2,#record,2 do
                local channel=label(record[j])
                local code=positive(record[j+1])
                if channel==targetName or code==zoneKey then
                    if channel==targetName and code then zoneKey=code end
                    return f
                end
            end
        end
    end
    if any then return 0 end
end
function R.CheckChannels()
    local found,checked,paused
    if GetChannelList then
        local channels={pcall(GetChannelList)}
        if channels[1] then
            checked=true
            for i=2,#channels,3 do
                if label(channels[i+1])==targetName then
                    found=positive(channels[i])
                    local flag=safe(channels[i+2])
                    paused=(flag==true or flag==1)
                    break
                end
            end
        end
    end
    if not found and GetChannelName then
        local ok,id,name=pcall(GetChannelName,targetName)
        if ok then
            checked=true
            if label(name)==targetName or str(name)=="" then found=positive(id) end
        end
    end
    known=checked
    if checked then joined=found end
    disabled=paused
    displayed=assignedWindow()
    stats.index,stats.disabled,stats.displayed,stats.zoneKey=joined,disabled,displayed,zoneKey
end
function R.ChannelLabel()
    if not joined then return known and "미참여 · /참가 파티찾기" or "파티찾기 확인 중" end
    if disabled then return "파티찾기 "..joined.."번 · 비활성" end
    return "파티찾기 "..joined.."번 · 수신 "..stats.party.." · 공격대 "..stats.hits
end
function R.ChannelState()
    if not joined then return "파티찾기 참여 미확인" end
    local state=disabled and "비활성" or (disabled==false and "활성" or "상태 미확인")
    local window=displayed==0 and "표시 창 없음" or (displayed and "채팅창 "..displayed or "표시 설정 미확인")
    return joined.."번 "..state.." · "..window
end
local function matches(number,base,channel,zone,route)
    local id=positive(number) or positive(str(channel):match("^%[?(%d+)[%.:]") or "")
    local zoneID=positive(zone)
    if route=="direct" then
        local bin=(id and id<=99) and id or 0
        stats.channels[bin]=(stats.channels[bin] or 0)+1
        if zoneID==zoneKey then stats.zoneCount=stats.zoneCount+1 end
    end
    -- A reliable system ID survives localization and formatting of channel labels.
    if zoneID==zoneKey then
        if not joined or (id and joined~=id) then R.CheckChannels() end
        if not joined and known then return false end
        stats.byZone=stats.byZone+1
        return true
    end
    if zoneID and (zoneID==1 or zoneID==2 or zoneID==22) then return false end
    local short,long=label(base),label(channel)
    if short==targetName or long==targetName then
        if not joined or (id and joined~=id) then R.CheckChannels() end
        if not known then joined=id or joined end
        return joined~=nil or not known
    end
    if not id or id~=joined then return false end
    if short=="거래" or short=="공개" or short=="파티" or long=="거래" or long=="공개" or long=="파티" then return false end
    -- Confirm ambiguous names by looking up this local slot, not by comparing
    -- a system ID with a locally assigned number.
    local verified=false
    if GetChannelName then
        local ok,n,current=pcall(GetChannelName,id)
        if ok and positive(n)==id and str(current)~="" then
            if label(current)~=targetName then return false end
            verified=true
        end
    end
    if not verified and ((short~="" and not short:match("^%d+$")) or (long~="" and not long:match("^%d+$"))) then return false end
    stats.byNumber=stats.byNumber+1
    return true
end

-- The native message filter may run once per visible chat tab. Use the
-- client's message ID, or a brief in-memory comparison for older clients.
local recent,cursor={},0
local function duplicate(line,who,msg)
    local id,now=positive(line),GetTime()
    for i=1,#recent do
        local entry=recent[i]
        if (id and id==entry.id and now-entry.t<3) or
           (not id and not entry.id and now-entry.t<.4 and entry.who==who and entry.msg==msg) then
            return true
        end
    end
    cursor=cursor%64+1
    local item={id=id,t=now}
    recent[cursor]=item
    if not id then
        item.who,item.msg=who,msg
        C_Timer.After(.6,function() item.who=nil;item.msg=nil end)
    end
end
-- Only a known author can supply a name colour. Requested jobs are unrelated.
local function classByGUID(guid)
    guid=str(guid)
    if guid=="" or R.Locked(guid) or not GetPlayerInfoByGUID then return end
    local ok,_,token=pcall(GetPlayerInfoByGUID,guid)
    if ok and str(token)~="" then return str(token):upper() end
end
local function leaderClass(player)
    for _,k in ipairs({"classFilename","classFileName","classFile","class","leaderClassFilename","leaderClass"}) do
        local value=str(player[k]):upper()
        if value~="" then
            for i=1,9 do
                local c=R.classes[i]
                if c[1]==value or c[2]==value then return c[1] end
            end
        end
    end
    return classByGUID(safe(player.leaderGUID) or safe(player.guid))
end
local function ingest(route,text,sender,_,channel,_,_,zone,number,base,_,line,guid)
    stats[route]=stats[route]+1
    if not matches(number,base,channel,zone,route) then return end
    local raw,who=str(text),fullname(sender)
    if who=="" or raw=="" or (R.Locked(raw) and R.Compact(R.Readable(raw))=="") then
        stats.blocked=stats.blocked+1;return
    end
    if duplicate(line,who,raw) then stats.duplicates=stats.duplicates+1;return end
    stats.party=stats.party+1
    if R.HasURL(raw) then return end
    local msg=R.Plain(raw)
    local a,b,c=R.RaidFlags(msg)
    local p
    local class=(a or b or c) and classByGUID(guid)
    if a then p=R.Record("chat",who,msg,1,nil,nil,nil,nil,class) end
    if b then p=R.Record("chat",who,msg,2,nil,nil,nil,nil,class) end
    if c then p=R.Record("chat",who,msg,3,nil,nil,nil,nil,class) end
    if p then
        stats.hits=stats.hits+1
        if p.intent==2 then stats.seek=stats.seek+1 end
        if not p.days[10] then stats.day=stats.day+1 end
        if p.slot>0 then stats.clock=stats.clock+1 end
        refresh()
    end
end
local function receive(route,...)
    if not pcall(ingest,route,...) then
        stats.errors=stats.errors+1;stats.chatErrors=stats.chatErrors+1
    end
end
local chatFrame=CreateFrame("Frame")
chatFrame:SetScript("OnEvent",function(_,event,...)
    if event=="CHAT_MSG_CHANNEL" then receive("direct",...) end
end)
local function observe(_,event,...)
    if event=="CHAT_MSG_CHANNEL" then receive("window",...) end
    return false
end
local function connect()
    local ok=pcall(chatFrame.RegisterEvent,chatFrame,"CHAT_MSG_CHANNEL")
    stats.registered=ok and (not chatFrame.IsEventRegistered or chatFrame:IsEventRegistered("CHAT_MSG_CHANNEL")) or false
    if not stats.observer then
        local add=(ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
        if add then
            local success,result=pcall(add,"CHAT_MSG_CHANNEL",observe)
            stats.observer=success and result~=false
        end
    end
end

-- Identify the registered activity, independent of the leader's comment.
local function target(id)
    local a=api("GetActivityInfoTable",id)
    if type(a)~="table" then return end
    local map=safe(a.mapID)
    if map==2981 then return 1 elseif map==3052 then return 2 elseif map==249 then return 3 end
    local h,b,o=R.RaidFlags(str(a.fullName).." "..str(a.shortName))
    if h then return 1 elseif b then return 2 elseif o then return 3 end
end
local function searchArgs()
    local cat=3
    for _,id in ipairs(api("GetAvailableCategories") or {}) do
        local info=api("GetLfgCategoryInfo",id)
        local label=type(info)=="table" and R.Compact(str(info.name)) or ""
        if label:find("공격대",1,true) or label:find("레이드",1,true) or label:find("raid",1,true) then cat=id;break end
    end
    local ids,found={},{}
    for _,id in ipairs(api("GetAvailableActivities",cat) or {}) do
        local raid=target(id)
        if raid then ids[#ids+1]=id;found[raid]=true end
    end
    if found[1] and found[2] and found[3] then return cat,ids end
    return cat,nil
end
local function meaningful(text,who,ids)
    local plain=R.Compact(R.Plain(text)):gsub("[%p]","")
    if plain=="" or plain==R.Compact(who):gsub("[%p]","") or plain=="활동미지정" or plain=="미지정"
        or plain=="unspecifiedactivity" or plain=="등록된모집내용없음" or plain=="없음" or plain=="모집내용없음"
        or plain=="하이잘산" or plain=="하이잘" or plain=="지하굴" or plain=="지하심굴" or plain=="오닉시아" or plain=="오닉시아의둥지" then return false end
    for _,id in ipairs(ids) do
        local a=api("GetActivityInfoTable",id)
        if type(a)=="table" and (plain==R.Compact(str(a.fullName)):gsub("[%p]","") or plain==R.Compact(str(a.shortName)):gsub("[%p]","")) then return false end
    end
    return true
end
local function result(id)
    local info=api("GetSearchResultInfo",id)
    if type(info)~="table" or safe(info.isDelisted) then R.Remove(id);return end
    local ids=safe(info.activityIDs)
    if type(ids)~="table" or #ids==0 then ids={safe(info.activityID)} end
    local raids={}
    for _,v in ipairs(ids) do
        local rid=target(safe(v))
        if rid then raids[rid]=true end
    end
    if not next(raids) then R.Remove(id);return end
    local who=fullname(info.leaderName,info.leaderSurname)
    local class=leaderClass(info)
    local title,note=str(info.name),str(info.comment)
    if not meaningful(title,who,ids) then title="" end
    if not meaningful(note,who,ids) then note="" end
    local extra={}
    local function alternative(value)
        local v=str(value)
        if v~="" and v~=title and v~=note and not R.Locked(v) and meaningful(v,who,ids) then extra[#extra+1]=v end
    end
    alternative(info.notes)
    local function supplement(player,leader)
        if type(player)~="table" then return end
        if leader or safe(player.isLeader) or safe(info.numMembers)==1 then
            class=leaderClass(player) or class
            local n=fullname(player.name,player.surname)
            if who=="" or (n:sub(1,#who+1)==who.." ") then who=n end
            if R.Locked(note) or R.Locked(title) then alternative(player.comment);alternative(player.notes) end
            if note=="" and meaningful(str(player.comment),who,ids) then note=str(player.comment) end
            if note=="" and meaningful(str(player.notes),who,ids) then note=str(player.notes) end
        end
    end
    supplement(api("GetSearchResultLeaderInfo",id),true)
    if not class or who=="" or note=="" or R.Locked(note) or R.Locked(title) then supplement(api("GetSearchResultPlayerInfo",id,1),false) end
    if not class and C_LFGList.GetSearchResultPlayerInfo and type(safe(info.numMembers))=="number" then
        for i=2,math.min(info.numMembers,40) do
            local member=api("GetSearchResultPlayerInfo",id,i)
            if type(member)=="table" and safe(member.isLeader) then
                supplement(member,true)
                break
            end
        end
    end
    local manual=R.Hint(id,who)
    R.Remove(id)
    if who=="" then return false end
    if not meaningful(title,who,ids) then title="" end
    if not meaningful(note,who,ids) then note="" end
    if note=="" and #extra>0 then note=table.remove(extra,1) end
    local msg=title
    if note~="" and title~=note then msg=title=="" and note or title.."\n"..note end
    if msg=="" then stats.empty=stats.empty+1;return end
    local readable=R.Readable(msg).." "..table.concat(extra," ")
    if R.HasURL(readable) or R.IsQuest(readable) then return end
    if R.Locked(msg) then stats.protected=stats.protected+1 end
    for rid in pairs(raids) do R.Record("lfg",who,R.Plain(msg),rid,id,nil,readable,manual,class) end
    return true
end
local pending,last
local function received()
    local own=pending
    pending=nil
    local n,ids=api("GetSearchResults")
    if type(n)=="table" then ids=n end
    if type(ids)~="table" then
        if own then refresh("검색 결과를 읽을 수 없어. 기본 파티찾기에서 검색해 줘.") end
        return
    end
    local seen,matched,hidden={},0,0
    for _,id in ipairs(ids) do
        if safe(id) then
            seen[id]=true
            local ok,val=pcall(result,id)
            if ok and val then matched=matched+1
            elseif not ok or val==false then hidden=hidden+1;if not ok then stats.errors=stats.errors+1 end end
        end
    end
    if own and (type(n)~="number" or n<=#ids) then R.ForgetMissing(seen) end
    if own or matched+hidden>0 then
        refresh("새로고침  ·  "..matched.."건"..(hidden>0 and "  ·  정보 미확인 "..hidden.."건" or "").."  ·  "..date("%H:%M"))
    else refresh() end
end
function R.Search()
    if pending or (last and GetTime()-last<4) then refresh("잠시 후 다시 조회해 줘.");return end
    if not (C_LFGList and C_LFGList.Search) then refresh("내장 파티찾기 API를 사용할 수 없어.");return end
    local cat,ids=searchArgs()
    if not ids then api("RequestAvailableActivities") end
    local token={}
    last,pending=GetTime(),token
    refresh("공격대 조회 중…")
    local ok,ret=pcall(C_LFGList.Search,cat,0,0,nil,false,nil,ids)
    if not ok or safe(ret)==false then
        pending=nil;refresh("조회 제한  ·  기본 파티찾기에서 공격대를 검색해 줘.");return
    end
    C_Timer.After(10,function()
        if pending==token then pending=nil;refresh("응답 없음  ·  기본 파티찾기에서 검색해 줘.") end
    end)
end
function R.RequestOnOpen()
    if pending or (last and GetTime()-last<15) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if PVEFrame and PVEFrame:IsShown() then return end
    if C_LFGList and C_LFGList.Search then R.Search() end
end
local function notice(msg) print("|cff45dfbbRaid Weak|r  "..msg) end
function R.Whisper(key,send)
    R.Expire()
    local row=R.Lookup(key)
    if not row then notice("만료된 모집글이야.");return end
    local target=row.leader
    if not send then
        local fn=(ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
        if not fn or not pcall(fn,target) then notice("귓속말 창을 열 수 없어. 대상은 "..target) end
        return
    end
    local msg=str(R.db.whisper)
    if msg=="" then notice("보낼 귓속말 내용을 먼저 입력해 줘.");R.FocusMessage();return end
    if #msg>255 or msg:find("[\r\n]") then notice("한 줄로 255바이트 이내로 입력해 줘.");return end
    local fn=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not fn then notice("귓속말 전송 기능을 사용할 수 없어.");return end
    local ok,sent=pcall(fn,msg,"WHISPER",nil,target)
    if not ok or safe(sent)==false then notice("전송이 차단됐어. 귓속말 버튼을 사용해 줘.") end
end

function R.Diagnose()
    connect();R.CheckChannels()
    notice("0.9.8  ·  "..R.ChannelState())
    local entries={}
    for id=0,99 do
        if stats.channels[id] then entries[#entries+1]=(id==0 and "번호 없음" or id.."번").." "..stats.channels[id] end
    end
    notice("채널별 이벤트  ·  "..(#entries>0 and table.concat(entries," / ") or "아직 없음"))
    notice("파티찾기 ID 감지 "..stats.zoneCount.."  ·  수신 "..stats.party.."  ·  수신 제한 "..stats.blocked)
    notice("게임 이벤트 "..stats.direct.."  ·  채팅창 전달 "..stats.window.."  ·  중복 제외 "..stats.duplicates.."  ·  오류 "..stats.chatErrors)
    notice("채팅 공격대 "..stats.hits.."건  ·  구인 "..(stats.hits-stats.seek).."  구직 "..stats.seek.."  요일·오늘 "..stats.day.."  시간 "..stats.clock)
    notice("내장 갱신 누계  ·  빈 글 제외 "..stats.empty.."  보호된 글 "..stats.protected.."  처리 오류 "..stats.errors)
end
local handlers={}
function handlers.ADDON_LOADED(name)
    if name~=addon then return end
    if type(RaidWeakDB)~="table" then RaidWeakDB={} end
    bus:UnregisterEvent("ADDON_LOADED")
    R.db=RaidWeakDB
    if R.db.theme~="light" then R.db.theme="dark" end
    R.db.diagnostics=stats
    connect()
    C_Timer.NewTicker(30,function() R.Expire();refresh() end)
end
function handlers.PLAYER_ENTERING_WORLD() connect();R.CheckChannels() end
handlers.LFG_LIST_SEARCH_RESULTS_RECEIVED=received
function handlers.LFG_LIST_SEARCH_RESULT_UPDATED(id)
    if safe(id) then result(id);refresh() end
end
function handlers.LFG_LIST_SEARCH_FAILED()
    if pending then pending=nil;refresh("검색 실패  ·  잠시 후 다시 조회해 줘.") end
end
function handlers.PLAYER_LOGIN() connect();R.CheckChannels();received() end
function handlers.CHANNEL_UI_UPDATE() R.CheckChannels() end
function handlers.CHAT_MSG_CHANNEL_NOTICE() R.CheckChannels();C_Timer.After(1,R.CheckChannels) end
for event in pairs(handlers) do pcall(bus.RegisterEvent,bus,event) end
bus:SetScript("OnEvent",function(_,event,...)
    if not pcall(handlers[event],...) then stats.errors=stats.errors+1;refresh("일부 정보를 읽지 못했어. 새로고침을 눌러 줘.") end
end)
