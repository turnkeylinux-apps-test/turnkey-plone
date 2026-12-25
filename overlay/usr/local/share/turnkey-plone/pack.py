# remove from the database what was replaced or deleted more than a week ago
app._p_jar.db().pack(days=7)  # noqa: F821
print("packed")
