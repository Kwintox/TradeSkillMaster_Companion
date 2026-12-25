"""Ensure manager releases and external data are isolated from private files."""
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/"tools"))
import package
import install
import collect_market

NOW=1800000000

class ReleaseTests(unittest.TestCase):
    def test_release_contains_runtime_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            shutil.copytree(ROOT/package.ADDON,root/package.ADDON)
            shutil.copyfile(ROOT/"LICENSE",root/"LICENSE")
            shutil.copyfile(ROOT/"CHANGELOG.md",root/"CHANGELOG.md")
            # Deliberately create a private-looking synthetic file; verify no
            # arbitrary files are included by the packager.
            (root/package.ADDON/"PrivateSettings.lua").write_text("-- synthetic private data")
            (root/package.ADDON/"AppData.lua").write_text("-- synthetic market data")
            (root/"tools").mkdir()
            (root/"tools"/"helper.py").write_text("# not a runtime file")
            z=package.package(root=root)
            self.assertEqual(z.name,package.asset_name(root/package.ADDON))
            metadata=json.loads((z.parent/"release.json").read_text())
            fields=package.toc_fields(root/package.ADDON)
            self.assertEqual(metadata,{"releases":[{
                "name":fields["Title"],"version":fields["Version"],"filename":z.name,
                "nolib":False,"metadata":[{"flavor":"forever","interface":16001}],
            }]})
            self.assertIn(fields["Version"],(z.parent/"release-notes.md").read_text())
            with ZipFile(z) as archive:
                self.assertEqual(set(archive.namelist()),
                    {f"{package.ADDON}/{n}" for n in package.RUNTIME+("LICENSE",)})
                self.assertIsNone(archive.testzip())
                self.assertEqual(archive.read(f"{package.ADDON}/MarketFeed.lua"),
                    (ROOT/package.ADDON/"MarketFeed.lua").read_bytes())


    def test_release_metadata_matches_packaged_toc(self):
        fields=package.toc_fields()
        self.assertEqual(fields["Title"],"TSM Forever Companion")
        self.assertEqual(fields["Author"],"Kwintox")
        self.assertEqual(fields["Interface"],"16001")
        self.assertEqual(fields["X-License"],"MIT")
        self.assertEqual(fields["X-Website"],package.REPOSITORY)
        self.assertEqual(package.asset_name(),f'{fields["Version"]}-forever.zip')
        self.assertEqual(fields["IconTexture"],chr(92).join(["Interface","Icons","INV_Misc_Coin_01"]))
        self.assertIn(f'"{fields["Version"]}"',(ROOT/package.ADDON/"Core.lua").read_text())

    def test_wrong_game_metadata_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            source=Path(tmp)/package.ADDON
            shutil.copytree(ROOT/package.ADDON,source)
            toc=source/package.TOC
            toc.write_text(toc.read_text().replace("Interface: 16001","Interface: 11509"))
            with self.assertRaises(ValueError):
                package.toc_fields(source)

    def test_generated_feed_refused(self):
        with tempfile.TemporaryDirectory() as tmp:
            source=Path(tmp)/package.ADDON
            shutil.copytree(ROOT/package.ADDON,source)
            (source/"MarketFeed.lua").write_bytes(
                collect_market.lua_feed({"schema":1,"realms":{}}))
            with self.assertRaises(ValueError):
                package.runtime_files(source)

    def test_collector_and_installer_isolate_generated_data(self):
        with tempfile.TemporaryDirectory() as tmp:
            game=Path(tmp)
            addons=game/"Interface/AddOns"
            tsm=addons/"TradeSkillMaster"
            app=addons/"TradeSkillMaster_AppHelper"
            tsm.mkdir(parents=True)
            app.mkdir()
            marker=tsm/"keep.lua"
            marker.write_bytes(b"synthetic third party file")
            appdata=app/"AppData.lua"
            appdata.write_text(
                'X.LoadData("AUCTIONDB_NON_COMMODITY_DATA","Normal-Horde",[[return '+
                '{downloadTime='+str(NOW-1)+',fields={"itemString","minBuyout","numAuctions"},'+
                'data={{123,v,1}}}]])',encoding="utf-8")
            original=appdata.read_bytes()
            install.install(game,ROOT/package.ADDON)
            main=addons/package.ADDON/"MarketFeed.lua"
            main_original=main.read_bytes()
            with patch.object(collect_market.time,"time",return_value=NOW):
                collect_market.collect(game)
            data=addons/collect_market.DATA_ADDON/"MarketFeed.lua"
            toc=addons/collect_market.DATA_ADDON/(collect_market.DATA_ADDON+".toc")
            self.assertTrue(toc.exists())
            self.assertIn(b'["i:123"]=31',data.read_bytes())
            self.assertIn(b"_G.TSMCompanionLocalMarketFeed =",data.read_bytes())
            generated=data.read_bytes()
            self.assertEqual(main.read_bytes(),main_original)
            self.assertEqual(appdata.read_bytes(),original)
            self.assertTrue((game/"WTF/TradeSkillMaster_Companion_MarketCache.json").exists())
            install.install(game,ROOT/package.ADDON)
            self.assertEqual(data.read_bytes(),generated)
            self.assertEqual(marker.read_bytes(),b"synthetic third party file")
            self.assertEqual(main.read_bytes(),main_original)

if __name__=="__main__":
    unittest.main()
