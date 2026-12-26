
`timescale 1ns/1ps

module sentinel_cpu (
    input wire clk,
    input wire resetn,

    output wire mem_valid,
    output wire mem_instr,
    input  wire mem_ready,

    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [3:0]  mem_wstrb,
    input  wire [31:0] mem_rdata,

    output wire trace_valid,
    output wire [35:0] trace_data,
    output wire trap
);

    picorv32 #(
        .ENABLE_COUNTERS(1),
        .ENABLE_COUNTERS64(0),
        .ENABLE_REGS_16_31(1),
        .ENABLE_REGS_DUALPORT(1),

        .COMPRESSED_ISA(0),
        .CATCH_MISALIGN(1),
        .CATCH_ILLINSN(1),

        .ENABLE_PCPI(0),
        .ENABLE_MUL(0),
        .ENABLE_FAST_MUL(0),
        .ENABLE_DIV(0),

        .ENABLE_IRQ(0),
        .ENABLE_TRACE(1),

        .PROGADDR_RESET(32'h00000000),
        .STACKADDR(32'h00002000)
    ) cpu (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),

        // Main memory interface
        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        // Look-ahead interface (unused)
        .mem_la_read(),
        .mem_la_write(),
        .mem_la_addr(),
        .mem_la_wdata(),
        .mem_la_wstrb(),

        // PCPI interface (unused)
        .pcpi_valid(),
        .pcpi_insn(),
        .pcpi_rs1(),
        .pcpi_rs2(),
        .pcpi_wr(1'b0),
        .pcpi_rd(32'b0),
        .pcpi_wait(1'b0),
        .pcpi_ready(1'b0),

        // Interrupt interface
        .irq(32'b0),
        .eoi(),

        // Trace interface
        .trace_valid(trace_valid),
        .trace_data(trace_data)
    );

endmodule
