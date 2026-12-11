#!/bin/bash
# No donor build scripts. Only the lock is needed by Hex 2.6.0.
set -eu
mkdir -p hex/hostaudit
cd hex/hostaudit
curl -fsSL --max-time 30 https://raw.githubusercontent.com/mishka-group/mishka_cms/c05aa55504db34bcec9f16f1a097711a073bdf36/mix.lock -o mix.lock
echo 'b887a53166a1cfbca8d47e73ce8b568ca603d3a831bd0129bb93b574cddf6914  mix.lock' | sha256sum -c -
cat > mix.exs <<'MIX'
defmodule HostAudit.MixProject do
  use Mix.Project
  def project, do: [app: :host_audit, version: "0.1.0", deps: []]
end
MIX
mise exec -- mix hex.audit
