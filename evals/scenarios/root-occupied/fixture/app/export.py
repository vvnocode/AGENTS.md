def to_lines(rows):
    return [",".join(str(value) for value in row.values()) for row in rows]
