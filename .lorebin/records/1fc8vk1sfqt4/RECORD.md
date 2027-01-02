# Neovim highlights Lorebin reports and the integration suite passes

- TYPE: note
- CREATED: 2027-01-02T11:16:09.592Z
- UPDATED: 2027-01-02T11:16:09.592Z
- COMMAND: nvim --headless -u NONE -i NONE -n -l tests/integration.lua
- CLAIM: c-wjatfnf23w0d
- PRODUCER: akc
- RUN: c-wjatfnf23w0d
- EVENT: 1fc8vk1sfqt4
- CHECK: passed
- SOURCE: 31remdt46f7g@c30b802aab694225dad338a733bad57ac496cf6541ab691684df2fa1a9f10307
- ACTION: {"id":"1fc8vk1sfqt4","action":"create","statement":"c9ed73d786432cd7cc7d61df9e44a5811e417146d4bd738def06f65dfd1458c9","created":{"at":"2027-01-02T11:16:09.592Z","actor":"akc"},"data":{"command":"nvim --headless -u NONE -i NONE -n -l tests/integration.lua","producer":"akc","run":"c-wjatfnf23w0d","event":"1fc8vk1sfqt4"}}

The suite passed with Lorebin 0.22.6, including a new highlighting test that checks tree, list, show and help reports. It failed when the syntax file, the filetype or the slug field rule was removed, and when labels could match any double space.

The first version of the test failed in 1 of 6 runs. Neovim's synID() can return stale results when a report buffer is wiped and a new one is opened, in 205 of 300 tries. The test now keeps its reports open until it ends. Colors drawn in a real terminal were correct.
