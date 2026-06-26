#!/usr/bin/env bash
# Install the crossplane-managed k9s plugin into your k9s plugins directory.
# Requires k9s >= v0.40.9 (ad-hoc plugin dirs). Restart k9s afterwards.
set -euo pipefail

# Resolve the k9s config dir the same way k9s does (adrg/xdg defaults).
if [[ -n "${XDG_CONFIG_HOME:-}" ]]; then
  cfg="$XDG_CONFIG_HOME/k9s"
elif [[ "$(uname -s)" == "Darwin" ]]; then
  cfg="$HOME/Library/Application Support/k9s"
else
  cfg="$HOME/.config/k9s"
fi

src="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/plugins/crossplane.yaml"
dest_dir="$cfg/plugins"
dest="$dest_dir/crossplane.yaml"

mkdir -p "$dest_dir"
cp "$src" "$dest"

echo "Installed: $dest"
echo "Restart k9s, then press Shift-M in any view (on a Crossplane cluster)."
echo "Tip: run 'k9s info' to confirm your Plugins path."
