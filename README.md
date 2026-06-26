# k9s-plugin-crossplane

A tiny [k9s](https://k9scli.io) plugin that lists **all Crossplane managed resources**
across your cluster in one keystroke — the `kubectl get managed` view, from inside k9s.

- **`Shift-M`** — list everything (fast, no prompt).
- **`Shift-F`** — prompt for a name, then list only matching managed resources.

Both run `kubectl get managed -A` against your current context and show the result in a pager.

```
NAMESPACE   NAME                                          READY   SYNCED   EXTERNAL-NAME   AGE
            subaccount.account.btp.sap.crossplane.io/...  True    True     a1b2c3...       5d
            entitlement.account.btp.sap.crossplane.io/... True    True     ...             5d
            kymaenvironment.environment.btp...            True    True     ...             5d
...
```

## Why this exists

`managed` is **not** a Kubernetes resource — it's a resource **category**. Crossplane stamps
every provider-generated CRD with `spec.names.categories: {crossplane, managed, <provider>}`,
exactly like the built-in `all` category. `kubectl get managed` reads API discovery, finds every
type in that category, and lists across all of them.

k9s resolves its `:` command prompt by kind / plural / singular / short-name / GVR — it does **not**
look at the discovery `categories` field. So `:managed` (and `:all`) don't work, and the upstream
request to aggregate multiple CRDs in one view was closed as not-planned
([k9s#3758](https://github.com/derailed/k9s/issues/3758)). This plugin sidesteps that by shelling
out to `kubectl` and showing the output in a pager.

> It's one-shot text in a pager, **not** a navigable/sortable k9s table — that's an inherent limit
> of k9s plugins. For a navigable Crossplane TUI see [Alternatives](#alternatives).

## Requirements

- `kubectl` on your `PATH` (the plugin needs **only** kubectl — no `crossplane` CLI).
- A cluster with **Crossplane providers installed** (that's what creates the `managed` category).
- k9s **≥ v0.40.9** for the drop-in directory install; any k9s version works with the merge install.

## Install

### Method A — drop-in directory (recommended, k9s ≥ v0.40.9)

Copy `plugins/crossplane.yaml` into your k9s **plugins directory** (note: this drop-in file has
**no** `plugins:` wrapper, which is the format k9s expects for files in this directory).

```bash
# macOS (default)
mkdir -p "$HOME/Library/Application Support/k9s/plugins"
cp plugins/crossplane.yaml "$HOME/Library/Application Support/k9s/plugins/crossplane.yaml"

# Linux / XDG (or macOS with XDG_CONFIG_HOME set)
mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/k9s/plugins"
cp plugins/crossplane.yaml "${XDG_CONFIG_HOME:-$HOME/.config}/k9s/plugins/crossplane.yaml"
```

Or just run the helper (auto-detects the right path):

```bash
./install.sh
```

Not sure where your config lives? Run `k9s info` and look at the **Plugins** line — the directory
is its parent folder + `/plugins`.

### Method B — merge into your main `plugins.yaml` (any k9s version)

Add this under the top-level `plugins:` key of your k9s `plugins.yaml`
(**keep the `plugins:` wrapper and the 2-space indent** here):

```yaml
plugins:
  crossplane-managed:
    shortCut: Shift-M
    confirm: false
    description: "Crossplane Managed"
    scopes:
      - all
    command: sh
    background: false
    args:
      - -c
      - "kubectl get managed -A --context $CONTEXT | less -K"
  crossplane-managed-filter:
    shortCut: Shift-F
    confirm: false
    description: "Crossplane Managed (filter)"
    scopes:
      - all
    command: sh
    background: false
    inputs:
      - name: filter
        label: "Name filter — case-insensitive substring (blank = all)"
        type: string
    args:
      - -c
      - 'kubectl get managed -A --context $CONTEXT | grep -i -- "$INPUT_FILTER" | less -K'
```

Then **restart k9s** (plugins load at startup).

## Usage

1. Switch to a cluster running Crossplane: in k9s press `:ctx` and pick the context (the plugin
   follows your current k9s context via `$CONTEXT`).
2. Open any view, then press **`Shift-M`**.
3. k9s suspends and pipes `kubectl get managed -A` into `less`:
   - scroll with arrows / `j` `k`, search with `/text`,
   - press **`q`** to quit the pager and return to k9s.
4. To confirm it's registered, press `?` in k9s and look for **"Crossplane Managed"** → `Shift-M`.

## Filtering by name

Two ways, depending on whether you want to filter before or after listing:

**Up front — `Shift-F`.** k9s pops a prompt; type a name (or any substring — it also matches the
kind/group). It runs `kubectl get managed -A | grep -i "<your text>"`. The match is a
case-insensitive substring against the whole line, so `kyma`, `my-sub`, or `btp` all work. Leave the
prompt **blank to list everything**. This uses k9s
[plugin inputs](https://k9scli.io/topics/plugins/) — the value is injected as `$INPUT_FILTER`
(`INPUT_` + the uppercased input name).

**After listing — inside the pager.** On either `Shift-M` or `Shift-F` output, `less` itself filters:

| Key in `less` | Effect |
|---|---|
| `&name` then `Enter` | show **only** lines matching `name` (real filter) |
| `&` then `Enter` (empty) | clear the filter, show all again |
| `/name` then `Enter` | search/jump to next match (`n` / `N` to cycle) |

So you don't strictly need `Shift-F` — `Shift-M` + `&name` does the same thing live. `Shift-F` just
saves a step when you already know the name.

## Configuration

- **Current namespace only** — drop `-A` from the command.
- **Different shortcut** — change `shortCut` (pick something unused; `Shift-`letters are usually safe).
- **A specific category** — swap `managed` for `crossplane`, `composite`, `claim`, or a provider
  name (e.g. `aws`) to list that category instead.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `error: the server doesn't have a resource type "managed"` | The current context has **no Crossplane providers** — wrong/non-Crossplane cluster. Switch context (`:ctx`) and retry. |
| Long pause before output | `kubectl get managed` fans out one API call **per** managed type; on clusters with many providers it's slow by nature — not a hang. |
| Plugin doesn't appear | Restart k9s; confirm the file path with `k9s info`; for the drop-in file ensure there's **no** `plugins:` wrapper; for `plugins.yaml` ensure there **is** one and indentation matches siblings. |
| Duplicate-shortcut warning | You installed it via **both** Method A and Method B — keep only one. |

## Alternatives

For an interactive, navigable Crossplane explorer (drill the relationship tree, run kubectl verbs,
watch, pause/unpause):

- **[xpdig](https://github.com/brunoluiz/xpdig)** — a k9s-style TUI over `crossplane trace`.
- The official k9s **[crossplane.yaml](https://github.com/derailed/k9s/blob/master/plugins/crossplane.yaml)**
  plugins (`t` trace, `w` watch) for per-resource relationship trees (need the `crossplane` CLI, and
  `viddy` for watch).
- Web UIs: [komoplane](https://github.com/komodorio/komoplane), [crossview](https://github.com/crossplane-contrib/crossview).

## License

MIT — see [LICENSE](LICENSE).
