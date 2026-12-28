# venule-html

HTML for [Venule](https://github.com/venule-editor/venule).

```sh
ven plugin add venule-editor/venule-plugin-html
```

It needs a Venule with [this change](https://github.com/venule-editor/venule/pull/26).

It brings colours, also for the CSS and JavaScript inside, tags that close themselves, a language server for completion and documentation, and these commands:

| Keys | What they do |
| --- | --- |
| `Space a e` | expand the Emmet abbreviation before the cursor, such as `ul>li.item$*3`. Also in Vue, Blade, Svelte and Astro files |
| `Space a j` | go to the rule for the class here |
| `Space a o` | open the page in the browser |
| `Space a f` | format, with [Prettier](https://prettier.io) if the project has it, otherwise through the server |

For snippets there is [venule-plugin-snippets](https://github.com/venule-editor/venule-plugin-snippets).

## Language server

```sh
npm install -g vscode-langservers-extracted
```

These are the servers of VS Code. `Space l g` shows what the server says if it does not start. The package `@zed-industries/vscode-langservers-extracted` does not work for CSS at the moment, as its server is missing there.

## Settings

```toml
[plugins.venule-html]
server = "off"          # without the language server
```

Shortcuts can be changed too, see [Plugins](https://github.com/venule-editor/venule/blob/main/docs/plugins.md#your-settings).

## Work on it

```sh
ven plugin add ~/code/venule-plugin-html     # links your folder
ven plugin test ~/code/venule-plugin-html    # runs the tests
```
