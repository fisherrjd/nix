---
name: artifact
description: Publish an HTML page to the user's self-hosted artifact service and get back a live URL (https://artifact.jade.rip/<id>) they can open on any machine. Use when the user asks for an artifact, a page to view or share, or a report, dashboard, explainer, diagram, tracker, poll or checklist as a web page, and to update, list or delete a page published this way. Pages can keep data between visits.
---

# artifact: publish a page, get a URL

The user runs a small page host at `https://artifact.jade.rip`. You write one
self-contained HTML file, run the bundled script, and give the user the URL it
prints. Pages are private (the user signs in with a passkey) unless published
with `--public`.

## Publish

1. Write the page to a single `.html` file (a temp or scratch directory is fine), or pipe HTML to `-`.
2. Run the script that sits next to this file:

   ```sh
   sh <this-skill-dir>/artifact.sh publish page.html --id q3-budget-review
   ```

3. The last line of output is the URL. Give it to the user.

Options for `publish`:

| Option | Effect |
| --- | --- |
| `--id ID` | Choose the URL slug (`a-z`, `0-9`, `-`). Publishing to an existing id **replaces** that page at the same URL. Without it, a random 10-character id is assigned. |
| `--title TITLE` | Name shown in the user's index. Defaults to the page's `<title>`. |
| `--public` | Anyone with the link can read it, no sign-in. Only when the user asks for a shareable or public link. |
| `--private` | Put a public page back behind sign-in (also revokes previously issued page data tokens). |
| `--pin` / `--unpin` | Exempt (or un-exempt) an artifact from automatic 7-day archiving. |

To change a page you already published, edit the file and publish again with
the same `--id`. Each distinct upload keeps a new snapshot (`v1`, `v2`, …),
while the URL stays the same, and so do the title, visibility, and pin state
unless you pass the options again. Do not create a second artifact for a revision.

Unpinned artifacts (private or public) not viewed for 7 days are soft-deleted into
Archived and can be restored without losing versions or data.

## Other commands

```sh
sh <this-skill-dir>/artifact.sh update <id> [--title T] [--public|--private] [--pin|--unpin]  # change metadata without re-uploading
sh <this-skill-dir>/artifact.sh list [--all]   # JSON: id, title, public, pinned, version, updated, url
sh <this-skill-dir>/artifact.sh get <id> [--version N]  # print the page's HTML (latest or version N)
sh <this-skill-dir>/artifact.sh versions <id>  # JSON: version history
sh <this-skill-dir>/artifact.sh restore <id> [N]  # unarchive, or promote version N to latest
sh <this-skill-dir>/artifact.sh delete <id> [--purge]  # soft-delete (archive), or permanent with --purge
sh <this-skill-dir>/artifact.sh register      # register this Tailscale device and save a token
sh <this-skill-dir>/artifact.sh doctor        # verify curl, connectivity, and token
```

Before replacing a page you did not publish in this conversation, `get` it and
build on what is there.

## Pages that remember things

Every served page gets `window.artifact.db`, a small store of JSON documents
that belongs to that one artifact. Use it when the page should keep what people
do with it (a checklist, a poll, a sign-up sheet, a tracker), or when you want
to load data into a page without republishing it. The data is shared by
everyone who can open the page and survives republishing.

```js
const db = window.artifact.db;
await db.set("tasks", "t1", {text: "Buy milk", done: false});  // create or overwrite
await db.get("tasks", "t1");      // the value, or null
await db.list("tasks");           // [{key, value, updated}], sorted by key
await db.delete("tasks", "t1");
const stop = db.watch("tasks", (docs) => render(docs));  // now, then on every change (polls every 3 s)
```

- Collection and key names: letters, digits, `_`, `.`, `-`. A value is any JSON, up to 256 KB. An artifact holds up to 5000 documents (10 MB total).
- `set` overwrites the whole document and the last write wins. Store **one document per item** (one per task, one per voter), never one big document that every viewer rewrites.
- Render from `watch` so the page shows other people's changes. Handle an empty collection: the page must look right before anything is stored.
- Values written by other viewers are untrusted: put them on the page with `textContent`, never `innerHTML`.
- Do not hardcode starting data in the page. Publish, then seed it:

  ```sh
  echo '{"text": "Buy milk", "done": false}' | sh <this-skill-dir>/artifact.sh data set <id> tasks t1 -
  sh <this-skill-dir>/artifact.sh data list <id> tasks      # read back what people entered
  sh <this-skill-dir>/artifact.sh data delete <id> tasks t1
  ```

- On a `--public` page, anyone with the link can read and change its data.

## Rules for the page

- **One file.** Inline all CSS and JavaScript. Images go in as inline SVG or
  `data:` URIs. Loading libraries or fonts from a public CDN works.
- **Limit: 10 MB.**
- **The page is sandboxed.** It runs scripts, but `localStorage`,
  `sessionStorage`, cookies and IndexedDB are unavailable. State that should
  last goes in `window.artifact.db`; everything else stays in memory.
- Give it a real `<title>`, a viewport meta tag, and make it readable on a phone
  and in both light and dark colour schemes.
- Never put secrets in a page, and never publish with `--public` unless asked.

## Setup and errors

The script needs `sh` and `curl`, plus a token in `ARTIFACT_TOKEN` or on the
first line of `~/.config/artifact/token`. `ARTIFACT_URL` (or
`~/.config/artifact/url`) overrides the host, and `ARTIFACT_REGISTER_URL`
(default `http://artifact`) overrides the Tailscale registration endpoint.

- `no token`: on a Tailscale device, run `sh <this-skill-dir>/artifact.sh register` to mint and save a per-device token; otherwise ask the user to provide the token (do not look for it elsewhere).
- `HTTP 401`: the token is wrong. Tell the user.
- `could not reach`: the service is down or the machine is offline. Tell the
  user and keep the HTML file so it can be published later.
