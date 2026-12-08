# Benchmarks

Measured on an Apple M5 Mac using Release `swiftc -O` and synthetic data. Results are median elapsed times; each operation had one warmup. Domain operations used 30 samples, and Core Data fetches used 10 samples with an in-memory store.

| Operation | Records | Median (ms) |
|---|---:|---:|
| Title search | 10,000 | 10.844 |
| Search + category filter | 10,000 | 5.912 |
| Monthly aggregation | 10,000 | 5.842 |
| Dashboard summary | 10,000 | 35.496 |
| Safe-to-Spend calculation | 10,000 | 13.287 |
| Monthly aggregation | 50,000 | 29.500 |
| Title search | 50,000 | 55.101 |
| Dashboard summary | 50,000 | 176.442 |
| Core Data fetch (in-memory) | 50,000 | 6.506 |
| Core Data filtered fetch (in-memory) | 50,000 | 15.438 |
