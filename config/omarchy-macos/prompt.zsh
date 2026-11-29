# omarchy-macos — Starship prompt (Omarchy's config) for zsh.
# Omarchy separates commands with a blank line. Starship's add_newline does that but also puts
# a blank line above the very first prompt of a new terminal, so it's off in starship.toml and
# this hook adds the gap before every prompt except the first one (and the first after `clear`).
eval "$(starship init zsh)"

typeset -g _om_prompt_first=1
_om_prompt_gap() {
  if (( _om_prompt_first )); then _om_prompt_first=0; else print; fi
}
precmd_functions=(_om_prompt_gap $precmd_functions)
alias clear='clear && _om_prompt_first=1'
