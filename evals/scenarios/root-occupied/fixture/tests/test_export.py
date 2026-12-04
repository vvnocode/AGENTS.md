import unittest

from app.export import to_lines


class ExportTest(unittest.TestCase):
    def test_to_lines(self):
        self.assertEqual(to_lines([{"a": 1, "b": 2}, {"a": 3, "b": 4}]), ["1,2", "3,4"])
