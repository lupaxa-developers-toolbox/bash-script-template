<p align="center">
  <a href="https://github.com/lupaxa-developers-toolbox">
    <img src="https://raw.githubusercontent.com/the-lupaxa-project/brand-assets/master/logos/organisations/developers-toolbox/readme-logo.png" alt="Developers Toolbox" />
  </a>
</p>

<h1 align="center">Bash Script Template</h1>

A copy-and-edit Bash starter. Copy `src/bash-script-template.sh`, rename it,
and edit the marked top section. The runtime below the stop line already
handles strict mode, help, version, logging, colour, prerequisite checks,
an optional root check, script info, traps, and rollback.

## Copy and Edit

```bash
cp src/bash-script-template.sh my-script.sh
chmod +x my-script.sh
./my-script.sh --help
```

Edit configuration flags, `PREREQ_COMMANDS`, `wrapper`, `usage`, and
`parse_arguments`. Leave the runtime below the stop comment unchanged
unless you understand the traps and rollback.

A bare run of the shipped starter prints one sample line from `wrapper`.

> **Note:** The parser is pure Bash. It does not call GNU `getopt`.
> `--help` writes usage to stdout and exits 0.

## Starter Flags

| Flag                        | Effect                                              |
| :-------------------------- | :-------------------------------------------------- |
| `-h`, `--help`              | Print usage to stdout and exit 0                    |
| `-V`, `--version`           | Print the script version and exit 0                 |
| `-v`, `--verbose`           | Set `VERBOSE=true`                                  |
| `-d`, `--debug`             | Enable `set -o xtrace`                              |
| `-f`, `--flag`              | Sample switch; print that the flag was set          |
| `-p`, `--parameter VALUE`   | Sample option; print the value                      |

`-p` with no value prints the message and usage to stderr, then exits 2.
An unknown option prints an error and usage to stderr, then exits 2.
Positional arguments after `--` are kept in `POSITIONAL` for `wrapper`.

## Runtime Defaults

| Name                | Default | Meaning                                      |
| :------------------ | :------ | :------------------------------------------- |
| `STRICT_MODE`       | `true`  | Enable `errexit`, `nounset`, and `pipefail`  |
| `VERBOSE`           | `false` | Verbose output                               |
| `ALLOW_ZERO_INPUT`  | `true`  | A bare run still calls `wrapper`             |
| `USE_COLOURS`       | `true`  | Allow colour when the terminal supports it   |
| `ROOT_ONLY`         | `false` | Require `EUID` 0 when true                   |
| `READONLY_INFO`     | `true`  | Make script-info names readonly              |
| `PREREQ_COMMANDS`   | empty   | Command names that must be on `PATH`         |

Colour stays off when stdout is not a TTY, unless `FORCE_COLOR` is set.
`NO_COLOR` wins over `FORCE_COLOR`. Rollback runs on `INT`, `TERM`, and
`ERR`. A successful exit does not run rollback.

## Demos

```bash
./demos/help.sh
./demos/verbose-flags.sh
./demos/rollback.sh
```

The help demo prints `--help`. The verbose demo runs with
`--verbose -f -p demo`. The rollback demo registers a rollback, then
fails, so the rollback message appears.

## Development

```bash
make init   # first-time makefile-skills checkout
make check  # bash -n, ShellCheck, and tests/run_all.sh
```

<a href="https://github.com/the-lupaxa-project">
    <img src="https://raw.githubusercontent.com/the-lupaxa-project/brand-assets/master/logos/components/footer-for-child-orgs.svg" alt="The Lupaxa Project Footer" width="100%" />
</a>
