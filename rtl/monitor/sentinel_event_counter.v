
`timescale 1ns/1ps

module sentinel_event_counter (
    input  wire        clk,
    input  wire        resetn,
    input  wire        violation,

    output reg  [31:0] event_count
);

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            event_count <= 32'h00000000;
        end
        else if (violation && event_count != 32'hFFFFFFFF) begin
            event_count <= event_count + 32'd1;
        end
    end

endmodule
