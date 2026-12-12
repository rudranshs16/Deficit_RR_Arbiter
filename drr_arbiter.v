`timescale 1ns/1ps

module drr_arbiter #(

     parameter N         = 4,

     parameter QUANTUM = 64,

     parameter PKT_WIDTH = 8,

     parameter DEF_WIDTH = 12

)(

     input wire                 clk,

     input wire                 resetn,

     input wire [N-1:0]            req,

     input wire [(N*PKT_WIDTH)-1:0] packet_size,

     output reg [N-1:0]            grant,

     output reg                 busy,

     // Debug: Deficit counters

     output wire [DEF_WIDTH-1:0]            deficit0,

     output wire [DEF_WIDTH-1:0]            deficit1,

     output wire [DEF_WIDTH-1:0]            deficit2,

     output wire [DEF_WIDTH-1:0]            deficit3,

     // Debug: Round-robin pointer

     output wire [1:0]            rr_debug,

     // Debug: Packet sizes actually seen by DUT

     output wire [PKT_WIDTH-1:0]            pkt0_debug,

     output wire [PKT_WIDTH-1:0]            pkt1_debug,

     output wire [PKT_WIDTH-1:0]            pkt2_debug,

     output wire [PKT_WIDTH-1:0]            pkt3_debug

);

     //=============================================================

     // INTERNAL STATE

     //=============================================================
reg [1:0] rr_ptr;

reg [DEF_WIDTH-1:0] deficit [0:N-1];

//=============================================================

// NEXT STATE

//=============================================================

reg [1:0] rr_ptr_next;

reg [DEF_WIDTH-1:0] deficit_next [0:N-1];

reg [N-1:0] grant_next;

reg        busy_next;

//=============================================================

// PACKET SIZE UNPACKING

//

// packet_size mapping:

//

// R0 = packet_size[7:0]

// R1 = packet_size[15:8]

// R2 = packet_size[23:16]

// R3 = packet_size[31:24]

//=============================================================

wire [PKT_WIDTH-1:0] pkt_sz [0:N-1];

genvar g;

generate

     for (g = 0; g < N; g = g + 1) begin : UNPACK_PACKET
     assign pkt_sz[g] =

        packet_size[(g*PKT_WIDTH) +: PKT_WIDTH];

  end

endgenerate

//=============================================================

// DEBUG OUTPUTS

//=============================================================

assign deficit0 = deficit[0];

assign deficit1 = deficit[1];

assign deficit2 = deficit[2];

assign deficit3 = deficit[3];

assign rr_debug = rr_ptr;

assign pkt0_debug = pkt_sz[0];

assign pkt1_debug = pkt_sz[1];

assign pkt2_debug = pkt_sz[2];

assign pkt3_debug = pkt_sz[3];

integer i;

//=============================================================

// COMBINATIONAL NEXT-STATE LOGIC

//=============================================================

always @(*) begin

  //=========================================================

  // DEFAULTS

  //=========================================================
grant_next = {N{1'b0}};

busy_next = 1'b0;

rr_ptr_next = rr_ptr;

for (i = 0; i < N; i = i + 1) begin

     deficit_next[i] = deficit[i];

end

//=========================================================

// START OF A NEW DRR ROUND

//

// When RR pointer reaches R0, a complete new round begins.

//

// EVERY queue receives QUANTUM.

//

// IMPORTANT:

// req[i] has NO effect on quantum allocation.

//

// Therefore even:

//

//     req[i] = 0

//

// still gets:

//

//     deficit[i] = deficit[i] + QUANTUM

//

// The deficit is never reset merely because req = 0.

//=========================================================

if (rr_ptr == 2'd0) begin

     for (i = 0; i < N; i = i + 1) begin

       deficit_next[i] =
         deficit[i] + QUANTUM;

  end

end

//=========================================================

// CURRENT REQUESTER EVALUATION

//=========================================================

if (req[rr_ptr]) begin

  //=====================================================

  // ZERO-SIZE PACKET

  //

  // A zero packet represents no packet to transmit.

  // Therefore:

  //

  //     NO GRANT

  //     NO SUBTRACTION

  //

  // Quantum handling above is still performed normally.

  //=====================================================

  if (pkt_sz[rr_ptr] != {PKT_WIDTH{1'b0}}) begin

       //=================================================

       // Check whether deficit can serve packet

       //=================================================

       if (deficit_next[rr_ptr] >= pkt_sz[rr_ptr]) begin

         // Grant current requester

         grant_next[rr_ptr] = 1'b1;
             // Arbitration is busy

             busy_next = 1'b1;

             // Consume packet from deficit

             deficit_next[rr_ptr] =

               deficit_next[rr_ptr] -

               pkt_sz[rr_ptr];

         end

       end

  end

  //=========================================================

  // ROUND-ROBIN POINTER

  //

  // 0 -> 1 -> 2 -> 3 -> 0

  //=========================================================

  if (rr_ptr == 2'd3)

       rr_ptr_next = 2'd0;

  else

       rr_ptr_next = rr_ptr + 1'b1;

end

//=============================================================

// SEQUENTIAL STATE

//=============================================================
always @(posedge clk or negedge resetn) begin

  if (!resetn) begin

      rr_ptr <= 2'd0;

      grant <= {N{1'b0}};

      busy <= 1'b0;

      for (i = 0; i < N; i = i + 1) begin

        deficit[i] <= {DEF_WIDTH{1'b0}};

      end

  end

  else begin

      rr_ptr <= rr_ptr_next;

      grant <= grant_next;

      busy <= busy_next;

      for (i = 0; i < N; i = i + 1) begin

        deficit[i] <= deficit_next[i];

      end

  end

end

endmodule
