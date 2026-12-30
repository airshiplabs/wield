#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
unset WIELD_TAKE_DESKTOP WIELD_TEST_HOOKS WIELD_PACKAGE_TEST_DIR WIELD_ARCHS WIELD_MCP_TOKEN WIELD_MCP_TOKEN_FILE
exec python3 scripts/verify/bench.py "$@"
