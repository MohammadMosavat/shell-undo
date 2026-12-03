# Command reference

## `undo`
Restores the most recent tracked operation.

## `undo list [-n COUNT]`
Lists recent journal entries. Default: 20.

## `undo show ID`
Displays the action, timestamp, source, target, and backup path.

## `undo restore ID`
Attempts to reverse one selected operation. Existing original paths are not overwritten.

## `undo search TEXT`
Searches decoded source, target, and backup paths.

## `undo stats`
Shows tracked operation counts and current trash disk usage.

## `undo clean [DAYS]`
Deletes backup directories older than the requested number of days. The default is read from the config file.

## `undo clean --all`
Asks for confirmation, then permanently removes all backups and journal history.

## `undo tutorial`
Prints an offline getting-started guide.
