GROUPS = {
    "ops-oncall": ["alice", "bob"],
    "dev-backend": ["carol"],
}

ROUTES = {
    "cpu_high": "ops-oncall",
    "api_5xx": "dev-backend",
}


def recipients(alert_type):
    return GROUPS[ROUTES[alert_type]]
