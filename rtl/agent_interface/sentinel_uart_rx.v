
`timescale 1ns/1ps

module sentinel_uart_rx #(
    parameter integer CLK_FREQ = 50000000,
    parameter integer BAUD_RATE = 115200
)(
    input wire clk,
    input wire resetn,
    input wire rx,

    output reg [7:0] data_out,
    output reg data_valid,
    output reg framing_error
);

    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
    localparam integer HALF_BIT = CLKS_PER_BIT / 2;

    localparam [1:0]
        IDLE  = 2'b00,
        START = 2'b01,
        DATA  = 2'b10,
        STOP  = 2'b11;

    reg [1:0] state;
    reg [15:0] clock_count;
    reg [2:0] bit_index;
    reg [7:0] rx_shift;

    reg rx_meta;
    reg rx_sync;

    // Synchronise asynchronous UART input.
    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            state         <= IDLE;
            clock_count   <= 16'd0;
            bit_index     <= 3'd0;
            rx_shift      <= 8'd0;
            data_out      <= 8'd0;
            data_valid    <= 1'b0;
            framing_error <= 1'b0;
        end else begin

            data_valid    <= 1'b0;
            framing_error <= 1'b0;

            case (state)

                IDLE: begin
                    clock_count <= 16'd0;
                    bit_index <= 3'd0;

                    if (rx_sync == 1'b0)
                        state <= START;
                end

                // Validate start bit at its midpoint.
                START: begin
                    if (clock_count == HALF_BIT - 1) begin
                        clock_count <= 16'd0;

                        if (rx_sync == 1'b0) begin
                            bit_index <= 3'd0;
                            state <= DATA;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end

                // First sample occurs at the centre of data bit 0.
                DATA: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin
                        clock_count <= 16'd0;
                        rx_shift[bit_index] <= rx_sync;

                        if (bit_index == 3'd7)
                            state <= STOP;
                        else
                            bit_index <= bit_index + 1'b1;
                    end else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end

                // Validate stop bit at its centre.
                STOP: begin
                    if (clock_count == CLKS_PER_BIT - 1) begin
                        clock_count <= 16'd0;
                        state <= IDLE;

                        if (rx_sync == 1'b1) begin
                            data_out <= rx_shift;
                            data_valid <= 1'b1;
                        end else begin
                            framing_error <= 1'b1;
                        end
                    end else begin
                        clock_count <= clock_count + 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    clock_count <= 16'd0;
                end

            endcase
        end
    end

endmodule
