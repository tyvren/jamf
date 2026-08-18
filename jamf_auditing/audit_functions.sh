#!/bin/bash

# ===================== COMPUTERS ===================== #

getComputersInventory() {
  bearerToken="$access_token"
  sections="GENERAL,HARDWARE,GROUP_MEMBERSHIPS"

  response=$(curl --silent --request GET \
    --url "$url/api/v1/computers-inventory?section=$sections" \
    --header "Authorization: Bearer $bearerToken" \
    --header "Accept: application/json")

  computers_inventory="$response"
}

showAllComputers() {
  if [[ -z "$computers_inventory" ]]; then
    echo "No inventory data loaded. Run getComputersInventory first." >&2
    return 1
  fi

  echo "$computers_inventory" | jq -r '
    (.results // [])[]
    | "Name: \(.general.name)
User: \(.general.lastLoggedInUsernameBinary // "Unknown")
Model: \(.hardware.model)
Serial: \(.hardware.serialNumber)
Site: \(.general.site.name)
Enrollment Method: \(.general.enrollmentMethod.objectType)
Last Check-In: \(.general.lastContactTime)
---"
  '
}

showActiveComputersLast30Days() {
  if [[ -z "$computers_inventory" ]]; then
    echo "No inventory data loaded. Run getComputersInventory first." >&2
    return 1
  fi

  cutoff_epoch=$(date -v-30d +%s)

  echo "$computers_inventory" | jq -r --argjson cutoff "$cutoff_epoch" '
    (.results // [])[]
    | select(
        (.general.lastContactTime // empty | fromdateiso8601? // 0) >= $cutoff
      )
    | "Name: \(.general.name)
User: \(.general.lastLoggedInUsernameBinary // "Unknown")
Model: \(.hardware.model)
Serial: \(.hardware.serialNumber)
Site: \(.general.site.name)
Enrollment Method: \(.general.enrollmentMethod.objectType)
Last Check-In: \(.general.lastContactTime)
---"
  '
}

showComputerByName() {
  local name="$1"

  if [[ -z "$name" ]]; then
    echo "Usage: showComputerByName \"Computer Name\"" >&2
    return 1
  fi

  if [[ -z "$computers_inventory" ]]; then
    echo "No inventory data loaded. Run getComputersInventory first." >&2
    return 1
  fi

  echo "$computers_inventory" | jq -r --arg name "$name" '
    (.results // [])[]
    | select(.general.name == $name)
    | "Name: \(.general.name)
User: \(.general.lastLoggedInUsernameBinary // "Unknown")
Model: \(.hardware.model)
Serial: \(.hardware.serialNumber)
Site: \(.general.site.name)
Enrollment Method: \(.general.enrollmentMethod.objectType)
Last Check-In: \(.general.lastContactTime)
---"
  '
}

# ===================== ALL COMPUTER GROUPS (v1) ===================== #

getAllComputerGroups() {
  if [[ -z "$access_token" ]]; then
    echo "No access token available. Run getAccessToken first." >&2
    return 1
  fi

  response=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
    --request GET \
    --url "$url/api/v1/computer-groups" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  http_body="${response%HTTPSTATUS:*}"
  http_status="${response##*HTTPSTATUS:}"

  if [[ "$http_status" != "200" ]]; then
    echo "Error fetching computer groups (Jamf Pro API). HTTP status: $http_status" >&2
    echo "Raw response:" >&2
    echo "$http_body" >&2
    return 1
  fi

  computer_groups="$http_body"
}

showAllGroups() {
  if [[ -z "$computer_groups" ]]; then
    echo "No group data loaded. Run getAllComputerGroups first." >&2
    return 1
  fi

  echo "$computer_groups" | jq -r '
    (if type == "array" then .[] else (.results // .computer_groups // [])[] end)
    | "Name: \(.name)
Type: \(
        ( .smartGroup // .smart // .is_smart // false )
        | if . then "Smart" else "Static" end
      )
---"
  '
}

showSmartGroups() {
  if [[ -z "$computer_groups" ]]; then
    echo "No group data loaded. Run getAllComputerGroups first." >&2
    return 1
  fi

  echo "$computer_groups" | jq -r '
    (if type == "array" then .[] else (.results // .computer_groups // [])[] end)
    | select(.smartGroup == true)
    | .name
  ' | sort | sed 's/^/• /'
}

showStaticGroups() {
  if [[ -z "$computer_groups" ]]; then
    echo "No group data loaded. Run getAllComputerGroups first." >&2
    return 1
  fi

  echo "$computer_groups" | jq -r '
    (if type == "array" then .[] else (.results // .computer_groups // [])[] end)
    | select(.smartGroup == false)
    | .name
  ' | sort | sed 's/^/• /'
}

# ===================== POLICIES (v1) ===================== #

getPoliciesListV1() {
  if [[ -z "$access_token" ]]; then
    echo "No access token available. Run getAccessToken first." >&2
    return 1
  fi

  response=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
    --request GET \
    --url "$url/api/v1/policies" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  http_body="${response%HTTPSTATUS:*}"
  http_status="${response##*HTTPSTATUS:}"

  if [[ "$http_status" != "200" ]]; then
    echo "Error fetching policies list (v1). HTTP status: $http_status" >&2
    echo "$http_body" >&2
    return 1
  fi

  policies_list_v1="$http_body"
}

getPolicyDetailV1() {
  local policy_id="$1"
  if [[ -z "$policy_id" ]]; then
    echo "Usage: getPolicyDetailV1 <policy_id>" >&2
    return 1
  fi

  response=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
    --request GET \
    --url "$url/api/v1/policies/$policy_id" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  http_body="${response%HTTPSTATUS:*}"
  http_status="${response##*HTTPSTATUS:}"

  if [[ "$http_status" != "200" ]]; then
    echo "Error fetching policy ID $policy_id (v1). HTTP status: $http_status" >&2
    echo "$http_body" >&2
    return 1
  fi

  policy_details_v1="$http_body"
}

listPoliciesTargetingComputerGroupV1() {
  local group_name="$1"
  local group_id="$2"

  if [[ -z "$group_name" || -z "$group_id" ]]; then
    echo "Usage: listPoliciesTargetingComputerGroupV1 \"Group Name\" <group_id>" >&2
    return 1
  fi

  if [[ -z "$policies_list_v1" ]]; then
    getPoliciesListV1 || return 1
  fi

  ids=$(echo "$policies_list_v1" | jq -r '(.results // [])[] | .id' 2>/dev/null)
  if [[ -z "$ids" ]]; then
    echo "Policies targeting group: $group_name"
    echo
    echo "• (could not read policy IDs from policies list response)"
    echo
    return 0
  fi

  local matches='[]'

  while IFS= read -r pid; do
    [[ -z "$pid" || "$pid" == "null" ]] && continue

    response=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
      --request GET \
      --url "$url/api/v1/policies/$pid" \
      --header "Authorization: Bearer $access_token" \
      --header "Accept: application/json")

    http_body="${response%HTTPSTATUS:*}"
    http_status="${response##*HTTPSTATUS:}"

    [[ "$http_status" != "200" ]] && continue

    hit=$(echo "$http_body" | jq -r --argjson gid "$group_id" '
      ((.scope.target.computerGroupIds // []) | index($gid)) != null
    ' 2>/dev/null)

    if [[ "$hit" == "true" ]]; then
      name=$(echo "$http_body" | jq -r '.general.name // .name // "Unknown"' 2>/dev/null)
      one=$(jq -nc --arg id "$pid" --arg name "$name" '{id: ($id|tonumber? // $id), name: $name}')
      matches=$(jq -c --argjson item "$one" '. + [$item]' <<<"$matches")
    fi
  done <<<"$ids"

  echo "Policies targeting group: $group_name (ID: $group_id)"
  echo

  if [[ "$(echo "$matches" | jq 'length')" -gt 0 ]]; then
    echo "$matches" | jq -r 'sort_by(.name)[] | "• \(.name) (ID: \(.id))"'
  else
    echo "• (none found targeting this group)"
  fi

  echo
}

# ===================== GROUP MEMBER AUDITS ===================== #

listComputersInSmartGroup() {
  local group_name="$1"

  if [[ -z "$group_name" ]]; then
    echo "Usage: listComputersInSmartGroup \"Group Name\"" >&2
    return 1
  fi

  if [[ -z "$computer_groups" ]]; then
    echo "No group data loaded. Run getAllComputerGroups first." >&2
    return 1
  fi

  local group_id
  group_id=$(echo "$computer_groups" | jq -r --arg g "$group_name" '
    (if type == "array" then .[] else (.results // .computer_groups // [])[] end)
    | select(.name == $g)
    | .id
  ')

  if [[ -z "$group_id" || "$group_id" == "null" ]]; then
    echo "Could not find smart group ID for: $group_name" >&2
    return 1
  fi

  if [[ -z "$computers_inventory" ]]; then
    echo "No inventory data loaded. Run getComputersInventory first." >&2
    return 1
  fi

  echo "Auditing smart group: $group_name (ID: $group_id)"
  echo

  getPoliciesListV1 >/dev/null 2>&1 || true
  listPoliciesTargetingComputerGroupV1 "$group_name" "$group_id"

  echo "$computers_inventory" | jq -r --arg g "$group_name" --arg gid "$group_id" '
    (.results // [])[]
    | select(
        (.groupMemberships // [])
        | map(
            (tostring | contains($g) or contains($gid))
          )
        | any
      )
    | "Computer: \(.general.name)
User: \(.general.lastLoggedInUsernameBinary // "Unknown")
Model: \(.hardware.model)
Serial: \(.hardware.serialNumber)
---"
  '
}

# ===================== STATIC GROUPS (v2 for listing, inventory for members) ===================== #

getStaticComputerGroups() {
  if [[ -z "$access_token" ]]; then
    echo "No access token available. Run getAccessToken first." >&2
    return 1
  fi

  static_groups_response=$(curl --silent --show-error \
    --request GET \
    --url "$url/api/v2/computer-groups/static-groups" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  static_computer_groups="$static_groups_response"
}

listComputersInStaticGroup() {
  local group_name="$1"

  if [[ -z "$group_name" ]]; then
    echo "Usage: listComputersInStaticGroup \"Group Name\"" >&2
    return 1
  fi

  if [[ -z "$static_computer_groups" ]]; then
    echo "No static group data loaded. Run getStaticComputerGroups first." >&2
    return 1
  fi

  local group_id
  group_id=$(echo "$static_computer_groups" | jq -r --arg g "$group_name" '
    (if type == "array" then .[] else (.results // .staticGroups // [])[] end)
    | select(.name == $g)
    | .id
  ')

  if [[ -z "$group_id" || "$group_id" == "null" ]]; then
    echo "Could not find static group ID for: $group_name" >&2
    return 1
  fi

  if [[ -z "$computers_inventory" ]]; then
    echo "No inventory data loaded. Run getComputersInventory first." >&2
    return 1
  fi

  echo "Auditing static group: $group_name (ID: $group_id)"
  echo

  getPoliciesListV1 >/dev/null 2>&1 || true
  listPoliciesTargetingComputerGroupV1 "$group_name" "$group_id"

  echo "$computers_inventory" | jq -r --arg g "$group_name" --arg gid "$group_id" '
    (.results // [])[]
    | select(
        (.groupMemberships // [])
        | map(
            (tostring | contains($g) or contains($gid))
          )
        | any
      )
    | "Computer: \(.general.name)
User: \(.general.lastLoggedInUsernameBinary // "Unknown")
Model: \(.hardware.model)
Serial: \(.hardware.serialNumber)
---"
  '
}

## DEBUG ##

debugPoliciesV1() {
  if [[ -z "$access_token" ]]; then
    echo "No access token available. Run getAccessToken first." >&2
    return 1
  fi

  policies_resp=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
    --request GET \
    --url "$url/api/v1/policies" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  policies_body="${policies_resp%HTTPSTATUS:*}"
  policies_status="${policies_resp##*HTTPSTATUS:}"

  echo "POLICIES_LIST_HTTP_STATUS: $policies_status"
  echo

  if [[ "$policies_status" != "200" ]]; then
    echo "$policies_body"
    return 1
  fi

  echo "POLICIES_LIST_TOP_LEVEL_KEYS:"
  echo "$policies_body" | jq -r 'keys[]' 2>/dev/null || echo "(jq failed parsing policies list)"
  echo

  echo "POLICIES_LIST_COUNT_HINTS:"
  echo "$policies_body" | jq -r '
    "has.results=" + (has("results")|tostring) +
    " has.policies=" + (has("policies")|tostring) +
    " has.totalCount=" + (has("totalCount")|tostring) +
    " has.size=" + (has("size")|tostring)
  ' 2>/dev/null || true
  echo

  policy_id=$(
    echo "$policies_body" | jq -r '
      if (.results|type) == "array" and (.results|length) > 0 then .results[0].id
      else empty end
    ' 2>/dev/null
  )

  if [[ -z "$policy_id" || "$policy_id" == "null" ]]; then
    echo "Could not extract a sample policy ID from the list response."
    echo "Paste the first ~300 chars of the policies list response for analysis:"
    echo "$policies_body" | head -c 300
    echo
    return 1
  fi

  echo "SAMPLE_POLICY_ID: $policy_id"
  echo

  policy_resp=$(curl --silent --show-error --write-out "HTTPSTATUS:%{http_code}" \
    --request GET \
    --url "$url/api/v1/policies/$policy_id" \
    --header "Authorization: Bearer $access_token" \
    --header "Accept: application/json")

  policy_body="${policy_resp%HTTPSTATUS:*}"
  policy_status="${policy_resp##*HTTPSTATUS:}"

  echo "POLICY_DETAIL_HTTP_STATUS: $policy_status"
  echo

  if [[ "$policy_status" != "200" ]]; then
    echo "$policy_body"
    return 1
  fi

  echo "POLICY_DETAIL_SUMMARY:"
  echo "$policy_body" | jq -r '
    {
      general_id: .general.id,
      name: .general.name,
      scope_keys: (.scope | keys),
      target_keys: (if (.scope.target? != null) then (.scope.target | keys) else [] end)
    }
  ' 2>/dev/null || echo "(jq failed parsing policy detail)"
  echo

  echo "POLICY_SCOPE_RAW:"
  echo "$policy_body" | jq '.scope' 2>/dev/null || echo "(jq failed printing .scope)"
  echo

  echo "POLICY_SCOPE_TARGET_RAW:"
  echo "$policy_body" | jq '.scope.target' 2>/dev/null || echo "(jq failed printing .scope.target)"
  echo
}
