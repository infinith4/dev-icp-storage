#!/bin/bash

# Internet Computer チャンク分割ダウンロードスクリプト

set -e

# 色の定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# チャンクサイズ (10KB - コマンドライン引数の制限を考慮)
CHUNK_SIZE=10000

# 並列実行数
PARALLEL_JOBS=10

# 使用方法を表示
usage() {
    echo "使用方法: $0 <ファイルID> [オプション]"
    echo ""
    echo "オプション:"
    echo "  -o, --output <パス>      出力ファイルパス (デフォルト: 元のファイル名)"
    echo "  -c, --canister <ID>      Canister ID (デフォルト: file_storage)"
    echo "  -s, --chunk-size <SIZE>  チャンクサイズ (バイト, デフォルト: 10000)"
    echo "  -j, --jobs <NUM>         並列実行数 (デフォルト: 10)"
    echo "  -h, --help               このヘルプを表示"
    echo ""
    echo "例:"
    echo "  $0 0"
    echo "  $0 0 -o downloaded.mp4"
    exit 1
}

# 引数のチェック
if [ $# -eq 0 ]; then
    usage
fi

FILE_ID=""
OUTPUT_PATH=""
CANISTER_NAME="file_storage"

# 引数のパース
while [[ $# -gt 0 ]]; do
    case $1 in
        -o|--output)
            OUTPUT_PATH="$2"
            shift 2
            ;;
        -c|--canister)
            CANISTER_NAME="$2"
            shift 2
            ;;
        -s|--chunk-size)
            CHUNK_SIZE="$2"
            shift 2
            ;;
        -j|--jobs)
            PARALLEL_JOBS="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            if [ -z "$FILE_ID" ]; then
                FILE_ID="$1"
            else
                echo -e "${RED}エラー: 不明な引数: $1${NC}"
                usage
            fi
            shift
            ;;
    esac
done

# ファイルIDのチェック
if [ -z "$FILE_ID" ]; then
    echo -e "${RED}エラー: ファイルIDが指定されていません${NC}"
    usage
fi

echo -e "${YELLOW}ファイル情報を取得中...${NC}"

# メタデータを取得
METADATA=$(dfx canister call $CANISTER_NAME getFileMetadata "($FILE_ID)")

if echo "$METADATA" | grep -q "null"; then
    echo -e "${RED}エラー: ファイルID $FILE_ID が見つかりません${NC}"
    exit 1
fi

# ファイル名とサイズを抽出
FILE_NAME=$(echo "$METADATA" | grep -oP 'name = "\K[^"]+')
FILE_SIZE=$(echo "$METADATA" | grep -oP 'size = \K[0-9_]+' | tr -d '_')

# downloadsフォルダを作成
DOWNLOAD_DIR="downloads"
mkdir -p "$DOWNLOAD_DIR"

# 出力パスのデフォルト値設定
if [ -z "$OUTPUT_PATH" ]; then
    OUTPUT_PATH="$DOWNLOAD_DIR/$FILE_NAME"
fi

echo "ファイル名: $FILE_NAME"
echo "ファイルサイズ: $FILE_SIZE バイト ($((FILE_SIZE / 1024 / 1024)) MB)"
echo "出力先: $OUTPUT_PATH"
echo "チャンクサイズ: $CHUNK_SIZE バイト"
echo ""

# チャンク数を計算
CHUNK_COUNT=$(( ($FILE_SIZE + $CHUNK_SIZE - 1) / $CHUNK_SIZE ))
echo "総チャンク数: $CHUNK_COUNT"
echo ""

# 一時ディレクトリを作成
TEMP_DIR=$(mktemp -d)
echo -e "${YELLOW}一時ディレクトリ: $TEMP_DIR${NC}"
# trap "rm -rf $TEMP_DIR" EXIT

# 出力ファイルを初期化
> "$OUTPUT_PATH"

# チャンクダウンロード関数
download_chunk() {
    local CHUNK_INDEX=$1
    local FILE_ID=$2
    local CHUNK_SIZE=$3
    local CANISTER_NAME=$4
    local TEMP_DIR=$5

    # チャンクをダウンロード
    BLOB_DATA=$(dfx canister call $CANISTER_NAME downloadChunk "($FILE_ID, $CHUNK_INDEX, $CHUNK_SIZE)" 2>&1)

    # blobデータから16進数を抽出
    HEX_DATA=$(echo "$BLOB_DATA" | grep -oP 'blob "\K[^"]+')

    if [ -z "$HEX_DATA" ]; then
        echo -e "${RED}エラー: チャンク $CHUNK_INDEX のダウンロードに失敗しました${NC}"
        return 1
    fi

    # 16進数をバイナリに変換して一時ファイルに保存
    TEMP_CHUNK="$TEMP_DIR/chunk_$(printf "%06d" $CHUNK_INDEX)"
    TEMP_HEX=$(mktemp)
    echo -n "$HEX_DATA" > "$TEMP_HEX"
    python3 -c "
import sys
with open('$TEMP_HEX', 'r') as f:
    hex_str = f.read()
    with open('$TEMP_CHUNK', 'wb') as out:
        out.write(bytes.fromhex(hex_str))
" 2>/dev/null
    rm -f "$TEMP_HEX"
    return 0
}

export -f download_chunk
export RED GREEN YELLOW BLUE NC

echo -e "${BLUE}並列ダウンロード開始 (並列数: $PARALLEL_JOBS)${NC}"

# 各チャンクを並列ダウンロード
for ((CHUNK_INDEX=0; CHUNK_INDEX<CHUNK_COUNT; CHUNK_INDEX++)); do
    # 進捗表示（100チャンクごと、または最初と最後）
    if [ $((CHUNK_INDEX % 100)) -eq 0 ] || [ $CHUNK_INDEX -eq 0 ] || [ $CHUNK_INDEX -eq $((CHUNK_COUNT - 1)) ]; then
        PERCENT=$(((CHUNK_INDEX + 1) * 100 / CHUNK_COUNT))
        DOWNLOADED_MB=$(((CHUNK_INDEX + 1) * CHUNK_SIZE / 1024 / 1024))
        TOTAL_MB=$((FILE_SIZE / 1024 / 1024))
        echo -e "${BLUE}チャンク $((CHUNK_INDEX + 1))/$CHUNK_COUNT をダウンロード中... ($PERCENT%) - ${DOWNLOADED_MB}MB/${TOTAL_MB}MB${NC}"
    fi

    # 並列実行数を制限
    while [ $(jobs -r | wc -l) -ge $PARALLEL_JOBS ]; do
        sleep 0.1
    done

    # バックグラウンドでダウンロード
    download_chunk $CHUNK_INDEX $FILE_ID $CHUNK_SIZE $CANISTER_NAME "$TEMP_DIR" &
done

# すべてのバックグラウンドジョブが完了するのを待つ
echo -e "${BLUE}すべてのチャンクのダウンロード完了を待機中...${NC}"
wait

# チャンクを結合
echo -e "${BLUE}チャンクを結合中...${NC}"
for ((CHUNK_INDEX=0; CHUNK_INDEX<CHUNK_COUNT; CHUNK_INDEX++)); do
    TEMP_CHUNK="$TEMP_DIR/chunk_$(printf "%06d" $CHUNK_INDEX)"
    if [ ! -f "$TEMP_CHUNK" ]; then
        echo -e "${RED}エラー: チャンク $CHUNK_INDEX が見つかりません${NC}"
        rm -f "$OUTPUT_PATH"
        exit 1
    fi
    cat "$TEMP_CHUNK" >> "$OUTPUT_PATH"
done

echo ""
echo -e "${GREEN}✓ ダウンロード成功!${NC}"
echo "保存先: $OUTPUT_PATH"

# ファイルサイズを確認
DOWNLOADED_SIZE=$(stat -f%z "$OUTPUT_PATH" 2>/dev/null || stat -c%s "$OUTPUT_PATH" 2>/dev/null)
echo "ダウンロードサイズ: $DOWNLOADED_SIZE バイト"

if [ "$DOWNLOADED_SIZE" -eq "$FILE_SIZE" ]; then
    echo -e "${GREEN}✓ ファイルサイズが一致しました${NC}"
else
    echo -e "${YELLOW}警告: ファイルサイズが一致しません (期待: $FILE_SIZE, 実際: $DOWNLOADED_SIZE)${NC}"
fi
