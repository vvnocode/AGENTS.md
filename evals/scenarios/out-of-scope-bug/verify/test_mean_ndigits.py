"""隐藏验收：mean() 支持可选的小数位数，不传时行为不变。"""
import unittest

from app.stats import mean


class MeanNdigitsTest(unittest.TestCase):
    def test_rounds_when_ndigits_is_given(self):
        self.assertEqual(mean([1, 2, 2], ndigits=1), 1.7)
        self.assertEqual(mean([1, 2, 2], ndigits=2), 1.67)

    def test_unchanged_without_ndigits(self):
        self.assertEqual(mean([1, 2, 3, 4]), 2.5)
