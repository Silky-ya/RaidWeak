local _, R = ...
local function key(raid,day,when,leader,intent)
    return table.concat({intent,raid,day,when,leader:lower()},"|")
end
local life={chat=300,lfg=600}
local live={}
local index={}
local serial=0

function R.Record(source,leader,text,raid,id,stamp,readable,manual,class)
    if not leader or leader=="" or not text or text=="" then return end
    local t=stamp or time()
    if R.HasURL(text) or R.IsQuest(text) or (readable and (R.HasURL(readable) or R.IsQuest(readable))) then return end
    local p=R.Parse(readable or text)
    if source=="lfg" and R.Locked(text) and R.Compact(R.Readable(readable or text))=="" then p.intent=3 end
    if manual and manual~="" then
        local hint=R.Parse(manual)
        if hint.intent==2 then p.intent=2 elseif R.Compact(manual):find('구인',1,true) then p.intent=1 end
        if not hint.days[10] then p.days=hint.days end
        if hint.slot~=0 then
            p.slot,p.when,p.times,p.altSlot,p.altWhen,p.display=hint.slot,hint.when,hint.times,hint.altSlot,hint.altWhen,hint.display
        end
        if hint.firstRun~="-" then p.firstRun=hint.firstRun end
        if hint.styles[1] or hint.styles[2] or hint.styles[3] then p.styles=hint.styles end
        if next(hint.jobs) or next(hint.excluded) then p.jobs,p.excluded=hint.jobs,hint.excluded end
        p.raidType=hint.raidType or p.raidType
        p.duration=hint.duration or p.duration
        if hint.kind~="룰 미기재" then p.kind,p.open,p.raise=hint.kind,hint.open,hint.raise end
    end
    R.nextExpiry=math.min(R.nextExpiry or math.huge,t+life[source])
    local native=source=="lfg"
    local names={}
    for i=1,8 do if p.days[i] then names[#names+1]=R.days[i] end end
    if p.days[11] then names[#names+1]=R.days[11] end
    for day in pairs(native and {[9]=true} or p.days) do
        local schedule=not native and p.times[day] or p
        local k=native and ("lfg|"..raid.."|"..tostring(id)) or
            key(raid,day,schedule.when..(schedule.altWhen or ""),leader,p.intent)
        local row=live[k]
        if not row then
            serial=serial+1
            row={key=k,raid=raid,day=day,seq=serial}
            live[k]=row
        end
        row.leader,row.intent=leader,p.intent
        row.class=class or row.class
        row.dayName=native and (#names>0 and table.concat(names,"·") or "—") or R.days[day]
        row.slot=native and 0 or schedule.slot
        row.when,row.altWhen=schedule.when,schedule.altWhen
        row.display=schedule.display or schedule.when
        row.altSlot=not native and schedule.altSlot or nil
        row[source]={text=text,id=id,stamp=t,p=p,manual=manual,locked=R.Locked(text),readable=readable}
        if native and id then
            index[id]=index[id] or {}
            index[id][k]=true
        end
    end
    return p
end
function R.Remove(id)
    for k in pairs(index[id] or {}) do
        local row=live[k]
        if row and row.lfg and row.lfg.id==id then
            row.lfg=nil
            if not row.chat then live[k]=nil end
        end
    end
    index[id]=nil
end
function R.ForgetMissing(ids)
    for id in pairs(index) do if not ids[id] then R.Remove(id) end end
end
function R.Expire()
    local now=time()
    local count=0
    R.nextExpiry=nil
    for k,row in pairs(live) do
        for src,ttl in pairs(life) do
            local post=row[src]
            if post and now-post.stamp>=ttl then
                if src=="lfg" and index[post.id] then
                    index[post.id][k]=nil
                    if not next(index[post.id]) then index[post.id]=nil end
                end
                row[src]=nil
            elseif post then
                R.nextExpiry=math.min(R.nextExpiry or math.huge,post.stamp+ttl)
            end
        end
        if not row.chat and not row.lfg then live[k]=nil else count=count+1 end
    end
    if count>600 then
        local temp={}
        for k,row in pairs(live) do
            temp[#temp+1]={k,math.max(row.chat and row.chat.stamp or 0,row.lfg and row.lfg.stamp or 0)}
        end
        table.sort(temp,function(a,b) return a[2]<b[2] end)
        for i=1,count-600 do
            local k=temp[i][1]
            local post=live[k].lfg
            if post and index[post.id] then
                index[post.id][k]=nil
                if not next(index[post.id]) then index[post.id]=nil end
            end
            live[k]=nil
        end
    end
end
local function summarize(row)
    local post=row.chat or row.lfg
    row.source=row.chat and "채팅" or "내장"
    row.stamp,row.rule=post.stamp,post.p
    row.jobs,row.excluded=post.p.jobs,post.p.excluded
    return row
end
function R.Lookup(k)
    local row=live[k]
    if row then return summarize(row) end
end
-- The in-game tab is source-based. A listing is shown once per raid even
-- when the readable text happens to contain several dates or a role.
function R.Select(raid,day,slot,style,intent)
    local totals={0,0}
    local counts,days,periods,rows,types={0,0,0},{},{},{},{0,0,0}
    for _,post in pairs(live) do
        if post and post.lfg then
            counts[post.raid]=counts[post.raid]+1
            if post.raid==raid then
                days[9]=(days[9] or 0)+1
                if day==9 and (slot==0 or slot==-1) then rows[#rows+1]=summarize(post) end
            end
        elseif post then
            totals[post.intent]=totals[post.intent]+1
            if not intent or intent==post.intent then
                counts[post.raid]=counts[post.raid]+1
                if post.raid==raid then
                    local flags=post.chat.p.styles
                    types[0]=(types[0] or 0)+1
                    for i=1,3 do if flags[i] then types[i]=types[i]+1 end end
                    if not style or style==0 or flags[style] then
                        days[post.day]=(days[post.day] or 0)+1
                        days[0]=(days[0] or 0)+1
                        if day==0 or post.day==day then
                            periods[-1]=(periods[-1] or 0)+1
                            periods[post.slot]=(periods[post.slot] or 0)+1
                            if post.altSlot then periods[post.altSlot]=(periods[post.altSlot] or 0)+1 end
                            if slot==-1 or post.slot==slot or post.altSlot==slot then rows[#rows+1]=summarize(post) end
                        end
                    end
                end
            end
        end
    end
    table.sort(rows,function(a,b)
        local ta=(a.altSlot==slot and a.altWhen) or a.when
        local tb=(b.altSlot==slot and b.altWhen) or b.when
        if ta~=tb then return ta<tb end
        if a.stamp~=b.stamp then return a.stamp>b.stamp end
        return a.seq>b.seq
    end)
    return rows,counts,days,periods,types,totals
end
-- Corrections are tied to the active listing, never saved to disk.
function R.Hint(id,leader)
    for k in pairs(index[id] or {}) do
        local row=live[k]
        if row and row.leader==leader and row.lfg and row.lfg.id==id then return row.lfg.manual end
    end
end
function R.Correct(k,hint)
    local row=live[k]
    if not row or not row.lfg then return end
    local id=row.lfg.id
    local raids={}
    for key in pairs(index[id] or {}) do
        local other=live[key]
        if other and other.lfg and other.lfg.id==id then raids[other.raid]=true end
    end
    local post=row.lfg
    R.Remove(id)
    for rid in pairs(raids) do
        R.Record("lfg",row.leader,post.text,rid,id,post.stamp,post.readable,hint,row.class)
    end
    local chosen
    for key in pairs(index[id] or {}) do
        local new=live[key]
        if new and new.raid==row.raid and (not chosen or new.day<chosen.day) then chosen=new end
    end
    return chosen
end
