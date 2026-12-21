#!/usr/bin/env bash
# Create two local repositories and a private bare remote. No network required.
set -euo pipefail
umask 077
mode=${1:-check}
case "$mode" in
  start|check) ;;
  *) printf 'Usage: bash git-lab.sh [start|check]\n' >&2; exit 2 ;;
esac
command -v git >/dev/null
# Keep inherited Git settings (including a parent's index and hooks) out of the lab.
for name in "${!GIT_@}"; do unset "$name"; done
unset CDPATH
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0
export GIT_ALLOW_PROTOCOL=file LC_ALL=C
root=$(mktemp -d "${TMPDIR:-/tmp}/handbook-git.XXXXXXXX")
root=$(CDPATH= cd -- "$root" && pwd -P)
cleanup() {
  if [[ "$mode" == check && -n "$root" && -d "$root" ]]; then
    rm -rf -- "$root"
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$root/templates"
export GIT_TEMPLATE_DIR="$root/templates"
git init -q --bare -b main "$root/central.git"
git init -q -b main "$root/admin"
configure_user() {
  git -C "$root/$1" config user.name "Lab $1"
  git -C "$root/$1" config user.email "$1@example.invalid"
  git -C "$root/$1" config commit.gpgSign false
  git -C "$root/$1" config tag.gpgSign false
  git -C "$root/$1" config core.autocrlf false
  git -C "$root/$1" config core.hooksPath .git/handbook-hooks
}
configure_user admin
(
  cd "$root/admin"
  printf 'port=8080\n' > service.conf
  mkdir docs
  printf '# Lab service\n' > docs/runbook.md
  git add -- service.conf docs/runbook.md
  git commit -qm 'Start the private service lab'
  git remote add origin "$root/central.git"
  git push -qu origin main
)
git clone -q "$root/central.git" "$root/peer"
configure_user peer

if [[ "$mode" == start ]]; then
  printf '%s\n' "$root"
  exit 0
fi

fail() { printf 'Lab failed: %s\n' "$1" >&2; exit 1; }
(
  cd "$root/admin"
  git switch -qc change-port
  printf 'port=8081\n' > service.conf
  git add -- service.conf
  printf 'port=8082\n' > service.conf
  [[ $(git show :service.conf) == port=8081 ]] || fail index
  git restore -- service.conf
  grep -qx 'port=8081' service.conf || fail restore
  git commit -qm 'Propose port 8081'
  printf 'PASS staging and restore\n'
)
(
  cd "$root/peer"
  printf 'port=8090\n' > service.conf
  git commit -qam 'Use port 8090 on the main branch'
  git push -q
)
(
  cd "$root/admin"
  if git push -q origin HEAD:main >"$root/push.log" 2>&1; then
    fail 'expected a non-fast-forward rejection'
  fi
  grep -Eq 'rejected.*(fetch first|non-fast-forward)' "$root/push.log" || fail 'unexpected push error'
  git fetch -q origin
  [[ $(git rev-list --left-right --count HEAD...origin/main) == $'1\t1' ]] || fail divergence
  printf 'PASS rejected push and fetch\n'
  if git merge --no-edit origin/main >"$root/merge.log" 2>&1; then fail 'expected a conflict'; fi
  [[ $(git show :1:service.conf) == port=8080 ]] || fail base
  [[ $(git show :2:service.conf) == port=8081 ]] || fail ours
  [[ $(git show :3:service.conf) == port=8090 ]] || fail theirs
  printf 'port=8081\n' > service.conf
  printf 'Approved service port: 8081\n' >> docs/runbook.md
  git add -- service.conf docs/runbook.md
  git diff --cached --check
  git commit -qm 'Resolve the port conflict and document the decision'
  [[ -z $(git ls-files -u) ]] || fail 'unresolved paths'
  git switch -q main
  git merge -q --ff-only change-port
  git push -q
  printf 'PASS conflict resolution and fast-forward\n'
  git tag -a v1.0.0 -m 'Approved lab release'
  [[ $(git cat-file -t v1.0.0) == tag ]] || fail tag
  git switch -q --detach
  printf 'temporary note\n' > note.txt
  git add -- note.txt
  git commit -qm 'Document the emergency check'
  note=$(git rev-parse HEAD)
  git switch -q main 2>"$root/detached.log"
  git branch rescue-note 'HEAD@{1}'
  [[ $(git rev-parse rescue-note) == "$note" ]] || fail recovery
  git bundle create "$root/recovery.bundle" --all
  git bundle verify "$root/recovery.bundle" >"$root/verify.log" 2>&1
  git clone -q "$root/recovery.bundle" "$root/restored"
  git -C "$root/restored" fsck --full
  [[ $(git -C "$root/restored" rev-parse origin/rescue-note) == "$note" ]] || fail 'rescue branch'
  [[ $(git -C "$root/restored" rev-parse 'v1.0.0^{commit}') == "$(git rev-parse HEAD)" ]] || fail release
  printf 'PASS annotated tag, reflog recovery and bundle restore\n'
)
git -C "$root/peer" pull -q --ff-only
grep -qx 'port=8081' "$root/peer/service.conf" || fail 'peer contents'
printf 'PASS second clone matches the approved version\n'
