# Dependency and licence inventory

Hex package declarations, including transitive and test packages. See the committed lock for checksums and constraints. The separately vendored Builder file and its Apache-2.0 licence are in [assets/vendor](../assets/vendor/README.md). No donor NOTICE shipped with that package. Gervaz and LazyHTML are test dependencies. The build uses esbuild 0.27.3 and Tailwind CSS 4.2.1 (MIT). Browser proof used globally installed Puppeteer Core 24.43.1 (Apache-2.0) and local Chrome 158. PostgreSQL 18.6 uses the PostgreSQL licence. Elixir uses Apache-2.0 and Erlang/OTP uses Apache-2.0. No third-party binaries are redistributed here.

Hex package|Version|Declared licences
---|---|---
|[ash](https://hex.pm/packages/ash/3.41.0)|3.41.0|MIT|
|[ash_phoenix](https://hex.pm/packages/ash_phoenix/2.3.26)|2.3.26|MIT|
|[ash_postgres](https://hex.pm/packages/ash_postgres/2.16.0)|2.16.0|MIT|
|[ash_sql](https://hex.pm/packages/ash_sql/0.9.2)|0.9.2|MIT|
|[ash_state_machine](https://hex.pm/packages/ash_state_machine/0.3.1)|0.3.1|MIT|
|[bandit](https://hex.pm/packages/bandit/1.16.0)|1.16.0|MIT|
|[cc_precompiler](https://hex.pm/packages/cc_precompiler/0.1.11)|0.1.11|Apache-2.0|
|[crux](https://hex.pm/packages/crux/0.1.5)|0.1.5|MIT|
|[db_connection](https://hex.pm/packages/db_connection/2.10.3)|2.10.3|Apache-2.0|
|[decimal](https://hex.pm/packages/decimal/3.2.1)|3.2.1|Apache-2.0|
|[ecto](https://hex.pm/packages/ecto/3.15.0)|3.15.0|Apache-2.0|
|[ecto_sql](https://hex.pm/packages/ecto_sql/3.15.0)|3.15.0|Apache-2.0|
|[elixir_make](https://hex.pm/packages/elixir_make/0.10.1)|0.10.1|Apache-2.0|
|[esbuild](https://hex.pm/packages/esbuild/0.10.1)|0.10.1|MIT|
|[ets](https://hex.pm/packages/ets/0.9.0)|0.9.0|MIT|
|[expo](https://hex.pm/packages/expo/1.1.1)|1.1.1|Apache-2.0|
|[fine](https://hex.pm/packages/fine/0.2.0)|0.2.0|Apache-2.0|
|[gettext](https://hex.pm/packages/gettext/1.1.0)|1.1.0|Apache-2.0|
|[hpax](https://hex.pm/packages/hpax/1.1.1)|1.1.1|Apache-2.0|
|[html_sanitize_ex](https://hex.pm/packages/html_sanitize_ex/1.5.6)|1.5.6|MIT|
|[iterex](https://hex.pm/packages/iterex/0.1.2)|0.1.2|MIT|
|[jason](https://hex.pm/packages/jason/1.4.5)|1.4.5|Apache-2.0|
|[lazy_html](https://hex.pm/packages/lazy_html/0.1.16)|0.1.16|Apache-2.0|
|[mime](https://hex.pm/packages/mime/2.0.7)|2.0.7|Apache-2.0|
|[mishka_gervaz](https://hex.pm/packages/mishka_gervaz/0.0.14)|0.0.14|Apache-2.0|
|[mochiweb](https://hex.pm/packages/mochiweb/3.6.1)|3.6.1|MIT|
|[multigraph](https://hex.pm/packages/multigraph/0.16.1-mg.5)|0.16.1-mg.5|MIT|
|[phoenix](https://hex.pm/packages/phoenix/1.8.18)|1.8.18|MIT|
|[phoenix_ecto](https://hex.pm/packages/phoenix_ecto/4.7.1)|4.7.1|MIT|
|[phoenix_html](https://hex.pm/packages/phoenix_html/4.4.0)|4.4.0|MIT|
|[phoenix_live_view](https://hex.pm/packages/phoenix_live_view/1.2.16)|1.2.16|MIT|
|[phoenix_pubsub](https://hex.pm/packages/phoenix_pubsub/2.4.1)|2.4.1|MIT|
|[phoenix_template](https://hex.pm/packages/phoenix_template/1.1.0)|1.1.0|MIT|
|[picosat_elixir](https://hex.pm/packages/picosat_elixir/0.2.3)|0.2.3|Apache-2.0|
|[plug](https://hex.pm/packages/plug/1.20.5)|1.20.5|Apache-2.0|
|[plug_crypto](https://hex.pm/packages/plug_crypto/2.2.1)|2.2.1|Apache-2.0|
|[postgrex](https://hex.pm/packages/postgrex/0.23.0)|0.23.0|Apache-2.0|
|[reactor](https://hex.pm/packages/reactor/1.0.8)|1.0.8|MIT|
|[spark](https://hex.pm/packages/spark/2.7.12)|2.7.12|MIT|
|[splode](https://hex.pm/packages/splode/0.3.3)|0.3.3|MIT|
|[stream_data](https://hex.pm/packages/stream_data/1.4.0)|1.4.0|Apache-2.0|
|[tailwind](https://hex.pm/packages/tailwind/0.5.2)|0.5.2|MIT|
|[telemetry](https://hex.pm/packages/telemetry/1.4.3)|1.4.3|Apache-2.0|
|[thousand_island](https://hex.pm/packages/thousand_island/1.6.0)|1.6.0|MIT|
|[websock](https://hex.pm/packages/websock/0.5.4)|0.5.4|MIT|
|[websock_adapter](https://hex.pm/packages/websock_adapter/0.7.2)|0.7.2|MIT|
|[yamerl](https://hex.pm/packages/yamerl/0.10.0)|0.10.0|BSD 2-Clause|
|[yaml_elixir](https://hex.pm/packages/yaml_elixir/2.13.0)|2.13.0|MIT|
|[ymlr](https://hex.pm/packages/ymlr/5.1.6)|5.1.6|MIT|

## Verification tools

The original browser evidence used Puppeteer Core 24.43.1. A fresh resolution of that toolchain reported high-severity advisories. CI uses Puppeteer Core 26.1.0 (Apache-2.0) with a [separate test-only lock](../scripts/browser/package-lock.json) and the Chrome installation on the runner. No browser or npm code ships in the Phoenix application. The lock lists the individual package licences. OTP supplies Dialyzer.
