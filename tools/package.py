"""Build the installable source archive, excluding generated/runtime data."""
import argparse
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[1]
def package(output):
    output.parent.mkdir(parents=True,exist_ok=True)
    with ZipFile(output,"w",compression=ZIP_DEFLATED) as z:
        for path in sorted((ROOT/"TradeSkillMaster_Companion").iterdir()):
            if path.is_file() and path.suffix in {".lua",".toc"}:
                if path.name=="MarketFeed.lua":
                    z.writestr(str(path.relative_to(ROOT)).replace("\\","/"),
                               "-- Empty template; generated locally by collect_market.py.\nlocal _, C = ...\nC.feed = {schema=1, realms={}}\n")
                else:
                    z.write(path,path.relative_to(ROOT).as_posix())
        for rel in ("README.md","tools/install.py","tools/collect_market.py"):
            z.write(ROOT/rel,rel)
    print(output)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output",type=Path,default=ROOT/"dist/TSM_Forever_Companion_v0.1.0-alpha.zip")
    package(p.parse_args().output)
