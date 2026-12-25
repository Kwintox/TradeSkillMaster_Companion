import importlib.util
import pathlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("collector", pathlib.Path(__file__).parents[1] / "tools/collect_market.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

NOW = 1800000000

def data(stamp, price="v", realm="Normal-Horde"):
    return ('X.LoadData("AUCTIONDB_NON_COMMODITY_DATA","' + realm +
            '",[[return {downloadTime=' + str(stamp) +
            ',fields={"itemString","minBuyout","numAuctions"},data={{123,' +
            price + ',1},{"i:456",10,2},{789,0,1}}}]])')

class CollectorTests(unittest.TestCase):
    def test_base32_and_invalid_zero(self):
        snap = m.parse_app_data(data(NOW-1), NOW)["Normal-Horde"]
        self.assertEqual(snap["prices"], {"i:123": 31, "i:456": 32})
        self.assertEqual(snap["time"], NOW-1)

    def test_stale_future_or_unknown(self):
        self.assertEqual(m.parse_app_data(data(NOW-m.DAY), NOW), {})
        self.assertEqual(m.parse_app_data(data(NOW+1), NOW), {})
        self.assertEqual(m.parse_app_data(data(NOW-1, realm="bad!"), NOW), {})

    def test_dedup_and_pruning(self):
        cache = m.merge({"schema":1,"realms":{}}, m.parse_app_data(data(NOW-500), NOW), NOW)
        cache = m.merge(cache, m.parse_app_data(data(NOW-100,"100"), NOW), NOW)
        self.assertEqual(len(cache["realms"]["Normal-Horde"]),1)
        self.assertEqual(next(iter(cache["realms"]["Normal-Horde"].values()))["prices"]["i:123"],1024)
        self.assertEqual(m.prune(cache,NOW+m.DAY)["realms"],{})

    def test_feed_and_atomic(self):
        cache = m.merge({"schema":1,"realms":{}}, m.parse_app_data(data(NOW-1), NOW), NOW)
        out = m.lua_feed(cache)
        self.assertIn(b'["i:123"]=31',out)
        with tempfile.TemporaryDirectory() as tmp:
            p=pathlib.Path(tmp)/"feed.lua"
            self.assertTrue(m.write_atomic(p,out))
            self.assertFalse(m.write_atomic(p,out))
            self.assertEqual(p.read_bytes(),out)

if __name__ == "__main__":
    unittest.main()
