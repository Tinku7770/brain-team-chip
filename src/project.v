/*
 * Copyright (c) 2026 Tinku7770
 * SPDX-License-Identifier: Apache-2.0
 *
 * Brain Team: up to five one-bit neurons vote on a yes/no answer and learn on-chip.
 * The cells' weights sit in a ring that rotates one cell per clock, so all cells
 * share one adder. On a mistake, the least-sure cells that voted wrong are corrected.
 */

`default_nettype none

module tt_um_tinku7770_brain_team (
    input  wire [7:0] ui_in,    // [3:0] switches, [5:4] team size, [6] unused, [7] WRONG
    output wire [7:0] uo_out,   // 7-segment: Y or n; decimal point = WRONG is held
    input  wire [7:0] uio_in,   // unused
    output wire [7:0] uio_out,  // [4:0] votes of cells 1-5, [7:5] number of yes votes
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

  // Power-on weights: {bias, w4, w3, w2, w1}, 5-bit signed each
  localparam [24:0] CELL0 = { 5'sd0, -5'sd2,  5'sd2, -5'sd1,  5'sd1};
  localparam [24:0] CELL1 = { 5'sd1,  5'sd1, -5'sd2,  5'sd2, -5'sd1};
  localparam [24:0] CELL2 = {-5'sd1, -5'sd1, -5'sd1,  5'sd1,  5'sd2};
  localparam [24:0] CELL3 = { 5'sd0,  5'sd2,  5'sd1,  5'sd1, -5'sd2};
  localparam [24:0] CELL4 = { 5'sd1,  5'sd1, -5'sd1, -5'sd2,  5'sd1};

  localparam [1:0] RUN = 2'd0, FIND = 2'd1, UPDATE = 2'd2;

  // ---- input synchronisers and WRONG debounce (256 clocks) ----
  reg [6:0] in_a, in_b;
  reg [7:0] deb;
  reg       wrong_on;
  wire      wrong_flip = (in_b[6] != wrong_on) && (&deb);

  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      in_a <= 7'd0; in_b <= 7'd0; deb <= 8'd0; wrong_on <= 1'b0;
    end else begin
      in_a <= {ui_in[7], ui_in[5:0]};
      in_b <= in_a;
      deb  <= (in_b[6] != wrong_on) ? deb + 8'd1 : 8'd0;
      if (wrong_flip) wrong_on <= in_b[6];
    end

  // ---- state ----
  reg [124:0] ring;
  reg [2:0]   idx;
  reg [1:0]   state;
  reg [3:0]   x;
  reg [1:0]   size;       // 0: five cells, 1: three cells, 2 or 3: one cell
  reg         pending;    // a WRONG press is waiting to be handled
  reg         y;
  reg [4:0]   votes, votes_acc;
  reg [2:0]   yes, yes_acc;
  reg         g;          // the wrong answer being corrected
  reg [1:0]   need;       // cells still to correct
  reg [4:0]   done;       // cells already corrected in this step
  reg         found;
  reg [2:0]   best;
  reg [6:0]   best_mag;

  // ---- shared neuron ----
  wire [24:0] head = ring[24:0];
  wire last = (idx == 3'd4);

  function signed [7:0] term(input [4:0] w, input en);
    term = en ? {{3{w[4]}}, w} : 8'd0;
  endfunction

  wire signed [7:0] sum = term(head[24:20], 1'b1) + term(head[4:0],   x[0]) + term(head[9:5],   x[1])
                        + term(head[14:10], x[2]) + term(head[19:15], x[3]);
  wire       vote   = !sum[7] && (|sum);
  wire [7:0] neg    = -sum;
  wire [6:0] mag    = sum[7] ? neg[6:0] : sum[6:0];
  wire       active = size[1] ? (idx == 3'd0) : size[0] ? (idx < 3'd3) : 1'b1;

  // ---- weight correction: one step towards the right answer, saturating ----
  function [4:0] bump(input [4:0] w, input en, input down);
    if (!en)       bump = w;
    else if (down) bump = (w == 5'b10000) ? w : w - 5'd1;
    else           bump = (w == 5'b01111) ? w : w + 5'd1;
  endfunction

  wire fix = (state == UPDATE) && (idx == best);
  wire [24:0] head_next = {bump(head[24:20], fix, g),
                           bump(head[19:15], fix && x[3], g), bump(head[14:10], fix && x[2], g),
                           bump(head[9:5],   fix && x[1], g), bump(head[4:0],   fix && x[0], g)};

  // ---- vote counting ----
  wire [2:0] yes_now   = ((idx == 3'd0) ? 3'd0 : yes_acc) + {2'b00, vote && active};
  wire [4:0] votes_now = {vote && active, votes_acc[4:1]};
  wire [2:0] half      = size[1] ? 3'd0 : size[0] ? 3'd1 : 3'd2;
  wire       y_now     = yes_now > half;
  wire [2:0] team      = {half[1:0], 1'b1};
  wire [2:0] losers    = (y_now ? yes_now : team - yes_now) - half;

  wire better = active && (vote == g) && !done[idx] && (!found || (mag < best_mag));

  always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
      ring <= {CELL4, CELL3, CELL2, CELL1, CELL0};
      idx <= 3'd0; state <= RUN; x <= 4'd0; size <= 2'd0; pending <= 1'b0;
      y <= 1'b0; votes <= 5'd0; votes_acc <= 5'd0; yes <= 3'd0; yes_acc <= 3'd0;
      g <= 1'b0; need <= 2'd0; done <= 5'd0; found <= 1'b0; best <= 3'd0; best_mag <= 7'd0;
    end else begin
      ring <= {head_next, ring[124:25]};
      idx  <= last ? 3'd0 : idx + 3'd1;
      if (wrong_flip && in_b[6]) pending <= 1'b1;

      case (state)
        RUN: begin
          yes_acc   <= yes_now;
          votes_acc <= votes_now;
          if (last) begin
            y <= y_now; yes <= yes_now; votes <= votes_now;
            if (pending) begin
              pending <= 1'b0;
              g <= y_now; need <= losers[1:0]; done <= 5'd0; found <= 1'b0;
              state <= FIND;
            end else begin
              x <= in_b[3:0]; size <= in_b[5:4];
            end
          end
        end
        FIND: begin
          if (better) begin
            found <= 1'b1; best <= idx; best_mag <= mag;
          end
          if (last) state <= UPDATE;
        end
        default: begin
          if (fix) done[idx] <= 1'b1;
          if (last) begin
            found <= 1'b0;
            need  <= need - 2'd1;
            state <= (need <= 2'd1) ? RUN : FIND;
          end
        end
      endcase
    end

  //                 dp        g     f  e   d  c     b  a
  assign uo_out  = {wrong_on, 1'b1, y, ~y, y, 1'b1, y, 1'b0};
  assign uio_out = {yes, votes};
  assign uio_oe  = 8'hFF;

  wire _unused = &{ena, uio_in, ui_in[6], neg[7], losers[2], 1'b0};

endmodule
