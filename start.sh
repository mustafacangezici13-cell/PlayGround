#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "$0")" && pwd)}"
export PROJECT_DIR
cd "$PROJECT_DIR"
: "${OPENCODE_WEB_DIR:?OPENCODE_WEB_DIR must point to worker metadata storage}"
PORT="${PORT:-3000}"
export PORT

/usr/bin/time -p mkdir -p "$OPENCODE_WEB_DIR" "$PROJECT_DIR/dist"
/usr/bin/time -p npm ci --no-audit --no-fund
/usr/bin/time -p npm run build
/usr/bin/time -p node -e 'const fs=require("node:fs"); const path=require("node:path"); const data={project:path.resolve(process.env.PROJECT_DIR),directory:path.resolve(process.env.PROJECT_DIR,"dist")}; fs.writeFileSync(path.join(process.env.OPENCODE_WEB_DIR,"deployment-output.json"),JSON.stringify(data));' 
/usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$PROJECT_DIR/dist"
