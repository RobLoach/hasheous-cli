## Runs after the command line is parsed, before any command.
case $action in
  # Completions don't talk to Hasheous, so a broken config shouldn't stop them.
  completions) ;;
  # `config set` may create the config file, or fix a bad value in it.
  # `config show` shows the settings before saying what is wrong with them.
  "config set" | "config show" | status) hasheous_settings_resolve lenient ;;
  *) hasheous_settings_resolve ;;
esac
