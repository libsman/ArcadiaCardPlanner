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
local function colored(t)
    local key=ColoredAttributeArray and ColoredAttributeArray[t]
    if key and GetReplaceSystemKeyword then
        local text=GetReplaceSystemKeyword(key)
        if text and text~="" and text~=key then return text end
    end
    return attr(t)
end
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
    for i,v in ipairs(draft) do names[i]=colored(v) end
    for i,v in ipairs(types) do
        local b=_G["ACPPickStat"..i]
        local n=choice(v)
        b:SetText((n and n..".  " or "")..colored(v))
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
    if saved() then M.Open(true) end
end
function M.Save()
    if not ACPSetup:IsVisible() or not valid(draft) then return end
    ArcadiaCardPlannerDB={wanted={unpack(draft)}}
    ACPSetup:Hide()
    M.Open("saved")
end
local tabs={L.classic,L.stats,L.stars,L.max,L.shop,L.cards}
local dias=currency(1)
local comma=({DE=true,ES=true,FR=true,TR=true,RU=true,PL=true})[lang]
local order={[1]=4,[5]=0,[6]=0,[2]=1,[4]=2,[3]=3}
local chance,change=1244647,1244645
local tab,page,selected,armed,run=6,1
local alternate,shopping=false,false
local function stage(r)
    if tab~=6 or not r then return tab end
    if r.classic then return 1 end
    if r.n>0 then return 2 end
    if r.max then return r.star<5 and alternate and 3 or 6 end
    if (r.star<5)~=alternate then return 3 end
    return 4
end
local function icon(f,r)
    local names={[0]="Old","General","Physic","Magic","Defense","Universal","Universal","Unique"}
    f:SetFile("interface/cardframe/TypeCards/"..(names[r.kind] or "General")..".dds")
end
local rows,headline={}, {}
local stockA,stockB,pendingStock,dirty,epoch=0,0,false,false,0
local function gold() return GetPlayerMoney("copper") end
local function bag()
    local a,b,lockedStock=0,0,false
    local _,_,size=GetBagCount()
    for i=1,size do
        local _,_,_,count,locked,_,id=GetBagItemInfo(i)
        if id==chance or id==change then
            if locked then lockedStock=true end
            if id==chance then a=a+count else b=b+count end
        end
    end
    return a,b,lockedStock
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
            r.attributes[a.Type]={Type=a.Type,Value=a.Value,Max=a.Max}
            if not label[a.Type] then wrong[#wrong+1]=a.Type end
            r.gain=r.gain+math.max(0,a.Max-a.Value)
            values[#values+1]=table.concat({i,a.Type,a.Value,a.Max},"/")
        end
    end
    for _,v in ipairs(wanted) do if not have[v] then missing[#missing+1]=v end end
    r.values=table.concat(values,"  ").."#"..tostring(c.Deck2 and c.Deck2.AbilityCount)
    r.steps={}
    r.add=#missing-#wrong
    r.swap=#wrong
    r.n=#missing
    if r.n==0 and r.gain==0 then r.max=true end
    r.blocked=r.locked and L.locked or (r.n>0 and (r.max and L.maximized or r.shared and L.shared)) or nil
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
    local cards={}
    local ready,done,total=0,0,0
    for id,c in pairs(data) do
        local r=M.Read(id,c)
        if r then
            cards[#cards+1]=r
            if r.classic then classic[#classic+1]=r
            elseif r.n>0 then stats[#stats+1]=r
            else
                if not r.max or r.star<5 then
                    stars[#stars+1]=r
                    if r.ready and not r.locked then ready=ready+1 elseif r.star==5 then done=done+1 end
                end
                if not r.max then
                    boost[#boost+1]=r
                    total=total+r.cost
                end
            end
        end
    end
    table.sort(classic,function(a,b) return a.name<b.name or a.name==b.name and a.id<b.id end)
    table.sort(stats,before)
    table.sort(stars,function(a,b)
        if (not a.max)~=(not b.max) then return not a.max end
        if rank(a)~=rank(b) then return rank(a)>rank(b) end
        if a.dust~=b.dust then return a.dust<b.dust end
        return a.id<b.id
    end)
    table.sort(boost,function(a,b)
        local x,y=a.gain*b.cost,b.gain*a.cost
        if x~=y then return x>y end
        return a.id<b.id
    end)
    stockA,stockB,pendingStock=bag()
    local sa,sb=stockA,stockB
    local coins=GetPlayerCurrency(32) or 0
    local maxStones=math.min(math.floor(coins/12),math.floor((GetPlayerCurrency(23) or 0)/10),
        math.floor((gold() or 0)/487500))
    -- These are estimates for the two shelves. Only a fresh per-card quote can be purchased.
    local a,b,k,pa,pb,count=0,0,0,0,0,0
    local function need(u,v) return math.max(0,u-sa)+math.max(0,v-sb) end
    for _,r in ipairs(stats) do
        if not r.blocked then
            a,b,count=a+r.add,b+r.swap,count+1
            r.budget=need(a,b)<=maxStones
            if r.budget then k,pa,pb=count,a,b end
        end
    end
    local function entry(title,n,u,v,base)
        local x,y=math.max(0,u-sa),math.max(0,v-sb)
        local g=base and (x+y)*1000000 or (x+y)*487500
        local h=base and x*164+y*104 or (x+y)*10
        shop[#shop+1]={setId=#shop+1,name=title.."  ·  "..n.." "..L.cards,need=x+y,buyA=x,buyB=y,
            base=base,estimateGold=g,estimateSouls=h}
    end
    entry(L.budget,k,pa,pb)
    entry(L.premium,count,a,b)
    entry(L.base,count,a,b,true)
    local wallet={}
    local function balance(t)
        if not wallet[t] then wallet[t]=GetPlayerCurrency(t) or 0 end
        return wallet[t]
    end
    local function priority(r)
        if r.locked or r.blocked then return 7 end
        if r.classic then return 5 end
        if r.n>0 then return (r.add<=sa and r.swap<=sb) and 2 or 4 end
        if r.max then return 6 end
        if r.ready and (balance(r.types[1])>=r.prices[1] or balance(r.types[2])>=r.prices[2]) then return 1 end
        return r.star==5 and balance(1)>=r.cost and 3 or 4
    end
    for _,r in ipairs(cards) do r.priority=priority(r) end
    table.sort(cards,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        if a.star~=b.star then return a.star>b.star end
        return a.id<b.id
    end)
    rows={classic,stats,stars,boost,shop,cards}
    local goal={}
    for i,v in ipairs(wanted) do goal[i]=colored(v) end
    headline={L.classic.."   •   "..#classic,
        #stats.."   •   "..table.concat(goal,"   /   "),
        L.cards.."   "..#stars.."    •    "..L.ready.."   "..ready.."    •    5/5   "..done,
        #boost.."   •   "..L.best.."    •    "..num(total).." "..dias,
        num(coins).." "..L.coins.."    •    "..L.bag.."   "..sa.." × "..item(chance).."   /   "..sb.." × "..item(change)}
    headline[6]=L.goal.."    •    "..table.concat(goal,"   /   ")
    return rows
end
local function button(b,show,text)
    if show then b:SetText(text);b:Show() else b:Hide() end
end
local white,green,dim,amber="|cfff5f1e6","|cff83df9d","|cffb5bac2","|cffffc662"
local function tint(c,s) return c..s.."|r" end
local function decimal(n) return (string.format("%.1f",n):gsub("%.",comma and "," or ".")) end
local function summary(r)
    local tab=stage(r)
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
    local tab=stage(r)
    if tab==6 then return string.format(L.stay,r.star) end
    if tab==5 then return L.asmial end
    if Card_GetCardDeck()~=0 then return L.deck end
    if r.locked then return L.locked end
    if tab==2 then
        if r.max then return L.maximized end
        if r.shared then return L.shared end
        local a,b,locked=bag()
        if locked then return L.wait end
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
    {},
    {L.all,L.available,L.stats,L.shortMax}
}
local view,filter,busy={},1,false
local function lower(s)
    return (string.lower(s):gsub("Ä","ä"):gsub("Ö","ö"):gsub("Ü","ü"))
end
local function matches(r)
    if filter==1 then return true end
    if tab==6 then
        return filter==2 and r.priority<=3 and Card_GetCardDeck()==0 or filter==3 and r.n and r.n>0 or filter==4 and r.priority==6
    end
    if tab==2 then
        return filter==2 and r.budget or filter==3 and r.n==1 or filter==4 and r.blocked
    elseif tab==3 then return filter==2 and r.ready and not r.locked or filter==3 and r.star==4 or filter==4 and r.star==5
    elseif tab==4 then return filter==2 and r.star==5 or filter==3 and r.cost<=250 or filter==4 and r.cost<=500 end
end
local function info(r)
    if tab==6 then
        if r.priority==7 then return tint(amber,r.blocked or L.locked) end
        if r.classic then return L.classic.."    •    "..num(r.cost).." "..L.gold end
        if r.n>0 then return tint(r.priority==2 and green or amber,L.editStats.."  ("..r.n..")") end
        if r.max then return tint(green,L.reached) end
        if r.star==5 then return L.max end
        return tint(r.priority==1 and green or dim,string.format(L.unlock,r.star+1))
    end
    if tab==1 then return tint(dim,num(r.cost).." "..L.gold) end
    if tab==2 then
        if r.blocked then return tint(amber,r.blocked) end
        return tint(r.budget and green or dim,L.need.." "..r.n)
    end
    if tab==3 then
        local status=r.locked and tint(amber,L.locked) or r.ready and tint(green,L.ready) or r.star==5 and tint(amber,L.done) or tint(dim,L.open)
        return (r.max and tint(dim,L.shortMax).."    " or "")..status
    end
    if tab==4 then return tint(green,"+"..decimal(r.gain).." "..L.points).."    "..tint(white,num(r.cost).." "..dias) end
    return tint(white,r.base and num(r.estimateGold).." "..L.gold or num(r.need*12).." "..L.coins)
end
local function line(i,k,v,c)
    _G["ACPKey"..i]:SetText(tint(dim,k or ""))
    _G["ACPVal"..i]:SetText(tint(c or white,v or ""))
end
-- Shop 0 trades for gold and souls. Shop 4 adds one explicitly chosen currency.
-- Index zero is a valid offer. Never fall back to another payment method.
local function shopID()
    if DynamicShopFrame and DynamicShopFrame:IsVisible() then return DynamicShop_GetShopID() end
end
local function unitOffer(i,id,mode,n)
    local _,_,count,stock,_,t,g,k,h,third,extra,sold,index,product=DynamicShop_GetItemInfo(i)
    if product~=id or index~=i or sold~=false or stock~=1 or not count or count<n then return end
    if t~=0 or k~=23 or not g or g<=0 or not h or h<=0 then return end
    if mode==0 then
        if extra~=0 then return end
    elseif third~=mode or not extra or extra<=0 then return end
    return {i=i,g=g,h=h,extra=extra}
end
local function extraPrice(q)
    return num(q.extra).." "..(q.mode==32 and L.coins or dias)
end
local function quote(r,a,b,mode)
    local store=shopID()
    if not r or not r.n or r.n==0 or (store~=0 and store~=4) then return end
    if not ((store==0 and mode==0) or (store==4 and (mode==32 or mode==1))) then return end
    local u,v=math.max(0,r.add-a),math.max(0,r.swap-b)
    if u+v==0 or u+v>4 then return end
    local q={buy=true,card=r.id,plan=r.plan,values=r.values,star=r.star,kind=r.kind,a=a,b=b,u=u,v=v,g=0,h=0,extra=0,mode=mode,
        store=store,epoch=epoch,offers={}}
    for i=0,DynamicShop_GetItemCount()-1 do
        local id=select(14,DynamicShop_GetItemInfo(i))
        local n=(id==chance and u or id==change and v) or 0
        if n>0 then
            local o=unitOffer(i,id,mode,n)
            if o then
                if q.offers[id] then return end
                q.offers[id]=o
                q.g,q.h,q.extra=q.g+n*o.g,q.h+n*o.h,q.extra+n*o.extra
            end
        end
    end
    if (u>0 and not q.offers[chance]) or (v>0 and not q.offers[change]) then return end
    q.common=num(q.g).." "..L.gold.." + "..price(q.h,23)
    q.cost=q.common
    if mode~=0 then q.cost=q.cost.." + "..extraPrice(q) end
    return q
end
local function options(r,a,b)
    if shopID()==4 then return quote(r,a,b,32),quote(r,a,b,1) end
    return quote(r,a,b,0)
end
local function shortfall(u,v)
    local needs={}
    if u>0 then needs[#needs+1]=u.." × "..item(chance) end
    if v>0 then needs[#needs+1]=v.." × "..item(change) end
    return table.concat(needs," + ")
end
local function details(r,msg)
    local tab=stage(r)
    local toggle=r and (tab==3 or tab==4 or tab==6) and (r.star<5 or tab==3) and not run and not armed
        and not (tab==3 and r.max and not alternate)
    button(ACPSwitch,toggle,tab==3 and (r and r.max and L.prev or L.now) or tab==6 and L.stars or L.raiseStar)
    if r then icon(ACPHeroIcon,r);ACPHeroIcon:Show() else ACPHeroIcon:Hide() end
    local state=r and (r.classic and L.classic or r.n and L.desired.."   "..(4-r.n).."/4" or L.shop) or ""
    ACPStage:SetText(tint(dim,state))
    local action=({L.convertBtn,L.editStats,L.nextStar,L.max,L.shop,L.reached})[tab]
    if r and tab==3 and r.star<5 then action=string.format(L.unlock,r.star+1) end
    local readOnly=tab==2 and r and (r.blocked or Card_GetCardDeck()~=0)
    ACPGuide:SetText(r and tint(amber,readOnly and L.protected or shopping and L.shop or action) or "")
    local offer,alternative
    local note,priceText,status="","",""
    for i=1,4 do line(i) end
    for i=1,5 do
        local star=_G["ACPStar"..i]
        if r and r.n then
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
            note=L.before
            local changes={}
            for _,step in ipairs(r.steps) do changes[step.new]=step.old end
            for i,v in ipairs(wanted) do
                local old=changes[v]
                if old then
                    line(i,old==0 and L.empty or colored(old).."  "..decimal(r.attributes[old].Value),colored(v),amber)
                else
                    line(i,colored(v).."  "..decimal(r.attributes[v].Value),L.retain,green)
                end
            end
            priceText=readOnly and "" or summary(r)
            local a,b=bag()
            local u,v=math.max(0,r.add-a),math.max(0,r.swap-b)
            if u+v>0 and why==L.review then
                priceText=L.lack.."  ·  "..shortfall(u,v)
                offer,alternative=options(r,a,b)
                local first=offer or alternative
                if first then
                    why=first.mode==0 and first.cost or first.common.."\n"..L.pay
                else
                    why=shopID()~=nil and L.unavailable or L.openShop
                end
            end
            if shopping or type(armed)=="table" then
                local buying=type(armed)=="table"
                note=buying and L.buy or L.bag.." / "..L.need
                line(1,item(chance),buying and u or a.." / "..r.add,u>0 and amber or green)
                line(2,item(change),buying and v or b.." / "..r.swap,v>0 and amber or green)
                local first=buying and armed or offer or alternative
                if first then
                    line(3,currency(23),num(first.h))
                    line(4,L.gold,num(first.g))
                else
                    line(3,item(chance).." · "..L.remaining,u)
                    line(4,item(change).." · "..L.remaining,v)
                end
                priceText=u+v>0 and L.lack.."  ·  "..shortfall(u,v) or ""
                if not why then status=L.ready end
            end
        elseif tab==3 then
            note=L.current
            for i,v in ipairs(wanted) do
                local a=r.attributes[v]
                line(i,colored(v),decimal(a.Value).."  /  "..decimal(a.Max),green)
            end
            if r.star<5 then
                if r.ready then
                    priceText=r.max and L.reached or L.cheaper
                    status=L.pay
                else
                    local needs={}
                    if r.dust>0 then needs[#needs+1]=L.remove.."  "..r.dust end
                    if r.kills>0 then needs[#needs+1]=L.kill.."  "..r.kills end
                    priceText=#needs>0 and table.concat(needs,"    ·    ") or L.missing
                end
            end
        elseif tab==4 or tab==6 then
            note=tab==4 and L.result or L.current
            for i,v in ipairs(wanted) do
                local a=r.attributes[v]
                line(i,colored(v),decimal(a.Value)..(tab==4 and "   →   " or "  /  ")..decimal(a.Max),a.Value<a.Max and green or white)
            end
            priceText="+"..decimal(r.gain).. " "..L.points.."   •   "..num(r.cost).." "..dias
            if tab==6 then priceText=tint(green,L.shortMax.."   4/4") end
            status=tab==4 and (string.format(L.stay,r.star)..(r.star<5 and "  "..L.cheaper or "")) or ""
        else
            note=L.need
            line(1,item(chance),r.buyA)
            line(2,item(change),r.buyB)
            line(3,currency(23),num(r.estimateSouls))
            line(4,L.gold,num(r.estimateGold))
            priceText=r.base and L.base or num(r.need*12).." "..L.coins.." "..L.orText.." "..num(r.need*45).." "..dias
        end
    end
    if tab==3 and r and r.star<5 and not r.max then
        local now=r.star==0 and 100 or Card_GetBoostPriceReduction(r.star)
        local later=Card_GetBoostPriceReduction(r.star+1)
        local savings=""
        if now and later and now>later and later>=0 and r.cost>0 then
            savings=L.max.."   "..num(r.cost).." → ~"..num(math.floor(r.cost*later/now+0.5)).." "..dias
        end
        if not r.ready and why and not r.locked and Card_GetCardDeck()==0 then
            why=L.cheaper.."\n"..savings
        elseif r.ready then
            priceText=L.cheaper.."\n"..savings
        end
    end
    if r and tab==3 and r.star==5 then ACPGuide:SetText(tint(green,L.stars.."    5/5")) end
    for i=1,4 do
        local bg=_G["ACPLine"..i]
        if r and (tab~=1 or i<=2) then bg:Show() else bg:Hide() end
    end
    local buying=type(armed)=="table"
    if buying then action=L.buy end
    if armed then
        priceText=tint(amber,msg or "")
        ACPGuide:SetText(tint(amber,L.check.."   ·   "..action))
    end
    local changing=r and tab==2 and not shopping and not buying
    ACPAfter:SetText(changing and tint(amber,readOnly and L.desired or L.after) or "")
    ACPHint:SetText(tint(changing and white or dim,note))
    ACPPrice:SetText(priceText)
    ACPStatus:SetText(armed and "" or tint((msg or why) and amber or dim,msg or (run and L.wait) or why or status))
    local ok=r and not why and not run and not armed
    local confirmAction=buying and (armed.mode==0 and L.buy or extraPrice(armed)) or action
    action=L.check.."   •   "..action
    button(ACPFirst,ok,ok and (tab==3 and price(r.prices[1],r.types[1]) or action))
    button(ACPSecond,ok and tab==3,ok and tab==3 and price(r.prices[2],r.types[2]))
    if r and not armed and not run and tab==2 and not r.blocked and Card_GetCardDeck()==0 then
        if offer or alternative then
            if shopID()==4 then
                button(ACPSwitch,true,shopping and L.prev or L.shop)
                button(ACPFirst,offer,offer and L.check.."   ·   "..extraPrice(offer))
                button(ACPSecond,alternative,alternative and L.check.."   ·   "..extraPrice(alternative))
            else
                button(ACPFirst,true,L.check.."   ·   "..L.buy)
                button(ACPSecond,true,shopping and L.prev or L.shop)
            end
        else
            button(ACPSecond,true,shopping and L.prev or L.shop)
        end
    end
    button(ACPConfirm,armed,L.confirm.."   ·   "..confirmAction)
    button(ACPCancel,armed or run,run and L.stop or L.cancel)
end
local function render(msg)
    local pages=math.max(1,math.ceil(#view/8))
    page=math.max(1,math.min(page,pages))
    ACPIntro:SetText(tab==6 and tint(white,L.pickCard) or "")
    ACPHead:SetText(tint(dim,headline[tab]))
    ACPBack:SetText(L.desired)
    for i=1,6 do
        local active=_G["ACPActive"..i]
        if tab~=6 and i==tab then active:Show() else active:Hide() end
        local b=_G["ACPTab"..i]
        if tab==6 then
            button(b,i==5,L.lists)
        else
            button(b,true,i==6 and L.prev or tabs[i])
        end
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
            icon(_G["ACPIcon"..i],r)
            _G["ACPCountRow"..i]:SetText(r.n and tint(amber,r.star.."/5") or "")
            local bar=_G["ACPBar"..i]
            local shade=_G["ACPShade"..i]
            if r==selected then
                bar:Show()
                shade:SetColor(.123,.246,.235)
            else
                bar:Hide()
                local v=i%2==1 and .107 or .083
                shade:SetColor(v,v-.009,v-.02)
            end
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
local function rebuild(msg,keep,retain)
    local q=lower(ACPSearch:GetText() or "")
    view={}
    for _,r in ipairs(rows[tab]) do
        if tab==5 or (matches(r) and string.find(lower(r.name),q,1,true)) then view[#view+1]=r end
    end
    page=math.max(1,math.min(math.ceil(#view/8),page))
    local switched=alternate
    armed,alternate,shopping=nil,false,false
    selected=view[(page-1)*8+1]
    if keep then
        for j,r in ipairs(view) do
            if (r.id or r.setId)==keep then selected=r;page=math.ceil(j/8);alternate=retain and switched or false;break end
        end
    end
    render(msg)
end
function M.Search()
    if busy or run or not rows[tab] or not ACPWindow:IsVisible() then return end
    page=1
    rebuild()
end
function M.Filter(i)
    if run then return end
    ACPSearch:ClearFocus()
    filter,page=i,1
    rebuild()
end
function M.Refresh(msg)
    if run or not ACPWindow:IsVisible() then return end
    M.Scan(CardNew_GetCardsData().Cards)
    rebuild(msg,selected and (selected.id or selected.setId),not msg)
end
local function reset()
    busy=true
    filter,page=1,1
    ACPSearch:SetText("")
    ACPSearch:ClearFocus()
    busy=false
end
local previous
function M.Open(resume)
    if run then return end
    if not saved() then return setup() end
    loadGoal(saved())
    ACPBack:SetText(L.goal)
    ACPRefresh:SetText(L.refresh)
    ACPClear:SetText(L.clear)
    ACPTitle:SetText("Arcadia Card Planner     •     "..M.version.."     •     /acp")
    for _,f in ipairs({ACPDetail,ACPHead,ACPTitle,ACPPrice}) do
        if f.SetFontSize then f:SetFontSize(f==ACPDetail and 15 or 13) end
    end
    for i=1,4 do
        for _,k in ipairs({"ACPKey","ACPVal"}) do
            local field=_G[k..i]
            if field.SetFontSize then field:SetFontSize(13) end
        end
    end
    for i=1,8 do
        local f=_G["ACPName"..i]
        if f.SetFontSize then f:SetFontSize(13) end
    end
    dirty=false
    if resume and selected then
        if resume=="saved" and tab==6 then filter=1 end
        ACPWindow:Show()
        return M.Refresh()
    end
    reset()
    tab,previous=6,nil
    M.Scan(CardNew_GetCardsData().Cards)
    ACPWindow:Show()
    rebuild()
end
function M.Page(d,t)
    if run then return end
    ACPSearch:ClearFocus()
    local keep=t and selected and selected.id
    if t then
        if tab==6 and t~=6 then
            previous={q=ACPSearch:GetText(),id=keep,filter=filter,page=page}
        end
        tab=t
        reset()
        if t==6 and previous then
            if not keep or keep==previous.id then
                busy=true
                ACPSearch:SetText(previous.q or "")
                busy=false
                keep,filter,page=previous.id,previous.filter,previous.page
            end
            previous=nil
        end
    else page=page+d end
    rebuild(nil,keep)
end
function M.Wheel(delta)
    if run or armed or not delta or delta==0 then return end
    if delta>0 and page>1 then M.Page(-1)
    elseif delta<0 and page*8<#view then M.Page(1) end
end
function M.Pick(i)
    if run then return end
    ACPSearch:ClearFocus()
    selected=view[(page-1)*8+i]
    armed,alternate,shopping=nil,false,false
    render()
end
function M.Stop(hidden)
    local running=run
    armed,run=nil,nil
    if not hidden then
        if running then M.Refresh(L.stopped) else render() end
    end
end
local function charge(r,i)
    local tab=stage(r)
    if tab==1 then return num(r.cost).." "..L.gold,gold()>=r.cost end
    if tab==2 then return summary(r),true end
    if tab==3 then return price(r.prices[i],r.types[i]),GetPlayerCurrency(r.types[i])>=r.prices[i] end
    return num(r.cost).." "..dias,GetPlayerCurrency(1)>=r.cost
end
function M.Switch()
    if not selected or armed or run then return end
    ACPSearch:ClearFocus()
    local s=stage(selected)
    if s==2 then shopping=not shopping;render();return end
    if s~=3 and s~=4 and not (s==6 and selected.star<5) then return end
    if tab==6 then alternate=not alternate;render()
    else M.Page(0,s==3 and 4 or 3) end
end
function M.Arm(i)
    local r=selected
    if not r or run or armed then return end
    ACPSearch:ClearFocus()
    local tab=stage(r)
    if tab==2 then
        if reason(r)==L.review then
            local first,second=options(r,bag())
            if i==1 or (i==2 and shopID()==4 and (first or second)) then
                local q=first
                if i==2 then q=second end
                if not q then return render(L.unavailable) end
                armed=q
                return render(shortfall(q.u,q.v).."\n"..q.cost)
            end
        end
        if i==2 then return M.Switch() end
    end
    if i~=1 and not (i==2 and tab==3) then return end
    if not r or reason(r) or run or armed then return end
    local text,enough=charge(r,i)
    if not enough then return render(L.funds.."   •   "..text) end
    shopping,armed=false,i
    local note=tab==4 and ("\n"..string.format(L.stay,r.star)) or tab==1 and ("\n"..L.permanent) or tab==2 and ("\n"..L.applyAll) or ""
    render(L.cost.."   •   "..text..note)
end
local function option(opts,id,current)
    for index,v in ipairs(opts or {}) do
        if v[3]==id and (not current or v[4]~=true) then return index end
    end
end
local function applyStone(r)
    local s=r.steps[1]
    -- The native frame stays open between stones. Never replace another card.
    if CardStoneFrame:IsVisible() then
        local _,_,active=CardStoneFrame_GetCardInfo()
        if active~=r.id then return false,L.otherCard end
    elseif CardStoneFrame_SetCard(r.id,true)~=1 then
        return false,L.locked
    end
    CardStoneFrame_SetStone(s.stone)
    local _,_,id=CardStoneFrame_GetCardInfo()
    local _,_,count,item=CardStoneFrame_StoneInfo()
    if id~=r.id then return false,L.otherCard end
    if item~=s.stone or not tonumber(count) or tonumber(count)<1 or CardStoneFrame_StoneType()~=(s.old==0 and 8 or 5) then
        return false,L.stoneError.."  "..summary(r)
    end
    local oldIndex=s.old~=0 and option(CardStoneFrame_GetTargetAttribute(),s.old,true)
    local newIndex=option(CardStoneFrame_GetNowAttribute(),s.new)
    if s.old~=0 and not oldIndex then return false,L.attrError.."  "..colored(s.old) end
    if not newIndex then return false,L.attrError.."  "..colored(s.new) end
    local check=CardStoneFrame_CheckEnchant(s.old,s.new)
    if not check then return false,L.locked end
    if check.Maximized then return false,L.maximized end
    if check.Mirrored then
        local other=check.Card and check.Card.Deck2
        if not other or other.AbilityCount~=0 then return false,L.deckTwo end
    end
    for _,v in ipairs(check.MaximizedAttributes or {}) do if v==s.old then return false,L.maximized.."  "..colored(s.old) end end
    CardStoneFrame_Enchant(s.old,s.new)
    return true
end
local function dispatch(r,i)
    local tab=stage(r)
    run={r=r,start=GetTime()}
    if tab==1 then Card_ConvertNewSystem(r.id)
    elseif tab==2 then return applyStone(r)
    elseif tab==3 then CardNew_UpgradeCardStar(r.id,r.types[i])
    else CardNew_CardShare(r.id) end
    return true
end
local function send(r,i)
    local ok,sent,why=pcall(dispatch,r,i)
    if not ok or not sent then
        run=nil
        return M.Refresh(why or (stage(r)==2 and L.stoneError or L.error))
    end
    render()
end
local function buyNext(q)
    local r=M.Read(q.card,CardNew_GetCardsData().Cards[q.card])
    local a,b=bag()
    local live=r and quote(r,a,b,q.mode)
    if not live or live.epoch~=q.epoch or live.plan~=q.plan or selected.id~=q.card or
        live.values~=q.values or live.star~=q.star or live.kind~=q.kind or
        a~=q.a or b~=q.b or live.u~=q.u or live.v~=q.v or reason(r)~=L.review then
        run=nil;return M.Refresh(L.changed)
    end
    for id,o in pairs(live.offers) do
        local orig=q.offers[id]
        if not orig or orig.i~=o.i or orig.g~=o.g or orig.h~=o.h or orig.extra~=o.extra then run=nil;return M.Refresh(L.changed) end
    end
    if gold()<live.g or GetPlayerCurrency(23)<live.h or (q.mode~=0 and GetPlayerCurrency(q.mode)<live.extra) then
        run=nil;return M.Refresh(L.funds)
    end
    local id=q.u>0 and chance or change
    if id==chance then q.u=q.u-1;q.a=q.a+1 else q.v=q.v-1;q.b=q.b+1 end
    run={purchase=q,start=GetTime()}
    local ok,result=pcall(DynamicShop_BuyItem,live.offers[id].i,1)
    if not ok or result==false then run=nil;return M.Refresh(L.error) end
    render()
end
function M.Confirm()
    if not armed or run or not ACPWindow:IsVisible() then return end
    local i,old=armed,selected
    armed=nil
    if type(i)=="table" then return buyNext(i) end
    local r=M.Read(old.id,CardNew_GetCardsData().Cards[old.id])
    if not r or r.locked~=old.locked or r.kind~=old.kind or r.classic~=old.classic or stage(r)~=stage(old) or r.star~=old.star or r.cost~=old.cost or r.offer~=old.offer or r.values~=old.values
        or r.plan~=old.plan or r.shared~=old.shared or r.max~=old.max or reason(r)
        or not select(2,charge(r,i)) then return M.Refresh(L.changed) end
    send(r,i)
end
function M.Event(c)
    if run and run.r and c and c.GUID==run.r.id then run.changed=true
    elseif not run and ACPWindow:IsVisible() then dirty=3 end
end
function M.Inventory(event)
    if event=="DYNAMICSHOP_OPEN" or event=="DYNAMICSHOP_CLOSE" then epoch=epoch+1 end
    if ACPWindow:IsVisible() then
        local need=event=="CardDeckChanged" and 3 or event=="BAG_ITEM_UPDATE" and 1 or 2
        dirty=math.max(need,dirty or 0)
    end
end
function M.Update()
    if not run then
        if dirty and ACPWindow:IsVisible() then
            local refresh,full=dirty==2,dirty==3
            dirty=false
            if full then return M.Refresh() end
            local a,b,locked=bag()
            if type(armed)=="table" and (armed.store~=shopID() or armed.epoch~=epoch) then return M.Refresh(L.changed) end
            if a~=stockA or b~=stockB or locked~=pendingStock then M.Refresh()
            elseif refresh and not armed then render() end
        end
        return
    end
    if GetTime()-run.start>12 then
        run=nil
        return M.Refresh(L.error)
    end
    if run.purchase then
        if GetTime()<(run.poll or 0) then return end
        run.poll=GetTime()+0.1
        local q=run.purchase
        local a,b,locked=bag()
        if not locked and a==q.a and b==q.b then
            if q.u+q.v==0 then
                run,dirty=nil,false
                return M.Refresh(L.received)
            end
            return buyNext(q)
        end
        return
    end
    if not run.changed then
        if GetTime()<(run.poll or 0) then return end
        run.poll=GetTime()+0.1
    end
    run.changed=false
    local old=run.r
    local r=M.Read(old.id,CardNew_GetCardsData().Cards[old.id])
    if not r then run=nil;return M.Refresh(L.error) end
    local tab=stage(old)
    if tab==2 then
        if r.classic or r.n~=old.n-1 then return end
        if not r.attributes[old.steps[1].new] then run=nil;return M.Refresh(L.changed) end
        for t in pairs(old.attributes) do
            if t~=old.steps[1].old and not r.attributes[t] then run=nil;return M.Refresh(L.changed) end
        end
        local expected={}
        for i=2,old.n do expected[old.steps[i].new]=old.steps[i].old end
        for _,s in ipairs(r.steps) do
            if expected[s.new]~=s.old then run=nil;return M.Refresh(L.changed) end
        end
        if r.n>0 then
            local why=reason(r)
            if why==L.wait then return end
            if why then run=nil;return M.Refresh(why) end
            return send(r,1)
        end
    elseif tab==1 and r.classic or tab==3 and r.star<=old.star or tab==4 and not r.max then return end
    run=nil
    M.FocusCard()
    M.Refresh(L.finished.."   •   "..old.name)
end


function M.FocusCard()
    if tab~=6 then
        tab=6
        reset()
    end
    filter=1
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

