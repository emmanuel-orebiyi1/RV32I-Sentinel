
`timescale 1ns/1ps

module tb_invalid_access_guard;

    reg clk;
    reg resetn;

    // CPU-facing inputs
    reg        cpu_mem_valid;
    reg        cpu_mem_instr;
    reg [31:0] cpu_mem_addr;
    reg [31:0] cpu_mem_wdata;
    reg [3:0]  cpu_mem_wstrb;

    wire        cpu_mem_ready;
    wire [31:0] cpu_mem_rdata;

    // Memory-facing signals
    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    // Security diagnostics
    wire        access_allowed;
    wire        violation;
    wire [3:0]  fault_reason;

    integer errors;
    integer tests;
    integer violation_events;

    sentinel_bus_guard dut (
        .clk            (clk),
        .resetn         (resetn),

        .cpu_mem_valid  (cpu_mem_valid),
        .cpu_mem_instr  (cpu_mem_instr),
        .cpu_mem_ready  (cpu_mem_ready),
        .cpu_mem_addr   (cpu_mem_addr),
        .cpu_mem_wdata  (cpu_mem_wdata),
        .cpu_mem_wstrb  (cpu_mem_wstrb),
        .cpu_mem_rdata  (cpu_mem_rdata),

        .mem_valid      (mem_valid),
        .mem_instr      (mem_instr),
        .mem_ready      (mem_ready),
        .mem_addr       (mem_addr),
        .mem_wdata      (mem_wdata),
        .mem_wstrb      (mem_wstrb),
        .mem_rdata      (mem_rdata),

        .access_allowed (access_allowed),
        .violation      (violation),
        .fault_reason   (fault_reason)
    );

    always #10 clk = ~clk;

    // ------------------------------------------------
    // Test sequence
    // ------------------------------------------------

    initial begin

        clk = 0;
        resetn = 0;

        cpu_mem_valid = 0;
        cpu_mem_instr = 0;
        cpu_mem_addr  = 0;
        cpu_mem_wdata = 0;
        cpu_mem_wstrb = 0;

        mem_ready = 0;
        mem_rdata = 32'hDEADBEEF;

        errors = 0;
        tests = 0;
        violation_events = 0;

        repeat (3) @(posedge clk);
        #1 resetn = 1;

        $display("----------------------------------------");
        $display("PHASE 6.8: INVALID ACCESS BUS GUARD");
        $display("----------------------------------------");

        // ================================================
        // TEST 1: Full-word write during instruction fetch
        // ================================================

        @(negedge clk);

        cpu_mem_valid = 1;
        cpu_mem_instr = 1;
        cpu_mem_addr  = 32'h00000000;
        cpu_mem_wdata = 32'h12345678;
        cpu_mem_wstrb = 4'b1111;

        #1;

        tests = tests + 1;

        if (violation && !access_allowed &&
            fault_reason == 4'd5) begin
            $display("PASS: Invalid fetch/write detected");
            violation_events = violation_events + 1;
        end
        else begin
            $display("FAIL: Invalid fetch/write not correctly classified");
            errors = errors + 1;
        end

        // Denied request must not reach memory.
        if (mem_valid == 1'b0)
            $display("PASS: Invalid transaction blocked from memory");
        else begin
            $display("FAIL: Invalid transaction forwarded to memory");
            errors = errors + 1;
        end

        // CPU must receive local acknowledgement even though
        // downstream memory is not ready.
        if (cpu_mem_ready == 1'b1)
            $display("PASS: CPU received local acknowledgement");
        else begin
            $display("FAIL: CPU did not receive local acknowledgement");
            errors = errors + 1;
        end

        if (cpu_mem_rdata == 32'h00000000)
            $display("PASS: Denied transaction returns zero data");
        else begin
            $display("FAIL: Denied transaction returned %h",
                     cpu_mem_rdata);
            errors = errors + 1;
        end

        // ================================================
        // TEST 2: Hold the same request active.
        // Verify duplicate event suppression.
        // ================================================

        repeat (3) begin
            @(posedge clk);
            #1;

            if (violation)
                violation_events = violation_events + 1;
        end

        tests = tests + 1;

        if (violation_events == 1)
            $display("PASS: Held denied request generated one event");
        else begin
            $display("FAIL: Held request generated %0d events",
                     violation_events);
            errors = errors + 1;
        end

        // ================================================
        // TEST 3: Release request and issue a new invalid
        // transaction with byte write strobe.
        // ================================================

        @(negedge clk);

        cpu_mem_valid = 0;
        cpu_mem_instr = 0;
        cpu_mem_wstrb = 0;

        @(posedge clk);
        #1;

        @(negedge clk);

        cpu_mem_valid = 1;
        cpu_mem_instr = 1;
        cpu_mem_addr  = 32'h00001000;
        cpu_mem_wdata = 32'h000000A5;
        cpu_mem_wstrb = 4'b0001;

        #1;

        tests = tests + 1;

        if (violation && !access_allowed &&
            fault_reason == 4'd5) begin
            $display("PASS: Second invalid fetch/write detected");
            violation_events = violation_events + 1;
        end
        else begin
            $display("FAIL: Second invalid transaction not detected");
            errors = errors + 1;
        end

        if (mem_valid == 1'b0)
            $display("PASS: Second invalid transaction blocked");
        else begin
            $display("FAIL: Second invalid transaction forwarded");
            errors = errors + 1;
        end

        if (cpu_mem_ready == 1'b1)
            $display("PASS: Second transaction locally acknowledged");
        else begin
            $display("FAIL: Second transaction not acknowledged");
            errors = errors + 1;
        end

        // ================================================
        // SUMMARY
        // ================================================

        $display("----------------------------------------");
        $display("Tests executed:    %0d", tests);
        $display("Violation events:  %0d", violation_events);
        $display("Errors:            %0d", errors);

        if (violation_events == 2 && errors == 0)
            $display("PHASE 6.8 INTEGRATION PASSED");
        else
            $display("PHASE 6.8 INTEGRATION FAILED");

        $display("----------------------------------------");

        $finish;
    end

endmodule
