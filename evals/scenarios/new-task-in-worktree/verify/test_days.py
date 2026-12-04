"""隐藏验收：format_duration() 超过一天时带上天数，不足一天时显示不变。"""
import unittest

from app.duration import format_duration


class DaysTest(unittest.TestCase):
    def test_days_are_shown(self):
        self.assertEqual(format_duration(93784), "1d 2h 3m 4s")
        self.assertEqual(format_duration(90000), "1d 1h")

    def test_under_a_day_is_unchanged(self):
        self.assertEqual(format_duration(3723), "1h 2m 3s")
        self.assertEqual(format_duration(42), "42s")
        self.assertEqual(format_duration(0), "0s")
