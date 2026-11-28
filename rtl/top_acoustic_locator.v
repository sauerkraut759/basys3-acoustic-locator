
module top_acoustic_locator #(
    // Parámetros propagados desde submódulos para permitir escalado rápido en testbenches sin tocar el RTL
    parameter integer TIMEOUT_CYCLES = 200_000,
    parameter integer LOCKOUT_CYCLES = 20_000_000,
    parameter integer PERIOD_CYCLES  = 2_000_000,
    parameter integer MIN_PULSE      = 100_000,
    parameter integer MAX_PULSE      = 200_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [3:0] mic_raw,
    output wire       pwm_out,
    output wire [2:0] fsm_state_led,
    output wire [4:0] angle_idx_led
);

    wire [3:0]         rise_pulse;
    wire [3:0]         captured_mask;
    wire               capture_en;
    wire               clear_ts;
    wire               eval_valid;
    wire signed [17:0] dN_12;
    wire signed [17:0] dN_23;
    wire signed [17:0] dN_34;
    wire [4:0]         best_angle_idx;
    wire               angle_ready;

    sync_edge_detector u_sync_edge (
        .clk        (clk),
        .async_in   (mic_raw),
        .rise_pulse (rise_pulse)
    );

    capture_fsm #(
        .TIMEOUT_CYCLES (TIMEOUT_CYCLES),
        .LOCKOUT_CYCLES (LOCKOUT_CYCLES)
    ) u_capture_fsm (
        .clk           (clk),
        .rst           (rst),
        .rise_pulse    (rise_pulse),
        .captured_mask (captured_mask),
        .capture_en    (capture_en),
        .clear_ts      (clear_ts),
        .eval_valid    (eval_valid),
        .state_out     (fsm_state_led)
    );

    tdoa_timestamp_unit u_tdoa_ts (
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

    parallel_doa_estimator u_doa_est (
        .clk            (clk),
        .rst            (rst),
        .eval_valid     (eval_valid),
        .dN_12          (dN_12),
        .dN_23          (dN_23),
        .dN_34          (dN_34),
        .best_angle_idx (best_angle_idx),
        .angle_ready    (angle_ready)
    );

    servo_pwm_driver #(
        .PERIOD_CYCLES (PERIOD_CYCLES),
        .MIN_PULSE     (MIN_PULSE),
        .MAX_PULSE     (MAX_PULSE)
    ) u_servo_pwm (
        .clk         (clk),
        .rst         (rst),
        .angle_idx   (best_angle_idx),
        .angle_ready (angle_ready),
        .pwm_out     (pwm_out)
    );

    assign angle_idx_led = best_angle_idx;

endmodule
