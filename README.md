# PostgreSQL Connections

A native Omarchy bar widget for opening saved PostgreSQL databases in `psql`.

## What it does

- Click the database icon in the top bar to see saved connections.
- A connection marked **Ready** is available to open; **Off** hides it from the ready count without deleting it.
- Click a ready connection to launch `psql` in a new Omarchy terminal.
- Choose **Manage** to open a separate connection-manager window; **Add connection** and **Edit** open modals inside it.
- Enter a connection as individual parameters (including SSL files) or as a PostgreSQL URL.
- **Test connection** runs `SELECT 1` without opening a terminal.

Connections are saved at:

```text
~/.config/omarchy/postgres-connections.json
```

## Install

```bash
omarchy plugin add https://github.com/tiagovicente2/omarchy-postgres-connections.git --enable
```

When prompted for placement, accept the preselected **right** section. Omarchy
clones, validates, enables, and reloads the plugin.

## Connection URLs and passwords

Each connection is a PostgreSQL URL passed directly to `psql`, for example:

```text
postgresql://user:YOUR_PASSWORD@db.example.com:5432/app?sslmode=require
```

The URL is saved in `~/.config/omarchy/postgres-connections.json`. If it
contains a password, that password is stored there as plain text. Restrict the
file to your user and prefer a passwordless URL plus `~/.pgpass` when possible.

## Requirements

- `psql` from the PostgreSQL client package.
- Omarchy's `omarchy-launch-terminal` helper (included with Omarchy).
