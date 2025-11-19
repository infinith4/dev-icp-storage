#!/bin/bash

# Internet Computer ファイルアップロードバッチスクリプト

set -e

# 色の定義
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 使用方法を表示
usage() {
    echo "使用方法: $0 <ファイルパス> [オプション]"
    echo ""
    echo "オプション:"
    echo "  -n, --name <名前>        アップロードするファイル名 (デフォルト: 元のファイル名)"
    echo "  -t, --type <MIME>        Content-Type (デフォルト: application/octet-stream)"
    echo "  -c, --canister <ID>      Canister ID (デフォルト: file_storage)"
    echo "  -h, --help               このヘルプを表示"
    echo ""
    echo "例:"
    echo "  $0 ./document.pdf"
    echo "  $0 ./image.png -n \"my-image.png\" -t \"image/png\""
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

echo -e "${YELLOW}ファイルアップロード中...${NC}"
echo "ファイル: $FILE_PATH"
echo "名前: $FILE_NAME"
echo "Content-Type: $CONTENT_TYPE"
echo ""

# ファイルを16進数に変換
FILE_HEX=$(hexdump -v -e '/1 "%02x"' "$FILE_PATH")

# ファイルをアップロード
FILE_ID=$(dfx canister call $CANISTER_NAME uploadFile "(\"$FILE_NAME\", \"$CONTENT_TYPE\", blob \"$FILE_HEX\")" | grep -oP '\d+')

if [ -z "$FILE_ID" ]; then
    echo -e "${RED}エラー: アップロードに失敗しました${NC}"
    exit 1
fi

echo -e "${GREEN}✓ アップロード成功!${NC}"
echo "File ID: $FILE_ID"
echo ""
echo "ファイル情報を確認:"
echo "  dfx canister call $CANISTER_NAME getFileMetadata \"($FILE_ID)\""
echo ""
echo "ファイルをダウンロード:"
echo "  dfx canister call $CANISTER_NAME downloadFile \"($FILE_ID)\""
