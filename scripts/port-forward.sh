#!/bin/bash
# 踏み台の cloud-sql-proxy へ IAP トンネルを張る。接続先は実行時に選択する
set -eu

PROJECT=fanclub-tkwtx-dev
ZONE=asia-northeast1-a
BASTION=fanclub-bastion-dev

# DB 名 : 踏み台上で proxy が listen しているポート
TARGETS=(creator:5432 membership:5433 moderation:5434 keycloak:5435)

PS3='接続先を選択: '
select target in "${TARGETS[@]}"; do
	[ -n "${target:-}" ] && break
done

DB=${target%:*}
REMOTE_PORT=${target#*:}
LOCAL_PORT=$((REMOTE_PORT + 10000))

echo
echo "psql \"host=127.0.0.1 port=${LOCAL_PORT} dbname=${DB} user=${DB}\""
echo

exec gcloud compute start-iap-tunnel "$BASTION" "$REMOTE_PORT" \
	--local-host-port="127.0.0.1:${LOCAL_PORT}" \
	--project="$PROJECT" \
	--zone="$ZONE"
