# Parser performance

At c900e2a, parsing 527 templates (580,107 bytes) took 20% less time and allocated 51% fewer Ruby objects than the 0.8.0 parser (see spec/support/legacy_hamli at that commit).

| Parser | Median per batch | Interquartile range (ms) | Objects |
| --- | ---: | ---: | ---: |
| Haml 7.5.2 | 80.09 ms | 79.28–80.84 | 422,564 |
| Hamli 0.8.0 | 34.87 ms | 34.22–35.27 | 250,766 |
| Experimental | 27.98 ms | 27.64–28.13 | 123,193 |

## Where the difference comes from

With GC disabled for a separate pass, ObjectSpace.count_objects showed 151,221 strings and 90,179 arrays for the legacy parser, versus 43,943 strings and 22,579 arrays for the prototype. Ordinary objects rose from 1,054 to 52,134. The new nodes and locations cost objects, but they replace many nested arrays for positions, expressions and newlines. Locations refer to byte offsets in a shared source, so consumers can slice text on demand.

To isolate scanner behavior, I replaced StringScanner#skip with scan in the prototype and used bytesize where indentation width was needed. All 527 inputs still parsed. In that run, allocations rose from 123,193 to 169,023 and median time from 28.97 to 30.60 ms. Avoiding temporary strings explains part of the gain. Reusing one legacy parser across files also narrowed the gap (32.69 vs 27.98 ms). These effects were measured separately and cannot be added.

The parsers do different work. Haml prepares attributes for rendering. The prototype keeps entire attribute groups as spans. On 214 files where all three produced identical nonempty lists of output and control expressions, parsing took 27.13, 12.17 and 9.00 ms respectively. This checks one consumer's needs, not rendering equivalence. The extraction helpers themselves use different traversal algorithms, so their timings should not be extrapolated to RuboCop.

## Method

- Use app/views/**/*.haml from Mastodon aa68118 and diaspora d382e33. Read UTF-8 sources once before timing.
- Run Ruby 4.0.10 with Prism 2.3.0 and JIT off on one logical CPU (i9-14900K, WSL2).
- For each file call Haml::Parser.new({}).call(source), LegacyHamli::Parser.new.call(source) or Hamli.parse(source). Exclude I/O, compilation and rendering.
- Warm up twice. Rotate parser order over 15 rounds. Run GC before each timed pair of batches. Divide monotonic elapsed time and the change in GC.stat(:total_allocated_objects) by two. Report medians.

## Mixed attribute groups

An initial loop for mixed attributes raised allocations to 128,244. Checking for a second group only after parsing the first restored the baseline of 123,193. In the final run the medians were 81.73 ms for Haml, 35.74 ms for legacy and 29.23 ms for the prototype.
