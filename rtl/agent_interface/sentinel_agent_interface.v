
`timescale 1ns/1ps

module sentinel_agent_interface #(
    parameter integer CLK_FREQ = 50000000,
    parameter integer BAUD_RATE = 115200
)(
    input wire clk,
    input wire resetn,
    input wire uart_rx,

    // Existing mailbox handshake
    input wire cmd_ready,
    output wire cmd_valid,

    output wire [7:0] cmd_id,
    output wire [7:0] resource_id,
    output wire [1:0] operation,
    output wire [31:0] command_value,

    // Diagnostics
    output wire protocol_error,
    output wire uart_framing_error
);

    wire [7:0] uart_data;
    wire uart_data_valid;

    sentinel_uart_rx #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) uart_receiver (
        .clk(clk),
        .resetn(resetn),
        .rx(uart_rx),
        .data_out(uart_data),
        .data_valid(uart_data_valid),
        .framing_error(uart_framing_error)
    );

    sentinel_command_decoder command_decoder (
        .clk(clk),
        .resetn(resetn),

        .byte_data(uart_data),
        .byte_valid(uart_data_valid),
        .uart_framing_error(uart_framing_error),

        .cmd_ready(cmd_ready),
        .cmd_valid(cmd_valid),

        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        .protocol_error(protocol_error)
    );

endmodule
