#!/bin/bash

banner() {
  gum style \
    --foreground "#0079B8" \
    --border-foreground "#6EC6C5" \
    --border double \
    --align center \
    --width 50 \
    --margin "1 2" \
    --padding "2 4" \
    'Jamf Auditing Utility'
}

prompt() {
  gum style --foreground "#2F6A88" "$1"
}

input() {
  gum input \
    --prompt.foreground="#0079B8" \
    --placeholder "$1"
}

confirm() {
  gum confirm \
    --prompt.foreground="#6EC6C5" \
    "$1"
}

handle_esc() {
  local value="$1"
  if [[ -z "$value" ]]; then
    echo "Exiting..."
    exit 0
  fi
}

return_to_menu_prompt() {
  echo
  choice=$(gum choose "Return to Main Menu" "Quit")
  handle_esc "$choice"

  case "$choice" in
  "Return to Main Menu")
    return 0
    ;;
  "Quit")
    exit 0
    ;;
  esac
}
