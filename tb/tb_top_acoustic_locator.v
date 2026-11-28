`timescale 1ns / 1ps

module tb_top_acoustic_locator;

    localparam integer TIMEOUT_CYCLES = 200_000;
    // Escalado para acelerar simulación manteniendo la ventana suficiente para inyectar un eco completo (-70°)
    localparam integer LOCKOUT_CYCLES = 200_000;
    // Escalado 100x respecto a 50 Hz (preserva exactamente el ciclo de trabajo 5%..10%)
    localparam integer PERIOD_CYCLES  = 20_000;
    localparam integer MIN_PULSE      = 1_000;
    localparam integer MAX_PULSE      = 2_000;

    localparam [2:0] ST_IDLE      = 3'd0;
    localparam [2:0] ST_CAPTURING = 3'd1;
    localparam [2:0] ST_EVALUATE  = 3'd2;
    localparam [2:0] ST_LOCKOUT   = 3'd3;

    reg        clk;
    reg        rst;
    reg  [3:0] mic_raw;
    wire       pwm_out;
    wire [2:0] fsm_state_led;
    wire [4:0] angle_idx_led;

    integer errores;
    integer pwm_medido;

    top_acoustic_locator #(
        .TIMEOUT_CYCLES (TIMEOUT_CYCLES),
        .LOCKOUT_CYCLES (LOCKOUT_CYCLES),
        .PERIOD_CYCLES  (PERIOD_CYCLES),
        .MIN_PULSE      (MIN_PULSE),
        .MAX_PULSE      (MAX_PULSE)
    ) dut (
        .clk           (clk),
        .rst           (rst),
        .mic_raw       (mic_raw),
        .pwm_out       (pwm_out),
        .fsm_state_led (fsm_state_led),
        .angle_idx_led (angle_idx_led)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Alinea al posedge y aplica cambios en negedge para evitar carreras con el sincronizador
    task emit_wave;
        input integer t0;
        input integer t1;
        input integer t2;
        input integer t3;
        input integer pulse_w;
        begin
            @(posedge clk);
            fork
                begin
                    if (t0 >= 0) begin
                        repeat (t0) @(posedge clk);
                        @(negedge clk) mic_raw[0] = 1'b1;
                        repeat (pulse_w) @(posedge clk);
                        @(negedge clk) mic_raw[0] = 1'b0;
                    end
                end
                begin
                    if (t1 >= 0) begin
                        repeat (t1) @(posedge clk);
                        @(negedge clk) mic_raw[1] = 1'b1;
                        repeat (pulse_w) @(posedge clk);
                        @(negedge clk) mic_raw[1] = 1'b0;
                    end
                end
                begin
                    if (t2 >= 0) begin
                        repeat (t2) @(posedge clk);
                        @(negedge clk) mic_raw[2] = 1'b1;
                        repeat (pulse_w) @(posedge clk);
                        @(negedge clk) mic_raw[2] = 1'b0;
                    end
                end
                begin
                    if (t3 >= 0) begin
                        repeat (t3) @(posedge clk);
                        @(negedge clk) mic_raw[3] = 1'b1;
                        repeat (pulse_w) @(posedge clk);
                        @(negedge clk) mic_raw[3] = 1'b0;
                    end
                end
            join
        end
    endtask

    // Descarta el período en curso (por el doble buffer del PWM) y mide en negedge para evitar carreras NBA
    task measure_pwm_high;
        output integer high_cycles;
        begin
            @(negedge clk);
            while (pwm_out == 1'b1) @(negedge clk);
            while (pwm_out == 1'b0) @(negedge clk);
            while (pwm_out == 1'b1) @(negedge clk);
            while (pwm_out == 1'b0) @(negedge clk);

            high_cycles = 0;
            while (pwm_out == 1'b1) begin
                high_cycles = high_cycles + 1;
                @(negedge clk);
            end
        end
    endtask

    task wait_idle;
        begin
            @(negedge clk);
            while (fsm_state_led != ST_IDLE) @(negedge clk);
        end
    endtask

    task check_case;
        input integer    case_num;
        input [4:0]      exp_idx;
        input integer    exp_pwm;
        input integer    got_pwm;
        begin
            if (angle_idx_led === exp_idx && got_pwm === exp_pwm) begin
                $display("[PASS] Caso %0d | idx=%0d | pwm=%0d ciclos", case_num, angle_idx_led, got_pwm);
            end else begin
                $display("[FAIL] Caso %0d | idx=%0d (esp %0d) | pwm=%0d (esp %0d)",
                         case_num, angle_idx_led, exp_idx, got_pwm, exp_pwm);
                errores = errores + 1;
            end
        end
    endtask

    initial begin
        errores = 0;
        mic_raw = 4'b0000;
        rst     = 1'b1;

        // 10 ciclos de reset limpian los 3 registros sin rst de sync_edge_detector antes de habilitar la FSM
        repeat (10) @(posedge clk);
        @(negedge clk) rst = 1'b0;
        repeat (5) @(posedge clk);

        // CASO 1: Frontal exacto (0 grados, llegada simultanea)
        emit_wave(0, 0, 0, 0, 50);
        repeat (10) @(posedge clk);
        measure_pwm_high(pwm_medido);
        check_case(1, 5'd9, 1_500, pwm_medido);
        wait_idle();
        repeat (20) @(posedge clk);

        // CASO 2: +30 grados con rebote en mic[0] durante CAPTURING y eco a -70 grados durante LOCKOUT
        fork
            emit_wave(0, 21_866, 43_732, 65_598, 50);
            begin
                repeat (30_000) @(posedge clk);
                @(negedge clk) mic_raw[0] = 1'b1;
                repeat (50) @(posedge clk);
                @(negedge clk) mic_raw[0] = 1'b0;
            end
        join
        repeat (10) @(posedge clk);
        if (fsm_state_led !== ST_LOCKOUT) begin
            $display("[FAIL] Caso 2 | FSM no entro a LOCKOUT (estado=%0d)", fsm_state_led);
            errores = errores + 1;
        end
        emit_wave(123_285, 82_190, 41_095, 0, 50);
        measure_pwm_high(pwm_medido);
        check_case(2, 5'd12, 1_667, pwm_medido);
        wait_idle();
        repeat (20) @(posedge clk);

        // CASO 3: Ruido aislado (solo 2 microfonos) -> debe expirar por TIMEOUT y conservar idx=12
        emit_wave(0, 10_000, -1, -1, 50);
        wait_idle();
        measure_pwm_high(pwm_medido);
        check_case(3, 5'd12, 1_667, pwm_medido);
        repeat (20) @(posedge clk);

        // CASO 4: -60 grados con jitter asimetrico y rearme post-timeout
        emit_wave(113_769, 75_496, 38_223, 0, 50);
        repeat (10) @(posedge clk);
        measure_pwm_high(pwm_medido);
        check_case(4, 5'd3, 1_167, pwm_medido);
        wait_idle();
        repeat (20) @(posedge clk);

        // CASO 5: Saturacion en borde +90 grados con sobre-retardo (45_000 ciclos > 43_732)
        emit_wave(0, 45_000, 90_000, 135_000, 50);
        repeat (10) @(posedge clk);
        measure_pwm_high(pwm_medido);
        check_case(5, 5'd18, 2_000, pwm_medido);
        wait_idle();

        $display("=========================================");
        if (errores == 0)
            $display("SIMULACION EXITOSA: 5/5 CASOS PASSED");
        else
            $display("SIMULACION FALLIDA: %0d errores", errores);
        $display("=========================================");
        $finish;
    end

endmodule
