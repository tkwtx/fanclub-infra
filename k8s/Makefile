# minikube (local) への適用手順。ターゲットの順番がそのまま依存関係になっている。
#
#   make up            platform → apps → migrate をまとめて実行
#   make port-forward  http://localhost:8000 で gateway に繋ぐ
#
# dev ではこの順番を ArgoCD の sync-wave が担う。

NS        := fanclub
KUBECTL   := kubectl
KUSTOMIZE := kustomize

# マイグレーションを持つサービス (ディレクトリは <name>-service)
MIGRATORS := creator membership moderation
# Job を持たないアプリ。internal-secret は他のサービスが参照するので先頭に置く
APPS      := internal-secret gateway keycloak auth-service frontend

.PHONY: up apply-platform apply-namespaces apply-gateway-api apply-istio apply-postgres \
        apply-apps migrate port-forward status build

up: apply-platform apply-apps migrate

# ---- platform ----------------------------------------------------------
apply-platform: apply-namespaces apply-gateway-api apply-istio apply-postgres apply-fake-gcs

apply-namespaces:
	$(KUBECTL) apply -k platform/namespaces/overlays/local

# Gateway API の CRD。istiod より先に入れないと GatewayClass が登録されない
apply-gateway-api:
	$(KUBECTL) apply -k platform/gateway-api/overlays/local

# helmCharts を使うので kustomize + --enable-helm が必要 (kubectl apply -k では渡せない)
apply-istio:
	$(KUSTOMIZE) build --enable-helm platform/istio/overlays/local | $(KUBECTL) apply -f -
	$(KUBECTL) rollout status deployment/istiod -n istio-system --timeout=180s

# migrate より先に Ready にしておく
apply-postgres:
	$(KUBECTL) apply -k platform/postgres/overlays/local
	$(KUBECTL) rollout status statefulset/postgres -n $(NS) --timeout=180s

apply-fake-gcs:
	$(KUBECTL) apply -k platform/fake-gcs/overlays/local

# ---- apps --------------------------------------------------------------
apply-apps:
	set -e; for a in $(APPS); do \
	  $(KUBECTL) apply -k apps/$$a/overlays/local; \
	done

# Job は immutable なので、作り直す前に削除する。
# dev では ArgoCD の PreSync hook + hook-delete-policy: BeforeHookCreation が同じことをやる
migrate:
	set -e; for s in $(MIGRATORS); do \
	  $(KUBECTL) delete job $$s-migrator-job -n $(NS) --ignore-not-found; \
	  $(KUBECTL) apply -k apps/$$s-service/overlays/local; \
	  $(KUBECTL) wait --for=condition=complete job/$$s-migrator-job -n $(NS) --timeout=180s; \
	done

# ---- 確認 --------------------------------------------------------------
# 8000 番は KC_HOSTNAME と realm.json の redirectUris に合わせてあるので変更しない
port-forward:
	$(KUBECTL) port-forward -n $(NS) svc/fanclub-gateway-istio 8000:80

status:
	$(KUBECTL) get pod,svc -n $(NS)
	$(KUBECTL) get gtw,httproute -n $(NS)

# make build DIR=apps/keycloak/overlays/local で展開結果を確認する
build:
	$(KUSTOMIZE) build $(DIR)
