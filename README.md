# shell-undo

> Undo for destructive terminal commands. Never lose a file to a typo'd `rm` again.

`shell-undo` wraps `rm`, `mv`, and `cp` in bash and zsh so nothing is truly lost, and adds an `undo` command that reverses your last operation. Pure shell, no dependencies.

## Features

- **Safe `rm`**: files go to a trash slot instead of being deleted.
- **Safe `mv` / `cp`**: anything they would overwrite is backed up first.
- **Batch undo**: one `undo` reverses the whole last command, even `rm a b c`.
- **History**: `undo list` shows recent operations.
- **Cleanup**: `undo clean [days]` purges old trash.
- **Zero dependencies**: just bash or zsh and standard coreutils.

## Demo

```console
$ rm report.txt notes.txt
$ ls
$ undo
restored /home/me/project/notes.txt
restored /home/me/project/report.txt

$ mv draft.txt final.txt        # overwrites final.txt
$ undo
moved back /home/me/project/draft.txt
restored overwritten /home/me/project/final.txt
```

## Install

```bash
git clone https://github.com/MohammadMosavat/shell-undo.git
cd shell-undo
./install.sh
source ~/.bashrc   # or ~/.zshrc
```

The installer copies `undo.sh` to `~/.undo.sh` and adds `source ~/.undo.sh` to your `~/.bashrc` and/or `~/.zshrc`. It is safe to run twice.

**Manual install:**

```bash
cp undo.sh ~/.undo.sh
echo 'source ~/.undo.sh' >> ~/.bashrc
```

## Usage

| Command | What it does |
|---|---|
| `undo` | Reverse the last `rm` / `mv` / `cp` |
| `undo list` | Show recent operations |
| `undo clean` | Purge trash older than 30 days |
| `undo clean 7` | Purge trash older than 7 days |
| `undo --help` | Show usage |

To bypass the wrappers for a single command, use `command rm ...` or `\rm ...`.

## How it works

Every wrapped command gets a unique batch ID. Files are moved (or copied) into `~/.local/share/undo/trash/<id>.<random>/`, and each action is appended to a tab-separated journal at `~/.local/share/undo/journal.tsv`. `undo` reads the last batch from the journal and reverses it in reverse order. Set `XDG_DATA_HOME` to change the storage location.

## Uninstall

```bash
./uninstall.sh
```

This removes `~/.undo.sh` and the `source` line from your rc files. Your trash and journal stay in `~/.local/share/undo` until you delete them.

## Limitations (v1)

- Interactive shells only. Scripts, `sudo rm`, `\rm`, and `command rm` bypass the wrappers.
- Does not catch `>` redirects, `sed -i`, `find -delete`, `git clean`, or `truncate`.
- Paths containing tabs or newlines break the journal.
- Cross-filesystem moves copy instead of rename, so large trees are slow to trash.
- Trash grows until you run `undo clean`.

## Roadmap

- [ ] Multi-level undo (`undo 3`)
- [ ] Interactive picker with fzf (`undo --pick`)
- [ ] Hooks for `sed -i` and `>` redirects
- [ ] Rust or Go rewrite with a real database
- [ ] Btrfs/ZFS snapshot support
- [ ] fish shell support

## Contributing

Issues and pull requests are welcome. Keep changes POSIX-friendly where possible and test in both bash and zsh.

## License

[MIT](LICENSE)
