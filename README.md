# react_on_rails + scout_apm: Instrumentation Issue

This repo reproduces two issues with how `react_on_rails` installs ScoutApm instrumentation, and demonstrates the fix.

The `react_on_rails` gem is included as a git submodule. You can switch between `master` (broken) and the fix branch to compare behavior.

## The Problem

`react_on_rails` ([edd6330](https://github.com/shakacode/react_on_rails/commit/edd6330)) added ScoutApm instrumentation to:

- `ReactOnRails::Helper` (`react_component`, `react_component_hash`)
- `ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript` (`exec_server_render_js`)

This instrumentation was installed at **gem load time** using `defined?(ScoutApm)` guards. This causes two problems:

1. **Gem ordering dependency** — If `scout_apm` appears **after** `react_on_rails` in the Gemfile, `ScoutApm` is not yet defined when `react_on_rails` loads, so instrumentation is silently skipped entirely.

2. **Noisy log output** — If `scout_apm` appears **before** `react_on_rails`, instrumentation is installed before ScoutApm has been initialized (via its `scout_apm.start` Railtie initializer). Since ScoutApm's logger isn't configured yet, it emits `INFO` messages to stdout during boot.

## The Fix

Move instrumentation into a Rails Engine initializer configured to run **after** `scout_apm.start`:

```ruby
# react_on_rails/lib/react_on_rails/engine.rb
initializer "react_on_rails.scout_apm_instrumentation", after: "scout_apm.start" do
  next unless defined?(ScoutApm)
  # ... install instrumentation ...
end
```

This ensures:

- Instrumentation works regardless of gem ordering in the Gemfile
- No noisy log output, since ScoutApm is fully initialized before instrumentation runs
- Clean no-op when `scout_apm` is not in the Gemfile at all

## Reproducing

### Setup

```sh
git clone --recurse-submodules <this-repo>
cd react-on-rails-scout-apm-repro
bundle install
```

### How it works

This repo contains a minimal Rails app (`app.rb`) that boots, initializes, then prints which ScoutApm instrumentation methods are present on the target modules.

`bin/test` controls where `scout_apm` appears in the Gemfile:

```sh
bin/test before  # scout_apm BEFORE react_on_rails
bin/test after   # scout_apm AFTER react_on_rails
bin/test none    # scout_apm not loaded
```

The output between the `⌄⌄⌄` / `⌃⌃⌃` markers shows what happens during app load (gem require time). After "After App Load", the script prints any `*scout*` methods found on the instrumented modules.

### Switching branches

```sh
# Baseline (broken behavior)
git -C react_on_rails checkout master

# With fix
git -C react_on_rails checkout mv-scout-apm-instrumentation-to-initializer
```

## Results

### On `master` (before fix)

#### `bin/test before` — scout_apm loads before react_on_rails

Instrumentation **works**, but produces noisy `[Scout] INFO` messages during app load (between the `⌄⌄⌄` / `⌃⌃⌃` markers). These appear because ScoutApm hasn't configured its logger yet:

```
scout_apm loads before react_on_rails

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
[Scout] INFO : Instrumenting react_component
[Scout] INFO : Instrumenting react_component_with_scout_instrument, react_component_without_scout_instrument
[Scout] INFO : Instrumenting react_component_hash
[Scout] INFO : Instrumenting react_component_hash_with_scout_instrument, react_component_hash_without_scout_instrument
[Scout] INFO : Instrumenting exec_server_render_js
[Scout] INFO : Instrumenting exec_server_render_js_with_scout_instrument, exec_server_render_js_without_scout_instrument
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================
react_component_with_scout_instrument
react_component_without_scout_instrument
react_component_hash_with_scout_instrument
react_component_hash_without_scout_instrument


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
exec_server_render_js_with_scout_instrument
exec_server_render_js_without_scout_instrument
```

#### `bin/test after` — scout_apm loads after react_on_rails

Instrumentation is **completely missing**. `ScoutApm` was not yet defined when `react_on_rails` loaded, so the `defined?(ScoutApm)` guard skipped instrumentation:

```
scout_apm loads after react_on_rails

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
```

#### `bin/test none` — scout_apm not loaded

No instrumentation (expected). Clean boot:

```
scout_apm not loaded

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
```

### On `mv-scout-apm-instrumentation-to-initializer` (with fix)

#### `bin/test before` — scout_apm loads before react_on_rails

Instrumentation **works** and the boot is **clean** — no `[Scout] INFO` noise:

```
scout_apm loads before react_on_rails

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================
react_component_with_scout_instrument
react_component_without_scout_instrument
react_component_hash_with_scout_instrument
react_component_hash_without_scout_instrument


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
exec_server_render_js_without_scout_instrument
exec_server_render_js_with_scout_instrument
```

#### `bin/test after` — scout_apm loads after react_on_rails

Instrumentation **works** — the ordering no longer matters:

```
scout_apm loads after react_on_rails

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================
react_component_with_scout_instrument
react_component_without_scout_instrument
react_component_hash_with_scout_instrument
react_component_hash_without_scout_instrument


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
exec_server_render_js_with_scout_instrument
exec_server_render_js_without_scout_instrument
```

#### `bin/test none` — scout_apm not loaded

No instrumentation (expected). Clean boot:

```
scout_apm not loaded

Before App Load
⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄⌄
⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃⌃
After App Load

ScoutApm Instrumentation Methods on ReactOnRails::Helper
====================================================================================================


ScoutApm Instrumentation Methods on ReactOnRails::ServerRenderingPool::RubyEmbeddedJavaScript
====================================================================================================
```
