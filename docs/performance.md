# Performance

These benchmarks compare [Hamli at 7417bba](https://github.com/r7kamura/hamli/tree/7417bba/benchmark) with Haml 7.5.2 on eight [sample templates](../benchmark/templates).

Each bar shows Hamli's throughput relative to Haml (1.00×) with YJIT either off or on for both engines. Each chart has its own scale. Expand the tables for operations per second.

On the [post index](../benchmark/templates/typical.haml) with YJIT enabled, Hamli compiled 4.52 times as many templates per second and rendered 1.12 times as many pages from compiled code. The difference matters when a framework caches compiled templates. These timings exclude Rails request handling.

## Parse

Each iteration creates a parser and builds a syntax tree.

```text
Throughput (higher is faster)

Template             YJIT Ratio
Haml                      1.00×  ██████

attributes           off  1.82×  ███████████
                     on   1.82×  ███████████

control_flow         off  1.88×  ███████████
                     on   1.90×  ███████████

dynamic_attributes   off  1.89×  ███████████
                     on   1.91×  ███████████

interpolation        off  3.49×  █████████████████████
                     on   4.13×  █████████████████████████

multiline_attributes off  1.69×  ██████████
                     on   1.80×  ███████████

simple               off  2.13×  █████████████
                     on   2.41×  ██████████████

static               off  2.18×  █████████████
                     on   2.35×  ██████████████

typical              off  1.65×  ██████████
                     on   1.81×  ███████████
```

<details>
<summary>Operations per second</summary>

| Template | Haml off | Hamli off | Ratio | Haml on | Hamli on | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| attributes | 34,207 | 62,415 | 1.82× | 60,971 | 111,013 | 1.82× |
| control_flow | 25,798 | 48,561 | 1.88× | 47,730 | 90,716 | 1.90× |
| dynamic_attributes | 33,002 | 62,290 | 1.89× | 56,280 | 107,599 | 1.91× |
| interpolation | 29,371 | 102,359 | 3.49× | 44,467 | 183,779 | 4.13× |
| multiline_attributes | 28,285 | 47,914 | 1.69× | 45,560 | 81,906 | 1.80× |
| simple | 42,291 | 90,207 | 2.13× | 70,968 | 170,800 | 2.41× |
| static | 57,037 | 124,299 | 2.18× | 88,646 | 208,205 | 2.35× |
| typical | 3,687 | 6,082 | 1.65× | 5,759 | 10,435 | 1.81× |

</details>

## Compile

Each iteration starts with Haml source and produces Ruby code. This includes parsing and engine initialization.

```text
Throughput (higher is faster)

Template             YJIT Ratio
Haml                      1.00×  █

attributes           off  6.20×  ██████
                     on  10.24×  ██████████

control_flow         off  6.65×  ███████
                     on  11.60×  ████████████

dynamic_attributes   off  6.33×  ██████
                     on  11.14×  ███████████

interpolation        off  9.07×  █████████
                     on  19.78×  ████████████████████

multiline_attributes off  5.54×  ██████
                     on   8.68×  █████████

simple               off  9.32×  █████████
                     on  19.52×  ████████████████████

static               off 12.52×  █████████████
                     on  23.90×  ████████████████████████

typical              off  3.21×  ███
                     on   4.52×  █████
```

<details>
<summary>Operations per second</summary>

| Template | Haml off | Hamli off | Ratio | Haml on | Hamli on | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| attributes | 2,597 | 16,110 | 6.20× | 4,298 | 44,011 | 10.24× |
| control_flow | 2,535 | 16,855 | 6.65× | 4,213 | 48,897 | 11.60× |
| dynamic_attributes | 2,900 | 18,358 | 6.33× | 4,437 | 49,443 | 11.14× |
| interpolation | 2,912 | 26,419 | 9.07× | 4,762 | 94,208 | 19.78× |
| multiline_attributes | 2,728 | 15,120 | 5.54× | 4,081 | 35,422 | 8.68× |
| simple | 3,008 | 28,027 | 9.32× | 4,564 | 89,087 | 19.52× |
| static | 3,308 | 41,419 | 12.52× | 5,233 | 125,050 | 23.90× |
| typical | 757 | 2,431 | 3.21× | 1,072 | 4,846 | 4.52× |

</details>

## Render

Each template is compiled once. The benchmark checks that both engines produce identical HTML, then times repeated calls to the compiled methods. This includes any sample data created inside the template.

```text
Throughput (higher is faster)

Template             YJIT Ratio
Haml                      1.00×  ██████████

attributes           off  0.96×  ██████████
                     on   0.90×  █████████

control_flow         off  1.06×  ███████████
                     on   0.99×  ██████████

dynamic_attributes   off  0.79×  ████████
                     on   0.91×  █████████

interpolation        off  1.03×  ██████████
                     on   1.12×  ███████████

multiline_attributes off  0.97×  ██████████
                     on   0.91×  █████████

simple               off  1.04×  ██████████
                     on   0.98×  ██████████

static               off  2.12×  █████████████████████
                     on   2.38×  ████████████████████████

typical              off  1.21×  ████████████
                     on   1.12×  ███████████
```

<details>
<summary>Operations per second</summary>

| Template | Haml off | Hamli off | Ratio | Haml on | Hamli on | Ratio |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| attributes | 3,176,089 | 3,038,300 | 0.96× | 4,088,009 | 3,693,662 | 0.90× |
| control_flow | 2,213,319 | 2,342,424 | 1.06× | 3,361,644 | 3,334,526 | 0.99× |
| dynamic_attributes | 721,931 | 573,369 | 0.79× | 1,025,354 | 938,183 | 0.91× |
| interpolation | 2,954,866 | 3,052,055 | 1.03× | 3,381,864 | 3,776,902 | 1.12× |
| multiline_attributes | 3,232,215 | 3,130,094 | 0.97× | 4,504,353 | 4,090,533 | 0.91× |
| simple | 5,743,750 | 5,976,539 | 1.04× | 7,193,053 | 7,030,422 | 0.98× |
| static | 10,028,375 | 21,252,651 | 2.12× | 11,649,463 | 27,779,956 | 2.38× |
| typical | 350,335 | 423,064 | 1.21× | 479,812 | 539,688 | 1.12× |

</details>

Haml rendered all three link templates faster in this run. For example, when the template passed a Hash at runtime (`dynamic_attributes`), Hamli reached 0.79× the throughput of Haml with YJIT off and 0.91× with YJIT on.

## Method

- Ruby 4.1.0 with Prism 2.3.0 on Ubuntu 22.04 under WSL2, Intel Core i9-14900K
- Haml 7.5.2, Temple 0.10.7, Tilt 2.10.0 and benchmark-ips 2.15.1
- Two seconds of warmup and five seconds of measurement per engine and template
- Separate processes for each phase, first with YJIT off and then with YJIT on

We repeated the compile and render runs for all templates after seeing higher CPU load during compilation and close results during rendering. The tables use the first parse run and the second compile and render runs. Ratios use unrounded rates. Small differences can change direction across runs.

To repeat the comparison, run these commands from the repository root with Ruby 4.1.0 and YJIT support. Use the Bundler that ships with Ruby 4.1.0 because Bundler 2.5.23 cannot install this bundle on Ruby 4.1.

```sh
export BUNDLE_VERSION=system BUNDLE_FROZEN=true
bundle install

for phase in parse compile render; do
  bundle exec ruby --disable-yjit "benchmark/$phase.rb"
  bundle exec ruby --yjit "benchmark/$phase.rb"
done
```
