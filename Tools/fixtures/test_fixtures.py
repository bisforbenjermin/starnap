import json
from pathlib import Path
import unittest


class Fixtures(unittest.TestCase):
    def test_grid(self):
        data = json.loads((Path(__file__).resolve().parents[2] /
            'Tests/EphemerisTests/Fixtures/bodies_altaz.json').read_text())
        cases = data['cases']
        keys = [(r['site'], r['utc'], r['body']) for r in cases]
        self.assertEqual(keys, sorted(set(keys)))
        self.assertEqual(len(keys), 6 * 8 * 40)
        north = dict(greenwich=51.4769, mauna_kea=19.8207, tromso=69.6492, denver=39.7392)
        checks = 0
        for r in cases:
            self.assertTrue(0 <= r['az_deg'] < 360)
            alt = r['alt_geometric_deg']
            self.assertTrue(-90 <= alt <= 90)
            if 0 < alt < 80:
                self.assertGreater(r['alt_refracted_deg'], alt)
            if r['body'].startswith('hip:'):
                self.assertIsNone(r['distance_km'])
            else:
                self.assertGreater(r['distance_km'], 0)
            if r['body'] == 'hip:11767' and r['site'] in north:
                self.assertAlmostEqual(alt, north[r['site']], delta=1)
                checks += 1
        self.assertEqual(checks, 32)
