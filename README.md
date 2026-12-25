# Nature of Code in Factor

『The Nature of Code』の振る舞いを Factor で再現する試作です。
計算モデルと表示を分け、Factor がシミュレーションを回して
フレームデータを書き出し、Canvas が描くだけにしています。

章ごとの対応状況と今後の進め方は
[docs/chapter-map.md](docs/chapter-map.md) にまとめています。

## 現在の試作

- ランダムネス（第0章）: `nature/random`
  - ランダムウォーク、正規分布、パーリンノイズ
- ベクトル（第1章）: `nature/vec`
- 振動（第3章）: `nature/oscillation`
  - 単振動、波、振り子、ばね
- 力・粒子系（第2・4章）と群れ boids（第5章）: `nature/sim`
  - 粒子は重力と揺れる風を受け、寿命で消えます
  - boids は分離・整列・結合に加え、楕円軌道を動く目標を追います
  - 乱数は自前の線形合同法で、同じ種なら毎回同じ世界になります
- 物理（第6章）: `nature/verlet`
  - Verlet 積分と距離拘束で布・吊り橋・軟体ブロブ・力指向クラスタ
  - Matter.js／Toxiclibs.js は使わず、剛体の回転・多角形衝突は対象外
- セル・オートマトン（第7章）: `nature/cellular`
  - 基本CA（Wolfram ルール30/90/110）とトーラス状ライフゲーム、確率的変種
- フラクタル（第8章）: `nature/fractal`
  - 再帰円、カントール集合、コッホ曲線・雪片、樹木（決定論／確率的）、L-system
- 進化的計算（第9章）: `nature/evolution`
  - 選択・交叉・突然変異・エリート保存の核、文字列進化、スマートロケット
  - 対話的選択は対象外（適応度は数式のみ）
- ニューラルネットワーク（第10章）: `nature/neural`
  - パーセプトロンの直線分類と、誤差逆伝播で XOR を学ぶ多層パーセプトロン
  - ml5.js の既存モデルとカメラ入力は対象外
- 神経進化（第11章）: `nature/neuroevolution`
  - 第9章の遺伝的アルゴリズムで第10章のネットワークの重みを進化させる
  - Flappy風の鳥の群れと、目標を感知する操舵エージェント
  - NEATのトポロジー進化は対象外（形状は固定、重みのみ進化）
- フレーム書き出し: `nature/export`（9シーン、60fps相当）
- 表示: `viewer/index.html`（Canvas、シーン切り替え、クリックで一時停止／再開）

## 見る

`viewer/index.html` をブラウザで開くだけです。
`viewer/frames-*.js` は生成済みのものを同梱しています（シーンごとに分割）。

## テスト

```sh
./run-tests.sh
```

Factor 0.102 を想定しています。場所が違う場合は
`FACTOR=/path/to/factor ./run-tests.sh` のように指定してください。

## フレームデータの再生成

```sh
./generate.sh
```

`viewer/frames-*.js` が書き直されます。種やフレーム数は
`nature/export/export.factor` の定数で変えられます。

`viewer/variants/` には、スライダーで切り替えるための
パラメーター変種（凝集の重み5段階・重力の倍率3段階）が
入っています。同じ種・初期条件で Factor が事前計算したもので、
一覧は `viewer/variants/manifest.json` です。

## 構成

| パス | 内容 |
|---|---|
| `nature/random/random.factor` | 乱数・正規分布・パーリンノイズ・ウォーカー |
| `nature/vec/vec.factor` | 2次元ベクトル |
| `nature/oscillation/oscillation.factor` | 単振動・波・振り子・ばね |
| `nature/sim/sim.factor` | 粒子・boids・世界の一歩 |
| `nature/verlet/verlet.factor` | Verlet 質点・距離拘束・円衝突・デモ物体 |
| `nature/cellular/cellular.factor` | 基本CA・ライフゲーム・確率的変種・16進書き出し |
| `nature/fractal/fractal.factor` | 再帰・カントール集合・コッホ・樹木・L-system |
| `nature/evolution/evolution.factor` | 遺伝的アルゴリズム・文字列進化・スマートロケット |
| `nature/neural/neural.factor` | パーセプトロン・多層パーセプトロン（誤差逆伝播） |
| `nature/neuroevolution/neuroevolution.factor` | 鳥の群れ・操舵エージェントの神経進化 |
| `nature/export/export.factor` | フレームデータを JS へ書き出す |
| `viewer/index.html` | Canvas 表示 |
| `viewer/frames-*.js` | 生成済みフレームデータ（シーンごとに分割） |
| `viewer/variants/` | パラメーター変種データと `manifest.json` |

## ライセンスと出典

MIT License（`LICENSE`）。

本リポジトリは Daniel Shiffman『The Nature of Code』で扱われる
振る舞いを題材にした独自実装です。書籍本文や p5.js のサンプルコードを
収録・翻訳したものではなく、公式プロジェクトでもありません。
