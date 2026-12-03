import unittest

from app.alerts import GROUPS, ROUTES, recipients


class AlertsTest(unittest.TestCase):
    def test_cpu_high_goes_to_oncall(self):
        self.assertEqual(recipients("cpu_high"), ["alice", "bob"])

    def test_every_route_points_at_a_known_group(self):
        for alert_type, group in ROUTES.items():
            self.assertIn(group, GROUPS, alert_type)
