#!/usr/bin/env bash
set -euo pipefail

# Get Grafana pod
GRAFANA_POD=$(kubectl get pod -n monitoring -l app.kubernetes.io/name=grafana -o jsonpath='{.items[0].metadata.name}')
GRAFANA_URL="http://localhost:3000"
GRAFANA_USER="admin"
GRAFANA_PASSWORD="admin"

echo "Waiting for Grafana to be ready..."
sleep 5

echo "Importing custom dashboards..."

# Get current directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DASHBOARDS_DIR="$SCRIPT_DIR/dashboards"

# Import each dashboard
for dashboard_file in "$DASHBOARDS_DIR"/*.json; do
  if [ -f "$dashboard_file" ]; then
    dashboard_name=$(basename "$dashboard_file" .json)
    echo "Importing dashboard: $dashboard_name"

    # Add dashboard wrapper
    dashboard_json=$(jq '.dashboard.id = null | .dashboard.uid = null | .overwrite = true | {dashboard, overwrite}' "$dashboard_file")

    # Import via API
    curl -s -X POST \
      -H "Content-Type: application/json" \
      -d "$dashboard_json" \
      -u "$GRAFANA_USER:$GRAFANA_PASSWORD" \
      "$GRAFANA_URL/api/dashboards/db" > /dev/null

    echo "✓ $dashboard_name imported"
  fi
done

echo ""
echo "✅ All dashboards imported successfully!"
echo "Access Grafana at: http://localhost:3000"
