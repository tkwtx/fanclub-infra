#!/usr/bin/env bash
#
# dev 環境 (GKE のノード + Cloud SQL) をまとめて止める / 起こす。
#
#   ./scripts/dev-env.sh DOWN     ノードを 0 にして Cloud SQL を停止する
#   ./scripts/dev-env.sh UP       Cloud SQL を起動してからノードを戻す
#   ./scripts/dev-env.sh STATUS   現在の状態を表示する
#
# 順序に意味がある:
#   DOWN は先にノードを落とす。DB だけ先に止めるとアプリが接続エラーを吐き続ける。
#   UP は先に DB を起こす。DB が無い状態でノードが上がると Keycloak と各サービスが
#   CrashLoopBackOff を繰り返す。
#
# 環境変数で上書きできる (既定値は dev):
#   PROJECT / CLUSTER / LOCATION / NODE_POOL / UP_NODES
set -euo pipefail

PROJECT="${PROJECT:-fanclub-tkwtx-dev}"
CLUSTER="${CLUSTER:-fanclub-dev}"
LOCATION="${LOCATION:-asia-northeast1-a}"
NODE_POOL="${NODE_POOL:-fanclub-node}"
UP_NODES="${UP_NODES:-1}"

SQL_INSTANCES=(creator-dev membership-dev moderation-dev keycloak-dev)

# Cloud SQL の起動を待つ上限 (秒)
SQL_WAIT_TIMEOUT="${SQL_WAIT_TIMEOUT:-600}"

log() { printf '%s  %s\n' "$(date '+%H:%M:%S')" "$*"; }

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
  exit 64
}

# ---- Cloud SQL ---------------------------------------------------------

sql_policy() {
  gcloud sql instances describe "$1" --project="$PROJECT" \
    --format='value(settings.activationPolicy)' 2>/dev/null || echo UNKNOWN
}

sql_state() {
  gcloud sql instances describe "$1" --project="$PROJECT" \
    --format='value(state)' 2>/dev/null || echo UNKNOWN
}

# 目的の activationPolicy に変える。既にその状態なら何もしない (冪等)
sql_set() {
  local instance="$1" want="$2" current
  current="$(sql_policy "$instance")"
  if [[ "$current" == "$want" ]]; then
    log "  $instance: 既に $want"
    return 0
  fi
  log "  $instance: $current -> $want"
  gcloud sql instances patch "$instance" \
    --project="$PROJECT" --activation-policy="$want" --quiet --async >/dev/null
}

# 全インスタンスが RUNNABLE になるまで待つ
sql_wait_runnable() {
  local deadline=$((SECONDS + SQL_WAIT_TIMEOUT)) pending
  while (( SECONDS < deadline )); do
    pending=()
    for instance in "${SQL_INSTANCES[@]}"; do
      [[ "$(sql_state "$instance")" == "RUNNABLE" ]] || pending+=("$instance")
    done
    if (( ${#pending[@]} == 0 )); then
      log "  Cloud SQL が全て RUNNABLE"
      return 0
    fi
    log "  待機中: ${pending[*]}"
    sleep 20
  done
  log "  !! ${SQL_WAIT_TIMEOUT}秒 待っても RUNNABLE になりませんでした"
  return 1
}

# ---- GKE ---------------------------------------------------------------

node_count() {
  gcloud container node-pools describe "$NODE_POOL" \
    --cluster="$CLUSTER" --location="$LOCATION" --project="$PROJECT" \
    --format='value(initialNodeCount)' 2>/dev/null || echo "?"
}

autoscaling_enabled() {
  gcloud container node-pools describe "$NODE_POOL" \
    --cluster="$CLUSTER" --location="$LOCATION" --project="$PROJECT" \
    --format='value(autoscaling.enabled)' 2>/dev/null
}

node_resize() {
  local want="$1" current
  current="$(node_count)"
  if [[ "$current" == "$want" ]]; then
    log "  $NODE_POOL: 既に $want ノード"
    return 0
  fi
  # 自動スケーリングが有効だと、0 にしてもシステム Pod の Pending を見て戻される
  if [[ "$(autoscaling_enabled)" == "True" ]]; then
    log "  !! 自動スケーリングが有効です。0 にしても戻される可能性があります"
    log "     gcloud container node-pools update $NODE_POOL --cluster=$CLUSTER \\"
    log "       --location=$LOCATION --no-enable-autoscaling --project=$PROJECT"
  fi
  log "  $NODE_POOL: $current -> $want ノード"
  gcloud container clusters resize "$CLUSTER" \
    --node-pool="$NODE_POOL" --num-nodes="$want" \
    --location="$LOCATION" --project="$PROJECT" --quiet >/dev/null
}

# ---- コマンド ----------------------------------------------------------

cmd_down() {
  log "DOWN を開始 (project=$PROJECT cluster=$CLUSTER)"
  log "GKE のノードを 0 にします"
  node_resize 0
  log "Cloud SQL を停止します"
  for instance in "${SQL_INSTANCES[@]}"; do
    sql_set "$instance" NEVER
  done
  log "DOWN 完了。停止中もストレージと LB の forwarding rule は課金されます"
}

cmd_up() {
  log "UP を開始 (project=$PROJECT cluster=$CLUSTER)"
  log "Cloud SQL を起動します"
  for instance in "${SQL_INSTANCES[@]}"; do
    sql_set "$instance" ALWAYS
  done
  sql_wait_runnable
  log "GKE のノードを $UP_NODES にします"
  node_resize "$UP_NODES"
  log "UP 完了。Pod が揃うまで数分かかります"
  log "  kubectl get pod -A --watch"
}

cmd_status() {
  printf '%-18s %-12s %s\n' "RESOURCE" "POLICY" "STATE"
  for instance in "${SQL_INSTANCES[@]}"; do
    printf '%-18s %-12s %s\n' "$instance" "$(sql_policy "$instance")" "$(sql_state "$instance")"
  done
  printf '%-18s %-12s %s\n' "$NODE_POOL" "nodes=$(node_count)" \
    "autoscaling=$(autoscaling_enabled)"
}

case "${1:-}" in
  DOWN|down) cmd_down ;;
  UP|up)     cmd_up ;;
  STATUS|status) cmd_status ;;
  *) usage ;;
esac
