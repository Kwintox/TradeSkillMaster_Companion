"""Install only the independent addon; never patch TradeSkillMaster source."""
import argparse, shutil
from pathlib import Path

def install(game,source):
    parent=game/"Interface/AddOns"
    if not parent.is_dir():raise FileNotFoundError(f"Not a WoW game folder: {parent}")
    target=parent/"TradeSkillMaster_Companion"
    if target.resolve()==source.resolve():
        print("Companion already in AddOns.");return
    target.mkdir(exist_ok=True)
    for path in source.iterdir():
        if path.is_file() and path.suffix in {".lua",".toc"}:
            if path.name=="MarketFeed.lua" and (target/path.name).exists():continue
            shutil.copy2(path,target/path.name)
    files=[parent/"TradeSkillMaster/LibTSMService/Source/AuctionDB/AuctionDB.lua",parent/"TradeSkillMaster/LibTSMApp/Source/Tooltip/Internal/Config.lua"]
    if any(p.is_file() and ("FF_MARKET_HISTORY_V1" in p.read_text(encoding="utf-8",errors="replace") or "FF_RECOMMENDATION_V1" in p.read_text(encoding="utf-8",errors="replace")) for p in files):
        print("Legacy core patch detected. Reinstall clean TSM of your current version via your addon manager (preserve SavedVariables); this installer will not overwrite TSM.")
    print("Installed:",target)
    print("Restart WoW, enable addon, use /tsmfc.")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--game-folder",type=Path,default=Path(r"G:\World of Warcraft\_forever_"))
    a=p.parse_args()
    install(a.game_folder,Path(__file__).resolve().parents[1]/"TradeSkillMaster_Companion")
