`timescale 1ns / 1ps

module tdoa_timestamp_unit (
    input wire clk,
    input wire rst,
    input wire capture_en, // capture enable, para proteger contra ecos mas tarde
    input wire clear_ts,
    input wire [3:0] rise_pulse, // salida de sync_edge_detector
    output reg [3:0] captured_mask, // 1 en el bit i si el mic i ya capturo
    output wire signed [17:0] dN_12, // diferencia t2 - t1
    output wire signed [17:0] dN_23, // diferencia t3 - t2
    output wire signed [17:0] dN_34  // diferencia t4-t3
);

    // 24 bits alcanza para contar ~168ms a 100mhz
    reg [23:0] free_counter;
    reg [23:0] ts [3:0];
    
    // contar ciclos de reloj
    always @(posedge clk) begin
        if (rst)
            free_counter <= 24'd0;
        else
            free_counter <= free_counter + 24'd1;
    end
    
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : gen_ts_channels
            always @(posedge clk) begin
                if (rst || clear_ts) begin
                    ts[i] <= 24'd0;
                    captured_mask[i] <= 1'b0;
                end else if (capture_en && rise_pulse[i] && !captured_mask[i]) begin
                    // !captured_mask[i] bloquea los rebotes posteriores (como el rebote del sonido en la pared)
                    ts[i] <= free_counter;
                    captured_mask[i] <= 1'b1;
                end
            end
        end
    endgenerate
    
    // resta modular en 24 bits y luego truncamiento a 17:0 para preservar
    // el complemento a dos incluso si free_counter hace overflow
    
    wire [23:0] raw_diff_12 = ts[1] - ts[0];
    wire [23:0] raw_diff_23 = ts[2] - ts[1];
    wire [23:0] raw_diff_34 = ts[3] - ts[2];

    assign dN_12 = $signed(raw_diff_12[17:0]);
    assign dN_23 = $signed(raw_diff_23[17:0]);
    assign dN_34 = $signed(raw_diff_34[17:0]);
endmodule