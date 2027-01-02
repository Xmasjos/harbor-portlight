# TODO

[GitHub Issues](https://github.com/Xmasjos/harbor-portlight/issues?q=is%3Aissue+is%3Aopen) tracks feature specs and acceptance criteria.

## Tracked work

- [ ] Follow note and Markdown text links in the preview editor ([#21](https://github.com/Xmasjos/harbor-portlight/issues/21)).
- [ ] Support reusable note templates ([#17](https://github.com/Xmasjos/harbor-portlight/issues/17)).
- [ ] Support daily notes and optional Quick note templates ([#18](https://github.com/Xmasjos/harbor-portlight/issues/18)).
- [ ] Add calendar navigation for daily notes ([#19](https://github.com/Xmasjos/harbor-portlight/issues/19)).
- [ ] Add a demo vault ([#14](https://github.com/Xmasjos/harbor-portlight/issues/14)) and a first-launch tour ([#15](https://github.com/Xmasjos/harbor-portlight/issues/15)).
- [ ] Attach an image from the camera ([#16](https://github.com/Xmasjos/harbor-portlight/issues/16)).
- [ ] Add automated tests ([#10](https://github.com/Xmasjos/harbor-portlight/issues/10)) and run them on pull requests ([#11](https://github.com/Xmasjos/harbor-portlight/issues/11)).

## Vault and note navigation

- [ ] Consider highlighting the most recently used vault.
- [ ] Search across registered vaults and identify each result's vault.
- [ ] Add recent notes and bookmarks for notes and folders.
- [ ] Add a heading outline and linked backlinks, then consider unlinked mentions.
- [ ] Add a dedicated reading view and check scrolling on long notes.

## Markdown and Obsidian compatibility

- [ ] Support highlights, comments, footnotes, callouts, math, and Mermaid as priorities emerge.
- [ ] Explore block references, block and heading search links, and embeds of notes or note sections.
- [ ] Open common non-image attachments from notes and provide a fallback for unsupported file types.
- [ ] Show note tags and properties, and add browsing and search by tag.
- [ ] Identify specific plugin behaviors worth supporting. See the [Obsidian syntax inventory](docs/obsidian-markdown-features.md) for Markdown compatibility work.

## Capture and app polish

- [ ] Explore a home-screen shortcut and sharing text into Portlight for Quick notes.
- [ ] Consider an explicit way to append a Quick note to today's daily note.
- [ ] Import notes from Sailfish Notes into the configured Quick note folder, subject to app permissions.
- [ ] Add the independence disclaimer and a direct issue-reporting link to the About page.

## Performance

- [ ] Measure memory usage on-device and investigate the largest contributors.
- [ ] Investigate background processor usage and whether vault directory watches can pause safely.

Use the [Sailfish device checklist](docs/sailfish-device-checklist.md) for repeatable editor and vault checks.
