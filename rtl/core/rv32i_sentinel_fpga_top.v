
`timescale 1ns/1ps

module rv32i_sentinel_fpga_top (
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    input  wire [17:0] SW,
    input  wire        UART_RXD,

    output wire [8:0]  LEDG,

    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3
);

    wire protocol_error;
    wire uart_framing_error;

    wire access_allowed;
    wire violation;
    wire [3:0] fault_reason;

    wire equipment_led;
    wire trap;

    wire trace_valid;
    wire [35:0] trace_data;

    // Board diagnostic LED assignments.
    assign LEDG[0] = equipment_led;
    assign LEDG[1] = violation;
    assign LEDG[2] = access_allowed;
    assign LEDG[3] = trap;
    assign LEDG[4] = protocol_error;
    assign LEDG[8:5] = fault_reason;

    // Main RV32I-Sentinel system.
    rv32i_sentinel_system #(
        .CLK_FREQ(50000000),
        .BAUD_RATE(115200)
    ) sentinel_system (
        .clk(CLOCK_50),
        .resetn(KEY[0]),

        .sensor_switches(SW[7:0]),
        .uart_rx(UART_RXD),

        .protocol_error(protocol_error),
        .uart_framing_error(uart_framing_error),

        .access_allowed(access_allowed),
        .violation(violation),
        .fault_reason(fault_reason),

        .equipment_led(equipment_led),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),

        .trace_valid(trace_valid),
        .trace_data(trace_data),

        .trap(trap)
    );

endmodule
