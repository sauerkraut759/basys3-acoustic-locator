module servo_pwm_driver #(
    parameter integer PERIOD_CYCLES = 2_000_000,
    parameter integer MIN_PULSE    =   100_000,
    parameter integer MAX_PULSE    =   200_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [4:0] angle_idx,
    input  wire       angle_ready,
    output wire       pwm_out
);

    localparam integer BITS_CONTADOR = $clog2(PERIOD_CYCLES);
    localparam integer RANGO = MAX_PULSE - MIN_PULSE;
    localparam integer PULSO_CENTRO = MIN_PULSE + (RANGO + 1) / 2;

    reg [BITS_CONTADOR-1:0] contador;
    reg [BITS_CONTADOR-1:0] pulso_recibido;
    reg [BITS_CONTADOR-1:0] pulso_pendiente;
    reg [BITS_CONTADOR-1:0] pulso_activo;

    wire angulo_valido;
    assign angulo_valido = angle_ready && (angle_idx <= 5'd18);

    // Divide el rango de pulsos en 18 intervalos.
    // El +9 redondea al ciclo de reloj más cercano.
    always @(*) begin
        case (angle_idx)
            5'd0:  pulso_recibido = MIN_PULSE;                          //   0°
            5'd1:  pulso_recibido = MIN_PULSE + (RANGO *  1 + 9) / 18;  //  10°
            5'd2:  pulso_recibido = MIN_PULSE + (RANGO *  2 + 9) / 18;  //  20°
            5'd3:  pulso_recibido = MIN_PULSE + (RANGO *  3 + 9) / 18;  //  30°
            5'd4:  pulso_recibido = MIN_PULSE + (RANGO *  4 + 9) / 18;  //  40°
            5'd5:  pulso_recibido = MIN_PULSE + (RANGO *  5 + 9) / 18;  //  50°
            5'd6:  pulso_recibido = MIN_PULSE + (RANGO *  6 + 9) / 18;  //  60°
            5'd7:  pulso_recibido = MIN_PULSE + (RANGO *  7 + 9) / 18;  //  70°
            5'd8:  pulso_recibido = MIN_PULSE + (RANGO *  8 + 9) / 18;  //  80°
            5'd9:  pulso_recibido = PULSO_CENTRO;                       //  90°
            5'd10: pulso_recibido = MIN_PULSE + (RANGO * 10 + 9) / 18;  // 100°
            5'd11: pulso_recibido = MIN_PULSE + (RANGO * 11 + 9) / 18;  // 110°
            5'd12: pulso_recibido = MIN_PULSE + (RANGO * 12 + 9) / 18;  // 120°
            5'd13: pulso_recibido = MIN_PULSE + (RANGO * 13 + 9) / 18;  // 130°
            5'd14: pulso_recibido = MIN_PULSE + (RANGO * 14 + 9) / 18;  // 140°
            5'd15: pulso_recibido = MIN_PULSE + (RANGO * 15 + 9) / 18;  // 150°
            5'd16: pulso_recibido = MIN_PULSE + (RANGO * 16 + 9) / 18;  // 160°
            5'd17: pulso_recibido = MIN_PULSE + (RANGO * 17 + 9) / 18;  // 170°
            5'd18: pulso_recibido = MAX_PULSE;                          // 180°
            default: pulso_recibido = PULSO_CENTRO;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            contador       <= 0;
            pulso_pendiente <= PULSO_CENTRO;
            pulso_activo    <= PULSO_CENTRO;
        end else begin
            if (angulo_valido)
                pulso_pendiente <= pulso_recibido;

            if (contador == PERIOD_CYCLES - 1) begin
                contador <= 0;

                // Si el dato llega justo al iniciar el período, se usa de inmediato.
                if (angulo_valido)
                    pulso_activo <= pulso_recibido;
                else
                    pulso_activo <= pulso_pendiente;
            end else begin
                contador <= contador + 1'b1;
            end
        end
    end

    assign pwm_out = (contador < pulso_activo);

endmodule
