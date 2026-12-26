
`timescale 1ns/1ps

module sentinel_monitor (
    input  wire        clk,
    input  wire        resetn,

    // Security violation event
    input  wire        violation,
    input  wire [31:0] fault_addr,
    input  wire [3:0]  fault_reason,
    input  wire        mem_instr,
    input  wire [3:0]  mem_wstrb,

    // Processor trace input
    input  wire        trace_valid,
    input  wire [35:0] trace_data,

    // Trace buffer controls
    input  wire        trace_enable,
    input  wire        trace_clear,
    input  wire [3:0]  trace_read_index,

    // Fault logger outputs
    output wire        fault_valid,
    output wire [31:0] fault_addr_reg,
    output wire [31:0] fault_info,

    // Event counter output
    output wire [31:0] event_count,

    // Trace capture outputs
    output wire [4:0]  trace_count,
    output wire        trace_overflow,
    output wire [35:0] trace_read_data
);

    // --------------------------------
    // Fault Logger
    // --------------------------------

    sentinel_fault_logger fault_logger (
        .clk(clk),
        .resetn(resetn),

        .violation(violation),
        .fault_addr(fault_addr),
        .fault_reason(fault_reason),
        .mem_instr(mem_instr),
        .mem_wstrb(mem_wstrb),

        .fault_valid(fault_valid),
        .fault_addr_reg(fault_addr_reg),
        .fault_info(fault_info)
    );

    // --------------------------------
    // Violation Event Counter
    // --------------------------------

    sentinel_event_counter event_counter (
        .clk(clk),
        .resetn(resetn),
        .violation(violation),
        .event_count(event_count)
    );

    // --------------------------------
    // Processor Trace Capture
    // --------------------------------

    sentinel_trace_capture trace_capture (
        .clk(clk),
        .resetn(resetn),

        .capture_enable(trace_enable),
        .trace_valid(trace_valid),
        .trace_data(trace_data),

        .trace_clear(trace_clear),
        .trace_read_index(trace_read_index),

        .trace_count(trace_count),
        .trace_overflow(trace_overflow),
        .trace_read_data(trace_read_data)
    );

endmodule
