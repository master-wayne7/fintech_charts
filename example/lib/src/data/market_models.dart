/// A tradable symbol with its last quote.
class SymbolQuote {
  const SymbolQuote({
    required this.symbol,
    required this.exchange,
    required this.ltp,
    required this.chgPct,
  });

  final String symbol;
  final String exchange;
  final double ltp;
  final double chgPct;
}

/// One strike of the option chain. Open interest is in thousands.
class OptionStrike {
  const OptionStrike({
    required this.strike,
    required this.callOiK,
    required this.callOiVal,
    required this.callLtp,
    required this.callChgPct,
    required this.putLtp,
    required this.putChgPct,
    required this.putOiK,
    required this.putOiVal,
  });

  final int strike;
  final String callOiK;
  final double callOiVal;
  final double callLtp;
  final double callChgPct;
  final double putLtp;
  final double putChgPct;
  final String putOiK;
  final double putOiVal;
}

/// Speed of the simulated tick stream.
enum StreamRate {
  paused('Paused', 0),
  hz10('10 Hz', 10),
  hz100('100 Hz', 100),
  hz500('500 Hz', 500);

  const StreamRate(this.label, this.ticksPerSec);
  final String label;
  final int ticksPerSec;
}
