# fintech_charts_example

Interactive showcase for `fintech_charts` demonstrating:

- `1-Pane`, `2-Split`, and `4-Grid` synchronized multi-chart layouts, on phones too: two charts are stacked when upright and side by side when held sideways
- Tap a chart to select it: search, interval, range, indicators, drawings, replay and orders then apply to that chart, while live data feeds all of them
- Live coalesced tick streaming (`10 Hz` / `100 Hz` / `500 Hz`) and fault injection
- All 10 chart styles (`Candle`, `Hollow`, `Heikin-Ashi`, `Renko`, `OHLC Bars`, `Line`, `Step`, `Area`, `Baseline`, `Columns`)
- All 37 drawing tools, 88 technical indicators, VPVR, Bar Replay, Compare Symbols, Object Tree, Data Window, and Pine-style scripting

## Running

```bash
cd example
flutter run -d chrome
```

## Structure

| Folder | Contents |
| --- | --- |
| `lib/src/state` | `MarketSession` (chart controllers, streaming, orders), `WorkspaceUi` (what is open), option chain state |
| `lib/src/data` | Symbols, generated candles, tick simulator |
| `lib/src/workspace` | Page and desktop layout |
| `lib/src/mobile` | Mobile layout, used below 760px wide or 480px tall |
| `lib/src/chart`, `sidebar`, `panels` | Chart area, side panels, popovers and dialogs |
| `lib/src/core`, `widgets` | Palette, formatting, shared controls |

Chart controllers notify on every tick. Widgets that need one value listen
through `Select`, which rebuilds only when that value changes.

## Benchmark

```bash
flutter run --profile -d chrome -t benchmark/stream_benchmark.dart
```

Streams 500 ticks per second into every pane, with 1, 2 and 4 panes and three
loads: plain, ten drawings, and ten drawings with seven indicators. Close other
programs and keep the window in front: browsers slow down hidden pages.
