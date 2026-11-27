`timescale 1ns / 1ps

module sync_edge_detector (
	input wire clk,
	input wire [3:0] async_in,
	output wire [3:0] rise_pulse
);
	
	reg [3:0] sync_1 = 4'b0000;
	reg [3:0] sync_2 = 4'b0000;
	reg [3:0] sync_anterior = 4'b0000;
	
	always @(posedge clk) begin
		sync_1 <= async_in;
		sync_2 <= sync_1;
		sync_anterior <= sync_2;
	end
	
	assign rise_pulse = sync_2 & ~sync_anterior;
	
endmodule
