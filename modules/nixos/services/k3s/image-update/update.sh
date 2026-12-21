#!/usr/bin/env bash
# update.sh: pull every running pod's image tag again; restart each workload whose pods
# run an older digest than the tag now names. The manifests use tags that follow a
# major version (vaultwarden:latest, forgejo:17-rootless), so this brings in the
# patches; a new major is still a tag change in git.
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

kubectl get pods -A -o json > "$tmp/pods.json"
kubectl get rs -A -o json > "$tmp/rs.json"

# namespace, workload (deployment/x, statefulset/x, daemonset/x), image, running digest
jq -r --slurpfile rs "$tmp/rs.json" '
  ($rs[0].items
    | map({ key: "\(.metadata.namespace)/\(.metadata.name)", value: (.metadata.ownerReferences[0] // {}) })
    | from_entries) as $rsOwner
  | .items[]
  | select(.status.phase == "Running")
  | .metadata as $m
  | ($m.ownerReferences[0] // empty) as $o
  | (if $o.kind == "ReplicaSet" then
       ($rsOwner["\($m.namespace)/\($o.name)"] // {}) | select(.kind == "Deployment") | "deployment/\(.name)"
     elif $o.kind == "StatefulSet" then "statefulset/\($o.name)"
     elif $o.kind == "DaemonSet" then "daemonset/\($o.name)"
     else empty end) as $w
  # the tag from the spec: a status shows a bare sha256: once its tag moved to a newer image
  | (((.spec.containers // []) + (.spec.initContainers // []))
      | map({ key: .name, value: .image }) | from_entries) as $tag
  | ((.status.containerStatuses // []) + (.status.initContainerStatuses // []))[]
  | select(.imageID != "")
  | [$m.namespace, $w, ($tag[.name] // .image), (.imageID | sub("^.*@"; ""))]
  | @tsv' "$tmp/pods.json" | sort -u > "$tmp/running.tsv"

# an image pinned by digest never changes
cut -f3 "$tmp/running.tsv" | grep -v '@sha256:' | sort -u > "$tmp/images" || true

failed=0
: > "$tmp/fresh.tsv"
while read -r image; do
  if ! out="$(timeout 15m crictl pull "$image" 2>&1)"; then
    echo "pull failed: $image: $out" >&2
    failed=1
    continue
  fi
  crictl inspecti -o json "$image" \
    | jq -r --arg i "$image" '.status.repoDigests[] | [$i, sub("^.*@"; "")] | @tsv' >> "$tmp/fresh.tsv"
done < "$tmp/images"

# a workload is stale when one of its images has a running digest the tag no longer names
restart="$(awk -F'\t' '
  NR == FNR { fresh[$1 "\t" $2] = 1; known[$1] = 1; next }
  ($3 in known) && !(($3 "\t" $4) in fresh) { print $1 "\t" $2 }
' "$tmp/fresh.tsv" "$tmp/running.tsv" | sort -u)"

if [ -z "$restart" ]; then
  echo "every app runs its tag's newest image"
else
  while IFS=$'\t' read -r ns workload; do
    echo "updating $ns $workload"
    kubectl -n "$ns" rollout restart "$workload" || failed=1
  done <<< "$restart"
fi

# the images the restarts left behind
crictl rmi --prune >/dev/null 2>&1 || true

exit "$failed"
