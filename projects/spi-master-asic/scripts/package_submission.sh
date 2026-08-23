#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PARENT="$(dirname "$PROJECT_ROOT")"
NAME="$(basename "$PROJECT_ROOT")"
ARCHIVE="$PARENT/${NAME}_source_only.zip"

bash "$SCRIPT_DIR/quality_check.sh"
rm -f "$ARCHIVE"

cd "$PARENT"
zip -r "$ARCHIVE" "$NAME" \
    -x "$NAME/Lib/db/*" \
       "$NAME/Lib/ndm/*" \
       "$NAME/Lib/gds/*" \
       "$NAME/Lib/verilog/*" \
       "$NAME/Lib/tech/milkyway/*" \
       "$NAME/Lib/tech/star_rcxt/*" \
       "$NAME/Lib/tech/icv_drc/*" \
       "$NAME/syn/work/*" \
       "$NAME/PnR/work/*" \
       "$NAME/Sim/Post_Syn/build/*" \
       "$NAME/Sim/Post_Syn/build_sdf/*" \
       "$NAME/Sim/Post_PnR/build/*" \
       "$NAME/*.zip"

echo "Created: $ARCHIVE"
