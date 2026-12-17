# Screen lookup — before any UI design

Every plan that touches an interface runs this lookup first. `simple-plan` and `deep-plan`
read this file before they start the `ui-designer` agent. The lookup runs for every plan,
also when the user names no screen.

## Steps

1. Name the screen or screens that the task describes, in one line each.
2. Search the code for each one. Check the routes, the page and layout files, the component
   folders and the stories. Search the live app too when it runs. Use the words of the task
   and the words of the UI text.
3. Classify each screen:
   - **Exists, one match.** Say the path. The plan changes that screen. The `ui-designer`
     agent reads and screenshots it as its base.
   - **Ambiguous.** Two or more candidates, a partial match, or a screen that the task
     names in other words. Go to step 4.
   - **Not found.** No screen fits. Go to step 4. Do not assume that the screen is new.
4. Ask the user before you start the `ui-designer` agent. Write the question in plain chat,
   in the user's language, with its full text:
   - one sentence of context;
   - the candidates, each with its path (or the option "new screen");
   - your recommendation and the reason;
   - what each answer changes: an existing screen means a change to it, a new screen means
     the `ui-designer` agent draws it from the design system.
   Then stop and wait. Silence is not an answer.
5. Record the answer in `$RUN_DIR/decisions.md`: the screens, the paths, and the words of
   the user.

## What the plan states

The `UI design pass` section starts with a `Screens:` table. Each row holds the screen, the
status (`exists` or `new`), the path for an existing screen, and how the status was decided
(`lookup` or `user`). The `ui-designer` brief carries the same table.

Skip the lookup only when the change touches no interface. Record that you skipped it.
