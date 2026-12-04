def average(rows, key):
    return sum(row[key] for row in rows) / len(rows)


def total(rows, key):
    return sum(row[key] for row in rows)
