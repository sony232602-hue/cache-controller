# Verilog Cache Controller

A Verilog RTL implementation of a **Cache Controller** that manages data transfers between a processor, cache memory, and main memory. The project demonstrates cache hit/miss detection, cache line replacement, read/write operations, and finite-state-machine (FSM) based control.

## 📌 Project Overview

A cache is a small and fast memory placed between the CPU and main memory. Since main memory is slower than the processor, the cache controller attempts to provide frequently accessed data to the CPU with lower latency.

This project implements a **direct-mapped cache controller** using Verilog HDL.

The controller performs:

* Cache read operations
* Cache write operations
* Cache hit detection
* Cache miss detection
* Cache line refill
* Tag comparison
* Valid-bit checking
* Dirty-bit management
* Write-back of modified cache lines
* Main-memory read/write control
* FSM-based control

## 🏗️ System Architecture

```text
                    ┌───────────────────┐
                    │       CPU         │
                    │ Address / Data    │
                    │ Read / Write      │
                    └─────────┬─────────┘
                              │
                              ▼
                    ┌───────────────────┐
                    │ Cache Controller  │
                    │                   │
                    │  Tag Comparison   │
                    │  Hit/Miss Logic   │
                    │  FSM Control      │
                    └───────┬─────┬─────┘
                            │     │
                   ┌────────▼─┐ ┌─▼──────────┐
                   │  Cache   │ │ Main       │
                   │  Memory  │ │ Memory     │
                   └──────────┘ └────────────┘
```

## ⚙️ Cache Organization

The initial implementation uses a direct-mapped cache.

Example configuration:

| Parameter         |          Value |
| ----------------- | -------------: |
| Address width     |        32 bits |
| Data width        |        32 bits |
| Cache lines       |             16 |
| Words per line    |              4 |
| Mapping           |  Direct-mapped |
| Write policy      |     Write-back |
| Allocation policy | Write-allocate |
| Valid bit         |            Yes |
| Dirty bit         |            Yes |

These parameters can be modified later to create a parameterized cache.

## 🧩 Address Breakdown

For a direct-mapped cache, the processor address is divided into:

```text
31                         10 9       6 5       2 1    0
┌────────────────────────────┬─────────┬─────────┬──────┐
│            TAG             │  INDEX  │ OFFSET  │      │
└────────────────────────────┴─────────┴─────────┴──────┘
```

The exact number of tag, index, and offset bits depends on the selected cache configuration.

### Tag

The tag identifies the memory block currently stored in a cache line.

### Index

The index selects the cache line where the requested block should be located.

### Offset

The offset selects the required word/byte inside the cache line.

## 🔄 Cache Hit

A cache hit occurs when the requested address is already stored in the selected cache line.

The controller checks:

```text
Valid Bit = 1
        AND
Stored Tag = Requested Tag
```

If both conditions are true, the controller generates a **cache hit**.

```text
CPU Request
     │
     ▼
Calculate Index
     │
     ▼
Read Cache Line
     │
     ▼
Compare Tags
     │
     ├──── Match ────► CACHE HIT
     │                    │
     │                    ▼
     │                Return Data
     │                    │
     │                    ▼
     │                   CPU
     │
     └──── No Match ──► CACHE MISS
```

## ❌ Cache Miss

A cache miss occurs when the requested data is not present in the cache.

The controller then:

1. Checks whether the existing cache line is dirty.
2. If dirty, writes the old line back to main memory.
3. Requests the required line from main memory.
4. Stores the new line in the cache.
5. Updates the tag and valid bit.
6. Clears the dirty bit.
7. Provides the requested data to the CPU.

## ✏️ Write Operation

This project uses a **write-back** cache policy.

For a write hit:

```text
CPU
 │
 ▼
Cache Controller
 │
 ▼
Cache Hit
 │
 ▼
Update Cache Data
 │
 ▼
Set Dirty Bit
```

The modified data is not immediately written to main memory.

When the modified cache line is replaced, the dirty line is written back to main memory.

## 🔁 FSM

The controller can be implemented using a finite-state machine.

Typical states include:

```text
             ┌─────────┐
             │  IDLE   │
             └────┬────┘
                  │
                  ▼
            ┌────────────┐
            │   LOOKUP   │
            └─────┬──────┘
                  │
          ┌───────┴────────┐
          │                │
        HIT              MISS
          │                │
          ▼                ▼
    ┌──────────┐     ┌────────────┐
    │ COMPLETE │     │ WRITEBACK  │
    └────┬─────┘     └──────┬─────┘
         │                  │
         │                  ▼
         │            ┌────────────┐
         │            │   REFILL   │
         │            └──────┬─────┘
         │                   │
         └──────────┬────────┘
                    ▼
                 ┌──────┐
                 │ IDLE │
                 └──────┘
```

## 📂 Project Structure

```text
verilog-cache-controller/
│
├── README.md
│
├── rtl/
│   ├── cache_controller.v
│   ├── cache_memory.v
│   └── top.v
│
├── tb/
│   └── cache_controller_tb.v
│
├── sim/
│   ├── wave.do
│   └── simulation_results.txt
│
├── docs/
│   ├── architecture.png
│   └── state_diagram.png
│
└── .gitignore
```

## 🧪 Testbench

The testbench verifies the functionality of the cache controller.

The following scenarios should be tested:

### Test 1 — Reset

Verify that:

* Cache lines are invalid after reset.
* Valid bits are cleared.
* Dirty bits are cleared.
* Controller returns to the IDLE state.

### Test 2 — Read Miss

The CPU requests data that is not present in the cache.

Expected behavior:

```text
CPU → Cache Controller → Main Memory
                         ↓
                     Cache Refill
                         ↓
CPU ← Requested Data ← Cache
```

### Test 3 — Read Hit

The same address is accessed again.

Expected behavior:

```text
CPU → Cache Controller → Cache
                         ↓
                       HIT
                         ↓
CPU ← Data
```

No main-memory access should be required.

### Test 4 — Write Hit

The CPU writes to an address already stored in the cache.

Expected behavior:

```text
Cache Data ← New CPU Data
Dirty Bit  ← 1
```

### Test 5 — Dirty Line Eviction

A new memory block maps to a cache line containing modified data.

Expected behavior:

```text
Cache
  │
  │ Dirty Line
  ▼
Main Memory
  │
  │ New Line
  ▼
Cache
```

## 📊 Expected Simulation

The waveform should show signals such as:

```text
clk
reset
cpu_read
cpu_write
cpu_addr
cpu_wdata
cpu_rdata
cpu_ready

mem_read
mem_write
mem_addr
mem_wdata
mem_rdata
mem_ready

cache_hit
cache_miss
state
```

The simulation should demonstrate the transitions between cache hit, miss, refill, and write-back operations.

## 🛠️ Tools

The project can be simulated using:

* Icarus Verilog
* GTKWave
* ModelSim/QuestaSim
* Verilator

## ▶️ Running the Simulation with Icarus Verilog

Compile the RTL and testbench:

```bash
iverilog -g2012 -o cache_sim rtl/*.v tb/cache_controller_tb.v
```

Run the simulation:

```bash
vvp cache_sim
```

If the testbench generates a VCD waveform:

```bash
gtkwave dump.vcd
```

## 📈 Verification Goals

The verification should confirm that:

* Reset works correctly.
* Cache hits return the correct data.
* Cache misses access main memory.
* Cache lines are correctly refilled.
* Tags are updated correctly.
* Valid bits are managed correctly.
* Dirty bits are set after writes.
* Dirty lines are written back before replacement.
* CPU receives the correct data.
* Controller returns to the correct FSM state.

## 🚀 Future Improvements

The project can be extended with:

* 2-way set-associative cache
* Fully associative cache
* LRU replacement policy
* Configurable cache size
* Configurable line size
* Configurable address width
* Write-through cache
* No-write-allocate policy
* Burst memory transfers
* Cache performance counters
* Hit/miss statistics
* SystemVerilog assertions
* Functional coverage
* AXI/AMBA interface

## 🎯 Learning Outcomes

This project provides practical experience with:

* RTL design
* Verilog HDL
* FSM implementation
* Memory modeling
* Cache architecture
* Digital design
* CPU-memory interfaces
* Hardware verification
* Testbench development
* Simulation and waveform debugging
* Git and GitHub project organization

## 📜 License

This project is intended for educational and academic purposes. A suitable open-source license such as MIT can be added when publishing the repository.

## 👨‍💻 Author

**Your Name**

Verilog HDL | Digital Design | RTL Design | Computer Architecture

---

⭐ If this project is useful, consider giving the repository a star!
