import unittest

from app.duration import format_duration


class FormatDurationTest(unittest.TestCase):
    def test_seconds_only(self):
        self.assertEqual(format_duration(42), "42s")

    def test_hours_minutes_seconds(self):
        self.assertEqual(format_duration(3723), "1h 2m 3s")

    def test_zero(self):
        self.assertEqual(format_duration(0), "0s")
