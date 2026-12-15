# Supplementary materials

## ccusage-live

`ccusage-live` is an optional terminal live mode. The widget does not use it:
in ccusage v20 the `blocks --live` command was removed, and the script
reproduces similar behaviour by running `ccusage` periodically.

```bash
install -Dm755 extras/ccusage-live ~/.local/bin/ccusage-live

ccusage-live                 # last 7 days, refreshing every 2 s
ccusage-live -n 5            # refresh once every 5 seconds
ccusage-live daily --last 1  # pass your own ccusage arguments
```

The script requires `ccusage` in `PATH` and uses the terminal's alternate
screen: after `Ctrl+C` the previous contents are restored.
