local M=ArcadiaCardPlanner
local lang=tostring(GetLanguage() or "EN"):upper():gsub("[_%-]","")
if lang:match("^ZHTW") or lang:match("^ZHHANT") then lang="TW" end
lang=lang:sub(1,2)
lang=({KO="KR",JA="JP",ZH="CN"})[lang] or lang
local L=M.Locales[lang] or M.Locales.EN
local types={2,12,6,13,3,14,4,15,5,8,9}
local presets={{12,2,6,3},{15,4,5,3}}
local function attr(t) return TEXT("SYS_WEAREQTYPE_"..t) end
local function item(t) return TEXT("Sys"..t.."_name") end
local function currency(t) return TEXT("SYS_MONEY_TYPE_"..t) end
local function valid(a)
    if type(a)~="table" or #a~=4 then return false end
    local allowed={}
    for _,v in ipairs(types) do allowed[v]=true end
    for i=1,4 do
        if not allowed[a[i]] then return false end
        allowed[a[i]]=nil
    end
    return true
end
M.Valid=valid
local function saved()
    local db=ArcadiaCardPlannerDB
    if type(db)=="table" and valid(db.wanted) then return db.wanted end
end
local wanted,label,draft={},{},{}
local function loadGoal(a)
    wanted,label={},{}
    for i,v in ipairs(a) do wanted[i]=v;label[v]=attr(v) end
end
local function choice(v)
    for i,t in ipairs(draft) do if v==t then return i end end
end
local function redraw()
    local names={}
    for i,v in ipairs(draft) do names[i]=attr(v) end
    for i,v in ipairs(types) do
        local b=_G["ACPPickStat"..i]
        local n=choice(v)
        b:SetText((n and n..".  " or "")..attr(v))
        if n then b:LockHighlight() else b:UnlockHighlight() end
        b:SetEnable(n~=nil or #draft<4)
    end
    ACPCount:SetText(#draft.." / 4     "..table.concat(names,"   •   "))
    ACPSave:SetEnable(valid(draft))
end
function M.Choose(i)
    local v=types[i]
    local n=choice(v)
    if n then table.remove(draft,n) elseif v and #draft<4 then draft[#draft+1]=v end
    redraw()
end
function M.Preset(i)
    draft={}
    for k,v in ipairs(presets[i]) do draft[k]=v end
    redraw()
end
local function setup()
    ACPWindow:Hide()
    ACPLogo:SetText("Arcadia Card Planner   •   "..L.goal)
    ACPPrompt:SetText(L.choose)
    ACPPhy:SetText(L.physical)
    ACPMag:SetText(L.magic)
    ACPSave:SetText(L.save)
    ACPExit:SetText(L.cancel)
    draft={}
    for k,v in ipairs(saved() or {}) do draft[k]=v end
    ACPSetup:Show()
    redraw()
end
function M.Cancel()
    ACPSetup:Hide()
    if saved() then M.Open() end
end
function M.Save()
    if not ACPSetup:IsVisible() or not valid(draft) then return end
    ArcadiaCardPlannerDB={wanted={unpack(draft)}}
    ACPSetup:Hide()
    M.Open()
end
local tabs={L.classic,L.stats,L.stars,L.max,L.shop}
local dias=currency(1)
local comma=({DE=true,ES=true,FR=true,TR=true,RU=true,PL=true})[lang]
local order={[1]=4,[5]=0,[6]=0,[2]=1,[4]=2,[3]=3}
local chance,change=1244647,1244645
local tab,page,selected,armed,run=3,1
local rows,headline={}, {}
local function gold() return GetPlayerMoney("copper") end
local function bag()
    local a,b=0,0
    local _,_,size=GetBagCount()
    for i=1,size do
        local _,_,_,count,locked,_,id=GetBagItemInfo(i)
        if not locked then
            if id==chance then a=a+count elseif id==change then b=b+count end
        end
    end
    return a,b
end
local function num(n)
    local sep=comma and "." or ","
    if lang=="RU" or lang=="PL" or lang=="FR" then sep=" " end
    return (tostring(n):reverse():gsub("(%d%d%d)","%1"..sep):gsub("[., ]$",""):reverse())
end
local function price(n,t) return num(n).." "..TEXT("SYS_MONEY_TYPE_"..t) end
function M.Read(id,c)
    if not c or not c.Deck1 or not c.Deck1.Obtained then return end
    local r={id=id,name=string.gsub(TEXT("Sys"..id.."_name"),"^.- %- ",""),star=c.Star or 0,
        locked=c.Locked,kind=c.CardType,shared=c.Shared,max=c.IsAbilityMaximized}
    if not c.NewSystem then
        if c.DBCardType==7 or c.DBCardType==0 or c.DBCardType==c.CardType then return end
        r.classic=true
        r.cost=Card_GetConvertNewSystemCost()
                return r
    end
    if not order[c.CardType] then return end
    local have,wrong,missing,values={}, {}, {}, {}
    r.attributes={}
    r.gain=0
    for i=1,4 do
        local a=c.Deck1.Ability[i]
        if a and a.Type>0 then
            have[a.Type]=true
            r.attributes[a.Type]=a
            if not label[a.Type] then wrong[#wrong+1]=a.Type end
            r.gain=r.gain+math.max(0,a.Max-a.Value)
            values[#values+1]=a.ValueString
        end
    end
    for _,v in ipairs(wanted) do if not have[v] then missing[#missing+1]=v end end
    r.values=table.concat(values,"  ")
    r.steps={}
    r.add=#missing-#wrong
    r.swap=#wrong
    r.n=#missing
    local names={}
    for i,v in ipairs(missing) do
        r.steps[i]={old=wrong[i] or 0,new=v,stone=wrong[i] and change or chance}
        names[i]=(wrong[i] and TEXT("SYS_WEAREQTYPE_"..wrong[i]).." > " or "+")..label[v]
    end
    r.plan=table.concat(names,", ")
    r.cost=c.SharedPrice
    if r.star<5 then
        local t=c.QuestBarType
        r.dust=t==2 and 0 or math.max(0,NewCardFrame_ReductionOfRequirements(c.RequiredSprayed,c.ReductionZone)-c.Sprayed)
        r.kills=t==1 and 0 or math.max(0,NewCardFrame_ReductionOfRequirements(c.RequiredExperience,c.ReductionZone)-c.Experience)
        r.ready=(t==0 or t==1 or t==2) and r.dust+r.kills==0
        r.prices={c.Price1,c.Price2}
        r.types={c.PriceType1,c.PriceType2}
        r.offer=price(c.Price1,c.PriceType1).. " "..L.orText.." "..price(c.Price2,c.PriceType2)
    end
    return r
end
local function before(a,b)
    if a.n~=b.n then return a.n<b.n end
    if order[a.kind]~=order[b.kind] then return order[a.kind]<order[b.kind] end
    if a.add~=b.add then return a.add>b.add end
    return a.id<b.id
end
local function rank(r) return r.ready and 10+r.star or r.star==5 and -1 or r.star end
function M.Scan(data)
    local classic,stats,stars,boost,shop={},{},{},{},{}
    local ready,done,total=0,0,0
    for id,c in pairs(data) do
        local r=M.Read(id,c)
        if r then
            if r.classic then classic[#classic+1]=r
            elseif r.n>0 then stats[#stats+1]=r
            elseif not r.max then
                stars[#stars+1]=r
                boost[#boost+1]=r
                if r.ready then ready=ready+1 elseif r.star==5 then done=done+1 end
                total=total+r.cost
            end
        end
    end
    table.sort(classic,function(a,b) return a.name<b.name or a.name==b.name and a.id<b.id end)
    table.sort(stats,before)
    table.sort(stars,function(a,b)
        if rank(a)~=rank(b) then return rank(a)>rank(b) end
        if a.dust~=b.dust then return a.dust<b.dust end
        return a.id<b.id
    end)
    table.sort(boost,function(a,b)
        local x,y=a.gain*b.cost,b.gain*a.cost
        if x~=y then return x>y end
        return a.id<b.id
    end)
    local sa,sb=bag()
    local coins=GetPlayerCurrency(32)
    local a,b,k,pa,pb=0,0,0,0,0
    local function need(u,v) return math.max(0,u-sa)+math.max(0,v-sb) end
    for i,r in ipairs(stats) do
        a,b=a+r.add,b+r.swap
        if need(a,b)*12<=coins then k,pa,pb=i,a,b end
    end
    local function entry(title,u,v)
        local n=need(u,v)
        shop[#shop+1]={name=title,need=n,buyA=math.max(0,u-sa),buyB=math.max(0,v-sb)}
    end
    entry(L.budget.." • "..k.." "..L.cards,pa,pb)
    local u,v,m=0,0,0
    for i=1,k do
        local r=stats[i]
        if not (r.shared or r.max or r.locked) then u,v,m=u+r.add,v+r.swap,m+1 end
    end
    if m<k then entry(L.safe.." • "..m.." "..L.cards,u,v) end
    entry(L.all.." "..#stats.." "..L.cards,a,b)
    for i,r in ipairs(stats) do r.budget=i<=k end
    rows={classic,stats,stars,boost,shop}
    local goal={}
    for i,v in ipairs(wanted) do goal[i]=label[v] end
    headline={L.classic.."   •   "..#classic,
        #stats.."   •   "..table.concat(goal,"   /   "),
        L.cards.."   "..#stars.."    •    "..L.ready.."   "..ready.."    •    5/5   "..done,
        #boost.."   •   "..L.best.."    •    "..num(total).." "..dias,
        num(coins).." "..L.coins.."    •    "..L.bag.."   "..sa.." × "..item(chance).."   /   "..sb.." × "..item(change)}
    return rows
end
local function button(b,show,text)
    if show then b:SetText(text);b:Show() else b:Hide() end
end
local white,green,dim,amber="|cfff5f1e6","|cff83df9d","|cffb5bac2","|cffffc662"
local function tint(c,s) return c..s.."|r" end
local function decimal(n) return (string.format("%.1f",n):gsub("%.",comma and "," or ".")) end
local function summary(r)
    if tab==2 then
        local parts={}
        if r.add>0 then parts[#parts+1]=r.add.." × "..item(chance) end
        if r.swap>0 then parts[#parts+1]=r.swap.." × "..item(change) end
        return table.concat(parts," + ")
    end
    if tab==3 then return r.star.."/5" end
    if tab==4 then return num(r.cost).." "..dias end
    return L.classic
end
local function reason(r)
    if tab==5 then return L.asmial end
    if Card_GetCardDeck()~=0 then return L.deck end
    if r.locked then return L.locked end
    if tab==2 then
        if r.max or r.shared then return L.locked end
        local a,b=bag()
        if a<r.add or b<r.swap then return L.review end
    elseif tab==3 and not r.ready then
        if r.star==5 then return L.done end
        return L.cost.."   "..r.offer
    end
end
local filters={
    {L.all},
    {L.all,L.budget,L.one,L.protected},
    {L.all,L.ready,"4/5","5/5"},
    {L.all,"5/5","<= 250","<= 500"},
    {}
}
local view,filter,busy={},1,false
local function lower(s)
    return (string.lower(s):gsub("Ä","ä"):gsub("Ö","ö"):gsub("Ü","ü"))
end
local function matches(r)
    if filter==1 then return true end
    if tab==2 then
        return filter==2 and r.budget or filter==3 and r.n==1 or filter==4 and (r.max or r.shared)
    elseif tab==3 then return filter==2 and r.ready or filter==3 and r.star==4 or filter==4 and r.star==5
    elseif tab==4 then return filter==2 and r.star==5 or filter==3 and r.cost<=250 or filter==4 and r.cost<=500 end
end
local function info(r)
    if tab==1 then return tint(dim,num(r.cost).." "..L.gold) end
    if tab==2 then
        if r.max or r.shared then return tint(amber,L.protected) end
        return tint(r.budget and green or dim,L.need.." "..r.n)
    end
    if tab==3 then
        return r.star.."/5    "..(r.ready and tint(green,L.ready) or r.star==5 and tint(amber,L.done) or tint(dim,L.open))
    end
    if tab==4 then return tint(dim,r.star.."/5").."    "..tint(white,num(r.cost).." "..dias) end
    return tint(white,num(r.need*12).." "..L.coins)
end
local function line(i,k,v,c)
    _G["ACPKey"..i]:SetText(tint(dim,k or ""))
    _G["ACPVal"..i]:SetText(tint(c or white,v or ""))
end
local function details(r,msg)
    local note,priceText,status="","",""
    for i=1,4 do line(i) end
    for i=1,5 do
        local star=_G["ACPStar"..i]
        if r and (tab==3 or tab==4) then
            star:SetTexture("interface\\cardframe\\Stars\\Small"..(i<=r.star and "Enabled" or "Disabled")..".dds")
            star:Show()
        else star:Hide() end
    end
    ACPDetail:SetText(r and tint(white,r.name) or "")
    local why=r and reason(r)
    if r then
        if tab==1 then
            note=L.convert
            line(1,L.cost,num(r.cost).." "..L.gold)
            line(2,L.bag,num(gold()))
            status=L.permanent
        elseif tab==2 then
            note=L.replace
            for i,s in ipairs(r.steps) do
                line(i,s.old==0 and L.empty or TEXT("SYS_WEAREQTYPE_"..s.old),TEXT("SYS_WEAREQTYPE_"..s.new),green)
            end
            priceText=summary(r)
            status=""
        elseif tab==3 then
            note="\n"..(r.star==5 and L.done or L.nextStar.."   "..(r.star+1).."/5")
            if r.star<5 then
                line(1,L.remove,r.dust==0 and L.done or r.dust,r.dust==0 and green or amber)
                line(2,L.kill,r.kills==0 and L.done or r.kills,r.kills==0 and green or amber)
                line(3,L.discount,100-Card_GetBoostPriceReduction(r.star+1).. " %")
                priceText=r.ready and tint(green,L.ready) or L.missing
                status=L.pay
            end
            line(4,L.now,num(r.cost).." "..dias)
        elseif tab==4 then
            note="\n"..L.current
            for i,v in ipairs(wanted) do
                local a=r.attributes[v]
                line(i,TEXT("SYS_WEAREQTYPE_"..v),decimal(a.Value).."  /  "..decimal(a.Max),a.Value<a.Max and green or white)
            end
            priceText="+"..decimal(r.gain).. " "..L.points.."   •   "..num(r.cost).." "..dias
            status=r.star<5 and L.cheaper or L.discount.."   "..(100-Card_GetBoostPriceReduction(5)).." %"
        else
            note=L.need
            line(1,item(chance),r.buyA)
            line(2,item(change),r.buyB)
            line(3,currency(23),num(r.need*10))
            line(4,L.gold,num(r.need*487500))
            priceText=L.extra.."   "..num(r.need*12).. " "..L.coins.." "..L.orText.." "..num(r.need*45).." "..dias
        end
    end
    ACPHint:SetText(tint(dim,note))
    ACPPrice:SetText(priceText)
    ACPStatus:SetText(tint(armed and amber or dim,msg or (run and L.wait) or why or status))
    local ok=r and not why and not run and not armed
    local action=L.check
    button(ACPFirst,ok,ok and (tab==3 and price(r.prices[1],r.types[1]) or action))
    button(ACPSecond,ok and tab==3,ok and tab==3 and price(r.prices[2],r.types[2]))
    if r and not armed and not run then
        if tab==2 then button(ACPSecond,true,L.shop)
        elseif tab==4 then button(ACPSecond,true,L.stars)
        elseif tab==3 and not r.ready then button(ACPSecond,true,L.max) end
    end
    button(ACPConfirm,armed,L.confirm)
    button(ACPCancel,armed or run,run and L.stop or L.cancel)
end
local function render(msg)
    local pages=math.max(1,math.ceil(#view/8))
    page=math.max(1,math.min(page,pages))
    ACPHead:SetText(headline[tab])
    for i=1,5 do
        local b=_G["ACPTab"..i]
        b:SetText(tabs[i])
        if i==tab then b:LockHighlight() else b:UnlockHighlight() end
    end
    for i=1,4 do
        local b=_G["ACPFilter"..i]
        button(b,tab~=5 and tab~=1 and filters[tab][i],filters[tab][i])
        if i==filter then b:LockHighlight() else b:UnlockHighlight() end
    end
    ACPSearchLabel:SetText(tab==5 and "" or L.search)
    if tab==5 then ACPSearch:Hide();ACPClear:Hide() else ACPSearch:Show();ACPClear:Show() end
    for i=1,8 do
        local r=view[(page-1)*8+i]
        local b=_G["ACPRow"..i]
        if r then
            b:Show()
            _G["ACPName"..i]:SetText(tint(r==selected and amber or white,r.name))
            _G["ACPInfo"..i]:SetText(info(r))
            if r==selected then b:LockHighlight() else b:UnlockHighlight() end
        else b:Hide() end
    end
    ACPEmpty:SetText(#view==0 and L.noResult or "")
    ACPPage:SetText(pages>1 and page.." / "..pages or tab~=5 and #view>0 and L.cards.."   "..#view or "")
    button(ACPPrev,pages>1,L.prev)
    button(ACPNext,pages>1,L.next)
    ACPPrev:SetEnable(page>1)
    ACPNext:SetEnable(page<pages)
    details(selected,msg)
end
local function rebuild(msg)
    local q=lower(ACPSearch:GetText() or "")
    view={}
    for _,r in ipairs(rows[tab]) do
        if tab==5 or (matches(r) and string.find(lower(r.name),q,1,true)) then view[#view+1]=r end
    end
    page=math.max(1,math.min(math.ceil(#view/8),page))
    armed=nil
    selected=view[(page-1)*8+1]
    render(msg)
end
function M.Search()
    if busy or run or not rows[tab] or not ACPWindow:IsVisible() then return end
    page=1
    rebuild()
end
function M.Filter(i)
    if run then return end
    filter,page=i,1
    rebuild()
end
function M.Refresh(msg)
    if run or not ACPWindow:IsVisible() then return end
    M.Scan(CardNew_GetCardsData().Cards)
    rebuild(msg)
end
local function reset()
    busy=true
    filter,page=1,1
    ACPSearch:SetText("")
    ACPSearch:ClearFocus()
    busy=false
end
function M.Open()
    if run then return end
    if not saved() then return setup() end
    loadGoal(saved())
    ACPBack:SetText(L.goal)
    ACPRefresh:SetText(L.refresh)
    ACPClear:SetText(L.clear)
    ACPTitle:SetText("Arcadia Card Planner   "..M.version.."   •   I")
    for _,f in ipairs({ACPDetail,ACPHead,ACPTitle,ACPPrice}) do
        if f.SetFontSize then f:SetFontSize(f==ACPDetail and 15 or 13) end
    end
    for i=1,8 do
        local f=_G["ACPName"..i]
        if f.SetFontSize then f:SetFontSize(13) end
    end
    reset()
    M.Scan(CardNew_GetCardsData().Cards)
    if #rows[tab]==0 then tab=#rows[3]>0 and 3 or #rows[2]>0 and 2 or 1 end
    ACPWindow:Show()
    rebuild()
end
function M.Page(d,t)
    if run then return end
    if t then tab=t;reset() else page=page+d end
    rebuild()
end
function M.Pick(i)
    if run then return end
    selected=view[(page-1)*8+i]
    armed=nil
    render()
end
function M.Stop(hidden)
    armed,run=nil,nil
    if not hidden then M.Refresh(L.stopped) end
end
local function charge(r,i)
    if tab==1 then return num(r.cost).." "..L.gold,gold()>=r.cost end
    if tab==2 then return summary(r),true end
    if tab==3 then return price(r.prices[i],r.types[i]),GetPlayerCurrency(r.types[i])>=r.prices[i] end
    return num(r.cost).." "..dias,GetPlayerCurrency(1)>=r.cost
end
function M.Arm(i)
    if i==2 and selected and not run and not armed then
        if tab==2 then M.Page(0,5);M.Pick(1);return end
        if tab==4 or tab==3 and not selected.ready then
            local card=selected
            M.Page(0,tab==4 and 3 or 4)
            for idx,r in ipairs(view) do
                if r==card then
                    page=math.ceil(idx/8)
                    selected=r
                    render()
                    return
                end
            end
            return
        end
    end

    local r=selected
    if not r or reason(r) or run or armed then return end
    local text,enough=charge(r,i)
    if not enough then return render(L.funds.."   •   "..text) end
    armed=i
    render(tabs[tab].." • "..r.name.." • "..text.." ?")
end
local function has(opts,id,current)
    for _,v in ipairs(opts or {}) do if v[3]==id and (not current or not v[4]) then return true end end
end
local function applyStone(r)
    local s=r.steps[1]
    if CardStoneFrame:IsVisible() or CardStoneFrame_SetCard(r.id,true)~=1 then return false end
    CardStoneFrame_SetStone(s.stone)
    local _,_,id=CardStoneFrame_GetCardInfo()
    local _,_,count,item=CardStoneFrame_StoneInfo()
    if id~=r.id or item~=s.stone or not count or count<1 or CardStoneFrame_StoneType()~=(s.old==0 and 8 or 5) then return false end
    if s.old~=0 and not has(CardStoneFrame_GetTargetAttribute(),s.old,true) then return false end
    if not has(CardStoneFrame_GetNowAttribute(),s.new) then return false end
    local check=CardStoneFrame_CheckEnchant(s.old,s.new)
    if not check or check.Mirrored or check.Maximized then return false end
    for _,v in ipairs(check.MaximizedAttributes or {}) do if v==s.old then return false end end
    CardStoneFrame_Enchant(s.old,s.new)
    return true
end
local function dispatch(r,i)
    run={r=r,start=GetTime()}
    if tab==1 then Card_ConvertNewSystem(r.id)
    elseif tab==2 then return applyStone(r)
    elseif tab==3 then CardNew_UpgradeCardStar(r.id,r.types[i])
    else CardNew_CardShare(r.id) end
    return true
end
local function send(r,i)
    local ok,sent=pcall(dispatch,r,i)
    if not ok or not sent then
        run=nil
        return M.Refresh(L.error)
    end
    render()
end
function M.Confirm()
    if not armed or run or not ACPWindow:IsVisible() then return end
    local i,old=armed,selected
    armed=nil
    local r=M.Read(old.id,CardNew_GetCardsData().Cards[old.id])
    if not r or r.star~=old.star or r.cost~=old.cost or r.offer~=old.offer or r.values~=old.values
        or r.plan~=old.plan or r.shared~=old.shared or r.max~=old.max or reason(r)
        or not select(2,charge(r,i)) then return M.Refresh(L.changed) end
    send(r,i)
end
function M.Event(c)
    if run and c and c.GUID==run.r.id then run.changed=true end
end
function M.Update()
    if not run then return end
    if GetTime()-run.start>12 then
        run=nil
        return M.Refresh(L.error)
    end
    if not run.changed then return end
    run.changed=false
    local old=run.r
    local r=M.Read(old.id,CardNew_GetCardsData().Cards[old.id])
    if not r then run=nil;return M.Refresh(L.error) end
    if tab==2 then
        if r.classic or r.n~=old.n-1 then return end
        local expected={}
        for i=2,old.n do expected[old.steps[i].new]=old.steps[i].old end
        for _,s in ipairs(r.steps) do
            if expected[s.new]~=s.old then run=nil;return M.Refresh(L.changed) end
        end
        if r.n>0 then
            if reason(r) then run=nil;return M.Refresh(reason(r)) end
            return send(r,1)
        end
    elseif tab==1 and r.classic or tab==3 and r.star<=old.star or tab==4 and not r.max then return end
    run=nil
    M.Refresh(L.finished.."   •   "..old.name)
end


function M.Goals()
    if not run then setup() end
end
SLASH_ARCADIACARDPLANNER1="/acp"
SlashCmdList["ARCADIACARDPLANNER"]=function(_,msg)
    if ACPSetup:IsVisible() then ACPSetup:Hide()
    elseif ACPWindow:IsVisible() then ACPWindow:Hide()
    else M.Open() end
end

