# fanclub-infra

[fanclub](https://github.com/tkwtx/fanclub) のアプリを Kubernetes で動かすためのマニフェスト。

- **local** — minikube。アプリの依存（PostgreSQL、GCS、SMTP）もクラスタ内に置く
- **dev** — GKE。依存は GCP のマネージドサービスに置き換え、ArgoCD で同期する

## 構成図

![構成図](docs/fanclub-infra.png)

## 通信の仕組み

```mermaid
flowchart LR
  B["ブラウザ"]

  subgraph GCP["GCP"]
    LB["外部 Application Load Balancer<br/>+ IAP<br/>(ローカルは edge)"]
    subgraph GKE["GKE"]
      FE["frontend"]
      KC["Keycloak"]
      A["auth-service"]
      C["creator-service"]
      M["membership-service"]
      MOD["moderation-service"]
      J1["moderation-reconciler<br/>CronJob"]
      J2["media-rescanner<br/>CronJob"]
      AV["ClamAV"]
      COL["OTel Collector"]
    end
    KCDB[("keycloak DB")]
    CDB[("creator DB")]
    MDB[("membership DB")]
    MODDB[("moderation DB")]
    GCS[("GCS<br/>写真・動画")]
    TRACE["new relic"]
  end

  B -->|"HTTPS (同一オリジン)"| LB
  LB -->|"/ (画面)"| FE
  LB -->|"/auth/* (ログイン・登録・OTP の画面)"| KC
  LB -->|"/api/auth/*"| A
  LB -->|"/api/creators, plans, posts, media"| C
  LB -->|"/api/memberships/*"| M
  LB -->|"/api/moderation/*"| MOD

  C ==>|"gRPC: 加入中のプラン"| M
  M ==>|"gRPC: プラン・本人確認"| C
  MOD ==>|"gRPC: 利用停止"| A
  MOD ==>|"gRPC: 利用停止"| C
  J1 ==>|"gRPC: 利用停止のやり直し"| A
  J1 ==>|"gRPC"| C

  A -->|"トークン交換・リフレッシュ・Admin API"| KC
  C & M & MOD -.->|"JWKS (公開鍵) の取得"| KC
  KC --- KCDB

  C --- CDB
  M --- MDB
  MOD --- MODDB
  J1 --- MODDB
  J2 --- CDB
  C --- GCS
  J2 --- GCS
  C -->|"アップロード時の検査"| AV
  J2 -->|"再検査"| AV

  A & C & M & MOD -.->|"OTLP"| COL
  COL -.-> TRACE
```

## ディレクトリ

```
docs/
  fanclub-infra.drawio       構成図の元データ（draw.io）
  fanclub-infra.png          README に載せている書き出し
k8s/
  apps/                      アプリとその付属リソース
    <service>/base/          環境に依存しないもの（Deployment、Service、HTTPRoute、CronJob、Job）
    <service>/overlays/local/ minikube 向けの差分（接続先、Secret、resources）
    <service>/overlays/dev/   GKE 向けの差分（ExternalSecret、HPA、AuthorizationPolicy）
    clamav/                  マルウェア検査（dev のみ）
    frontend/                local のみ。dev は GCS から配信
    gateway/                 Gateway（listener。環境ごとに別物なので base なし）
    internal-secret/         全サービスが共有する値
  platform/                  クラスタ共通の基盤
    namespaces/              namespace
    gateway-api/             Gateway API の CRD
    istio/                   helm の values（base + istiod）
    otel-collector/          トレースの中継。exporter を環境ごとに差し替える
    argocd/                  dev のみ。ArgoCD 本体と Application 一覧
    external-secrets/        dev のみ。Secret Manager から Secret を作る
    newrelic/                dev のみ。New Relic の bundle
    postgres/                local 専用。dev では Cloud SQL
    fake-gcs/                local 専用。dev では GCS
    jaeger/                  local 専用。dev では New Relic
    mailpit/                 local 専用。メールの受け口
  Makefile                   local への適用手順
terraform/                   GCP リソース
  dev/                       dev 環境（モジュールの組み合わせ）
  modules/gcp/               VPC、GKE、Cloud SQL、LB などのモジュール
scripts/
  dev-env.sh                 dev（GKE ノード + Cloud SQL）の停止・起動
  port-forward.sh            踏み台経由で Cloud SQL に接続する IAP トンネル
```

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

| URL                                  |                         |
| ------------------------------------ | ----------------------- |
| http://localhost:8000/               | フロントエンド          |
| http://localhost:8000/auth/          | Keycloak のログイン画面 |
| http://localhost:8000/auth/admin/    | Keycloak の管理画面     |
| http://localhost:8000/api/auth/login | ログイン開始            |
| http://localhost:16686/              | jaeger（トレース）      |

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
