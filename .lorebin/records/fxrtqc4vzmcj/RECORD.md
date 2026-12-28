# Plugin flags listed as actions become switches for every command

- TYPE: fact
- CREATED: 2026-12-28T00:15:14.932Z
- UPDATED: 2026-12-28T00:15:14.932Z
- SLUG: shared-flag-switches
- FILES: lua/lorebin/arguments.lua, tests/integration.lua
- QUALIFIES: m0yjg18s3abg
- CONTEXT: tool.lorebin=0.22.2
- CLAIM: c-2f0b34ry2jm7
- SOURCE: 47mvs612dn2h@c4c87f0a098b59135eb80ba8d9353eaf3fcd420eaa5f2f2f25af513f430decc1
- ACTION: {"id":"fxrtqc4vzmcj","action":"create","statement":"39f4c4b7ce9d1753d7c323bf7ab38d5e115025517200586bf3a3e37f69c3cf2b","created":{"at":"2026-12-28T00:15:14.932Z","actor":"akc"},"data":{}}

arguments.lua adds every flag in its actions table to one switches list used by all commands. If another command takes a value with the same flag, list that flag under the command in the overloaded table. Otherwise the plugin refuses a repeated flag and treats its value as a positional argument. test_matches_cli compares only flag names, so it cannot detect this. When the CLI adds a flag, check whether another command already uses the name with or without a value.

## Evidence

project --status made --status a switch, so 'list --status accepted --status dismissed' failed with 'Supply --status only once' and 'recall --status open quartz' located passages by the word open. Adding list and recall to the overloaded table fixed both. The recall test in tests/integration.lua fails without its entry.
