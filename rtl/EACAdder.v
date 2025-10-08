module EACAdder #(
    parameter PARM_MANT = 10
) (
    input [2*PARM_MANT+1:0] CSA_sum_i,
    input [2*PARM_MANT+1:0] CSA_carry_i,
    input Carry_postcor_i,
    input Sub_Sign_i,
    input A_Zero_i,    

    output [2*PARM_MANT+1:0] low_sum_o,
    output low_carry_o,
    output [2*PARM_MANT+1:0] low_sum_inv_o,
    output low_carry_inv_o
);

    wire end_round_carry = Sub_Sign_i & (~A_Zero_i);
    assign {low_carry_o, low_sum_o} =  CSA_sum_i + {Carry_postcor_i, CSA_carry_i[2*PARM_MANT:0], end_round_carry};
    assign {low_carry_inv_o, low_sum_inv_o} = 2'b10 + {1'b1, ~CSA_sum_i} + {~Carry_postcor_i, ~CSA_carry_i[2*PARM_MANT:0], ~end_round_carry};    
    
endmodule

//Detailed code
// module EACAdder #(
//     parameter PARM_MANT = 10
// ) (
//     input [2*PARM_MANT + 1 : 0] CSA_sum_i,
//     input [2*PARM_MANT + 1 : 0] CSA_carry_i,
//     input Carry_postcor_i,
//     input Sub_Sign_i,
//     input A_Zero_i,    

//     output reg [2*PARM_MANT + 1 : 0] low_sum_o,
//     output reg low_carry_o,
//     output reg [2*PARM_MANT + 1 : 0] low_sum_inv_o,
//     output reg low_carry_inv_o
// );

//     wire end_round_carry = Sub_Sign_i & (~A_Zero_i);

//     // Internal signal for the first add operation
//     wire [2*PARM_MANT+1 : 0] carry_combined = {Carry_postcor_i, CSA_carry_i[2*PARM_MANT:0]};
//     wire [2*PARM_MANT+2 : 0] full_sum;

//     assign full_sum = {1'b0, CSA_sum_i} + {carry_combined, end_round_carry};

//     always @(*) begin
//         low_sum_o     = full_sum[2*PARM_MANT+1 : 0];
//         low_carry_o   = full_sum[2*PARM_MANT+2];  // Carry-out after EAC
//     end

//     // Inverted path (for one's complement case)
//     wire [2*PARM_MANT+2 : 0] inverted_sum;

//     assign inverted_sum = {1'b1, ~CSA_sum_i} + {~Carry_postcor_i, ~CSA_carry_i[2*PARM_MANT:0], ~end_round_carry} + 1'b1;

//     always @(*) begin
//         low_sum_inv_o     = inverted_sum[2*PARM_MANT+1 : 0];
//         low_carry_inv_o   = inverted_sum[2*PARM_MANT+2];
//     end

// endmodule