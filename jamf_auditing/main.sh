#!/bin/bash

source ./helpers.sh
source ./auth_functions.sh
source ./audit_functions.sh

banner

prompt "Enter the Jamf server URL:"
url=$(input "https://yourserver.jamfcloud.com")

clear
banner

prompt "Enter the ClientID:"
client_id=$(input "ClientID")

clear
banner

prompt "Enter the Secret:"
client_secret=$(input "Secret")

clear
banner

prompt "Getting access token"
getAccessToken

prompt "Access token: ✔"
prompt "Expires in: $token_expires_in minutes"

while true; do
  menu_choice=$(gum choose "Computers" "Groups" "Debug" "Quit")
  if [[ $? -ne 0 ]]; then
    prompt "Exiting"
    exit 0
  fi

  case "$menu_choice" in
  "Computers")
    computers_choice=$(gum choose "Computer Info" "View Active Computers (30 days)" "View All Computers" "Back")
    if [[ $? -ne 0 ]]; then
      continue
    fi

    case "$computers_choice" in
    "Computer Info")
      name=$(input "Enter the computer name:")
      getComputersInventory
      showComputerByName "$name"
      return_to_menu_prompt
      ;;
    "View Active Computers (30 days)")
      getComputersInventory
      showActiveComputersLast30Days
      return_to_menu_prompt
      ;;
    "View All Computers")
      getComputersInventory
      showAllComputers
      return_to_menu_prompt
      ;;
    "Back") ;;
    esac
    ;;

  "Groups")
    groups_choice=$(gum choose "View Smart Group Members" "View Static Group Members" "View Smart Groups" "View Static Groups" "View All Groups" "Back")
    if [[ $? -ne 0 ]]; then
      continue
    fi

    case "$groups_choice" in
    "View Smart Group Members")
      getAllComputerGroups

      selected_group=$(
        echo "$computer_groups" | jq -r '
          (if type == "array" then .[] else (.results // .computer_groups // [])[] end)
          | select(.smartGroup == true)
          | .name
        ' | sort | gum choose
      )

      if [[ $? -ne 0 || -z "$selected_group" ]]; then
        continue
      fi

      getComputersInventory
      listComputersInSmartGroup "$selected_group"
      return_to_menu_prompt
      ;;

    "View Static Group Members")
      getStaticComputerGroups

      selected_static_group=$(
        echo "$static_computer_groups" | jq -r '
          (if type == "array" then .[] else (.results // .staticGroups // [])[] end)
          | .name
        ' | sort | gum choose
      )

      if [[ $? -ne 0 || -z "$selected_static_group" ]]; then
        continue
      fi

      getComputersInventory
      listComputersInStaticGroup "$selected_static_group"
      return_to_menu_prompt
      ;;

    "View Smart Groups")
      getAllComputerGroups
      showSmartGroups
      return_to_menu_prompt
      ;;

    "View Static Groups")
      getAllComputerGroups
      showStaticGroups
      return_to_menu_prompt
      ;;

    "View All Groups")
      getAllComputerGroups
      showAllGroups
      return_to_menu_prompt
      ;;

    "Back")
      return_to_menu_prompt
      ;;
    esac
    ;;

  "Debug")
    debug_choice=$(gum choose "Debug Policies (v1)" "Back")
    if [[ $? -ne 0 ]]; then
      continue
    fi

    case "$debug_choice" in
    "Debug Policies (v1)")
      debugPoliciesV1
      return_to_menu_prompt
      ;;
    "Back") ;;
    esac
    ;;

  "Quit")
    exit 0
    ;;
  esac
done
