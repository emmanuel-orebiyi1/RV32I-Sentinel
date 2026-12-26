
`timescale 1ns/1ps

module rv32i_sentinel_system #(
    parameter integer CLK_FREQ = 50000000,
    parameter integer BAUD_RATE = 115200
)(
    input  wire        clk,
    input  wire        resetn,

    input  wire [7:0]  sensor_switches,
    input  wire        uart_rx,

    output wire        protocol_error,
    output wire        uart_framing_error,

    output wire        access_allowed,
    output wire        violation,
    output wire [3:0]  fault_reason,

    output wire        equipment_led,

    output wire [6:0]  HEX0,
    output wire [6:0]  HEX1,
    output wire [6:0]  HEX2,
    output wire [6:0]  HEX3,

    output wire        trace_valid,
    output wire [35:0] trace_data,

    output wire        trap
);

    // ------------------------------------------------
    // CPU-side memory interface
    // ------------------------------------------------

    wire        cpu_mem_valid;
    wire        cpu_mem_instr;
    wire        cpu_mem_ready;

    wire [31:0] cpu_mem_addr;
    wire [31:0] cpu_mem_wdata;
    wire [3:0]  cpu_mem_wstrb;
    wire [31:0] cpu_mem_rdata;

    // ------------------------------------------------
    // Guarded memory-side interface
    // ------------------------------------------------

    wire        mem_valid;
    wire        mem_instr;
    wire        mem_ready;

    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    // ------------------------------------------------
    // Agent command interface
    // ------------------------------------------------

    wire        cmd_valid;
    wire        cmd_ready;

    wire [7:0]  cmd_id;
    wire [7:0]  resource_id;
    wire [1:0]  operation;
    wire [31:0] command_value;

    // ------------------------------------------------
    // Processor trace and status
    // ------------------------------------------------

    // trace_valid and trace_data are exposed as top-level
    // outputs and connected directly to the monitor.
    // trap is exposed for system-level verification.

    // ------------------------------------------------
    // Agent interface
    // ------------------------------------------------

    sentinel_agent_interface #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) agent_interface (
        .clk(clk),
        .resetn(resetn),

        .uart_rx(uart_rx),

        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),

        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        .protocol_error(protocol_error),
        .uart_framing_error(uart_framing_error)
    );

    // ------------------------------------------------
    // Processor
    // ------------------------------------------------

    sentinel_cpu cpu (
        .clk(clk),
        .resetn(resetn),

        .mem_valid(cpu_mem_valid),
        .mem_instr(cpu_mem_instr),
        .mem_ready(cpu_mem_ready),

        .mem_addr(cpu_mem_addr),
        .mem_wdata(cpu_mem_wdata),
        .mem_wstrb(cpu_mem_wstrb),
        .mem_rdata(cpu_mem_rdata),

        .trace_valid(trace_valid),
        .trace_data(trace_data),

        .trap(trap)
    );

    // ------------------------------------------------
    // Hardware bus guard
    // ------------------------------------------------

    sentinel_bus_guard bus_guard (
        .clk(clk),
        .resetn(resetn),

        // CPU-side interface
        .cpu_mem_valid(cpu_mem_valid),
        .cpu_mem_instr(cpu_mem_instr),
        .cpu_mem_ready(cpu_mem_ready),

        .cpu_mem_addr(cpu_mem_addr),
        .cpu_mem_wdata(cpu_mem_wdata),
        .cpu_mem_wstrb(cpu_mem_wstrb),
        .cpu_mem_rdata(cpu_mem_rdata),

        // Memory-side interface
        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),

        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        // Security policy outputs
        .access_allowed(access_allowed),
        .violation(violation),
        .fault_reason(fault_reason)
    );

    // ------------------------------------------------
    // Memory subsystem and integrated monitor
    // ------------------------------------------------

    sentinel_memory memory (
        .clk(clk),
        .resetn(resetn),

        // Guarded CPU memory interface
        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),

        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        // Agent mailbox interface
        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),

        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        // Physical sensor input
        .sensor_switches(sensor_switches),

        // Security monitor: original CPU transaction
        .monitor_violation(violation),
        .monitor_fault_addr(cpu_mem_addr),
        .monitor_fault_reason(fault_reason),
        .monitor_mem_instr(cpu_mem_instr),
        .monitor_mem_wstrb(cpu_mem_wstrb),

        // Processor trace
        .trace_valid(trace_valid),
        .trace_data(trace_data),

        // Physical outputs
        .equipment_led(equipment_led),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

endmodule
