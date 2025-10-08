`timescale 1ns / 1ps
// Top-level IEEE-754 Half-Precision MAC Unit
module MAC16_top #(
    parameter PARM_RM             = 3,
    parameter PARM_XLEN           = 16,
    // rounding modes
   parameter PARM_RM_RNE         = 3'b000,
   parameter PARM_RM_RTZ         = 3'b001,
   parameter PARM_RM_RDN         = 3'b010,
   parameter PARM_RM_RUP         = 3'b011,
   parameter PARM_RM_RMM         = 3'b100
)(
   input  wire [PARM_RM-1:0]      Rounding_mode_i,
    input  wire [PARM_XLEN-1:0]    A_i,
    input  wire [PARM_XLEN-1:0]    B_i,
    input  wire [PARM_XLEN-1:0]    C_i,
    output wire [PARM_XLEN-1:0]    Result_o,
    // exception flags
    output wire                    NV_o,
    output wire                    OF_o,
    output wire                    UF_o,
    output wire                    NX_o
);

    // half-precision parameters
    parameter PARM_EXP            = 5;
    parameter PARM_MANT           = 10;
    parameter PARM_BIAS           = 15;
    parameter PARM_EXP_ONE        = 5'b00001;//{{PARM_EXP-1{1'b0}},1'b1};
    parameter PARM_LEADONE_WIDTH  = 6;  // ceil(log2(3*10+5))
    parameter PARM_MANT_NAN         = 10'b10_0000_0000;

    // -------------------------------------------------------------------------
    // extract fields
    // -------------------------------------------------------------------------
 
    wire A_Leadingbit = |A_i[PARM_XLEN-2:PARM_MANT];
    wire B_Leadingbit = |B_i[PARM_XLEN-2:PARM_MANT];
    wire C_Leadingbit = |C_i[PARM_XLEN-2:PARM_MANT];

    wire A_Inf, B_Inf, C_Inf;
    wire A_Zero, B_Zero, C_Zero;
    wire A_NaN, B_NaN, C_NaN;
    wire A_DeN, B_DeN, C_DeN;

    
    SpecialCaseDetector #(
        .PARM_EXP(PARM_EXP),
        .PARM_MANT(PARM_MANT)
        ) SpecialCaseDetector (
        .A_i(A_i),
        .B_i(B_i),
        .C_i(C_i),
        .A_Leadingbit_i(A_Leadingbit),
        .B_Leadingbit_i(B_Leadingbit),
        .C_Leadingbit_i(C_Leadingbit), 
        .A_Inf_o(A_Inf),
        .B_Inf_o(B_Inf),
        .C_Inf_o(C_Inf),
        .A_Zero_o(A_Zero),
        .B_Zero_o(B_Zero),
        .C_Zero_o(C_Zero),
        .A_NaN_o(A_NaN),
        .B_NaN_o(B_NaN),
        .C_NaN_o(C_NaN),
        .A_DeN_o(A_DeN),
        .B_DeN_o(B_DeN),
        .C_DeN_o(C_DeN)
    );
    wire A_sign = A_i[PARM_XLEN-1];
    wire B_sign = B_i[PARM_XLEN-1];
    wire C_sign = C_i[PARM_XLEN-1];

    // effective subtraction sign for add: A + B*C
    wire Sub_Sign = A_sign ^ B_sign ^ C_sign;
    //denormalized number has exponent 1 
    wire [PARM_EXP - 1: 0] A_exp = A_DeN ? PARM_EXP_ONE : A_i[PARM_XLEN - 2 : PARM_MANT];
    wire [PARM_EXP - 1: 0] B_exp = B_DeN ? PARM_EXP_ONE : B_i[PARM_XLEN - 2 : PARM_MANT];
    wire [PARM_EXP - 1: 0] C_exp = C_DeN ? PARM_EXP_ONE : C_i[PARM_XLEN - 2 : PARM_MANT];
    
    wire [PARM_MANT : 0] A_mant = {A_Leadingbit, A_i[PARM_MANT - 1 : 0]};
    wire [PARM_MANT : 0] B_mant = {B_Leadingbit, B_i[PARM_MANT - 1 : 0]};
    wire [PARM_MANT : 0] C_mant = {C_Leadingbit, C_i[PARM_MANT - 1 : 0]};
    // normalized mantissas with hidden bit
    // -------------------------------------------------------------------------
    // partial-product generation: B_mant * C_mant
    // -------------------------------------------------------------------------
    wire [2*PARM_MANT+2:0] pp00, pp01, pp02, pp03, pp04, pp05;
    wire [2*PARM_MANT+1:0] pp06;
    // wire [2*PARM_MANT+2:0] pp06;
    R4BoothHalf #(
        .PARM_MANT(PARM_MANT)
        ) R4Booth (
        .MantA_i(B_mant),
        .MantB_i(C_mant),
        .pp_00_o(pp00), 
	    .pp_01_o(pp01), 
	    .pp_02_o(pp02),
        .pp_03_o(pp03), 
	    .pp_04_o(pp04), 
	    .pp_05_o(pp05),
        .pp_06_o(pp06)
    );
    // -------------------------------------------------------------------------
    // Wallace tree reduction to two rows
    // -------------------------------------------------------------------------
    wire [2*PARM_MANT+2:0] Wallace_sum; //22-bits
    wire [2*PARM_MANT+2:0] Wallace_carry;
    wire                   Wallace_suppression_sign_extension;
    WallaceTree #(
        .PARM_MANT(PARM_MANT)
        ) WallaceTree (
        .pp_00_i(pp00), 
	    .pp_01_i(pp01), 
	    .pp_02_i(pp02),
        .pp_03_i(pp03), 
	    .pp_04_i(pp04), 
	    .pp_05_i(pp05),
        .pp_06_i(pp06),
        .wallace_sum_o(Wallace_sum),
        .wallace_carry_o(Wallace_carry),
        .suppression_sign_extension_o(Wallace_suppression_sign_extension)
    );
    // localparam POINT_DIST = (PARM_MANT+1) + 3;
//Prenormalization of the argument in parallel with multiplication
    wire Sign_aligned;
    wire Exp_mv_sign;
    wire Mv_halt;

    wire [PARM_EXP+1:0] Exp_mv = 14 + (B_exp + C_exp - PARM_BIAS) - A_exp; // Bring the productś binary point back to bit-0, then walk down by the addendś exponent, up by the product exponent and substract the IEEE exponent.
    wire [PARM_EXP+1:0] Exp_mv_neg = -14 + A_exp - B_exp - C_exp + PARM_BIAS;

    assign Exp_mv_sign = Exp_mv[PARM_EXP+1];

    assign Mv_halt = ((~Exp_mv_sign) & (Exp_mv[PARM_EXP:0] > 35)) || A_Zero; // Zero is viewed as the smallest denormalized number

    //Signals for Prenormalizer
    wire SignFlip_ADD_PRN;
    wire [3*PARM_MANT+5:0] A_Mant_aligned; //36-bits
    wire [PARM_MANT+3:0] A_Mant_aligned_high = A_Mant_aligned[3*PARM_MANT+5:2*PARM_MANT+2];  //14-bits
    wire [2*PARM_MANT+1:0] A_Mant_aligned_low = A_Mant_aligned[2*PARM_MANT+1:0];  //22-bits

    wire signed [PARM_EXP+1:0] Exp_aligned;
    wire Mant_sticky_sht_out;

    PreNormalizer #(
        .PARM_EXP(PARM_EXP),
        .PARM_MANT(PARM_MANT),
        .PARM_BIAS(PARM_BIAS)
        ) PreNormalizer (
        .A_sign_i(A_sign),
        .B_sign_i(B_sign),
        .C_sign_i(C_sign),
        .Sub_Sign_i(Sub_Sign),
        .A_Exp_i(A_exp),
        .B_Exp_i(B_exp),
        .C_Exp_i(C_exp),
        .A_Mant_i(A_mant),
        .Sign_flip_i(SignFlip_ADD_PRN), 
        .Mv_halt_i(Mv_halt),
        .Exp_mv_i(Exp_mv),
        .Exp_mv_sign_i(Exp_mv_sign),
        .A_Mant_aligned_o(A_Mant_aligned),
        .Exp_aligned_o(Exp_aligned),
        .Sign_aligned_o(Sign_aligned),
        .Mant_sticky_sht_out_o(Mant_sticky_sht_out)
    );

    wire [2*PARM_MANT+2:0] Wallace_sum_adjusted;
    wire [2*PARM_MANT+2:0] Wallace_carry_adjusted;

    assign Wallace_sum_adjusted = Exp_mv_sign ? 0 : Wallace_sum;
    assign Wallace_carry_adjusted = Exp_mv_sign ? 0 : Wallace_carry;

    wire [2*PARM_MANT+1:0] CSA_sum;
    wire [2*PARM_MANT+1:0] CSA_carry;

    Compressor32 #(
        .XLEN(2*PARM_MANT+2)
    ) CarrySaveAdder (
        .A_i(A_Mant_aligned_low), // Lower part of A- 22-bits
        .B_i(Wallace_sum_adjusted[2*PARM_MANT+1:0]),
        .C_i({Wallace_carry_adjusted[2*PARM_MANT:0], 1'b0}),
        .Sum_o(CSA_sum),
        .Carry_o(CSA_carry)
    );

     reg [3*PARM_MANT+4:0] PosSum; // 35-bits
     wire Minus_sticky_bit;

     wire Adder_sign; // Global signal for Sign_out_D

     wire wallace_msb_G = Wallace_sum_adjusted[2*PARM_MANT+2] & Wallace_carry_adjusted[2*PARM_MANT+1];
     //If Wallaceś msb is 1, or will carry to 1
     wire adder_Correlated_sign = Wallace_suppression_sign_extension | Wallace_carry_adjusted[2*PARM_MANT+2] | wallace_msb_G;
     wire Carry_postcor = (~Exp_mv_sign) & ((~adder_Correlated_sign) ^ CSA_carry[2*PARM_MANT+1]);
    // wire Carry_postcor = 1'b0;

     wire [2*PARM_MANT+1:0] low_sum;
     wire low_carry;
     wire [2*PARM_MANT+1:0] low_sum_inv;
     wire low_carry_inv;

    EACAdder #(
        .PARM_MANT(PARM_MANT)
        ) EACAdder (
        .CSA_sum_i(CSA_sum),
        .CSA_carry_i(CSA_carry),
        .Carry_postcor_i(Carry_postcor),
        .Sub_Sign_i(Sub_Sign),
        .A_Zero_i(A_Zero),//This is added to deal with false Sub_Sign_i(If a is -0)
        .low_sum_o(low_sum),
        .low_carry_o(low_carry),
        .low_sum_inv_o(low_sum_inv),
        .low_carry_inv_o(low_carry_inv)
    );

    //Incrementer, Work on MSBs
    wire [PARM_MANT+3:0] high_sum;
    wire [PARM_MANT+3:0] high_sum_inv;

    MSBIncrementer #(
        .PARM_MANT(PARM_MANT)
        ) MSBIncrementer (
        .low_carry_i(low_carry),
        .low_carry_inv_i(low_carry_inv),
        .A_Mant_aligned_high_i(A_Mant_aligned_high), 
        .high_sum_o(high_sum),
        .high_sum_inv_o(high_sum_inv)
    );   

    wire bc_not_strange = ~(B_Inf | C_Inf | B_Zero | C_Zero | B_NaN | C_NaN);
    wire [3*PARM_MANT+4:0] sub_minus = {{A_Mant_aligned_high[PARM_MANT+2:0], 1'b0} - bc_not_strange, 21'd0}; // Check for 20

    //Output of the Adder stage...
    assign SignFlip_ADD_PRN = high_sum[PARM_MANT+3];
    assign Adder_sign = Exp_mv_sign ? Sign_aligned : (SignFlip_ADD_PRN ^ Sign_aligned);
    

    //Evaluate the size of PosSum
    always @(*) begin
        if(Mv_halt)
            PosSum = {13'd0, low_sum};
        else if(Exp_mv_sign) //b*c does not participate
            PosSum = Sub_Sign? sub_minus : {A_Mant_aligned_high[PARM_MANT+2:0], 22'd0};
        else if(SignFlip_ADD_PRN)
            PosSum = {high_sum_inv[PARM_MANT+2:0], low_sum_inv};
        else
            PosSum = {high_sum[PARM_MANT+2:0], low_sum};
    end

    // for Sign_amt_DI=1'b1, if is difficult to compute combined with other cases. 
    // When addition,   | (b*c) ; when substruction, | (b*c) for rounding excption trunction. 
    assign Minus_sticky_bit = Exp_mv_sign && (bc_not_strange);

    //leading one anticipator, detects the shift amount necessary for normalization
    wire [PARM_LEADONE_WIDTH-1:0] shift_num;
    wire allzero;

    LeadingOneDetector_Top #(
        .X_LEN(35)
        ) LeadingOneDetector (
        .data_i(PosSum),
        .shift_num_o(shift_num),
        .allzero_o(allzero)
    );

    //Shift the exponent according to the result of LeadingOneDetector
    wire [3*PARM_MANT+4:0] Mant_norm;
    wire [PARM_EXP+1:0] Exp_norm;
    wire [PARM_EXP+1:0] Exp_norm_mone;
    wire [PARM_EXP+1:0] Exp_max_rs;
    wire [3*PARM_MANT+6:0] Rs_Mant;

    Normalizer #(
        .PARM_EXP(PARM_EXP),
        .PARM_MANT(PARM_MANT),
        .PARM_LEADONE_WIDTH(PARM_LEADONE_WIDTH)
        ) Normalizer (
        .Mant_i(PosSum),
        .Exp_i(Exp_aligned),
        .Shift_num_i(shift_num),
        .Exp_mv_sign_i(Exp_mv_sign),
        .Mant_norm_o(Mant_norm),
        .Exp_norm_o(Exp_norm),
        .Exp_norm_mone_o(Exp_norm_mone),
        .Exp_max_rs_o(Exp_max_rs),
        .Rs_Mant_o(Rs_Mant)
    );

    wire Sign_result;
    wire [PARM_EXP-1:0] Exp_result;
    wire [PARM_MANT-1:0] Mant_result;

    assign Result_o = {Sign_result, Exp_result, Mant_result}; //outputlogic

    Rounder #(
        .PARM_RM(PARM_RM),     
        .PARM_RM_RNE(PARM_RM_RNE),       
        .PARM_RM_RTZ(PARM_RM_RTZ),       
        .PARM_RM_RDN(PARM_RM_RDN),       
        .PARM_RM_RUP(PARM_RM_RUP),       
        .PARM_RM_RMM(PARM_RM_RMM),       
        .PARM_MANT_NAN(PARM_MANT_NAN),     
        .PARM_EXP(PARM_EXP),          
        .PARM_MANT(PARM_MANT),         
        .PARM_LEADONE_WIDTH(PARM_LEADONE_WIDTH)
        ) Rounder (
        .Exp_i(Exp_aligned),
        .Sign_i(Adder_sign),
        .Allzero_i(allzero),
        .Exp_mv_sign_i(Exp_mv_sign),
        .Sub_Sign_i(Sub_Sign),
        .A_Exp_raw_i(A_i[PARM_XLEN-2:PARM_MANT]), // This is different from A_Exp, since we would like the "raw" bits
        .Rounding_mode_i(Rounding_mode_i),
        .A_Mant_i(A_mant),
        .A_Sign_i(A_sign),
        .B_Sign_i(B_sign),
        .C_Sign_i(C_sign),
        .A_DeN_i(A_DeN),
        .A_Inf_i(A_Inf),
        .B_Inf_i(B_Inf),
        .C_Inf_i(C_Inf),
        .A_Zero_i(A_Zero),
        .B_Zero_i(B_Zero),
        .C_Zero_i(C_Zero),
        .A_NaN_i(A_NaN),
        .B_NaN_i(B_NaN),
        .C_NaN_i(C_NaN),
        .Mant_sticky_sht_out_i(Mant_sticky_sht_out),
        .Minus_sticky_bit_i(Minus_sticky_bit),
        .Mant_norm_i(Mant_norm),
        .Exp_norm_i(Exp_norm),
        .Exp_norm_mone_i(Exp_norm_mone),
        .Exp_max_rs_i(Exp_max_rs),
        .Rs_Mant_i(Rs_Mant),
        .Sign_result_o(Sign_result),
        .Exp_result_o(Exp_result),
        .Mant_result_o(Mant_result),
        .Invalid_o(NV_o),
        .Overflow_o(OF_o),
        .Underflow_o(UF_o),
        .Inexact_o(NX_o)
    );        


endmodule

