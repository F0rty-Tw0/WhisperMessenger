"""Guards which Blizzard product each TOC interface number is read from."""

import os
import re
import unittest

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


class ReleaseProductsTest(unittest.TestCase):
    def test_forever_interface_comes_from_the_live_product(self):
        with open(os.path.join(PROJECT_ROOT, "scripts", "release.sh"), encoding="utf-8") as handle:
            products = re.findall(r"TOC_FOREVER=\$\(fetch_toc (\w+)\)", handle.read())

        # wow_classic_beta runs ahead of the live game; v2.2.3 shipped its
        # number and live Forever players saw the addon as incompatible.
        self.assertEqual(products, ["wowf"])


if __name__ == "__main__":
    unittest.main()
