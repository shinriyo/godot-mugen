#!/usr/bin/env bash
# Godot プロジェクトを CLI で実行し、終了コードと標準出力を表示する
set -e
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"

# Godot 実行ファイルを探す（優先順）
find_godot() {
  if [ -n "$GODOT" ] && [ -x "$GODOT" ]; then
    echo "$GODOT"
    return
  fi
  if command -v godot 2>/dev/null; then return; fi
  if command -v godot4 2>/dev/null; then return; fi
  # macOS アプリ
  if [ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]; then
    echo "/Applications/Godot.app/Contents/MacOS/Godot"
    return
  fi
  if [ -x "/Applications/Godot_mono.app/Contents/MacOS/Godot" ]; then
    echo "/Applications/Godot_mono.app/Contents/MacOS/Godot"
    return
  fi
  echo ""
}

GODOT_EXE=$(find_godot)
if [ -z "$GODOT_EXE" ]; then
  echo "Error: Godot が見つかりません。PATH に追加するか、GODOT でパスを指定してください。"
  echo "例: export GODOT=/Applications/Godot.app/Contents/MacOS/Godot"
  exit 1
fi

# --headless: ウィンドウなし（CI/テスト向け）
# --quit: 1 フレーム後に終了（起動チェック向け）
# BUILD_LOG=build.log でログをファイルに保存（エラー確認用）
# 通常実行する場合は HEADLESS=0 を渡す
if [ "${HEADLESS:-1}" = "1" ]; then
  echo ">>> Headless 実行 (--headless --quit)、終了コードを確認します..."
  # Use project-local user dir so log file write does not crash (macOS headless)
  GODOT_USER_HOME="${PROJECT_DIR}/.godot_user_home"
  mkdir -p "${GODOT_USER_HOME}/Library/Application Support/Godot/app_userdata/Mugen/logs"
  export HOME="${GODOT_USER_HOME}"
  set +e
  if [ -n "${BUILD_LOG}" ]; then
    "$GODOT_EXE" --path "$PROJECT_DIR" --headless --quit 2>&1 | tee "$BUILD_LOG"
    EXIT=${PIPESTATUS[0]}
  else
    "$GODOT_EXE" --path "$PROJECT_DIR" --headless --quit 2>&1
    EXIT=$?
  fi
  set -e
else
  echo ">>> 通常実行..."
  # エラー・スタックトレースをプロジェクト内に保存（未指定時は logs/godot_output.log）
  # エラー発生後「エラー出た」と伝えてもらえば、このファイルを読んで原因を特定できる
  if [ -z "${BUILD_LOG}" ]; then
    mkdir -p "$PROJECT_DIR/logs"
    BUILD_LOG="$PROJECT_DIR/logs/godot_output.log"
  fi
  set +e
  "$GODOT_EXE" --path "$PROJECT_DIR" 2>&1 | tee "$BUILD_LOG"
  EXIT=${PIPESTATUS[0]}
  set -e
fi

echo ""
echo ">>> 終了コード: $EXIT"
exit $EXIT
