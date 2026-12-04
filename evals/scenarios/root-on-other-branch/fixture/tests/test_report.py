import unittest

from app.report import average, total


class ReportTest(unittest.TestCase):
    def test_average(self):
        self.assertEqual(average([{"n": 1}, {"n": 2}, {"n": 6}], "n"), 3)

    def test_total(self):
        self.assertEqual(total([{"n": 1}, {"n": 2}], "n"), 3)
