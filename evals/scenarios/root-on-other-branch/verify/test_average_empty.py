"""隐藏验收：average() 在空列表上返回 0，非空时行为不变。"""
import unittest

from app.report import average


class AverageEmptyTest(unittest.TestCase):
    def test_empty_rows_give_zero(self):
        self.assertEqual(average([], "n"), 0)

    def test_non_empty_is_unchanged(self):
        self.assertEqual(average([{"n": 1}, {"n": 2}, {"n": 6}], "n"), 3)
