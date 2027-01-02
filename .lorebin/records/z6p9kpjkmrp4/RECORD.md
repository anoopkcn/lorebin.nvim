# Support Lorebin 0.22.6 in Neovim

- TYPE: task
- STATUS: CLOSED
- CREATED: 2027-01-02T10:55:40.122Z
- UPDATED: 2027-01-02T10:59:49.846Z
- SLUG: support-0-22-6
- FILES: lua/lorebin/arguments.lua, lua/lorebin/init.lua, lua/lorebin/project.lua, lua/lorebin/cli.lua, tests/integration.lua, README.md, doc/lorebin.txt
- SOURCE: jx3yb31j17v6
- ACTION: {"id":"z6p9kpjkmrp4","action":"create","statement":"4a88bc77c1520d99bb74a7f9d779935a904b195f77c6ec0c9e61dc45625c8aa0","created":{"at":"2027-01-02T10:55:40.122Z","actor":"akc"},"data":{}}
- ACTION: {"id":"we6d8qzmzce2","action":"edit","statement":"d9ea8afdae672ce742e13827793186831a0e25b57c1a642f5d43d406a23aa699","created":{"at":"2027-01-02T10:59:49.846Z","actor":"akc"},"data":{}}
- ACTION: {"id":"tn2jyj0yyx3d","action":"close","statement":"d9ea8afdae672ce742e13827793186831a0e25b57c1a642f5d43d406a23aa699","created":{"at":"2027-01-02T10:59:49.846Z","actor":"akc"},"data":{"claim":"c-2nt8nktr0jre","result":"completed"}}

The CLI build that will become 0.22.6 adds tree and context, accepts ls, and runs tree when no command is given. It removes show --trace, show --handoff and skill --force, and adds --publish to add and edit and --slug, --remove-slug, --prune and --dry-run to project.

Lorebin also moved its state out of .lorebin/state into the user data directory. The plugin looks for .lorebin/state/joined to keep shared records read-only, so it now leaves them editable. In a linked Git worktree, add and edit save private drafts.

This covers the pending suggestions s-8z9s02tgdbtk, s-4seg9p2cfv44 and s-1555p13xkjz1.

## Resolution

The plugin supports tree, context, ls, add and edit --publish, and project --slug, --remove-slug, --prune and --dry-run. :Lorebin without a command shows the task tree. The removed show and skill flags are gone. Joined checkouts are detected through the CLI, edits in a linked worktree are reported as drafts, and accepting an edit suggestion checks and reloads the open record. The changes were not committed when this task was closed.
