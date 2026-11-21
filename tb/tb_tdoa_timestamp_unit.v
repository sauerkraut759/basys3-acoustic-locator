`timescale 1ns / 1ps

module tb_tdoa_timestamp_unit;

    reg               clk;
    reg               rst;
    reg               capture_en;
    reg               clear_ts;
    reg  [3:0]        rise_pulse;
    wire [3:0]        captured_mask;
    wire signed [17:0] dN_12;
    wire signed [17:0] dN_23;
    wire signed [17:0] dN_34;

    tdoa_timestamp_unit dut (
        .clk           (clk),
        .rst           (rst),
        .capture_en    (capture_en),
        .clear_ts      (clear_ts),
        .rise_pulse    (rise_pulse),
        .captured_mask (captured_mask),
        .dN_12         (dN_12),
        .dN_23         (dN_23),
        .dN_34         (dN_34)
    );

    // Reloj de 100 MHz (período = 10 ns)
    always #5 clk = ~clk;

    // Retardo teórico para +30° (d = 15 cm, v = 343 m/s)
    localparam integer DELAY_30_DEG = 21866;

    initial begin
        $dumpfile("tdoa_sim.vcd");
        $dumpvars(0, tb_tdoa_timestamp_unit);

        // 1. Inicialización y reset
        clk        = 0;
        rst        = 1;
        capture_en = 0;
        clear_ts   = 0;
        rise_pulse = 4'b0000;

        repeat (5) @(posedge clk);
        rst        <= 0;
        capture_en <= 1;

        // 2. Llegada secuencial de la onda sonora (Mic 1 -> Mic 2 -> Mic 3 -> Mic 4)
        repeat (100) @(posedge clk);
        rise_pulse <= 4'b0001; // Llega a Mic 1
        @(posedge clk);
        rise_pulse <= 4'b0000;

        repeat (DELAY_30_DEG - 1) @(posedge clk);
        rise_pulse <= 4'b0010; // Llega a Mic 2
        @(posedge clk);
        rise_pulse <= 4'b0000;

        repeat (DELAY_30_DEG - 1) @(posedge clk);
        rise_pulse <= 4'b0100; // Llega a Mic 3
        @(posedge clk);
        rise_pulse <= 4'b0000;

        repeat (DELAY_30_DEG - 1) @(posedge clk);
        rise_pulse <= 4'b1000; // Llega a Mic 4
        @(posedge clk);
        rise_pulse <= 4'b0000;

        // 3. Verificación de resultados
        repeat (5) @(posedge clk);
        $display("--------------------------------------------------");
        $display("Captured Mask : %b (Esperado: 1111)", captured_mask);
        $display("dN_12         : %0d ciclos (Esperado: %0d)", dN_12, DELAY_30_DEG);
        $display("dN_23         : %0d ciclos (Esperado: %0d)", dN_23, DELAY_30_DEG);
        $display("dN_34         : %0d ciclos (Esperado: %0d)", dN_34, DELAY_30_DEG);
        $display("--------------------------------------------------");

        $finish;
    end

endmodule
