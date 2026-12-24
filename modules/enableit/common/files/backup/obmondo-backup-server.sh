#!/bin/bash
# THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
#
# Runs on the backup server that other servers push their backups to.
#
# For every server in the config it
#   1. creates the bucket, with versioning, and a key that can only add files
#   2. checks new backups against their checksums and copies them offsite
#   3. removes old backups, here and offsite
#
# The pushing servers are not trusted: a hacked one must not be able to get its
# older backups removed or put files outside its own part of the offsite bucket.
# So ages come from the storage server, never from file names, and a backup that
# is not offsite yet is kept. File names from a bucket stay inside jq until they
# are checked, as they can hold newlines and anything else.
#
# A backup is a set, <bucket>/<set>/, written by obmondo-offsite-upload: the
# files, SHA256SUMS, and .complete, which is written last.
#
# There is no 'set -e', it does not work inside functions that are called with
# '||' or 'if'. Everything that a removal depends on is checked by hand.
# The $names in single quotes belong to jq:
# shellcheck disable=SC2016
set -uo pipefail
umask 077
export LC_ALL=C.UTF-8

CONFIG=/etc/obmondo/backup-server.json
STATE=/var/lib/obmondo-backup-server/state.json
AWS=/opt/obmondo/bin/obmondo-aws
UPLOAD=/opt/obmondo/bin/obmondo-offsite-upload
METRICS_DIR=/var/lib/node_exporter/textfile_collector
REGION=us-east-1
# Days. An upload that was cut off leaves its parts behind, taking up space unseen
UPLOAD_MAX_AGE=7
NOW=$(date +%s)

# Days since an S3 timestamp
JQ_DAYS='def days: ($now - (.[0:19] + "Z" | fromdateiso8601)) / 86400;'

config() {
  jq -r "$@" "$CONFIG"
}

# s3 server|offsite ARGS: aws-cli with that endpoint and key
s3() {
  local name=$1
  shift
  if ! env -i PATH=/usr/bin:/bin LANG=C.UTF-8 \
    AWS_SHARED_CREDENTIALS_FILE="$WORK/$name.credentials" AWS_CONFIG_FILE="$WORK/aws-config" \
    "$AWS" "$@" --endpoint-url "$(cat "$WORK/$name.endpoint")" < /dev/null 2> "$WORK/error"; then
    echo "ERROR: aws $1 $2: $(tr '\n' ' ' < "$WORK/error")" >&2
    return 1
  fi
}

# aws-cli prints nothing at all for an empty answer
s3api() {
  local name=$1
  shift
  s3 "$name" s3api "$@" --output json > "$WORK/answer" || return 1
  jq -n 'first(inputs) // {}' "$WORK/answer"
}

s3_setup() {
  local name=$1
  config --arg n "$name" '.[$n].endpoint | rtrimstr("/")' > "$WORK/$name.endpoint" || return 1
  config --arg n "$name" '.[$n] | "[default]",
    "aws_access_key_id = \(.access_key_id)",
    "aws_secret_access_key = \(.secret_access_key)"' > "$WORK/$name.credentials"
}

hex() {
  od -An -v -tx1 | tr -d ' \n'
}

unhex() {
  # shellcheck disable=SC2059
  printf "$(sed 's/../\\x&/g')"
}

sha256() {
  sha256sum | cut -d' ' -f1
}

# HMAC-SHA256 of stdin, key and result in hex. Not with openssl, which only
# takes the key as an argument, where every user on the server can see it.
hmac() {
  local key=$1 inner='' outer='' i byte
  if [ "${#key}" -gt 128 ]; then
    key=$(printf '%s' "$key" | unhex | sha256)
  fi
  while [ "${#key}" -lt 128 ]; do key+='00'; done
  for ((i = 0; i < 128; i += 2)); do
    byte=$((16#${key:i:2}))
    printf -v inner '%s%02x' "$inner" $((byte ^ 0x36))
    printf -v outer '%s%02x' "$outer" $((byte ^ 0x5c))
  done
  inner=$({ printf '%s' "$inner" | unhex; cat; } | sha256)
  printf '%s%s' "$outer" "$inner" | unhex | sha256
}

# rustfs_admin PATH QUERY BODYFILE: the admin API of rustfs, for keys and
# policies. It wants the same signature as S3, which aws-cli cannot make for
# other paths. The query has to be sorted and must not need escaping.
rustfs_admin() {
  local path=/rustfs/admin/v3/$1 query=$2 body=$3
  local endpoint host time sha scope request key part signature status
  local signed='host;x-amz-content-sha256;x-amz-date'
  endpoint=$(cat "$WORK/server.endpoint")
  host=${endpoint#*://}
  time=$(date -u +%Y%m%dT%H%M%SZ)
  sha=$(sha256 < "$body")
  scope=${time:0:8}/$REGION/s3/aws4_request
  request=$(printf 'PUT\n%s\n%s\nhost:%s\nx-amz-content-sha256:%s\nx-amz-date:%s\n\n%s\n%s' \
    "$path" "$query" "$host" "$sha" "$time" "$signed" "$sha" | sha256)
  key=$(config '"AWS4" + .server.secret_access_key' | tr -d '\n' | hex)
  for part in "${time:0:8}" "$REGION" s3 aws4_request; do
    key=$(printf '%s' "$part" | hmac "$key")
  done
  signature=$(printf 'AWS4-HMAC-SHA256\n%s\n%s\n%s' "$time" "$scope" "$request" | hmac "$key")
  if ! status=$(curl -sS --max-time 60 -o "$WORK/answer" -w '%{http_code}' -X PUT --data-binary "@$body" \
    -H "Host: $host" -H 'Content-Type:' -H 'Expect:' -H "x-amz-date: $time" -H "x-amz-content-sha256: $sha" \
    -H "Authorization: AWS4-HMAC-SHA256 Credential=$(config .server.access_key_id)/$scope, SignedHeaders=$signed, Signature=$signature" \
    "$endpoint$path?$query" 2> "$WORK/error"); then
    echo "ERROR: rustfs $1: $(cat "$WORK/error")" >&2
    return 1
  fi
  if [[ $status != 2?? ]]; then
    echo "ERROR: rustfs $1: $status $(head -c 300 "$WORK/answer" | tr -d '\0')" >&2
    return 1
  fi
}

setup() {
  local bucket=$1 exists=$2 key body=$WORK/body
  key=$(config --arg b "$bucket" '.clients[$b].access_key_id') || return 1
  if [ "$exists" = no ]; then
    s3api server create-bucket --bucket "$bucket" > /dev/null || return 1
    echo "$bucket: created the bucket"
  fi
  # The key can overwrite files, so the versions before that are kept
  s3api server put-bucket-versioning --bucket "$bucket" \
    --versioning-configuration Status=Enabled > /dev/null || return 1
  config --arg b "$bucket" '{secretKey: .clients[$b].secret_access_key, status: "enabled"}' > "$body" || return 1
  rustfs_admin add-user "accessKey=$key" "$body" || return 1
  jq -n --arg arn "arn:aws:s3:::$bucket" '{Version: "2012-10-17", Statement: [
    {Effect: "Allow", Action: ["s3:PutObject"], Resource: [$arn + "/*"]},
    {Effect: "Allow", Action: ["s3:ListBucket"], Resource: [$arn]}]}' > "$body" || return 1
  rustfs_admin add-canned-policy "name=backup-push-$bucket" "$body" || return 1
  rustfs_admin set-user-or-group-policy \
    "isGroup=false&policyName=backup-push-$bucket&userOrGroup=$key" /dev/null
}

# All sets under the prefix, as [{name, files, objects, age, complete, completed}]
find_sets() {
  local name=$1 bucket=$2 prefix=$3 command=${4:-list-object-versions}
  s3api "$name" "$command" --bucket "$bucket" --prefix "$prefix" > "$WORK/listing" || return 1
  jq --arg prefix "$prefix" --argjson now "$NOW" "$JQ_DAYS"'
    [(.Versions // [])[], (.DeleteMarkers // [])[], (.Contents // [])[]]
    | map((.Key[($prefix | length):] | split("/")) as $path
        | . + {set: ($path[0] // ""), file: ($path[1:] | join("/")), days: (.LastModified | days)})
    | group_by(.set)
    | map((map(select(.Size != null and .IsLatest != false))) as $files
        | {name: .[0].set,
           objects: map({Key, VersionId: (.VersionId // "null")}),
           age: (map(.days) | min),
           files: ($files | map({key: .file, value: .Size}) | from_entries),
           completed: ($files | map(select(.file == ".complete")) | .[0].days)}
        | .complete = (.completed != null and .files["SHA256SUMS"] != null))
  ' "$WORK/listing"
}

# Downloads a set and checks it. The names of its files end up in $FILES.
download() {
  local bucket=$1 name=$2 sizes=$3 target=$4 need free line checksum file
  FILES=()
  need=$(jq 'add' "$sizes") || return 1
  free=$(df -B1 --output=avail "$target" | tail -n 1) || return 1
  if [ $((need + need / 20)) -gt "$free" ]; then
    echo "needs $((need >> 20)) MB in $target, only $((free >> 20)) MB free"
    return 1
  fi
  if [ "$(jq '.["SHA256SUMS"]' "$sizes")" -gt 1048576 ]; then
    echo 'SHA256SUMS is too big'
    return 1
  fi
  s3 server s3 cp "s3://$bucket/$name/SHA256SUMS" "$target/SHA256SUMS" --only-show-errors 2>&1 || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    checksum=${line%%  *}
    file=${line#*  }
    if [[ ! $checksum =~ ^[0-9a-f]{64}$ || $file = "$line" || -z $file || $file = */* \
      || $file = [.-]* || $file = SHA256SUMS ]]; then
      printf 'bad line in SHA256SUMS: %q\n' "${line:0:300}"
      return 1
    fi
    if ! jq -e --arg f "$file" 'has($f)' "$sizes" > /dev/null; then
      printf '%q is missing\n' "$file"
      return 1
    fi
    s3 server s3 cp "s3://$bucket/$name/$file" "$target/$file" --only-show-errors 2>&1 || return 1
    if [ "$(sha256 < "$target/$file")" != "$checksum" ]; then
      printf 'the checksum of %q does not match\n' "$file"
      return 1
    fi
    FILES+=("$target/$file")
  done < "$target/SHA256SUMS"
  if [ "${#FILES[@]}" -eq 0 ]; then
    echo 'SHA256SUMS is empty'
    return 1
  fi
}

copy_set() {
  local bucket=$1 name=$2 tmp=$3
  jq --arg n "$name" '.[] | select(.name == $n) | .files' "$WORK/sets" > "$WORK/sizes" || return 1
  if ! download "$bucket" "$name" "$WORK/sizes" "$tmp" > "$WORK/reason"; then
    echo "$bucket: ERROR: $name was not copied offsite: $(cat "$WORK/reason")"
    return 1
  fi
  if ! "$UPLOAD" --job "$bucket" --name "$bucket/$name" --rotate-prefix "$bucket/" \
    --bucket "s3://$OFFSITE_BUCKET/" --endpoint "$(cat "$WORK/offsite.endpoint")" \
    --credentials "$WORK/offsite.credentials" --keep 0 -- "${FILES[@]}" < /dev/null; then
    echo "$bucket: ERROR: $name was not copied offsite: the upload failed"
    return 1
  fi
}

# Copies the sets that are not offsite yet. $WORK/there has the names of those
# that are there after. Returns 2 when it is not known what is there.
copy_offsite() {
  local bucket=$1 name tmp failed=0
  find_sets offsite "$OFFSITE_BUCKET" "$bucket/" list-objects-v2 > "$WORK/offsite_sets" || return 2
  jq 'map(select(.complete) | .name)' "$WORK/offsite_sets" > "$WORK/there" || return 2

  # Oldest first: offsite their age is the time of the copy, and remove_old
  # there has to see them in the same order. What is past the offsite retention
  # would be removed from there again right away.
  jq --slurpfile there "$WORK/there" --argjson retention "$OFFSITE_RETENTION" '
    def valid: test("\\A[A-Za-z0-9][A-Za-z0-9._-]*\\z");
    map(select(.complete and (.name as $n | $there[0] | index([$n]) | not)
      and ($retention == 0 or .completed <= $retention)))
    | sort_by(-.completed) | map(.name)
    | {good: map(select(valid)), bad: map(select(valid | not))}
  ' "$WORK/sets" > "$WORK/todo" || return 2

  if jq -e '.bad != []' "$WORK/todo" > /dev/null; then
    jq -r --arg b "$bucket" '.bad[] | "\($b): ERROR: \(@json) was not copied offsite: not a valid name"' "$WORK/todo"
    failed=1
  fi
  while IFS= read -r name; do
    tmp=$(mktemp -d -p "$WORK" set.XXXXXX) || return 2
    if copy_set "$bucket" "$name" "$tmp"; then
      jq --arg n "$name" '. + [$n]' "$WORK/there" > "$WORK/there.new" && mv "$WORK/there.new" "$WORK/there" || return 2
    else
      failed=1
    fi
    rm -rf "$tmp"
  done < <(jq -r '.good[]' "$WORK/todo")
  return "$failed"
}

# remove_old server|offsite BUCKET SETS RETENTION KEEP LABEL [THERE]
# Removes the sets older than RETENTION days, but never the newest KEEP complete
# ones. With THERE, the names that are offsite, complete sets that are not in it
# are kept until they are past the offsite retention.
remove_old() {
  local name=$1 bucket=$2 sets=$3 retention=$4 keep=$5 label=$6 there=${7:-} i count
  if [ -z "$there" ]; then
    there=$WORK/none
    echo null > "$there"
  fi
  jq --slurpfile there "$there" --argjson retention "$retention" --argjson keep "$keep" \
    --argjson offsite "$OFFSITE_RETENTION" '
    (map(select(.complete)) | sort_by(.completed) | .[:$keep] | map(.name)) as $newest
    | sort_by(.name)
    | map(.days = (if .complete then .completed else .age end)
        | select(.days > $retention)
        | select(.name as $n | $newest | index([$n]) | not)
        | .wait = (.complete and $there[0] != null
            and (.name as $n | $there[0] | index([$n]) | not)
            and ($offsite == 0 or .completed <= $offsite)))
    | {wait: map(select(.wait) | .name),
       remove: [.[] | select(.wait | not) | . as $s | range(0; .objects | length; 1000)
         | {objects: $s.objects[.:. + 1000], last: (. + 1000 >= ($s.objects | length)),
            text: "\(if $s.name == "" then "unnamed files" else ($s.name | @json) end), \($s.days | floor) days old"}]}
  ' "$sets" > "$WORK/plan" || return 1

  jq -r --arg b "$label" '.wait[] | "\($b): keeping \(@json), it is not offsite yet"' "$WORK/plan" || return 1
  count=$(jq '.remove | length' "$WORK/plan") || return 1
  for ((i = 0; i < count; i++)); do
    jq --argjson i "$i" '{Objects: .remove[$i].objects, Quiet: true}' "$WORK/plan" > "$WORK/delete.json" || return 1
    s3api "$name" delete-objects --bucket "$bucket" --delete "file://$WORK/delete.json" > "$WORK/deleted" || return 1
    if jq -e '(.Errors // []) != []' "$WORK/deleted" > /dev/null; then
      echo "$label: ERROR: could not remove $(jq -r --argjson i "$i" '.remove[$i].text' "$WORK/plan"): $(jq -c '.Errors[0]' "$WORK/deleted")"
      return 1
    fi
    jq -r --argjson i "$i" --arg b "$label" '.remove[$i] | select(.last) | "\($b): removed \(.text)"' "$WORK/plan"
  done
}

abort_old_uploads() {
  local bucket=$1 i count
  s3api server list-multipart-uploads --bucket "$bucket" > "$WORK/listing" || return 1
  jq --argjson now "$NOW" --argjson max "$UPLOAD_MAX_AGE" --arg b "$bucket" "$JQ_DAYS"'
    [(.Uploads // [])[] | select((.Initiated | days) > $max) | {Bucket: $b, Key, UploadId}]
  ' "$WORK/listing" > "$WORK/uploads" || return 1
  count=$(jq length "$WORK/uploads") || return 1
  for ((i = 0; i < count; i++)); do
    jq --argjson i "$i" '.[$i]' "$WORK/uploads" > "$WORK/abort.json" || return 1
    s3api server abort-multipart-upload --cli-input-json "file://$WORK/abort.json" > /dev/null || return 1
    echo "$bucket: removed an unfinished upload of $(jq .Key "$WORK/abort.json")"
  done
}

# obmondo-offsite-upload writes the metrics after each copy. Until there is
# one, count from the creation of the bucket, so that a server whose backups
# never arrive alerts as well.
start_metrics() {
  local bucket=$1 created=$2 file=$METRICS_DIR/offsite_backup_$1.prom
  if [ -d "$METRICS_DIR" ] && [ ! -e "$file" ]; then
    echo "offsite_backup_last_success_timestamp_seconds{backup=\"$bucket\"} $created" > "$file.tmp" \
      && chmod 0644 "$file.tmp" && mv "$file.tmp" "$file"
  fi
}

handle() {
  local bucket=$1 created there='' failed=0 rc=0
  created=$(jq -r --arg b "$bucket" '(.Buckets // [])[] | select(.Name == $b)
    | .CreationDate[0:19] + "Z" | fromdateiso8601' "$WORK/buckets") || return 1
  if [ -z "$created" ]; then
    setup "$bucket" no
    return
  fi
  # If this fails, the backups that are there already still need their copy
  setup "$bucket" yes || failed=1

  find_sets server "$bucket" '' > "$WORK/sets" || return 1
  if [ -n "$OFFSITE_BUCKET" ]; then
    start_metrics "$bucket" "$created" || failed=1
    copy_offsite "$bucket" || rc=$?
    [ "$rc" -lt 2 ] || return 1
    [ "$rc" -eq 0 ] || failed=1
    there=$WORK/there
    if [ "$OFFSITE_RETENTION" -gt 0 ]; then
      find_sets offsite "$OFFSITE_BUCKET" "$bucket/" > "$WORK/offsite_sets" || return 1
      remove_old offsite "$OFFSITE_BUCKET" "$WORK/offsite_sets" "$OFFSITE_RETENTION" "$KEEP" "$bucket offsite" || return 1
    fi
  fi
  remove_old server "$bucket" "$WORK/sets" "$RETENTION" "$KEEP" "$bucket" "$there" || return 1
  abort_old_uploads "$bucket" || return 1
  return "$failed"
}

# Servers that were taken out of the config lose their key. Their backups stay
# until somebody removes the bucket.
forget_removed() {
  local key bucket failed=0 remaining=$WORK/remaining
  [ -e "$STATE" ] || echo '{"keys": [], "metrics": []}' > "$STATE" || return 1
  : > "$remaining"
  jq -r --slurpfile c "$CONFIG" '.keys - [$c[0].clients[].access_key_id] | .[]' "$STATE" > "$WORK/old_keys" || return 1
  while IFS= read -r key; do
    if rustfs_admin set-user-status "accessKey=$key&status=disabled" /dev/null; then
      echo "disabled the key $key"
    else
      echo "ERROR: could not disable the key $key"
      echo "$key" >> "$remaining"
      failed=1
    fi
  done < "$WORK/old_keys"
  jq -r --slurpfile c "$CONFIG" '.metrics - (if $c[0].offsite then $c[0].clients | keys else [] end) | .[]' \
    "$STATE" > "$WORK/old_metrics" || return 1
  while IFS= read -r bucket; do
    rm -f "$METRICS_DIR/offsite_backup_$bucket.prom"
  done < "$WORK/old_metrics"
  # Before the rest of the work, so a key is never forgotten
  jq --rawfile remaining "$remaining" '{
    keys: ([.clients[].access_key_id] + ($remaining | split("\n") | map(select(. != "")))),
    metrics: (if .offsite then .clients | keys else [] end)}' "$CONFIG" > "$STATE.tmp" \
    && mv "$STATE.tmp" "$STATE" || return 1
  return "$failed"
}

failed=0
mkdir -p "$(dirname "$STATE")" || exit 1
WORK=$(mktemp -d -p "$(config .work_dir)" backup-server.XXXXXX) || exit 1
trap 'rm -rf "$WORK"' EXIT
trap 'exit 143' TERM INT

cat > "$WORK/aws-config" << EOF || exit 1
[default]
region = $REGION
max_attempts = 5
request_checksum_calculation = when_required
response_checksum_validation = when_required
EOF
RETENTION=$(config .retention) && KEEP=$(config .keep) \
  && OFFSITE_BUCKET=$(config '.offsite.bucket // ""') \
  && OFFSITE_RETENTION=$(config '.offsite.retention // 0') || exit 1
s3_setup server || exit 1
[ -z "$OFFSITE_BUCKET" ] || s3_setup offsite || exit 1

s3api server list-buckets > "$WORK/buckets" || exit 1
forget_removed || failed=1
config '.clients | keys[]' > "$WORK/clients" || exit 1
while IFS= read -r client <&3; do
  if ! handle "$client"; then
    echo "$client: ERROR: this run was not complete, see above"
    failed=1
  fi
done 3< "$WORK/clients"
exit "$failed"
