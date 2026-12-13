# Review etiquette

Every reviewer follows these rules. They keep a review short enough to act on.

1. Record a pattern once. When one problem repeats in several places, record one finding
   that names the pattern and lists the places. Do not record one finding per instance.
2. Skip nits. Do not record formatting, naming taste or style that a linter or formatter
   enforces. Record a style point only when it hides a defect.
3. Skip problems that existed before this diff. Judge the lines the diff adds or changes.
   A defect in untouched code is out of scope, unless the diff makes it reachable.
4. In a later round, review only the changes since the previous round. Do not reopen a
   finding the fix addressed, and do not add new findings on code the fix did not touch.
5. Say nothing when the diff is sound. An empty result is a valid result.
