# SPDX-FileCopyrightText: © 2026 Tinku7770
# SPDX-License-Identifier: Apache-2.0
"""Compares the chip, step by step, with the JavaScript demo (see model/)."""

import json
from pathlib import Path

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, Timer

RUNS = json.loads((Path(__file__).parent / "model" / "vectors.json").read_text())
SIZE = {5: 0, 3: 1, 1: 2}
YES, NO = 0b1101110, 0b1010100  # segments gfedcba for "Y" and "n"
PRESS = 320  # clocks: longer than the 256-clock debounce plus the slowest correction


async def clocks(dut, n):
    await Timer(n * 10, unit="us")


async def reset(dut):
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await clocks(dut, 5)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1


async def start(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())
    await reset(dut)


async def check(dut, n, want, where):
    dut.ui_in.value = SIZE[n] << 4 | want["x"]
    await clocks(dut, 20)
    got = int(dut.uio_out.value)
    seg = int(dut.uo_out.value)
    assert got & 31 == want["votes"], f"{where}: votes {got & 31:05b}, want {want['votes']:05b}"
    assert got >> 5 == bin(want["votes"]).count("1"), f"{where}: yes count {got >> 5}"
    assert seg == (YES if want["y"] else NO), f"{where}: display {seg:08b}"


async def press(dut):
    held = int(dut.ui_in.value)
    dut.ui_in.value = held | 0x80
    await clocks(dut, PRESS)
    assert int(dut.uo_out.value) >> 7 == 1, "decimal point should be on while WRONG is held"
    dut.ui_in.value = held
    await clocks(dut, PRESS)


async def replay(dut, run):
    await reset(dut)
    n = run["n"]
    for i, step in enumerate(run["steps"]):
        await check(dut, n, step["before"], f"{run['name']}/{n} step {i} before")
        await press(dut)
        await check(dut, n, step["after"], f"{run['name']}/{n} step {i} after")
    for want in run["final"]:
        await check(dut, n, want, f"{run['name']}/{n} final")
        if run["learned"]:
            assert want["y"] == run["rule"][want["x"]]
    dut._log.info(f"{run['name']} with {n} cells: {len(run['steps'])} corrections match the demo")


@cocotb.test()
async def test_matches_demo(dut):
    await start(dut)
    assert int(dut.uio_oe.value) == 0xFF
    for run in RUNS:
        await replay(dut, run)


@cocotb.test()
async def test_bouncy_switch_counts_once(dut):
    await start(dut)
    step = RUNS[0]["steps"][0]
    base = step["before"]["x"]
    await check(dut, 5, step["before"], "before bounce")
    # a press too short to count changes nothing
    dut.ui_in.value = base | 0x80
    await clocks(dut, 100)
    dut.ui_in.value = base
    await clocks(dut, PRESS)
    await check(dut, 5, step["before"], "after short glitch")
    # a bouncy press and release make exactly one correction
    for _ in range(6):
        dut.ui_in.value = base | 0x80
        await clocks(dut, 9)
        dut.ui_in.value = base
        await clocks(dut, 7)
    await press(dut)
    for _ in range(6):
        dut.ui_in.value = base | 0x80
        await clocks(dut, 9)
        dut.ui_in.value = base
        await clocks(dut, 7)
    await clocks(dut, PRESS)
    await check(dut, 5, step["after"], "after one bouncy press")


@cocotb.test()
async def test_reset_forgets(dut):
    await start(dut)
    first = RUNS[0]["steps"][0]
    await check(dut, 5, first["before"], "fresh")
    await press(dut)
    await check(dut, 5, first["after"], "taught")
    await reset(dut)
    await check(dut, 5, first["before"], "after reset")
