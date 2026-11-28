`timescale 1ns / 1ps

module parallel_doa_estimator (
    input wire clk,
    input wire rst,
    input wire eval_valid,
    input wire signed [17:0] dN_12,
    input wire signed [17:0] dN_23,
    input wire signed [17:0] dN_34,
    output reg [4:0] best_angle_idx,
    output reg angle_ready
);
    // Funcion para obtener retardo en ciclos a partir de valores precalculados
    function signed [18:0] ref_dn;
        input [4:0] idx;
        begin
            case (idx)
                5'd0: ref_dn = -19'sd43732;
                5'd1: ref_dn = -19'sd43068;
                5'd2: ref_dn = -19'sd41095;
                5'd3: ref_dn = -19'sd37873;
                5'd4: ref_dn = -19'sd33501;
                5'd5: ref_dn = -19'sd28110;
                5'd6: ref_dn = -19'sd21866;
                5'd7: ref_dn = -19'sd14957;
                5'd8: ref_dn = -19'sd7594;
                5'd9: ref_dn =  19'sd0;
                5'd10: ref_dn = 19'sd7594;
                5'd11: ref_dn = 19'sd14957;
                5'd12: ref_dn = 19'sd21866;
                5'd13: ref_dn = 19'sd28110;
                5'd14: ref_dn = 19'sd33501;
                5'd15: ref_dn = 19'sd37873;
                5'd16: ref_dn = 19'sd41095;
                5'd17: ref_dn = 19'sd43068;
                5'd18: ref_dn = 19'sd43732;
                default: ref_dn = 19'sd0;
            endcase
        end
    endfunction
    
    // se usan 20 bits sin signo para evitar overflow
    wire [19:0] err_comb [0:18];
    reg  [19:0] err_reg  [0:18];
    reg         eval_valid_d1;
    
    // calcular la distancia desde la diferencia real dN y la diferencia precalculada
    genvar k;
    generate
        for(k = 0; k < 19; k = k + 1) begin : gen_err
            localparam signed [18:0] DN_REF = ref_dn(k);
            
            // se replica el bit de signo y se concatena dentro de signed() para pasar de 18 a 19 bits
            wire signed [18:0] diff_12 = $signed({dN_12[17], dN_12}) - DN_REF;
            wire signed [18:0] diff_23 = $signed({dN_23[17], dN_23}) - DN_REF;
            wire signed [18:0] diff_34 = $signed({dN_34[17], dN_34}) - DN_REF;
            
            // tomar valor absoluto
            wire [18:0] abs_12 = diff_12[18] ? -diff_12 : diff_12;
            wire [18:0] abs_23 = diff_23[18] ? -diff_23 : diff_23;
            wire [18:0] abs_34 = diff_34[18] ? -diff_34 : diff_34;
            
            /*
             * El peor error es |-2^17 -43732| = 174804
             * el peor caso para err_comb por lo tanto es 3 * 174804 = 524412
             * con 19 bit solo se puede hasta 524287 por lo tanto falta otro bit 
             */
            assign err_comb[k] = {1'b0, abs_12} + {1'b0, abs_23} + {1'b0, abs_34};
        end
    endgenerate
    
    // Etapa intermedia para separar calculo del error del arbol comparador
    integer j;
    always @(posedge clk) begin
        if (rst) begin
            for (j = 0; j < 19; j = j + 1) begin
                err_reg[j] <= 20'd0;
            end
            eval_valid_d1 <= 1'b0;
        end else begin
            eval_valid_d1 <= eval_valid;
            if (eval_valid) begin
                for (j = 0; j < 19; j = j + 1) begin
                    err_reg[j] <= err_comb[j];
                end
            end
        end
    end
    
    // Arbol comparador
    
    // Nivel 1: 9 enfrentamientos, idx 18 pasa directo (10 candidatos)
    wire [19:0] l1_err [0:9];
    wire [4:0]  l1_idx [0:9];
    // Nivel 2: 5 enfrentamientos (5 candidatos)
    wire [19:0] l2_err [0:4];
    wire [4:0]  l2_idx [0:4];
    // Nivel 3: 2 enfrentamientos, idx 4 pasa directo (3 candidatos)
    wire [19:0] l3_err [0:2];
    wire [4:0]  l3_idx [0:2];
    // Nivel 4: 1 enfrentamiento, idx 2 pasa directo (2 candidatos)
    wire [19:0] l4_err [0:1];
    wire [4:0]  l4_idx [0:1];
    // Nivel 5: 1 enfrentamiento, fin
    
    // Nivel 1
    generate
        for (k = 0; k < 9; k = k + 1) begin : gen_tree_l1
            assign l1_err[k] = (err_reg[2*k] <= err_reg[2*k+1]) ? err_reg[2*k] : err_reg[2*k+1];
            assign l1_idx[k] = (err_reg[2*k] <= err_reg[2*k+1]) ? (5'd2 * k) : (5'd2 * k + 5'd1);
        end
    endgenerate
    assign l1_err[9] = err_reg[18];
    assign l1_idx[9] = 5'd18;
    
    // Nivel 2
    generate
        for (k = 0; k < 5; k = k + 1) begin : gen_tree_l2
            assign l2_err[k] = (l1_err[k*2] <= l1_err[k*2+1]) ? l1_err[2*k] : l1_err[2*k+1];
            assign l2_idx[k] = (l1_err[k*2] <= l1_err[k*2+1]) ? l1_idx[2*k] : l1_idx[2*k+1];
        end
    endgenerate
    
    // Nivel 3
    generate
        for (k = 0; k < 2; k = k + 1) begin : gen_tree_l3
            assign l3_err[k] = (l2_err[k*2] <= l2_err[k*2+1]) ? l2_err[2*k] : l2_err[2*k+1];
            assign l3_idx[k] = (l2_err[k*2] <= l2_err[k*2+1]) ? l2_idx[2*k] : l2_idx[2*k+1];
        end
    endgenerate
    assign l3_err[2] = l2_err[4];
    assign l3_idx[2] = l2_idx[4];
    
    // Nivel 4
    assign l4_err[0] = (l3_err[0] <= l3_err[1]) ? l3_err[0] : l3_err[1];
    assign l4_idx[0] = (l3_err[0] <= l3_err[1]) ? l3_idx[0] : l3_idx[1];
    assign l4_err[1] = l3_err[2];
    assign l4_idx[1] = l3_idx[2];
    
    wire [4:0] best_idx_comb = (l4_err[0] <= l4_err[1]) ? l4_idx[0] : l4_idx[1];
    
    always @(posedge clk) begin
        if (rst) begin
            best_angle_idx <= 5'd9; // dejar la camara apuntando al medio
            angle_ready <= 1'b0;
        end else begin
            angle_ready <= eval_valid_d1;
            if (eval_valid_d1) begin
                best_angle_idx <= best_idx_comb;
            end
        end
    end
    
endmodule