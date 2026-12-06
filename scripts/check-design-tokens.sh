#!/usr/bin/env bash
# 画面のコードに、色・文字・余白・角丸の直書きが残っていないかを調べる。
# ルールは CONTRIBUTING.md の「デザインシステムの使い方」を参照。
#
# 使い方:
#   scripts/check-design-tokens.sh            # 一覧を出す（見つかっても成功で終わる）
#   scripts/check-design-tokens.sh --strict   # 1件でも見つかったら失敗で終わる
#   scripts/check-design-tokens.sh Pre14/Views/HomeView.swift   # ファイルを指定する
#
# どうしても直書きが必要な行は、行末に `// design-ok: 理由` と書くと数えない。
set -eo pipefail

cd "$(dirname "$0")/.."

strict=0
targets=()
for arg in "$@"; do
  case "$arg" in
    --strict) strict=1 ;;
    *) targets+=("$arg") ;;
  esac
done

# 調べる場所。DesignSystem はトークンを定義する側なので除く。
if [ ${#targets[@]} -eq 0 ]; then
  while IFS= read -r f; do targets+=("$f"); done < <(
    find Pre14 -name '*.swift' -not -path 'Pre14/DesignSystem/*' | sort
  )
fi

# 名前と、見つける正規表現（grep -E）と、代わりに使うもの
rules=(
  "色の値|Color\(hex:|Color\(red:|UIColor\(red:|#[0-9A-Fa-f]{6}\b|.base / .accent などの名前つきの色（AppColors.swift）"
  "Theme.swift の古い色|\.app(Base|Text|TextSub|Accent|AccentPressed|OnAccent|Glass|GlassStroke|GlassStrong|Danger|Deep|GlowCyan|GlowCoral|GlowMilk)\b|.base / .textMain / .accent など"
  "決まった色の名前|Color\.(white|black|gray|red|blue|green|yellow|orange|pink|purple)\b|.milk / .onPhoto / .textMain など"
  "文字の大きさの直書き|\.font\(\.system\(size:|.textStyle(.body) など"
  "iOS標準の文字スタイル|\.font\(\.(largeTitle|title|title2|title3|headline|subheadline|body|callout|footnote|caption|caption2)\)|.textStyle(.headline) など"
  "余白の数字|(\.padding\((\.[a-zA-Z]+, *)?[1-9][0-9]*(\.[0-9]+)?\)|spacing: *[1-9][0-9]*(\.[0-9]+)?\b)|Spacing.s8 / Spacing.screen など"
  "角丸の数字|cornerRadius: *[1-9][0-9]*|Radius.card / Radius.photo など"
)

total=0
report=""
for rule in "${rules[@]}"; do
  name="${rule%%|*}"
  # grep -E の | と区切りの | がぶつからないよう、最初と最後の | だけで分ける
  hint="${rule##*|}"
  pattern="${rule#*|}"
  pattern="${pattern%|*}"
  hits=$(grep -HnE "$pattern" "${targets[@]}" 2>/dev/null | grep -vE 'design-ok|^[^:]+:[0-9]+:[[:space:]]*//' || true)
  if [ -n "$hits" ]; then
    count=$(printf '%s\n' "$hits" | wc -l | tr -d ' ')
    total=$((total + count))
    report+=$'\n'"## ${name}（${count}件）→ ${hint}"$'\n'
    report+="$(printf '%s\n' "$hits" | sed -E 's/^([^:]+):([0-9]+):[[:space:]]*/\1:\2  /')"$'\n'
  fi
done

if [ "$total" -eq 0 ]; then
  echo "直書きは見つかりませんでした。"
  exit 0
fi

echo "直書きが ${total} 件あります。DesignSystem の名前に置き換えてください（CONTRIBUTING.md「デザインシステムの使い方」）。"
printf '%s' "$report"

if [ "$strict" -eq 1 ]; then
  exit 1
fi
