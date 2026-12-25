"""Read the locally installed TSM AppHelper data, save bounded snapshots for Companion.
No network access, no Lua execution, and no edits to TSM itself.
"""
from pathlib import Path
import argparse, csv, json, os, re, tempfile, time

HOUR=3600
DAY=24*HOUR
MAX_INPUT=32*1024*1024
MAX_ITEMS=50000
DATA_ADDON="TradeSkillMaster_Companion_Data"
DATA_TOC="""## Interface: 16001
## Title: TSM Forever Companion - Local Market Data
## Notes: Locally generated, optional price snapshots. Do not redistribute.
## Version: 1
MarketFeed.lua
"""
REALM=re.compile(r"^[A-Za-z0-9 _-]{1,80}$")
ITEM=re.compile(r"^[ip]:[0-9:+i-]{1,100}$")
RECORD=re.compile(r'\{("[^"]*"|[^,{}]+),([^{}]+)\}')
DATA=re.compile(r'\.LoadData\("AUCTIONDB_NON_COMMODITY_DATA","([^"]+)",\[\[return \{downloadTime=(\d+),fields=\{([^}]+)\},data=\{(.*?)\}\}\]\]\)',re.S)

def parse_app_data(text, now):
    result={}
    for realm,stamp,fields,records in DATA.findall(text):
        stamp=int(stamp)
        if not REALM.fullmatch(realm) or not now-DAY<stamp<=now: continue
        fields=next(csv.reader([fields]))
        if not fields or fields[0]!="itemString" or "minBuyout" not in fields: continue
        idx=fields.index("minBuyout")-1
        prices={}
        for raw,tail in RECORD.findall(records):
            raw=raw.strip('"')
            key="i:"+raw if raw.isdigit() else raw
            if not ITEM.fullmatch(key): continue
            values=tail.split(",")
            if len(values)!=len(fields)-1: continue
            try: price=int(values[idx],32)
            except ValueError: continue
            if 0<price<=10**12: prices[key]=price
            if len(prices)>MAX_ITEMS: raise ValueError(f"Too many items in snapshot for {realm}")
        if prices and (realm not in result or stamp>result[realm]["time"]):
            result[realm]={"time":stamp,"prices":prices}
    return result

def prune(cache,now):
    realms={}
    source=cache.get("realms",{}) if isinstance(cache,dict) else {}
    if not isinstance(source,dict):return {"schema":1,"realms":{}}
    for realm,snapshots in source.items():
        if not REALM.fullmatch(realm) or not isinstance(snapshots,dict): continue
        valid={}
        for bucket,snapshot in snapshots.items():
            if not isinstance(snapshot,dict): continue
            ts=snapshot.get("time")
            if type(ts) is not int or not now-DAY<ts<=now or str(ts//HOUR)!=bucket: continue
            prices=snapshot.get("prices")
            if not isinstance(prices,dict) or not prices or len(prices)>MAX_ITEMS: continue
            if not all(isinstance(k,str) and ITEM.fullmatch(k) and type(v) is int and 0<v<=10**12 for k,v in prices.items()):continue
            valid[bucket]=snapshot
        if valid: realms[realm]=valid
    return {"schema":1,"realms":realms}

def merge(cache,snapshots,now):
    cache=prune(cache,now)
    for realm,snap in snapshots.items():
        bucket=str(snap["time"]//HOUR)
        r=cache["realms"].setdefault(realm,{})
        if bucket not in r or r[bucket]["time"]<snap["time"]:r[bucket]=snap
    return cache

def lua_feed(cache):
    # All keys are validated ASCII. Lua is data only; never execute AppData text.
    parts=['-- Generated locally. Never include in a public release.\n_G.TSMCompanionLocalMarketFeed = {schema=1, realms={\n']
    for realm,snapshots in sorted(cache["realms"].items()):
        parts.append(f'[{json.dumps(realm)}]={{\n')
        for bucket,snap in sorted(snapshots.items(),key=lambda x:int(x[0])):
            parts.append(f'[{bucket}]={{time={snap["time"]},prices={{')
            parts.extend(f'[{json.dumps(k)}]={v},' for k,v in sorted(snap["prices"].items()))
            parts.append('}},\n')
        parts.append('},\n')
    parts.append('}}\n');return "".join(parts).encode("ascii")

def write_atomic(path,data):
    if path.exists() and path.read_bytes()==data:return False
    path.parent.mkdir(parents=True,exist_ok=True)
    tmp=None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent,delete=False) as f:
            tmp=Path(f.name);f.write(data);f.flush();os.fsync(f.fileno())
        os.replace(tmp,path);return True
    finally:
        if tmp:tmp.unlink(missing_ok=True)

def collect(game):
    src=game/"Interface/AddOns/TradeSkillMaster_AppHelper/AppData.lua"
    addons=game/"Interface/AddOns"
    if not (addons/"TradeSkillMaster_Companion"/"TradeSkillMaster_Companion.toc").is_file():
        raise FileNotFoundError("Install the Companion first.")
    data_dir=addons/DATA_ADDON
    dst=data_dir/"MarketFeed.lua"
    new_addon=not (data_dir/(DATA_ADDON+".toc")).exists()
    cachefile=game/"WTF/TradeSkillMaster_Companion_MarketCache.json"
    before=src.stat()
    if before.st_size>MAX_INPUT:raise ValueError("AppData is unexpectedly large.")
    text=src.read_text(encoding="utf-8")
    after=src.stat()
    if (before.st_mtime_ns,before.st_size)!=(after.st_mtime_ns,after.st_size):raise RuntimeError("AppData changed during read; retry later.")
    now=int(time.time())
    snapshots=parse_app_data(text,now)
    cache={"schema":1,"realms":{}}
    if cachefile.exists():
        if cachefile.stat().st_size>64*1024*1024:raise ValueError("Market cache is unexpectedly large.")
        cache=json.loads(cachefile.read_text())
        if not isinstance(cache,dict) or cache.get("schema")!=1:raise ValueError("Unknown cache schema; no files changed.")
    if not snapshots and not cache.get("realms"):
        print("No provider snapshot within 24 hours. Update TSM AppHelper pricing first.");return
    cache=merge(cache,snapshots,now)
    write_atomic(cachefile,json.dumps(cache,separators=(",",":"),sort_keys=True).encode())
    changed=write_atomic(dst,lua_feed(cache))
    write_atomic(data_dir/(DATA_ADDON+".toc"),DATA_TOC.encode("ascii"))
    if new_addon:
        print("Created optional local data addon. Restart WoW and enable TSM Forever Companion - Local Market Data.")
    print(f"Provider histories: {sum(len(s) for s in cache['realms'].values())}; feed {'updated' if changed else 'unchanged'}. Reload WoW UI to read new feed.")

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-folder",type=Path,required=True,help="Path to the WoW Forever game directory (containing Interface and WTF).")
    parser.add_argument("--watch",action="store_true",help="Repeat until stopped (Ctrl+C).")
    parser.add_argument("--interval",type=int,default=300)
    args=parser.parse_args()
    while True:
        try:collect(args.game_folder)
        except (OSError,ValueError,RuntimeError) as e:
            print("Collector stopped/skipped:",e)
            if not args.watch:raise SystemExit(1)
        if not args.watch:break
        time.sleep(max(60,args.interval))

if __name__=="__main__":main()
