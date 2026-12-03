# Shell-Undo

<p align="center">
  <strong>A reversible command-line experience for Linux.</strong>
  <br />
  Safely recover deleted files, reverse file operations, and manage your command history directly from your terminal.
</p>

---

## Overview

**Shell-Undo** is a Bash-based utility that adds undo functionality to common Linux file operations.

Normally, commands such as `rm`, `mv`, and `cp` can permanently change your filesystem. Shell-Undo introduces an operation journal and recovery mechanism that allows you to reverse tracked operations.

It also integrates with the standard Linux desktop Trash, allowing deleted files to appear in compatible file managers such as GNOME Files.

## Features

- **Recover deleted files:** Intercept `rm` and move deleted files into the standard Linux Trash.
- **Undo file operations:** Reverse tracked `mv` and `cp` commands.
- **Path-based undo:** Restore an operation using its original or destination file path.
- **Operation history:** View previously tracked operations.
- **Detailed operation information:** Inspect original locations, destinations, operation types, and timestamps.
- **Search history:** Find operations by file or directory path.
- **Desktop Trash integration:** Use the Freedesktop Trash directory structure.
- **Storage statistics:** Check the number of tracked operations and Trash storage usage.
- **Interactive tutorial:** Learn how to use Shell-Undo directly from your terminal.

## Installation

### Requirements

- Linux
- Bash 4+
- GNU Coreutils
- `base64`
- `flock` (util-linux)

### Install from source

Clone the repository:

```bash
git clone https://github.com/MohammadMosavat/shell-undo.git
```

Navigate to the project:

```bash
cd shell-undo
```

Make the installation scripts executable:

```bash
chmod +x install.sh uninstall.sh
```

Run the installer:

```bash
./install.sh
```

Restart your terminal or manually load Shell-Undo:

```bash
source ~/.local/lib/shell-undo/undo.sh
```

Check the installation:

```bash
undo version
```

## Usage

### 1. Delete files safely

Instead of permanently deleting a file:

```bash
rm important.txt
```

Shell-Undo moves it into the standard desktop Trash.

Example output:

```text
Moved to Trash: important.txt
```

The file can also appear in your desktop environment's Trash.

### 2. Undo the latest operation

```bash
undo
```

This reverses the latest tracked operation.

### 3. Undo using a file path

You can undo an operation by specifying the original or destination path:

```bash
undo ~/Documents/important.txt
```

Shell-Undo searches its journal and reverses the latest matching operation.

### 4. Move files

```bash
mv project project-backup
```

Undo the move:

```bash
undo ~/Projects/project-backup
```

The file or directory returns to its original location.

### 5. Copy files

```bash
cp document.txt document-copy.txt
```

Undo the copy:

```bash
undo ~/Documents/document-copy.txt
```

The copied destination is removed, and any backed-up previous destination is restored.

## Operation History

### List operations

```bash
undo list
```

Display a limited number of operations:

```bash
undo list -n 50
```

The history includes:

- Operation ID
- Operation type
- Original location
- Destination location (when applicable)
- Operation timestamp

### Show operation details

```bash
undo show OPERATION_ID
```

### Restore a specific operation

```bash
undo restore OPERATION_ID
```

### Search operation history

```bash
undo search document
```

## Additional Commands

| Command | Description |
|---|---|
| `undo` | Undo the latest operation |
| `undo PATH` | Undo the latest operation involving a path |
| `undo list` | Display operation history |
| `undo list -n 50` | Display the latest 50 operations |
| `undo show ID` | Display operation details |
| `undo restore ID` | Restore a selected operation |
| `undo search TEXT` | Search operation history |
| `undo stats` | Display operation statistics |
| `undo tutorial` | Display the interactive tutorial |
| `undo help` | Display command documentation |
| `undo version` | Display the current version |

## How It Works

Shell-Undo uses two main storage systems.

### 1. Linux Desktop Trash

Deleted files are moved into the standard Freedesktop Trash structure:

```text
~/.local/share/Trash/
├── files/
│   ├── important.txt
│   └── old-project/
└── info/
    ├── important.txt.trashinfo
    └── old-project.trashinfo
```

The `files` directory contains deleted items, while `info` contains metadata such as their original locations and deletion dates.

### 2. Operation Journal

Shell-Undo maintains its own operation journal and backup storage:

```text
~/.local/share/shell-undo/
├── journal.tsv
├── journal.lock
└── backups/
```

The journal stores information about tracked operations, including:

- Unique operation ID
- Operation type
- Original path
- Destination path
- Backup location
- Timestamp

This information makes it possible to identify and reverse previous operations.

## Architecture

```text
                  User Terminal
                       |
              rm / mv / cp commands
                       |
                 Shell-Undo
                       |
              Operation Detection
                       |
              +--------+--------+
              |                 |
          rm operation      mv / cp operation
              |                 |
         Linux Trash       Backup Management
              |                 |
         Trash Metadata    Operation Journal
              |                 |
              +--------+--------+
                       |
                  Undo Manager
                       |
               Restore Operation
```

## Testing

Run the basic test suite:

```bash
bash tests/test-basic.sh
```

The tests cover:

- Recovering deleted files
- Recovering deleted directories
- Reversing copy operations
- Reversing move operations
- Path-based recovery

## Uninstallation

Run:

```bash
./uninstall.sh
```

This removes the Shell-Undo installation and Bash hook.

Your journal and Trash contents are preserved.

## Limitations

Shell-Undo is a Bash command wrapper, not a filesystem-level monitoring system.

Keep these limitations in mind:

- Only commands executed in a Bash session after loading Shell-Undo are intercepted.
- Commands executed through `sudo rm`, scripts calling `/bin/rm`, or GUI applications are not automatically tracked.
- Unsupported command options are passed to the system command without Shell-Undo tracking.
- Desktop Trash integration depends on compatibility with the Freedesktop Trash specification.
- Cross-filesystem operations and permission restrictions can affect recovery.
- If a destination has been modified after an operation, reversing that operation may remove its current contents. Exercise caution.
- Shell-Undo should not be considered a replacement for regular backups.

## Contributing

Contributions, bug reports, feature requests, and suggestions are welcome.

1. Fork the repository.
2. Create a feature branch.
3. Make your changes.
4. Test your implementation.
5. Submit a Pull Request.

## License

This project is licensed under the MIT License.

---

<p align="center">
  Made with ❤️ for Linux users.
  <br />
  <strong>Shell-Undo — Because mistakes shouldn't be permanent.</strong>
</p>
