# fanclub-infra

[k8s-practice](../k8s-practice) のアプリを Kubernetes で動かすためのマニフェスト。

- **local** — minikube。アプリの依存（PostgreSQL、GCS、SMTP）もクラスタ内に置く
- **dev** — GKE（予定）。依存は GCP のマネージドサービスに置き換え、ArgoCD で同期する

## ディレクトリ

```
k8s/
  apps/                      アプリとその付属リソース
    <service>/base/          環境に依存しないもの（Deployment、HTTPRoute、Job）
    <service>/overlays/local/ 環境差分（接続先、Secret、resources）
    gateway/                 Gateway（listener。環境ごとに別物なので base なし）
    internal-secret/         全サービスが共有する値
  platform/                  クラスタ共通の基盤
    namespaces/              namespace
    gateway-api/             Gateway API の CRD（local のみ。GKE はクラスタ側が管理）
    istio/                   helm の values（base + istiod）
    postgres/                local 専用。dev では Cloud SQL
  Makefile                   local への適用手順
terraform/                   GCP リソース（予定）
```

### 方針

- **base は環境に依存しないものだけ**。接続先・認証情報・リソース量は overlay に置く
- **Secret は名前とキーを環境間で揃える**。local は平文のダミーを git に置き、dev は同じ名前の Secret を External Secrets Operator が Secret Manager から作る。これにより base の `secretKeyRef` を環境ごとに書き換えずに済む
- **ConfigMap と Secret の境界は「dev で Secret Manager から来る値か」**で決める。URL やフラグは ConfigMap
- **ルーティングは Gateway API（`Gateway` / `HTTPRoute`）で書く**。istio は mesh ではなくその実装（コントローラ）として使っている。sidecar の注入はまだ有効にしていない

## local の手順

### 前提

```sh
brew install kubectl kustomize helm minikube k9s
```

`kustomize` は必須（`platform/istio` が `helmCharts` を使うため、`--enable-helm` を渡せる必要がある）。

### 1. minikube

```sh
minikube start --cpus=4 --memory=8g
```

### 2. イメージを用意する

公開イメージ（postgres、keycloak など）は minikube が自分で pull する。自前のイメージだけ load が必要。

```sh
cd ../k8s-practice

# サービス
for s in auth-service creator-service membership-service moderation-service \
         media-rescanner moderation-reconciler auth-admin; do
  docker build --build-arg SERVICE=$s -t fanclub/$s:v1 ./backend
  minikube image load fanclub/$s:v1
done

# マイグレーション
for s in creator membership moderation; do
  docker build -f backend/Dockerfile.migrate --build-arg SERVICE=$s -t fanclub/$s-migrate:v1 ./backend
  minikube image load fanclub/$s-migrate:v1
done

# フロントエンド
docker build -t fanclub/frontend:v1 ./frontend
minikube image load fanclub/frontend:v1
```

タグは `:latest` にしない。`:latest` だと `imagePullPolicy` が `Always` になり、存在しないレジストリを見に行って失敗する。

同じタグでイメージを入れ替えたときは、Pod が作り直されないので `kubectl rollout restart` が必要。

### 3. 適用

```sh
cd ../fanclub-infra/k8s
make up
```

`make up` は platform → apps → migrate の順に実行する。istiod と postgres が Ready になるのを待ってから次へ進む。dev ではこの順番を ArgoCD の sync-wave が担う。

### 4. アクセス

```sh
make port-forward     # localhost:8000 → gateway
```

| URL | |
|---|---|
| http://localhost:8000/ | フロントエンド |
| http://localhost:8000/auth/ | Keycloak のログイン画面 |
| http://localhost:8000/auth/admin/ | Keycloak の管理画面 |
| http://localhost:8000/api/auth/login | ログイン開始 |

**8000 番は変更しない。** `KC_HOSTNAME` と realm.json の `redirectUris` がこの URL を前提にしている。`minikube tunnel` を使うとオリジンが変わってログインが通らなくなるので、port-forward を使う。

ユーザーは realm の設定で自己登録が有効になっているので、ログイン画面から作成できる。

## 確認

```sh
make status                       # Pod / Service / Gateway / HTTPRoute
make build DIR=apps/keycloak/overlays/local   # kustomize の展開結果
k9s -n fanclub                    # ログは :pod → l、削除は ctrl-d
```

### よくある詰まり

| 症状 | 原因 |
|---|---|
| Gateway の `PROGRAMMED` が `False`（`AddressNotAssigned`） | minikube に LoadBalancer がないため。listener が `Programmed=True` なら実害なし |
| HTTPRoute の `ResolvedRefs` が `False` | `backendRefs` の Service 名が存在しない |
| Job の apply が `field is immutable` で失敗 | Job は変更できない。`make migrate` が削除してから apply する |
| realm.json を直したのに反映されない | realm が DB にある間は再 import されない。realm を削除するか PVC を作り直す |
| `minikube delete` 後に Headlamp が古い状態を表示する | Headlamp を Cmd+Q で終了して再起動する |

## メモ

- local では otel-collector を置いていないので、`OTEL_EXPORTER_OTLP_ENDPOINT` を設定しない（未設定ならトレースを送らない実装）
- `platform/{fake-gcs,jaeger,mailpit,otel-collector}` は未実装。中身を書いたら Makefile の `apply-platform` に追加する
- dev では frontend を GCS で配信し、`/` は外部 HTTPS LB の URL map がバケットへ、`/api/*` と `/auth/*` を NEG 経由で istio の gateway へ振る。そのため frontend の Deployment と HTTPRoute は local のみ
