# Shell-Undo tutorial

Create a safe test directory:

```bash
mkdir -p /tmp/shell-undo-demo
cd /tmp/shell-undo-demo
printf 'important data\n' > notes.txt
```

Delete the file using the intercepted command:

```bash
rm notes.txt
```

Restore the most recent operation:

```bash
undo
```

Inspect history:

```bash
undo list
```

Copy the file and inspect the operation:

```bash
cp notes.txt notes-copy.txt
undo list
```

Use the ID shown by `undo list`:

```bash
undo show ID
undo restore ID
```

See storage statistics:

```bash
undo stats
```

Clean old backups (this is permanent):

```bash
undo clean 30
```

Get help at any time:

```bash
undo help
```
