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
                    function GetPlayerCurrency() return 1548 end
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
                    for i=1,5 do M.Page(0,i) end
                """)
