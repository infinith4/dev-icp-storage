#!/bin/bash

# Internet Computer ファイルダウンロードバッチスクリプト

set -e

# 色の定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 使用方法を表示
usage() {
    echo "使用方法: $0 <ファイルID> [オプション]"
    echo ""
    echo "オプション:"
    echo "  -o, --output <パス>      出力ファイルパス (デフォルト: 元のファイル名)"
    echo "  -c, --canister <ID>      Canister ID (デフォルト: file_storage)"
    echo "  -h, --help               このヘルプを表示"
    echo ""
    echo "例:"
    echo "  $0 0"
    echo "  $0 0 -o downloaded.pdf"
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

# ファイル名を抽出
FILE_NAME=$(echo "$METADATA" | grep -oP 'name = "\K[^"]+')

# 出力パスのデフォルト値設定
if [ -z "$OUTPUT_PATH" ]; then
    OUTPUT_PATH="$FILE_NAME"
fi

echo "ファイル名: $FILE_NAME"
echo "出力先: $OUTPUT_PATH"
echo ""

echo -e "${YELLOW}ファイルをダウンロード中...${NC}"

# ファイルをダウンロード
BLOB_DATA=$(dfx canister call $CANISTER_NAME downloadFile "($FILE_ID)")

# blobデータから16進数を抽出
HEX_DATA=$(echo "$BLOB_DATA" | grep -oP 'blob "\K[^"]+')

if [ -z "$HEX_DATA" ]; then
    echo -e "${RED}エラー: ダウンロードに失敗しました${NC}"
    exit 1
fi

# 16進数をバイナリに変換して保存
python3 -c "import sys; sys.stdout.buffer.write(bytes.fromhex('$HEX_DATA'))" > "$OUTPUT_PATH"

echo -e "${GREEN}✓ ダウンロード成功!${NC}"
echo "保存先: $OUTPUT_PATH"

# ファイルサイズを表示
FILE_SIZE=$(stat -f%z "$OUTPUT_PATH" 2>/dev/null || stat -c%s "$OUTPUT_PATH" 2>/dev/null)
echo "ファイルサイズ: $FILE_SIZE バイト"
