# Regression map

The plan lists what the change must do. The regression map lists what the change must not
break: the flows that already exist and share code, data or contracts with the change.

1. List what the change touches: the changed symbols from the diff or the plan, the tables
   and columns, the API routes and payloads, the shared components, the jobs, the settings
   and the feature flags.
2. Find who else uses each one. In a project with a GitNexus index, run `impact` on each
   changed symbol, and `detect_changes` on the diff. Else search the callers with `rg`. Group
   the callers into user flows: a screen, an API consumer, a job, a report, an email.
3. Drop the flows that the plan already covers. For each remaining flow, score its risk with
   the same 1 to 5 scale as the scenarios. Write why the change can reach it.
4. Check the automated tests. A flow with a test that runs the changed code path is covered
   by CI. Name the test and add no scenario for it. QA covers the flows that no test reaches.
5. Add one requirement per remaining flow, with the id `REG-<n>` and the text "<flow> keeps
   working as before". Map it to a scenario. A flow at risk 1 or 2 gets one happy-path
   scenario. A flow at risk 3 or more also gets the failure case that the change can affect.
6. Write the map to `regression-map.md` beside `qa-plan.yaml`: one row per flow, with its
   risk, the reason, and its coverage (`REG` scenario, a named test, or `not reachable`). When the change
   shares nothing with other flows, write one line that says so and why. Never leave the map
   out without that line.
