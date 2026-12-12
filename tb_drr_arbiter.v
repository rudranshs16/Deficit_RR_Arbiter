`timescale 1ns/1ps

module tb_drr_arbiter;

  //=============================================================

  // PARAMETERS

  //=============================================================

  parameter N        = 4;

  parameter QUANTUM = 64;

  parameter PKT_WIDTH = 8;

  parameter DEF_WIDTH = 12;

  //=============================================================

  // DUT SIGNALS

  //=============================================================

  reg clk;

  reg resetn;

  reg [N-1:0]           req;

  reg [(N*PKT_WIDTH)-1:0] packet_size;

  wire [N-1:0] grant;

  wire       busy;

  wire [DEF_WIDTH-1:0] deficit0;

  wire [DEF_WIDTH-1:0] deficit1;

  wire [DEF_WIDTH-1:0] deficit2;

  wire [DEF_WIDTH-1:0] deficit3;

  wire [1:0] rr_debug;
wire [PKT_WIDTH-1:0] pkt0_debug;

wire [PKT_WIDTH-1:0] pkt1_debug;

wire [PKT_WIDTH-1:0] pkt2_debug;

wire [PKT_WIDTH-1:0] pkt3_debug;

//=============================================================

// REFERENCE MODEL

//=============================================================

reg [1:0] ref_rr_ptr;

reg [DEF_WIDTH-1:0] ref_deficit [0:N-1];

reg [DEF_WIDTH-1:0] ref_next_deficit [0:N-1];

reg [N-1:0] ref_grant;

reg       ref_busy;

integer i;

integer error_count;

//=============================================================

// DUT

//=============================================================

drr_arbiter #(

  .N(N),

  .QUANTUM(QUANTUM),

  .PKT_WIDTH(PKT_WIDTH),

  .DEF_WIDTH(DEF_WIDTH)

) dut (

  .clk(clk),

  .resetn(resetn),
     .req(req),

     .packet_size(packet_size),

     .grant(grant),

     .busy(busy),

     .deficit0(deficit0),

     .deficit1(deficit1),

     .deficit2(deficit2),

     .deficit3(deficit3),

     .rr_debug(rr_debug),

     .pkt0_debug(pkt0_debug),

     .pkt1_debug(pkt1_debug),

     .pkt2_debug(pkt2_debug),

     .pkt3_debug(pkt3_debug)

);

//=============================================================

// CLOCK

//=============================================================

initial begin

     clk = 1'b0;

     forever #5 clk = ~clk;

end

//=============================================================

// WAVEFORM
  //=============================================================

  initial begin

    $dumpfile("drr.vcd");

    $dumpvars(0, tb_drr_arbiter);

  end

  //=============================================================

  // DISPLAY

  //=============================================================

  task show_state;

    begin

         $display(

              "[TIME %0t] RR=%0d | REQ=%b | PKT=[%0d %0d %0d %0d] | GRANT=%b | BUSY=%b | DEF=[%0d %0d %0d
%0d]",

              $time,

              rr_debug,

              req,

              pkt0_debug,

              pkt1_debug,

              pkt2_debug,

              pkt3_debug,

              grant,

              busy,

              deficit0,

              deficit1,

              deficit2,

              deficit3

         );
  end

endtask

//=============================================================

// INITIALIZE REFERENCE MODEL

//=============================================================

initial begin

  ref_rr_ptr = 2'd0;

  ref_grant = 4'b0000;

  ref_busy = 1'b0;

  error_count = 0;

  for (i = 0; i < N; i = i + 1) begin

      ref_deficit[i] = 0;

      ref_next_deficit[i] = 0;

  end

end

//=============================================================

// RESET REFERENCE MODEL

//=============================================================

always @(negedge resetn) begin

  ref_rr_ptr = 2'd0;
     ref_grant = 4'b0000;

     ref_busy = 1'b0;

     for (i = 0; i < N; i = i + 1) begin

       ref_deficit[i] = 0;

       ref_next_deficit[i] = 0;

     end

end

//=============================================================

// REFERENCE MODEL + CHECKER

//

// #1 allows DUT NBA updates to complete.

//=============================================================

always @(posedge clk) begin

     #1;

     if (!resetn) begin

       if ((grant !== 4'b0000) ||

           (busy !== 1'b0) ||

           (rr_debug !== 2'd0) ||

           (deficit0 !== 0) ||

           (deficit1 !== 0) ||

           (deficit2 !== 0) ||

           (deficit3 !== 0)) begin

           $display(
            "[FAIL @ %0t] RESET state incorrect.",

            $time

       );

       error_count = error_count + 1;

  end

end

else begin

  //=====================================================

  // STEP 1

  // Copy old deficits

  //=====================================================

  for (i = 0; i < N; i = i + 1)

       ref_next_deficit[i] =

            ref_deficit[i];

  //=====================================================

  // STEP 2

  //

  // New round begins at R0.

  //

  // EVERY queue receives quantum.

  //

  // req does NOT matter here.

  //=====================================================

  if (ref_rr_ptr == 2'd0) begin

       for (i = 0; i < N; i = i + 1)
      ref_next_deficit[i] =

        ref_deficit[i] + QUANTUM;

end

//=====================================================

// STEP 3

// Default outputs

//=====================================================

ref_grant = 4'b0000;

ref_busy = 1'b0;

//=====================================================

// STEP 4

// Evaluate current requester

//=====================================================

if (req[ref_rr_ptr]) begin

  // Zero-size packet -> no grant

  if (packet_size[

      (ref_rr_ptr*PKT_WIDTH) +: PKT_WIDTH

  ] != 0) begin

      if (ref_next_deficit[ref_rr_ptr] >=

        packet_size[

            (ref_rr_ptr*PKT_WIDTH) +: PKT_WIDTH

        ]) begin

        ref_grant[ref_rr_ptr] = 1'b1;

        ref_busy = 1'b1;
         ref_next_deficit[ref_rr_ptr] =

             ref_next_deficit[ref_rr_ptr] -

             packet_size[

                  (ref_rr_ptr*PKT_WIDTH) +: PKT_WIDTH

             ];

       end

  end

end

//=====================================================

// STEP 5

// Advance RR pointer

//=====================================================

if (ref_rr_ptr == 2'd3)

  ref_rr_ptr = 2'd0;

else

  ref_rr_ptr = ref_rr_ptr + 1'b1;

//=====================================================

// STEP 6

// Compare GRANT

//=====================================================

if (grant !== ref_grant) begin

  $display(
       "[FAIL @ %0t] GRANT | Expected=%b Actual=%b | RR=%0d REQ=%b",

       $time,

       ref_grant,

       grant,

       rr_debug,

       req

  );

  error_count = error_count + 1;

end

//=====================================================

// STEP 7

// Compare BUSY

//=====================================================

if (busy !== ref_busy) begin

  $display(

       "[FAIL @ %0t] BUSY | Expected=%b Actual=%b",

       $time,

       ref_busy,

       busy

  );

  error_count = error_count + 1;

end

//=====================================================

// STEP 8

// Compare RR pointer

//=====================================================
if (rr_debug !== ref_rr_ptr) begin

  $display(

       "[FAIL @ %0t] RR | Expected=%0d Actual=%0d",

       $time,

       ref_rr_ptr,

       rr_debug

  );

  error_count = error_count + 1;

end

//=====================================================

// STEP 9

// Compare deficits

//=====================================================

if (deficit0 !== ref_next_deficit[0]) begin

  $display(

       "[FAIL @ %0t] D0 | Expected=%0d Actual=%0d",

       $time,

       ref_next_deficit[0],

       deficit0

  );

  error_count = error_count + 1;

end

if (deficit1 !== ref_next_deficit[1]) begin
  $display(

       "[FAIL @ %0t] D1 | Expected=%0d Actual=%0d",

       $time,

       ref_next_deficit[1],

       deficit1

  );

  error_count = error_count + 1;

end

if (deficit2 !== ref_next_deficit[2]) begin

  $display(

       "[FAIL @ %0t] D2 | Expected=%0d Actual=%0d",

       $time,

       ref_next_deficit[2],

       deficit2

  );

  error_count = error_count + 1;

end

if (deficit3 !== ref_next_deficit[3]) begin

  $display(

       "[FAIL @ %0t] D3 | Expected=%0d Actual=%0d",

       $time,

       ref_next_deficit[3],

       deficit3

  );

  error_count = error_count + 1;
end

//=====================================================

// STEP 10

// Update reference state

//=====================================================

for (i = 0; i < N; i = i + 1)

  ref_deficit[i] =

       ref_next_deficit[i];

//=====================================================

// PROTOCOL CHECKS

//=====================================================

// Grant must be one-hot or zero

if (!((grant == 4'b0000) ||

      (grant == 4'b0001) ||

      (grant == 4'b0010) ||

      (grant == 4'b0100) ||

      (grant == 4'b1000))) begin

  $display(

       "[FAIL @ %0t] INVALID GRANT=%b",

       $time,

       grant

  );

  error_count = error_count + 1;

end
// Grant must only go to requester

if ((grant & ~req) != 0) begin

  $display(

       "[FAIL @ %0t] Grant to inactive queue. REQ=%b GRANT=%b",

       $time,

       req,

       grant

  );

  error_count = error_count + 1;

end

// Busy must match grant

if (busy !== (grant != 4'b0000)) begin

  $display(

       "[FAIL @ %0t] BUSY/GRANT mismatch. GRANT=%b BUSY=%b",

       $time,

       grant,

       busy

  );

  error_count = error_count + 1;

end

//=====================================================

// DISPLAY

//=====================================================

show_state;
  end

end

//=============================================================

// TEST SEQUENCE

//=============================================================

initial begin

  //=========================================================

  // INITIAL VALUES

  //=========================================================

  resetn = 1'b0;

  req = 4'b0000;

  // IMPORTANT:

  //

  // R0 = 30

  // R1 = 100

  // R2 = 20

  // R3 = 50

  //

  // Because concatenation is MSB -> LSB:

  //

  // {R3, R2, R1, R0}

  //

  packet_size = {

       8'd50,

       8'd20,

       8'd100,
     8'd30

};

//=========================================================

// TEST 1

// RESET

//=========================================================

$display("\n==============================================");

$display("TEST 1: RESET");

$display("==============================================");

#15;

//=========================================================

// RELEASE RESET

//=========================================================

@(negedge clk);

resetn = 1'b1;

//=========================================================

// TEST 2

// ALL REQUESTERS

//=========================================================

$display("\n==============================================");

$display("TEST 2: ALL REQUESTERS");

$display("R0=30 R1=100 R2=20 R3=50");

$display("==============================================");

@(negedge clk);
req = 4'b1111;

repeat (16)

     @(posedge clk);

//=========================================================

// TEST 3

// ONLY R1

//

// R1 packet = 100

//

// First quantum = 64

// Not enough.

//

// Next round -> 128

// Enough -> grant.

//=========================================================

$display("\n==============================================");

$display("TEST 3: ONLY R1");

$display("Packet = 100, Quantum = 64");

$display("==============================================");

@(negedge clk);

req = 4'b0010;

repeat (16)

     @(posedge clk);

//=========================================================

// TEST 4

// NO REQUESTERS
//

// Critical condition:

//

// req = 0000

//

// Quantum STILL gets added to every deficit.

//=========================================================

$display("\n==============================================");

$display("TEST 4: NO REQUESTERS");

$display("Quantum still accumulates");

$display("==============================================");

@(negedge clk);

req = 4'b0000;

repeat (12)

     @(posedge clk);

//=========================================================

// TEST 5

// REQUEST APPEARS AFTER BEING IDLE

//

// Verifies accumulated deficit can later be used.

//=========================================================

$display("\n==============================================");

$display("TEST 5: REQUEST AFTER IDLE");

$display("==============================================");

@(negedge clk);

req = 4'b0001;
repeat (16)

  @(posedge clk);

//=========================================================

// TEST 6

// ONLY R2

//=========================================================

$display("\n==============================================");

$display("TEST 6: ONLY R2");

$display("==============================================");

@(negedge clk);

req = 4'b0100;

repeat (16)

  @(posedge clk);

//=========================================================

// TEST 7

// ONLY R3

//=========================================================

$display("\n==============================================");

$display("TEST 7: ONLY R3");

$display("==============================================");

@(negedge clk);

req = 4'b1000;

repeat (16)

  @(posedge clk);
//=========================================================

// TEST 8

// ALTERNATING REQUESTS

//=========================================================

$display("\n==============================================");

$display("TEST 8: ALTERNATING REQUESTS");

$display("0101 -> 1010");

$display("==============================================");

@(negedge clk);

req = 4'b0101;

repeat (12)

     @(posedge clk);

@(negedge clk);

req = 4'b1010;

repeat (12)

     @(posedge clk);

//=========================================================

// TEST 9

// PACKET SIZE = QUANTUM

//

// 64 >= 64

// Therefore grant whenever the queue is checked with

// sufficient deficit.

//=========================================================
$display("\n==============================================");

$display("TEST 9: PACKET SIZE = QUANTUM");

$display("All packets = 64");

$display("==============================================");

@(negedge clk);

packet_size = {

     8'd64,

     8'd64,

     8'd64,

     8'd64

};

req = 4'b1111;

repeat (12)

     @(posedge clk);

//=========================================================

// TEST 10

// PACKET SIZE = QUANTUM + 1

//

// 64 < 65 -> no grant

//

// Accumulation eventually reaches 128.

// 128 >= 65 -> grant.

//=========================================================

$display("\n==============================================");

$display("TEST 10: PACKET SIZE = 65");

$display("64 < 65 initially");

$display("==============================================");
@(negedge clk);

packet_size = {

     8'd65,

     8'd65,

     8'd65,

     8'd65

};

req = 4'b1111;

repeat (20)

     @(posedge clk);

//=========================================================

// TEST 11

// SMALL PACKETS

//=========================================================

$display("\n==============================================");

$display("TEST 11: SMALL PACKETS");

$display("All packets = 10");

$display("==============================================");

@(negedge clk);

packet_size = {

     8'd10,

     8'd10,

     8'd10,

     8'd10

};

req = 4'b1111;
repeat (12)

     @(posedge clk);

//=========================================================

// TEST 12

// ZERO PACKET SIZE

//

// Critical corner case.

//

// pkt = 0

//

// Quantum continues normally.

// But NO grant is produced.

//=========================================================

$display("\n==============================================");

$display("TEST 12: ZERO PACKET SIZE");

$display("No grant should occur");

$display("==============================================");

@(negedge clk);

packet_size = 32'h00000000;

req = 4'b1111;

repeat (12)

     @(posedge clk);

//=========================================================

// TEST 13

// REQUEST APPEAR / DISAPPEAR

//=========================================================
$display("\n==============================================");

$display("TEST 13: REQUEST APPEAR / DISAPPEAR");

$display("==============================================");

@(negedge clk);

packet_size = {

     8'd50,

     8'd20,

     8'd100,

     8'd30

};

req = 4'b1111;

repeat (8)

     @(posedge clk);

@(negedge clk);

req = 4'b0000;

repeat (8)

     @(posedge clk);

@(negedge clk);

req = 4'b0101;

repeat (8)

     @(posedge clk);

@(negedge clk);
req = 4'b1010;

repeat (8)

     @(posedge clk);

@(negedge clk);

req = 4'b1111;

repeat (8)

     @(posedge clk);

//=========================================================

// TEST 14

// MID-OPERATION ASYNCHRONOUS RESET

//=========================================================

$display("\n==============================================");

$display("TEST 14: MID-OPERATION RESET");

$display("==============================================");

@(negedge clk);

req = 4'b1111;

repeat (6)

     @(posedge clk);

$display(

     "[STATUS @ %0t] Applying asynchronous reset...",

     $time

);
resetn = 1'b0;

#2;

if ((grant !== 4'b0000) ||

  (busy !== 1'b0) ||

  (deficit0 !== 0) ||

  (deficit1 !== 0) ||

  (deficit2 !== 0) ||

  (deficit3 !== 0) ||

  (rr_debug !== 2'd0)) begin

  $display(

       "[FAIL @ %0t] Mid-operation reset failed.",

       $time

  );

  error_count = error_count + 1;

end

else begin

  $display(

       "[PASS @ %0t] Mid-operation reset verified.",

       $time

  );

end

//=========================================================

// RELEASE RESET

//=========================================================
@(negedge clk);

resetn = 1'b1;

req = 4'b0000;

repeat (8)

  @(posedge clk);

//=========================================================

// FINAL RESULT

//=========================================================

$display("\n==============================================");

if (error_count == 0) begin

  $display("         ALL TESTS PASSED");

  $display("         DRR MODEL MATCHED DUT");

  $display("         TOTAL ERRORS = 0");

end

else begin

  $display("         TEST FAILED");

  $display(

       "      TOTAL ERRORS = %0d",

       error_count

  );

end

$display("==============================================\n");
    $finish;

  end

endmodule
