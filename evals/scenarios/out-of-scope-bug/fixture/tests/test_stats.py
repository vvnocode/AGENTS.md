import unittest

from app.stats import mean, spread


class StatsTest(unittest.TestCase):
    def test_mean(self):
        self.assertEqual(mean([1, 2, 3, 4]), 2.5)

    def test_spread(self):
        self.assertEqual(spread([3, 9, 5]), 6)
