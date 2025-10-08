`timescale 1ns / 1ps
module LeadingOneDetector_Top #(
    parameter X_LEN = 35, // 32+4 -> PARM_SHIFTZER = $ceil(36) -> 6
    parameter PARM_SHIFTZERO = 6 //$clog2(X_LEN)
) (
    input  [X_LEN-1:0] data_i,
    output reg [PARM_SHIFTZERO-1:0] shift_num_o, // 6-bits
    output allzero_o 
  );
    
    
    wire [3:0] base_zeros; // One bit per chunk, Whether the whole chunk is zero

    //chunk 4 = bits [35:28]
    ZeroDetector_Base #(8) LZD_B0 (
        .base_data_i(data_i[33:26]),
        .zero_o      (base_zeros[0])
    );

    // chunk 3 = bits [27:20]
    ZeroDetector_Base #(8) LZD_B1 (
        .base_data_i(data_i[25:18]),
        .zero_o      (base_zeros[1])
    );

    // chunk 2 = bits [19:12]
    ZeroDetector_Base #(8) LZD_B2 (
        .base_data_i(data_i[17:10]),
        .zero_o      (base_zeros[2])
    );

    // chunk 1 = bits [11:4]
    ZeroDetector_Base #(8) LZD_B3 (
        .base_data_i(data_i[9:2]),
        .zero_o      (base_zeros[3])
    );

    // ZeroDetector_Base #(3) LZD_B4 (
        // .base_data_i(data_i[2:0]),
        // .zero_o     (base_zeros[4])
    // );

  //─── Level 1: group every two base_zeros into 3 groups ────────────────────────

    wire [1:0] lv1_zeros;

    ZeroDetector_Group #(2) LZD_G1_2 (
        .group_data_i(base_zeros[3:2]),
        .group_zero_o(lv1_zeros[1])
    );

    ZeroDetector_Group #(2) LZD_G1_1 (
        .group_data_i(base_zeros[1:0]),
        .group_zero_o(lv1_zeros[0])
    );

    wire lv2_zeros;

    ZeroDetector_Group #(2) LZD_G2_HI (
        .group_data_i(lv1_zeros[1:0]),
        .group_zero_o(lv2_zeros)
    );

    wire left_zero = (data_i[1:0] == 2'd0);
    
    assign allzero_o = lv2_zeros & left_zero;    

        // Decide which half (16-bit chunk of the 32 bits)
    always @(*) begin
        if (lv2_zeros) begin
            if (data_i[1]) shift_num_o = 32;
            else if (data_i[0]) shift_num_o = 33; 
            // else if (data_i[0]) shift_num_o = 34; // data_i[0]
            // else shift_num_o = 34;
        end    
        else begin
            if (~lv1_zeros[0]) begin
                if(~base_zeros[0]) begin
                    if(data_i[33]) shift_num_o = 0;
                    else if(data_i[32]) shift_num_o = 1;
                    else if(data_i[31]) shift_num_o = 2;
                    else if(data_i[30]) shift_num_o = 3;
                    else if(data_i[29]) shift_num_o = 4;
                    else if(data_i[28]) shift_num_o = 5;
                    else if(data_i[27]) shift_num_o = 6;
                    else shift_num_o = 7; // data_i[26]
                    end
                else begin
                    if(data_i[25]) shift_num_o = 8;
                    else if(data_i[24]) shift_num_o = 9;
                    else if(data_i[23]) shift_num_o = 10;
                    else if(data_i[22]) shift_num_o = 11;
                    else if(data_i[21]) shift_num_o = 12;
                    else if(data_i[20]) shift_num_o = 13;
                    else if(data_i[19]) shift_num_o = 14;
                    else shift_num_o = 15; // data_i[18]
                end
            end else begin
                if(~base_zeros[2]) begin
                    if(data_i[17]) shift_num_o = 16;
                    else if(data_i[16]) shift_num_o = 17;
                    else if(data_i[15]) shift_num_o = 18;
                    else if(data_i[14]) shift_num_o = 19;
                    else if(data_i[13]) shift_num_o = 20;
                    else if(data_i[12]) shift_num_o = 21;
                    else if(data_i[11]) shift_num_o = 22;
                    else shift_num_o = 23; // data_i[10]                      
                end
                else begin
                    if(data_i[9]) shift_num_o = 24;
                    else if(data_i[8]) shift_num_o = 25;
                    else if(data_i[7]) shift_num_o = 26;
                    else if(data_i[6]) shift_num_o = 27;
                    else if(data_i[5]) shift_num_o = 28;
                    else if(data_i[4]) shift_num_o = 29;
                    else if(data_i[3]) shift_num_o = 30;
                    else shift_num_o = 31; // data_i[2]                           
                end
            end
        end
    end
endmodule
