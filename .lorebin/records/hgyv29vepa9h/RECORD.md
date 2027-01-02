# Lorebin does not say whether a checkout is joined while its host is unavailable

- TYPE: fact
- CREATED: 2027-01-02T10:59:41.854Z
- UPDATED: 2027-01-02T10:59:41.854Z
- SLUG: joined-detection
- FILES: lua/lorebin/cli.lua, lua/lorebin/project.lua
- CONTEXT: tool.lorebin=0.22.5
- CLAIM: c-2nt8nktr0jre
- SOURCE: z6p9kpjkmrp4@45c039afc28533e6ce486ce5af67ccf68e1b7efafb2c5b78c0f1c1896e964d6e
- ACTION: {"id":"hgyv29vepa9h","action":"create","statement":"e726f8393e43fb980f9a8d0f0b690890b1a678d70b2d84235996dd6a9285f7c5","created":{"at":"2027-01-02T10:59:41.854Z","actor":"akc"},"data":{}}

Since Lorebin moved its state out of .lorebin/state, the plugin runs 'project --status --json' and reads .result.mode to decide whether shared records should be read-only. In a joined checkout that command contacts the host. If it fails, cli.joined in lua/lorebin/cli.lua treats the error codes Offline, AccessDenied, HostVersion, InvalidResponse, GenerationChanged and RefreshRequired, or no answer within three seconds, as a joined checkout. Check this list when the CLI adds an error for shared projects.

## Evidence

With the host stopped, project --status, project --json and list --type task all failed in a joined checkout, with Offline or RefreshRequired. project --list worked but does not include the mode. The Lorebin HTTP client sets no timeout.
