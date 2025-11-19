#!/bin/bash

# Internet Computer チャンク分割ファイルアップロードスクリプト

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
    echo "使用方法: $0 <ファイルパス> [オプション]"
    echo ""
    echo "オプション:"
    echo "  -n, --name <名前>        アップロードするファイル名 (デフォルト: 元のファイル名)"
    echo "  -t, --type <MIME>        Content-Type (デフォルト: application/octet-stream)"
    echo "  -c, --canister <ID>      Canister ID (デフォルト: file_storage)"
    echo "  -s, --chunk-size <SIZE>  チャンクサイズ (バイト, デフォルト: 10000)"
    echo "  -j, --jobs <NUM>         並列実行数 (デフォルト: 10)"
    echo "  -h, --help               このヘルプを表示"
    echo ""
    echo "例:"
    echo "  $0 ./video.mp4"
    echo "  $0 ./large-file.zip -s 1000000"
    exit 1
}

# 引数のチェック
if [ $# -eq 0 ]; then
    usage
fi

FILE_PATH=""
FILE_NAME=""
CONTENT_TYPE="application/octet-stream"
CANISTER_NAME="file_storage"

# 引数のパース
while [[ $# -gt 0 ]]; do
    case $1 in
        -n|--name)
            FILE_NAME="$2"
            shift 2
            ;;
        -t|--type)
            CONTENT_TYPE="$2"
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
            if [ -z "$FILE_PATH" ]; then
                FILE_PATH="$1"
            else
                echo -e "${RED}エラー: 不明な引数: $1${NC}"
                usage
            fi
            shift
            ;;
    esac
done

# ファイルの存在確認
if [ ! -f "$FILE_PATH" ]; then
    echo -e "${RED}エラー: ファイルが見つかりません: $FILE_PATH${NC}"
    exit 1
fi

# ファイル名のデフォルト値設定
if [ -z "$FILE_NAME" ]; then
    FILE_NAME=$(basename "$FILE_PATH")
fi

# ファイルサイズを取得
FILE_SIZE=$(stat -f%z "$FILE_PATH" 2>/dev/null || stat -c%s "$FILE_PATH" 2>/dev/null)

echo -e "${YELLOW}チャンク分割アップロード開始${NC}"
echo "ファイル: $FILE_PATH"
echo "名前: $FILE_NAME"
echo "サイズ: $FILE_SIZE バイト"
echo "Content-Type: $CONTENT_TYPE"
echo "チャンクサイズ: $CHUNK_SIZE バイト"
echo ""

# チャンク数を計算
CHUNK_COUNT=$(( ($FILE_SIZE + $CHUNK_SIZE - 1) / $CHUNK_SIZE ))
echo "総チャンク数: $CHUNK_COUNT"
echo ""

# アップロードセッション開始
echo -e "${BLUE}アップロードセッションを開始中...${NC}"
SESSION_ID=$(dfx canister call $CANISTER_NAME startUpload "(\"$FILE_NAME\", \"$CONTENT_TYPE\", $CHUNK_COUNT)" | grep -oP '\d+')

if [ -z "$SESSION_ID" ]; then
    echo -e "${RED}エラー: セッション開始に失敗しました${NC}"
    exit 1
fi

echo "セッションID: $SESSION_ID"
echo ""

# 各チャンクをアップロード（並列実行）
upload_chunk() {
    local CHUNK_NUM=$1
    local SESSION_ID=$2
    local FILE_PATH=$3
    local CHUNK_SIZE=$4
    local CANISTER_NAME=$5

    # チャンクデータを抽出して16進数に変換
    CHUNK_HEX=$(dd if="$FILE_PATH" bs=$CHUNK_SIZE skip=$((CHUNK_NUM - 1)) count=1 2>/dev/null | hexdump -v -e '/1 "%02x"')

    # チャンクインデックス (0-based)
    CHUNK_INDEX=$((CHUNK_NUM - 1))

    # チャンクをアップロード
    RESULT=$(dfx canister call $CANISTER_NAME uploadChunk "($SESSION_ID, $CHUNK_INDEX, blob \"$CHUNK_HEX\")" 2>&1)

    if echo "$RESULT" | grep -q "false\|Error"; then
        echo -e "${RED}エラー: チャンク $CHUNK_NUM のアップロードに失敗しました${NC}"
        echo "$RESULT"
        return 1
    fi
    return 0
}

export -f upload_chunk
export RED GREEN YELLOW BLUE NC

CHUNK_NUM=0
FAILED=0

echo -e "${BLUE}並列アップロード開始 (並列数: $PARALLEL_JOBS)${NC}"

for ((CHUNK_NUM=1; CHUNK_NUM<=CHUNK_COUNT; CHUNK_NUM++)); do
    # 進捗表示 (100チャンクごと、または最初と最後)
    if [ $((CHUNK_NUM % 100)) -eq 0 ] || [ $CHUNK_NUM -eq 1 ] || [ $CHUNK_NUM -eq $CHUNK_COUNT ]; then
        PERCENT=$((CHUNK_NUM * 100 / CHUNK_COUNT))
        UPLOADED_MB=$((CHUNK_NUM * CHUNK_SIZE / 1024 / 1024))
        TOTAL_MB=$((FILE_SIZE / 1024 / 1024))
        echo -e "${BLUE}チャンク $CHUNK_NUM/$CHUNK_COUNT ($PERCENT%) - ${UPLOADED_MB}MB/${TOTAL_MB}MB${NC}"
    fi

    # 並列実行数を制限
    while [ $(jobs -r | wc -l) -ge $PARALLEL_JOBS ]; do
        sleep 0.1
    done

    # バックグラウンドでアップロード
    upload_chunk $CHUNK_NUM $SESSION_ID "$FILE_PATH" $CHUNK_SIZE $CANISTER_NAME &
done

# すべてのバックグラウンドジョブが完了するのを待つ
echo -e "${BLUE}すべてのチャンクのアップロード完了を待機中...${NC}"
wait

# エラーチェック
if [ $? -ne 0 ]; then
    echo -e "${RED}一部のチャンクのアップロードに失敗しました${NC}"
    dfx canister call $CANISTER_NAME cancelUpload "($SESSION_ID)" > /dev/null 2>&1
    exit 1
fi

echo ""
echo -e "${BLUE}アップロードを完了中...${NC}"

# アップロード完了
FILE_ID=$(dfx canister call $CANISTER_NAME finishUpload "($SESSION_ID)" | grep -oP '\d+')

if [ -z "$FILE_ID" ]; then
    echo -e "${RED}エラー: アップロードの完了に失敗しました${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}✓ アップロード成功!${NC}"
echo "File ID: $FILE_ID"
echo ""
echo "ファイル情報を確認:"
echo "  dfx canister call $CANISTER_NAME getFileMetadata \"($FILE_ID)\""
echo ""
echo "ファイルをダウンロード:"
echo "  ./download.sh $FILE_ID"
