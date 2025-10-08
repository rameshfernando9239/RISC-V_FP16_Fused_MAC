`timescale 1ns/1ps
module R4BoothHalf #(
    // number of fraction bits in IEEE?754 binary16
    parameter PARM_MANT = 10  // hidden_bit + fraction = 1 + 10 = 11 bits
)(
    input  wire [PARM_MANT:0]       MantA_i,   // {hidden, fraction}
    input  wire [PARM_MANT:0]       MantB_i,

    // partial products pp_00_o through pp_05_o
    output [2*PARM_MANT+2:0] pp_00_o,
    output [2*PARM_MANT+2:0] pp_01_o,
    output [2*PARM_MANT+2:0] pp_02_o,
    output [2*PARM_MANT+2:0] pp_03_o,
    output [2*PARM_MANT+2:0] pp_04_o,
    output [2*PARM_MANT+2:0] pp_05_o,
    output [2*PARM_MANT+1:0] pp_06_o
);

  // number of Booth windows: ceil((PARM_MANT+1 + 1 + 1)/2) = (PARM_MANT + 4)/2
  // parameter PP = (PARM_MANT+1+1) / 2; // 6 in the case of Half precision
  parameter PP = (PARM_MANT+4) / 2;

  // pad B with one MSB zeros and one LSB zero (for b[-1])
  // wire [PARM_MANT+2:0] Bpad = { 1'b0, MantB_i, 1'b0 }; //13 bits
  wire [PARM_MANT+4:0] Bpad = { 3'b000, MantB_i, 1'b0 };

  // Booth control signals
  // wire [PP-1:0] oneX, twoX, signB;
  reg [PP-1:0] oneX, twoX, signB;
  genvar k;
  generate
    for (k = 0; k < PP; k = k + 1) begin : GEN_CTRL
      // ?1?A when b1^b0 == 1
      assign oneX[k] = Bpad[k*2] ^ Bpad[k*2+1];
      // ?2?A for patterns 100 or 011
      assign twoX[k] = ((~Bpad[k*2]) & (~Bpad[k*2 + 1]) & (Bpad[k*2 + 2])) || ((Bpad[k*2]) & (Bpad[k*2+1]) & (~Bpad[k*2+2]));
      // sign = top bit of the window
      assign signB[k] = Bpad[k*2 + 2];
    end
  endgenerate

  // generate raw unsigned partial products (width = PARM_MANT+2)
  reg [PARM_MANT+1:0] booth_PP_tmp [PP-1:0];
  wire [PARM_MANT+1:0] booth_PP [PP-1:0];

  integer idx;
  always @(*) begin
    for (idx = 0; idx < PP; idx = idx + 1) begin
	if (oneX[idx]) booth_PP_tmp[idx] = MantA_i;
	else if (twoX[idx]) booth_PP_tmp[idx] = MantA_i << 1;
	else booth_PP_tmp[idx] = 0;
    end
  end

  generate
	genvar j;
	for (j=0; j<PP; j=j+1) begin
		assign booth_PP[j] = (signB[j]) ? ~booth_PP_tmp[j] : booth_PP_tmp[j];
	end
  endgenerate

  //assign pp_00_o = {10'd0, ~signB[0], {}};
// assign pp_00_o = {7'd0, ~signB[0], {2{signB[0]}}, booth_PP[0]};
// assign pp_01_o = {7'd1, ~signB[1], booth_PP[1], 1'b0, signB[0]};
// assign pp_02_o = {5'd1, ~signB[2], booth_PP[2], 1'b0, signB[1], 2'd0};
// assign pp_03_o = {3'd1, ~signB[3], booth_PP[3], 1'b0, signB[2], 4'd0};
// assign pp_04_o = {1'd1, ~signB[4], booth_PP[4], 1'b0, signB[3], 6'd0};
// assign pp_05_o = {booth_PP[5][PARM_MANT:0], 1'b0, signB[4],8'd0};
assign pp_00_o = {8'd0, ~signB[0], {2{signB[0]}}, booth_PP[0]};
assign pp_01_o = {8'd1, ~signB[1], booth_PP[1], 1'b0, signB[0]};
assign pp_02_o = {6'd1, ~signB[2], booth_PP[2], 1'b0, signB[1], 2'd0};
assign pp_03_o = {4'd1, ~signB[3], booth_PP[3], 1'b0, signB[2], 4'd0};
assign pp_04_o = {2'd1, ~signB[4], booth_PP[4], 1'b0, signB[3], 6'd0};
assign pp_05_o = {1'd1, ~signB[5], booth_PP[5], 1'b0, signB[4], 8'd0};
assign pp_06_o = {booth_PP[6][PARM_MANT:0], 1'b0, signB[5],9'd0};

endmodule


