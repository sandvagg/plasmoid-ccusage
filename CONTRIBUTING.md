# Contributing

Thanks for taking a look at the widget.

## Language

The project is English-only: code, comments, documentation, commit messages and
CI output. Translations live in `metadata.json` (`Name[de]`, `Description[ru]`,
and so on) and in `translations/*.json` with compiled catalogs under `locale/`.

## Development

Requirements: Plasma 6, `kpackagetool6`, Node.js 24 and `ccusage` in `PATH`.

```bash
git clone https://github.com/sandvagg/plasmoid-ccusage.git
cd plasmoid-ccusage

node --test tests/*.test.mjs
./install.sh --test --restart
```

The QML layer is not covered by automated UI tests. After changing it, install
the widget and check the panel and the popup in Plasma; the journal must contain
no widget-related QML warnings:

```bash
journalctl --user -u plasma-plasmashell.service --since "5 minutes ago" \
    | grep -iE 'ccusage|local\.ccusage'
```

## Checksums

`checksums.sha256` covers every tracked file except itself. After changing any
tracked file, regenerate it:

```bash
git ls-files -z | grep -zv '^checksums.sha256$' | xargs -0 sha256sum > checksums.sha256
```

CI verifies the file with `sha256sum -c checksums.sha256`.

## Commits and pull requests

- Commit messages follow Conventional Commits:
  `type(scope): imperative summary`, at most 72 characters, with a body that
  explains why the change is needed.
- Keep a change focused. Update tests and documentation in the same commit when
  behaviour changes.
- For UI changes, include a screenshot in the pull request.
- Do not add generated archives, personal logs or local data.

## Security

Do not report vulnerabilities in public issues. See [SECURITY.md](SECURITY.md).
