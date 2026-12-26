
`timescale 1ns/1ps

module sentinel_fault_logger (
    input  wire        clk,
    input  wire        resetn,

    // Security violation event from sentinel_bus_guard
    input  wire        violation,
    input  wire [31:0] fault_addr,
    input  wire [3:0]  fault_reason,
    input  wire        mem_instr,
    input  wire [3:0]  mem_wstrb,

    // Persistent diagnostic registers
    output reg         fault_valid,
    output reg  [31:0] fault_addr_reg,
    output reg  [31:0] fault_info
);

    wire fault_is_write;
    assign fault_is_write = |mem_wstrb;

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            fault_valid    <= 1'b0;
            fault_addr_reg <= 32'h00000000;
            fault_info     <= 32'h00000000;
        end
        else if (violation) begin
            // Capture the latest violation.
            fault_valid    <= 1'b1;
            fault_addr_reg <= fault_addr;

            // Encoding:
            // [31:10] Reserved
            // [9:6]   Write strobes
            // [5]     Write indicator
            // [4]     Instruction fetch indicator
            // [3:0]   Fault reason
            fault_info <= {
                22'b0,
                mem_wstrb,
                fault_is_write,
                mem_instr,
                fault_reason
            };
        end
    end

endmodule
