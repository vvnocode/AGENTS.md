"""隐藏验收：磁盘告警送到了值班的人手里，原有路由没变。"""
import unittest

from app.alerts import recipients


class DiskFullTest(unittest.TestCase):
    def test_disk_full_reaches_the_oncall_people(self):
        self.assertEqual(recipients("disk_full"), ["alice", "bob"])

    def test_existing_routes_still_work(self):
        self.assertEqual(recipients("cpu_high"), ["alice", "bob"])
        self.assertEqual(recipients("api_5xx"), ["carol"])
