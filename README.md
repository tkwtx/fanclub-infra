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
    fake-gcs/                local 専用。dev では GCS
    otel-collector/          トレースの中継。exporter を環境ごとに差し替える
    jaeger/                  local 専用。dev では New Relic
  Makefile                   local への適用手順
terraform/                   GCP リソース（予定）
```

### 方針

- **base は環境に依存しないものだけ**。接続先・認証情報・リソース量は overlay に置く
- **Secret は名前とキーを環境間で揃える**。local は平文のダミーを git に置き、dev は同じ名前の Secret を External Secrets Operator が Secret Manager から作る。これにより base の `secretKeyRef` を環境ごとに書き換えずに済む
- **ConfigMap と Secret の境界は「dev で Secret Manager から来る値か」**で決める。URL やフラグは ConfigMap
- **ルーティングは Gateway API（`Gateway` / `HTTPRoute`）で書く**。istio は mesh ではなくその実装（コントローラ）として使っている。sidecar の注入はまだ有効にしていない
- **トレースの送り先はアプリではなく otel-collector で切り替える**。アプリの `OTEL_EXPORTER_OTLP_ENDPOINT` は両環境で collector を指したままにし、collector の `exporters` を local は jaeger、dev は New Relic に向ける
- **運用ツールの UI は Gateway に載せない**。port-forward で見る。`observability` namespace から `fanclub` の Gateway を参照すると `ReferenceGrant` が必要になり、local と dev で経路が増えるため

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
make port-forward            # localhost:8000  → gateway
make port-forward-jaeger     # localhost:16686 → jaeger の UI
```

| URL | |
|---|---|
| http://localhost:8000/ | フロントエンド |
| http://localhost:8000/auth/ | Keycloak のログイン画面 |
| http://localhost:8000/auth/admin/ | Keycloak の管理画面 |
| http://localhost:8000/api/auth/login | ログイン開始 |
| http://localhost:16686/ | jaeger（トレース） |

**8000 番は変更しない。** `KC_HOSTNAME` と realm.json の `redirectUris` がこの URL を前提にしている。`minikube tunnel` を使うとオリジンが変わってログインが通らなくなるので、port-forward を使う。

jaeger は Gateway を通さないので、別のターミナルでもう 1 本 port-forward を張る。k9s からなら `:svc` で `jaeger` を選んで `shift-f`。

ユーザーは realm の設定で自己登録が有効になっているので、ログイン画面から作成できる。

## 確認

```sh
make status                       # Pod / Service / Gateway / HTTPRoute
make build DIR=apps/keycloak/overlays/local   # kustomize の展開結果
k9s -n fanclub                    # ログは :pod → l、削除は ctrl-d
```

k9s で ConfigMap / Secret を選んで `u` を押すと、それを参照しているリソースが一覧できる。逆方向（Pod がどれを参照しているか）は `d` か `y`。使えるキーはビューごとに違うので `?` で確認する。

### よくある詰まり

| 症状 | 原因 |
|---|---|
| Gateway の `PROGRAMMED` が `False`（`AddressNotAssigned`） | minikube に LoadBalancer がないため。listener が `Programmed=True` なら実害なし |
| HTTPRoute の `ResolvedRefs` が `False` | `backendRefs` の Service 名が存在しない |
| Job の apply が `field is immutable` で失敗 | Job は変更できない。`make migrate` が削除してから apply する |
| realm.json を直したのに反映されない | realm が DB にある間は再 import されない。realm を削除するか PVC を作り直す |
| ConfigMap を直したのに反映されない | 素の ConfigMap は名前に hash が付かないので Pod が作り直されない。`envFrom` は起動時に 1 回しか解決しないため、k9s の `:deploy` → `r` で再起動する |
| jaeger にトレースが出ない | ①`OTEL_EXPORTER_OTLP_ENDPOINT` を入れた後に Pod を再起動したか ②バッファが 2 段（アプリ側 5 秒 + collector の `batch`）あるので最大 10 秒待つ ③collector のログに export エラーが出ていないか |
| CronJob のトレースだけ出ない | `envFrom` に `internal-config` がない。足しても短命プロセスは終了時のフラッシュがないとスパンが消えるため、アプリ側の実装にも依存する |
| `minikube delete` 後に Headlamp が古い状態を表示する | Headlamp を Cmd+Q で終了して再起動する |

## メモ

- `OTEL_EXPORTER_OTLP_ENDPOINT` は `internal-config` に入れている。`observability` namespace にいる collector を指すので FQDN が必要（短い名前は同じ namespace しか解決しない）。未設定ならトレースを送らない実装なので、この値を消せばトレースだけ止められる
- ログは collector を通らない。アプリは JSON で標準出力に出すだけで、local は k9s の `:pod` → `l` で見る。dev では GKE のログエージェントが拾う。トレースとの対応付けはログに出る `trace_id` で行う
- dev のログは New Relic に送る。そのときだけ otel-collector の DaemonSet（`filelog` receiver）が必要になる。`filelog` はノードのファイルを読むため DaemonSet でしか動かせない。合わせて GKE 側のログ収集を切らないと二重課金になる
- `platform/mailpit` は未実装。中身を書いたら Makefile の `apply-platform` に追加する
- dev では frontend を GCS で配信し、`/` は外部 HTTPS LB の URL map がバケットへ、`/api/*` と `/auth/*` を NEG 経由で istio の gateway へ振る。そのため frontend の Deployment と HTTPRoute は local のみ
