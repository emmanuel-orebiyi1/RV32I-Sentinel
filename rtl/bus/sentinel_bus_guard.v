
`timescale 1ns/1ps

module sentinel_bus_guard (

    input wire clk,
    input wire resetn,

    // ------------------------------------------------
    // CPU-facing interface
    // ------------------------------------------------

    input  wire        cpu_mem_valid,
    input  wire        cpu_mem_instr,
    output wire        cpu_mem_ready,
    input  wire [31:0] cpu_mem_addr,
    input  wire [31:0] cpu_mem_wdata,
    input  wire [3:0]  cpu_mem_wstrb,
    output wire [31:0] cpu_mem_rdata,

    // ------------------------------------------------
    // Memory-facing interface
    // ------------------------------------------------

    output wire        mem_valid,
    output wire        mem_instr,
    input  wire        mem_ready,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [3:0]  mem_wstrb,
    input  wire [31:0] mem_rdata,

    // ------------------------------------------------
    // Security diagnostics
    // ------------------------------------------------

    output wire        access_allowed,
    output wire        violation,
    output wire [3:0]  fault_reason

);

    // ------------------------------------------------
    // Access-control policy
    // ------------------------------------------------

    wire policy_violation;

    sentinel_access_control access_control (

        .mem_valid(cpu_mem_valid),
        .mem_instr(cpu_mem_instr),
        .mem_addr(cpu_mem_addr),
        .mem_wstrb(cpu_mem_wstrb),

        .access_allowed(access_allowed),
        .violation(policy_violation),
        .fault_reason(fault_reason)

    );

    // ------------------------------------------------
    // Memory request forwarding
    //
    // Only authorised transactions reach memory.
    // ------------------------------------------------

    assign mem_valid =
        cpu_mem_valid && access_allowed;

    assign mem_instr = cpu_mem_instr;
    assign mem_addr  = cpu_mem_addr;
    assign mem_wdata = cpu_mem_wdata;
    assign mem_wstrb = cpu_mem_wstrb;

    // ------------------------------------------------
    // CPU response handling
    //
    // Allowed transaction:
    //   CPU waits for memory acknowledgement.
    //
    // Denied transaction:
    //   Guard acknowledges locally.
    //   CPU receives zero read data.
    // ------------------------------------------------

    assign cpu_mem_ready =
        cpu_mem_valid &&
        (
            access_allowed ?
            mem_ready :
            1'b1
        );

    assign cpu_mem_rdata =
        access_allowed ?
        mem_rdata :
        32'h00000000;

    // ------------------------------------------------
    // Denied-transaction event suppression
    //
    // A held denied request must generate only one
    // violation event.
    //
    // A changed transaction is recognised using:
    // address, instruction flag, write strobes and
    // write data.
    // ------------------------------------------------

    reg denied_seen;

    reg [31:0] previous_addr;
    reg        previous_instr;
    reg [3:0]  previous_wstrb;
    reg [31:0] previous_wdata;

    wire same_denied_transaction;

    assign same_denied_transaction =
        denied_seen &&
        (cpu_mem_addr  == previous_addr) &&
        (cpu_mem_instr == previous_instr) &&
        (cpu_mem_wstrb == previous_wstrb) &&
        (cpu_mem_wdata == previous_wdata);

    // One event for each new denied transaction.
    assign violation =
        policy_violation &&
        !same_denied_transaction;

    always @(posedge clk or negedge resetn) begin

        if (!resetn) begin

            denied_seen   <= 1'b0;
            previous_addr <= 32'b0;
            previous_instr <= 1'b0;
            previous_wstrb <= 4'b0;
            previous_wdata <= 32'b0;

        end
        else begin

            // Bus idle: prepare for a new transaction.
            if (!cpu_mem_valid) begin

                denied_seen <= 1'b0;

            end

            // A permitted request is not a denied request.
            else if (!policy_violation) begin

                denied_seen <= 1'b0;

            end

            // Capture a newly denied transaction.
            else if (!same_denied_transaction) begin

                denied_seen    <= 1'b1;
                previous_addr  <= cpu_mem_addr;
                previous_instr <= cpu_mem_instr;
                previous_wstrb <= cpu_mem_wstrb;
                previous_wdata <= cpu_mem_wdata;

            end

        end

    end

endmodule
