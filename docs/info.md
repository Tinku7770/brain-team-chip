## How it works

Up to five artificial neurons look at four switches. Each adds up its own small weights (5-bit whole numbers) and votes yes or no. The majority decides, and the display shows **Y** or **n**.

When the answer is wrong, you flick the WRONG switch. The chip finds the cells that voted wrong and were least sure, and moves their weights one step towards the right answer. It corrects only as many cells as it takes to change the majority. This is a small version of the 1960s "Madaline" neural network, and the learning happens on the chip itself.

One neuron cannot learn "exactly one of switches 1 and 2 is on" (XOR). A team of three or five can.

All cells share one adder: their weights sit in a ring that moves one cell per clock. WRONG is debounced for 256 clocks, about 26 ms at 10 kHz.

The chip forgets everything on reset or power-off.

## How to test

Use a 10 kHz clock and reset the chip.

1. Set switches 1 to 4 (`ui[0]` to `ui[3]`) and read the display.
2. If the answer breaks the rule you want to teach, turn WRONG (`ui[7]`) on, wait until the decimal point lights, then turn it off.
3. Try another setting and repeat until every answer is right.

Team size: leave `ui[4]` and `ui[5]` off for five cells, turn on only `ui[4]` for three, or turn on `ui[5]` for one. Reset after changing it.

The simulation test compares the chip with the JavaScript model in `test/model`, step by step.

## External hardware

None. Optional: LEDs on `uio[0]` to `uio[4]` show how each cell votes.
