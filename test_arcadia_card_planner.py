import unittest
from pathlib import Path
import xml.etree.ElementTree as ET
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parent / "ArcadiaCardPlanner"


class CardPlanner(unittest.TestCase):
    def test_locales_and_goals(self):
        codes = sorted(f.stem for f in (ROOT / 'Locales').glob('*.lua'))
        self.assertEqual(len(codes), 11)
        for code in codes:
            with self.subTest(code=code):
                lua = LuaRuntime()
                lua.globals().lang = code
                lua.execute("""
                    function SaveVariablesPerCharacter() end
                    function GetLanguage() return lang end
                    function TEXT(s) return s end
                    SlashCmdList={}
                    function GetBagCount() return 0,0,0 end
                    function GetPlayerCurrency() return 1200 end
                    function GetPlayerMoney() return 10000000 end
                    function Card_GetCardDeck() return 0 end
                    function CardNew_GetCardsData() return {Cards={}} end
                """)
                for name in (ROOT / "ArcadiaCardPlanner.toc").read_text().splitlines():
                    if name.endswith('.lua'):
                        lua.execute((ROOT / name).read_text('utf8'))
                    else:
                        tree = ET.parse(ROOT / name)
                        for item in tree.findall('.//*[@name]'):
                            lua.execute("""
                                _G[...]=setmetatable({
                                    IsVisible=function() return true end,
                                    GetText=function() return "" end,
                                }, {__index=function() return function() end end})
                            """, item.get('name'))
                        for scripts in tree.findall('.//{*}Scripts'):
                            for h in scripts:
                                lua.execute('assert(loadstring(...))', h.text)
                lua.execute("""
                    local M=ArcadiaCardPlanner
                    for k in pairs(M.Locales.EN) do assert(M.Locales[lang][k],k) end
                    assert(not M.Valid({2,3,6,6}) and not M.Valid({2,3,6,7}))
                    M.Open()
                    M.Preset(2)
                    M.Choose(8)
                    M.Save()
                    assert(not ArcadiaCardPlannerDB)
                    M.Choose(8)
                    M.Save()
                    assert(ArcadiaCardPlannerDB.wanted[4]==15)
                    local c={NewSystem=true,CardType=2,Star=5,Deck1={Obtained=true,Ability={}}}
                    for i,t in ipairs({12,2,6,3}) do
                        c.Deck1.Ability[i]={Type=t,Value=1,Max=2,ValueString="1"}
                    end
                    assert(M.Read(1,c).swap==3)
                    M.Preset(1)
                    M.Save()
                    assert(M.Read(1,c).n==0)
                    for i=1,6 do M.Page(0,i) end
                    local function capture(self,t) self.text=t end
                    ACPDetail.SetText=capture
                    ACPGuide.SetText=capture
                    ACPStatus.SetText=capture
                    ACPVal1.SetText=capture
                    local data={}
                    function CardNew_GetCardsData() return {Cards=data} end
                    function Card_GetBoostPriceReduction() return 90 end
                    function NewCardFrame_ReductionOfRequirements(n) return n end
                    function Card_GetConvertNewSystemCost() return 500 end
                    function GetPlayerMoney() return 500 end
                    function GetTime() return 0 end
                    local sent=0
                    function CardNew_UpgradeCardStar(id,t)
                        assert(id==1 and t==1)
                        sent=sent+1
                    end
                    function CardNew_CardShare(id)
                        assert(id==1)
                        sent=sent+1
                    end
                    c.SharedPrice=120
                    c.Star=4
                    c.QuestBarType=1
                    c.Sprayed=1
                    c.RequiredSprayed=1
                    c.Price1,c.Price2,c.PriceType1,c.PriceType2=10,20,1,2
                    data[1]=c
                    data[2]={NewSystem=false,CardType=0,DBCardType=2,Deck1={Obtained=true}}
                    data[3]={NewSystem=true,CardType=2,Star=5,SharedPrice=120,Deck1={Obtained=true,Ability={}}}
                    local function onCard(n) return ACPDetail.text:find("Sys"..n.."_name",1,true) end
                    M.Open()
                    assert(onCard(1))
                    ACPKey1.SetText=capture
                    ACPPrice.SetText=capture
                    c.Star,c.QuestBarType,c.Sprayed,c.RequiredExperience,c.Experience=0,0,0,6,0
                    M.Refresh()
                    assert(ACPKey1.text:find("SYS_WEAREQTYPE_12",1,true))
                    assert(ACPVal1.text:find("1",1,true) and ACPVal1.text:find("2",1,true))
                    assert(ACPPrice.text:find("6",1,true) and ACPPrice.text:find("1",1,true))
                    assert(ACPStatus.text:find(M.Locales[lang].cheaper,1,true))
                    assert(ACPStatus.text:find("108",1,true))
                    c.Star,c.QuestBarType,c.Sprayed=4,1,1
                    M.Refresh()
                    M.Switch()
                    assert(ACPGuide.text:find(M.Locales[lang].max,1,true))
                    assert(ACPStatus.text:find("4/5",1,true))
                    M.Arm(1)
                    M.Stop()
                    M.Confirm()
                    assert(sent==0 and onCard(1))
                    M.Switch()
                    M.Arm(1)
                    c.Price1=11
                    M.Confirm()
                    assert(sent==0)
                    M.Arm(1)
                    M.Confirm()
                    assert(sent==1)
                    c.Star=5
                    M.Event({GUID=1})
                    M.Update()
                    assert(onCard(1) and ACPGuide.text:find(M.Locales[lang].max,1,true))
                    M.Arm(1)
                    M.Confirm()
                    assert(sent==2)
                    c.IsAbilityMaximized=true
                    M.Event({GUID=1})
                    M.Update()
                    assert(onCard(1) and ACPGuide.text:find(M.Locales[lang].reached,1,true))
                    M.Arm(1)
                    M.Confirm()
                    assert(sent==2)
                    M.Filter(3)
                    assert(onCard(3))
                    M.Arm(2)
                    assert(onCard(3) and ACPVal1.text:find("4",1,true))
                    M.Arm(1)
                    M.Confirm()
                    assert(sent==2)
                    M.Arm(2)
                    M.Page(0,1)
                    assert(onCard(2))
                    M.Arm(1)
                    M.Stop()
                    M.Confirm()
                    assert(sent==2)
                    -- Tirktörk has one unwanted attribute and three empty slots.
                    ColoredAttributeArray={[14]="[SC_SKILLTIPS_MDEF]",[12]="[SC_SKILLTIPS_01]"}
                    function GetReplaceSystemKeyword(k)
                        return "|cffffff00"..k.."|r"
                    end
                    ACPKey1.SetText=capture
                    ACPKey2.SetText=capture
                    ACPAfter.SetText=capture
                    ACPPrice.SetText=capture
                    data[3].Deck1.Ability={{Type=14,Value=7,Max=15,ValueString="7"}}
                    M.Open()
                    M.Filter(3)
                    assert(onCard(3))
                    assert(ACPKey1.text:find("|cffffff00[SC_SKILLTIPS_MDEF]|r  7",1,true))
                    assert(ACPKey2.text:find(M.Locales[lang].empty,1,true))
                    assert(ACPVal1.text:find("[SC_SKILLTIPS_01]",1,true))
                    assert(ACPAfter.text:find(M.Locales[lang].after,1,true))
                    assert(ACPPrice.text:find("3 ×",1,true) and ACPPrice.text:find("1 ×",1,true))
                    M.Arm(1)
                    M.Confirm()
                    assert(sent==2)
                    local active,stone=99,nil
                    CardStoneFrame={IsVisible=function() return active~=nil end}
                    function CardStoneFrame_GetCardInfo() return nil,nil,active end
                    function CardStoneFrame_SetCard(id) active=id return 1 end
                    function CardStoneFrame_SetStone(id) stone=id end
                    function CardStoneFrame_StoneInfo() return nil,nil,1,stone end
                    function CardStoneFrame_StoneType() return stone==1244645 and 5 or 8 end
                    function CardStoneFrame_GetTargetAttribute() return {{"",nil,14,false}} end
                    function CardStoneFrame_GetNowAttribute() return {{"",nil,12},{"",nil,2},{"",nil,6},{"",nil,3}} end
                    function CardStoneFrame_CheckEnchant() return {Mirrored=true,Card={Deck2={AbilityCount=0}}} end
                    function GetBagCount() return 0,0,2 end
                    function GetBagItemInfo(i)
                        return nil,nil,nil,i==1 and 3 or 1,false,nil,i==1 and 1244647 or 1244645
                    end
                    local requests={}
                    function CardStoneFrame_Enchant(old,new)
                        requests[#requests+1]={old,new,stone}
                    end
                    M.Refresh()
                    M.Arm(1)
                    assert(#requests==0)
                    M.Confirm()
                    assert(#requests==0 and active==99 and ACPStatus.text:find(M.Locales[lang].otherCard,1,true))
                    active=3
                    M.Arm(1)
                    M.Confirm()
                    for i,t in ipairs({12,2,6,3}) do
                        assert(#requests==i and requests[i][1]==(i==1 and 14 or 0))
                        assert(requests[i][2]==t and requests[i][3]==(i==1 and 1244645 or 1244647))
                        M.Update()
                        assert(#requests==i)
                        data[3].Deck1.Ability[i]={Type=t,Value=1,Max=2,ValueString="1"}
                        M.Event({GUID=3})
                        M.Update()
                    end
                    assert(#requests==4 and onCard(3) and sent==2)
                    data[3].Deck1.Ability={{Type=14,Value=7,Max=15,ValueString="7"}}
                    local tick=0
                    function GetTime() tick=tick+0.2;return tick end
                    local owned,bought,unit=0,0,104
                    function GetBagItemInfo(i)
                        return nil,nil,nil,i==1 and 3 or owned,false,nil,i==1 and 1244647 or 1244645
                    end
                    DynamicShopFrame={IsVisible=function() return true end}
                    function DynamicShop_GetShopID() return 0 end
                    function DynamicShop_GetItemCount() return 1 end
                    function DynamicShop_GetItemInfo(i)
                        return "icon","name",32762,1,4,0,1000000,23,unit,0,0,false,0,1244645
                    end
                    function GetPlayerMoney() return 10000000 end
                    function DynamicShop_BuyItem(i,n) assert(i==0 and n==1);bought=bought+1 end
                    M.Open()
                    M.Filter(3)
                    M.Arm(1)
                    unit=105
                    M.Confirm()
                    assert(bought==0)
                    M.Arm(1)
                    M.Confirm()
                    M.Update()
                    assert(bought==1)
                    owned=1
                    M.Inventory("BAG_ITEM_UPDATE")
                    M.Update()
                    M.Update()
                    assert(bought==1 and #requests==4)
                    owned=0
                    M.Inventory("BAG_ITEM_UPDATE")
                    M.Update()
                    assert(ACPPrice.text:find(M.Locales[lang].lack,1,true))
                    owned=1
                    M.Inventory("BAG_ITEM_UPDATE")
                    M.Update()
                    assert(not ACPPrice.text:find(M.Locales[lang].lack,1,true))
                    function CardStoneFrame_CheckEnchant() return {Mirrored=true,Card={Deck2={AbilityCount=1}}} end
                    M.Arm(1)
                    M.Confirm()
                    assert(#requests==4 and ACPStatus.text:find(M.Locales[lang].deckTwo,1,true))
                """)


class ClientFlow(unittest.TestCase):
    """Run the actual XML button handlers against the client's Lua 5.1 API boundary."""

    def setUp(self):
        lua = LuaRuntime()
        self.run_lua = lua.execute
        lua.execute("""
            function SaveVariablesPerCharacter() end
            function GetLanguage() return "EN" end
            function TEXT(s) return s end
            SlashCmdList={}
            ArcadiaCardPlannerDB={wanted={12,2,6,3}}
            local widget={}
            function widget:Show() self.on=true end
            function widget:Hide() self.on=false end
            function widget:IsVisible() return self.on end
            function widget:SetText(t) self.text=t end
            function widget:GetText() return self.text end
            function widget:SetEnable(e) self.enabled=e end
            function widget:ClearFocus() self.focus=false end
            function widget:make(name)
                _G[name]=setmetatable({on=true,enabled=true,text="",name=name},
                    {__index=function(_,k)
                        if type(k)=="string" and k:match("^[A-Z]") then
                            return widget[k] or function() end
                        end
                    end})
            end
            function create(name) widget:make(name) end
            function press(b)
                assert(b.on and b.enabled,b.name.." is unavailable")
                this=b
                b.click()
            end
            now=0
            function GetTime() return now end
            function tick() now=now+.2;M.Update() end
            stock={2,2}
            locks={}
            function GetBagCount() return 0,0,2 end
            function GetBagItemInfo(i) return i,"","",stock[i],locks[i],false,i==1 and 1244647 or 1244645 end
            balance={[0]=50000000,[1]=2500,[23]=1000,[32]=1200}
            function GetPlayerMoney() return balance[0] end
            function GetPlayerCurrency(t) return balance[t] or 0 end
            deck=0
            function Card_GetCardDeck() return deck end
            function NewCardFrame_ReductionOfRequirements(n) return n end
            function Card_GetBoostPriceReduction(n) return 100-10*n end
            function Card_GetConvertNewSystemCost() return 500000 end
            function ability(t,v,m) return {Type=t,Value=v,Max=m,ValueString=tostring(v)} end
            c={NewSystem=true,CardType=5,GUID=778741,Star=0,Shared=false,Locked=false,
                Deck1={Obtained=true,Ability={ability(3,2.9,3)}},Deck2={AbilityCount=0},
                IsAbilityMaximized=false,SharedPrice=800,QuestBarType=0,Sprayed=0,RequiredSprayed=1,
                Experience=0,RequiredExperience=6,ReductionZone=0,Price1=30,Price2=100,PriceType1=1,PriceType2=23}
            cards={[778741]=c}
            function CardNew_GetCardsData() return {Cards=cards} end
            shop=4
            DynamicShopFrame={IsVisible=function() return shop~=nil end}
            function DynamicShop_GetShopID() return shop end
            offers={
                {"","change",32767,1,4,0,487500,23,10,1,45,false,0,1244645},
                {"","change",32767,1,4,0,487500,23,10,32,12,false,1,1244645},
                {"","chance",32767,1,4,0,487500,23,10,1,45,false,2,1244647},
                {"","chance",32767,1,4,0,487500,23,10,32,12,false,3,1244647},
            }
            function DynamicShop_GetItemCount() return #offers end
            function DynamicShop_GetItemInfo(i) return unpack(offers[i+1]) end
            sent={}
            function DynamicShop_BuyItem(i,n)
                assert(n==1)
                sent[#sent+1]="purchase "..i
            end
            function CardNew_CardShare(id) sent[#sent+1]="boost "..id end
            function Card_ConvertNewSystem(id) sent[#sent+1]="convert "..id end
            function CardNew_UpgradeCardStar(id,t) sent[#sent+1]="star "..id.." "..t end
        """)
        for file in (ROOT / 'ArcadiaCardPlanner.toc').read_text('utf8').splitlines():
            if file.endswith('.lua'):
                lua.execute((ROOT / file).read_text('utf8'))
            else:
                for part in ET.parse(ROOT / file).findall('.//*[@name]'):
                    name = part.get('name')
                    lua.globals().create(name)
                    handler = part.find('./{*}Scripts/{*}OnClick')
                    if handler is not None:
                        lua.globals()[name].click = lua.eval('function() ' + handler.text + ' end')
        lua.execute("M=ArcadiaCardPlanner; L=M.Locales.EN; M.Open()")

    def test_select_coins_no_fallback_to_diamonds(self):
        self.run_lua("""
            assert(ACPFirst.on and ACPFirst.text:find("12") and ACPSecond.text:find("45"),"missing both prices")
            press(ACPFirst)
            assert(ACPPrice.text:find("487,500") and ACPPrice.text:find("10") and ACPPrice.text:find("12"))
            assert(#sent==0)
            offers[4][11]=13
            press(ACPConfirm)
            assert(#sent==0)
            offers[4][11]=12
            M.Refresh()
            press(ACPFirst)
            balance[32]=11
            press(ACPConfirm)
            assert(#sent==0)
            balance[32]=12
            press(ACPFirst)
            press(ACPConfirm)
            M.Confirm()
            assert(#sent==1 and sent[1]=="purchase 3")
            stock[1]=3
            tick()
            assert(ACPFirst.on and ACPFirst.text:find(L.editStats,1,true) and #sent==1)
        """)

    def test_diamond_option_never_charges_coins(self):
        self.run_lua("""
            press(ACPSecond)
            assert(ACPConfirm.on and ACPPrice.text:find("45"),"no diamond preview")
            press(ACPCancel)
            assert(#sent==0)
            press(ACPSecond)
            press(ACPConfirm)
            assert(sent[1]=="purchase 2")
        """)

    def test_switched_shop_cannot_honor_stale_confirmation(self):
        self.run_lua("""
            press(ACPFirst)
            shop=0
            M.Inventory("DYNAMICSHOP_UPDATE")
            tick()
            assert(not ACPConfirm.on)
            M.Confirm()
            assert(#sent==0)
        """)

    def test_wait_for_one_delivery_before_buying_next(self):
        self.run_lua("""
            stock={1,0}
            c.Deck1.Ability={ability(4,3,8)}
            M.Refresh()
            assert(ACPFirst.on,"three missing stones")
            press(ACPFirst)
            assert(ACPPrice.text:find("1,462,500") and ACPPrice.text:find("36"))
            press(ACPConfirm)
            tick()
            assert(#sent==1 and sent[1]=="purchase 3")
            stock[1]=2
            tick()
            assert(#sent==2 and sent[2]=="purchase 3")
            stock[1]=3
            tick()
            assert(#sent==3 and sent[3]=="purchase 1")
            stock[2]=1
            tick()
            assert(#sent==3 and ACPFirst.text:find(L.editStats,1,true))
        """)

    def test_no_extra_purchase_while_a_stone_is_locked(self):
        self.run_lua("""
            shop=0
            offers={{"","chance",32753,1,4,0,1000000,23,164,0,0,false,0,1244647}}
            locks[1]=true
            stock[1]=3
            M.Refresh()
            assert(not ACPFirst.on,"temporarily locked stock offered for sale again")
            locks[1]=false
            M.Inventory("BAG_ITEM_UPDATE");tick()
            assert(ACPFirst.on and ACPFirst.text:find(L.editStats,1,true))
        """)

    def test_completed_stats_do_not_hide_an_unfinished_star(self):
        self.run_lua("""
            c.Star,c.IsAbilityMaximized,c.Shared=4,true,true
            c.RequiredSprayed,c.QuestBarType=8,1
            c.Deck1.Ability={ability(12,8,8),ability(2,3,3),ability(6,3,3),ability(3,3,3)}
            M.Refresh()
            assert(ACPSwitch.on and not ACPFirst.on,"star requirements inaccessible")
            press(ACPSwitch)
            assert(ACPPrice.text:find("8") and not ACPFirst.on and ACPVal1.text:find("8.0",1,true))
            c.Sprayed=8
            M.Event(c);tick()
            assert(ACPSecond.on and ACPSecond.text:find("100"))
            press(ACPSecond)
            press(ACPConfirm)
            assert(sent[1]=="star 778741 23")
            c.Star=5
            M.Event(c);tick()
            assert(not ACPSwitch.on and not ACPFirst.on and not ACPSecond.on)
            M.Arm(1);M.Confirm()
            assert(#sent==1)
        """)

    def test_maximum_before_five_stars_keeps_star_and_cost_explicit(self):
        self.run_lua("""
            c.Star=4
            c.SharedPrice=260
            c.Deck1.Ability={ability(12,6.8,8),ability(2,2.4,3),ability(6,3,3),ability(3,2.1,3)}
            M.Refresh()
            press(ACPSwitch)
            press(ACPFirst)
            assert(ACPPrice.text:find("260") and ACPPrice.text:find("4/5"),"missing unchanged stars on confirm")
            press(ACPConfirm)
            c.IsAbilityMaximized=true
            c.Shared=true
            c.Deck1.Ability={ability(12,8,8),ability(2,3,3),ability(6,3,3),ability(3,3,3)}
            tick()
            assert(#sent==1 and sent[1]=="boost 778741" and not ACPCancel.on)
            assert(ACPSwitch.on and ACPVal1.text:find("8.0",1,true))
        """)

    def test_open_other_deck_revokes_the_preview(self):
        self.run_lua("""
            press(ACPFirst)
            deck=1
            M.Inventory("CardDeckChanged");tick()
            assert(not ACPConfirm.on and not ACPFirst.on,"stale deck I preview")
            assert(ACPStatus.text:find(L.deck,1,true))
            M.Confirm()
            assert(#sent==0)
            deck=0
            M.Inventory("CardDeckChanged");tick()
            assert(ACPFirst.on)
        """)

    def test_reserved_cards_do_not_inflate_stone_budget(self):
        self.run_lua("""
            local d={}
            for k,v in pairs(c) do d[k]=v end
            d.Shared=true
            d.GUID=2
            cards[2]=d
            M.Refresh()
            press(ACPTab5)
            assert(ACPVal1.text:find("|r",1,true) and ACPVal1.text:find("1|r",1,true),"counted blocked card")
            assert(ACPPrice.text:find("12") and not ACPFirst.on)
            press(ACPTab2)
            press(ACPFilter4)
            assert(ACPStatus.text:find(L.shared or L.deckTwo,1,true) and not ACPFirst.on)
        """)

    def test_locked_card_explains_the_reason_and_has_no_shopping_button(self):
        self.run_lua("""
            c.Locked=true
            M.Refresh()
            assert(ACPInfo1.text:find(L.locked,1,true) and not ACPSecond.on and not ACPFirst.on)
        """)

    def test_shopping_plan_uses_all_three_balances(self):
        self.run_lua("""
            balance[23]=9
            M.Refresh()
            press(ACPTab5)
            assert(ACPVal1.text:find("0|r",1,true),"missing soul stones not considered")
            assert(ACPInfo1.text:find("0"))
            press(ACPRow2)
            assert(ACPVal3.text:find("10|r",1,true) and ACPVal4.text:find("487,500"))
            press(ACPRow3)
            assert(ACPVal3.text:find("164|r",1,true) and ACPVal4.text:find("1,000,000"))
        """)

    def test_collection_return_and_goal_cancel_keep_the_chosen_card(self):
        self.run_lua("""
            cards[111]={NewSystem=false,CardType=0,DBCardType=3,Star=0,Deck1={Obtained=true}}
            M.Refresh()
            ACPSearch:SetText("778741")
            ACPSearch.focus=true
            M.Search()
            press(ACPRow1)
            assert(ACPSearch.focus==false,"focus remained in search")
            press(ACPTab5);press(ACPTab6)
            assert(ACPDetail.text:find("778741") and ACPSearch.text=="778741")
            press(ACPBack)
            M.Preset(2)
            M.Cancel()
            assert(ACPDetail.text:find("778741") and ACPSearch.text=="778741")
            assert(ArcadiaCardPlannerDB.wanted[1]==12)
        """)

    def test_active_star_is_not_offered_for_money_after_it_was_obtained(self):
        self.run_lua("""
            c.Star=4
            c.Deck1.Ability={ability(12,7,8),ability(2,3,3),ability(6,3,3),ability(3,3,3)}
            c.Sprayed,c.Experience=1,6
            M.Refresh()
            press(ACPFirst);press(ACPConfirm)
            c.Star=5
            tick()
            assert(not ACPCancel.on and #sent==1 and sent[1]=="star 778741 1","stale when no event")
            assert(ACPFirst.on and ACPGuide.text:find(L.max,1,true))
        """)

    def test_exact_caps_do_not_offer_paid_boost_even_if_flag_lags(self):
        self.run_lua("""
            c.Star=5
            c.Deck1.Ability={ability(12,8,8),ability(2,3,3),ability(6,3,3),ability(3,3,3)}
            M.Refresh()
            assert(not ACPFirst.on and ACPGuide.text:find(L.reached,1,true))
            M.Arm(1);M.Confirm()
            assert(#sent==0)
        """)

    def test_genuine_empty_results_clear_card_and_every_action(self):
        self.run_lua("""
            ACPSearch:SetText("missing")
            M.Search()
            assert(ACPDetail.text=="" and not ACPFirst.on and not ACPSecond.on)
            assert(not ACPConfirm.on and not ACPSwitch.on and not ACPStar1.on and not ACPLine1.on)
            press(ACPClear)
            assert(ACPDetail.text:find("778741") and ACPFirst.on)
        """)

    def test_stop_after_first_purchase_does_not_queue_another(self):
        self.run_lua("""
            stock[1]=0
            M.Refresh()
            press(ACPFirst);press(ACPConfirm)
            press(ACPCancel)
            stock[1]=1
            M.Inventory("BAG_ITEM_UPDATE");tick()
            assert(#sent==1 and sent[1]=="purchase 3")
            M.Arm(1);M.Stop(true);M.Confirm()
            assert(#sent==1)
        """)

    def test_from_personal_shopping_list_can_preview_stones_already_in_bag(self):
        self.run_lua("""
            stock[1]=3
            M.Refresh()
            press(ACPSecond)
            assert(ACPGuide.text:find(L.shop,1,true))
            press(ACPFirst)
            assert(ACPConfirm.on and ACPGuide.text:find(L.editStats,1,true),"visible preview did nothing")
            assert(ACPAfter.text:find(L.after,1,true) and not ACPSecond.on)
            press(ACPCancel)
            assert(#sent==0)
        """)

    def test_review_has_the_full_cost_above_confirm_and_cannot_double_click(self):
        self.run_lua("""
            press(ACPFirst)
            assert(ACPPrice.text:find("487,500") and ACPPrice.text:find("10") and ACPPrice.text:find(L.coins,1,true))
            assert(ACPStatus.text=="" and ACPConfirm.text:find("12") and not ACPSwitch.on)
            assert(ACPVal1.text:find("1|r",1,true),"should show required purchase, not unrelated attributes")
        """)
        root = ET.parse(ROOT / 'View.xml')
        def span(name):
            element = root.find(f'.//*[@name="{name}"]')
            start = int(element.find('./{*}Anchors/{*}Anchor/{*}Offset/{*}AbsDimension').get("y"))
            return (start, start + int(element.find('./{*}Size/{*}AbsDimension').get("y")))
        top, bottom = span("ACPConfirm")
        self.assertGreaterEqual(top, span("ACPPrice")[1])
        for name in ("ACPCancel","ACPFirst","ACPSecond"):
            self.assertLess(bottom, span(name)[0])

    def test_unchanged_display_cannot_hide_a_changed_price_or_stat(self):
        self.run_lua("""
            c.Star=5
            c.Deck1.Ability={ability(12,6,8),ability(2,2,3),ability(6,3,3),ability(3,3,3)}
            M.Refresh()
            press(ACPFirst)
            c.Deck1.Ability[1].Max=7
            press(ACPConfirm)
            assert(#sent==0 and not ACPConfirm.on,"incorrect max confirmed")
            press(ACPFirst)
            c.Deck1.Ability[1].Value=5
            press(ACPConfirm)
            assert(#sent==0,"incorrect raw value confirmed")
        """)

    def test_buying_a_stone_is_bound_to_the_actual_card_state(self):
        self.run_lua("""
            press(ACPFirst)
            c.Deck1.Ability[1].Value=2
            press(ACPConfirm)
            assert(#sent==0,"purchase accepted after card changed")
        """)

    def test_maxed_card_can_still_be_found_in_star_list_and_keeps_selection(self):
        self.run_lua("""
            c.Star,c.IsAbilityMaximized,c.Shared=4,true,true
            c.RequiredSprayed,c.QuestBarType=8,1
            c.Deck1.Ability={ability(12,8,8),ability(2,3,3),ability(6,3,3),ability(3,3,3)}
            M.Refresh()
            press(ACPTab5);press(ACPTab3)
            assert(ACPDetail.text:find("778741") and ACPPrice.text:find("8"),"lost maxed card from Stars")
            assert(not ACPSwitch.on and not ACPFirst.on and not ACPSecond.on)
        """)

    def test_stone_series_waits_for_bag_unlock_and_never_resends_on_timeout(self):
        self.run_lua("""
            stock[1]=3
            M.Refresh()
            CardStoneFrame={IsVisible=function() return true end}
            function CardStoneFrame_GetCardInfo() return nil,nil,c.GUID end
            function CardStoneFrame_SetStone() end
            function CardStoneFrame_StoneInfo() return nil,nil,stock[1],1244647 end
            function CardStoneFrame_StoneType() return 8 end
            function CardStoneFrame_GetNowAttribute() return {{"",nil,12},{"",nil,2},{"",nil,6}} end
            function CardStoneFrame_CheckEnchant() return {} end
            function CardStoneFrame_Enchant(old,new) sent[#sent+1]=new end
            press(ACPFirst);press(ACPConfirm)
            assert(sent[1]==12)
            c.Deck1.Ability[2]=ability(12,6,8)
            stock[1],locks[1]=2,true
            M.Event(c);tick()
            assert(#sent==1 and ACPCancel.on,"unexpected stop during normal bag lock")
            locks[1]=false
            M.Inventory("BAG_ITEM_UPDATE");tick()
            assert(#sent==2 and sent[2]==2)
            now=20
            tick()
            M.Confirm()
            assert(#sent==2 and not ACPCancel.on)
        """)

    def test_classic_preview_retains_warning_and_checks_gold(self):
        self.run_lua("""
            c.NewSystem,c.CardType,c.DBCardType=false,0,3
            M.Refresh()
            assert(ACPStatus.text:find(L.permanent,1,true))
            press(ACPFirst)
            assert(ACPPrice.text:find("500,000") and ACPPrice.text:find(L.permanent,1,true))
            balance[0]=0
            press(ACPConfirm)
            assert(#sent==0)
            balance[0]=1000000
            press(ACPFirst);press(ACPConfirm)
            assert(sent[1]=="convert 778741")
            c.NewSystem,c.CardType=true,3
            M.Event(c);tick()
            assert(ACPDetail.text:find("778741") and ACPGuide.text:find(L.editStats,1,true))
        """)

    def test_scrolling_moves_exactly_one_page_except_during_review(self):
        tree = ET.parse(ROOT / 'View.xml')
        handler = tree.find('.//*[@name="ACPRow1"]/{*}Scripts/{*}OnMouseWheel')
        self.assertIsNotNone(handler)
        self.run_lua("function wheel(delta) " + handler.text + " end")
        self.run_lua("""
            for i=1,16 do
                local clone={}
                for k,v in pairs(c) do clone[k]=v end
                clone.GUID=i
                cards[i]=clone
            end
            M.Refresh()
            wheel(1);wheel(1)
            assert(ACPPage.text=="1 / 3")
            wheel(-1)
            assert(ACPPage.text=="2 / 3" and ACPDetail.text:find("Sys9_name"))
            press(ACPFirst)
            wheel(1)
            assert(ACPPage.text=="2 / 3" and ACPConfirm.on)
            press(ACPCancel)
            wheel(1)
            assert(ACPPage.text=="1 / 3")
        """)

    def test_selected_card_shopping_lists_counts_and_currency_choice(self):
        self.run_lua("""
            press(ACPSwitch)
            assert(ACPVal1.text:find("2 / 3",1,true),"can't see how many I have")
            assert(ACPStatus.text:find(L.pay,1,true))
            press(ACPSecond)
            assert(ACPPrice.text:find("45") and not ACPPrice.text:find(L.coins,1,true))
            press(ACPCancel)
            assert(ACPVal1.text:find("2 / 3",1,true) and #sent==0)
            press(ACPSwitch)
            assert(ACPAfter.text:find(L.after,1,true))
            stock[1]=3
            M.Inventory("BAG_ITEM_UPDATE");tick()
            press(ACPFirst)
            assert(ACPPrice.text:find(L.applyAll,1,true),"does not say what confirm does")
            press(ACPCancel)
            assert(#sent==0)
        """)

    def test_current_card_kept_when_saving_same_goal(self):
        self.run_lua("""
            ACPSearch:SetText("778741")
            M.Search()
            press(ACPBack)
            press(ACPSave)
            assert(ACPSearch.text=="778741" and ACPDetail.text:find("778741"),"lost card after setting goals")
        """)

    def test_refresh_while_shop_active_does_not_change_budget_plan(self):
        self.run_lua("""
            press(ACPTab5)
            press(ACPRow3)
            stock[1]=3
            M.Inventory("BAG_ITEM_UPDATE");tick()
            assert(ACPDetail.text:find(L.base,1,true))
        """)

    def test_read_only_stat_comparison_does_not_offer_or_quote_an_upgrade(self):
        self.run_lua("""
            c.IsAbilityMaximized=true
            c.Deck1.Ability={ability(12,15,15),ability(2,8,8),ability(6,8,8),ability(5,3,3)}
            M.Refresh()
            assert(ACPKey4.text:find("SYS_WEAREQTYPE_5",1,true))
            assert(ACPVal4.text:find("SYS_WEAREQTYPE_3",1,true))
            assert(ACPGuide.text:find(L.protected,1,true) and ACPAfter.text:find(L.desired,1,true))
            assert(ACPStatus.text:find(L.maximized,1,true))
            assert(not ACPPrice.text:find("Sys12446",1,true))
            assert(not ACPFirst.on and not ACPSecond.on)
            M.Arm(1);M.Confirm()
            assert(#sent==0)
        """)

    def test_star_list_prioritizes_savings_and_max_list_shows_gain(self):
        self.run_lua("""
            c.Star,c.Experience,c.Sprayed=2,6,1
            c.Deck1.Ability={ability(12,7,8),ability(2,2,3),ability(6,3,3),ability(3,3,3)}
            local d={}
            for k,v in pairs(c) do d[k]=v end
            d.GUID,d.Star,d.IsAbilityMaximized=222,4,true
            cards[d.GUID]=d
            M.Refresh()
            press(ACPTab5);press(ACPTab3)
            assert(ACPName1.text:find("778741") and ACPName2.text:find("222"),"prioritize savings for unmaxed cards")
            assert(ACPInfo2.text:find(L.shortMax,1,true) and ACPInfo2.text:find(L.ready,1,true))
            press(ACPTab4)
            assert(ACPInfo1.text:find("+2.0",1,true) and ACPInfo1.text:find("800"))
        """)

    def test_successful_purchase_in_shopping_list_preserves_card_and_hides_buy_prompt(self):
        self.run_lua("""
            press(ACPTab5);press(ACPTab2)
            press(ACPSwitch);press(ACPFirst);press(ACPConfirm)
            stock[1]=3
            M.Inventory("DYNAMICSHOP_UPDATE");M.Inventory("BAG_ITEM_UPDATE");tick();tick()
            assert(#sent==1 and ACPDetail.text:find("778741"))
            assert(ACPStatus.text:find(L.received,1,true) and ACPFirst.text:find(L.editStats,1,true))
            assert(ACPAfter.text:find(L.after,1,true))
        """)

    def test_npc_change_while_waiting_for_delivery_cancels_the_rest(self):
        self.run_lua("""
            stock[1]=0
            M.Refresh()
            press(ACPFirst);press(ACPConfirm)
            shop=nil
            M.Inventory("DYNAMICSHOP_CLOSE")
            stock[1]=1
            tick()
            assert(#sent==1 and not ACPCancel.on)
            assert(ACPStatus.text:find(L.changed,1,true))
        """)

    def test_one_card_from_classic_to_max_with_separate_confirmations(self):
        self.run_lua("""
            -- Start on an old card. The game controls what it becomes.
            shop=0
            offers={
                {"","change",50,1,4,0,1000000,23,104,0,0,false,0,1244645},
                {"","chance",50,1,4,0,1000000,23,164,0,0,false,1,1244647},
            }
            stock={1,0}
            c.NewSystem,c.CardType,c.DBCardType=false,0,3
            function confirm(expected)
                local before=#sent
                press(ACPFirst)
                assert(#sent==before and ACPConfirm.on and ACPPrice.text:find(expected,1,true),
                       ACPPrice.text)
                press(ACPConfirm)
                assert(#sent==before+1)
            end
            M.Refresh()
            confirm(L.permanent)
            assert(sent[1]=="convert 778741")
            c.NewSystem,c.CardType=true,3
            c.Deck1.Ability={ability(4,1,3),ability(3,2,3)}
            M.Event(c);tick()
            assert(ACPDetail.text:find("778741") and ACPFirst.text:find(L.buy,1,true))
            -- One new Chance stone, one Transmutation. No attribute changes yet.
            confirm("2,000,000")
            assert(sent[2]=="purchase 1")
            stock[1]=2
            M.Inventory("BAG_ITEM_UPDATE");tick()
            assert(sent[3]=="purchase 0")
            stock[2]=1
            M.Inventory("BAG_ITEM_UPDATE");tick();tick()
            assert(#sent==3 and ACPFirst.text:find(L.editStats,1,true))
            CardStoneFrame={IsVisible=function() return true end}
            function CardStoneFrame_GetCardInfo() return nil,nil,c.GUID end
            function CardStoneFrame_SetStone(id) stone=id end
            function CardStoneFrame_StoneInfo() return nil,nil,stock[stone==1244647 and 1 or 2],stone end
            function CardStoneFrame_StoneType() return stone==1244647 and 8 or 5 end
            function CardStoneFrame_GetNowAttribute() return {{"",nil,12},{"",nil,2},{"",nil,6}} end
            function CardStoneFrame_GetTargetAttribute() return {{"",nil,4}} end
            function CardStoneFrame_CheckEnchant() return {Card=c,Mirrored=true} end
            function CardStoneFrame_Enchant(old,new) sent[#sent+1]="apply "..old.." "..new end
            confirm(L.applyAll)
            assert(sent[4]=="apply 4 12")
            stock[2]=0
            c.Deck1.Ability[1]=ability(12,6,8)
            M.Event(c);tick();tick()
            assert(sent[5]=="apply 0 2" and #sent==5)
            stock[1]=1
            c.Deck1.Ability[3]=ability(2,1,3)
            M.Event(c);tick()
            assert(sent[6]=="apply 0 6")
            stock[1]=0
            c.Deck1.Ability[4]=ability(6,1,3)
            M.Event(c);tick();tick()
            assert(#sent==6 and not ACPFirst.on and ACPPrice.text:find(L.remove,1,true))
            -- Make the card eligible. Star unlock and maximizing are different operations.
            c.Sprayed,c.Experience,c.Star,c.SharedPrice=1,6,2,1200
            c.Price1,c.PriceType1=250,23
            function Card_GetBoostPriceReduction(n) return 120-20*n end
            M.Event(c);tick()
            assert(ACPPrice.text:find("1,200") and ACPPrice.text:find("~900"))
            confirm("250")
            assert(sent[7]=="star 778741 23")
            c.Star,c.SharedPrice=3,900
            M.Event(c);tick();tick()
            assert(#sent==7 and ACPStar3.on)
            press(ACPSwitch)
            assert(ACPPrice.text:find("900"))
            confirm("3/5")
            assert(sent[8]=="boost 778741")
            for _,a in ipairs(c.Deck1.Ability) do a.Value=a.Max end
            c.Shared,c.IsAbilityMaximized=true,true
            M.Event(c);tick();tick()
            assert(#sent==8 and not ACPFirst.on and ACPDetail.text:find("778741"))
            assert(ACPGuide.text:find(L.reached,1,true) and ACPStatus.text:find(L.finished,1,true))
            press(ACPSwitch)
            assert(ACPGuide.text:find(string.format(L.unlock,4),1,true) and #sent==8)
        """)

    def test_duplicate_or_sold_out_quotes_and_funds_drift_are_never_committed(self):
        self.run_lua("""
            press(ACPFirst)
            offers[4][12]=true
            press(ACPConfirm)
            assert(#sent==0)
            offers[4][12]=false
            M.Refresh();press(ACPFirst)
            offers[5]={"","chance",1,1,4,0,487500,23,10,32,12,false,4,1244647}
            press(ACPConfirm)
            assert(#sent==0)
            offers[5]=nil
            M.Refresh();press(ACPFirst)
            balance[23]=9
            press(ACPConfirm)
            assert(#sent==0 and ACPStatus.text:find(L.funds,1,true))
            balance[23]=10
            M.Refresh();press(ACPFirst)
            balance[0]=487499
            press(ACPConfirm)
            assert(#sent==0)
        """)

    def test_hand_purchase_while_preview_is_open_cancels_the_old_total(self):
        self.run_lua("""
            press(ACPSecond)
            assert(ACPConfirm.on)
            stock[1]=3
            M.Inventory("BAG_ITEM_UPDATE");tick()
            M.Confirm()
            assert(#sent==0 and not ACPConfirm.on and ACPFirst.text:find(L.editStats,1,true))
        """)
