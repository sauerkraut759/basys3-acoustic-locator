
module capture_fsm #(
    parameter integer TIMEOUT_CYCLES = 200_000,
    parameter integer LOCKOUT_CYCLES = 20_000_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [3:0] rise_pulse,
    input  wire [3:0] captured_mask,

    output wire       capture_en,
    output wire       clear_ts,
    output wire       eval_valid,
    output wire [2:0] state_out
);

    localparam [2:0] IDLE      = 3'd0;
    localparam [2:0] CAPTURING = 3'd1;
    localparam [2:0] EVALUATE  = 3'd2;
    localparam [2:0] LOCKOUT   = 3'd3;

    // El contador debe poder representar TIMEOUT_CYCLES completo.
    localparam integer BITS_TIMEOUT = $clog2(TIMEOUT_CYCLES + 1);
    localparam integer BITS_LOCKOUT =
        (LOCKOUT_CYCLES > 1) ? $clog2(LOCKOUT_CYCLES) : 1;

    reg [2:0] estado;
    reg [BITS_TIMEOUT-1:0] contador_captura;
    reg [BITS_LOCKOUT-1:0] contador_bloqueo;

    wire primer_pulso;
    wire captura_completa;
    wire tiempo_agotado;
    wire fin_bloqueo;

    assign primer_pulso = |rise_pulse;
    assign captura_completa = (captured_mask == 4'b1111);
    assign tiempo_agotado = (contador_captura == TIMEOUT_CYCLES);
    assign fin_bloqueo = (contador_bloqueo == LOCKOUT_CYCLES - 1);

    assign state_out = estado;

    assign capture_en = !rst &&
        ((estado == IDLE && primer_pulso) ||
         (estado == CAPTURING && !tiempo_agotado && !captura_completa));

    assign eval_valid = !rst && (estado == EVALUATE);

    assign clear_ts = rst ||
        (estado == CAPTURING && tiempo_agotado && !captura_completa) ||
        (estado == LOCKOUT && fin_bloqueo);

    always @(posedge clk) begin
        if (rst) begin
            estado           <= IDLE;
            contador_captura <= 0;
            contador_bloqueo <= 0;
        end else begin
            case (estado)
                IDLE: begin
                    if (primer_pulso) begin
                        contador_captura <= 0;
                        estado <= CAPTURING;
                    end
                end

                CAPTURING: begin
                    if (captura_completa)
                        estado <= EVALUATE;
                    else if (tiempo_agotado)
                        estado <= IDLE;
                    else
                        contador_captura <= contador_captura + 1'b1;
                end

                EVALUATE: begin
                    contador_bloqueo <= 0;
                    estado <= LOCKOUT;
                end

                LOCKOUT: begin
                    if (fin_bloqueo)
                        estado <= IDLE;
                    else
                        contador_bloqueo <= contador_bloqueo + 1'b1;
                end

                default: estado <= IDLE;
            endcase
        end
    end

endmodule
