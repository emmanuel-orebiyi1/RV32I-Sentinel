
`timescale 1ns/1ps

module sentinel_trace_capture (
    input  wire        clk,
    input  wire        resetn,

    input  wire        capture_enable,
    input  wire        trace_valid,
    input  wire [35:0] trace_data,

    input  wire        trace_clear,
    input  wire [3:0]  trace_read_index,

    output reg  [4:0]  trace_count,
    output reg         trace_overflow,
    output wire [35:0] trace_read_data
);

    reg [35:0] trace_buffer [0:15];

    reg [3:0] write_ptr;

    wire [3:0] oldest_index;
    wire [3:0] physical_index;

    // When full, write_ptr identifies the oldest entry.
    // Before the buffer fills, entries begin at index zero.
    assign oldest_index =
        (trace_count == 5'd16) ? write_ptr : 4'd0;

    // Present entries in chronological order:
    // index 0 = oldest retained event.
    assign physical_index =
        oldest_index + trace_read_index;

    assign trace_read_data =
        (trace_read_index < trace_count)
        ? trace_buffer[physical_index]
        : 36'h000000000;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            write_ptr      <= 4'd0;
            trace_count    <= 5'd0;
            trace_overflow <= 1'b0;
        end
        else if (trace_clear) begin
            write_ptr      <= 4'd0;
            trace_count    <= 5'd0;
            trace_overflow <= 1'b0;
        end
        else if (capture_enable && trace_valid) begin

            trace_buffer[write_ptr] <= trace_data;
            write_ptr <= write_ptr + 4'd1;

            if (trace_count < 5'd16) begin
                trace_count <= trace_count + 5'd1;
            end
            else begin
                // Buffer is full: overwrite the oldest event.
                trace_overflow <= 1'b1;
            end
        end
    end

endmodule
